-- 0024: R-01 h (M1, S10, A1 b, M3, B8, V1, S6 e W2)
-- Origens e autores em compras, moeda e teto em despesas e acertos,
-- validação de pesos no rateio e regras de eliminação de despesas e acertos.
-- Nota: M3 (p_shopping_item e p_task de outro espaço em create_expense) já foi
-- fechado na 0023 (SD-1) e mantém-se preservado aqui.

-- =========================================================================
-- 1. M1, S10 e A1 b: guarda de escrita direta em shopping_items
-- =========================================================================
create or replace function public.guard_shopping() returns trigger
language plpgsql security invoker set search_path = public as $$
begin
  -- Dentro de sync_supply_to_shopping (SECURITY DEFINER) ou migrações o
  -- current_user não é authenticated nem anon, por isso a sincronização passa.
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.added_by is not null and new.added_by <> auth.uid() then
      raise exception 'O autor do item de compras tem de ser o utilizador autenticado'
        using errcode = '42501';
    end if;
    new.added_by := auth.uid();

    if new.source_task_id is not null or new.source_supply_id is not null then
      raise exception 'A origem do item de compras não pode ser escrita manualmente'
        using errcode = '42501';
    end if;

    if new.status <> 'needed' or new.bought_at is not null or new.bought_by is not null then
      raise exception 'Um item de compras novo nasce sempre por comprar'
        using errcode = '22023';
    end if;

    new.created_at := now();
  elsif tg_op = 'UPDATE' then
    if new.space_id is distinct from old.space_id then
      raise exception 'Um item de compras não pode mudar de espaço'
        using errcode = '42501';
    end if;

    if new.added_by is distinct from old.added_by
       or new.source_task_id is distinct from old.source_task_id
       or new.source_supply_id is distinct from old.source_supply_id then
      raise exception 'O autor e a origem do item de compras são imutáveis'
        using errcode = '42501';
    end if;
  end if;

  return new;
end $$;

revoke all on function public.guard_shopping() from public, anon, authenticated;

create trigger guard_shopping before insert or update on public.shopping_items
  for each row execute function public.guard_shopping();

comment on function public.guard_shopping() is
  'Guarda de compras (0024, R-01 h: M1, S10, A1 b). SECURITY INVOKER: num insert/update direto da API o current_user é authenticated; dentro de sync_supply_to_shopping (SECURITY DEFINER) é o dono das funções e passa.';

-- =========================================================================
-- 2. B8: expenses.currency só aceita EUR por agora
-- =========================================================================
alter table public.expenses
  add constraint expenses_currency_eur check (currency = 'EUR');

-- =========================================================================
-- 3. V1 (decisão 17): teto de 100000000 cêntimos (1 000 000 EUR)
-- =========================================================================
alter table public.expenses
  add constraint expenses_amount_max check (amount_cents <= 100000000);

alter table public.settlements
  add constraint settlements_amount_max check (amount_cents <= 100000000);

-- =========================================================================
-- 4. S6 (+ M3 / SD-1 preservado): validação dos pesos do rateio em create_expense
-- =========================================================================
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
  if p_split = 'shares' and exists (
    select 1 from jsonb_array_elements(p_participants) e
    where coalesce((e->>'weight')::numeric, 1) <= 0
  ) then
    raise exception 'Os pesos têm de ser maiores do que zero' using errcode = '22023';
  end if;
  if exists (
    select 1 from jsonb_array_elements(p_participants) e
    where (p_split = 'shares' or e->>'weight' is not null)
      and not (
        coalesce((e->>'weight')::numeric, 1) between 0.01 and 999999.99
        and round(coalesce((e->>'weight')::numeric, 1), 2) = coalesce((e->>'weight')::numeric, 1)
      )
  ) then
    raise exception 'O peso do rateio tem de estar entre 0,01 e 999999,99 com até 2 casas decimais'
      using errcode = '22023';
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

-- =========================================================================
-- 5. W2 (decisão 31): apagar despesas e acertos
-- =========================================================================
drop policy if exists expenses_delete on public.expenses;
create policy expenses_delete on public.expenses for delete
  using (
    is_member(space_id)
    and (is_admin(space_id) or (created_by = auth.uid() and paid_by = auth.uid()))
  );

drop policy if exists settlements_delete on public.settlements;
create policy settlements_delete on public.settlements for delete
  using (is_member(space_id) and is_admin(space_id));
