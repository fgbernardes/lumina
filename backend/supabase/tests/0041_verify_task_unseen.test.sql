-- 0041: testes pgTAP para a verify_task quando a tarefa não tem responsável ou
-- já não tem quem a criou. Quem não a vê não a confirma, e quem a vê continua a
-- confirmar.
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000000041' || lpad(n::text, 2, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
grant execute on function pg_temp.pessoa(int), pg_temp.sou(int) to authenticated;

-- 1 Ana (dona e admin), 2 Bruno (vê as tarefas dos outros e fez todas),
-- 3 Carla (não vê as tarefas dos outros), 4 Duarte (vê as tarefas dos outros)
insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.pessoa(n), 'p' || n || '.41@test.pt', jsonb_build_object('display_name', 'Pessoa ' || n)
  from generate_series(1, 4) n;
insert into spaces (id, name, created_by)
values ('00000000-0000-0000-0000-00000041000a', 'Casa 41', pg_temp.pessoa(1));
insert into space_members (space_id, user_id, can_see_others_tasks) values
  ('00000000-0000-0000-0000-00000041000a', pg_temp.pessoa(2), true),
  ('00000000-0000-0000-0000-00000041000a', pg_temp.pessoa(3), false),
  ('00000000-0000-0000-0000-00000041000a', pg_temp.pessoa(4), true);

insert into tasks (id, space_id, title, status, points, created_by, assignee_id, executed_by) values
  ('00000000-0000-0000-0000-000000410001', '00000000-0000-0000-0000-00000041000a', 'Sem responsável',      'done', 10, pg_temp.pessoa(1), null,              pg_temp.pessoa(2)),
  ('00000000-0000-0000-0000-000000410002', '00000000-0000-0000-0000-00000041000a', 'Sem quem a criou',     'done', 10, null,              pg_temp.pessoa(2), pg_temp.pessoa(2)),
  ('00000000-0000-0000-0000-000000410003', '00000000-0000-0000-0000-00000041000a', 'Sem um nem outro',     'done', 10, null,              null,              pg_temp.pessoa(2)),
  ('00000000-0000-0000-0000-000000410004', '00000000-0000-0000-0000-00000041000a', 'Criada pela Carla',    'done', 10, pg_temp.pessoa(3), null,              pg_temp.pessoa(2)),
  ('00000000-0000-0000-0000-000000410005', '00000000-0000-0000-0000-00000041000a', 'Entregue à Carla',     'done', 10, null,              pg_temp.pessoa(3), pg_temp.pessoa(2));

-- ===== Quem não vê a tarefa =====
select pg_temp.sou(3);
select results_eq($$ select title from tasks order by title $$,
  $$ values ('Criada pela Carla'), ('Entregue à Carla') $$,
  'a Carla só vê a tarefa que criou e a que lhe foi entregue');
select throws_ok($$ select verify_task('00000000-0000-0000-0000-000000410001') $$,
  '42501', 'Não podes confirmar uma tarefa que não vês', 'não confirma uma sem responsável');
select throws_ok($$ select verify_task('00000000-0000-0000-0000-000000410002') $$,
  '42501', 'Não podes confirmar uma tarefa que não vês', 'nem uma sem quem a criou');
select throws_ok($$ select verify_task('00000000-0000-0000-0000-000000410003') $$,
  '42501', 'Não podes confirmar uma tarefa que não vês', 'nem uma sem um nem outro');
reset role;
select is((select count(*)::int from tasks where verified_at is not null), 0, 'as recusas não confirmam nada');
select is((select count(*)::int from points_events), 0, 'nem dão pontos');

-- ===== Quem vê a tarefa continua a confirmar =====
select pg_temp.sou(3);
select lives_ok($$ select verify_task('00000000-0000-0000-0000-000000410004') $$,
  'a Carla confirma a que criou, mesmo sem responsável');
select lives_ok($$ select verify_task('00000000-0000-0000-0000-000000410005') $$,
  'e a que lhe foi entregue, mesmo sem quem a criou');
select pg_temp.sou(4);
select lives_ok($$ select verify_task('00000000-0000-0000-0000-000000410001') $$,
  'o Duarte, que vê as tarefas dos outros, confirma uma sem responsável');
select pg_temp.sou(1);
select lives_ok($$ select verify_task('00000000-0000-0000-0000-000000410003') $$,
  'a admin confirma uma sem um nem outro');
reset role;
select results_eq($$ select user_id, reason::text, sum(points)::int from points_events group by 1, 2 $$,
  $$ values (pg_temp.pessoa(2), 'task_done', 40) $$, 'os pontos das quatro vão para quem as fez');

-- ===== Permissões =====
select ok(not has_function_privilege('anon', 'public.verify_task(uuid)', 'execute'),
  'sem sessão não se chama a verify_task');
select ok(has_function_privilege('authenticated', 'public.verify_task(uuid)', 'execute'),
  'com sessão chama-se');
select ok((select prosecdef and 'search_path=public, pg_temp' = any (proconfig) from pg_proc
            where oid = 'public.verify_task(uuid)'::regprocedure),
  'continua com privilégios próprios e search_path fixo');

select * from finish();
rollback;
