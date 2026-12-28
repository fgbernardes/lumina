-- 0016: colunas do perfil e da linha de membro (R-01 e)
-- A3 (alta, auditorias do Claude de 10/12 e 13/12/2026): qualquer colega de
-- espaço lia a data de nascimento e o género.
-- N4 (alta, auditoria de 13/12/2026): o admin trocava o user_id ou o space_id
-- de uma linha de space_members e metia lá quem quisesse.
-- Nomes dos testes do ficheiro do Claude «0016_profile_member_owner.test.sql»
-- (14/12/2026), sem a parte do S3, que fica para o R-01 k.
begin;
create extension if not exists pgtap with schema extensions;
select plan(16);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.pt'),
  ('00000000-0000-0000-0000-00000000000d', 'd@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Privilégios (vistos antes de qualquer login)
select ok(not has_column_privilege('authenticated', 'public.profiles', 'birth_date', 'select')
          and not has_column_privilege('authenticated', 'public.profiles', 'gender', 'select'),
  'authenticated não tem SELECT em birth_date nem gender');
select ok(not has_table_privilege('anon', 'public.profiles', 'select')
          and not has_column_privilege('anon', 'public.profiles', 'display_name', 'select'),
  'anon não lê perfis');
select is((select array_agg(column_name::text order by column_name::text)
             from information_schema.column_privileges
            where table_schema = 'public' and table_name = 'space_members'
              and grantee = 'authenticated' and privilege_type = 'UPDATE'),
  array['can_see_expenses', 'can_see_others_tasks', 'relationship', 'role'],
  'authenticated só faz UPDATE em role, relationship e visibilidade de space_members');
select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = 'my_profile'
              and has_function_privilege('authenticated', p.oid, 'execute')
              and not has_function_privilege('anon', p.oid, 'execute')
              and not has_function_privilege('public', p.oid, 'execute')),
  1, 'my_profile só para authenticated');

-- A cria a Casa (admin); B e C membros comuns; D fora. A tem também o Armazém.
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into spaces (id, name, created_by) values
  ('11111111-1111-1111-1111-111111111111', 'Casa', '00000000-0000-0000-0000-00000000000a'),
  ('22222222-2222-2222-2222-222222222222', 'Armazém', '00000000-0000-0000-0000-00000000000a');
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into space_invites (space_id, token, invited_by) values
  ('11111111-1111-1111-1111-111111111111', 'tok-b', '00000000-0000-0000-0000-00000000000a'),
  ('11111111-1111-1111-1111-111111111111', 'tok-c', '00000000-0000-0000-0000-00000000000a');
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000b'); select accept_invite('tok-b');
select pg_temp.login('00000000-0000-0000-0000-00000000000c'); select accept_invite('tok-c');

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
update profiles set birth_date = '1985-03-04', gender = 'masculino'
 where id = '00000000-0000-0000-0000-00000000000b';

-- ========== A3: colunas sensíveis do perfil ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select throws_ok(
  $$ select birth_date from profiles where id = '00000000-0000-0000-0000-00000000000b' $$,
  '42501', null, 'Colega não lê a data de nascimento');
select throws_ok(
  $$ select gender from profiles where id = '00000000-0000-0000-0000-00000000000b' $$,
  '42501', null, 'Colega não lê o género');
select is((select display_name from profiles where id = '00000000-0000-0000-0000-00000000000b'),
  'b', 'Colega continua a ler o nome de apresentação');

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select lives_ok(
  $$ update profiles set display_name = 'Bruno' where id = '00000000-0000-0000-0000-00000000000b' $$,
  'A pessoa continua a mudar o próprio nome');
select is((select display_name from profiles where id = '00000000-0000-0000-0000-00000000000b'),
  'Bruno', 'O nome novo fica gravado');

-- ========== N4: colunas da linha de membro ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select throws_ok(
  $$ update space_members set user_id = '00000000-0000-0000-0000-00000000000d'
      where space_id = '11111111-1111-1111-1111-111111111111'
        and user_id = '00000000-0000-0000-0000-00000000000c' $$,
  '42501', null, 'Admin não troca o user_id de um membro');
select throws_ok(
  $$ update space_members set space_id = '22222222-2222-2222-2222-222222222222'
      where space_id = '11111111-1111-1111-1111-111111111111'
        and user_id = '00000000-0000-0000-0000-00000000000c' $$,
  '42501', null, 'Admin não passa um membro para outro espaço');
select is((select count(*)::int from space_members
            where user_id = '00000000-0000-0000-0000-00000000000d'),
  0, 'D continua fora dos espaços');
select lives_ok(
  $$ update space_members set can_see_expenses = false
      where space_id = '11111111-1111-1111-1111-111111111111'
        and user_id = '00000000-0000-0000-0000-00000000000c' $$,
  'Admin continua a mudar a visibilidade');
select lives_ok(
  $$ update space_members set role = 'admin'
      where space_id = '11111111-1111-1111-1111-111111111111'
        and user_id = '00000000-0000-0000-0000-00000000000c' $$,
  'Admin continua a mudar o papel');

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select lives_ok(
  $$ select set_my_ranking('11111111-1111-1111-1111-111111111111', false) $$,
  'O ranking continua a mudar-se pela função própria');

-- No fim, porque antes da 0016 a função não existe e a chamada aborta o teste
select is((select (my_profile()).birth_date), '1985-03-04'::date,
  'A pessoa vê o seu próprio perfil completo');

select * from finish();
rollback;
