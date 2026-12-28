begin;
create extension if not exists pgtap with schema extensions;
select plan(25);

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

-- Tarefas de B: T1 com prazo futuro (20 pts), T2 sem prazo (10 pts)
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into tasks (id, space_id, title, assignee_id, points, due_at) values
  ('55555555-5555-5555-5555-555555555551', '11111111-1111-1111-1111-111111111111',
   'Aspirar', '00000000-0000-0000-0000-00000000000b', 20, now() + interval '1 day'),
  ('55555555-5555-5555-5555-555555555552', '11111111-1111-1111-1111-111111111111',
   'Lixo', '00000000-0000-0000-0000-00000000000b', 10, null);

-- ========== Proteção dos pontos ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ update tasks set points = 100 where id = '55555555-5555-5555-5555-555555555551' $$,
  'P0001', 'Só admins alteram os pontos de uma tarefa', 'Member não altera pontos');

select throws_ok(
  $$ insert into points_events (space_id, user_id, reason, points) values
     ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b',
      'manual_adjust', 999) $$,
  '42501', null, 'Insert direto em points_events bloqueado');

-- ========== Confirmação ==========
select throws_ok(
  $$ select verify_task('55555555-5555-5555-5555-555555555551') $$,
  'P0001', 'A tarefa ainda não está concluída', 'Não se confirma tarefa por concluir');

update tasks set status = 'done' where id in
  ('55555555-5555-5555-5555-555555555551', '55555555-5555-5555-5555-555555555552');

select throws_ok(
  $$ select verify_task('55555555-5555-5555-5555-555555555551') $$,
  'P0001', 'Não podes confirmar a tua própria tarefa', 'Executor não se autoconfirma');

select pg_temp.login('00000000-0000-0000-0000-00000000000d');
select throws_ok(
  $$ select verify_task('55555555-5555-5555-5555-555555555551') $$,
  'P0001', 'Tarefa inválida', 'Estranho não confirma');

select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select lives_ok(
  $$ select verify_task('55555555-5555-5555-5555-555555555551') $$,
  'Outro member confirma');
select is((select verified_by from tasks where id = '55555555-5555-5555-5555-555555555551'),
  '00000000-0000-0000-0000-00000000000c'::uuid, 'verified_by preenchido');
select throws_ok(
  $$ select verify_task('55555555-5555-5555-5555-555555555551') $$,
  'P0001', 'Já confirmada', 'Não se confirma duas vezes');

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok(
  $$ select verify_task('55555555-5555-5555-5555-555555555552') $$,
  'Admin confirma');

-- ========== Pontos e bónus ==========
select is((select sum(points)::int from points_events
            where user_id = '00000000-0000-0000-0000-00000000000b'), 34,
  'B: 20 + bónus 4 + 10 = 34');
select is((select count(*)::int from points_events
            where task_id = '55555555-5555-5555-5555-555555555552'
              and reason = 'on_time_bonus'), 0,
  'Sem prazo, sem bónus');

-- ========== Ajuste manual ==========
select lives_ok(
  $$ select adjust_points('11111111-1111-1111-1111-111111111111',
                          '00000000-0000-0000-0000-00000000000b', -4, 'Correção') $$,
  'Admin ajusta pontos');
select is((select total from points_balance
            where user_id = '00000000-0000-0000-0000-00000000000b'), 30,
  'Saldo reflete ajuste');

select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select throws_ok(
  $$ select adjust_points('11111111-1111-1111-1111-111111111111',
                          '00000000-0000-0000-0000-00000000000c', 500, 'Batota') $$,
  'P0001', 'Só admins', 'Member não ajusta pontos');

-- ========== Ranking opt-in ==========
select is((select count(*)::int from points_events
            where user_id = '00000000-0000-0000-0000-00000000000b'), 0,
  'C não vê pontos de B (ranking desligado)');

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select is((select total from points_balance), 30, 'B vê os seus pontos');

-- Desde a 0016 (N4), o update direto dá erro em vez de ficar em silêncio
select throws_ok(
  $$ update space_members set show_in_ranking = true
      where user_id = '00000000-0000-0000-0000-00000000000b' $$,
  '42501', null, 'Update direto continua bloqueado');

select lives_ok(
  $$ select set_my_ranking('11111111-1111-1111-1111-111111111111', true) $$,
  'B liga o seu ranking');

select pg_temp.login('00000000-0000-0000-0000-00000000000d');
select throws_ok(
  $$ select set_my_ranking('11111111-1111-1111-1111-111111111111', true) $$,
  'P0001', 'Não és membro deste espaço', 'Estranho não entra no ranking');

select pg_temp.login('00000000-0000-0000-0000-00000000000c');
-- Desde a 0043, o histórico é só do próprio e do admin. O total de quem aceita o
-- ranking continua a vir do space_dashboard.
select is((select total from points_balance
            where user_id = '00000000-0000-0000-0000-00000000000b'), null,
  'Com opt-in, C continua sem ler o histórico de B');

-- ========== Reabrir e voltar a ganhar ==========
-- Desde a 0021 (W3), reabrir uma tarefa confirmada só o admin
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
update tasks set status = 'todo' where id = '55555555-5555-5555-5555-555555555551';
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select is((select verified_at from tasks where id = '55555555-5555-5555-5555-555555555551'),
  null, 'Reabrir limpa a confirmação');
select is((select points from points_events
            where task_id = '55555555-5555-5555-5555-555555555551'
              and reason = 'task_reopened'), -24,
  'Estorno de 20 + 4 de bónus');
select is((select total from points_balance), 6, 'Saldo: 30 - 24 = 6');

update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555555551';
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select lives_ok(
  $$ select verify_task('55555555-5555-5555-5555-555555555551') $$,
  'Tarefa reaberta pode ser confirmada de novo');
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select is((select total from points_balance
            where user_id = '00000000-0000-0000-0000-00000000000b'), 30,
  'Pontos voltam a entrar (6 + 24)');

select * from finish();
rollback;