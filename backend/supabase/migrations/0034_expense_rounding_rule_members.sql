-- 0034: correções da Parte B da revisão do Gemini de 25/12/2026 (GB-02, GB-04 e GB-06)
--
-- GB-02: no rateio igual e por partes, os cêntimos do arredondamento caíam todos
--   em quem pagou. Passam a ser distribuídos pelos maiores restos, com um desvio
--   máximo de 1 cêntimo por pessoa. As despesas já gravadas não mudam.
-- GB-04: a app trocava os membros da rotação com dois pedidos (apagar, inserir).
--   Se o segundo falhasse, a regra ficava ativa e sem ninguém. A troca passa a
--   ser uma só chamada, que ou acontece toda ou não acontece.
-- GB-06: decisão do Filipe de 25/12/2026, cancelar ou apagar uma compra que veio
--   de um material tira o «Em falta» desse material. No sentido contrário já era
--   assim (sync_supply_to_shopping).

create or replace function public.create_expense(
  p_space uuid, p_title text, p_amount bigint, p_paid_by uuid,
  p_split split_method, p_participants jsonb,
  p_spent_at date default current_date,
  p_shopping_item uuid default null, p_task uuid default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  eid uuid; n int; total_w numeric;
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

  if p_split = 'exact' then
    insert into expense_shares (expense_id, space_id, user_id, weight, amount_cents)
    select eid, p_space, (e->>'user_id')::uuid,
           coalesce((e->>'weight')::numeric, 1), (e->>'amount_cents')::bigint
      from jsonb_array_elements(p_participants) e;
  else
    -- Igual é um rateio por partes com o mesmo peso para todos.
    select sum(case when p_split = 'shares' then coalesce((e->>'weight')::numeric, 1) else 1 end)
      into total_w from jsonb_array_elements(p_participants) e;
    -- Maiores restos: cada um leva a parte inteira e os cêntimos que sobram vão,
    -- um a um, para quem perdeu mais. Em empate, primeiro para quem pagou.
    -- div e o resto exato evitam arredondamentos do numeric.
    insert into expense_shares (expense_id, space_id, user_id, weight, amount_cents)
    select eid, p_space, r.uid, r.w,
           r.base + case when r.pos <= p_amount - r.dado then 1 else 0 end
      from (
        select q.uid, q.w, q.base, sum(q.base) over () as dado,
               row_number() over (order by q.num - q.base * total_w desc,
                                           (q.uid = p_paid_by) desc, q.uid) as pos
          from (
            select s.uid, s.w, s.num, div(s.num, total_w) as base
              from (
                select (e->>'user_id')::uuid as uid,
                       coalesce((e->>'weight')::numeric, 1) as w,
                       p_amount * case when p_split = 'shares'
                                       then coalesce((e->>'weight')::numeric, 1) else 1 end as num
                  from jsonb_array_elements(p_participants) e
              ) s
          ) q
      ) r;
  end if;

  if (select sum(amount_cents) from expense_shares where expense_id = eid) is distinct from p_amount then
    raise exception 'As partes não somam o total';
  end if;
  return eid;
end $$;

revoke all on function public.create_expense(uuid, text, bigint, uuid, split_method, jsonb, date, uuid, uuid) from public, anon;
grant execute on function public.create_expense(uuid, text, bigint, uuid, split_method, jsonb, date, uuid, uuid) to authenticated;

-- SECURITY INVOKER: a política rmembers_admin continua a exigir que quem chama
-- seja admin e que cada pessoa seja membro do espaço da regra.
create function public.replace_task_rule_members(p_rule uuid, p_user_ids uuid[]) returns void
language plpgsql security invoker set search_path = public as $$
begin
  -- bloqueia a regra, para duas trocas em paralelo não se misturarem
  perform 1 from task_rules where id = p_rule and is_admin(space_id) for update;
  if not found then
    raise exception 'Só admins mudam quem entra na rotação' using errcode = '42501';
  end if;
  delete from task_rule_members where rule_id = p_rule;
  insert into task_rule_members (rule_id, user_id, position)
  select p_rule, u.id, u.ord - 1
    from unnest(coalesce(p_user_ids, '{}'::uuid[])) with ordinality as u(id, ord);
end $$;

revoke all on function public.replace_task_rule_members(uuid, uuid[]) from public, anon;
grant execute on function public.replace_task_rule_members(uuid, uuid[]) to authenticated;

-- «and is_missing» evita voltar a disparar sync_supply_to_shopping quando a
-- alteração já veio do material.
create or replace function public.shopping_bought_sync() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    if old.status = 'needed' and old.source_supply_id is not null then
      update task_supplies set is_missing = false
       where id = old.source_supply_id and space_id = old.space_id and is_missing;
    end if;
  elsif new.status in ('bought', 'cancelled') and new.status <> old.status
        and new.source_supply_id is not null then
    update task_supplies set is_missing = false
     where id = new.source_supply_id and space_id = new.space_id and is_missing;
  end if;
  return null;
end $$;

drop trigger shopping_bought_sync on public.shopping_items;
create trigger shopping_bought_sync after update or delete on public.shopping_items
  for each row execute function public.shopping_bought_sync();
