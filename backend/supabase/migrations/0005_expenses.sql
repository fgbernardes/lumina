create type split_method as enum ('equal', 'shares', 'exact');

-- Despesas
create table public.expenses (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 120),
  amount_cents bigint not null check (amount_cents > 0),
  currency char(3) not null default 'EUR',
  paid_by uuid not null references auth.users(id),
  split split_method not null default 'equal',
  spent_at date not null default current_date,
  shopping_item_id uuid references public.shopping_items(id) on delete set null,
  task_id uuid references public.tasks(id) on delete set null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);
create index on public.expenses (space_id, spent_at);

-- Partes de cada participante
create table public.expense_shares (
  expense_id uuid not null references public.expenses(id) on delete cascade,
  space_id uuid not null references public.spaces(id) on delete cascade,
  user_id uuid not null references auth.users(id),
  weight numeric(8,2) not null default 1 check (weight > 0),  -- usado em 'shares'
  amount_cents bigint not null check (amount_cents >= 0),
  primary key (expense_id, user_id)
);
create index on public.expense_shares (space_id, user_id);

-- Acertos entre membros
create table public.settlements (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  from_user uuid not null references auth.users(id),
  to_user uuid not null references auth.users(id),
  amount_cents bigint not null check (amount_cents > 0),
  settled_at timestamptz not null default now(),
  created_by uuid not null references auth.users(id),
  check (from_user <> to_user)
);

-- Criar despesa com rateio (atómico)
-- p_participants: [{"user_id": "...", "weight": 2, "amount_cents": 500}]
create function public.create_expense(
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
  n := jsonb_array_length(p_participants);
  if n = 0 then raise exception 'A despesa precisa de participantes'; end if;
  if exists (select 1 from jsonb_array_elements(p_participants) e
             where not exists (select 1 from space_members
                               where space_id = p_space and user_id = (e->>'user_id')::uuid))
     or not exists (select 1 from space_members where space_id = p_space and user_id = p_paid_by)
  then raise exception 'Todos os envolvidos têm de ser membros'; end if;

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
            order by ((e->>'user_id')::uuid = p_paid_by), e->>'user_id'  -- pagador no fim
  loop
    i := i + 1;
    part := case p_split
      when 'exact' then p.exact
      when 'shares' then floor(p_amount * p.w / total_w)
      else floor(p_amount / n) end;
    if i = n and p_split <> 'exact' then part := p_amount - acc; end if;  -- resto dos cêntimos
    acc := acc + part;
    insert into expense_shares (expense_id, space_id, user_id, weight, amount_cents)
    values (eid, p_space, p.uid, p.w, coalesce(part, 0));
  end loop;

  if acc <> p_amount then raise exception 'As partes não somam o total'; end if;
  return eid;
end $$;

-- Saldos: positivo = tem a receber, negativo = deve
create view public.expense_balances with (security_invoker = true) as
  select space_id, user_id, sum(delta)::bigint as balance_cents from (
    select space_id, paid_by as user_id, amount_cents as delta from expenses
    union all select space_id, user_id, -amount_cents from expense_shares
    union all select space_id, from_user, amount_cents from settlements
    union all select space_id, to_user, -amount_cents from settlements
  ) x group by space_id, user_id;

-- RLS
alter table public.expenses enable row level security;
alter table public.expense_shares enable row level security;
alter table public.settlements enable row level security;

-- Com can_see_expenses: vê tudo. Sem: só aquilo em que está envolvido.
create policy expenses_select on public.expenses for select using (
  is_member(space_id) and (
    can_see(space_id, 'expenses') or paid_by = auth.uid()
    or exists (select 1 from expense_shares s
               where s.expense_id = expenses.id and s.user_id = auth.uid())));
create policy expenses_update on public.expenses for update
  using (is_admin(space_id) or created_by = auth.uid())
  with check (is_member(space_id));
create policy expenses_delete on public.expenses for delete
  using (is_admin(space_id) or created_by = auth.uid());
-- sem insert direto: só através de create_expense

create policy shares_select on public.expense_shares for select using (
  is_member(space_id) and (can_see(space_id, 'expenses') or user_id = auth.uid()));

create policy settlements_select on public.settlements for select using (
  is_member(space_id) and (can_see(space_id, 'expenses')
    or from_user = auth.uid() or to_user = auth.uid()));
create policy settlements_insert on public.settlements for insert with check (
  is_member(space_id) and created_by = auth.uid()
  and (from_user = auth.uid() or to_user = auth.uid() or is_admin(space_id)));
create policy settlements_delete on public.settlements for delete
  using (is_admin(space_id) or created_by = auth.uid());

-- Saldo real do próprio, independente da visibilidade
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
