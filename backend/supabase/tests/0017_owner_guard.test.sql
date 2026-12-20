-- 0017: posse do espaço (P1 da revisão do Claude de 16/12/2026, opção A)
-- Um admin convidado fazia-se owner com um update à própria linha, ou
-- convidava alguém já como owner. Antecipa a parte do S3 (decisão 18) que
-- estava no R-01 k. Nomes dos testes tirados da revisão.
begin;
create extension if not exists pgtap with schema extensions;
select plan(8);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'a@test.pt'),
  ('00000000-0000-0000-0000-0000000000b1', 'b@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = 'guard_owner'
              and not has_function_privilege('authenticated', p.oid, 'execute')
              and not has_function_privilege('anon', p.oid, 'execute')
              and not has_function_privilege('public', p.oid, 'execute')),
  1, 'guard_owner não é executável por public, anon nem authenticated');

-- A cria o espaço (fica admin e owner) e B entra como admin
insert into public.spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-0000000005a1', 'Casa', '00000000-0000-0000-0000-0000000000a1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-0000000005a1', '00000000-0000-0000-0000-0000000000b1', 'admin', 'other');

select pg_temp.login('00000000-0000-0000-0000-0000000000b1');

select throws_ok($$update public.space_members set relationship = 'owner'
  where space_id = '00000000-0000-0000-0000-0000000005a1' and user_id = '00000000-0000-0000-0000-0000000000b1'$$,
  '42501', null, 'Admin convidado não se faz owner');
select throws_ok($$insert into public.space_invites (space_id, invited_by, role, relationship)
  values ('00000000-0000-0000-0000-0000000005a1', '00000000-0000-0000-0000-0000000000b1', 'member', 'owner')$$,
  '23514', null, 'Não se convida ninguém como owner');
select throws_ok($$update public.space_members set relationship = 'tenant'
  where space_id = '00000000-0000-0000-0000-0000000005a1' and user_id = '00000000-0000-0000-0000-0000000000a1'$$,
  '42501', null, 'Admin não despromove o owner');
select lives_ok($$update public.space_members set relationship = 'tenant'
  where space_id = '00000000-0000-0000-0000-0000000005a1' and user_id = '00000000-0000-0000-0000-0000000000b1'$$,
  'Admin continua a mudar a relação de quem não é owner');
select throws_ok($$delete from public.space_members
  where space_id = '00000000-0000-0000-0000-0000000005a1' and user_id = '00000000-0000-0000-0000-0000000000a1'$$,
  '42501', null, 'Admin não remove o owner');

select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select lives_ok($$update public.space_members set can_see_expenses = true
  where space_id = '00000000-0000-0000-0000-0000000005a1' and user_id = '00000000-0000-0000-0000-0000000000a1'$$,
  'O owner mexe na própria linha');

reset role;
select is((select count(*)::int from public.space_members
            where space_id = '00000000-0000-0000-0000-0000000005a1' and relationship = 'owner'),
  1, 'O espaço continua com um só owner');

select * from finish();
rollback;
