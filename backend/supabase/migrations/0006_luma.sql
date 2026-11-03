-- ===== Correção 1 (0003): created_by aceita chamadas de serviço =====
create or replace function public.validate_task() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.zone_id is not null and new.space_id <>
     (select space_id from zones where id = new.zone_id) then
    raise exception 'Zona não pertence ao espaço';
  end if;
  if (new.assignee_id is not null and not exists (select 1 from space_members
        where space_id = new.space_id and user_id = new.assignee_id))
  or (new.executed_by is not null and not exists (select 1 from space_members
        where space_id = new.space_id and user_id = new.executed_by)) then
    raise exception 'Responsável/executor tem de ser membro do espaço';
  end if;
  if tg_op = 'INSERT' then
    new.created_by := coalesce(auth.uid(), new.created_by);
    new.conceived_by := coalesce(new.conceived_by, new.created_by);
  end if;
  if new.status = 'done' and (tg_op = 'INSERT' or old.status <> 'done') then
    new.completed_at := now();
    new.executed_by := coalesce(new.executed_by, auth.uid());
  elsif new.status <> 'done' then
    new.completed_at := null;
  end if;
  new.updated_at := now();
  return new;
end $$;
alter table public.tasks alter column created_by drop not null;  -- Luma pode criar sem JWT

-- ===== Correção 2 (0003): só admins reatribuem =====
create function public.protect_task_assignment() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if current_setting('role') = 'authenticated' and not is_admin(new.space_id)
     and (new.assignee_id is distinct from old.assignee_id
          or new.planned_by is distinct from old.planned_by) then
    raise exception 'Só admins alteram a atribuição de uma tarefa';
  end if;
  return new;
end $$;
create trigger protect_task_assignment before update on public.tasks
  for each row execute function public.protect_task_assignment();

-- ===== Luma: regras de tarefas recorrentes =====
create type assignment_mode as enum ('fixed', 'rotation');
create type proposal_status as enum ('pending', 'approved', 'rejected');

create table public.task_rules (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  zone_id uuid references public.zones(id) on delete set null,
  title text not null check (char_length(title) between 1 and 120),
  points int not null default 10 check (points between 0 and 100),
  recurrence text not null check (recurrence in ('daily', 'weekly', 'monthly')),
  weekday smallint check (weekday between 1 and 7),       -- para weekly
  mode assignment_mode not null default 'rotation',
  fixed_user_id uuid references auth.users(id) on delete set null,
  rotation_index int not null default 0,
  active boolean not null default true,
  conceived_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  check (mode <> 'fixed' or fixed_user_id is not null or not active)
);

create function public.validate_task_rule() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.fixed_user_id is not null and not exists (
    select 1 from space_members
    where space_id = new.space_id and user_id = new.fixed_user_id) then
    raise exception 'O responsável fixo tem de ser membro do espaço';
  end if;
  if new.zone_id is not null and new.space_id <>
     (select space_id from zones where id = new.zone_id) then
    raise exception 'Zona não pertence ao espaço';
  end if;
  return new;
end $$;
create trigger validate_task_rule before insert or update on public.task_rules
  for each row execute function public.validate_task_rule();

-- Ordem da rotação
create table public.task_rule_members (
  rule_id uuid not null references public.task_rules(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  position int not null,
  primary key (rule_id, user_id),
  unique (rule_id, position)
);

alter table public.tasks add column rule_id uuid references public.task_rules(id) on delete set null;
alter table public.tasks add constraint created_by_or_rule
  check (created_by is not null or rule_id is not null);

-- ===== Propostas da Luma (aprovação do admin) =====
create table public.luma_proposals (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  period_start date not null,
  period_end date not null check (period_end >= period_start),
  status proposal_status not null default 'pending',
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.luma_proposal_items (
  id uuid primary key default gen_random_uuid(),
  proposal_id uuid not null references public.luma_proposals(id) on delete cascade,
  rule_id uuid not null references public.task_rules(id) on delete cascade,
  assignee_id uuid not null references auth.users(id),
  due_at timestamptz not null,
  reason text   -- ex.: 'rotação', 'menor carga', mostrado ao admin
);

-- Gerar proposta: fixa = sempre o mesmo; rotação = próximo da lista
create function public.luma_propose(p_space uuid, p_start date, p_end date)
returns uuid language plpgsql security definer set search_path = public as $$
declare pid uuid; r task_rules; d date; who uuid; n int; idx int;
begin
  if not is_admin(p_space) then raise exception 'Só admins'; end if;
  insert into luma_proposals (space_id, period_start, period_end)
  values (p_space, p_start, p_end) returning id into pid;

  for r in select * from task_rules where space_id = p_space and active loop
    idx := r.rotation_index;
    select count(*) into n from task_rule_members where rule_id = r.id;
    for d in select g::date from generate_series(p_start, p_end, interval '1 day') g loop
      continue when r.recurrence = 'weekly' and extract(isodow from d) <> coalesce(r.weekday, 1);
      continue when r.recurrence = 'monthly' and extract(day from d) <> 1;
      if r.mode = 'fixed' then
        who := r.fixed_user_id;
      else
        continue when n = 0;
        select user_id into who from task_rule_members
         where rule_id = r.id order by position offset (idx % n) limit 1;
        idx := idx + 1;
      end if;
      insert into luma_proposal_items (proposal_id, rule_id, assignee_id, due_at, reason)
      values (pid, r.id, who, d + time '20:00',
              case r.mode when 'fixed' then 'fixa' else 'rotação' end);
    end loop;
  end loop;
  return pid;
end $$;

-- Aprovar: cria as tarefas e avança as rotações
create function public.luma_approve(p_proposal uuid) returns int
language plpgsql security definer set search_path = public as $$
declare p luma_proposals; created int;
begin
  select * into p from luma_proposals where id = p_proposal for update;
  if not found or not is_admin(p.space_id) then raise exception 'Só admins'; end if;
  if p.status <> 'pending' then raise exception 'Proposta já revista'; end if;

  insert into tasks (space_id, zone_id, title, points, assignee_id, due_at,
                     rule_id, created_by, conceived_by, planned_by)
  select p.space_id, r.zone_id, r.title, r.points, i.assignee_id, i.due_at,
         r.id, auth.uid(), r.conceived_by, auth.uid()
    from luma_proposal_items i join task_rules r on r.id = i.rule_id
   where i.proposal_id = p_proposal;
  get diagnostics created = row_count;

  update task_rules r set rotation_index = r.rotation_index + x.cnt
    from (select rule_id, count(*) cnt from luma_proposal_items
           where proposal_id = p_proposal group by rule_id) x
   where r.id = x.rule_id and r.mode = 'rotation';

  update luma_proposals set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_proposal;
  return created;
end $$;

create function public.luma_reject(p_proposal uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update luma_proposals set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_proposal and status = 'pending' and is_admin(space_id);
  if not found then raise exception 'Proposta inválida ou sem permissão'; end if;
end $$;

-- Membro que sai deixa a rotação e as regras fixas
create function public.cleanup_rules_on_leave() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from task_rule_members m using task_rules r
   where m.rule_id = r.id and r.space_id = old.space_id and m.user_id = old.user_id;
  update task_rules set active = false, fixed_user_id = null
   where space_id = old.space_id and fixed_user_id = old.user_id;
  return old;
end $$;
create trigger cleanup_rules_on_leave after delete on public.space_members
  for each row execute function public.cleanup_rules_on_leave();

-- RLS
alter table public.task_rules enable row level security;
alter table public.task_rule_members enable row level security;
alter table public.luma_proposals enable row level security;
alter table public.luma_proposal_items enable row level security;

create policy rules_select on public.task_rules for select using (is_member(space_id));
create policy rules_admin on public.task_rules for all
  using (is_admin(space_id)) with check (is_admin(space_id));

create policy rmembers_select on public.task_rule_members for select
  using (exists (select 1 from task_rules r where r.id = rule_id and is_member(r.space_id)));
create policy rmembers_admin on public.task_rule_members for all
  using (exists (select 1 from task_rules r where r.id = rule_id and is_admin(r.space_id)))
  with check (exists (select 1 from task_rules r where r.id = rule_id and is_admin(r.space_id)
    and exists (select 1 from space_members m
                where m.space_id = r.space_id and m.user_id = task_rule_members.user_id)));

-- Propostas: só admins as veem antes da aprovação
create policy proposals_admin on public.luma_proposals for select using (is_admin(space_id));
create policy pitems_admin on public.luma_proposal_items for select
  using (exists (select 1 from luma_proposals p where p.id = proposal_id and is_admin(p.space_id)));