-- 0041: pedras brancas nas plantas (ADR-065) e avatares guardados (ADR-066).
begin;
create extension if not exists pgtap with schema extensions;
select plan(43);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000041a1', 'a41@test.pt'),
  ('00000000-0000-0000-0000-0000000041b1', 'b41@test.pt'),
  ('00000000-0000-0000-0000-0000000041f1', 'f41@test.pt');

create function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

create function pg_temp.obj(p_id text, p_key text, p_pebbles boolean default null) returns jsonb language sql as $$
  select jsonb_build_object('id', p_id, 'catalog_key', p_key, 'x', 500, 'y', 500, 'rotation', 0, 'sort_order', 0)
         || case when p_pebbles is null then '{}' else jsonb_build_object('pebbles', p_pebbles) end;
$$;

create function pg_temp.save(p_objects jsonb) returns timestamptz language sql as $$
  select public.save_zone_decoration('00000000-0000-0000-0000-000000004121', null, null, p_objects,
    (select greatest((select updated_at from public.zone_styles where zone_id = '00000000-0000-0000-0000-000000004121'),
                     (select max(updated_at) from public.zone_objects where zone_id = '00000000-0000-0000-0000-000000004121'))));
$$;

create function pg_temp.pebbles() returns boolean language sql as $$
  select pebbles from public.zone_objects where id = '00000000-0000-0000-0000-000000004132';
$$;

create function pg_temp.touched(p_sql text) returns int language plpgsql as $$
declare n int;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
end $$;

-- Casa 41: A (dono) e B (membro comum). F é de fora.
insert into public.spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-000000004101', 'Casa 41', '00000000-0000-0000-0000-0000000041a1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-000000004101', '00000000-0000-0000-0000-0000000041b1', 'member', 'tenant');
insert into public.floorplans (id, space_id) values
  ('00000000-0000-0000-0000-000000004111', '00000000-0000-0000-0000-000000004101');
insert into public.zones (id, floorplan_id, space_id, name, kind, x, y, width, height) values
  ('00000000-0000-0000-0000-000000004121', '00000000-0000-0000-0000-000000004111',
   '00000000-0000-0000-0000-000000004101', 'Sala', 'living_room', 0, 0, 7, 5);

-- =========================================================================
-- Pedras brancas
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000041a1');
select lives_ok($$ select pg_temp.save(jsonb_build_array(pg_temp.obj('00000000-0000-0000-0000-000000004132', 'plant_fern'))) $$,
  'uma app antiga coloca uma planta sem falar de pedras');
select is(pg_temp.pebbles(), false, 'as pedras vêm desligadas');
select lives_ok($$ select pg_temp.save(jsonb_build_array(pg_temp.obj('00000000-0000-0000-0000-000000004132', 'plant_fern', true))) $$,
  'pôr pedras');
select is(pg_temp.pebbles(), true, 'fica guardado');
select pg_temp.save(jsonb_build_array(pg_temp.obj('00000000-0000-0000-0000-000000004132', 'plant_fern')));
select is(pg_temp.pebbles(), true, 'uma app antiga, que não manda as pedras, não as tira');
select pg_temp.save(jsonb_build_array(pg_temp.obj('00000000-0000-0000-0000-000000004132', 'plant_fern', false)));
select is(pg_temp.pebbles(), false, 'tirar as pedras');
select throws_ok(
  $$ select pg_temp.save(jsonb_build_array(pg_temp.obj('00000000-0000-0000-0000-000000004133', 'chair', true))) $$,
  '23514', null, 'uma cadeira não tem pedras');
select pg_temp.save(jsonb_build_array(pg_temp.obj('00000000-0000-0000-0000-000000004134', 'planter', true)));
select is((select pebbles from zone_objects where id = '00000000-0000-0000-0000-000000004134'), true,
  'uma planta nova já pode nascer com pedras');
select pg_temp.login('00000000-0000-0000-0000-0000000041b1');
select throws_ok(
  $$ select pg_temp.save(jsonb_build_array(pg_temp.obj('00000000-0000-0000-0000-000000004134', 'planter', false))) $$,
  '42501', null, 'um membro comum não muda as pedras');

-- =========================================================================
-- Avatares: guardar
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000041a1');
select lives_ok($$ insert into avatars (kind, recipe) values ('pessoa', '{"type": "pessoa", "layers": {}}') $$,
  'cada pessoa guarda o seu avatar');
select is((select owner_id from avatars), '00000000-0000-0000-0000-0000000041a1', 'que fica no nome dela');
select throws_ok($$ insert into avatars (kind, recipe) values ('pessoa', '{"type": "pessoa"}') $$, '23505', null, 'e só tem um');
select lives_ok($$ insert into avatars (kind, name, recipe) values ('animal', 'Bolota', '{"type": "animal"}') $$, 'guarda também um animal');
select lives_ok($$ insert into avatars (kind, name, recipe) values ('animal', 'Trovão', '{"type": "animal"}') $$, 'e outro');
select throws_ok(
  $$ insert into avatars (owner_id, kind, recipe) values ('00000000-0000-0000-0000-0000000041b1', 'pessoa', '{"type": "pessoa"}') $$,
  '42501', null, 'ninguém cria um avatar no nome de outra pessoa');
select throws_ok($$ insert into avatars (kind, recipe) values ('robô', '{"type": "robô"}') $$, '23514', null, 'só há pessoas e animais');
select throws_ok($$ insert into avatars (kind, name, recipe) values ('animal', 'X', '{"type": "pessoa"}') $$, '23514', null, 'a receita tem de ser do mesmo tipo');
select throws_ok($$ insert into avatars (kind, name, recipe) values ('animal', 'X', '{}') $$, '23514', null, 'e tem de dizer o tipo');
select throws_ok($$ insert into avatars (kind, name, recipe) values ('animal', 'X', '[]') $$, '23514', null, 'uma lista não é uma receita');
select throws_ok(
  $$ insert into avatars (kind, name, recipe) values ('animal', 'X', jsonb_build_object('type', 'animal', 'lixo', repeat('a', 4000))) $$,
  '23514', null, 'uma receita enorme é recusada');
select throws_ok($$ insert into avatars (kind, recipe) values ('animal', '{"type": "animal"}') $$, '23514', null, 'um animal precisa de nome');
select throws_ok($$ insert into avatars (kind, name, recipe) values ('animal', '   ', '{"type": "animal"}') $$, '23514', null, 'e não pode ser só espaços');
select throws_ok($$ insert into avatars (kind, name, recipe) values ('animal', repeat('a', 41), '{"type": "animal"}') $$, '23514', null, 'nem ter mais de 40 letras');

-- Limite de animais
select lives_ok(
  $$ insert into avatars (kind, name, recipe) select 'animal', 'Peixe ' || i, '{"type": "animal"}' from generate_series(1, 8) i $$,
  'até 10 animais');
select throws_ok($$ insert into avatars (kind, name, recipe) values ('animal', 'A mais', '{"type": "animal"}') $$,
  '23514', 'Cada pessoa tem no máximo 10 animais', 'o décimo primeiro é recusado');
delete from avatars where name like 'Peixe%';

-- Mudar
select is(pg_temp.touched($$ update avatars set recipe = '{"type": "pessoa", "v": 2}' where kind = 'pessoa' $$), 1, 'mudar o próprio avatar');
select is(pg_temp.touched($$ update avatars set name = 'Bolotinha' where name = 'Bolota' $$), 1, 'mudar o nome do animal');
select throws_ok($$ update avatars set owner_id = '00000000-0000-0000-0000-0000000041b1' $$, '42501', null, 'o dono não se muda');
select throws_ok($$ update avatars set kind = 'animal' $$, '42501', null, 'nem o tipo');

-- =========================================================================
-- Quem vê e quem mexe
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000041b1');
select is((select count(*) from avatars)::int, 3, 'quem partilha o espaço vê os avatares');
select is(pg_temp.touched($$ update avatars set name = 'Meu' where kind = 'animal' $$), 0, 'mas não os muda');
select is(pg_temp.touched($$ delete from avatars $$), 0, 'nem os apaga');
select pg_temp.login('00000000-0000-0000-0000-0000000041f1');
select is((select count(*) from avatars)::int, 0, 'quem é de fora não vê nada');
select lives_ok($$ insert into avatars (kind, recipe) values ('pessoa', '{"type": "pessoa"}') $$, 'mas tem o seu, mesmo sem espaço');
select is((select count(*) from avatars)::int, 1, 'e vê só esse');
reset role;
select ok(not has_table_privilege('anon', 'public.avatars', 'select')
      and not has_any_column_privilege('anon', 'public.avatars', 'insert')
      and not has_any_column_privilege('anon', 'public.avatars', 'update')
      and not has_table_privilege('anon', 'public.avatars', 'delete'), 'anon não chega aos avatares');

-- =========================================================================
-- Exportar, sair e apagar a conta
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000041a1');
select is(jsonb_array_length(export_my_data() -> 'avatars'), 3, 'a exportação traz os três avatares');
select is(export_my_data() -> 'avatars' -> 0 -> 'recipe', '{"type": "pessoa", "v": 2}', 'com a receita');
select is(pg_temp.touched($$ delete from avatars where name = 'Trovão' $$), 1, 'apagar um animal');
select pg_temp.login('00000000-0000-0000-0000-0000000041b1');
select is(export_my_data() -> 'avatars', '[]', 'a exportação não traz os avatares dos outros');
delete from space_members where user_id = '00000000-0000-0000-0000-0000000041b1';
select is((select count(*) from avatars)::int, 0, 'quem sai do espaço deixa de ver os avatares');
select pg_temp.login('00000000-0000-0000-0000-0000000041f1');
select lives_ok($$ select delete_my_account() $$, 'apagar a conta');
reset role;
select is((select count(*) from avatars where owner_id = '00000000-0000-0000-0000-0000000041f1')::int, 0, 'leva o avatar com ela');

select * from finish();
rollback;
