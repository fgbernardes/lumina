-- 0049: testes pgTAP dos perfis de crianças sem conta. Só os admins do espaço os
-- veem e gerem, as tarefas são confirmadas por um adulto e uma criança nunca
-- entra nas despesas, nas compras ou nos pontos.
begin;
create extension if not exists pgtap with schema extensions;
select plan(61);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000000049' || lpad(n::text, 2, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
grant execute on function pg_temp.pessoa(int), pg_temp.sou(int) to authenticated;

-- 1 e 2: admins da casa. 3: membro da casa. 4: de fora. 5: admin sozinho de uma
-- casa com um membro (6).
insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.pessoa(n), 'p' || n || '.49@test.pt', jsonb_build_object('display_name', 'Pessoa ' || n)
  from generate_series(1, 6) n;
insert into spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-00000049000a', 'Casa 49', pg_temp.pessoa(1)),
  ('00000000-0000-0000-0000-00000049000b', 'Casa de fora', pg_temp.pessoa(4)),
  ('00000000-0000-0000-0000-00000049000c', 'Casa partilhada', pg_temp.pessoa(5));
insert into space_members (space_id, user_id, role, can_see_expenses, can_see_others_tasks) values
  ('00000000-0000-0000-0000-00000049000a', pg_temp.pessoa(2), 'admin', true, true),
  ('00000000-0000-0000-0000-00000049000a', pg_temp.pessoa(3), 'member', true, true),
  ('00000000-0000-0000-0000-00000049000c', pg_temp.pessoa(6), 'member', true, true);

-- O que a app 1.0 lê, antes de haver crianças
select pg_temp.sou(3);
select set_config('teste.antes', space_dashboard('00000000-0000-0000-0000-00000049000a')::text
  || my_dashboard('00000000-0000-0000-0000-00000049000a')::text, true);

-- =========================================================================
-- 1. Um adulto cria e gere
-- =========================================================================
select pg_temp.sou(1);
select lives_ok($$ insert into child_profiles (id, space_id, name, recipe) values
  ('00000000-0000-0000-0000-000000490c01', '00000000-0000-0000-0000-00000049000a', 'Rita', '{"type": "pessoa"}') $$,
  'um admin cria um perfil com nome e avatar');
select is((select created_by from child_profiles), pg_temp.pessoa(1), 'fica registado quem o criou');
select lives_ok($$ insert into child_profiles (id, space_id, name) values
  ('00000000-0000-0000-0000-000000490c02', '00000000-0000-0000-0000-00000049000a', 'Tomás') $$, 'o avatar é opcional');
select throws_ok($$ insert into child_profiles (space_id, name, created_by) values
  ('00000000-0000-0000-0000-00000049000a', 'Zé', pg_temp.pessoa(2)) $$, '42501', null, 'não se cria em nome de outro adulto');
select throws_ok($$ insert into child_profiles (space_id, name) values ('00000000-0000-0000-0000-00000049000b', 'Zé') $$,
  '42501', null, 'nem no espaço dos outros');
select lives_ok($$ insert into child_tasks (id, child_id, title) values
  ('00000000-0000-0000-0000-000000490d01', '00000000-0000-0000-0000-000000490c01', 'Arrumar os brinquedos'),
  ('00000000-0000-0000-0000-000000490d02', '00000000-0000-0000-0000-000000490c01', 'Pôr a mesa') $$, 'dá-lhe tarefas');
select throws_ok($$ insert into child_tasks (child_id, title, status) values
  ('00000000-0000-0000-0000-000000490c01', 'Já feita', 'confirmed') $$, '42501', null, 'uma tarefa nasce sempre por fazer');

-- O outro adulto da casa
select pg_temp.sou(2);
select is((select count(*)::int from child_profiles) + (select count(*)::int from child_tasks), 4, 'o outro admin vê o mesmo');
update child_profiles set name = 'Rita Maria' where name = 'Rita';
select ok((select name = 'Rita Maria' and recipe = '{"type": "pessoa"}' from child_profiles where id = '00000000-0000-0000-0000-000000490c01'),
  'muda o nome, e o avatar que não veio no pedido fica igual');
select throws_ok($$ update child_profiles set space_id = '00000000-0000-0000-0000-00000049000b' $$, '42501', null, 'um perfil não muda de espaço');
select throws_ok($$ update child_profiles set created_by = null $$, '42501', null, 'nem de autor');

-- =========================================================================
-- 2. As tarefas são confirmadas por um adulto
-- =========================================================================
select throws_ok($$ update child_tasks set status = 'confirmed' where id = '00000000-0000-0000-0000-000000490d01' $$, '22023', null,
  'não se confirma o que ainda não está feito');
update child_tasks set status = 'done' where id = '00000000-0000-0000-0000-000000490d01';
select ok((select done_at = now() and confirmed_at is null and confirmed_by is null from child_tasks where id = '00000000-0000-0000-0000-000000490d01'),
  'feita, fica à espera de um adulto');
update child_tasks set status = 'confirmed' where id = '00000000-0000-0000-0000-000000490d01';
select ok((select confirmed_at = now() and confirmed_by = pg_temp.pessoa(2) from child_tasks where id = '00000000-0000-0000-0000-000000490d01'),
  'confirmada, guarda quem a confirmou');
select pg_temp.sou(1);
update child_tasks set status = 'confirmed' where id = '00000000-0000-0000-0000-000000490d01';
select is((select confirmed_by from child_tasks where id = '00000000-0000-0000-0000-000000490d01'), pg_temp.pessoa(2),
  'confirmar outra vez não muda nada');
select throws_ok($$ update child_tasks set status = 'done' where id = '00000000-0000-0000-0000-000000490d01' $$, 'PT409', null,
  'um ecrã antigo não a faz voltar atrás');
select throws_ok($$ update child_tasks set confirmed_by = pg_temp.pessoa(1) $$, '42501', null, 'quem confirmou não se escreve à mão');
select throws_ok($$ update child_tasks set child_id = '00000000-0000-0000-0000-000000490c02' $$, '42501', null, 'nem se passa a tarefa a outra criança');
update child_tasks set status = 'todo' where id = '00000000-0000-0000-0000-000000490d01';
select ok((select num_nonnulls(done_at, confirmed_at, confirmed_by) = 0 from child_tasks where id = '00000000-0000-0000-0000-000000490d01'),
  'mas pode reabrir-se de propósito');
update child_tasks set status = 'done' where id = '00000000-0000-0000-0000-000000490d01';
update child_tasks set status = 'confirmed' where id = '00000000-0000-0000-0000-000000490d01';
update child_tasks set title = 'Arrumar os livros' where id = '00000000-0000-0000-0000-000000490d01';
select is((select status from child_tasks where id = '00000000-0000-0000-0000-000000490d01'), 'confirmed', 'mudar o título não mexe no estado');

-- =========================================================================
-- 3. Mais ninguém vê
-- =========================================================================
create function pg_temp.nada(p_quem text) returns setof text language plpgsql as $$
begin
  return next is((select count(*)::int from child_profiles), 0, p_quem || ' não vê as crianças');
  return next is((select count(*)::int from child_tasks), 0, p_quem || ' não vê as tarefas delas');
  return next throws_ok($q$ insert into child_profiles (space_id, name) values ('00000000-0000-0000-0000-00000049000a', 'Zé') $q$,
    '42501', null, p_quem || ' não cria');
  return next throws_ok($q$ insert into child_tasks (child_id, title) values ('00000000-0000-0000-0000-000000490c01', 'Outra') $q$,
    '42501', null, p_quem || ' não dá tarefas');
  update child_profiles set name = 'Trocado';
  update child_tasks set status = 'todo';
  delete from child_tasks;
  delete from child_profiles;
end $$;
grant execute on function pg_temp.nada(text) to authenticated;
select pg_temp.sou(3);
select pg_temp.nada('um membro da casa');
select is((export_my_data() -> 'child_profiles'), '[]'::jsonb, 'nem as recebe na exportação');
select is(space_dashboard('00000000-0000-0000-0000-00000049000a')::text || my_dashboard('00000000-0000-0000-0000-00000049000a')::text,
  current_setting('teste.antes'), 'os resumos que a app 1.0 mostra ficam iguais');
select is((select count(*)::int from space_members where space_id = '00000000-0000-0000-0000-00000049000a')
        + (select count(*)::int from tasks), 3, 'e não há membros nem tarefas a mais');
select pg_temp.sou(4);
select pg_temp.nada('quem é de fora');
reset role;
set local role anon;
select throws_ok($$ select * from child_profiles $$, '42501', null, 'sem sessão não se leem os perfis');
select throws_ok($$ select * from child_tasks $$, '42501', null, 'nem as tarefas');
reset role;
select ok((select count(*) = 2 and bool_and(name <> 'Trocado') from child_profiles)
      and (select count(*) = 2 from child_tasks), 'depois disto tudo, continua tudo no sítio');

-- Quem deixa de ser admin deixa de ver
update space_members set role = 'member' where space_id = '00000000-0000-0000-0000-00000049000a' and user_id = pg_temp.pessoa(2);
select pg_temp.sou(2);
select is((select count(*)::int from child_profiles) + (select count(*)::int from child_tasks), 0, 'quem deixa de ser admin deixa de ver');
reset role;
update space_members set role = 'admin' where space_id = '00000000-0000-0000-0000-00000049000a' and user_id = pg_temp.pessoa(2);

-- =========================================================================
-- 4. Sem conta: nada de despesas, compras, pontos ou email
-- =========================================================================
select set_eq($$ select column_name::text from information_schema.columns where table_schema = 'public' and table_name = 'child_profiles' $$,
  array['id', 'space_id', 'name', 'recipe', 'created_by', 'created_at'], 'só se guarda o nome e o avatar, sem email nem idade');
select is((select count(*)::int from auth.users where id = '00000000-0000-0000-0000-000000490c01')
        + (select count(*)::int from profiles where id = '00000000-0000-0000-0000-000000490c01'), 0, 'uma criança não é um utilizador');
select is_empty($$ select conrelid::regclass::text from pg_constraint where contype = 'f'
    and confrelid in ('public.child_profiles'::regclass, 'public.child_tasks'::regclass) and conrelid <> 'public.child_tasks'::regclass $$,
  'nenhuma outra tabela aponta para crianças');
select pg_temp.sou(1);
select throws_ok($$ select create_expense('00000000-0000-0000-0000-00000049000a', 'Gelado', 200, '00000000-0000-0000-0000-000000490c01', 'equal',
  '[{"user_id": "00000000-0000-0000-0000-000000490c01"}]') $$, null, null, 'uma criança não paga uma despesa');
select throws_ok($$ select create_expense('00000000-0000-0000-0000-00000049000a', 'Gelado', 200, pg_temp.pessoa(1), 'equal',
  '[{"user_id": "00000000-0000-0000-0000-000000490c01"}]') $$, null, null, 'nem entra na divisão');
select throws_ok($$ insert into space_members (space_id, user_id) values
  ('00000000-0000-0000-0000-00000049000a', '00000000-0000-0000-0000-000000490c01') $$, null, null, 'nem passa a membro');
select throws_ok($$ insert into tasks (space_id, title, assignee_id, created_by) values
  ('00000000-0000-0000-0000-00000049000a', 'Lixo', '00000000-0000-0000-0000-000000490c01', pg_temp.pessoa(1)) $$, null, null,
  'nem fica responsável por uma tarefa do espaço');
select throws_ok($$ select adjust_points('00000000-0000-0000-0000-00000049000a', '00000000-0000-0000-0000-000000490c01', 5, 'x') $$, null, null,
  'nem recebe pontos');
-- Quem se fizesse passar pela criança não teria acesso a nada
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000490c01", "role": "authenticated"}', true);
select is((select count(*)::int from expenses) + (select count(*)::int from shopping_items) + (select count(*)::int from spaces)
        + (select count(*)::int from child_profiles), 0, 'o número de uma criança não serve para entrar');

-- =========================================================================
-- 5. Limite e retirar
-- =========================================================================
select pg_temp.sou(4);
select lives_ok($$ insert into child_profiles (space_id, name)
  select '00000000-0000-0000-0000-00000049000b', 'Criança ' || n from generate_series(1, 10) n $$, 'cabem 10 por espaço');
select throws_ok($$ insert into child_profiles (space_id, name) values ('00000000-0000-0000-0000-00000049000b', 'Mais uma') $$,
  '23514', 'Cada espaço tem no máximo 10 perfis de crianças', 'o 11.º é recusado');
select pg_temp.sou(2);
delete from child_tasks where id = '00000000-0000-0000-0000-000000490d02';
select is((select count(*)::int from child_tasks), 1, 'um admin apaga uma tarefa');

-- =========================================================================
-- 6. Exportar os dados
-- =========================================================================
select pg_temp.sou(1);
select is((select jsonb_agg(c -> 'name') from jsonb_array_elements(export_my_data() -> 'child_profiles') c),
  '["Rita Maria", "Tomás"]'::jsonb, 'quem criou os perfis recebe-os na exportação');
select is((select c #>> '{tasks,0,title}' from jsonb_array_elements(export_my_data() -> 'child_profiles') c where c ->> 'name' = 'Rita Maria'),
  'Arrumar os livros', 'com as tarefas');
select ok(export_my_data() ?& array['exported_at', 'user_id', 'profile', 'avatars', 'memberships', 'tasks', 'shopping_items',
  'points_events', 'expenses_paid_or_created', 'expense_shares', 'settlements'], 'e tudo o que já vinha continua a vir');
select pg_temp.sou(2);
select is((export_my_data() -> 'child_profiles'), '[]'::jsonb, 'os dados de uma criança só saem com quem a registou');

-- =========================================================================
-- 7. Apagar a conta
-- =========================================================================
select pg_temp.sou(1);
select lives_ok($$ select delete_my_account() $$, 'quem criou os perfis apaga a conta');
reset role;
select is((select count(*)::int from child_profiles where space_id = '00000000-0000-0000-0000-00000049000a' and created_by is null), 2,
  'os perfis ficam com o outro admin, sem o nome de quem saiu');
select pg_temp.sou(2);
select is((select count(*)::int from child_profiles), 2, 'que continua a vê-los');
select lives_ok($$ select delete_my_account() $$, 'o último admin apaga a conta');
reset role;
select is((select role::text from space_members where space_id = '00000000-0000-0000-0000-00000049000a' and user_id = pg_temp.pessoa(3)), 'admin',
  'o membro que sobra passa a admin');
select is((select count(*)::int from child_profiles where space_id = '00000000-0000-0000-0000-00000049000a'), 0,
  'mas não recebe as crianças, que ele nunca pôde ver');
select is((select count(*)::int from child_tasks), 0, 'nem as tarefas delas');
select is((select count(*)::int from child_profiles where space_id = '00000000-0000-0000-0000-00000049000b'), 10, 'os outros espaços não mudam');

select pg_temp.sou(5);
insert into child_profiles (space_id, name) values ('00000000-0000-0000-0000-00000049000c', 'Leo');
select transfer_ownership('00000000-0000-0000-0000-00000049000c', pg_temp.pessoa(6));
select pg_temp.sou(6);
select is((select count(*)::int from child_profiles), 1, 'passar a posse de propósito dá acesso ao novo admin');
reset role;
delete from spaces where id = '00000000-0000-0000-0000-00000049000b';
select is((select count(*)::int from child_profiles), 1, 'apagar um espaço apaga as crianças dele');

select * from finish();
rollback;
