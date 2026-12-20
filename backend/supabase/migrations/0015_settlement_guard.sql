-- 0015: quem regista um acerto de contas (C2, com o S4)
-- Fecha o C2 da auditoria do Claude de 10/12/2026 (crítico, confirmado) com
-- as decisões do Filipe 16 (13/12, opção A) e 19 (S4, 14/12, opção A).
--
-- C2: a política settlements_insert (0005) aceitava from_user = auth.uid().
-- Quem devia dava a própria dívida como paga, sem o outro lado saber, e
-- nada obrigava as duas pessoas a serem do espaço: dava para limpar o saldo
-- com um "pagamento" a alguém de fora.
-- Agora regista o acerto quem recebe o dinheiro (to_user), ou um admin do
-- espaço. Não há estado nem ecrã novo; o diálogo da app muda no R-01 j.
--
-- S4: exigir que os dois lados sejam membros atuais deixava as dívidas de
-- quem sai do espaço sem forma de se acertarem. Cada lado tem de ser membro
-- atual, ou alguém que já teve movimentos no espaço: pagou uma despesa, tem
-- uma parte numa despesa, ou está num acerto.

-- SECURITY DEFINER é preciso: a política corre com a RLS de quem insere, e
-- um membro sem can_see_expenses não vê as despesas e os acertos dos outros.
-- Só responde a quem é membro do espaço, para ninguém de fora sondar quem lá
-- teve movimentos.
create or replace function public.belongs_or_belonged(p_space uuid, p_user uuid)
returns boolean
language sql stable security definer set search_path = public as $$
  select is_member(p_space) and (
       exists (select 1 from space_members
                where space_id = p_space and user_id = p_user)
    or exists (select 1 from expenses
                where space_id = p_space and paid_by = p_user)
    or exists (select 1 from expense_shares
                where space_id = p_space and user_id = p_user)
    or exists (select 1 from settlements
                where space_id = p_space
                  and (from_user = p_user or to_user = p_user)));
$$;
comment on function public.belongs_or_belonged(uuid, uuid) is
  'Verdadeiro se p_user é membro de p_space ou já lá teve movimentos (despesa paga, parte numa despesa ou acerto). Só responde a membros do espaço. Usada pela política settlements_insert (C2 e S4, 0015).';

revoke all on function public.belongs_or_belonged(uuid, uuid) from public, anon;
grant execute on function public.belongs_or_belonged(uuid, uuid) to authenticated;

drop policy if exists settlements_insert on public.settlements;
create policy settlements_insert on public.settlements for insert with check (
  is_member(space_id)
  and created_by = auth.uid()
  -- C2: regista quem recebe, ou um admin do espaço
  and (to_user = auth.uid() or is_admin(space_id))
  -- S4: os dois lados são do espaço, ou já lá tiveram movimentos
  and belongs_or_belonged(space_id, from_user)
  and belongs_or_belonged(space_id, to_user));
