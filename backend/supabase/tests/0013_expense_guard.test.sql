begin;
create extension if not exists pgtap with schema extensions;
select plan(23);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.pt'),
  ('00000000-0000-0000-0000-00000000000d', 'd@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Privilégios por coluna (vistos antes de qualquer login)
select is(
  (select array_agg(column_name::text order by column_name)
     from information_schema.columns
    where table_schema = 'public' and table_name = 'expenses'
      and has_column_privilege('authenticated', 'public.expenses'::regclass, column_name, 'UPDATE')),
  array['spent_at', 'title'],
  'authenticated só faz update de title e spent_at em expenses');
select is(
  (select count(*)::int
     from information_schema.columns
    where table_schema = 'public' and table_name = 'expenses'
      and has_column_privilege('anon', 'public.expenses'::regclass, column_name, 'UPDATE')),
  0, 'anon não faz update de nenhuma coluna de expenses');

-- A admin de Casa; B e C membros comuns; B admin de Dele; D de fora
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
insert into spaces (id, name, created_by) values
  ('11111111-1111-1111-1111-111111111113', 'Dele', '00000000-0000-0000-0000-00000000000b');
select pg_temp.login('00000000-0000-0000-0000-00000000000c'); select accept_invite('tok-c');

-- B cria uma despesa de 10 €, paga por B, a meias com C
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
create temp table ids (k text primary key, v uuid);
grant all on ids to authenticated;
insert into ids select 'e1', create_expense(
  '11111111-1111-1111-1111-111111111111', 'Jantar', 1000,
  '00000000-0000-0000-0000-00000000000b', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-00000000000b"},
    {"user_id":"00000000-0000-0000-0000-00000000000c"}]');

-- ========== C1: o criador não mexe no dinheiro depois de criada ==========
select throws_ok(
  $$ update expenses set amount_cents = 999999 where id = (select v from ids where k = 'e1') $$,
  '42501', null, 'Criador não muda o valor');
select throws_ok(
  $$ update expenses set paid_by = '00000000-0000-0000-0000-00000000000c'
      where id = (select v from ids where k = 'e1') $$,
  '42501', null, 'Criador não muda quem pagou');
select throws_ok(
  $$ update expenses set space_id = '11111111-1111-1111-1111-111111111113'
      where id = (select v from ids where k = 'e1') $$,
  '42501', null, 'Criador não passa a despesa para outro espaço (mesmo onde é admin)');
select throws_ok(
  $$ update expenses set split = 'exact' where id = (select v from ids where k = 'e1') $$,
  '42501', null, 'Criador não muda o tipo de rateio');
select throws_ok(
  $$ update expenses set currency = 'USD' where id = (select v from ids where k = 'e1') $$,
  '42501', null, 'Criador não muda a moeda');
select throws_ok(
  $$ update expenses set created_by = '00000000-0000-0000-0000-00000000000c'
      where id = (select v from ids where k = 'e1') $$,
  '42501', null, 'Criador não muda quem criou');
select throws_ok(
  $$ update expenses set task_id = null, shopping_item_id = null
      where id = (select v from ids where k = 'e1') $$,
  '42501', null, 'Criador não muda a origem (tarefa ou compra)');

-- As partes não se escrevem diretamente (privilégio revogado na 0026)
select throws_ok(
  $$ update expense_shares set amount_cents = 0
      where expense_id = (select v from ids where k = 'e1') $$,
  '42501', null, 'Escrita direta em expense_shares recusada por privilégio');
select is((select sum(amount_cents)::bigint from expense_shares
            where expense_id = (select v from ids where k = 'e1')), 1000::bigint,
  'Criador não reescreve as partes');

-- Título e data continuam editáveis por quem criou
select lives_ok(
  $$ update expenses set title = 'Jantar de sábado', spent_at = current_date - 1
      where id = (select v from ids where k = 'e1') $$,
  'Criador muda título e data');
select is((select title from expenses where id = (select v from ids where k = 'e1')),
  'Jantar de sábado', 'Título mudou');

-- O admin também não mexe no valor (corrige apagando e criando de novo)
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select throws_ok(
  $$ update expenses set amount_cents = 1 where id = (select v from ids where k = 'e1') $$,
  '42501', null, 'Admin também não muda o valor');
select lives_ok(
  $$ update expenses set title = 'Jantar' where id = (select v from ids where k = 'e1') $$,
  'Admin muda o título');

select is((select coalesce(sum(balance_cents), 0)::bigint from expense_balances
            where space_id = '11111111-1111-1111-1111-111111111111'
              and user_id = '00000000-0000-0000-0000-00000000000b'), 500::bigint,
  'Saldo de B intacto depois das tentativas (pagou 10 €, deve 5 €)');

-- ========== N1: rateio exato tem de somar sempre o total ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ select create_expense('11111111-1111-1111-1111-111111111111', 'X', 1000,
       '00000000-0000-0000-0000-00000000000b', 'exact',
       '[{"user_id":"00000000-0000-0000-0000-00000000000c","amount_cents":100000},
         {"user_id":"00000000-0000-0000-0000-00000000000b"}]') $$,
  'P0001', 'No rateio exato cada participante leva um valor',
  'N1 rateio exato com valor em falta é recusado');
select throws_ok(
  $$ select create_expense('11111111-1111-1111-1111-111111111111', 'X', 1000,
       '00000000-0000-0000-0000-00000000000b', 'exact',
       '[{"user_id":"00000000-0000-0000-0000-00000000000c","amount_cents":900},
         {"user_id":"00000000-0000-0000-0000-00000000000b","amount_cents":null}]') $$,
  'P0001', 'No rateio exato cada participante leva um valor',
  'N1 valor nulo explícito também é recusado');
select throws_ok(
  $$ select create_expense('11111111-1111-1111-1111-111111111111', 'X', 1000,
       '00000000-0000-0000-0000-00000000000b', 'exact',
       '[{"user_id":"00000000-0000-0000-0000-00000000000c","amount_cents":100000},
         {"user_id":"00000000-0000-0000-0000-00000000000b","amount_cents":0}]') $$,
  'P0001', 'As partes não somam o total', 'N1 partes acima do total recusadas');
select throws_ok(
  $$ select create_expense('11111111-1111-1111-1111-111111111111', 'X', 1000,
       '00000000-0000-0000-0000-00000000000b', 'equal',
       '{"user_id":"00000000-0000-0000-0000-00000000000c"}') $$,
  'P0001', 'A despesa precisa de participantes', 'N1 participantes que não são uma lista recusados');
select lives_ok(
  $$ select create_expense('11111111-1111-1111-1111-111111111111', 'Luz', 1000,
       '00000000-0000-0000-0000-00000000000b', 'exact',
       '[{"user_id":"00000000-0000-0000-0000-00000000000c","amount_cents":700},
         {"user_id":"00000000-0000-0000-0000-00000000000b","amount_cents":300}]') $$,
  'N1 rateio exato certo continua a funcionar');

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select is((select sum(balance_cents)::bigint from expense_balances
            where space_id = '11111111-1111-1111-1111-111111111111'), 0::bigint,
  'N1 saldos do espaço somam zero');
select is((select count(*)::int from expenses
            where space_id = '11111111-1111-1111-1111-111111111111'), 2,
  'Só ficaram as duas despesas válidas');

select * from finish();
rollback;
