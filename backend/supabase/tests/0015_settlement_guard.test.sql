-- 0015: quem regista um acerto de contas (C2 e S4)
-- C2 (crítica, auditoria do Claude de 10/12/2026): quem deve registava o
-- próprio pagamento, até com alguém de fora do espaço.
-- Decisão 16 (13/12, opção A): regista o acerto quem recebe, ou um admin.
-- Decisão 19 (S4, 14/12, opção A): cada lado é membro atual do espaço, ou
-- já teve movimentos nele (expenses, expense_shares ou settlements).
begin;
create extension if not exists pgtap with schema extensions;
select plan(15);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.pt'),
  ('00000000-0000-0000-0000-00000000000d', 'd@test.pt'),
  ('00000000-0000-0000-0000-00000000000e', 'e@test.pt'),
  ('00000000-0000-0000-0000-00000000000f', 'f@test.pt'),
  ('00000000-0000-0000-0000-000000000007', 'g@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Privilégios (vistos antes de qualquer login)
select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = 'belongs_or_belonged'
              and (has_function_privilege('anon', p.oid, 'execute')
                   or has_function_privilege('public', p.oid, 'execute'))),
  0, 'anon e public não executam belongs_or_belonged');

-- A admin; B, C e E membros comuns; D nunca entrou
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into spaces (id, name, created_by) values
  ('11111111-1111-1111-1111-111111111111', 'Casa', '00000000-0000-0000-0000-00000000000a');
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into space_invites (space_id, token, invited_by) values
  ('11111111-1111-1111-1111-111111111111', 'tok-b', '00000000-0000-0000-0000-00000000000a'),
  ('11111111-1111-1111-1111-111111111111', 'tok-c', '00000000-0000-0000-0000-00000000000a'),
  ('11111111-1111-1111-1111-111111111111', 'tok-e', '00000000-0000-0000-0000-00000000000a');
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000b'); select accept_invite('tok-b');
select pg_temp.login('00000000-0000-0000-0000-00000000000c'); select accept_invite('tok-c');
select pg_temp.login('00000000-0000-0000-0000-00000000000e'); select accept_invite('tok-e');

-- C paga 10 euros divididos com B: B fica a dever 5 euros a C
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select create_expense('11111111-1111-1111-1111-111111111111', 'Mercearia', 1000,
  '00000000-0000-0000-0000-00000000000c', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-00000000000b"},
    {"user_id":"00000000-0000-0000-0000-00000000000c"}]'::jsonb);

-- ========== C2: quem deve não dá a dívida como paga ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b',
      '00000000-0000-0000-0000-00000000000c', 500, '00000000-0000-0000-0000-00000000000b') $$,
  '42501', null, 'Quem deve não regista o próprio pagamento');

-- ========== C2: alguém de fora do espaço ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select throws_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000d',
      '00000000-0000-0000-0000-00000000000c', 100, '00000000-0000-0000-0000-00000000000c') $$,
  '42501', null, 'Acerto com não membro recusado');

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select throws_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000c',
      '00000000-0000-0000-0000-00000000000d', 100, '00000000-0000-0000-0000-00000000000a') $$,
  '42501', null, 'Admin não regista acerto com quem não é do espaço');

-- ========== Quem recebe e o admin continuam a registar ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select lives_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b',
      '00000000-0000-0000-0000-00000000000c', 300, '00000000-0000-0000-0000-00000000000c') $$,
  'Quem recebe regista o acerto');

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b',
      '00000000-0000-0000-0000-00000000000c', 100, '00000000-0000-0000-0000-00000000000a') $$,
  'Admin regista um acerto entre dois membros');
select throws_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b',
      '00000000-0000-0000-0000-00000000000c', 100, '00000000-0000-0000-0000-00000000000c') $$,
  '42501', null, 'Ninguém regista um acerto em nome de outra pessoa');

-- ========== S4: quem sai do espaço ==========
-- E sai sem nunca ter tido movimentos
select pg_temp.login('00000000-0000-0000-0000-00000000000e');
delete from space_members
 where space_id = '11111111-1111-1111-1111-111111111111'
   and user_id = '00000000-0000-0000-0000-00000000000e';
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select throws_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000e',
      '00000000-0000-0000-0000-00000000000c', 100, '00000000-0000-0000-0000-00000000000c') $$,
  '42501', null, 'Ex-membro sem movimentos recusado');

-- B sai com 1 euro ainda por acertar
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
delete from space_members
 where space_id = '11111111-1111-1111-1111-111111111111'
   and user_id = '00000000-0000-0000-0000-00000000000b';
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select lives_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b',
      '00000000-0000-0000-0000-00000000000c', 100, '00000000-0000-0000-0000-00000000000c') $$,
  'Quem recebe regista o acerto de um ex-membro com movimentos');
select is(my_balance('11111111-1111-1111-1111-111111111111'), 0::bigint,
  'O saldo de C fecha com os acertos');
select throws_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000d',
      '00000000-0000-0000-0000-00000000000c', 100, '00000000-0000-0000-0000-00000000000c') $$,
  '42501', null, 'Acerto com quem nunca foi membro continua recusado');

-- B já não é membro: não regista acertos no espaço
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000c',
      '00000000-0000-0000-0000-00000000000b', 100, '00000000-0000-0000-0000-00000000000b') $$,
  '42501', null, 'Ex-membro não regista acertos');

-- Quem não é do espaço não descobre quem lá teve movimentos
select pg_temp.login('00000000-0000-0000-0000-00000000000d');
select is(belongs_or_belonged('11111111-1111-1111-1111-111111111111',
                              '00000000-0000-0000-0000-00000000000b'), false,
  'Quem não é do espaço não sonda os movimentos');

-- B3 (revisão de 15/12): ramos paid_by e settlements na belongs_or_belonged
reset role;
insert into space_members (space_id, user_id, role, relationship) values
  ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000f', 'member', 'other'),
  ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-000000000007', 'member', 'other');

-- F só pagou uma despesa (sem parte própria) e depois sai
select pg_temp.login('00000000-0000-0000-0000-00000000000f');
select create_expense('11111111-1111-1111-1111-111111111111', 'Água', 500,
  '00000000-0000-0000-0000-00000000000f', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-00000000000c"}]'::jsonb);
delete from space_members
 where space_id = '11111111-1111-1111-1111-111111111111'
   and user_id = '00000000-0000-0000-0000-00000000000f';

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000c',
      '00000000-0000-0000-0000-00000000000f', 500, '00000000-0000-0000-0000-00000000000a') $$,
  'Ex-membro que só pagou uma despesa conta como movimento');

-- G só aparece num acerto (sem despesas nem partes) e depois sai
insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
  ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-000000000007',
   '00000000-0000-0000-0000-00000000000c', 200, '00000000-0000-0000-0000-00000000000a');
select pg_temp.login('00000000-0000-0000-0000-000000000007');
delete from space_members
 where space_id = '11111111-1111-1111-1111-111111111111'
   and user_id = '00000000-0000-0000-0000-000000000007';

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000c',
      '00000000-0000-0000-0000-000000000007', 200, '00000000-0000-0000-0000-00000000000a') $$,
  'Ex-membro que só aparece num acerto conta como movimento');

select * from finish();
rollback;
