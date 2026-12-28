-- 0046: catálogo de decoração em tabela (bloco F1 do PLANO_LUMINA_2_0).
--
-- As listas fixas de objetos, chãos e paredes passam a linhas de uma tabela.
-- Juntar um objeto passa a ser um insert, sem mudar a regra da zone_objects.
-- As decorações que já existem não são tocadas, e a app 1.0 grava como antes,
-- com os mesmos erros. Nenhuma destas tabelas guarda dados pessoais, por isso a
-- exportação e o apagar conta ficam iguais.

-- =========================================================================
-- Catálogo
-- =========================================================================
create table public.decor_catalog (
  key text primary key
    constraint decor_catalog_key_check check (key ~ '^[a-z0-9_]{1,60}$'),
  kind text not null
    constraint decor_catalog_kind_check check (kind in ('object', 'floor', 'wall', 'extra')),
  category text,
  width smallint,
  height smallint,
  color_parts text[] not null default '{}',
  extras text[] not null default '{}',
  price_cents int,
  is_premium boolean not null default false,
  sort_order smallint not null default 0,
  created_at timestamptz not null default now(),
  constraint decor_catalog_object_check check (
    case when kind = 'object'
      then category is not null and coalesce(width, 0) > 0 and coalesce(height, 0) > 0
      else num_nonnulls(category, width, height) = 0 end),
  -- As regras de regar e podar (0040) reconhecem uma planta pelo início da chave
  constraint decor_catalog_plants_check check (
    (category is not distinct from 'plants') = (key like 'plant%')),
  constraint decor_catalog_price_check check (
    price_cents is null or (price_cents > 0 and is_premium))
);
comment on table public.decor_catalog is
  'Tudo o que se pode pôr numa divisão: objetos, chãos, paredes e extras. O nome de cada um está nos textos da app.';
comment on column public.decor_catalog.color_parts is 'As partes que mudam de cor.';
comment on column public.decor_catalog.extras is 'Os extras (linhas com kind = extra) que este objeto aceita.';
comment on column public.decor_catalog.price_cents is 'Preço simbólico em cêntimos. Null: sem preço.';
comment on column public.decor_catalog.is_premium is
  'Mostra o símbolo premium. É do artigo e não da pessoa: fica visível mesmo quando ela o tem gratuito numa Edição Especial.';

alter table public.decor_catalog enable row level security;
create policy decor_catalog_select on public.decor_catalog for select to authenticated using (true);
revoke all on table public.decor_catalog from public, anon, authenticated;
grant select on table public.decor_catalog to authenticated;

-- Os 52 objetos da 1.0, pela ordem em que a app os mostra
insert into public.decor_catalog (key, kind, category, width, height, color_parts, extras, sort_order)
select v.key, 'object', v.category, v.width, v.height, v.parts::text[],
       case when v.category = 'plants' then '{pebbles_white}'::text[] else '{}' end, v.n
  from (values
    ( 1, 'sofa_2',           'living',    3, 1, '{fabric,cushions}'),
    ( 2, 'armchair',         'living',    1, 1, '{fabric,cushions}'),
    ( 3, 'coffee_table',     'living',    2, 1, '{wood}'),
    ( 4, 'tv_stand',         'living',    2, 1, '{wood}'),
    ( 5, 'bookshelf',        'living',    2, 1, '{wood}'),
    ( 6, 'rug_round',        'living',    2, 2, '{fabric,accent}'),
    ( 7, 'dining_table',     'living',    2, 2, '{wood,seat}'),
    ( 8, 'chair',            'living',    1, 1, '{wood,seat}'),
    ( 9, 'stove',            'kitchen',   1, 1, '{body}'),
    (10, 'counter',          'kitchen',   2, 1, '{body}'),
    (11, 'sink_kitchen',     'kitchen',   1, 1, '{body}'),
    (12, 'fridge',           'kitchen',   1, 1, '{body}'),
    (13, 'dishwasher',       'kitchen',   1, 1, '{body}'),
    (14, 'bed_double',       'bedroom',   2, 3, '{wood,headboard,fabric,cushions}'),
    (15, 'bed_single',       'bedroom',   1, 2, '{wood,headboard,fabric,cushions}'),
    (16, 'nightstand',       'bedroom',   1, 1, '{wood}'),
    (17, 'wardrobe',         'bedroom',   2, 1, '{body}'),
    (18, 'bathtub',          'bathroom',  2, 1, '{body}'),
    (19, 'shower',           'bathroom',  1, 1, '{body}'),
    (20, 'toilet',           'bathroom',  1, 1, '{body}'),
    (21, 'basin',            'bathroom',  1, 1, '{body}'),
    (22, 'washer',           'laundry',   1, 1, '{body}'),
    (23, 'laundry_basket',   'laundry',   1, 1, '{wood}'),
    (24, 'desk',             'office',    2, 1, '{wood}'),
    (25, 'office_chair',     'office',    1, 1, '{seat}'),
    (26, 'filing_cabinet',   'office',    1, 1, '{body}'),
    (27, 'floor_lamp',       'decor',     1, 1, '{fabric}'),
    (28, 'coat_rack',        'decor',     1, 1, '{wood,fabric}'),
    (29, 'plant_pot',        'plants',    1, 1, '{pot}'),
    (30, 'planter',          'plants',    2, 1, '{pot}'),
    (31, 'plant_monstera',   'plants',    1, 1, '{pot}'),
    (32, 'plant_ficus',      'plants',    1, 1, '{pot}'),
    (33, 'plant_snake',      'plants',    1, 1, '{pot}'),
    (34, 'plant_fern',       'plants',    1, 1, '{pot}'),
    (35, 'plant_palm',       'plants',    1, 1, '{pot}'),
    (36, 'plant_cactus',     'plants',    1, 1, '{pot}'),
    (37, 'plant_succulent',  'plants',    1, 1, '{pot}'),
    (38, 'plant_aloe',       'plants',    1, 1, '{pot}'),
    (39, 'plant_peace_lily', 'plants',    1, 1, '{pot}'),
    (40, 'plant_orchid',     'plants',    1, 1, '{pot}'),
    (41, 'plant_lavender',   'plants',    1, 1, '{pot}'),
    (42, 'plant_basil',      'plants',    1, 1, '{pot}'),
    (43, 'plant_olive',      'plants',    1, 1, '{pot}'),
    (44, 'plant_lemon',      'plants',    1, 1, '{pot}'),
    (45, 'car',              'garage',    2, 3, '{body}'),
    (46, 'workbench',        'garage',    2, 1, '{wood}'),
    (47, 'toolbox',          'garage',    1, 1, '{body}'),
    (48, 'bicycle',          'garage',    1, 2, '{body}'),
    (49, 'metal_shelf',      'warehouse', 2, 1, '{body}'),
    (50, 'metal_cabinet',    'warehouse', 2, 1, '{body}'),
    (51, 'pallet',           'warehouse', 2, 2, '{wood}'),
    (52, 'hand_truck',       'warehouse', 1, 2, '{body}')
  ) v(n, key, category, width, height, parts);

-- Os 8 chãos, as 6 paredes e as pedras brancas
insert into public.decor_catalog (key, kind, sort_order)
select key, 'floor', n from unnest(array[
  'floor_wood_light', 'floor_wood_honey', 'floor_tile_mint', 'floor_tile_cream',
  'floor_concrete', 'floor_stone', 'floor_grass', 'floor_carpet_lavender']) with ordinality f(key, n)
union all
select key, 'wall', n from unnest(array[
  'wall_ink', 'wall_green_night', 'wall_teal_night', 'wall_slate',
  'wall_lavender_night', 'wall_amber_night']) with ordinality w(key, n)
union all
select 'pebbles_white', 'extra', 1;

-- =========================================================================
-- As decorações passam a apontar para o catálogo
-- =========================================================================
-- Primeiro as ligações, que confirmam tudo o que já está gravado, e só depois
-- saem as listas fixas. Se faltasse alguma chave, a migração parava aqui.
alter table public.zone_objects add constraint zone_objects_catalog_key_fkey
  foreign key (catalog_key) references public.decor_catalog (key);
alter table public.zone_styles add constraint zone_styles_floor_key_fkey
  foreign key (floor_key) references public.decor_catalog (key);
alter table public.zone_styles add constraint zone_styles_wall_color_key_fkey
  foreign key (wall_color_key) references public.decor_catalog (key);

-- Igual à da 0040, mas as partes, as chaves e as pedras vêm do catálogo. Os
-- erros continuam a ser 23514, que a app 1.0 já sabe explicar.
create or replace function public.validate_decor_colors() returns trigger
language plpgsql set search_path = public, pg_temp as $$
declare
  -- A madeira só aceita tons de madeira e três cores de tinta.
  v_wood constant text[] := '{color_wood_light,color_wood_honey,color_wood_dark,color_ivory,color_green,color_petrol}';
  v_any constant text[] := '{color_teal,color_green,color_petrol,color_ivory,color_amber,color_lavender}';
  c decor_catalog;
begin
  -- O que já estava gravado continua a gravar-se, mesmo que o catálogo mude.
  if tg_op = 'UPDATE' and (new.catalog_key, new.colors, new.pebbles)
     is not distinct from (old.catalog_key, old.colors, old.pebbles) then
    return new;
  end if;
  select * into c from decor_catalog where key = new.catalog_key and kind = 'object';
  if not found then
    raise exception 'Este objeto não existe no catálogo'
      using errcode = '23514', constraint = 'zone_objects_catalog_key_fkey';
  end if;
  if new.pebbles and not 'pebbles_white' = any (c.extras) then
    raise exception 'Este objeto não leva pedras' using errcode = '23514', constraint = 'zone_objects_extras';
  end if;
  -- Se não for um objeto JSON, o check da coluna dá o erro a seguir.
  if jsonb_typeof(new.colors) = 'object' and exists (
    select 1 from jsonb_each_text(new.colors) p
     where p.key <> all (c.color_parts)
        or p.value is null
        or p.value <> all (case p.key when 'wood' then v_wood else v_any end)
  ) then
    raise exception 'Esta parte do objeto não aceita essa cor' using errcode = '23514';
  end if;
  return new;
end $$;
revoke all on function public.validate_decor_colors() from public, anon, authenticated;
drop trigger validate_decor_colors on public.zone_objects;
create trigger validate_decor_colors before insert or update of catalog_key, colors, pebbles on public.zone_objects
  for each row execute function public.validate_decor_colors();

-- Um chão é um chão e uma parede é uma parede: a ligação só garante que a chave
-- existe.
create function public.validate_zone_style() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if new.floor_key is not null
     and (tg_op = 'INSERT' or new.floor_key is distinct from old.floor_key)
     and not exists (select 1 from decor_catalog where key = new.floor_key and kind = 'floor') then
    raise exception 'Este chão não existe no catálogo'
      using errcode = '23514', constraint = 'zone_styles_floor_key_fkey';
  end if;
  if new.wall_color_key is not null
     and (tg_op = 'INSERT' or new.wall_color_key is distinct from old.wall_color_key)
     and not exists (select 1 from decor_catalog where key = new.wall_color_key and kind = 'wall') then
    raise exception 'Esta parede não existe no catálogo'
      using errcode = '23514', constraint = 'zone_styles_wall_color_key_fkey';
  end if;
  return new;
end $$;
revoke all on function public.validate_zone_style() from public, anon, authenticated;
create trigger validate_zone_style before insert or update of floor_key, wall_color_key on public.zone_styles
  for each row execute function public.validate_zone_style();

alter table public.zone_objects drop constraint zone_objects_catalog_key_check;
alter table public.zone_objects drop constraint zone_objects_pebbles_check;
alter table public.zone_styles drop constraint zone_styles_floor_key_check;
alter table public.zone_styles drop constraint zone_styles_wall_color_key_check;

-- =========================================================================
-- Interruptores
-- =========================================================================
-- Ligam e desligam partes da app sem publicar uma versão nova. Só se mudam no
-- servidor. Uma chave que não existe conta como desligada.
create table public.feature_flags (
  key text primary key,
  enabled boolean not null default false,
  description text not null
);
alter table public.feature_flags enable row level security;
create policy feature_flags_select on public.feature_flags for select to authenticated using (true);
revoke all on table public.feature_flags from public, anon, authenticated;
grant select on table public.feature_flags to authenticated;
insert into public.feature_flags (key, description) values
  ('shop', 'Loja de artigos premium'),
  ('space_goals', 'Objetivos do espaço');
