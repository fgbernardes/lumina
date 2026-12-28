-- 0048: animais do espaço (bloco A2 do PLANO_LUMINA_2_0).
--
-- São do espaço, e não de uma pessoa: os animais que cada um desenha na sua
-- conta (avatars, 0042) ficam como estão. Todos os membros dão festas, brincam,
-- alimentam e mudam o animal de divisão. Só admins o criam, mudam ou retiram.
--
-- Um animal nunca adoece, foge ou morre. Não há aqui nenhum estado desses, nada
-- lhe acontece com o tempo e só sai se um admin o retirar. Se ninguém lhe ligar,
-- a app mostra-o a dormir, a partir das datas abaixo.
--
-- Não se guarda quem lhe deu atenção, por isso não há dados pessoais novos: a
-- exportação e o apagar conta não mudam.

create table public.space_animals (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  species text not null check (species in ('cao', 'gato')),
  name text not null check (length(btrim(name)) between 1 and 40),
  -- Sem divisão, a app escolhe onde o mostrar. Apagar a divisão não o apaga.
  zone_id uuid references public.zones(id) on delete set null,
  -- As mesmas peças e cores do editor (0042). Sem valor, usa o desenho de origem.
  recipe jsonb,
  petted_at timestamptz,
  played_at timestamptz,
  fed_at timestamptz,
  created_at timestamptz not null default now(),
  constraint space_animals_recipe_check check (
    recipe is null or (jsonb_typeof(recipe) = 'object'
      and coalesce(recipe ->> 'type' = 'animal' and recipe ->> 'species' = species, false)
      and length(recipe::text) <= 4000))
);
create index on public.space_animals (space_id);
create index on public.space_animals (zone_id);
comment on table public.space_animals is
  'Cães e gatos de cada espaço. As datas dizem quando tiveram atenção, e nunca de quem.';

create function public.validate_space_animal() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if new.zone_id is not null
     and not exists (select 1 from zones where id = new.zone_id and space_id = new.space_id) then
    raise exception 'A divisão não pertence a este espaço' using errcode = '22023';
  end if;
  if tg_op = 'INSERT' then
    -- Dois pedidos ao mesmo tempo contam um de cada vez.
    perform pg_advisory_xact_lock(hashtextextended('space_animals:' || new.space_id, 0));
    if (select count(*) from space_animals where space_id = new.space_id) >= 10 then
      raise exception 'Cada espaço tem no máximo 10 animais' using errcode = '23514';
    end if;
  end if;
  return new;
end $$;
revoke all on function public.validate_space_animal() from public, anon, authenticated;
create trigger validate_space_animal before insert or update of zone_id on public.space_animals
  for each row execute function public.validate_space_animal();

alter table public.space_animals enable row level security;
create policy space_animals_select on public.space_animals for select
  using (space_id in (select my_space_ids()));
create policy space_animals_insert on public.space_animals for insert with check (is_admin(space_id));
create policy space_animals_update on public.space_animals for update
  using (space_id in (select my_admin_space_ids())) with check (is_admin(space_id));
create policy space_animals_delete on public.space_animals for delete
  using (space_id in (select my_admin_space_ids()));
revoke all on table public.space_animals from public, anon, authenticated;
grant select, delete on table public.space_animals to authenticated;
-- As datas são do servidor, e a espécie e o espaço não mudam.
grant insert (id, space_id, species, name, zone_id, recipe) on table public.space_animals to authenticated;
grant update (name, zone_id, recipe) on table public.space_animals to authenticated;

-- =========================================================================
-- O que todos os membros podem fazer
-- =========================================================================
create function public.interact_with_animal(p_animal uuid, p_action text) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if p_action is null or p_action not in ('pet', 'play', 'feed') then
    raise exception 'Não é possível fazer isso com o animal' using errcode = '22023';
  end if;
  update space_animals
     set petted_at = case p_action when 'pet' then now() else petted_at end,
         played_at = case p_action when 'play' then now() else played_at end,
         fed_at = case p_action when 'feed' then now() else fed_at end
   where id = p_animal and is_member(space_id);
  if not found then
    raise exception 'Este animal não é de um espaço teu' using errcode = '42501';
  end if;
end $$;
revoke all on function public.interact_with_animal(uuid, text) from public, anon;
grant execute on function public.interact_with_animal(uuid, text) to authenticated;

-- Sem divisão (null), o animal volta a ficar onde a app escolher.
create function public.move_animal(p_animal uuid, p_zone uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  update space_animals set zone_id = p_zone where id = p_animal and is_member(space_id);
  if not found then
    raise exception 'Este animal não é de um espaço teu' using errcode = '42501';
  end if;
end $$;
revoke all on function public.move_animal(uuid, uuid) from public, anon;
grant execute on function public.move_animal(uuid, uuid) to authenticated;
