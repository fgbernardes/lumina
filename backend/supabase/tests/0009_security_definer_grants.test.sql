begin;
create extension if not exists pgtap with schema extensions;
select plan(12);

-- Nenhuma função SECURITY DEFINER em public executável por anon
select is((select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef
              and has_function_privilege('anon', p.oid, 'execute'))::int,
  0, 'anon não executa nenhuma função SECURITY DEFINER');
-- Nenhuma trigger SECURITY DEFINER executável por authenticated
select is((select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef and p.prorettype = 'trigger'::regtype
              and has_function_privilege('authenticated', p.oid, 'execute'))::int,
  0, 'authenticated não executa funções de trigger');
-- search_path fixo em todas as SECURITY DEFINER
select is((select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef
              and not coalesce(p.proconfig, '{}') @> array['search_path=public, pg_temp'])::int,
  0, 'Todas as SECURITY DEFINER têm search_path=public, pg_temp');
select ok(coalesce((select proconfig from pg_proc where oid = 'public.admin_visibility()'::regprocedure), '{}')
  @> array['search_path=public, pg_temp'], 'admin_visibility tem search_path fixo');
select ok(coalesce((select proconfig from pg_proc where oid = 'public.ensure_admin_left()'::regprocedure), '{}')
  @> array['search_path=public, pg_temp'], 'ensure_admin_left tem search_path fixo');
select ok(coalesce((select proconfig from pg_proc where oid = 'public.protect_task_points()'::regprocedure), '{}')
  @> array['search_path=public, pg_temp'], 'protect_task_points tem search_path fixo');

-- Amostra explícita
select ok(not has_function_privilege('anon', 'public.adjust_points(uuid,uuid,integer,text)', 'execute'),
  'anon não executa adjust_points');
select ok(not has_function_privilege('anon', 'public.create_expense(uuid,text,bigint,uuid,split_method,jsonb,date,uuid,uuid)', 'execute'),
  'anon não executa create_expense');
select ok(not has_function_privilege('anon', 'public.verify_task(uuid)', 'execute'),
  'anon não executa verify_task');
select ok(has_function_privilege('authenticated', 'public.verify_task(uuid)', 'execute')
  and has_function_privilege('authenticated', 'public.space_dashboard(uuid)', 'execute')
  and has_function_privilege('authenticated', 'public.luma_propose(uuid,date,date)', 'execute'),
  'authenticated continua a executar as RPCs da API');

-- Smoke: utilizador com sessão cria espaço e lê o painel (triggers continuam a disparar)
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000009a1', 'dina@test.pt', '{"display_name":"Dina"}');
create temp table s9(id uuid);
grant all on s9 to public;
select set_config('role', 'authenticated', true),
       set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000009a1', 'role', 'authenticated')::text, true);
select lives_ok($$ insert into pg_temp.s9 select create_space('Casa da Dina', 'house') $$,
  'authenticated cria espaço com triggers a funcionar');
select ok((select space_dashboard(id) from pg_temp.s9) ? 'ranking',
  'authenticated lê o space_dashboard');

select * from finish();
rollback;
