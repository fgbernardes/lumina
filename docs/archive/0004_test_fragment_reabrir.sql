-- ========== Reabrir e voltar a ganhar ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
update tasks set status = 'todo' where id = '55555555-5555-5555-5555-555555555551';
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
select is((select total from points_balance
            where user_id = '00000000-0000-0000-0000-00000000000b'), 30,
  'Pontos voltam a entrar (6 + 24)');
