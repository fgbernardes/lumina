-- 0021: guardas de tarefas, pontos e Luma (R-01 g)
-- N2, N5, N7, N8, M2, M7 com S8, B1 (14/12), B1 e B3 e A3 b (10/12), W3.
begin;
create extension if not exists pgtap with schema extensions;
select plan(34);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'), ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'), ('00000000-0000-0000-0000-00000000000c', 'c@test.pt'),
  ('00000000-0000-0000-0000-00000000000d', 'd@test.pt'), ('00000000-0000-0000-0000-00000000000e', 'e@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- A admin de Casa (com B, C e E) e de Dupla (só com B); D fora de tudo
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into spaces (id, name, created_by) values
  ('11111111-1111-1111-1111-111111111111', 'Casa', '00000000-0000-0000-0000-00000000000a'), ('11111111-1111-1111-1111-111111111112', 'Dupla', '00000000-0000-0000-0000-00000000000a');
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into space_invites (space_id, token, invited_by) values
  ('11111111-1111-1111-1111-111111111111', 'tok-b', '00000000-0000-0000-0000-00000000000a'), ('11111111-1111-1111-1111-111111111111', 'tok-c', '00000000-0000-0000-0000-00000000000a'), ('11111111-1111-1111-1111-111111111111', 'tok-e', '00000000-0000-0000-0000-00000000000a'),
  ('11111111-1111-1111-1111-111111111112', 'tok-b2', '00000000-0000-0000-0000-00000000000a');
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000b'); select accept_invite('tok-b'); select accept_invite('tok-b2');
select pg_temp.login('00000000-0000-0000-0000-00000000000c'); select accept_invite('tok-c');
select pg_temp.login('00000000-0000-0000-0000-00000000000e'); select accept_invite('tok-e');

-- ===== N2: prazos =====
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into tasks (id, space_id, title, assignee_id, due_at) values
  ('55555555-5555-5555-5555-555555552101', '11111111-1111-1111-1111-111111111111', 'Prazo passado', '00000000-0000-0000-0000-00000000000b', now() - interval '1 day'),
  ('55555555-5555-5555-5555-555555552102', '11111111-1111-1111-1111-111111111111', 'Prazo futuro', '00000000-0000-0000-0000-00000000000b', now() + interval '2 days');
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ update tasks set due_at = now() + interval '5 days' where id = '55555555-5555-5555-5555-555555552101' $$,
  '42501', null, 'N2 responsável não empurra um prazo que já passou');
select lives_ok(
  $$ update tasks set due_at = now() + interval '5 days' where id = '55555555-5555-5555-5555-555555552102' $$,
  'N2 prazo ainda por vencer continua editável');
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok(
  $$ update tasks set due_at = now() + interval '5 days' where id = '55555555-5555-5555-5555-555555552101' $$,
  'N2 admin muda um prazo ultrapassado');

-- ===== N7 e N5: insert de membro comum =====
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
insert into tasks (id, space_id, title, created_at) values
  ('55555555-5555-5555-5555-555555552103', '11111111-1111-1111-1111-111111111111', 'Do B', '2000-01-01');
select is((select points from tasks where id = '55555555-5555-5555-5555-555555552103'), 0,
  'Tarefa criada por membro comum nasce com 0 pontos');
select is((select created_at from tasks where id = '55555555-5555-5555-5555-555555552103'), now(),
  'N5 created_at é sempre now() para quem vem da API');
select is((select conceived_by from tasks where id = '55555555-5555-5555-5555-555555552103'), '00000000-0000-0000-0000-00000000000b'::uuid,
  'N5 conceived_by vazio fica com quem criou');
select throws_ok(
  $$ insert into tasks (space_id, title, conceived_by) values ('11111111-1111-1111-1111-111111111111', 'Ideia do C', '00000000-0000-0000-0000-00000000000c') $$,
  '42501', null, 'N5 membro comum não põe outra pessoa como quem concebeu');
select lives_ok(
  $$ insert into tasks (space_id, title, conceived_by) values ('11111111-1111-1111-1111-111111111111', 'Ideia minha', '00000000-0000-0000-0000-00000000000b') $$,
  'N5 membro comum põe-se a si como quem concebeu');
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok(
  $$ update tasks set points = 15 where id = '55555555-5555-5555-5555-555555552103' $$,
  'N7 o admin atribui os pontos depois');

-- ===== A3 b =====
select throws_ok(
  $$ insert into tasks (space_id, title, status, executed_by, verified_at, verified_by)
     values ('11111111-1111-1111-1111-111111111111', 'Já confirmada', 'done', '00000000-0000-0000-0000-00000000000b', now(), '00000000-0000-0000-0000-00000000000a') $$,
  '42501', null, 'A3 nem o admin cria tarefa já confirmada');

-- ===== M2: adjust_points =====
select throws_ok($$ select adjust_points('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000d', 5, 'bónus') $$,
  '42501', null, 'M2 não ajusta pontos de quem não é membro');
select throws_ok($$ select adjust_points('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b', 0, 'nada') $$,
  '22023', null, 'M2 ajuste de 0 pontos recusado');
select throws_ok($$ select adjust_points('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b', 20000, 'muito') $$,
  '22023', null, 'M2 ajuste fora do intervalo recusado');
select throws_ok($$ select adjust_points('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b', 5, '   ') $$,
  '22023', null, 'M2 ajuste sem nota recusado');
select lives_ok($$ select adjust_points('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b', 5, 'ajudou na mudança') $$,
  'M2 ajuste válido passa');

-- ===== M7 e S8: luma_propose =====
insert into task_rules (id, space_id, title, recurrence, mode, fixed_user_id)
values ('77777777-7777-7777-7777-777777777721', '11111111-1111-1111-1111-111111111111', 'Lixo', 'daily', 'fixed', '00000000-0000-0000-0000-00000000000b');
select throws_ok($$ select luma_propose('11111111-1111-1111-1111-111111111111', current_date, current_date + 31) $$,
  '22023', null, 'M7 período de mais de 31 dias recusado');
select lives_ok($$ select luma_propose('11111111-1111-1111-1111-111111111111', current_date, current_date + 6) $$,
  'M7 proposta de uma semana passa');
select throws_ok($$ select luma_propose('11111111-1111-1111-1111-111111111111', current_date + 20, current_date + 25) $$,
  '23505', null, 'S8 proposta nova recusada enquanto houver outra pendente');
select lives_ok($$ select luma_approve((select id from luma_proposals where space_id = '11111111-1111-1111-1111-111111111111' and status = 'pending')) $$,
  'Admin aprova a proposta pendente');
select throws_ok($$ select luma_propose('11111111-1111-1111-1111-111111111111', current_date + 3, current_date + 9) $$,
  '23505', null, 'M7 proposta sobreposta a uma aprovada recusada');
select lives_ok($$ select luma_propose('11111111-1111-1111-1111-111111111111', current_date + 7, current_date + 13) $$,
  'M7 proposta a seguir à aprovada passa');

-- ===== N8 =====
select is((select count(*)::int from pg_proc where pronamespace = 'public'::regnamespace
             and proname in ('guard_task_insert', 'guard_task_update', 'protect_task_points', 'protect_task_assignment')
             and not prosecdef and proconfig @> array['search_path=public, pg_temp']
             and prosrc like '%current_user not in%'),
  4, 'N8 os quatro guardas de tarefas são SECURITY INVOKER com current_user');

-- ===== B1 (14/12): executor só numa tarefa concluída =====
insert into tasks (id, space_id, title, assignee_id) values ('55555555-5555-5555-5555-555555552104', '11111111-1111-1111-1111-111111111111', 'Por fazer', '00000000-0000-0000-0000-00000000000b');
update tasks set executed_by = '00000000-0000-0000-0000-00000000000c' where id = '55555555-5555-5555-5555-555555552104';
select is((select executed_by from tasks where id = '55555555-5555-5555-5555-555555552104'), null::uuid,
  'Tarefa por fazer não tem executor');
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555552104';
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
update tasks set status = 'cancelled' where id = '55555555-5555-5555-5555-555555552104';
select is((select coalesce(executed_by::text, '-') || '/' || coalesce(completed_at::text, '-') from tasks where id = '55555555-5555-5555-5555-555555552104'),
  '-/-', 'concluída para cancelada limpa o executor');
select pg_temp.login('00000000-0000-0000-0000-00000000000e');
insert into tasks (id, space_id, title) values ('55555555-5555-5555-5555-555555552105', '11111111-1111-1111-1111-111111111111', 'Do E');
update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555552105';
delete from space_members where space_id = '11111111-1111-1111-1111-111111111111' and user_id = '00000000-0000-0000-0000-00000000000e';
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok($$ update tasks set status = 'todo' where id = '55555555-5555-5555-5555-555555552105' $$,
  'reabrir com o executor fora do espaço passa');

-- ===== B1 (10/12): ninguém confirma a própria tarefa =====
insert into tasks (id, space_id, title, assignee_id) values
  ('55555555-5555-5555-5555-555555552106', '11111111-1111-1111-1111-111111111111', 'Do admin', '00000000-0000-0000-0000-00000000000a'),
  ('55555555-5555-5555-5555-555555552107', '11111111-1111-1111-1111-111111111111', 'Do admin, escondida', '00000000-0000-0000-0000-00000000000a');
update tasks set status = 'done' where id in ('55555555-5555-5555-5555-555555552106', '55555555-5555-5555-5555-555555552107');
update space_members set can_see_others_tasks = false where space_id = '11111111-1111-1111-1111-111111111111' and user_id = '00000000-0000-0000-0000-00000000000c';
select throws_ok($$ select verify_task('55555555-5555-5555-5555-555555552106') $$,
  'P0001', null, 'B1 admin não confirma a sua sozinho');
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select lives_ok($$ select verify_task('55555555-5555-5555-5555-555555552106') $$,
  'B1 outro membro dá o consenso e confirma a do admin');
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select throws_ok($$ select verify_task('55555555-5555-5555-5555-555555552107') $$,
  '42501', null, 'B1 quem não vê a tarefa não a confirma');

-- ===== W3 =====
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into tasks (id, space_id, title, assignee_id) values ('55555555-5555-5555-5555-555555552108', '11111111-1111-1111-1111-111111111111', 'Do B', '00000000-0000-0000-0000-00000000000b');
select pg_temp.login('00000000-0000-0000-0000-00000000000b'); update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555552108';
select pg_temp.login('00000000-0000-0000-0000-00000000000a'); select verify_task('55555555-5555-5555-5555-555555552108');
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok($$ update tasks set status = 'todo' where id = '55555555-5555-5555-5555-555555552108' $$,
  '42501', null, 'W3 quem fez não reabre a tarefa confirmada');
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok($$ update tasks set status = 'todo' where id = '55555555-5555-5555-5555-555555552108' $$,
  'W3 admin reabre a tarefa confirmada');
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
insert into tasks (id, space_id, title) values ('55555555-5555-5555-5555-555555552109', '11111111-1111-1111-1111-111111111111', 'Criada pelo C');
select pg_temp.login('00000000-0000-0000-0000-00000000000a'); update tasks set assignee_id = '00000000-0000-0000-0000-00000000000b' where id = '55555555-5555-5555-5555-555555552109';
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select throws_ok($$ update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555552109' $$,
  '42501', null, 'W3 membro que não é o responsável não conclui a tarefa');
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select lives_ok($$ update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555552109' $$,
  'W3 o responsável conclui a tarefa');

-- ===== B3: total de pontos só com 3 ou mais membros =====
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select is(space_dashboard('11111111-1111-1111-1111-111111111112')->'points_total', 'null'::jsonb, 'B3 sem total com 2 membros');
select isnt(space_dashboard('11111111-1111-1111-1111-111111111111')->'points_total', 'null'::jsonb, 'B3 com 3 membros o total aparece');

select * from finish();
rollback;
