-- 0046 (F1): testes pgTAP do catálogo em tabela. Tudo o que a app 1.0 grava
-- continua a ser aceite ou recusado como antes, juntar um objeto é só um insert
-- e uma gravação da 1.0 não estraga o que a 2.0 lá pôs.
begin;
create extension if not exists pgtap with schema extensions;
select plan(47);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000000046' || lpad(n::text, 2, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
grant execute on function pg_temp.pessoa(int), pg_temp.sou(int) to authenticated;

insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.pessoa(n), 'p' || n || '.46@test.pt', jsonb_build_object('display_name', 'Pessoa ' || n)
  from generate_series(1, 2) n;
insert into spaces (id, name, created_by) values ('00000000-0000-0000-0000-00000046000a', 'Casa 46', pg_temp.pessoa(1));
insert into space_members (space_id, user_id) values ('00000000-0000-0000-0000-00000046000a', pg_temp.pessoa(2));
insert into floorplans (id, space_id) values ('00000000-0000-0000-0000-00000046000f', '00000000-0000-0000-0000-00000046000a');
insert into zones (id, floorplan_id, space_id, name, x, y, width, height) values
  ('00000000-0000-0000-0000-000000460f01', '00000000-0000-0000-0000-00000046000f', '00000000-0000-0000-0000-00000046000a', 'Sala', 0, 0, 4, 4),
  ('00000000-0000-0000-0000-000000460f02', '00000000-0000-0000-0000-00000046000f', '00000000-0000-0000-0000-00000046000a', 'Quarto', 4, 0, 4, 4);

-- =========================================================================
-- 1. O catálogo tem tudo o que a 1.0 tinha, e gratuito
-- =========================================================================
-- As listas fixas da 0039 e da 0040, tal como estavam
create temp table objetos_1_0 on commit drop as select unnest(array[
  'sofa_2', 'armchair', 'coffee_table', 'tv_stand', 'bookshelf', 'rug_round', 'dining_table', 'chair', 'stove',
  'counter', 'sink_kitchen', 'fridge', 'dishwasher', 'bed_double', 'bed_single', 'nightstand', 'wardrobe', 'bathtub',
  'shower', 'toilet', 'basin', 'washer', 'laundry_basket', 'desk', 'office_chair', 'filing_cabinet', 'plant_pot',
  'floor_lamp', 'planter', 'coat_rack', 'car', 'workbench', 'toolbox', 'bicycle', 'metal_shelf', 'metal_cabinet',
  'pallet', 'hand_truck', 'plant_monstera', 'plant_ficus', 'plant_snake', 'plant_fern', 'plant_palm', 'plant_cactus',
  'plant_succulent', 'plant_aloe', 'plant_peace_lily', 'plant_orchid', 'plant_lavender', 'plant_basil', 'plant_olive',
  'plant_lemon']) as key;
create temp table chaos_1_0 on commit drop as select unnest(array['floor_wood_light', 'floor_wood_honey', 'floor_tile_mint',
  'floor_tile_cream', 'floor_concrete', 'floor_stone', 'floor_grass', 'floor_carpet_lavender']) as key;
create temp table paredes_1_0 on commit drop as select unnest(array['wall_ink', 'wall_green_night', 'wall_teal_night',
  'wall_slate', 'wall_lavender_night', 'wall_amber_night']) as key;
grant select on objetos_1_0, chaos_1_0, paredes_1_0 to authenticated;

select is((select count(*)::int from objetos_1_0), 52, 'a 1.0 tem 52 objetos');
select set_eq($$ select key from decor_catalog where kind = 'object' and not is_reward $$, $$ select key from objetos_1_0 $$,
  'o catálogo tem esses 52, nem mais nem menos (as recompensas são da 0047)');
select set_eq($$ select key from decor_catalog where kind = 'floor' $$, $$ select key from chaos_1_0 $$, 'os 8 chãos');
select set_eq($$ select key from decor_catalog where kind = 'wall' $$, $$ select key from paredes_1_0 $$, 'as 6 paredes');
select set_eq($$ select key from decor_catalog where kind = 'extra' $$, array['pebbles_white'], 'e as pedras brancas');
select set_eq($$ select key from decor_catalog where 'pebbles_white' = any (extras) and not is_reward $$,
  $$ select key from objetos_1_0 where key like 'plant%' $$, 'só as 16 plantas levam pedras');
select is_empty($$ select e from decor_catalog c, unnest(c.extras) e
                    where not exists (select 1 from decor_catalog x where x.key = e and x.kind = 'extra') $$,
  'todos os extras indicados existem');
select is_empty($$ select key from decor_catalog where is_premium or price_cents is not null $$,
  'tudo o que existe na 1.0 é gratuito e sem símbolo premium');
select results_eq($$ select category, count(*)::int from decor_catalog where kind = 'object' and not is_reward group by 1 order by 1 $$,
  $$ values ('bathroom', 4), ('bedroom', 4), ('decor', 2), ('garage', 4), ('kitchen', 5), ('laundry', 2), ('living', 8),
            ('office', 3), ('plants', 16), ('warehouse', 4) $$, 'nas mesmas categorias');

-- =========================================================================
-- 2. A regra das cores e das pedras dá o mesmo que antes
-- =========================================================================
-- As partes de cada objeto, como estavam escritas na 0040
create function pg_temp.partes_0040(k text) returns text[] language sql immutable as $$
  select case
    when k like 'plant%' then '{pot}'
    when k in ('sofa_2', 'armchair') then '{fabric,cushions}'
    when k in ('bed_double', 'bed_single') then '{wood,headboard,fabric,cushions}'
    when k in ('dining_table', 'chair') then '{wood,seat}'
    when k = 'office_chair' then '{seat}'
    when k = 'rug_round' then '{fabric,accent}'
    when k = 'floor_lamp' then '{fabric}'
    when k = 'coat_rack' then '{wood,fabric}'
    when k in ('coffee_table', 'tv_stand', 'bookshelf', 'nightstand', 'laundry_basket', 'desk', 'workbench', 'pallet') then '{wood}'
    else '{body}' end::text[]
$$;
select is_empty($$ select key from decor_catalog where kind = 'object' and not is_reward and color_parts <> pg_temp.partes_0040(key) $$,
  'cada objeto muda de cor nas mesmas partes');

create function pg_temp.aceita(p_key text, p_colors jsonb, p_pebbles boolean) returns boolean language plpgsql as $$
begin
  insert into zone_objects (zone_id, space_id, catalog_key, x, y, colors, pebbles)
  values ('00000000-0000-0000-0000-000000460f02', '00000000-0000-0000-0000-00000046000a', p_key, 0, 0, p_colors, p_pebbles);
  raise exception 'aceite' using errcode = 'LM001';
exception
  when sqlstate 'LM001' then return true;
  when check_violation then return false;
end $$;
select is_empty($$
  select o.key, p.parte, c.cor
    from objetos_1_0 o,
         unnest(array['wood', 'headboard', 'fabric', 'cushions', 'seat', 'accent', 'body', 'pot', 'folhas']) p(parte),
         unnest(array['color_teal', 'color_wood_dark', 'color_ivory', 'color_amber', 'color_rosa']) c(cor)
   where pg_temp.aceita(o.key, jsonb_build_object(p.parte, c.cor), false)
     is distinct from (p.parte = any (pg_temp.partes_0040(o.key))
       and c.cor = any (case p.parte
             when 'wood' then '{color_wood_dark,color_ivory}'::text[] else '{color_teal,color_ivory,color_amber}' end)) $$,
  'as 2340 combinações de objeto, parte e cor dão a mesma resposta de antes');
select is_empty($$ select key from objetos_1_0 where pg_temp.aceita(key, '{}', true) is distinct from (key like 'plant%') $$,
  'e as pedras continuam a ser só para as plantas');

-- =========================================================================
-- 3. A app 1.0 grava como sempre
-- =========================================================================
create function pg_temp.obj(p_n int, p_key text, p_mais jsonb default '{}') returns jsonb language sql immutable as $$
  select jsonb_build_object('id', ('00000000-0000-0000-0000-0000004601' || lpad(p_n::text, 2, '0'))::uuid,
    'catalog_key', p_key, 'x', 500, 'y', 500, 'rotation', 0, 'sort_order', p_n) || p_mais
$$;
create function pg_temp.grava(p_objetos jsonb, p_chao text default 'floor_stone', p_parede text default 'wall_ink')
returns timestamptz language sql as $$
  select save_zone_decoration('00000000-0000-0000-0000-000000460f01', p_chao, p_parede, p_objetos,
    greatest((select updated_at from zone_styles where zone_id = '00000000-0000-0000-0000-000000460f01'),
             (select max(updated_at) from zone_objects where zone_id = '00000000-0000-0000-0000-000000460f01')))
$$;
grant execute on function pg_temp.obj(int, text, jsonb), pg_temp.grava(jsonb, text, text) to authenticated;

select pg_temp.sou(1);
select lives_ok($$ select pg_temp.grava(jsonb_build_array(pg_temp.obj(1, 'chair', '{"colors": {"seat": "color_amber"}}'),
    pg_temp.obj(2, 'plant_fern', '{"colors": {}, "pebbles": true}'))) $$, 'grava uma divisão');
select throws_ok($$ select pg_temp.grava(jsonb_build_array(pg_temp.obj(1, 'piano'))) $$, '23514', 'Este objeto não existe no catálogo',
  'um objeto desconhecido dá o mesmo código de erro');
select throws_ok($$ select pg_temp.grava(jsonb_build_array(pg_temp.obj(1, 'floor_stone'))) $$, '23514', null, 'um chão não é um objeto');
select throws_ok($$ select pg_temp.grava(jsonb_build_array(pg_temp.obj(1, 'pebbles_white'))) $$, '23514', null, 'nem as pedras');
select throws_ok($$ select pg_temp.grava('[]', 'floor_lava') $$, '23514', 'Este chão não existe no catálogo', 'um chão desconhecido');
select throws_ok($$ select pg_temp.grava('[]', 'wall_ink') $$, '23514', null, 'uma parede no lugar do chão');
select throws_ok($$ select pg_temp.grava('[]', 'floor_stone', 'wall_pink') $$, '23514', 'Esta parede não existe no catálogo', 'uma parede desconhecida');
select throws_ok($$ select pg_temp.grava('[]', 'floor_stone', 'floor_stone') $$, '23514', null, 'um chão no lugar da parede');
select lives_ok($$ select pg_temp.grava(jsonb_build_array(pg_temp.obj(1, 'chair'), pg_temp.obj(2, 'plant_fern')), null, null) $$,
  'sem chão nem parede escolhidos, e sem mandar cores nem pedras');
select results_eq($$ select catalog_key, colors, pebbles from zone_objects where zone_id = '00000000-0000-0000-0000-000000460f01' order by sort_order $$,
  $$ values ('chair', '{"seat": "color_amber"}'::jsonb, false), ('plant_fern', '{}'::jsonb, true) $$,
  'o que não veio no pedido ficou como estava');
select is((select count(*)::int from zone_plants p join zone_objects o on o.id = p.object_id
            where o.zone_id = '00000000-0000-0000-0000-000000460f01'), 1, 'a planta continua a poder ser regada');

-- =========================================================================
-- 4. Juntar um objeto é só um insert
-- =========================================================================
reset role;
create temp table regras_antes on commit drop as
  select conname, pg_get_constraintdef(oid) as regra from pg_constraint
   where conrelid in ('public.zone_objects'::regclass, 'public.zone_styles'::regclass);
insert into decor_catalog (key, kind, category, width, height, color_parts, extras, price_cents, is_premium, sort_order) values
  ('piano',       'object', 'living', 2, 1, '{body}', '{}',              50,   true,  60),
  ('plant_cedro', 'object', 'plants', 1, 1, '{pot}',  '{pebbles_white}', null, false, 61);
insert into decor_catalog (key, kind) values ('floor_mosaico', 'floor');
-- Desde a 0053, uma peça premium nova tem de estar desbloqueada
insert into space_unlocks (space_id, item_key) values ('00000000-0000-0000-0000-00000046000a', 'piano');
select pg_temp.sou(1);
select lives_ok($$ select pg_temp.grava(jsonb_build_array(
    pg_temp.obj(1, 'chair', '{"colors": {"seat": "color_amber"}}'),
    pg_temp.obj(2, 'plant_fern', '{"pebbles": true}'),
    pg_temp.obj(3, 'piano', '{"colors": {"body": "color_petrol"}}'),
    pg_temp.obj(4, 'plant_cedro', '{"pebbles": true}')), 'floor_mosaico') $$, 'a app 2.0 grava logo os objetos novos');
select throws_ok($$ update zone_objects set colors = '{"wood": "color_ivory"}' where catalog_key = 'piano' $$, '23514', null,
  'com as regras de cor do catálogo');
select throws_ok($$ update zone_objects set pebbles = true where catalog_key = 'piano' $$, '23514', null, 'e as dos extras');
select is((select count(*)::int from zone_plants p join zone_objects o on o.id = p.object_id where o.catalog_key = 'plant_cedro'), 1,
  'uma planta nova também se rega e poda');
select ok((select is_premium and price_cents = 50 from decor_catalog where key = 'piano'),
  'o símbolo premium lê-se do artigo, seja quem for que o usa');
reset role;
select set_eq($$ select conname, pg_get_constraintdef(oid) from pg_constraint
    where conrelid in ('public.zone_objects'::regclass, 'public.zone_styles'::regclass) $$,
  $$ select conname, regra from regras_antes $$, 'e as regras das tabelas não mudaram');

-- A app 1.0 abre a divisão, mexe a cadeira e grava. Devolve as chaves que não
-- conhece, mas nenhum dos campos que não existiam quando foi feita.
create temp table antes on commit drop as
  select id, catalog_key, colors, pebbles from zone_objects where zone_id = '00000000-0000-0000-0000-000000460f01';
select pg_temp.sou(1);
select lives_ok($$ select pg_temp.grava((select jsonb_agg(jsonb_build_object('id', id, 'catalog_key', catalog_key,
      'x', case catalog_key when 'chair' then 100 else x end, 'y', y, 'rotation', rotation, 'sort_order', sort_order))
    from zone_objects where zone_id = '00000000-0000-0000-0000-000000460f01'), 'floor_mosaico') $$,
  'a app 1.0 grava por cima de uma divisão da 2.0');
reset role;
select set_eq($$ select id, catalog_key, colors, pebbles from zone_objects where zone_id = '00000000-0000-0000-0000-000000460f01' $$,
  $$ select * from antes $$, 'e não se perde nada: objetos, cores e pedras');
select is((select x::int from zone_objects where zone_id = '00000000-0000-0000-0000-000000460f01' and catalog_key = 'chair'), 100,
  'só a cadeira mudou de sítio');
select is((select floor_key from zone_styles where zone_id = '00000000-0000-0000-0000-000000460f01'), 'floor_mosaico',
  'o chão novo também ficou');

-- Mudar o catálogo não estraga o que já está nas divisões
update decor_catalog set color_parts = '{}', extras = '{}' where key in ('chair', 'plant_fern');
select pg_temp.sou(1);
select lives_ok($$ select pg_temp.grava((select jsonb_agg(jsonb_build_object('id', id, 'catalog_key', catalog_key,
      'x', 200, 'y', y, 'rotation', rotation, 'sort_order', sort_order, 'colors', colors, 'pebbles', pebbles))
    from zone_objects where zone_id = '00000000-0000-0000-0000-000000460f01'), 'floor_mosaico') $$,
  'uma divisão antiga grava-se mesmo que o catálogo tenha mudado');
reset role;
select throws_ok($$ delete from decor_catalog where key = 'piano' $$, '23503', null, 'um objeto em uso não sai do catálogo');

-- =========================================================================
-- 5. Quem lê e quem escreve
-- =========================================================================
select pg_temp.sou(2);
select ok((select count(*) > 60 from decor_catalog), 'quem tem sessão lê o catálogo');
select results_eq($$ select key, enabled from feature_flags order by key $$,
  $$ values ('shop', false), ('space_goals', false) $$, 'e os interruptores, com a loja e os objetivos desligados');
select pg_temp.sou(1);
select throws_ok($$ insert into decor_catalog (key, kind) values ('floor_meu', 'floor') $$, '42501', null, 'nem um admin junta ao catálogo');
select throws_ok($$ update decor_catalog set is_premium = false, price_cents = null $$, '42501', null, 'nem muda preços');
select throws_ok($$ delete from decor_catalog $$, '42501', null, 'nem apaga');
select throws_ok($$ update feature_flags set enabled = true $$, '42501', null, 'nem liga a loja');
select throws_ok($$ insert into feature_flags (key, description) values ('x', 'x') $$, '42501', null, 'nem inventa interruptores');
reset role;
set local role anon;
select throws_ok($$ select * from decor_catalog $$, '42501', null, 'sem sessão não se lê o catálogo');
select throws_ok($$ select * from feature_flags $$, '42501', null, 'nem os interruptores');
reset role;

-- Dados pessoais: as tabelas novas não têm nenhuns
select is_empty($$ select conrelid::regclass, confrelid::regclass from pg_constraint
    where contype = 'f' and conrelid in ('public.decor_catalog'::regclass, 'public.feature_flags'::regclass) $$,
  'as tabelas novas não se ligam a pessoas nem a espaços');
select lives_ok($$ delete from auth.users where id = pg_temp.pessoa(1) $$, 'apagar a conta continua a funcionar');
select ok((select count(*) > 60 from decor_catalog), 'e o catálogo fica');

select * from finish();
rollback;
