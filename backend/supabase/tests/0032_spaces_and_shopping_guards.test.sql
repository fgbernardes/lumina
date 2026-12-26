-- 0032: J5 (F2: colunas de spaces que um admin pode alterar; TRUNCATE) e
-- J6 (R-10: só admin ou quem adicionou edita ou cancela um item de compras).
-- Revisão do Claude de 24/12/2026 (v2). Testes escritos primeiro (TDD).
begin;
create extension if not exists pgtap with schema extensions;
select plan(28);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000032a1', 'a32@test.pt'),
  ('00000000-0000-0000-0000-0000000032e1', 'e32@test.pt'),
  ('00000000-0000-0000-0000-0000000032b1', 'b32@test.pt'),
  ('00000000-0000-0000-0000-0000000032c1', 'c32@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- A (owner), E (admin convidado), B e C (membros)
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-000000003201', 'Casa 32', '00000000-0000-0000-0000-0000000032a1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-000000003201', '00000000-0000-0000-0000-0000000032e1', 'admin', 'other'),
  ('00000000-0000-0000-0000-000000003201', '00000000-0000-0000-0000-0000000032b1', 'member', 'tenant'),
  ('00000000-0000-0000-0000-000000003201', '00000000-0000-0000-0000-0000000032c1', 'member', 'tenant');

-- =========================================================================
-- J5 (F2): um admin só altera o nome do espaço
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000032e1');
select throws_ok(
  $$update public.spaces set created_by = '00000000-0000-0000-0000-0000000032e1'
     where id = '00000000-0000-0000-0000-000000003201'$$,
  '42501', null, 'Admin convidado não muda spaces.created_by');
select throws_ok(
  $$update public.spaces set created_at = now() - interval '10 years'
     where id = '00000000-0000-0000-0000-000000003201'$$,
  '42501', null, 'Admin convidado não muda spaces.created_at');
select throws_ok(
  $$update public.spaces set kind = 'garage'
     where id = '00000000-0000-0000-0000-000000003201'$$,
  '42501', null, 'Admin convidado não muda spaces.kind');
select throws_ok(
  $$update public.spaces set id = '00000000-0000-0000-0000-000000003299'
     where id = '00000000-0000-0000-0000-000000003201'$$,
  '42501', null, 'Admin convidado não muda spaces.id');
-- Desde a 0036 só o owner renomeia.
select pg_temp.login('00000000-0000-0000-0000-0000000032a1');
select lives_ok(
  $$update public.spaces set name = 'Casa 32 renomeada'
     where id = '00000000-0000-0000-0000-000000003201'$$,
  'O owner continua a renomear o espaço');
reset role;
select is(
  (select name || '|' || created_by::text || '|' || kind::text from public.spaces
    where id = '00000000-0000-0000-0000-000000003201'),
  'Casa 32 renomeada|00000000-0000-0000-0000-0000000032a1|house',
  'O nome mudou e created_by e kind ficaram como estavam');

-- J5: TRUNCATE
select ok(not has_table_privilege('authenticated', 'public.spaces', 'TRUNCATE'),
  'authenticated não tem TRUNCATE em spaces');
select ok(not has_table_privilege('authenticated', 'public.tasks', 'TRUNCATE'),
  'authenticated não tem TRUNCATE em tasks');
select is(
  (select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind in ('r', 'p', 'v', 'm')
      and (has_table_privilege('authenticated', c.oid, 'TRUNCATE')
           or has_table_privilege('anon', c.oid, 'TRUNCATE'))),
  0, 'authenticated e anon não têm TRUNCATE em nenhuma tabela de public');

-- =========================================================================
-- J6 (R-10): só admin ou quem adicionou edita ou cancela um item de compras
-- =========================================================================
-- B adiciona Leite e Pão; C é membro e não é o autor
select pg_temp.login('00000000-0000-0000-0000-0000000032b1');
insert into public.shopping_items (id, space_id, name) values
  ('00000000-0000-0000-0000-000000003211', '00000000-0000-0000-0000-000000003201', 'Leite'),
  ('00000000-0000-0000-0000-000000003212', '00000000-0000-0000-0000-000000003201', 'Pão');

select pg_temp.login('00000000-0000-0000-0000-0000000032c1');
select throws_ok(
  $$update public.shopping_items set status = 'cancelled'
     where id = '00000000-0000-0000-0000-000000003211'$$,
  '42501', null, 'Membro que não é o autor não cancela nem muda a quantidade');
select throws_ok(
  $$update public.shopping_items set quantity = 5
     where id = '00000000-0000-0000-0000-000000003211'$$,
  '42501', null, 'Membro que não é o autor não muda a quantidade');
select throws_ok(
  $$update public.shopping_items set name = 'Leite de outro'
     where id = '00000000-0000-0000-0000-000000003211'$$,
  '42501', null, 'Membro que não é o autor não muda o nome');
select throws_ok(
  $$update public.shopping_items set unit = 'L'
     where id = '00000000-0000-0000-0000-000000003211'$$,
  '42501', null, 'Membro que não é o autor não muda a unidade');
select throws_ok(
  $$update public.shopping_items set status = 'bought', quantity = 3
     where id = '00000000-0000-0000-0000-000000003211'$$,
  '42501', null, 'Membro que não é o autor não compra e muda a quantidade ao mesmo tempo');
select throws_ok(
  $$update public.shopping_items set created_at = now() - interval '1 year'
     where id = '00000000-0000-0000-0000-000000003211'$$,
  '42501', null, 'Membro que não é o autor não muda a data de criação');

select lives_ok(
  $$update public.shopping_items set status = 'bought'
     where id = '00000000-0000-0000-0000-000000003211'$$,
  'Qualquer membro continua a marcar como comprado');
select is(
  (select status::text || '|' || bought_by::text from public.shopping_items
    where id = '00000000-0000-0000-0000-000000003211'),
  'bought|00000000-0000-0000-0000-0000000032c1',
  'O item fica comprado por quem o marcou');
select lives_ok(
  $$update public.shopping_items set status = 'needed'
     where id = '00000000-0000-0000-0000-000000003211'$$,
  'Qualquer membro continua a voltar a pôr por comprar');
select is(
  (select status::text from public.shopping_items
    where id = '00000000-0000-0000-0000-000000003211'),
  'needed', 'O item volta a ficar por comprar');
select throws_ok(
  $$update public.shopping_items set status = 'cancelled'
     where id = '00000000-0000-0000-0000-000000003212'$$,
  '42501', 'Só um admin ou quem adicionou o item pode editá-lo ou cancelá-lo',
  'A recusa explica quem pode editar ou cancelar');

-- O autor (membro, não admin) continua a editar e cancelar o que adicionou
select pg_temp.login('00000000-0000-0000-0000-0000000032b1');
select lives_ok(
  $$update public.shopping_items set quantity = 2, name = 'Leite meio gordo'
     where id = '00000000-0000-0000-0000-000000003211'$$,
  'Quem adicionou continua a editar o seu item');
select lives_ok(
  $$update public.shopping_items set status = 'cancelled'
     where id = '00000000-0000-0000-0000-000000003211'$$,
  'Quem adicionou continua a cancelar o seu item');

-- Outro membro não reabre um item cancelado
select pg_temp.login('00000000-0000-0000-0000-0000000032c1');
select throws_ok(
  $$update public.shopping_items set status = 'needed'
     where id = '00000000-0000-0000-0000-000000003211'$$,
  '42501', null, 'Membro que não é o autor não reabre um item cancelado');
select throws_ok(
  $$update public.shopping_items set status = 'bought'
     where id = '00000000-0000-0000-0000-000000003211'$$,
  '42501', null, 'Membro que não é o autor não marca como comprado um item cancelado');

-- O admin edita e cancela itens de outros membros
select pg_temp.login('00000000-0000-0000-0000-0000000032e1');
select lives_ok(
  $$update public.shopping_items set quantity = 4, unit = 'kg'
     where id = '00000000-0000-0000-0000-000000003212'$$,
  'Admin continua a editar um item de outro membro');
select lives_ok(
  $$update public.shopping_items set status = 'cancelled'
     where id = '00000000-0000-0000-0000-000000003212'$$,
  'Admin continua a cancelar um item de outro membro');
select lives_ok(
  $$update public.shopping_items set status = 'needed'
     where id = '00000000-0000-0000-0000-000000003211'$$,
  'Admin continua a reabrir um item cancelado');

reset role;
select ok(
  (select not has_function_privilege('authenticated', p.oid, 'execute')
      and not has_function_privilege('anon', p.oid, 'execute')
      and not has_function_privilege('public', p.oid, 'execute')
      and not p.prosecdef
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = 'guard_shopping'),
  'guard_shopping continua SECURITY INVOKER e sem EXECUTE para public, anon e authenticated');

select * from finish();
rollback;
