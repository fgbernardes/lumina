-- 0023: endurecimento das funções SECURITY DEFINER (Fase 2)
-- Resultado da auditoria completa às 19 funções SECURITY DEFINER executáveis
-- por authenticated (ver docs/SECURITY_DEFINER_AUDIT.md).
--
-- SD-1 (create_expense): valida que p_shopping_item e p_task pertencem a p_space
--   (fecha fuga de isolamento entre espaços e oráculo de UUIDs) e exige pesos > 0
--   em modo shares antes do cálculo de total_w (evita divisão por zero 22012).
-- SD-2 (accept_invite): valida auth.uid() logo no início com erro 28000 (fecha
--   oráculo de tokens sem sessão) e não consome o convite (accepted_at) quando
--   quem chama já é membro do espaço.
-- SD-3 (set_my_ranking): valida auth.uid() (28000) e p_show is not null (22023).

-- 1. SD-1: create_expense
create or replace function public.create_expense(
  p_space uuid, p_title text, p_amount bigint, p_paid_by uuid,
  p_split split_method, p_participants jsonb,
  p_spent_at date default current_date,
  p_shopping_item uuid default null, p_task uuid default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  eid uuid; n int; total_w numeric; acc bigint := 0; i int := 0;
  p record; part bigint;
begin
  if not is_member(p_space) then raise exception 'Não és membro deste espaço'; end if;
  if p_shopping_item is not null
     and not exists (select 1 from shopping_items
                      where id = p_shopping_item and space_id = p_space) then
    raise exception 'Item de compras inválido para este espaço' using errcode = '22023';
  end if;
  if p_task is not null
     and not exists (select 1 from tasks
                      where id = p_task and space_id = p_space) then
    raise exception 'Tarefa inválida para este espaço' using errcode = '22023';
  end if;
  if jsonb_typeof(p_participants) is distinct from 'array' then
    raise exception 'A despesa precisa de participantes';
  end if;
  n := jsonb_array_length(p_participants);
  if n = 0 then raise exception 'A despesa precisa de participantes'; end if;
  if exists (select 1 from jsonb_array_elements(p_participants) e
             where not exists (select 1 from space_members
                               where space_id = p_space and user_id = (e->>'user_id')::uuid))
     or not exists (select 1 from space_members where space_id = p_space and user_id = p_paid_by)
  then raise exception 'Todos os envolvidos têm de ser membros'; end if;
  if p_split = 'exact' and exists (select 1 from jsonb_array_elements(p_participants) e
                                   where e->>'amount_cents' is null) then
    raise exception 'No rateio exato cada participante leva um valor';
  end if;
  if p_split = 'shares' and exists (select 1 from jsonb_array_elements(p_participants) e
                                    where coalesce((e->>'weight')::numeric, 1) <= 0) then
    raise exception 'Os pesos têm de ser maiores do que zero' using errcode = '22023';
  end if;

  insert into expenses (space_id, title, amount_cents, paid_by, split, spent_at,
                        shopping_item_id, task_id, created_by)
  values (p_space, p_title, p_amount, p_paid_by, p_split, p_spent_at,
          p_shopping_item, p_task, auth.uid())
  returning id into eid;

  select sum(coalesce((e->>'weight')::numeric, 1)) into total_w
    from jsonb_array_elements(p_participants) e;

  for p in select (e->>'user_id')::uuid as uid,
                  coalesce((e->>'weight')::numeric, 1) as w,
                  (e->>'amount_cents')::bigint as exact
             from jsonb_array_elements(p_participants) e
            order by ((e->>'user_id')::uuid = p_paid_by), e->>'user_id'
  loop
    i := i + 1;
    part := case p_split
      when 'exact' then p.exact
      when 'shares' then floor(p_amount * p.w / total_w)
      else floor(p_amount / n) end;
    if i = n and p_split <> 'exact' then part := p_amount - acc; end if;
    acc := acc + part;
    insert into expense_shares (expense_id, space_id, user_id, weight, amount_cents)
    values (eid, p_space, p.uid, p.w, part);
  end loop;

  if acc is distinct from p_amount then raise exception 'As partes não somam o total'; end if;
  return eid;
end $$;

revoke all on function public.create_expense(uuid, text, bigint, uuid, split_method, jsonb, date, uuid, uuid) from public, anon;
grant execute on function public.create_expense(uuid, text, bigint, uuid, split_method, jsonb, date, uuid, uuid) to authenticated;

-- 2. SD-2: accept_invite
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
  if not found then raise exception 'Convite inválido ou expirado'; end if;
  insert into space_members (space_id, user_id, role, relationship, added_by)
  values (inv.space_id, v_uid, inv.role, inv.relationship, inv.invited_by)
  on conflict do nothing;
  get diagnostics v_inserted = row_count;
  if v_inserted > 0 then
    update space_invites set accepted_at = now() where id = inv.id;
  end if;
  return inv.space_id;
end $$;

revoke all on function public.accept_invite(text) from public, anon;
grant execute on function public.accept_invite(text) to authenticated;

-- 3. SD-3: set_my_ranking
create or replace function public.set_my_ranking(p_space uuid, p_show boolean) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Sessão necessária' using errcode = '28000';
  end if;
  if p_show is null then
    raise exception 'Valor inválido para show_in_ranking' using errcode = '22023';
  end if;
  update space_members set show_in_ranking = p_show
   where space_id = p_space and user_id = v_uid;
  if not found then raise exception 'Não és membro deste espaço'; end if;
end $$;

revoke all on function public.set_my_ranking(uuid, boolean) from public, anon;
grant execute on function public.set_my_ranking(uuid, boolean) to authenticated;
