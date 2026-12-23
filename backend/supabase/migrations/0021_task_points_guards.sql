-- 0021: guardas em falta em tarefas, pontos e Luma (R-01 g)
-- Fecha, das auditorias do Claude de 10/12, 13/12 e 14/12/2026 e das decisões
-- do Filipe de 13/12 e 21/12:
--
-- N2 (decisão 14, opção A): um prazo que já passou só o admin o muda; quem tem
--   a tarefa continua a renegociar um prazo que ainda não venceu.
-- N5: no insert, um membro comum só põe conceived_by igual a si ou vazio, e o
--   created_at é sempre now() para quem vem da API.
-- N7 (13/12): uma tarefa criada por um membro comum nasce com 0 pontos; o
--   admin atribui os pontos depois. A 0011 exigia 10.
-- N8: os quatro guardas de tarefas (guard_task_insert, guard_task_update,
--   protect_task_points, protect_task_assignment) passam ao critério da 0012:
--   SECURITY INVOKER e current_user not in ('authenticated', 'anon'). O
--   comentário da 0011 estava errado: current_setting('role') continua a ser
--   'authenticated' dentro de uma função SECURITY DEFINER; quem muda é o
--   current_user. Corrige-se aqui com comment on function, sem mexer na 0011.
-- M2: adjust_points só para membros do espaço, valor entre -10000 e 10000 sem
--   ser 0, e nota obrigatória.
-- M7 com S8: luma_propose com período até 31 dias, sem sobrepor propostas
--   aprovadas e sem proposta nova enquanto houver outra pendente no espaço.
-- B1 (14/12): no validate_task, sempre que status <> 'done', limpar
--   completed_at e executed_by (antes da verificação de pertença).
-- B1 (10/12, decisão 28): ninguém confirma a própria tarefa sozinho, nem o
--   admin, e quem confirma tem de ver a tarefa.
-- B3 (10/12): space_dashboard só devolve points_total com 3 ou mais membros.
-- A3 b (10/12): nem o admin cria uma tarefa já confirmada.
-- W3 (decisão 32, 21/12): reabrir uma tarefa confirmada só o admin; concluir
--   uma tarefa com responsável só o responsável ou o admin.

-- ===== validate_task (B1 14/12) =====
create or replace function public.validate_task() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  -- Só uma tarefa concluída tem executor e data de conclusão. A limpeza vem
  -- antes da verificação de pertença, para reabrir ou cancelar não falhar por
  -- causa de um executor que já saiu do espaço.
  if new.status <> 'done' then
    new.executed_by := null;
    new.completed_at := null;
  end if;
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
  end if;
  new.updated_at := now();
  return new;
end $$;
revoke all on function public.validate_task() from public, anon, authenticated;

-- ===== guard_task_insert (N5, N7, N8, A3 b) =====
create or replace function public.guard_task_insert() returns trigger
language plpgsql set search_path = public as $$
begin
  -- Dentro de luma_approve e de outros SECURITY DEFINER o current_user é o
  -- dono das funções: esses caminhos passam.
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  -- N5: a data de criação é sempre a do servidor
  new.created_at := now();

  -- A3 b: nem o admin cria uma tarefa já confirmada
  if new.verified_at is not null or new.verified_by is not null then
    raise exception 'A confirmação de uma tarefa não se escreve ao criar'
      using errcode = '42501';
  end if;

  if is_admin(new.space_id) then
    return new;
  end if;

  if new.status is distinct from 'todo' then
    raise exception 'Um membro comum só cria tarefas por fazer'
      using errcode = '42501';
  end if;
  -- N7: 10 é o valor por defeito da coluna (não dá para distinguir de um
  -- pedido sem pontos), por isso 0 e 10 passam e a tarefa nasce com 0
  if new.points is distinct from 0 and new.points is distinct from 10 then
    raise exception 'Só admins escolhem os pontos de uma tarefa'
      using errcode = '42501';
  end if;
  new.points := 0;
  if new.conceived_by is not null and new.conceived_by is distinct from auth.uid() then
    raise exception 'Só admins dizem que outra pessoa concebeu uma tarefa'
      using errcode = '42501';
  end if;
  if new.assignee_id is not null then
    raise exception 'Só admins escolhem o responsável de uma tarefa'
      using errcode = '42501';
  end if;
  if new.planned_by is not null then
    raise exception 'Só admins definem quem planeou uma tarefa'
      using errcode = '42501';
  end if;
  if new.executed_by is not null then
    raise exception 'O executor de uma tarefa não se escreve ao criar'
      using errcode = '42501';
  end if;
  if new.rule_id is not null then
    raise exception 'Só a Luma liga uma tarefa a uma regra'
      using errcode = '42501';
  end if;
  return new;
end $$;
alter function public.guard_task_insert() security invoker;
revoke all on function public.guard_task_insert() from public, anon, authenticated;
comment on function public.guard_task_insert() is
  'Guarda do insert em tasks (0011, revista na 0021). SECURITY INVOKER: num insert direto da API o current_user é authenticated; dentro de luma_approve (SECURITY DEFINER) é o dono das funções e passa. current_setting(''role'') não serve, porque continua authenticated dentro de uma função SECURITY DEFINER.';

-- ===== guard_task_update (N2, W3) =====
create or replace function public.guard_task_update() returns trigger
language plpgsql set search_path = public as $$
declare admin boolean;
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  -- Identidade da tarefa: ninguém muda por update direto, nem o admin
  if new.space_id is distinct from old.space_id then
    raise exception 'Uma tarefa não muda de espaço' using errcode = '42501';
  end if;
  if new.created_by is distinct from old.created_by
     or new.created_at is distinct from old.created_at then
    raise exception 'O autor e a data de criação de uma tarefa não mudam'
      using errcode = '42501';
  end if;

  -- Confirmação: só a verify_task a escreve e só o reabrir a limpa
  if new.verified_at is distinct from old.verified_at
     or new.verified_by is distinct from old.verified_by then
    raise exception 'A confirmação só se faz com verify_task' using errcode = '42501';
  end if;

  -- N3: numa tarefa confirmada, o executor só muda depois de reabrir
  if old.verified_at is not null
     and new.executed_by is distinct from old.executed_by then
    raise exception 'Reabre a tarefa antes de mudar quem a fez'
      using errcode = '42501';
  end if;

  admin := is_admin(old.space_id);
  if admin then
    return new;
  end if;

  -- W3: reabrir uma tarefa confirmada só o admin
  if old.status = 'done' and new.status <> 'done' and old.verified_at is not null then
    raise exception 'Só o admin reabre uma tarefa confirmada' using errcode = '42501';
  end if;
  -- W3: concluir uma tarefa com responsável só o responsável (ou o admin)
  if new.status = 'done' and old.status <> 'done'
     and old.assignee_id is not null and old.assignee_id is distinct from auth.uid() then
    raise exception 'Só o responsável conclui esta tarefa' using errcode = '42501';
  end if;
  -- N2: um prazo que já passou só o admin o muda
  if new.due_at is distinct from old.due_at
     and old.due_at is not null and old.due_at < now() then
    raise exception 'Só o admin muda um prazo que já passou' using errcode = '42501';
  end if;

  if new.conceived_by is distinct from old.conceived_by then
    raise exception 'Só admins mudam quem concebeu uma tarefa' using errcode = '42501';
  end if;
  if new.rule_id is distinct from old.rule_id then
    raise exception 'Só a Luma liga uma tarefa a uma regra' using errcode = '42501';
  end if;
  if new.executed_by is distinct from old.executed_by then
    raise exception 'Só admins mudam quem fez uma tarefa' using errcode = '42501';
  end if;
  if new.completed_at is distinct from old.completed_at then
    raise exception 'A data de conclusão é automática' using errcode = '42501';
  end if;
  if new.due_at is distinct from old.due_at
     and (old.status = 'done' or new.status = 'done') then
    raise exception 'O prazo não muda numa tarefa concluída' using errcode = '42501';
  end if;
  return new;
end $$;
revoke all on function public.guard_task_update() from public, anon, authenticated;

-- ===== protect_task_points e protect_task_assignment (N8) =====
create or replace function public.protect_task_points() returns trigger
language plpgsql set search_path = public as $$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;
  if not is_admin(new.space_id) and new.points is distinct from old.points then
    raise exception 'Só admins alteram os pontos de uma tarefa';
  end if;
  return new;
end $$;
alter function public.protect_task_points() security invoker;
revoke all on function public.protect_task_points() from public, anon, authenticated;

create or replace function public.protect_task_assignment() returns trigger
language plpgsql set search_path = public as $$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;
  if not is_admin(new.space_id)
     and (new.assignee_id is distinct from old.assignee_id
          or new.planned_by is distinct from old.planned_by) then
    raise exception 'Só admins alteram a atribuição de uma tarefa';
  end if;
  return new;
end $$;
alter function public.protect_task_assignment() security invoker;
revoke all on function public.protect_task_assignment() from public, anon, authenticated;

-- ===== verify_task (B1 10/12, decisão 28) =====
create or replace function public.verify_task(p_task uuid) returns void
language plpgsql security definer set search_path = public as $$
declare t tasks;
begin
  select * into t from tasks where id = p_task for update;
  if not found or not is_member(t.space_id) then raise exception 'Tarefa inválida'; end if;
  -- quem confirma tem de ver a tarefa (a mesma regra do tasks_select)
  if not (can_see(t.space_id, 'others_tasks') or t.created_by = auth.uid()
          or t.assignee_id = auth.uid()) then
    raise exception 'Não podes confirmar uma tarefa que não vês' using errcode = '42501';
  end if;
  if t.status <> 'done' then raise exception 'A tarefa ainda não está concluída'; end if;
  if t.verified_at is not null then raise exception 'Já confirmada'; end if;
  -- ninguém confirma a própria tarefa sozinho, nem o admin
  if t.executed_by = auth.uid() then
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
revoke all on function public.verify_task(uuid) from public, anon;
grant execute on function public.verify_task(uuid) to authenticated;

-- ===== adjust_points (M2) =====
create or replace function public.adjust_points(p_space uuid, p_user uuid, p_points int, p_note text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_admin(p_space) then raise exception 'Só admins'; end if;
  if not exists (select 1 from space_members where space_id = p_space and user_id = p_user) then
    raise exception 'Só se ajustam pontos de membros do espaço' using errcode = '42501';
  end if;
  if p_points is null or p_points = 0 or p_points not between -10000 and 10000 then
    raise exception 'O ajuste tem de estar entre -10000 e 10000 e não pode ser 0'
      using errcode = '22023';
  end if;
  if trim(coalesce(p_note, '')) = '' then
    raise exception 'O ajuste precisa de uma nota' using errcode = '22023';
  end if;
  insert into points_events (space_id, user_id, reason, points, note, created_by)
  values (p_space, p_user, 'manual_adjust', p_points, trim(p_note), auth.uid());
end $$;
revoke all on function public.adjust_points(uuid, uuid, int, text) from public, anon;
grant execute on function public.adjust_points(uuid, uuid, int, text) to authenticated;

-- ===== luma_propose (M7 com S8) =====
create or replace function public.luma_propose(p_space uuid, p_start date, p_end date)
returns uuid language plpgsql security definer set search_path = public as $$
declare pid uuid; r task_rules; d date; who uuid; n int; idx int;
begin
  if not is_admin(p_space) then raise exception 'Só admins'; end if;
  if p_start is null or p_end is null or p_end < p_start or p_end - p_start > 30 then
    raise exception 'O período de uma proposta vai de 1 a 31 dias' using errcode = '22023';
  end if;
  -- serializa pedidos em paralelo no mesmo espaço
  perform 1 from spaces where id = p_space for update;
  if exists (select 1 from luma_proposals where space_id = p_space and status = 'pending') then
    raise exception 'Já há uma proposta pendente neste espaço' using errcode = '23505';
  end if;
  if exists (select 1 from luma_proposals where space_id = p_space and status = 'approved'
              and period_start <= p_end and period_end >= p_start) then
    raise exception 'O período sobrepõe-se a uma proposta já aprovada' using errcode = '23505';
  end if;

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
revoke all on function public.luma_propose(uuid, date, date) from public, anon;
grant execute on function public.luma_propose(uuid, date, date) to authenticated;

-- ===== space_dashboard (B3) =====
create or replace function public.space_dashboard(p_space uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := auth.uid(); all_tasks boolean;
begin
  if not is_member(p_space) then raise exception 'Não és membro deste espaço'; end if;
  all_tasks := can_see(p_space, 'others_tasks');   -- admins: sempre true
  return jsonb_build_object(
    -- contagens por zona e estado; zone_id null = tarefas sem zona
    'zones', (select coalesce(jsonb_agg(jsonb_build_object(
                'zone_id', z.zone_id, 'name', z.name,
                'todo', z.todo, 'in_progress', z.in_progress,
                'done', z.done, 'cancelled', z.cancelled) order by z.sort_order, z.name), '[]'::jsonb)
              from (
                select zn.id as zone_id, zn.name, zn.sort_order,
                       count(t.id) filter (where t.status = 'todo') as todo,
                       count(t.id) filter (where t.status = 'in_progress') as in_progress,
                       count(t.id) filter (where t.status = 'done') as done,
                       count(t.id) filter (where t.status = 'cancelled') as cancelled
                  from zones zn
                  left join tasks t on t.zone_id = zn.id
                   and (all_tasks or t.assignee_id = me or t.created_by = me)
                 where zn.space_id = p_space
                 group by zn.id
                union all
                select null, null, 2147483647,
                       count(*) filter (where status = 'todo'),
                       count(*) filter (where status = 'in_progress'),
                       count(*) filter (where status = 'done'),
                       count(*) filter (where status = 'cancelled')
                  from tasks t
                 where t.space_id = p_space and t.zone_id is null
                   and (all_tasks or t.assignee_id = me or t.created_by = me)
              ) z),
    'shopping_needed', (select count(*) from shopping_items
                         where space_id = p_space and status = 'needed'),
    -- total coletivo: só o agregado, sem detalhe por pessoa
    -- B3: com 2 membros, total menos os meus pontos dava os do outro; só com 3 ou mais
    'points_total', case when (select count(*) from space_members where space_id = p_space) >= 3
                      then (select coalesce(sum(points), 0)::int from points_events
                             where space_id = p_space)
                      else null end,
    -- ranking: só quem fez opt-in
    'ranking', (select coalesce(jsonb_agg(jsonb_build_object('user_id', r.user_id,
                                          'display_name', coalesce(nullif(btrim(p.display_name), ''), 'Membro'),
                                          'total', r.total)
                                          order by r.total desc, r.user_id), '[]'::jsonb)
                  from (select m.user_id, coalesce(sum(e.points), 0)::int as total
                          from space_members m
                          left join points_events e on e.space_id = m.space_id and e.user_id = m.user_id
                         where m.space_id = p_space and m.show_in_ranking
                         group by m.user_id) r
                  left join profiles p on p.id = r.user_id),
    -- saldos de todos só com can_see_expenses (admins: sempre); senão null
    'balances', case when can_see(p_space, 'expenses') then
                  (select coalesce(jsonb_agg(jsonb_build_object('user_id', b.user_id,
                                     'display_name', case
                                       when p.id is null then 'Membro removido'
                                       else coalesce(nullif(btrim(p.display_name), ''), 'Membro')
                                     end,
                                     'balance_cents', b.balance_cents) order by b.user_id), '[]'::jsonb)
                     from (select user_id, sum(delta)::bigint as balance_cents from (
                             select paid_by as user_id, amount_cents as delta from expenses where space_id = p_space
                             union all select user_id, -amount_cents from expense_shares where space_id = p_space
                             union all select from_user, amount_cents from settlements where space_id = p_space
                             union all select to_user, -amount_cents from settlements where space_id = p_space
                           ) x group by user_id) b
                     left join profiles p on p.id = b.user_id)
                else null end);
end $$;
revoke all on function public.space_dashboard(uuid) from public, anon;
grant execute on function public.space_dashboard(uuid) to authenticated;
