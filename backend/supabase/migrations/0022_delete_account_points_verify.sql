-- 0022: correções dos achados G1, G2 e G3 (revisão de 23/12/2026)
--
-- G1 (alta): ao apagar a conta de quem é simultaneamente assignee_id e
-- executed_by da mesma tarefa, as duas FKs ON DELETE SET NULL corriam em
-- separado depois de space_members já ter saído em cascata, fazendo
-- validate_task() falhar com P0001. Agora handle_user_deleted() solta ambos os
-- campos na mesma instrução antes da cascata, e validate_task() só verifica a
-- pertença de assignee_id/executed_by quando a coluna é inserida ou alterada.
--
-- G2 (média): points_total no space_dashboard somava pontos de quem não tinha
-- opt-in (show_in_ranking = false), permitindo deduzir pontos privados por
-- points_total menos soma do ranking. Agora points_total soma apenas os eventos
-- de membros atuais com show_in_ranking = true (mantendo null com menos de 3
-- membros).
--
-- G3 (baixa): verify_task() numa tarefa concluída cujo executor apagou a conta
-- (executed_by is null) falhava com erro técnico 23502 ao inserir em
-- points_events. Agora devolve erro de negócio claro (22023).

-- 1. G1: handle_user_deleted() solta assignee_id e executed_by na mesma instrução
create or replace function public.handle_user_deleted() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_space_id uuid;
  v_next_owner uuid;
begin
  -- Soltar a pessoa das tarefas numa só instrução antes da cascata de space_members
  update public.tasks
     set assignee_id = case when assignee_id = old.id then null else assignee_id end,
         executed_by = case when executed_by = old.id then null else executed_by end
   where assignee_id = old.id or executed_by = old.id;

  -- Desativar regras fixas da Luma atribuídas a este utilizador para não violar o check
  update public.task_rules
     set active = false, fixed_user_id = null
   where fixed_user_id = old.id and mode = 'fixed';

  perform set_config('lumina.owner_handover', 'on', true);
  begin
    for v_space_id in
      select space_id
        from public.space_members
       where user_id = old.id and relationship = 'owner'
    loop
      -- 1ª prioridade: primeiro membro atual adicionado pelo owner
      select user_id into v_next_owner
        from public.space_members
       where space_id = v_space_id
         and user_id <> old.id
         and added_by = old.id
       order by joined_at asc, user_id asc
       limit 1;

      -- 2ª prioridade (pendente 30): membro atual mais antigo
      if v_next_owner is null then
        select user_id into v_next_owner
          from public.space_members
         where space_id = v_space_id
           and user_id <> old.id
         order by joined_at asc, user_id asc
         limit 1;
      end if;

      if v_next_owner is not null then
        update public.space_members
           set relationship = 'owner', role = 'admin'
         where space_id = v_space_id and user_id = v_next_owner;

        delete from public.space_members
         where space_id = v_space_id and user_id = old.id;
      else
        -- Sem mais ninguém no espaço: o espaço é apagado com a conta
        delete from public.spaces where id = v_space_id;
      end if;
    end loop;

    -- Limpar added_by dentro da janela (evita que ON DELETE SET NULL dispare guard_owner sobre o novo owner)
    update public.space_members set added_by = null where added_by = old.id;
  exception when others then
    perform set_config('lumina.owner_handover', '', true);
    raise;
  end;
  perform set_config('lumina.owner_handover', '', true);

  return old;
end $$;
revoke all on function public.handle_user_deleted() from public, anon, authenticated;

-- 2. G1 (defesa em profundidade): validate_task() só valida pertença quando a coluna muda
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
  if (new.assignee_id is not null
      and (tg_op = 'INSERT' or new.assignee_id is distinct from old.assignee_id or new.space_id is distinct from old.space_id)
      and not exists (select 1 from space_members
        where space_id = new.space_id and user_id = new.assignee_id))
  or (new.executed_by is not null
      and (tg_op = 'INSERT' or new.executed_by is distinct from old.executed_by or new.space_id is distinct from old.space_id)
      and not exists (select 1 from space_members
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

-- 3. G2: space_dashboard() soma no points_total apenas membros com opt-in no ranking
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
    -- total coletivo: só com 3 ou mais membros e somando apenas quem fez opt-in no ranking (G2 / B3)
    'points_total', case when (select count(*) from space_members where space_id = p_space) >= 3
                      then (select coalesce(sum(e.points), 0)::int
                              from points_events e
                              join space_members m
                                on m.space_id = e.space_id and m.user_id = e.user_id
                             where e.space_id = p_space and m.show_in_ranking)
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

-- 4. G3: verify_task() devolve erro claro (22023) quando a tarefa concluída não tem executor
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
  if t.executed_by is null then
    raise exception 'A tarefa concluída não tem executor, reabre-a' using errcode = '22023';
  end if;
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
