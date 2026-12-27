-- 0040: cor por partes nos objetos (ADR-062) e plantas vivas (ADR-063),
-- decididas a 27/12/2026.
--
-- Cada objeto declara que partes mudam de cor e que cores cada parte aceita.
-- Uma parte sem cor guardada fica com a cor de origem. As listas são fechadas e
-- iguais às da app. Todas as chaves do catálogo que começam por 'plant' são
-- plantas: o vaso muda de cor, a folhagem não.

-- =========================================================================
-- Catálogo: mais 14 plantas
-- =========================================================================
alter table public.zone_objects drop constraint zone_objects_catalog_key_check;
alter table public.zone_objects add constraint zone_objects_catalog_key_check check (catalog_key in (
    'sofa_2', 'armchair', 'coffee_table', 'tv_stand', 'bookshelf', 'rug_round',
    'dining_table', 'chair', 'stove', 'counter', 'sink_kitchen', 'fridge',
    'dishwasher', 'bed_double', 'bed_single', 'nightstand', 'wardrobe', 'bathtub',
    'shower', 'toilet', 'basin', 'washer', 'laundry_basket', 'desk',
    'office_chair', 'filing_cabinet', 'plant_pot', 'floor_lamp', 'planter',
    'coat_rack', 'car', 'workbench', 'toolbox', 'bicycle', 'metal_shelf',
    'metal_cabinet', 'pallet', 'hand_truck',
    'plant_monstera', 'plant_ficus', 'plant_snake', 'plant_fern', 'plant_palm',
    'plant_cactus', 'plant_succulent', 'plant_aloe', 'plant_peace_lily',
    'plant_orchid', 'plant_lavender', 'plant_basil', 'plant_olive', 'plant_lemon'));

-- =========================================================================
-- Cor por partes
-- =========================================================================
-- Por exemplo {"fabric": "color_lavender", "cushions": "color_amber"}.
alter table public.zone_objects add column colors jsonb not null default '{}'
  check (jsonb_typeof(colors) = 'object');

create function public.validate_decor_colors() returns trigger
language plpgsql set search_path = public as $$
declare
  v_parts text[] := case
    when new.catalog_key like 'plant%' then '{pot}'
    when new.catalog_key in ('sofa_2', 'armchair') then '{fabric,cushions}'
    when new.catalog_key in ('bed_double', 'bed_single') then '{wood,headboard,fabric,cushions}'
    when new.catalog_key in ('dining_table', 'chair') then '{wood,seat}'
    when new.catalog_key = 'office_chair' then '{seat}'
    when new.catalog_key = 'rug_round' then '{fabric,accent}'
    when new.catalog_key = 'floor_lamp' then '{fabric}'
    when new.catalog_key = 'coat_rack' then '{wood,fabric}'
    when new.catalog_key in ('coffee_table', 'tv_stand', 'bookshelf', 'nightstand',
                             'laundry_basket', 'desk', 'workbench', 'pallet') then '{wood}'
    else '{body}'
  end;
  -- A madeira só aceita tons de madeira e três cores de tinta.
  v_wood constant text[] := '{color_wood_light,color_wood_honey,color_wood_dark,color_ivory,color_green,color_petrol}';
  v_any constant text[] := '{color_teal,color_green,color_petrol,color_ivory,color_amber,color_lavender}';
begin
  -- Se não for um objeto JSON, o check da coluna dá o erro a seguir.
  if jsonb_typeof(new.colors) = 'object' and exists (
    select 1 from jsonb_each_text(new.colors) c
     where c.key <> all (v_parts)
        or c.value is null
        or c.value <> all (case c.key when 'wood' then v_wood else v_any end)
  ) then
    raise exception 'Esta parte do objeto não aceita essa cor' using errcode = '23514';
  end if;
  return new;
end $$;
revoke all on function public.validate_decor_colors() from public, anon, authenticated;
create trigger validate_decor_colors before insert or update of catalog_key, colors
  on public.zone_objects for each row execute function public.validate_decor_colors();

-- =========================================================================
-- Plantas
-- =========================================================================
-- Fica numa tabela à parte porque quem trata das plantas são todos os membros,
-- e quem decora são só os admins. Assim regar também não conta como alteração
-- da divisão para quem a está a personalizar.
--
-- Uma planta murcha ao fim de 7 dias sem água. É uma conta que se faz ao ler
-- (watered_at), sem tarefas agendadas.
create table public.zone_plants (
  object_id uuid primary key references public.zone_objects(id) on delete cascade,
  space_id uuid not null references public.spaces(id) on delete cascade,
  size text not null default 'small' check (size in ('small', 'medium', 'large')),
  watered_at timestamptz not null default now(),
  resized_at timestamptz not null default now(),
  last_care text check (last_care in ('water', 'prune'))
);
create index on public.zone_plants (space_id);

create function public.validate_zone_plant() returns trigger
language plpgsql set search_path = public as $$
begin
  if not exists (select 1 from zone_objects
                  where id = new.object_id and space_id = new.space_id
                    and catalog_key like 'plant%') then
    raise exception 'Este objeto não é uma planta deste espaço' using errcode = '42501';
  end if;
  return new;
end $$;
revoke all on function public.validate_zone_plant() from public, anon, authenticated;
create trigger validate_zone_plant before insert on public.zone_plants
  for each row execute function public.validate_zone_plant();

-- A app só escreve last_care. O que a planta ganha com isso decide-se aqui.
create function public.care_for_plant() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.last_care = 'water' then
    if old.watered_at <= now() - interval '7 days' then
      -- Estava murcha: recupera, e o tempo para crescer volta ao início.
      new.resized_at := now();
    elsif old.size <> 'large' and old.resized_at <= now() - interval '14 days' then
      new.size := case old.size when 'small' then 'medium' else 'large' end;
      new.resized_at := now();
    end if;
    new.watered_at := now();
  elsif new.last_care = 'prune' then
    if old.size = 'small' then
      raise exception 'Uma planta jovem ainda não se poda' using errcode = '23514';
    end if;
    new.size := case old.size when 'large' then 'medium' else 'small' end;
    new.resized_at := now();
  end if;
  return new;
end $$;
revoke all on function public.care_for_plant() from public, anon, authenticated;
create trigger care_for_plant before update of last_care on public.zone_plants
  for each row execute function public.care_for_plant();

-- Uma planta acabada de colocar nasce jovem e regada.
create function public.start_zone_plant() returns trigger
language plpgsql set search_path = public as $$
begin
  insert into zone_plants (object_id, space_id) values (new.id, new.space_id)
  on conflict do nothing;
  return null;
end $$;
revoke all on function public.start_zone_plant() from public, anon, authenticated;
create trigger start_zone_plant after insert on public.zone_objects
  for each row when (new.catalog_key like 'plant%')
  execute function public.start_zone_plant();
create trigger start_zone_plant_on_change after update on public.zone_objects
  for each row when (new.catalog_key like 'plant%' and old.catalog_key not like 'plant%')
  execute function public.start_zone_plant();

insert into public.zone_plants (object_id, space_id)
select id, space_id from public.zone_objects where catalog_key like 'plant%';

alter table public.zone_plants enable row level security;
create policy zone_plants_select on public.zone_plants for select using (is_member(space_id));
create policy zone_plants_insert on public.zone_plants for insert with check (is_admin(space_id));
create policy zone_plants_care on public.zone_plants for update
  using (is_member(space_id)) with check (is_member(space_id));

revoke all on table public.zone_plants from public, anon, authenticated;
grant select on table public.zone_plants to authenticated;
grant insert (object_id, space_id) on table public.zone_plants to authenticated;
grant update (last_care) on table public.zone_plants to authenticated;

comment on table public.zone_plants is
  'Tamanho e última rega de cada planta. Os membros regam e podam ao escrever last_care.';

-- =========================================================================
-- Guardar também as cores
-- =========================================================================
-- Igual à da 0039, mais a coluna colors. Uma app antiga não manda as cores e
-- por isso não as apaga.
create or replace function public.save_zone_decoration(
  p_zone uuid,
  p_floor_key text,
  p_wall_color_key text,
  p_objects jsonb,
  p_expected_updated_at timestamptz default null
) returns timestamptz
language plpgsql security invoker set search_path = public as $$
declare
  v_space uuid;
  v_current timestamptz;
  v_saved timestamptz;
begin
  select space_id into v_space from zones where id = p_zone;
  if v_space is null or not is_admin(v_space) then
    raise exception 'Sem permissão para decorar esta divisão' using errcode = '42501';
  end if;

  -- Primeiro a planta e só depois a divisão, a mesma ordem de aplicar um modelo.
  perform 1 from floorplans where space_id = v_space for no key update;
  perform 1 from zones where id = p_zone for no key update;
  if not found then
    raise exception 'Sem permissão para decorar esta divisão' using errcode = '42501';
  end if;

  select greatest(
    (select updated_at from zone_styles where zone_id = p_zone),
    (select max(updated_at) from zone_objects where zone_id = p_zone)
  ) into v_current;
  if v_current is distinct from p_expected_updated_at then
    raise exception 'A divisão foi alterada por outra pessoa' using errcode = 'PT409';
  end if;

  if p_objects is null or jsonb_typeof(p_objects) <> 'array' then
    raise exception 'A lista de objetos é inválida' using errcode = '22023';
  end if;
  if jsonb_array_length(p_objects) > 20 then
    raise exception 'Uma divisão tem no máximo 20 objetos' using errcode = '23514';
  end if;
  if exists (
    select 1 from jsonb_to_recordset(p_objects) as o(id uuid)
     group by o.id having o.id is null or count(*) > 1
  ) then
    raise exception 'Cada objeto precisa de um id próprio' using errcode = '22023';
  end if;
  if exists (
    select 1 from zone_objects z
      join jsonb_to_recordset(p_objects) as o(id uuid) on o.id = z.id
     where z.zone_id <> p_zone
  ) then
    raise exception 'Há um objeto que é de outra divisão' using errcode = '42501';
  end if;

  insert into zone_styles (zone_id, space_id, floor_key, wall_color_key)
  values (p_zone, v_space, p_floor_key, p_wall_color_key)
  on conflict (zone_id) do update
    set floor_key = excluded.floor_key, wall_color_key = excluded.wall_color_key
  returning updated_at into v_saved;

  delete from zone_objects z
   where z.zone_id = p_zone
     and not exists (select 1 from jsonb_to_recordset(p_objects) as o(id uuid) where o.id = z.id);

  update zone_objects z
     set catalog_key = o.catalog_key, x = o.x, y = o.y,
         rotation = o.rotation, sort_order = o.sort_order,
         colors = coalesce(o.colors, z.colors)
    from jsonb_to_recordset(p_objects)
      as o(id uuid, catalog_key text, x smallint, y smallint, rotation smallint, sort_order smallint, colors jsonb)
   where z.id = o.id and z.zone_id = p_zone;

  insert into zone_objects (id, zone_id, space_id, catalog_key, x, y, rotation, sort_order, colors)
  select o.id, p_zone, v_space, o.catalog_key, o.x, o.y, o.rotation, o.sort_order, coalesce(o.colors, '{}')
    from jsonb_to_recordset(p_objects)
      as o(id uuid, catalog_key text, x smallint, y smallint, rotation smallint, sort_order smallint, colors jsonb)
   where not exists (select 1 from zone_objects z where z.id = o.id and z.zone_id = p_zone);

  return v_saved;
end $$;
