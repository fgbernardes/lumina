-- 0032: J5 (F2 e TRUNCATE) e J6 (R-10 nas compras).
-- Revisão do Claude de 24/12/2026 (v2). Decisão do Filipe sobre a J6 (25/12/2026):
-- mantém-se o R-10, só um admin ou quem adicionou o item o cancela ou edita;
-- os outros membros só marcam como comprado ou por comprar.

-- =========================================================================
-- 1. J5 (F2): um admin só altera o nome do espaço
-- =========================================================================
-- A política spaces_update deixa qualquer admin alterar a linha toda, por isso
-- um admin convidado conseguia trocar created_by, created_at, kind ou id.
-- A app só atualiza o nome (my_spaces_repository.dart), logo basta dar UPDATE
-- na coluna name.
revoke update on public.spaces from authenticated;
grant update (name) on public.spaces to authenticated;

-- =========================================================================
-- 2. J5: TRUNCATE não passa pela RLS, por isso sai de authenticated e anon
-- =========================================================================
-- A 0026 já tirou o TRUNCATE das tabelas que só se escrevem por funções, mas
-- as restantes ainda o davam a authenticated.
revoke truncate on all tables in schema public from authenticated, anon;

-- =========================================================================
-- 3. J6 (R-10): guarda de compras no UPDATE
-- =========================================================================
-- Mantém todas as verificações da 0031 e junta a regra do R-10. Continua
-- SECURITY INVOKER: num update direto da API o current_user é authenticated;
-- dentro de sync_supply_to_shopping (SECURITY DEFINER) é o dono da função e
-- a sincronização da tarefa passa, como antes.
create or replace function public.guard_shopping() returns trigger
language plpgsql security invoker set search_path = public as $$
begin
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

    -- Corre antes do shopping_bought (ordem alfabética dos triggers), por isso
    -- aqui só se vê o que o cliente escreveu
    if new.bought_by is distinct from old.bought_by
       or new.bought_at is distinct from old.bought_at then
      raise exception 'Quem comprou e quando são preenchidos automaticamente'
        using errcode = '42501';
    end if;

    -- R-10: quem não é admin nem adicionou o item só alterna o estado entre
    -- por comprar e comprado. Se quem adicionou apagou a conta, added_by fica
    -- a null e só um admin edita ou cancela.
    if not (coalesce(old.added_by = auth.uid(), false)
            or coalesce(public.is_admin(old.space_id), false)) then
      if old.status not in ('needed', 'bought')
         or new.status not in ('needed', 'bought')
         or new.id is distinct from old.id
         or new.name is distinct from old.name
         or new.quantity is distinct from old.quantity
         or new.unit is distinct from old.unit
         or new.created_at is distinct from old.created_at then
        raise exception 'Só um admin ou quem adicionou o item pode editá-lo ou cancelá-lo'
          using errcode = '42501';
      end if;
    end if;
  end if;

  return new;
end $$;
revoke all on function public.guard_shopping() from public, anon, authenticated;

comment on function public.guard_shopping() is
  'Guarda de compras (0024, 0031 e 0032). SECURITY INVOKER: num insert/update direto da API o current_user é authenticated; dentro de sync_supply_to_shopping (SECURITY DEFINER) é o dono das funções e passa. No UPDATE, a 0032 aplica o R-10: só admin ou quem adicionou edita ou cancela; os outros membros só alternam entre needed e bought.';
