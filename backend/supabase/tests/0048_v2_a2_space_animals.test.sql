-- 0048 (A2): testes pgTAP dos animais do espaço. Todos os membros brincam com
-- eles, só admins os criam ou retiram, e o tempo não lhes faz mal nenhum.
begin;
create extension if not exists pgtap with schema extensions;
select plan(47);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000000048' || lpad(n::text, 2, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
grant execute on function pg_temp.pessoa(int), pg_temp.sou(int) to authenticated;

-- 1: admin. 2: membro. 3: de fora.
insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.pessoa(n), 'p' || n || '.48@test.pt', jsonb_build_object('display_name', 'Pessoa ' || n)
  from generate_series(1, 3) n;
insert into spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-00000048000a', 'Casa 48', pg_temp.pessoa(1)),
  ('00000000-0000-0000-0000-00000048000b', 'Outra casa', pg_temp.pessoa(3));
insert into space_members (space_id, user_id) values ('00000000-0000-0000-0000-00000048000a', pg_temp.pessoa(2));
insert into floorplans (id, space_id) values
  ('00000000-0000-0000-0000-00000048000f', '00000000-0000-0000-0000-00000048000a'),
  ('00000000-0000-0000-0000-00000048001f', '00000000-0000-0000-0000-00000048000b');
insert into zones (id, floorplan_id, space_id, name, x, y, width, height) values
  ('00000000-0000-0000-0000-000000480f01', '00000000-0000-0000-0000-00000048000f', '00000000-0000-0000-0000-00000048000a', 'Sala', 0, 0, 4, 4),
  ('00000000-0000-0000-0000-000000480f02', '00000000-0000-0000-0000-00000048000f', '00000000-0000-0000-0000-00000048000a', 'Quarto', 4, 0, 4, 4),
  ('00000000-0000-0000-0000-000000480f03', '00000000-0000-0000-0000-00000048001f', '00000000-0000-0000-0000-00000048000b', 'Sala', 0, 0, 4, 4);

-- =========================================================================
-- 1. Só admins criam
-- =========================================================================
select pg_temp.sou(1);
select lives_ok($$ insert into space_animals (id, space_id, species, name, zone_id) values
  ('00000000-0000-0000-0000-000000480a01', '00000000-0000-0000-0000-00000048000a', 'cao', 'Bobi', '00000000-0000-0000-0000-000000480f01') $$,
  'um admin cria um cão com nome e divisão');
select lives_ok($$ insert into space_animals (id, space_id, species, name, recipe) values
  ('00000000-0000-0000-0000-000000480a02', '00000000-0000-0000-0000-00000048000a', 'gato', 'Mia', '{"type": "animal", "species": "gato"}') $$,
  'e um gato, com o desenho do editor e sem divisão');
select throws_ok($$ insert into space_animals (space_id, species, name) values ('00000000-0000-0000-0000-00000048000a', 'peixe', 'Bolha') $$,
  '23514', null, 'só há cães e gatos');
select throws_ok($$ insert into space_animals (space_id, species, name, zone_id) values
  ('00000000-0000-0000-0000-00000048000a', 'cao', 'Rex', '00000000-0000-0000-0000-000000480f03') $$, '22023', null,
  'a divisão tem de ser do mesmo espaço');
select throws_ok($$ insert into space_animals (space_id, species, name) values ('00000000-0000-0000-0000-00000048000b', 'cao', 'Rex') $$,
  '42501', null, 'um admin não cria no espaço dos outros');
select throws_ok($$ insert into space_animals (space_id, species, name, fed_at) values
  ('00000000-0000-0000-0000-00000048000a', 'cao', 'Rex', now()) $$, '42501', null, 'as datas são do servidor');
select pg_temp.sou(2);
select throws_ok($$ insert into space_animals (space_id, species, name) values ('00000000-0000-0000-0000-00000048000a', 'cao', 'Rex') $$,
  '42501', null, 'um membro não cria');

-- =========================================================================
-- 2. Todos os membros brincam
-- =========================================================================
select is((select count(*)::int from space_animals), 2, 'um membro vê os animais');
select lives_ok($$ select interact_with_animal('00000000-0000-0000-0000-000000480a01', 'pet') $$, 'dá uma festa');
select ok((select petted_at = now() and played_at is null and fed_at is null from space_animals where name = 'Bobi'), 'fica só a data da festa');
select lives_ok($$ select interact_with_animal('00000000-0000-0000-0000-000000480a01', 'play') $$, 'brinca');
select lives_ok($$ select interact_with_animal('00000000-0000-0000-0000-000000480a01', 'feed') $$, 'alimenta');
select ok((select petted_at = now() and played_at = now() and fed_at = now() from space_animals where name = 'Bobi'), 'e cada coisa tem a sua data');
select ok((select num_nonnulls(petted_at, played_at, fed_at) = 0 from space_animals where name = 'Mia'), 'sem mexer no outro animal');
select throws_ok($$ select interact_with_animal('00000000-0000-0000-0000-000000480a01', 'hurt') $$, '22023', null, 'outra coisa qualquer é recusada');
select throws_ok($$ select interact_with_animal('00000000-0000-0000-0000-000000480a01', null) $$, '22023', null, 'e nada também');
select lives_ok($$ select move_animal('00000000-0000-0000-0000-000000480a01', '00000000-0000-0000-0000-000000480f02') $$, 'muda-o de divisão');
select is((select zone_id from space_animals where name = 'Bobi'), '00000000-0000-0000-0000-000000480f02'::uuid, 'e ele lá está');
select throws_ok($$ select move_animal('00000000-0000-0000-0000-000000480a01', '00000000-0000-0000-0000-000000480f03') $$, '22023', null,
  'mas não para outra casa');
select lives_ok($$ select move_animal('00000000-0000-0000-0000-000000480a02', null) $$, 'pode ficar sem divisão');

-- O que continua a ser só dos admins
update space_animals set name = 'Trocado';
delete from space_animals;
select set_eq($$ select name from space_animals $$, array['Bobi', 'Mia'], 'um membro não muda o nome nem retira');
select throws_ok($$ update space_animals set fed_at = null $$, '42501', null, 'nem mexe nas datas');
select pg_temp.sou(1);
select lives_ok($$ select interact_with_animal('00000000-0000-0000-0000-000000480a02', 'pet') $$, 'um admin também brinca');
update space_animals set name = 'Bobby' where name = 'Bobi';
select is((select name from space_animals where id = '00000000-0000-0000-0000-000000480a01'), 'Bobby', 'um admin muda o nome');
select ok((select fed_at is not null and zone_id is not null from space_animals where name = 'Bobby'), 'e o que não vem no pedido fica igual');
select throws_ok($$ update space_animals set species = 'gato' $$, '42501', null, 'a espécie não muda');
select throws_ok($$ update space_animals set space_id = '00000000-0000-0000-0000-00000048000b' $$, '42501', null, 'nem o espaço');

-- =========================================================================
-- 3. Quem é de fora
-- =========================================================================
select pg_temp.sou(3);
select is((select count(*)::int from space_animals), 0, 'quem é de fora não vê');
select throws_ok($$ select interact_with_animal('00000000-0000-0000-0000-000000480a01', 'pet') $$, '42501', null, 'nem dá festas');
select throws_ok($$ select move_animal('00000000-0000-0000-0000-000000480a01', null) $$, '42501', null, 'nem muda de divisão');
select throws_ok($$ select move_animal('00000000-0000-0000-0000-0000004809ff', null) $$, '42501', 'Este animal não é de um espaço teu',
  'e um animal que não existe dá o mesmo erro');
reset role;
set local role anon;
select throws_ok($$ select * from space_animals $$, '42501', null, 'sem sessão não se lê');
select throws_ok($$ select interact_with_animal('00000000-0000-0000-0000-000000480a01', 'pet') $$, '42501', null, 'nem se brinca');
reset role;

-- =========================================================================
-- 4. Nunca adoecem, fogem ou morrem
-- =========================================================================
update space_animals set created_at = now() - interval '5 years', petted_at = now() - interval '5 years',
       played_at = null, fed_at = now() - interval '5 years';
select pg_temp.sou(2);
select is((select count(*)::int from space_animals), 2, 'cinco anos sem comer e continuam cá os dois');
select lives_ok($$ select interact_with_animal('00000000-0000-0000-0000-000000480a01', 'play') $$, 'prontos para brincar');
reset role;
select set_eq($$ select column_name::text from information_schema.columns where table_schema = 'public' and table_name = 'space_animals' $$,
  array['id', 'space_id', 'species', 'name', 'zone_id', 'recipe', 'petted_at', 'played_at', 'fed_at', 'created_at'],
  'não há onde guardar uma doença, uma fuga ou uma morte, nem quem lhes deu atenção');

-- Apagar a divisão ou trocar a planta não leva o animal, e a app 1.0 pode fazer as duas
select pg_temp.sou(1);
select lives_ok($$ delete from zones where id = '00000000-0000-0000-0000-000000480f02' $$, 'apaga-se a divisão onde ele está');
select ok((select zone_id is null from space_animals where name = 'Bobby'), 'e ele fica, sem divisão');
select move_animal('00000000-0000-0000-0000-000000480a01', '00000000-0000-0000-0000-000000480f01');
select lives_ok($$ delete from floorplans where id = '00000000-0000-0000-0000-00000048000f' $$, 'apaga-se a planta toda');
select is((select count(*)::int from space_animals), 2, 'e continuam os dois');

-- =========================================================================
-- 5. Limite, retirar e apagar
-- =========================================================================
select lives_ok($$ insert into space_animals (space_id, species, name)
  select '00000000-0000-0000-0000-00000048000a', 'gato', 'Gato ' || n from generate_series(3, 10) n $$, 'cabem 10 por espaço');
select throws_ok($$ insert into space_animals (space_id, species, name) values ('00000000-0000-0000-0000-00000048000a', 'gato', 'Mais um') $$,
  '23514', 'Cada espaço tem no máximo 10 animais', 'o 11.º é recusado');
delete from space_animals where name = 'Mia';
select is((select count(*)::int from space_animals), 9, 'um admin retira um animal');
reset role;
insert into avatars (owner_id, kind, name, recipe) values (pg_temp.pessoa(1), 'animal', 'Rex', '{"type": "animal"}');
select is_empty($$ select conname from pg_constraint where contype = 'f' and conrelid = 'public.space_animals'::regclass
                    and confrelid in ('auth.users'::regclass, 'public.profiles'::regclass) $$,
  'os animais não apontam para pessoas: a exportação não muda');
select lives_ok($$ delete from auth.users where id = pg_temp.pessoa(1) $$, 'o admin apaga a conta');
select is((select count(*)::int from space_animals where space_id = '00000000-0000-0000-0000-00000048000a'), 9, 'e os animais ficam com o espaço');
delete from spaces where id = '00000000-0000-0000-0000-00000048000a';
select is((select count(*)::int from space_animals), 0, 'só vão com o próprio espaço');

select * from finish();
rollback;
