-- 0022: correções dos achados G1, G2 e G3 (revisão de 23/12/2026)
-- G1: apagar a conta falha quando o utilizador é responsável e executor da mesma tarefa.
-- G2: points_total no space_dashboard deixava deduzir pontos de quem não fez opt-in.
-- G3: verify_task numa tarefa concluída sem executor dava erro cru 23502.
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Utilizadores de teste
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000022a1', 'a22@test.pt', '{"display_name":"Ana"}'),
  ('00000000-0000-0000-0000-0000000022b2', 'b22@test.pt', '{"display_name":"Bruno"}'),
  ('00000000-0000-0000-0000-0000000022c3', 'c22@test.pt', '{"display_name":"Carla"}'),
  ('00000000-0000-0000-0000-0000000022d4', 'd22@test.pt', '{"display_name":"Diogo"}'),
  ('00000000-0000-0000-0000-0000000022e5', 'e22@test.pt', '{"display_name":"Eva"}'),
  ('00000000-0000-0000-0000-0000000022f6', 'f22@test.pt', '{"display_name":"Fábio"}'),
  ('00000000-0000-0000-0000-000000002207', 'g22@test.pt', '{"display_name":"Gisela"}'),
  ('00000000-0000-0000-0000-000000002208', 'h22@test.pt', '{"display_name":"Hugo"}');

-- ===== G1: apagar a conta com tarefas atribuídas e/ou executadas =====
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-000000002211', 'Casa G1', '00000000-0000-0000-0000-0000000022a1');
insert into public.space_members (space_id, user_id, role, relationship, added_by) values
  ('00000000-0000-0000-0000-000000002211', '00000000-0000-0000-0000-0000000022b2', 'member', 'tenant', '00000000-0000-0000-0000-0000000022a1'),
  ('00000000-0000-0000-0000-000000002211', '00000000-0000-0000-0000-0000000022c3', 'member', 'tenant', '00000000-0000-0000-0000-0000000022a1'),
  ('00000000-0000-0000-0000-000000002211', '00000000-0000-0000-0000-0000000022d4', 'member', 'tenant', '00000000-0000-0000-0000-0000000022a1'),
  ('00000000-0000-0000-0000-000000002211', '00000000-0000-0000-0000-0000000022f6', 'member', 'tenant', '00000000-0000-0000-0000-0000000022a1');

-- Tarefa 2251: B é responsável e executor (status = done)
insert into public.tasks (id, space_id, title, assignee_id, executed_by, status, created_by) values
  ('00000000-0000-0000-0000-000000002251', '00000000-0000-0000-0000-000000002211', 'Lavar loiça',
   '00000000-0000-0000-0000-0000000022b2', '00000000-0000-0000-0000-0000000022b2', 'done',
   '00000000-0000-0000-0000-0000000022a1');

-- Tarefa 2252: C só é responsável por fazer (status = todo)
insert into public.tasks (id, space_id, title, assignee_id, status, created_by) values
  ('00000000-0000-0000-0000-000000002252', '00000000-0000-0000-0000-000000002211', 'Limpar sala',
   '00000000-0000-0000-0000-0000000022c3', 'todo',
   '00000000-0000-0000-0000-0000000022a1');

-- Tarefa 2253: D só é executor, responsável é A (status = done, não confirmada)
insert into public.tasks (id, space_id, title, assignee_id, executed_by, status, created_by) values
  ('00000000-0000-0000-0000-000000002253', '00000000-0000-0000-0000-000000002211', 'Arrumar garagem',
   '00000000-0000-0000-0000-0000000022a1', '00000000-0000-0000-0000-0000000022d4', 'done',
   '00000000-0000-0000-0000-0000000022a1');

-- 1. Apagar a conta de quem é responsável e executor da mesma tarefa
select pg_temp.login('00000000-0000-0000-0000-0000000022b2');
select lives_ok($$ select public.delete_my_account() $$,
  'Apagar a conta de quem é responsável e executor da mesma tarefa');
reset role;
select set_config('request.jwt.claims', '', true);

-- 2. Depois de apagar a conta, a tarefa fica sem responsável nem executor
select is((select count(*)::int from public.tasks
            where id = '00000000-0000-0000-0000-000000002251'
              and assignee_id is null
              and executed_by is null
              and status = 'done'),
  1, 'Depois de apagar a conta, a tarefa fica sem responsável nem executor');

-- 3. Apagar a conta de quem só tem uma tarefa atribuída por fazer
select pg_temp.login('00000000-0000-0000-0000-0000000022c3');
select lives_ok($$ select public.delete_my_account() $$,
  'Apagar a conta de quem só tem uma tarefa atribuída por fazer');
reset role;
select set_config('request.jwt.claims', '', true);

-- 4. Apagar a conta de quem é só executor de uma tarefa atribuída a outro
select pg_temp.login('00000000-0000-0000-0000-0000000022d4');
select lives_ok($$ select public.delete_my_account() $$,
  'Apagar a conta de quem é só executor de uma tarefa atribuída a outro');
reset role;
select set_config('request.jwt.claims', '', true);

-- 5 e 6. Owner que é responsável e executor da mesma tarefa apaga a conta e a posse passa
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-000000002214', 'Casa G1 Owner', '00000000-0000-0000-0000-000000002207');
insert into public.space_members (space_id, user_id, role, relationship, added_by) values
  ('00000000-0000-0000-0000-000000002214', '00000000-0000-0000-0000-000000002208', 'member', 'tenant', '00000000-0000-0000-0000-000000002207');
insert into public.tasks (id, space_id, title, assignee_id, executed_by, status, created_by) values
  ('00000000-0000-0000-0000-000000002254', '00000000-0000-0000-0000-000000002214', 'Tarefa do owner',
   '00000000-0000-0000-0000-000000002207', '00000000-0000-0000-0000-000000002207', 'done',
   '00000000-0000-0000-0000-000000002207');

select pg_temp.login('00000000-0000-0000-0000-000000002207');
select lives_ok($$ select public.delete_my_account() $$,
  'Apagar a conta do owner que é responsável e executor da mesma tarefa');
reset role;
select set_config('request.jwt.claims', '', true);

select is((select user_id from public.space_members
            where space_id = '00000000-0000-0000-0000-000000002214'
              and relationship = 'owner' and role = 'admin'),
  '00000000-0000-0000-0000-000000002208'::uuid,
  'Passagem de posse preservada depois de owner com tarefa própria apagar a conta');

-- 7. Forjar atribuição a quem não é membro continua bloqueado pelo validate_task
select pg_temp.login('00000000-0000-0000-0000-0000000022a1');
select throws_ok(
  $$ update public.tasks set assignee_id = '00000000-0000-0000-0000-0000000022e5'
      where id = '00000000-0000-0000-0000-000000002252' $$,
  'P0001', 'Responsável/executor tem de ser membro do espaço',
  'Forjar atribuição a quem não é membro continua bloqueado');
reset role;
select set_config('request.jwt.claims', '', true);

-- ===== G2: points_total não deixa deduzir pontos de quem não fez opt-in =====
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-000000002212', 'Casa G2', '00000000-0000-0000-0000-0000000022a1');
insert into public.space_members (space_id, user_id, role, relationship, show_in_ranking) values
  ('00000000-0000-0000-0000-000000002212', '00000000-0000-0000-0000-0000000022e5', 'member', 'tenant', true),
  ('00000000-0000-0000-0000-000000002212', '00000000-0000-0000-0000-0000000022f6', 'member', 'tenant', false);
update public.space_members set show_in_ranking = true
 where space_id = '00000000-0000-0000-0000-000000002212'
   and user_id = '00000000-0000-0000-0000-0000000022a1';

-- A (5 pontos, opt-in), E (11 pontos, opt-in), F (37 pontos, sem opt-in)
insert into public.points_events (space_id, user_id, reason, points, created_by) values
  ('00000000-0000-0000-0000-000000002212', '00000000-0000-0000-0000-0000000022a1', 'manual_adjust', 5,  '00000000-0000-0000-0000-0000000022a1'),
  ('00000000-0000-0000-0000-000000002212', '00000000-0000-0000-0000-0000000022e5', 'manual_adjust', 11, '00000000-0000-0000-0000-0000000022a1'),
  ('00000000-0000-0000-0000-000000002212', '00000000-0000-0000-0000-0000000022f6', 'manual_adjust', 37, '00000000-0000-0000-0000-0000000022a1');

-- 8. O total não deixa deduzir os pontos de quem não fez opt-in
select pg_temp.login('00000000-0000-0000-0000-0000000022e5');
select is(
  (select (coalesce((d->>'points_total')::int, 0) - coalesce((select sum((r->>'total')::int)::int from jsonb_array_elements(d->'ranking') r), 0))::int
     from (select public.space_dashboard('00000000-0000-0000-0000-000000002212') as d) s),
  0, 'O total não deixa deduzir os pontos de quem não fez opt-in');
reset role;
select set_config('request.jwt.claims', '', true);

-- 9. Com 3 membros e ninguém em opt-in o total é 0 e não revela pontos privados
update public.space_members set show_in_ranking = false
 where space_id = '00000000-0000-0000-0000-000000002212';
select pg_temp.login('00000000-0000-0000-0000-0000000022e5');
select is((public.space_dashboard('00000000-0000-0000-0000-000000002212')->>'points_total')::int,
  0, 'Com 3 membros e ninguém em opt-in o total é 0 e não revela pontos privados');
reset role;
select set_config('request.jwt.claims', '', true);

-- 10. B3 sem total com 2 membros (mesmo com opt-in)
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-000000002213', 'Casa G2 Dois', '00000000-0000-0000-0000-0000000022a1');
insert into public.space_members (space_id, user_id, role, relationship, show_in_ranking) values
  ('00000000-0000-0000-0000-000000002213', '00000000-0000-0000-0000-0000000022e5', 'member', 'tenant', true);
update public.space_members set show_in_ranking = true
 where space_id = '00000000-0000-0000-0000-000000002213'
   and user_id = '00000000-0000-0000-0000-0000000022a1';
insert into public.points_events (space_id, user_id, reason, points, created_by) values
  ('00000000-0000-0000-0000-000000002213', '00000000-0000-0000-0000-0000000022a1', 'manual_adjust', 10, '00000000-0000-0000-0000-0000000022a1');

select pg_temp.login('00000000-0000-0000-0000-0000000022a1');
select is(public.space_dashboard('00000000-0000-0000-0000-000000002213')->'points_total',
  'null'::jsonb, 'B3 sem total com 2 membros');
reset role;
select set_config('request.jwt.claims', '', true);

-- ===== G3: verify_task numa tarefa concluída sem executor dá erro claro =====
-- Tarefa 2253 ficou concluída sem executor depois de D apagar a conta no teste 4
select pg_temp.login('00000000-0000-0000-0000-0000000022a1');
select throws_ok(
  $$ select public.verify_task('00000000-0000-0000-0000-000000002253') $$,
  '22023', 'A tarefa concluída não tem executor, reabre-a',
  'Confirmar uma tarefa sem executor dá erro claro');
reset role;
select set_config('request.jwt.claims', '', true);

-- ===== Permissões e search_path das funções alteradas na 0022 =====
select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('handle_user_deleted', 'validate_task')
              and p.prosecdef
              and coalesce(p.proconfig, '{}') @> array['search_path=public, pg_temp']
              and not has_function_privilege('authenticated', p.oid, 'execute')
              and not has_function_privilege('anon', p.oid, 'execute')
              and not has_function_privilege('public', p.oid, 'execute')),
  2, 'handle_user_deleted e validate_task são SECURITY DEFINER com search_path=public e sem EXECUTE para public, anon e authenticated');

select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('space_dashboard', 'verify_task')
              and p.prosecdef
              and coalesce(p.proconfig, '{}') @> array['search_path=public, pg_temp']
              and has_function_privilege('authenticated', p.oid, 'execute')
              and not has_function_privilege('anon', p.oid, 'execute')
              and not has_function_privilege('public', p.oid, 'execute')),
  2, 'space_dashboard e verify_task são SECURITY DEFINER com search_path=public e executáveis só por authenticated');

select * from finish();
rollback;
