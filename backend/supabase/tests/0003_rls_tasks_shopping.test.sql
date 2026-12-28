begin;
create extension if not exists pgtap with schema extensions;
select plan(20);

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

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select apply_floorplan_template('11111111-1111-1111-1111-111111111111',
                                'a0000000-0000-0000-0000-000000000001');

-- ========== Criação e CPE ==========
insert into tasks (id, space_id, zone_id, title, assignee_id)
select '33333333-3333-3333-3333-333333333331', space_id, id, 'Limpar cozinha',
       '00000000-0000-0000-0000-00000000000b'
  from zones where name = 'zone.kitchen';

select is((select conceived_by from tasks where id = '33333333-3333-3333-3333-333333333331'),
  '00000000-0000-0000-0000-00000000000a'::uuid, 'conceived_by = criador');
select is((select created_by from tasks where id = '33333333-3333-3333-3333-333333333331'),
  '00000000-0000-0000-0000-00000000000a'::uuid, 'created_by forçado a auth.uid()');

select throws_ok(
  $$ insert into tasks (space_id, title, assignee_id) values
     ('11111111-1111-1111-1111-111111111111', 'X', '00000000-0000-0000-0000-00000000000d') $$,
  'P0001', null, 'Não-membro não pode ser responsável');

-- ========== Visibilidade ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
insert into tasks (id, space_id, title) values
  ('33333333-3333-3333-3333-333333333332', '11111111-1111-1111-1111-111111111111', 'Tarefa da C');
select is((select count(*) from tasks)::int, 2, 'C vê todas (flag por defeito true)');

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
update space_members set can_see_others_tasks = false
 where user_id = '00000000-0000-0000-0000-00000000000c';

select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select is((select count(*) from tasks)::int, 1, 'C sem flag só vê as suas');

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select is((select count(*) from tasks)::int, 2, 'Admin vê sempre tudo');

select pg_temp.login('00000000-0000-0000-0000-00000000000d');
select is((select count(*) from tasks)::int, 0, 'Estranho não vê tarefas');
select throws_ok(
  $$ insert into tasks (space_id, title) values
     ('11111111-1111-1111-1111-111111111111', 'Intruso') $$,
  '42501', null, 'Estranho não cria tarefas');

-- ========== Edição ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
update tasks set title = 'hack' where id = '33333333-3333-3333-3333-333333333331';
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select is((select title from tasks where id = '33333333-3333-3333-3333-333333333331'),
  'Limpar cozinha', 'C não edita tarefa alheia');

-- ========== Compras automáticas ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
insert into task_supplies (id, task_id, space_id, name, quantity, unit, is_missing) values
  ('44444444-4444-4444-4444-444444444441', '33333333-3333-3333-3333-333333333331',
   '11111111-1111-1111-1111-111111111111', 'Detergente', 1, 'un', true),
  ('44444444-4444-4444-4444-444444444442', '33333333-3333-3333-3333-333333333331',
   '11111111-1111-1111-1111-111111111111', 'Esponjas', 3, 'un', false);

select is((select count(*) from shopping_items)::int, 1, 'Só o item em falta vai para compras');
select is((select source_task_id from shopping_items),
  '33333333-3333-3333-3333-333333333331'::uuid, 'Ligado à tarefa de origem');

update task_supplies set quantity = 2 where id = '44444444-4444-4444-4444-444444444441';
select is((select count(*) from shopping_items)::int, 1, 'Sem duplicados ao atualizar');
select is((select quantity from shopping_items), 2::numeric, 'Quantidade sincronizada');

update task_supplies set is_missing = false where id = '44444444-4444-4444-4444-444444444441';
select is((select status::text from shopping_items), 'cancelled', 'Desmarcar falta cancela');

update task_supplies set is_missing = true where id = '44444444-4444-4444-4444-444444444441';
select is((select status::text from shopping_items), 'needed', 'Remarcar reativa');

-- C (sem ver tarefas alheias) continua a ver a lista de compras
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select is((select count(*) from shopping_items)::int, 1, 'Lista de compras é partilhada');
update shopping_items set status = 'bought';

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select ok(not (select is_missing from task_supplies
                where id = '44444444-4444-4444-4444-444444444441'),
  'Comprado limpa a falta na tarefa');
select is((select bought_by from shopping_items),
  '00000000-0000-0000-0000-00000000000c'::uuid, 'bought_by preenchido');

-- ========== Conclusão ==========
update tasks set status = 'done' where id = '33333333-3333-3333-3333-333333333331';
select is((select executed_by from tasks where id = '33333333-3333-3333-3333-333333333331'),
  '00000000-0000-0000-0000-00000000000b'::uuid, 'executed_by = quem concluiu');
select isnt((select completed_at from tasks where id = '33333333-3333-3333-3333-333333333331'),
  null, 'completed_at preenchido');

select * from finish();
rollback;