-- 0013: fecha o dinheiro das despesas depois de criadas (R-01 c, C1 da
-- auditoria do Claude de 10/12/2026) e a soma do rateio exato (N1 da
-- auditoria de 13/12/2026).
--
-- C1: a política expenses_update deixa quem criou (ou o admin) mudar a linha
-- toda, por isso o criador podia mudar o valor, quem pagou, o espaço, o tipo
-- de rateio ou a moeda e mexer nos saldos de todos. As partes
-- (expense_shares) ficavam iguais, e os saldos do espaço deixavam de somar
-- zero. Com privilégios por coluna, por update direto só se mudam o título e
-- a data, para toda a gente (admin incluído). Para corrigir um valor, apaga-se
-- a despesa e cria-se outra. A política expenses_update fica como está (quem
-- pode editar a linha), os privilégios dizem que colunas.
--
-- N1: no rateio exato, um participante sem amount_cents punha o acumulado a
-- null e a verificação «As partes não somam o total» era saltada (a parte em
-- falta ficava 0). Agora cada participante leva um valor, a verificação final
-- usa «is distinct from», e p_participants tem de ser uma lista.

revoke update on public.expenses from anon, authenticated;
grant update (title, spent_at) on public.expenses to authenticated;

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
    values (eid, p_space, p.uid, p.w, part);
  end loop;

  if acc is distinct from p_amount then raise exception 'As partes não somam o total'; end if;
  return eid;
end $$;
