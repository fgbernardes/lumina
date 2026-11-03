begin;
create extension if not exists pgtap with schema extensions;
select plan(19);

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

create temp table s8(id uuid);
grant all on s8 to public;

-- ========== Perfil automático (handle_new_user) ==========
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000008a1', 'ana@test.pt', '{"display_name":"  Ana  "}'),
  ('00000000-0000-0000-0000-0000000008b2', 'bruno.silva@test.pt', '{}'),
  ('00000000-0000-0000-0000-0000000008c3', 'carla@test.pt', '{"display_name":"   "}');

select is((select display_name from profiles where id = '00000000-0000-0000-0000-0000000008a1'),
  'Ana', 'Perfil criado com display_name dos metadados');
select is((select display_name from profiles where id = '00000000-0000-0000-0000-0000000008b2'),
  'bruno.silva', 'Sem display_name usa a parte do email antes do @');
select is((select display_name from profiles where id = '00000000-0000-0000-0000-0000000008c3'),
  'carla', 'display_name em branco também usa o email');
select is((select locale from profiles where id = '00000000-0000-0000-0000-0000000008a1'),
  'pt-PT', 'Perfil fica com locale pt-PT');
select is((select count(*) from profiles where id in (
  '00000000-0000-0000-0000-0000000008a1', '00000000-0000-0000-0000-0000000008b2',
  '00000000-0000-0000-0000-0000000008c3'))::int, 3, 'Um perfil por utilizador novo');
select matches(pg_get_functiondef('public.handle_new_user()'::regprocedure),
  'on conflict \(id\) do nothing', 'handle_new_user é idempotente (on conflict)');
select is((select count(*) from pg_trigger
  where tgname = 'on_auth_user_created' and tgrelid = 'auth.users'::regclass)::int,
  1, 'Trigger on_auth_user_created existe em auth.users');

-- ========== create_space ==========
select ok(not has_function_privilege('anon', 'public.create_space(text, space_kind)', 'execute'),
  'anon não pode executar create_space');
-- Sem sessão
select throws_ok($$ select create_space('Casa', 'house') $$,
  '28000', null, 'create_space sem sessão é recusado');

select pg_temp.login('00000000-0000-0000-0000-0000000008a1');
select throws_ok($$ select create_space('   ', 'house') $$,
  '22023', null, 'Nome vazio é recusado');
select throws_ok($$ select create_space(repeat('x', 81), 'house') $$,
  '22023', null, 'Nome com mais de 80 caracteres é recusado');
select throws_ok($$ select create_space(null, 'house') $$,
  '22023', null, 'Nome nulo é recusado');

insert into pg_temp.s8 select create_space('  Casa da Ana  ', 'house');

select is((select count(*) from spaces where id = (select id from pg_temp.s8))::int,
  1, 'Criador lê o espaço logo a seguir');
select is((select name from spaces where id = (select id from pg_temp.s8)),
  'Casa da Ana', 'Nome guardado sem espaços à volta');
select is((select created_by from spaces where id = (select id from pg_temp.s8)),
  '00000000-0000-0000-0000-0000000008a1'::uuid, 'created_by é o utilizador da sessão');
select is((select role::text || '/' || relationship::text from space_members
            where space_id = (select id from pg_temp.s8)),
  'admin/owner', 'Criador fica admin e owner');
select is((select count(*) from space_members where space_id = (select id from pg_temp.s8))::int,
  1, 'Membro não é duplicado');
select lives_ok($$ select create_space(repeat('y', 80), 'shared_office') $$,
  'Nome com 80 caracteres é aceite');

-- Outro utilizador não vê o espaço da Ana
select pg_temp.login('00000000-0000-0000-0000-0000000008b2');
select is((select count(*) from spaces where id = (select id from pg_temp.s8))::int,
  0, 'Outro utilizador não vê o espaço');

select * from finish();
rollback;
