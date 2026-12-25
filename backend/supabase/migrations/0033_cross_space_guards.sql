-- 0033: correções da Parte A da revisão do Gemini de 25/12/2026 (GA-01 a GA-08)
-- Os oito achados foram reproduzidos num Postgres local antes de corrigir.
--
-- GA-01: um material não muda de tarefa nem de espaço, e a sincronização com as
--   compras só mexe em linhas do mesmo espaço.
-- GA-02: zonas, plantas e regras da Luma não mudam de espaço; space_dashboard e
--   luma_approve só juntam linhas do próprio espaço.
-- GA-03: um só owner por espaço (índice único) e handle_user_deleted com a mesma
--   ordem de bloqueio da transfer_ownership (0030).
-- GA-04: decisão do Filipe de 25/12/2026, depois de confirmada só o admin edita
--   ou apaga a tarefa. Cancelar e reabrir antes de confirmar fica como no R-04.
-- GA-05: um convite com email só serve a esse email, e um convite não se altera.
-- GA-06: apagar a conta limpa o email dessa pessoa nos convites.
-- GA-07: export_my_data só traz tarefas e compras de espaços onde ainda se está.
-- GA-08: modelo de planta, regra e quem planeou têm de ser do mesmo espaço.
--   conceived_by fica de fora de propósito: luma_approve copia-o da regra, e quem
--   criou a regra pode já ter saído do espaço.
--
-- Antes de aplicar numa base com dados: o índice space_members_one_owner_idx
-- falha se já houver um espaço com dois owners.

create function public.guard_task_supply_update() returns trigger
language plpgsql security invoker set search_path = public as $$
begin
  if current_user not in ('authenticated', 'anon') then return new; end if;
  if new.space_id is distinct from old.space_id or new.task_id is distinct from old.task_id then
    raise exception 'Um material não muda de tarefa nem de espaço' using errcode = '42501';
  end if;
  return new;
end $$;
revoke all on function public.guard_task_supply_update() from public, anon, authenticated;
create trigger guard_task_supply_update before update on public.task_supplies
  for each row execute function public.guard_task_supply_update();


create or replace function public.sync_supply_to_shopping() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.space_id <> (select space_id from tasks where id = new.task_id) then
    raise exception 'Item e tarefa pertencem a espaços diferentes';
  end if;
  if new.is_missing then
    insert into shopping_items
      (space_id, name, quantity, unit, source_task_id, source_supply_id, added_by)
    values (new.space_id, new.name, new.quantity, new.unit, new.task_id, new.id, auth.uid())
    on conflict (source_supply_id) do update
      set name = excluded.name,
          quantity = excluded.quantity,
          unit = excluded.unit,
          status = case when shopping_items.status in ('cancelled', 'bought')
                        then 'needed' else shopping_items.status end,
          bought_at = case when shopping_items.status in ('cancelled', 'bought')
                           then null else shopping_items.bought_at end,
          bought_by = case when shopping_items.status in ('cancelled', 'bought')
                           then null else shopping_items.bought_by end
      where shopping_items.space_id = new.space_id;
  elsif tg_op = 'UPDATE' and old.is_missing then
    update shopping_items set status = 'cancelled'
     where source_supply_id = new.id and space_id = new.space_id and status = 'needed';
  end if;
  return new;
end $$;

create or replace function public.shopping_bought_sync() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'bought' and old.status <> 'bought' and new.source_supply_id is not null then
    update task_supplies set is_missing = false where id = new.source_supply_id and space_id = new.space_id;
  end if;
  return null;
end $$;

create or replace function public.validate_zone() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' and (new.space_id is distinct from old.space_id
                           or new.floorplan_id is distinct from old.floorplan_id) then
    raise exception 'Uma zona não muda de espaço nem de planta' using errcode = '42501';
  end if;
  if new.space_id <> (select space_id from floorplans where id = new.floorplan_id) then
    raise exception 'Zona e planta pertencem a espaços diferentes';
  end if;
  if new.responsible_user_id is not null and not exists (
    select 1 from space_members
    where space_id = new.space_id and user_id = new.responsible_user_id) then
    raise exception 'O responsável tem de ser membro do espaço';
  end if;
  new.updated_at := now();
  return new;
end $$;

create or replace function public.validate_task_rule() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' and new.space_id is distinct from old.space_id then
    raise exception 'Uma regra não muda de espaço' using errcode = '42501';
  end if;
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

create function public.validate_floorplan() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' and new.space_id is distinct from old.space_id then
    raise exception 'Uma planta não muda de espaço' using errcode = '42501';
  end if;
  if new.template_id is not null and not exists (
    select 1 from floorplan_templates
     where id = new.template_id and (space_id is null or space_id = new.space_id)) then
    raise exception 'Modelo de planta inválido para este espaço' using errcode = '22023';
  end if;
  return new;
end $$;
revoke all on function public.validate_floorplan() from public, anon, authenticated;
create trigger validate_floorplan before insert or update on public.floorplans
  for each row execute function public.validate_floorplan();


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
                  left join tasks t on t.zone_id = zn.id and t.space_id = p_space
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

create or replace function public.luma_approve(p_proposal uuid) returns int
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
    from luma_proposal_items i
    join task_rules r on r.id = i.rule_id and r.space_id = p.space_id
    join space_members m on m.space_id = p.space_id and m.user_id = i.assignee_id
   where i.proposal_id = p_proposal;
  get diagnostics created = row_count;

  update task_rules r set rotation_index = r.rotation_index + x.cnt
    from (select i.rule_id, count(*) cnt
            from luma_proposal_items i
            join space_members m on m.space_id = p.space_id and m.user_id = i.assignee_id
           where i.proposal_id = p_proposal
           group by i.rule_id) x
   where r.id = x.rule_id and r.mode = 'rotation';

  update luma_proposals set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_proposal;
  return created;
end $$;

create unique index space_members_one_owner_idx on public.space_members (space_id)
  where relationship = 'owner';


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
       order by space_id
    loop
      -- mesma ordem de bloqueio da transfer_ownership (0030)
      perform 1 from public.spaces where id = v_space_id for update;
      perform 1 from public.space_members where space_id = v_space_id order by user_id for update;
      if not exists (select 1 from public.space_members
                      where space_id = v_space_id and user_id = old.id and relationship = 'owner') then
        continue;
      end if;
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
           set role = 'admin'
         where space_id = v_space_id and user_id = v_next_owner;

        delete from public.space_members
         where space_id = v_space_id and user_id = old.id;

        -- só agora, para nunca haver dois donos (índice único)
        update public.space_members
           set relationship = 'owner'
         where space_id = v_space_id and user_id = v_next_owner;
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

  -- o email dos convites é dado pessoal de quem apaga a conta
  update public.space_invites
     set email = null, expires_at = case when accepted_at is null then least(expires_at, now()) else expires_at end
   where lower(btrim(email)) = lower(btrim(old.email));

  return old;
end $$;

create or replace function public.export_my_data() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Sessão necessária' using errcode = '28000';
  end if;

  return jsonb_build_object(
    'exported_at', now(),
    'user_id', v_uid,
    'profile', (
      select coalesce(to_jsonb(p), '{}'::jsonb)
        from profiles p
       where p.id = v_uid
    ),
    'memberships', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'space_id', m.space_id,
            'space_name', s.name,
            'space_kind', s.kind,
            'role', m.role,
            'relationship', m.relationship,
            'show_in_ranking', m.show_in_ranking,
            'can_see_expenses', m.can_see_expenses,
            'can_see_others_tasks', m.can_see_others_tasks,
            'joined_at', m.joined_at
          ) order by m.joined_at
        ),
        '[]'::jsonb
      )
        from space_members m
        join spaces s on s.id = m.space_id
       where m.user_id = v_uid
    ),
    'tasks', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', t.id,
            'space_id', t.space_id,
            'title', t.title,
            'status', t.status,
            'points', t.points,
            'due_at', t.due_at,
            'completed_at', t.completed_at,
            'verified_at', t.verified_at,
            'created_by', t.created_by,
            'assignee_id', t.assignee_id,
            'executed_by', t.executed_by,
            'created_at', t.created_at
          ) order by t.created_at
        ),
        '[]'::jsonb
      )
        from tasks t
       where (t.created_by = v_uid or t.assignee_id = v_uid or t.executed_by = v_uid)
         and is_member(t.space_id)
    ),
    'shopping_items', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', si.id,
            'space_id', si.space_id,
            'name', si.name,
            'quantity', si.quantity,
            'unit', si.unit,
            'status', si.status,
            'added_by', si.added_by,
            'bought_by', si.bought_by,
            'bought_at', si.bought_at,
            'created_at', si.created_at
          ) order by si.created_at
        ),
        '[]'::jsonb
      )
        from shopping_items si
       where (si.added_by = v_uid or si.bought_by = v_uid)
         and is_member(si.space_id)
    ),
    'points_events', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', pe.id,
            'space_id', pe.space_id,
            'task_id', pe.task_id,
            'reason', pe.reason,
            'points', pe.points,
            'note', pe.note,
            'created_at', pe.created_at
          ) order by pe.created_at
        ),
        '[]'::jsonb
      )
        from points_events pe
       where pe.user_id = v_uid
    ),
    'expenses_paid_or_created', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', e.id,
            'space_id', e.space_id,
            'title', e.title,
            'amount_cents', e.amount_cents,
            'currency', e.currency,
            'paid_by', e.paid_by,
            'split', e.split,
            'spent_at', e.spent_at,
            'created_by', e.created_by,
            'created_at', e.created_at
          ) order by e.created_at
        ),
        '[]'::jsonb
      )
        from expenses e
       where e.paid_by = v_uid
          or e.created_by = v_uid
    ),
    'expense_shares', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'expense_id', es.expense_id,
            'space_id', es.space_id,
            'weight', es.weight,
            'amount_cents', es.amount_cents
          ) order by es.expense_id
        ),
        '[]'::jsonb
      )
        from expense_shares es
       where es.user_id = v_uid
    ),
    'settlements', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', st.id,
            'space_id', st.space_id,
            'from_user', st.from_user,
            'to_user', st.to_user,
            'amount_cents', st.amount_cents,
            'settled_at', st.settled_at,
            'created_by', st.created_by
          ) order by st.settled_at
        ),
        '[]'::jsonb
      )
        from settlements st
       where st.from_user = v_uid
          or st.to_user = v_uid
          or st.created_by = v_uid
    )
  );
end $$;

create or replace function public.accept_invite(p_token text) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  inv space_invites;
  v_inserted int;
begin
  if v_uid is null then
    raise exception 'Sessão necessária' using errcode = '28000';
  end if;
  select * into inv from space_invites
   where token = p_token and accepted_at is null and expires_at > now()
   for update;
  if not found then
    raise exception 'Convite inválido ou expirado';
  end if;
  if not exists (
    select 1 from space_members
     where space_id = inv.space_id
       and user_id = inv.invited_by
       and role = 'admin'
  ) then
    raise exception 'Convite inválido ou expirado';
  end if;
  if btrim(coalesce(inv.email, '')) <> '' and not exists (
    select 1 from auth.users u
     where u.id = v_uid and lower(btrim(u.email)) = lower(btrim(inv.email))) then
    raise exception 'Convite inválido ou expirado';
  end if;
  insert into space_members (space_id, user_id, role, relationship, added_by)
  values (inv.space_id, v_uid, inv.role, inv.relationship, inv.invited_by)
  on conflict do nothing;
  get diagnostics v_inserted = row_count;
  if v_inserted > 0 then
    update space_invites set accepted_at = now() where id = inv.id;
  end if;
  return inv.space_id;
end $$;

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
  if new.rule_id is not null
     and (tg_op = 'INSERT' or new.rule_id is distinct from old.rule_id)
     and not exists (select 1 from task_rules where id = new.rule_id and space_id = new.space_id) then
    raise exception 'A regra não pertence ao espaço' using errcode = '22023';
  end if;
  if new.planned_by is not null and (tg_op = 'INSERT' or new.planned_by is distinct from old.planned_by)
     and not exists (select 1 from space_members where space_id = new.space_id and user_id = new.planned_by) then
    raise exception 'Quem planeou tem de ser membro do espaço' using errcode = '22023';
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
  if old.verified_at is not null then
    raise exception 'Só o admin altera ou reabre uma tarefa confirmada' using errcode = '42501';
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

drop policy tasks_delete on public.tasks;
create policy tasks_delete on public.tasks for delete using (
  is_member(space_id) and (is_admin(space_id) or (created_by = auth.uid() and verified_at is null)));

-- A app cria e apaga convites, nunca os altera.
revoke update on public.space_invites from authenticated;
