-- Pontos por tarefa e confirmação
alter table public.tasks
  add column points int not null default 10 check (points between 0 and 100),
  add column verified_by uuid references auth.users(id) on delete set null,
  add column verified_at timestamptz;

-- Ranking é opcional (opt-in)
alter table public.space_members
  add column show_in_ranking boolean not null default false;

create type points_reason as enum ('task_done', 'on_time_bonus', 'task_reopened', 'manual_adjust');

-- Registo de eventos (append-only)
create table public.points_events (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  task_id uuid references public.tasks(id) on delete set null,
  reason points_reason not null,
  points int not null,
  note text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);
create index on public.points_events (space_id, user_id);
create index on public.points_events (task_id);

-- Confirmar tarefa: admin ou outro membro (nunca o próprio executor)
create function public.verify_task(p_task uuid) returns void
language plpgsql security definer set search_path = public as $$
declare t tasks;
begin
  select * into t from tasks where id = p_task for update;
  if not found or not is_member(t.space_id) then raise exception 'Tarefa inválida'; end if;
  if t.status <> 'done' then raise exception 'A tarefa ainda não está concluída'; end if;
  if t.verified_at is not null then raise exception 'Já confirmada'; end if;
  if t.executed_by = auth.uid() and not is_admin(t.space_id) then
    raise exception 'Não podes confirmar a tua própria tarefa';
  end if;

  update tasks set verified_by = auth.uid(), verified_at = now() where id = p_task;

  insert into points_events (space_id, user_id, task_id, reason, points, created_by)
  values (t.space_id, t.executed_by, t.id, 'task_done', t.points, auth.uid());

  if t.due_at is not null and t.completed_at <= t.due_at then
    insert into points_events (space_id, user_id, task_id, reason, points, created_by)
    values (t.space_id, t.executed_by, t.id, 'on_time_bonus', ceil(t.points * 0.2), auth.uid());
  end if;
end $$;

-- Ajuste manual: só admin
create function public.adjust_points(p_space uuid, p_user uuid, p_points int, p_note text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_admin(p_space) then raise exception 'Só admins'; end if;
  insert into points_events (space_id, user_id, reason, points, note, created_by)
  values (p_space, p_user, 'manual_adjust', p_points, p_note, auth.uid());
end $$;

-- Reabrir uma tarefa retira a confirmação (os eventos ficam no histórico)
create function public.reset_verification() returns trigger
language plpgsql security definer set search_path = public as $$
declare net int; uid uuid;
begin
  if old.status = 'done' and new.status <> 'done' and old.verified_at is not null then
    select coalesce(sum(points), 0) into net
      from points_events where task_id = old.id and reason <> 'manual_adjust';
    if net <> 0 then
      insert into points_events (space_id, user_id, task_id, reason, points, created_by)
      values (old.space_id, old.executed_by, old.id, 'task_reopened', -net, auth.uid());
    end if;
    new.verified_by := null; new.verified_at := null; new.executed_by := null;
  end if;
  return new;
end $$;
create trigger reset_verification before update on public.tasks
  for each row execute function public.reset_verification();

-- Só admins mudam pontos ou confirmação diretamente
create function public.protect_task_points() returns trigger
language plpgsql as $$
begin
  if current_setting('role') = 'authenticated' and not is_admin(new.space_id)
     and (new.points is distinct from old.points) then
    raise exception 'Só admins alteram os pontos de uma tarefa';
  end if;
  return new;
end $$;
create trigger protect_task_points before update on public.tasks
  for each row execute function public.protect_task_points();

-- Saldo e ranking
create view public.points_balance with (security_invoker = true) as
  select space_id, user_id, sum(points)::int as total
    from points_events group by space_id, user_id;

-- RLS: vês os teus pontos; os dos outros só se estiverem no ranking (admins veem tudo)
alter table public.points_events enable row level security;
create policy points_select on public.points_events for select using (
  is_member(space_id) and (
    user_id = auth.uid() or is_admin(space_id)
    or exists (select 1 from space_members m where m.space_id = points_events.space_id
               and m.user_id = points_events.user_id and m.show_in_ranking)));
-- sem insert/update/delete diretos: só através das funções

-- Opt-in no ranking decidido por cada pessoa
create function public.set_my_ranking(p_space uuid, p_show boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  update space_members set show_in_ranking = p_show
   where space_id = p_space and user_id = auth.uid();
  if not found then raise exception 'Não és membro deste espaço'; end if;
end $$;
