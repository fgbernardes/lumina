-- 0019: apagar o espaço (R-01 f, A1 da auditoria de 10/12, decisões 18, 23 e 29;
-- Q1, Q3, Q4 e W4 das revisões do Claude de 20/12). Só o owner apaga o espaço,
-- a linha do owner fica sempre admin e owner, e o owner não sai sem passar a posse.
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'a@test.pt'), ('00000000-0000-0000-0000-0000000000b1', 'b@test.pt'), ('00000000-0000-0000-0000-0000000000c1', 'c@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('guard_owner', 'ensure_admin_left')
              and not has_function_privilege('authenticated', p.oid, 'execute')
              and not has_function_privilege('anon', p.oid, 'execute')
              and not has_function_privilege('public', p.oid, 'execute')),
  2, 'guard_owner e ensure_admin_left não são executáveis por public, anon nem authenticated');

-- S1: A owner, B admin convidado, C membro, com tarefa, compra, despesa e acerto
insert into public.spaces (id, name, created_by) values ('00000000-0000-0000-0000-0000000005f1', 'Casa', '00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000005f2', 'Garagem', '00000000-0000-0000-0000-0000000000a1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-0000000005f1', '00000000-0000-0000-0000-0000000000b1', 'admin', 'other'), ('00000000-0000-0000-0000-0000000005f1', '00000000-0000-0000-0000-0000000000c1', 'member', 'tenant'),
  ('00000000-0000-0000-0000-0000000005f2', '00000000-0000-0000-0000-0000000000b1', 'admin', 'other');
insert into public.tasks (space_id, title, created_by) values ('00000000-0000-0000-0000-0000000005f1', 'Lavar a loiça', '00000000-0000-0000-0000-0000000000a1');
insert into public.shopping_items (space_id, name, added_by) values ('00000000-0000-0000-0000-0000000005f1', 'Leite', '00000000-0000-0000-0000-0000000000c1');
insert into public.expenses (space_id, title, amount_cents, paid_by, created_by)
  values ('00000000-0000-0000-0000-0000000005f1', 'Renda', 1000, '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a1');
insert into public.settlements (space_id, from_user, to_user, amount_cents, created_by)
  values ('00000000-0000-0000-0000-0000000005f1', '00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a1', 500, '00000000-0000-0000-0000-0000000000a1');

select pg_temp.login('00000000-0000-0000-0000-0000000000b1');
select lives_ok($$delete from public.spaces where id = '00000000-0000-0000-0000-0000000005f1'$$,
  'Admin convidado a apagar o espaço não dá erro (a RLS apaga 0 linhas)');
reset role;
select is((select count(*)::int from public.spaces where id = '00000000-0000-0000-0000-0000000005f1'), 1, 'Admin convidado não apaga o espaço');

select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select lives_ok($$delete from public.spaces where id = '00000000-0000-0000-0000-0000000005f1'$$, 'Membro comum a apagar o espaço não dá erro');
reset role;
select is((select count(*)::int from public.spaces where id = '00000000-0000-0000-0000-0000000005f1'), 1, 'Membro comum não apaga o espaço');

select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select lives_ok($$delete from public.spaces where id = '00000000-0000-0000-0000-0000000005f1'$$, 'Só o owner apaga o espaço');
reset role;
select is((select count(*)::int from public.spaces where id = '00000000-0000-0000-0000-0000000005f1')
        + (select count(*)::int from public.space_members where space_id = '00000000-0000-0000-0000-0000000005f1')
        + (select count(*)::int from public.tasks where space_id = '00000000-0000-0000-0000-0000000005f1')
        + (select count(*)::int from public.expenses where space_id = '00000000-0000-0000-0000-0000000005f1'),
  0, 'Apagar o espaço leva membros, tarefas e despesas');

-- S2: a linha do owner (Q1 e W4) e sair sem passar a posse (decisão 29)
select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select throws_ok($$update public.space_members set role = 'member'
  where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000a1'$$, '42501', null, 'O owner continua admin');
select throws_ok($$update public.space_members set relationship = 'tenant'
  where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000a1'$$, '42501', null, 'O owner não larga a posse sem a passar');
select throws_ok($$delete from public.space_members
  where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000a1'$$, '42501', null, 'O owner não sai sem passar a posse');
select throws_ok($$update public.space_members set relationship = 'owner'
  where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000b1'$$, '42501', null, 'O owner não promove outra pessoa a owner');

select pg_temp.login('00000000-0000-0000-0000-0000000000b1');
select lives_ok($$delete from public.space_members
  where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000b1'$$, 'Um admin que não é owner continua a poder sair');

reset role;
select is((select count(*)::int from public.space_members
            where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000a1' and role = 'admin' and relationship = 'owner'),
  1, 'A linha do owner fica admin e owner');

select * from finish();
rollback;
