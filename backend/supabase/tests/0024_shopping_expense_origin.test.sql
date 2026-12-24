-- 0024: R-01 h (M1, S10, A1 b, M3, B8, V1, S6 e W2)
-- Testes escritos primeiro (TDD de segurança) com os nomes do ROADMAP e das auditorias.
begin;
create extension if not exists pgtap with schema extensions;
select plan(29);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000024a1', 'a24@test.pt'),
  ('00000000-0000-0000-0000-0000000024b1', 'b24@test.pt'),
  ('00000000-0000-0000-0000-0000000024c1', 'c24@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Espaço 1: A (admin/owner), B (membro), C (membro)
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-000000002401', 'Casa R01h', '00000000-0000-0000-0000-0000000024a1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-000000002401', '00000000-0000-0000-0000-0000000024b1', 'member', 'other'),
  ('00000000-0000-0000-0000-000000002401', '00000000-0000-0000-0000-0000000024c1', 'member', 'other');

-- Espaço 2: B é dono (para testar fugas entre espaços)
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-000000002402', 'Garagem de B', '00000000-0000-0000-0000-0000000024b1');

-- Tarefa e material no espaço 1 e no espaço 2
insert into public.tasks (id, space_id, title, created_by) values
  ('00000000-0000-0000-0000-000000002411', '00000000-0000-0000-0000-000000002401', 'Limpar cozinha', '00000000-0000-0000-0000-0000000024a1'),
  ('00000000-0000-0000-0000-000000002412', '00000000-0000-0000-0000-000000002402', 'Lavar carro', '00000000-0000-0000-0000-0000000024b1');

insert into public.task_supplies (id, task_id, space_id, name, is_missing) values
  ('00000000-0000-0000-0000-000000002422', '00000000-0000-0000-0000-000000002412', '00000000-0000-0000-0000-000000002402', 'Champô auto', false);

insert into public.shopping_items (id, space_id, name, added_by) values
  ('00000000-0000-0000-0000-000000002432', '00000000-0000-0000-0000-000000002402', 'Esponja', '00000000-0000-0000-0000-0000000024b1');

-- =========================================================================
-- M1 + S10 + A1 b: shopping_items
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000024b1');

select throws_ok(
  $$insert into public.shopping_items (space_id, name, added_by)
    values ('00000000-0000-0000-0000-000000002401', 'Falso autor', '00000000-0000-0000-0000-0000000024a1')$$,
  '42501', null,
  'M1 membro não falsifica added_by ao inserir item de compras'
);

select throws_ok(
  $$insert into public.shopping_items (space_id, name, source_task_id)
    values ('00000000-0000-0000-0000-000000002401', 'Origem falsa', '00000000-0000-0000-0000-000000002411')$$,
  '42501', null,
  'M1 membro não escreve source_task_id à mão'
);

select throws_ok(
  $$insert into public.shopping_items (space_id, name, source_supply_id)
    values ('00000000-0000-0000-0000-000000002401', 'Fuga supply', '00000000-0000-0000-0000-000000002422')$$,
  '42501', null,
  'M1 membro não escreve source_supply_id de outro espaço'
);

insert into public.shopping_items (id, space_id, name)
  values ('00000000-0000-0000-0000-000000002431', '00000000-0000-0000-0000-000000002401', 'Pão');

select is(
  (select added_by from public.shopping_items where id = '00000000-0000-0000-0000-000000002431'),
  '00000000-0000-0000-0000-0000000024b1'::uuid,
  'M1 insert normal preenche added_by com auth.uid()'
);

select throws_ok(
  $$update public.shopping_items set added_by = '00000000-0000-0000-0000-0000000024a1'
     where id = '00000000-0000-0000-0000-000000002431'$$,
  '42501', null,
  'M1 added_by é imutável no update'
);

select throws_ok(
  $$update public.shopping_items set source_task_id = '00000000-0000-0000-0000-000000002411'
     where id = '00000000-0000-0000-0000-000000002431'$$,
  '42501', null,
  'M1 source_task_id é imutável no update'
);

-- Trigger sync_supply_to_shopping (SECURITY DEFINER) continua a funcionar normalmente
select pg_temp.login('00000000-0000-0000-0000-0000000024a1');
insert into public.task_supplies (id, task_id, space_id, name, is_missing)
  values ('00000000-0000-0000-0000-000000002421', '00000000-0000-0000-0000-000000002411', '00000000-0000-0000-0000-000000002401', 'Detergente', true);

select is(
  (select source_supply_id from public.shopping_items where source_supply_id = '00000000-0000-0000-0000-000000002421'),
  '00000000-0000-0000-0000-000000002421'::uuid,
  'M1 sincronização de material em falta continua a preencher source_supply_id'
);

-- S10: item nasce sempre por comprar
select pg_temp.login('00000000-0000-0000-0000-0000000024b1');

select throws_ok(
  $$insert into public.shopping_items (space_id, name, status)
    values ('00000000-0000-0000-0000-000000002401', 'Já comprado', 'bought')$$,
  '22023', null,
  'Item novo nasce por comprar'
);

select throws_ok(
  $$insert into public.shopping_items (space_id, name, bought_at, bought_by)
    values ('00000000-0000-0000-0000-000000002401', 'Carimbado', now(), '00000000-0000-0000-0000-0000000024b1')$$,
  '22023', null,
  'S10 insert com bought_at ou bought_by preenchidos recusado'
);

-- A1 b: space_id imutável em shopping_items
select throws_ok(
  $$update public.shopping_items set space_id = '00000000-0000-0000-0000-000000002402'
     where id = '00000000-0000-0000-0000-000000002431'$$,
  '42501', null,
  'A1 item de compras não muda de espaço'
);

-- =========================================================================
-- M3: create_expense recusa p_shopping_item e p_task de outro espaço
-- =========================================================================
select throws_ok(
  $$select public.create_expense(
      '00000000-0000-0000-0000-000000002401', 'Despesa M3 item', 1000,
      '00000000-0000-0000-0000-0000000024b1', 'equal',
      '[{"user_id":"00000000-0000-0000-0000-0000000024b1"}]'::jsonb,
      current_date, '00000000-0000-0000-0000-000000002432', null)$$,
  '22023', null,
  'M3 create_expense recusa p_shopping_item de outro espaço'
);

select throws_ok(
  $$select public.create_expense(
      '00000000-0000-0000-0000-000000002401', 'Despesa M3 tarefa', 1000,
      '00000000-0000-0000-0000-0000000024b1', 'equal',
      '[{"user_id":"00000000-0000-0000-0000-0000000024b1"}]'::jsonb,
      current_date, null, '00000000-0000-0000-0000-000000002412')$$,
  '22023', null,
  'M3 create_expense recusa p_task de outro espaço'
);

-- =========================================================================
-- B8: expenses.currency só aceita EUR
-- =========================================================================
reset role;
select throws_ok(
  $$insert into public.expenses (space_id, title, amount_cents, currency, paid_by, created_by)
    values ('00000000-0000-0000-0000-000000002401', 'Em dólares', 1000, 'USD',
            '00000000-0000-0000-0000-0000000024a1', '00000000-0000-0000-0000-0000000024a1')$$,
  '23514', null,
  'B8 moeda diferente de EUR recusada em expenses'
);

-- =========================================================================
-- V1: teto de 100000000 cêntimos (1 000 000 EUR) em despesas e acertos
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000024a1');

select throws_ok(
  $$select public.create_expense(
      '00000000-0000-0000-0000-000000002401', 'Despesa acima do teto', 100000001,
      '00000000-0000-0000-0000-0000000024a1', 'equal',
      '[{"user_id":"00000000-0000-0000-0000-0000000024a1"},{"user_id":"00000000-0000-0000-0000-0000000024b1"}]'::jsonb)$$,
  '23514', null,
  'V1 despesa de 100000001 cêntimos recusada com 23514'
);

select throws_ok(
  $$insert into public.settlements (space_id, from_user, to_user, amount_cents, created_by)
    values ('00000000-0000-0000-0000-000000002401',
            '00000000-0000-0000-0000-0000000024b1',
            '00000000-0000-0000-0000-0000000024a1',
            100000001,
            '00000000-0000-0000-0000-0000000024a1')$$,
  '23514', null,
  'V1 acerto de 100000001 cêntimos recusado com 23514'
);

select lives_ok(
  $$select public.create_expense(
      '00000000-0000-0000-0000-000000002401', 'Despesa no teto', 100000000,
      '00000000-0000-0000-0000-0000000024a1', 'equal',
      '[{"user_id":"00000000-0000-0000-0000-0000000024a1"},{"user_id":"00000000-0000-0000-0000-0000000024b1"}]'::jsonb)$$,
  'V1 despesa de 100000000 cêntimos aceite'
);

select lives_ok(
  $$insert into public.settlements (space_id, from_user, to_user, amount_cents, created_by)
    values ('00000000-0000-0000-0000-000000002401',
            '00000000-0000-0000-0000-0000000024b1',
            '00000000-0000-0000-0000-0000000024a1',
            100000000,
            '00000000-0000-0000-0000-0000000024a1')$$,
  'V1 acerto de 100000000 cêntimos aceite'
);

-- =========================================================================
-- S6: peso do rateio em create_expense (0,01 a 999999,99 com até 2 casas)
-- =========================================================================
select throws_ok(
  $$select public.create_expense(
      '00000000-0000-0000-0000-000000002401', 'Peso 3 casas', 1000,
      '00000000-0000-0000-0000-0000000024a1', 'shares',
      '[{"user_id":"00000000-0000-0000-0000-0000000024a1","weight":1.005},{"user_id":"00000000-0000-0000-0000-0000000024b1","weight":1}]'::jsonb)$$,
  '22023', null,
  'Peso com 3 casas decimais recusado'
);

select throws_ok(
  $$select public.create_expense(
      '00000000-0000-0000-0000-000000002401', 'Peso 0,001', 1000,
      '00000000-0000-0000-0000-0000000024a1', 'shares',
      '[{"user_id":"00000000-0000-0000-0000-0000000024a1","weight":0.001},{"user_id":"00000000-0000-0000-0000-0000000024b1","weight":1}]'::jsonb)$$,
  '22023', null,
  'S6 peso 0,001 recusado'
);

select throws_ok(
  $$select public.create_expense(
      '00000000-0000-0000-0000-000000002401', 'Peso 1000000', 1000,
      '00000000-0000-0000-0000-0000000024a1', 'shares',
      '[{"user_id":"00000000-0000-0000-0000-0000000024a1","weight":1000000},{"user_id":"00000000-0000-0000-0000-0000000024b1","weight":1}]'::jsonb)$$,
  '22023', null,
  'S6 peso 1000000 recusado'
);

select throws_ok(
  $$select public.create_expense(
      '00000000-0000-0000-0000-000000002401', 'Peso NaN', 1000,
      '00000000-0000-0000-0000-0000000024a1', 'shares',
      '[{"user_id":"00000000-0000-0000-0000-0000000024a1","weight":"NaN"},{"user_id":"00000000-0000-0000-0000-0000000024b1","weight":1}]'::jsonb)$$,
  '22023', null,
  'S6 peso NaN recusado'
);

select lives_ok(
  $$select public.create_expense(
      '00000000-0000-0000-0000-000000002401', 'Pesos válidos', 1000,
      '00000000-0000-0000-0000-0000000024a1', 'shares',
      '[{"user_id":"00000000-0000-0000-0000-0000000024a1","weight":0.01},{"user_id":"00000000-0000-0000-0000-0000000024b1","weight":999999.99},{"user_id":"00000000-0000-0000-0000-0000000024c1","weight":1.25}]'::jsonb)$$,
  'S6 peso 0,01 e 999999,99 e 1,25 aceites'
);

-- =========================================================================
-- W2: apagar despesas (só admin ou quem criou e pagou) e acertos (só admin)
-- =========================================================================
-- B cria despesa paga por C (B criou, C pagou)
select pg_temp.login('00000000-0000-0000-0000-0000000024b1');
select public.create_expense(
  '00000000-0000-0000-0000-000000002401', 'W2 B criou C pagou', 2000,
  '00000000-0000-0000-0000-0000000024c1', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-0000000024b1"},{"user_id":"00000000-0000-0000-0000-0000000024c1"}]'::jsonb
);
delete from public.expenses where title = 'W2 B criou C pagou';
reset role;
select is(
  (select count(*)::int from public.expenses where title = 'W2 B criou C pagou'),
  1,
  'W2 quem criou mas não pagou não apaga'
);

-- C (pagador que não criou) tenta apagar
select pg_temp.login('00000000-0000-0000-0000-0000000024c1');
delete from public.expenses where title = 'W2 B criou C pagou';
reset role;
select is(
  (select count(*)::int from public.expenses where title = 'W2 B criou C pagou'),
  1,
  'W2 o pagador que não criou não apaga'
);

-- B cria despesa paga por B (criou e pagou) e apaga-a
select pg_temp.login('00000000-0000-0000-0000-0000000024b1');
select public.create_expense(
  '00000000-0000-0000-0000-000000002401', 'W2 B criou B pagou', 1500,
  '00000000-0000-0000-0000-0000000024b1', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-0000000024b1"},{"user_id":"00000000-0000-0000-0000-0000000024c1"}]'::jsonb
);
delete from public.expenses where title = 'W2 B criou B pagou';
reset role;
select is(
  (select count(*)::int from public.expenses where title = 'W2 B criou B pagou'),
  0,
  'W2 quem criou e pagou apaga a despesa'
);

-- A (admin) apaga a despesa criada por B e paga por C
select pg_temp.login('00000000-0000-0000-0000-0000000024a1');
delete from public.expenses where title = 'W2 B criou C pagou';
reset role;
select is(
  (select count(*)::int from public.expenses where title = 'W2 B criou C pagou'),
  0,
  'W2 admin apaga qualquer despesa'
);

-- Acerto registado por C (quem recebeu de B): C não o apaga, só o admin A
select pg_temp.login('00000000-0000-0000-0000-0000000024c1');
insert into public.settlements (id, space_id, from_user, to_user, amount_cents, created_by)
  values ('00000000-0000-0000-0000-000000002499', '00000000-0000-0000-0000-000000002401',
          '00000000-0000-0000-0000-0000000024b1', '00000000-0000-0000-0000-0000000024c1',
          500, '00000000-0000-0000-0000-0000000024c1');
delete from public.settlements where id = '00000000-0000-0000-0000-000000002499';
reset role;
select is(
  (select count(*)::int from public.settlements where id = '00000000-0000-0000-0000-000000002499'),
  1,
  'W2 só o admin apaga um acerto'
);

select pg_temp.login('00000000-0000-0000-0000-0000000024a1');
delete from public.settlements where id = '00000000-0000-0000-0000-000000002499';
reset role;
select is(
  (select count(*)::int from public.settlements where id = '00000000-0000-0000-0000-000000002499'),
  0,
  'W2 admin apaga um acerto'
);

-- =========================================================================
-- Privilégios da função trigger guard_shopping
-- =========================================================================
select is(
  coalesce((
    select has_function_privilege('authenticated', 'public.guard_shopping()', 'EXECUTE')
        or has_function_privilege('anon', 'public.guard_shopping()', 'EXECUTE')
        or has_function_privilege('public', 'public.guard_shopping()', 'EXECUTE')
  ), true),
  false,
  'guard_shopping sem EXECUTE para public, anon ou authenticated'
);

select * from finish();
rollback;
