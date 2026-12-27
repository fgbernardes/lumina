-- 0039: personalização das divisões (ADR-054, 27/12/2026).
--
-- Cada divisão pode ter um chão, uma cor de parede e até 20 objetos. Sem
-- linha, ou com a chave a null, a divisão tem o aspeto de sempre. As listas são
-- fechadas e iguais às do catálogo da app: uma chave nova pede outra migração.
-- A sobreposição de objetos é validada na app, que é quem lhes sabe o tamanho.

create table public.zone_styles (
  zone_id uuid primary key references public.zones(id) on delete cascade,
  space_id uuid not null references public.spaces(id) on delete cascade,
  floor_key text check (floor_key in (
    'floor_wood_light', 'floor_wood_honey', 'floor_tile_mint', 'floor_tile_cream',
    'floor_concrete', 'floor_stone', 'floor_grass', 'floor_carpet_lavender')),
  wall_color_key text check (wall_color_key in (
    'wall_ink', 'wall_green_night', 'wall_teal_night', 'wall_slate',
    'wall_lavender_night', 'wall_amber_night')),
  updated_at timestamptz not null default now()
);
create index on public.zone_styles (space_id);

-- x e y são o centro do objeto, em milésimos da largura e da altura da divisão.
create table public.zone_objects (
  id uuid primary key default gen_random_uuid(),
  zone_id uuid not null references public.zones(id) on delete cascade,
  space_id uuid not null references public.spaces(id) on delete cascade,
  catalog_key text not null check (catalog_key in (
    'sofa_2', 'armchair', 'coffee_table', 'tv_stand', 'bookshelf', 'rug_round',
    'dining_table', 'chair', 'stove', 'counter', 'sink_kitchen', 'fridge',
    'dishwasher', 'bed_double', 'bed_single', 'nightstand', 'wardrobe', 'bathtub',
    'shower', 'toilet', 'basin', 'washer', 'laundry_basket', 'desk',
    'office_chair', 'filing_cabinet', 'plant_pot', 'floor_lamp', 'planter',
    'coat_rack', 'car', 'workbench', 'toolbox', 'bicycle', 'metal_shelf',
    'metal_cabinet', 'pallet', 'hand_truck')),
  x smallint not null check (x between 0 and 1000),
  y smallint not null check (y between 0 and 1000),
  rotation smallint not null default 0 check (rotation in (0, 90, 180, 270)),
  sort_order smallint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on public.zone_objects (zone_id);
create index on public.zone_objects (space_id);

-- Corre com o papel de quem escreve: o RLS das divisões e das plantas já lhe
-- mostra tudo o que é preciso verificar.
create function public.validate_zone_decor() returns trigger
language plpgsql set search_path = public as $$
begin
  if tg_op = 'UPDATE' and (new.zone_id is distinct from old.zone_id
                           or new.space_id is distinct from old.space_id) then
    raise exception 'A decoração não muda de divisão nem de espaço' using errcode = '42501';
  end if;
  if new.space_id is distinct from (select space_id from zones where id = new.zone_id) then
    raise exception 'A decoração e a divisão são de espaços diferentes' using errcode = '42501';
  end if;
  if tg_op = 'INSERT' and tg_table_name = 'zone_objects' then
    -- Um de cada vez por espaço: duas gravações ao mesmo tempo contavam as duas
    -- o mesmo total e passavam o limite.
    perform 1 from floorplans where space_id = new.space_id for no key update;
    if (select count(*) from zone_objects where zone_id = new.zone_id) >= 20 then
      raise exception 'Uma divisão tem no máximo 20 objetos' using errcode = '23514';
    end if;
    if (select count(*) from zone_objects where space_id = new.space_id) >= 200 then
      raise exception 'Um espaço tem no máximo 200 objetos' using errcode = '23514';
    end if;
  end if;
  new.updated_at := now();
  return new;
end $$;
revoke all on function public.validate_zone_decor() from public, anon, authenticated;
create trigger validate_zone_decor before insert or update on public.zone_styles
  for each row execute function public.validate_zone_decor();
create trigger validate_zone_decor before insert or update on public.zone_objects
  for each row execute function public.validate_zone_decor();

alter table public.zone_styles enable row level security;
alter table public.zone_objects enable row level security;

create policy zone_styles_select on public.zone_styles for select using (is_member(space_id));
create policy zone_styles_admin on public.zone_styles for all
  using (is_admin(space_id)) with check (is_admin(space_id));
create policy zone_objects_select on public.zone_objects for select using (is_member(space_id));
create policy zone_objects_admin on public.zone_objects for all
  using (is_admin(space_id)) with check (is_admin(space_id));

revoke all on table public.zone_styles, public.zone_objects from public, anon;
revoke truncate, references, trigger on table public.zone_styles, public.zone_objects
  from authenticated;
grant select, insert, update, delete on table public.zone_styles, public.zone_objects
  to authenticated;

-- Grava a decoração inteira de uma divisão e devolve a marca de tempo, que a
-- app manda de volta na gravação seguinte para dar pelas alterações de outra
-- pessoa. null quer dizer «quando li, ainda não havia decoração».
--
-- O conflito usa PT409 (HTTP 409) e não 40001: o PostgREST repete sozinho e sem
-- fim uma transação que acabe em 40001, e a app nunca chegava a saber.
create function public.save_zone_decoration(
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
         rotation = o.rotation, sort_order = o.sort_order
    from jsonb_to_recordset(p_objects)
      as o(id uuid, catalog_key text, x smallint, y smallint, rotation smallint, sort_order smallint)
   where z.id = o.id and z.zone_id = p_zone;

  insert into zone_objects (id, zone_id, space_id, catalog_key, x, y, rotation, sort_order)
  select o.id, p_zone, v_space, o.catalog_key, o.x, o.y, o.rotation, o.sort_order
    from jsonb_to_recordset(p_objects)
      as o(id uuid, catalog_key text, x smallint, y smallint, rotation smallint, sort_order smallint)
   where not exists (select 1 from zone_objects z where z.id = o.id and z.zone_id = p_zone);

  return v_saved;
end $$;
revoke all on function public.save_zone_decoration(uuid, text, text, jsonb, timestamptz)
  from public, anon;
grant execute on function public.save_zone_decoration(uuid, text, text, jsonb, timestamptz)
  to authenticated;

comment on function public.save_zone_decoration(uuid, text, text, jsonb, timestamptz) is
  'Grava o chão, a cor das paredes e a lista completa de objetos de uma divisão.';
