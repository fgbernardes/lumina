-- 1) Referência explícita na política
create policy expenses_select on public.expenses for select using (
  is_member(space_id) and (
    can_see(space_id, 'expenses') or paid_by = auth.uid()
    or exists (select 1 from expense_shares s
               where s.expense_id = expenses.id and s.user_id = auth.uid())));

-- 2) Saldo real do próprio, independente da visibilidade
create function public.my_balance(p_space uuid) returns bigint
language sql stable security definer set search_path = public as $$
  select case when not is_member(p_space) then null else coalesce(sum(delta), 0)::bigint end
  from (
    select amount_cents as delta from expenses
     where space_id = p_space and paid_by = auth.uid()
    union all select -amount_cents from expense_shares
     where space_id = p_space and user_id = auth.uid()
    union all select amount_cents from settlements
     where space_id = p_space and from_user = auth.uid()
    union all select -amount_cents from settlements
     where space_id = p_space and to_user = auth.uid()
  ) x;
$$;