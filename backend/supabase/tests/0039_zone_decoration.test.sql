-- 0039: personalização das divisões (chão, cor das paredes e objetos).
begin;
create extension if not exists pgtap with schema extensions;
select plan(55);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000039a1', 'a39@test.pt'),
  ('00000000-0000-0000-0000-0000000039b1', 'b39@test.pt'),
  ('00000000-0000-0000-0000-0000000039f1', 'f39@test.pt');

create function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Um objeto para a lista de save_zone_decoration.
create function pg_temp.obj(p_id text, p_key text, p_x int default 500, p_y int default 500,
                            p_rotation int default 0, p_order int default 0) returns jsonb language sql as $$
  select jsonb_build_object('id', p_id, 'catalog_key', p_key, 'x', p_x, 'y', p_y,
                            'rotation', p_rotation, 'sort_order', p_order);
$$;

-- p_n objetos novos.
create function pg_temp.many(p_n int) returns jsonb language sql as $$
  select coalesce(jsonb_agg(pg_temp.obj(gen_random_uuid()::text, 'chair')), '[]')
    from generate_series(1, p_n);
$$;

-- A versão que a app leria agora.
create function pg_temp.version(p_zone uuid) returns timestamptz language sql as $$
  select greatest((select updated_at from public.zone_styles where zone_id = p_zone),
                  (select max(updated_at) from public.zone_objects where zone_id = p_zone));
$$;

-- Guarda sobre a versão atual, como faz a app.
create function pg_temp.save(p_zone uuid, p_objects jsonb, p_floor text default null, p_wall text default null)
returns timestamptz language sql as $$
  select public.save_zone_decoration(p_zone, p_floor, p_wall, p_objects, pg_temp.version(p_zone));
$$;

-- O que ficou guardado numa divisão, por ordem.
create function pg_temp.objects(p_zone uuid) returns text language sql as $$
  select coalesce(string_agg(concat_ws(':', catalog_key, x, y, rotation, sort_order), ' ' order by sort_order, catalog_key), 'nada')
    from public.zone_objects where zone_id = p_zone;
$$;

-- Linhas mudadas por uma instrução.
create function pg_temp.touched(p_sql text) returns int language plpgsql as $$
declare n int;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
end $$;

-- Casa 39: A (dono), B (membro). Garagem 39: também de A. F é de fora.
insert into public.spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-000000003901', 'Casa 39', '00000000-0000-0000-0000-0000000039a1'),
  ('00000000-0000-0000-0000-000000003902', 'Garagem 39', '00000000-0000-0000-0000-0000000039a1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-000000003901', '00000000-0000-0000-0000-0000000039b1', 'member', 'tenant');
insert into public.floorplans (id, space_id) values
  ('00000000-0000-0000-0000-000000003911', '00000000-0000-0000-0000-000000003901'),
  ('00000000-0000-0000-0000-000000003912', '00000000-0000-0000-0000-000000003902');
insert into public.zones (id, floorplan_id, space_id, name, kind, x, y, width, height) values
  ('00000000-0000-0000-0000-000000003921', '00000000-0000-0000-0000-000000003911', '00000000-0000-0000-0000-000000003901', 'Sala', 'living_room', 0, 0, 7, 5),
  ('00000000-0000-0000-0000-000000003922', '00000000-0000-0000-0000-000000003911', '00000000-0000-0000-0000-000000003901', 'Cozinha', 'kitchen', 7, 0, 5, 5),
  ('00000000-0000-0000-0000-000000003923', '00000000-0000-0000-0000-000000003912', '00000000-0000-0000-0000-000000003902', 'Lugar', 'garage_bay', 0, 0, 6, 8);

-- =========================================================================
-- Guardar e ler
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000039a1');
select isnt(
  save_zone_decoration('00000000-0000-0000-0000-000000003921', 'floor_grass', 'wall_ink',
    jsonb_build_array(
      pg_temp.obj('00000000-0000-0000-0000-000000003931', 'rug_round', 500, 400),
      pg_temp.obj('00000000-0000-0000-0000-000000003932', 'sofa_2', 500, 500, 90, 1))),
  null, 'admin guarda a decoração de uma divisão');
select is((select concat_ws(':', floor_key, wall_color_key, space_id) from zone_styles
            where zone_id = '00000000-0000-0000-0000-000000003921'),
  'floor_grass:wall_ink:00000000-0000-0000-0000-000000003901', 'o chão e a cor ficam guardados');
select is(pg_temp.objects('00000000-0000-0000-0000-000000003921'),
  'rug_round:500:400:0:0 sofa_2:500:500:90:1', 'os objetos ficam guardados');
select is(pg_temp.version('00000000-0000-0000-0000-000000003921'), now(),
  'a marca de tempo é a da gravação');

select pg_temp.login('00000000-0000-0000-0000-0000000039b1');
select is((select count(*) from zone_styles)::int, 1, 'membro comum lê a decoração: o estilo');
select is((select count(*) from zone_objects)::int, 2, 'membro comum lê a decoração: os objetos');

-- =========================================================================
-- Quem não pode
-- =========================================================================
select throws_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-000000003921', '[]') $$,
  '42501', 'Sem permissão para decorar esta divisão', 'membro comum não guarda a decoração');
select throws_ok(
  $$ insert into zone_objects (zone_id, space_id, catalog_key, x, y) values
     ('00000000-0000-0000-0000-000000003921', '00000000-0000-0000-0000-000000003901', 'chair', 1, 1) $$,
  '42501', null, 'membro comum não insere objetos diretamente');
select is(pg_temp.touched($$ update zone_objects set x = 1 $$), 0, 'membro comum não altera objetos diretamente');
select is(pg_temp.touched($$ delete from zone_objects $$), 0, 'membro comum não apaga objetos diretamente');
select throws_ok(
  $$ insert into zone_styles (zone_id, space_id) values
     ('00000000-0000-0000-0000-000000003922', '00000000-0000-0000-0000-000000003901') $$,
  '42501', null, 'membro comum não insere estilos diretamente');
select is(pg_temp.touched($$ update zone_styles set floor_key = null $$), 0, 'membro comum não altera estilos diretamente');
select is(pg_temp.touched($$ delete from zone_styles $$), 0, 'membro comum não apaga estilos diretamente');

select pg_temp.login('00000000-0000-0000-0000-0000000039f1');
select is((select count(*) from zone_styles)::int + (select count(*) from zone_objects)::int, 0,
  'não membro não lê decoração');
select throws_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-000000003921', '[]') $$,
  '42501', 'Sem permissão para decorar esta divisão', 'não membro não escreve decoração');
select throws_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-00000000dead', '[]') $$,
  '42501', 'Sem permissão para decorar esta divisão', 'uma divisão que não existe dá a mesma mensagem');
select throws_ok(
  $$ insert into zone_objects (zone_id, space_id, catalog_key, x, y) values
     ('00000000-0000-0000-0000-000000003921', '00000000-0000-0000-0000-000000003901', 'chair', 1, 1) $$,
  '42501', null, 'não membro não insere objetos diretamente');

reset role;
select is((select string_agg(papel || ' ' || tabela || ' ' || privilegio, ', ')
             from unnest(array['anon', 'public']) papel,
                  unnest(array['public.zone_styles', 'public.zone_objects']) tabela,
                  unnest(array['select', 'insert', 'update', 'delete', 'truncate', 'references', 'trigger']) privilegio
            where has_table_privilege(papel, tabela, privilegio)),
  null, 'anon não tem acesso às tabelas de decoração');
select is((select string_agg(tabela || ' ' || privilegio, ', ')
             from unnest(array['public.zone_styles', 'public.zone_objects']) tabela,
                  unnest(array['truncate', 'references', 'trigger']) privilegio
            where has_table_privilege('authenticated', tabela, privilegio)),
  null, 'authenticated só lê e escreve linhas');
select ok(not has_function_privilege('anon', 'public.save_zone_decoration(uuid,text,text,jsonb,timestamptz)', 'execute')
      and not has_function_privilege('public', 'public.save_zone_decoration(uuid,text,text,jsonb,timestamptz)', 'execute'),
  'anon e public não executam save_zone_decoration');
select ok(not has_function_privilege('authenticated', 'public.validate_zone_decor()', 'execute'),
  'ninguém chama a função do trigger à mão');

-- =========================================================================
-- Ligação à divisão e ao espaço
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000039a1');
select throws_ok(
  $$ insert into zone_objects (zone_id, space_id, catalog_key, x, y) values
     ('00000000-0000-0000-0000-000000003921', '00000000-0000-0000-0000-000000003902', 'chair', 1, 1) $$,
  '42501', 'A decoração e a divisão são de espaços diferentes', 'decoração com espaço diferente da divisão é recusada: objeto');
select throws_ok(
  $$ insert into zone_styles (zone_id, space_id) values
     ('00000000-0000-0000-0000-000000003922', '00000000-0000-0000-0000-000000003902') $$,
  '42501', 'A decoração e a divisão são de espaços diferentes', 'decoração com espaço diferente da divisão é recusada: estilo');
select throws_ok(
  $$ update zone_objects set zone_id = '00000000-0000-0000-0000-000000003922' $$,
  '42501', 'A decoração não muda de divisão nem de espaço', 'decoração não muda de divisão');
select throws_ok(
  $$ update zone_styles set zone_id = '00000000-0000-0000-0000-000000003923',
                            space_id = '00000000-0000-0000-0000-000000003902' $$,
  '42501', 'A decoração não muda de divisão nem de espaço', 'decoração não muda de espaço');

-- =========================================================================
-- Listas fechadas e valores
-- =========================================================================
select throws_ok($$ select pg_temp.save('00000000-0000-0000-0000-000000003922', '[]', 'floor_lava') $$,
  '23514', null, 'chão fora da lista é recusado');
select throws_ok($$ select pg_temp.save('00000000-0000-0000-0000-000000003922', '[]', null, 'wall_pink') $$,
  '23514', null, 'cor de parede fora da lista é recusada');
select throws_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-000000003922', jsonb_build_array(pg_temp.obj(gen_random_uuid()::text, 'piano'))) $$,
  '23514', null, 'objeto fora da lista é recusado');
select throws_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-000000003922', jsonb_build_array(pg_temp.obj(gen_random_uuid()::text, 'chair', 1001))) $$,
  '23514', null, 'posição acima de 1000 é recusada');
select throws_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-000000003922', jsonb_build_array(pg_temp.obj(gen_random_uuid()::text, 'chair', 0, -1))) $$,
  '23514', null, 'posição abaixo de 0 é recusada');
select throws_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-000000003922', jsonb_build_array(pg_temp.obj(gen_random_uuid()::text, 'chair', 0, 0, 45))) $$,
  '23514', null, 'rotação fora de 0, 90, 180 e 270 é recusada');
select throws_ok($$ select pg_temp.save('00000000-0000-0000-0000-000000003922', '{"id": 1}') $$,
  '22023', 'A lista de objetos é inválida', 'os objetos têm de vir numa lista');
select throws_ok($$ select pg_temp.save('00000000-0000-0000-0000-000000003922', null) $$,
  '22023', 'A lista de objetos é inválida', 'sem lista não se apaga nada por engano');
select throws_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-000000003922', pg_temp.many(1) || '[{"catalog_key": "chair"}]') $$,
  '22023', 'Cada objeto precisa de um id próprio', 'um objeto sem id é recusado');
select throws_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-000000003922', jsonb_build_array(
       pg_temp.obj('00000000-0000-0000-0000-000000003941', 'chair'),
       pg_temp.obj('00000000-0000-0000-0000-000000003941', 'desk'))) $$,
  '22023', 'Cada objeto precisa de um id próprio', 'dois objetos com o mesmo id são recusados');
select is((select count(*) from zone_styles where zone_id = '00000000-0000-0000-0000-000000003922')::int, 0,
  'uma gravação recusada não deixa nada para trás');

-- A lista aceite é a do pedido, por inteiro.
select lives_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-000000003922', '[]', f, w) from
     unnest(array['floor_wood_light', 'floor_wood_honey', 'floor_tile_mint', 'floor_tile_cream', 'floor_concrete',
                  'floor_stone', 'floor_grass', 'floor_carpet_lavender', null]) f,
     unnest(array['wall_ink', 'wall_green_night', 'wall_teal_night', 'wall_slate', 'wall_lavender_night',
                  'wall_amber_night', null]) w $$,
  'os 8 chãos e as 6 cores de parede são aceites, e null é o aspeto por defeito');

-- =========================================================================
-- Substituir, versões e ids
-- =========================================================================
select lives_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-000000003921', jsonb_build_array(
       pg_temp.obj('00000000-0000-0000-0000-000000003932', 'sofa_2', 300, 700, 180, 0),
       pg_temp.obj('00000000-0000-0000-0000-000000003933', 'plant_pot', 900, 900, 0, 1))) $$,
  'guardar uma lista nova');
select is(pg_temp.objects('00000000-0000-0000-0000-000000003921'),
  'sofa_2:300:700:180:0 plant_pot:900:900:0:1', 'guardar substitui a lista de objetos da divisão');
select is((select concat_ws(':', floor_key, wall_color_key) from zone_styles
            where zone_id = '00000000-0000-0000-0000-000000003921'), '', 'null volta ao chão e à cor de sempre');
select throws_ok(
  $$ select pg_temp.save('00000000-0000-0000-0000-000000003922', jsonb_build_array(
       pg_temp.obj('00000000-0000-0000-0000-000000003932', 'sofa_2'))) $$,
  '42501', 'Há um objeto que é de outra divisão', 'guardar não aceita objeto de outra divisão');

select throws_ok(
  $$ select save_zone_decoration('00000000-0000-0000-0000-000000003921', 'floor_stone', null, '[]',
                                 now() - interval '1 hour') $$,
  'PT409', 'A divisão foi alterada por outra pessoa', 'guardar com versão antiga dá conflito');
select throws_ok(
  $$ select save_zone_decoration('00000000-0000-0000-0000-000000003921', 'floor_stone', null, '[]') $$,
  'PT409', 'A divisão foi alterada por outra pessoa',
  'quem leu a divisão ainda sem decoração também dá pela alteração');
select is(pg_temp.objects('00000000-0000-0000-0000-000000003921'),
  'sofa_2:300:700:180:0 plant_pot:900:900:0:1', 'o conflito não altera nada');
select throws_ok(
  $$ select save_zone_decoration('00000000-0000-0000-0000-000000003923', null, null, '[]', now()) $$,
  'PT409', null, 'uma versão que já não existe também é conflito');

-- =========================================================================
-- Limites
-- =========================================================================
select throws_ok($$ select pg_temp.save('00000000-0000-0000-0000-000000003922', pg_temp.many(21)) $$,
  '23514', 'Uma divisão tem no máximo 20 objetos', 'mais de 20 objetos numa divisão é recusado');
select lives_ok($$ select pg_temp.save('00000000-0000-0000-0000-000000003922', pg_temp.many(20)) $$,
  '20 objetos numa divisão são aceites');
select lives_ok($$ select pg_temp.save('00000000-0000-0000-0000-000000003922', pg_temp.many(20)) $$,
  'uma divisão cheia troca os 20 objetos de uma vez');
select throws_ok(
  $$ insert into zone_objects (zone_id, space_id, catalog_key, x, y) values
     ('00000000-0000-0000-0000-000000003922', '00000000-0000-0000-0000-000000003901', 'chair', 1, 1) $$,
  '23514', 'Uma divisão tem no máximo 20 objetos', 'o limite também vale para quem escreve à mão');

-- 22 na sala e na cozinha, mais 8 divisões com 20 e uma com 18: 200.
insert into zones (id, floorplan_id, space_id, name, x, y, width, height)
select ('00000000-0000-0000-0000-0000000395' || lpad(n::text, 2, '0'))::uuid, '00000000-0000-0000-0000-000000003911',
       '00000000-0000-0000-0000-000000003901', 'Divisão ' || n, 0, 0, 3, 3 from generate_series(1, 10) n;
select lives_ok(
  $$ select pg_temp.save(('00000000-0000-0000-0000-0000000395' || lpad(n::text, 2, '0'))::uuid,
                         pg_temp.many(case n when 9 then 18 else 20 end)) from generate_series(1, 9) n $$,
  '200 objetos num espaço são aceites');
select throws_ok($$ select pg_temp.save('00000000-0000-0000-0000-000000039510', pg_temp.many(1)) $$,
  '23514', 'Um espaço tem no máximo 200 objetos', 'mais de 200 objetos num espaço é recusado');
select lives_ok($$ select pg_temp.save('00000000-0000-0000-0000-000000003923', pg_temp.many(1)) $$,
  'o limite de um espaço não conta para o outro');

-- =========================================================================
-- Apagar em cascata
-- =========================================================================
delete from zones where id = '00000000-0000-0000-0000-000000003922';
select is((select count(*) from zone_objects where zone_id = '00000000-0000-0000-0000-000000003922')::int
        + (select count(*) from zone_styles where zone_id = '00000000-0000-0000-0000-000000003922')::int,
  0, 'apagar divisão apaga a sua decoração');
select apply_floorplan_template('00000000-0000-0000-0000-000000003901', 'a0000000-0000-0000-0000-000000000001');
select is((select count(*) from zone_objects where space_id = '00000000-0000-0000-0000-000000003901')::int
        + (select count(*) from zone_styles where space_id = '00000000-0000-0000-0000-000000003901')::int,
  0, 'aplicar modelo apaga a decoração das divisões antigas');
delete from spaces where id = '00000000-0000-0000-0000-000000003902';
reset role;
select is((select count(*) from zone_objects)::int + (select count(*) from zone_styles)::int, 0,
  'apagar espaço apaga a decoração');

select * from finish();
rollback;
