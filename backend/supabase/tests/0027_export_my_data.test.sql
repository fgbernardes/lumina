-- 0027: R-49 export_my_data (exportação dos próprios dados em JSON)
-- Testes escritos primeiro (TDD de segurança).
begin;
create extension if not exists pgtap with schema extensions;
select plan(12);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000027a1', 'a27@test.pt'),
  ('00000000-0000-0000-0000-0000000027b1', 'b27@test.pt');

insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-0000000027a1', 'Ana Export'),
  ('00000000-0000-0000-0000-0000000027b1', 'Bruno Privado')
on conflict (id) do update set display_name = excluded.display_name;

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Espaço 1: A (owner) e B (membro)
insert into public.spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-000000002701', 'Casa Export', '00000000-0000-0000-0000-0000000027a1'),
  ('00000000-0000-0000-0000-000000002702', 'Garagem Só de B', '00000000-0000-0000-0000-0000000027b1');

insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-000000002701', '00000000-0000-0000-0000-0000000027b1', 'member', 'other');

-- Tarefas: uma de A no espaço 1 e uma só de B no espaço 2
insert into public.tasks (id, space_id, title, created_by, assignee_id, points) values
  ('00000000-0000-0000-0000-000000002711', '00000000-0000-0000-0000-000000002701', 'Tarefa de A', '00000000-0000-0000-0000-0000000027a1', '00000000-0000-0000-0000-0000000027a1', 10),
  ('00000000-0000-0000-0000-000000002712', '00000000-0000-0000-0000-000000002702', 'Segredo de B', '00000000-0000-0000-0000-0000000027b1', '00000000-0000-0000-0000-0000000027b1', 10);

-- Compras: uma de A e uma de B
insert into public.shopping_items (id, space_id, name, added_by) values
  ('00000000-0000-0000-0000-000000002721', '00000000-0000-0000-0000-000000002701', 'Café de A', '00000000-0000-0000-0000-0000000027a1'),
  ('00000000-0000-0000-0000-000000002722', '00000000-0000-0000-0000-000000002702', 'Item secreto de B', '00000000-0000-0000-0000-0000000027b1');

-- Pontos: um evento de A e um de B
insert into public.points_events (space_id, user_id, reason, points, note) values
  ('00000000-0000-0000-0000-000000002701', '00000000-0000-0000-0000-0000000027a1', 'manual_adjust', 15, 'Bónus A'),
  ('00000000-0000-0000-0000-000000002702', '00000000-0000-0000-0000-0000000027b1', 'manual_adjust', 25, 'Bónus B');

-- Despesa no espaço 1 (partilhada) e despesa só de B no espaço 2
select pg_temp.login('00000000-0000-0000-0000-0000000027a1');
select public.create_expense(
  '00000000-0000-0000-0000-000000002701', 'Internet', 3000,
  '00000000-0000-0000-0000-0000000027a1', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-0000000027a1"},{"user_id":"00000000-0000-0000-0000-0000000027b1"}]'::jsonb
);
select pg_temp.login('00000000-0000-0000-0000-0000000027b1');
select public.create_expense(
  '00000000-0000-0000-0000-000000002702', 'Despesa secreta B', 9000,
  '00000000-0000-0000-0000-0000000027b1', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-0000000027b1"}]'::jsonb
);

reset role;

-- 1. Privilégios
select ok(
  not has_function_privilege('anon', 'public.export_my_data()', 'execute')
  and not has_function_privilege('public', 'public.export_my_data()', 'execute')
  and has_function_privilege('authenticated', 'public.export_my_data()', 'execute'),
  'export_my_data só tem EXECUTE para authenticated'
);

-- 2. anon é recusado
select set_config('role', 'anon', true),
       set_config('request.jwt.claims', '{"role":"anon"}', true);
select throws_ok(
  $$select public.export_my_data()$$,
  '42501', null,
  'anon não executa export_my_data'
);

-- 3. authenticated sem sub (auth.uid() nulo) dá 28000
select set_config('role', 'authenticated', true),
       set_config('request.jwt.claims', '{"role":"authenticated"}', true);
select throws_ok(
  $$select public.export_my_data()$$,
  '28000', null,
  'export_my_data sem sessão válida falha com 28000'
);

-- 4. A exporta apenas os próprios dados
select pg_temp.login('00000000-0000-0000-0000-0000000027a1');

select is(
  (public.export_my_data() -> 'profile' ->> 'display_name'),
  'Ana Export',
  'Devolve o perfil do próprio utilizador'
);

select is(
  jsonb_array_length(public.export_my_data() -> 'memberships'),
  1,
  'Devolve apenas os espaços onde o próprio é membro'
);

select is(
  jsonb_array_length(public.export_my_data() -> 'tasks'),
  1,
  'Devolve apenas tarefas do próprio utilizador'
);

select is(
  jsonb_array_length(public.export_my_data() -> 'shopping_items'),
  1,
  'Devolve apenas itens de compras do próprio utilizador'
);

select is(
  jsonb_array_length(public.export_my_data() -> 'points_events'),
  1,
  'Devolve apenas eventos de pontos do próprio utilizador'
);

select is(
  jsonb_array_length(public.export_my_data() -> 'expense_shares'),
  1,
  'Devolve apenas partes de despesas do próprio utilizador'
);

select is(
  jsonb_array_length(public.export_my_data() -> 'expenses_paid_or_created'),
  1,
  'Devolve apenas despesas pagas ou criadas pelo próprio'
);

select ok(
  position('Bruno Privado' in public.export_my_data()::text) = 0
  and position('Garagem Só de B' in public.export_my_data()::text) = 0
  and position('Segredo de B' in public.export_my_data()::text) = 0
  and position('Item secreto de B' in public.export_my_data()::text) = 0
  and position('Despesa secreta B' in public.export_my_data()::text) = 0
  and position('Bónus B' in public.export_my_data()::text) = 0,
  'Exportação de A não contém nenhum dado privado de B'
);

select ok(
  (public.export_my_data() ? 'exported_at')
  and (public.export_my_data() ->> 'user_id') = '00000000-0000-0000-0000-0000000027a1',
  'Inclui metadados exported_at e user_id do próprio'
);

select * from finish();
rollback;
