begin;
create extension if not exists pgtap with schema extensions;
select plan(22);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.pt'),
  ('00000000-0000-0000-0000-00000000000d', 'd@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Setup: A admin, B e C members, D estranho
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into spaces (id, name, created_by) values
  ('11111111-1111-1111-1111-111111111111', 'Casa', '00000000-0000-0000-0000-00000000000a');
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into space_invites (space_id, token, invited_by) values
  ('11111111-1111-1111-1111-111111111111', 'tok-b', '00000000-0000-0000-0000-00000000000a'),
  ('11111111-1111-1111-1111-111111111111', 'tok-c', '00000000-0000-0000-0000-00000000000a');
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000b'); select accept_invite('tok-b');
select pg_temp.login('00000000-0000-0000-0000-00000000000c'); select accept_invite('tok-c');

-- ========== Rateio igual com resto ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
create temp table ids (k text primary key, v uuid);
grant all on ids to authenticated;

insert into ids select 'e1', create_expense(
  '11111111-1111-1111-1111-111111111111', 'Supermercado', 1000,
  '00000000-0000-0000-0000-00000000000a', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-00000000000a"},
    {"user_id":"00000000-0000-0000-0000-00000000000b"},
    {"user_id":"00000000-0000-0000-0000-00000000000c"}]');

select is((select sum(amount_cents)::bigint from expense_shares
            where expense_id = (select v from ids where k = 'e1')), 1000::bigint,
  'Partes somam o total');
select is((select max(amount_cents) - min(amount_cents) from expense_shares
            where expense_id = (select v from ids where k = 'e1')), 1::bigint,
  '10€/3: diferença máxima de 1 cêntimo');
select is((select amount_cents from expense_shares
            where expense_id = (select v from ids where k = 'e1')
              and user_id = '00000000-0000-0000-0000-00000000000a'), 334::bigint,
  'Cêntimo do resto vai para quem pagou');


-- ========== Por pesos ==========
insert into ids select 'e2', create_expense(
  '11111111-1111-1111-1111-111111111111', 'Renda', 90000,
  '00000000-0000-0000-0000-00000000000a', 'shares',
  '[{"user_id":"00000000-0000-0000-0000-00000000000a","weight":2},
    {"user_id":"00000000-0000-0000-0000-00000000000b","weight":1}]');
select is((select amount_cents from expense_shares
            where expense_id = (select v from ids where k = 'e2')
              and user_id = '00000000-0000-0000-0000-00000000000a'), 60000::bigint,
  'Peso 2 paga 2/3');

-- ========== Exato ==========
select throws_ok(
  $$ select create_expense('11111111-1111-1111-1111-111111111111', 'Luz', 5000,
       '00000000-0000-0000-0000-00000000000a', 'exact',
       '[{"user_id":"00000000-0000-0000-0000-00000000000a","amount_cents":3000},
         {"user_id":"00000000-0000-0000-0000-00000000000b","amount_cents":1000}]') $$,
  'P0001', 'As partes não somam o total', 'Exato tem de somar o total');

select lives_ok(
  $$ select create_expense('11111111-1111-1111-1111-111111111111', 'Luz', 5000,
       '00000000-0000-0000-0000-00000000000a', 'exact',
       '[{"user_id":"00000000-0000-0000-0000-00000000000a","amount_cents":3000},
         {"user_id":"00000000-0000-0000-0000-00000000000b","amount_cents":2000}]') $$,
  'Exato válido');

-- ========== Validações ==========
select throws_ok(
  $$ select create_expense('11111111-1111-1111-1111-111111111111', 'X', 100,
       '00000000-0000-0000-0000-00000000000a', 'equal', '[]') $$,
  'P0001', 'A despesa precisa de participantes', 'Sem participantes falha');

select throws_ok(
  $$ select create_expense('11111111-1111-1111-1111-111111111111', 'X', 100,
       '00000000-0000-0000-0000-00000000000a', 'equal',
       '[{"user_id":"00000000-0000-0000-0000-00000000000d"}]') $$,
  'P0001', 'Todos os envolvidos têm de ser membros', 'Não-membro como participante falha');

select throws_ok(
  $$ insert into expenses (space_id, title, amount_cents, paid_by, created_by) values
     ('11111111-1111-1111-1111-111111111111', 'Direto', 100,
      '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-00000000000a') $$,
  '42501', null, 'Insert direto bloqueado');

select pg_temp.login('00000000-0000-0000-0000-00000000000d');
select throws_ok(
  $$ select create_expense('11111111-1111-1111-1111-111111111111', 'X', 100,
       '00000000-0000-0000-0000-00000000000d', 'equal',
       '[{"user_id":"00000000-0000-0000-0000-00000000000d"}]') $$,
  'P0001', 'Não és membro deste espaço', 'Estranho não cria despesas');
select is((select count(*)::int from expenses), 0, 'Estranho não vê despesas');

-- ========== Visibilidade ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select is((select count(*)::int from expenses), 3, 'C com flag vê todas');

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
update space_members set can_see_expenses = false
 where user_id = '00000000-0000-0000-0000-00000000000c';

select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select is((select count(*)::int from expenses), 1, 'C sem flag só vê onde participa');
select is((select count(*)::int from expense_shares), 1, 'C sem flag só vê a sua parte');

-- ========== Edição ==========
update expenses set title = 'hack';
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select is((select count(*)::int from expenses where title = 'hack'), 0,
  'Member não edita despesa alheia');

-- ========== Saldos ==========
-- A pagou 1000+90000+5000; deve 334+60000+3000 → +32666
select is((select balance_cents from expense_balances
            where user_id = '00000000-0000-0000-0000-00000000000a'), 32666::bigint,
  'Saldo de A');
select is((select sum(balance_cents)::bigint from expense_balances
            where space_id = '11111111-1111-1111-1111-111111111111'), 0::bigint,
  'Saldos do espaço somam zero');

-- ========== Acertos ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select throws_ok(
  $$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b',
      '00000000-0000-0000-0000-00000000000a', 100, '00000000-0000-0000-0000-00000000000c') $$,
  '42501', null, 'Member não regista acerto de terceiros');

-- Desde a 0015 (C2) regista o acerto quem recebe: A regista que B lhe pagou
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
  ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b',
   '00000000-0000-0000-0000-00000000000a', 32000, '00000000-0000-0000-0000-00000000000a');

select is((select balance_cents from expense_balances
            where user_id = '00000000-0000-0000-0000-00000000000a'), 666::bigint,
  'Acerto abate ao saldo de A');
select is((select sum(balance_cents)::bigint from expense_balances
            where space_id = '11111111-1111-1111-1111-111111111111'), 0::bigint,
  'Continua a somar zero');

select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select is(my_balance('11111111-1111-1111-1111-111111111111'), -333::bigint,
  'my_balance de C correto mesmo sem flag');

select pg_temp.login('00000000-0000-0000-0000-00000000000d');
select is(my_balance('11111111-1111-1111-1111-111111111111'), null,
  'Estranho não obtém saldo');

select * from finish();
rollback;