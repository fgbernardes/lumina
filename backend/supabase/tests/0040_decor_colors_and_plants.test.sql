-- 0040: cor por partes nos objetos (ADR-062) e plantas vivas (ADR-063).
begin;
create extension if not exists pgtap with schema extensions;
select plan(47);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000040a1', 'a40@test.pt'),
  ('00000000-0000-0000-0000-0000000040b1', 'b40@test.pt'),
  ('00000000-0000-0000-0000-0000000040f1', 'f40@test.pt');

create function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Um objeto para a lista de save_zone_decoration. Sem cores, como na app antiga.
create function pg_temp.obj(p_id text, p_key text, p_colors jsonb default null) returns jsonb language sql as $$
  select jsonb_build_object('id', p_id, 'catalog_key', p_key, 'x', 500, 'y', 500, 'rotation', 0, 'sort_order', 0)
         || case when p_colors is null then '{}' else jsonb_build_object('colors', p_colors) end;
$$;

-- A versão que a app leria agora.
create function pg_temp.version(p_zone uuid) returns timestamptz language sql as $$
  select greatest((select updated_at from public.zone_styles where zone_id = p_zone),
                  (select max(updated_at) from public.zone_objects where zone_id = p_zone));
$$;

-- Guarda a sala sobre a versão atual, como faz a app.
create function pg_temp.save(p_objects jsonb) returns timestamptz language sql as $$
  select public.save_zone_decoration('00000000-0000-0000-0000-000000004021', null, null, p_objects,
                                     pg_temp.version('00000000-0000-0000-0000-000000004021'));
$$;

-- Aceita ou recusa um objeto com estas cores, sem deixar rasto.
create function pg_temp.accepts(p_key text, p_colors jsonb) returns boolean language plpgsql as $$
begin
  insert into public.zone_objects (zone_id, space_id, catalog_key, x, y, colors)
  values ('00000000-0000-0000-0000-000000004021', '00000000-0000-0000-0000-000000004001', p_key, 500, 500, p_colors);
  raise exception 'aceite' using errcode = 'AC001';
exception
  when sqlstate 'AC001' then return true;
  when check_violation then return false;
end $$;

-- Linhas mudadas por uma instrução.
create function pg_temp.touched(p_sql text) returns int language plpgsql as $$
declare n int;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
end $$;

create function pg_temp.care(p_action text) returns int language sql as $$
  select pg_temp.touched(format(
    $q$ update public.zone_plants set last_care = %L where object_id = '00000000-0000-0000-0000-000000004032' $q$, p_action));
$$;

-- Como está a planta: tamanho, dias desde a rega e dias desde que mudou.
create function pg_temp.plant() returns text language sql as $$
  select concat_ws(':', size, extract(day from now() - watered_at), extract(day from now() - resized_at))
    from public.zone_plants where object_id = '00000000-0000-0000-0000-000000004032';
$$;

-- Põe a planta num estado à escolha, como dono da tabela.
create function pg_temp.age(p_size text, p_watered int, p_resized int) returns void language plpgsql as $$
begin
  perform set_config('role', 'postgres', true);
  update public.zone_plants
     set size = p_size, watered_at = now() - make_interval(days => p_watered),
         resized_at = now() - make_interval(days => p_resized)
   where object_id = '00000000-0000-0000-0000-000000004032';
  perform pg_temp.login('00000000-0000-0000-0000-0000000040b1');
end $$;

-- Casa 40: A (dono) e B (membro comum). F é de fora.
insert into public.spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-000000004001', 'Casa 40', '00000000-0000-0000-0000-0000000040a1'),
  ('00000000-0000-0000-0000-000000004002', 'Outra 40', '00000000-0000-0000-0000-0000000040a1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-000000004001', '00000000-0000-0000-0000-0000000040b1', 'member', 'tenant');
insert into public.floorplans (id, space_id) values
  ('00000000-0000-0000-0000-000000004011', '00000000-0000-0000-0000-000000004001');
insert into public.zones (id, floorplan_id, space_id, name, kind, x, y, width, height) values
  ('00000000-0000-0000-0000-000000004021', '00000000-0000-0000-0000-000000004011',
   '00000000-0000-0000-0000-000000004001', 'Sala', 'living_room', 0, 0, 7, 5);

-- =========================================================================
-- Cor por partes
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000040a1');
select lives_ok(
  $$ select pg_temp.save(jsonb_build_array(
       pg_temp.obj('00000000-0000-0000-0000-000000004031', 'sofa_2', '{"fabric": "color_lavender"}'),
       pg_temp.obj('00000000-0000-0000-0000-000000004032', 'plant_monstera', '{"pot": "color_teal"}'))) $$,
  'guarda objetos com cores por parte');
select is((select colors from zone_objects where id = '00000000-0000-0000-0000-000000004031'),
  '{"fabric": "color_lavender"}', 'a cor do sofá fica guardada');
select lives_ok(
  $$ select pg_temp.save(jsonb_build_array(
       pg_temp.obj('00000000-0000-0000-0000-000000004031', 'sofa_2', '{"cushions": "color_ivory"}'),
       pg_temp.obj('00000000-0000-0000-0000-000000004032', 'plant_monstera'))) $$,
  'volta a guardar, com um objeto sem o campo das cores');
select is((select colors from zone_objects where id = '00000000-0000-0000-0000-000000004031'),
  '{"cushions": "color_ivory"}', 'as cores novas tomam o lugar das antigas');
select is((select colors from zone_objects where id = '00000000-0000-0000-0000-000000004032'),
  '{"pot": "color_teal"}', 'uma app antiga, que não manda as cores, não as apaga');

select ok(not pg_temp.accepts('plant_monstera', '{"foliage": "color_lavender"}'), 'a folhagem de uma planta não muda de cor');
select ok(not pg_temp.accepts('planter', '{"wood": "color_ivory"}'), 'numa floreira só muda o vaso');
select ok(not pg_temp.accepts('fridge', '{"cushions": "color_teal"}'), 'uma parte que o objeto não tem é recusada');
select ok(not pg_temp.accepts('sofa_2', '{"fabric": "color_wood_dark"}'), 'o tecido não aceita tons de madeira');
select ok(not pg_temp.accepts('desk', '{"wood": "color_lavender"}'), 'a madeira não aceita lavanda');
select ok(not pg_temp.accepts('sofa_2', '{"fabric": "#FF0000"}'), 'uma cor fora da lista é recusada');
select ok(not pg_temp.accepts('sofa_2', '{"fabric": null}'), 'uma parte com cor nula é recusada');
select ok(not pg_temp.accepts('sofa_2', '{"fabric": "color_teal", "wood": "color_ivory"}'), 'basta uma parte errada para recusar');
select ok(not pg_temp.accepts('sofa_2', '"color_teal"'), 'as cores têm de vir por parte');
select ok(pg_temp.accepts('sofa_2', '{}'), 'sem cores, o objeto tem as de origem');
select throws_ok(
  $$ update zone_objects set catalog_key = 'fridge' where id = '00000000-0000-0000-0000-000000004031' $$,
  '23514', 'Esta parte do objeto não aceita essa cor', 'trocar o objeto volta a verificar as cores');

-- Todos os objetos do catálogo têm pelo menos uma parte que muda de cor.
select is((select string_agg(k, ', ') from unnest(array[
      'sofa_2', 'armchair', 'coffee_table', 'tv_stand', 'bookshelf', 'rug_round', 'dining_table', 'chair', 'stove',
      'counter', 'sink_kitchen', 'fridge', 'dishwasher', 'bed_double', 'bed_single', 'nightstand', 'wardrobe',
      'bathtub', 'shower', 'toilet', 'basin', 'washer', 'laundry_basket', 'desk', 'office_chair', 'filing_cabinet',
      'plant_pot', 'floor_lamp', 'planter', 'coat_rack', 'car', 'workbench', 'toolbox', 'bicycle', 'metal_shelf',
      'metal_cabinet', 'pallet', 'hand_truck', 'plant_monstera', 'plant_ficus', 'plant_snake', 'plant_fern',
      'plant_palm', 'plant_cactus', 'plant_succulent', 'plant_aloe', 'plant_peace_lily', 'plant_orchid',
      'plant_lavender', 'plant_basil', 'plant_olive', 'plant_lemon']) k
    where not exists (select 1 from unnest(array['fabric', 'cushions', 'seat', 'headboard', 'wood', 'body', 'accent', 'pot']) p
                       where pg_temp.accepts(k, jsonb_build_object(p, 'color_ivory')))),
  null, 'os 52 objetos do catálogo são aceites e todos mudam de cor em alguma parte');

-- =========================================================================
-- Plantas: nascer e ler
-- =========================================================================
select is((select string_agg(object_id || ' ' || size, ', ') from zone_plants),
  '00000000-0000-0000-0000-000000004032 small', 'só as plantas ganham ficha, e nascem jovens');
select is(pg_temp.plant(), 'small:0:0', 'uma planta nova já vem regada');
select throws_ok(
  $$ insert into zone_plants (object_id, space_id) values
     ('00000000-0000-0000-0000-000000004031', '00000000-0000-0000-0000-000000004001') $$,
  '42501', 'Este objeto não é uma planta deste espaço', 'um sofá não ganha ficha de planta');
select throws_ok(
  $$ insert into zone_plants (object_id, space_id) values
     ('00000000-0000-0000-0000-000000004032', '00000000-0000-0000-0000-000000004002') $$,
  '42501', 'Este objeto não é uma planta deste espaço', 'a ficha é do espaço da planta');

-- =========================================================================
-- Quem trata das plantas
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000040f1');
select is((select count(*) from zone_plants)::int, 0, 'quem é de fora não vê as plantas');
select is(pg_temp.care('water'), 0, 'quem é de fora não rega');

select pg_temp.login('00000000-0000-0000-0000-0000000040b1');
select is((select count(*) from zone_plants)::int, 1, 'um membro comum vê as plantas');
select is(pg_temp.care('water'), 1, 'um membro comum rega');
select throws_ok($$ update zone_plants set size = 'large' $$, '42501', null, 'ninguém escolhe o tamanho à mão');
select throws_ok($$ update zone_plants set watered_at = now() + interval '1 year' $$, '42501', null, 'ninguém muda a data da rega à mão');
select throws_ok($$ insert into zone_plants (object_id, space_id, size) values
  ('00000000-0000-0000-0000-000000004031', '00000000-0000-0000-0000-000000004001', 'large') $$, '42501', null, 'nem cria uma ficha com o tamanho escolhido');
select throws_ok($$ delete from zone_plants $$, '42501', null, 'nem apaga a ficha');
reset role;
select ok(not has_any_column_privilege('anon', 'public.zone_plants', 'select')
      and not has_any_column_privilege('anon', 'public.zone_plants', 'insert')
      and not has_any_column_privilege('anon', 'public.zone_plants', 'update'), 'anon não chega às plantas');

-- =========================================================================
-- Regar
-- =========================================================================
select pg_temp.age('small', 6, 13);
select pg_temp.care('water');
select is(pg_temp.plant(), 'small:0:13', 'regar uma planta verde repõe a água, e ela ainda não cresce antes dos 14 dias');
select pg_temp.age('small', 6, 14);
select pg_temp.care('water');
select is(pg_temp.plant(), 'medium:0:0', 'ao fim de 14 dias bem tratada, uma planta jovem fica média');
select pg_temp.care('water');
select is(pg_temp.plant(), 'medium:0:0', 'regar outra vez logo a seguir não a faz crescer');
select pg_temp.age('medium', 3, 20);
select pg_temp.care('water');
select is(pg_temp.plant(), 'large:0:0', 'e mais 14 dias depois fica grande');
select pg_temp.age('large', 3, 40);
select pg_temp.care('water');
select is(pg_temp.plant(), 'large:0:40', 'grande é o tamanho máximo');
select pg_temp.age('small', 7, 30);
select pg_temp.care('water');
select is(pg_temp.plant(), 'small:0:0', 'uma planta murcha recupera com a rega, mas não cresce nessa altura');

-- =========================================================================
-- Podar
-- =========================================================================
select pg_temp.age('large', 2, 5);
select pg_temp.care('prune');
select is(pg_temp.plant(), 'medium:2:0', 'podar uma planta grande deixa-a média e não conta como rega');
select pg_temp.care('prune');
select is(pg_temp.plant(), 'small:2:0', 'e podar uma média deixa-a pequena');
select throws_ok($$ select pg_temp.care('prune') $$, '23514', 'Uma planta jovem ainda não se poda', 'uma planta jovem não se poda');

-- =========================================================================
-- Tratar das plantas e decorar não se atrapalham
-- =========================================================================
select pg_temp.age('large', 1, 1);
select pg_temp.login('00000000-0000-0000-0000-0000000040a1');
create temp table antes as select pg_temp.version('00000000-0000-0000-0000-000000004021') as v;
select pg_temp.care('water');
select is(pg_temp.version('00000000-0000-0000-0000-000000004021'), (select v from antes),
  'regar não conta como alteração da divisão');
select lives_ok(
  $$ select pg_temp.save(jsonb_build_array(
       pg_temp.obj('00000000-0000-0000-0000-000000004032', 'plant_monstera', '{"pot": "color_amber"}'),
       pg_temp.obj('00000000-0000-0000-0000-000000004033', 'chair'))) $$,
  'o admin guarda a divisão, já sem o sofá');
select is(pg_temp.plant(), 'large:0:1', 'guardar a decoração não mexe no tamanho nem na água');
update zone_objects set catalog_key = 'plant_fern' where id = '00000000-0000-0000-0000-000000004033';
select is((select count(*) from zone_plants)::int, 2, 'um objeto que passa a planta ganha ficha');

select lives_ok($$ select pg_temp.save('[]') $$, 'retirar as plantas da divisão');
select is((select count(*) from zone_plants)::int, 0, 'apaga também as fichas');
select lives_ok($$ select pg_temp.save(jsonb_build_array(pg_temp.obj('00000000-0000-0000-0000-000000004032', 'plant_cactus'))) $$,
  'colocar outra planta');
delete from spaces where id = '00000000-0000-0000-0000-000000004001';
reset role;
select is((select count(*) from zone_plants)::int, 0, 'apagar o espaço apaga as plantas');

select * from finish();
rollback;
