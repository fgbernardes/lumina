begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- A admin de Casa; B e C membros comuns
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
insert into tasks (id, space_id, title, points, assignee_id) values
  ('55555555-5555-5555-5555-555555555541', '11111111-1111-1111-1111-111111111111',
   'Louça', 10, '00000000-0000-0000-0000-00000000000b'),
  ('55555555-5555-5555-5555-555555555542', '11111111-1111-1111-1111-111111111111',
   'Lixo', 50, '00000000-0000-0000-0000-00000000000b'),
  ('55555555-5555-5555-5555-555555555543', '11111111-1111-1111-1111-111111111111',
   'Roupa', 30, '00000000-0000-0000-0000-00000000000b');

-- ========== A2: reabrir uma tarefa por confirmar limpa o executor ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555555541';
select is((select executed_by from tasks where id = '55555555-5555-5555-5555-555555555541'),
  '00000000-0000-0000-0000-00000000000b'::uuid, 'Quem conclui fica como executor');

update tasks set status = 'todo' where id = '55555555-5555-5555-5555-555555555541';
select is((select executed_by from tasks where id = '55555555-5555-5555-5555-555555555541'),
  null::uuid, 'Reabrir sem confirmação limpa o executor');

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
update tasks set assignee_id = '00000000-0000-0000-0000-00000000000c'
 where id = '55555555-5555-5555-5555-555555555541';
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555555541';
select is((select executed_by from tasks where id = '55555555-5555-5555-5555-555555555541'),
  '00000000-0000-0000-0000-00000000000c'::uuid, 'Quem volta a concluir é o novo executor');

-- A confirmação dá os pontos a C, não a B
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select verify_task('55555555-5555-5555-5555-555555555541');
select is((select coalesce(sum(points), 0)::int from points_events
            where task_id = '55555555-5555-5555-5555-555555555541'
              and user_id = '00000000-0000-0000-0000-00000000000c'),
  10, 'Os pontos vão para quem voltou a concluir');

-- ========== N3: executor de uma tarefa confirmada ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555555542';
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select verify_task('55555555-5555-5555-5555-555555555542');

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select throws_ok(
  $$ update tasks set executed_by = '00000000-0000-0000-0000-00000000000c'
      where id = '55555555-5555-5555-5555-555555555542' $$,
  '42501', null, 'Admin não troca o executor de uma tarefa confirmada');

select throws_ok(
  $$ update tasks set status = 'todo', executed_by = '00000000-0000-0000-0000-00000000000c'
      where id = '55555555-5555-5555-5555-555555555542' $$,
  '42501', null, 'Admin não troca o executor no mesmo pedido em que reabre');

select throws_ok(
  $$ update tasks set verified_at = null, verified_by = null
      where id = '55555555-5555-5555-5555-555555555542' $$,
  '42501', null, 'Admin não limpa a confirmação sem reabrir (fugia ao estorno)');

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ update tasks set executed_by = '00000000-0000-0000-0000-00000000000c'
      where id = '55555555-5555-5555-5555-555555555542' $$,
  '42501', null, 'Membro comum também não troca o executor');

-- Reabrir estorna a quem recebeu, e só depois se corrige
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok(
  $$ update tasks set status = 'todo' where id = '55555555-5555-5555-5555-555555555542' $$,
  'Admin reabre a tarefa confirmada');
select is((select coalesce(sum(points), 0)::int from points_events
            where task_id = '55555555-5555-5555-5555-555555555542'
              and user_id = '00000000-0000-0000-0000-00000000000b'),
  0, 'Reabrir devolve B a zero nesta tarefa');
select is((select coalesce(sum(points), 0)::int from points_events
            where task_id = '55555555-5555-5555-5555-555555555542'
              and user_id = '00000000-0000-0000-0000-00000000000c'),
  0, 'C não fica com pontos negativos');

-- ========== Admin numa tarefa concluída por confirmar ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555555543';
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select throws_ok(
  $$ update tasks set verified_at = now(), verified_by = '00000000-0000-0000-0000-00000000000a'
      where id = '55555555-5555-5555-5555-555555555543' $$,
  '42501', null, 'Admin também confirma só pela verify_task');

select lives_ok(
  $$ update tasks set executed_by = '00000000-0000-0000-0000-00000000000c'
      where id = '55555555-5555-5555-5555-555555555543' $$,
  'Admin continua a corrigir o executor de uma tarefa por confirmar');

select verify_task('55555555-5555-5555-5555-555555555543');
select is((select coalesce(sum(points), 0)::int from points_events
            where task_id = '55555555-5555-5555-5555-555555555543'
              and user_id = '00000000-0000-0000-0000-00000000000c'),
  30, 'Depois da correção, a confirmação paga a C');

select * from finish();
rollback;
