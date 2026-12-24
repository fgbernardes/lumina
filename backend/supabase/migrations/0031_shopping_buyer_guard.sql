-- 0031: quem comprou e quando são sempre do servidor (revisão do Claude de 24/12/2026)
-- Num update direto da API, qualquer membro podia escrever bought_by (dizer que
-- foi outra pessoa a comprar) e bought_at. Além disso, um item comprado que
-- voltava a needed guardava o comprador antigo, e a compra seguinte ficava em
-- nome dele por causa do coalesce em shopping_bought.
--
-- Nota sobre os convites (S1, 0025): continuam a caducar todos os convites
-- pendentes quando um admin sai ou é despromovido. Os admins leem os tokens uns
-- dos outros (política invites_admin), por isso caducar só os do próprio
-- deixava-o voltar com o convite de outro admin. O teste 0031 fixa isto.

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
  end if;

  return new;
end $$;
revoke all on function public.guard_shopping() from public, anon, authenticated;

create or replace function public.shopping_bought() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'bought' and old.status <> 'bought' then
    new.bought_at := now();
    new.bought_by := coalesce(auth.uid(), new.bought_by);
  elsif new.status <> 'bought' then
    -- Só um item comprado tem comprador e data
    new.bought_at := null;
    new.bought_by := null;
  end if;
  return new;
end $$;
revoke all on function public.shopping_bought() from public, anon, authenticated;
