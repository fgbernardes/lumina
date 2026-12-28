-- 0023: auditoria e endurecimento das funções SECURITY DEFINER (Fase 2)
-- SD-1: create_expense valida pertença de p_shopping_item e p_task ao espaço e pesos > 0 em shares.
-- SD-2: accept_invite exige auth.uid() (28000) antes de ler space_invites e não consome convite se quem chama já for membro.
-- SD-3: set_my_ranking exige auth.uid() (28000) e p_show não nulo (22023).
begin;
create extension if not exists pgtap with schema extensions;
select plan(17);

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

create or replace function pg_temp.login_without_sub() returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('role', 'authenticated')::text, true);
$$;

-- ===== 1. Privilégios e search_path globais =====
select is((select count(*)::int from pg_proc p
            join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prosecdef
             and (has_function_privilege('public', p.oid, 'execute')
                  or has_function_privilege('anon', p.oid, 'execute'))),
  0, 'Nenhuma função SECURITY DEFINER em public é executável por public ou anon');

select is((select count(*)::int from pg_proc p
            join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prosecdef
             and not (coalesce(p.proconfig, '{}') @> array['search_path=public, pg_temp'])),
  0, 'Todas as funções SECURITY DEFINER em public têm search_path=public fixo');

select is((select count(*)::int from pg_proc p
            join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prosecdef
             and p.prorettype = 'trigger'::regtype
             and has_function_privilege('authenticated', p.oid, 'execute')),
  0, 'Nenhuma função trigger SECURITY DEFINER em public é executável por authenticated');

select is((select count(*)::int from pg_proc p
            join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prosecdef
             and has_function_privilege('authenticated', p.oid, 'execute')),
  28, 'Exatamente as 28 funções SECURITY DEFINER de API/RLS são executáveis por authenticated');

-- ===== Dados de teste =====
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000023a1', 'a23@test.pt', '{"display_name":"Ana"}'),
  ('00000000-0000-0000-0000-0000000023b2', 'b23@test.pt', '{"display_name":"Bruno"}'),
  ('00000000-0000-0000-0000-0000000023c3', 'c23@test.pt', '{"display_name":"Carla"}');

-- Espaço A (Ana é owner, Bruno é membro) e Espaço B (Carla é owner)
insert into public.spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-000000002311', 'Espaço A', '00000000-0000-0000-0000-0000000023a1'),
  ('00000000-0000-0000-0000-000000002312', 'Espaço B', '00000000-0000-0000-0000-0000000023c3');

insert into public.space_members (space_id, user_id, role, relationship, added_by) values
  ('00000000-0000-0000-0000-000000002311', '00000000-0000-0000-0000-0000000023b2', 'member', 'tenant', '00000000-0000-0000-0000-0000000023a1');

-- Item de compras e tarefa no Espaço A e no Espaço B
insert into public.tasks (id, space_id, title, created_by) values
  ('00000000-0000-0000-0000-000000002351', '00000000-0000-0000-0000-000000002311', 'Tarefa A', '00000000-0000-0000-0000-0000000023a1'),
  ('00000000-0000-0000-0000-000000002352', '00000000-0000-0000-0000-000000002312', 'Tarefa B', '00000000-0000-0000-0000-0000000023c3');

insert into public.shopping_items (id, space_id, name, added_by) values
  ('00000000-0000-0000-0000-000000002361', '00000000-0000-0000-0000-000000002311', 'Detergente A', '00000000-0000-0000-0000-0000000023a1'),
  ('00000000-0000-0000-0000-000000002362', '00000000-0000-0000-0000-000000002312', 'Detergente B', '00000000-0000-0000-0000-0000000023c3');

-- Convite pendente no Espaço A
insert into public.space_invites (id, space_id, token, role, relationship, invited_by) values
  ('00000000-0000-0000-0000-000000002371', '00000000-0000-0000-0000-000000002311', 'tok-23-valid', 'member', 'tenant', '00000000-0000-0000-0000-0000000023a1');

-- ===== 2. SD-1: create_expense isolamento entre espaços e pesos =====
select pg_temp.login('00000000-0000-0000-0000-0000000023a1');

select throws_ok(
  $$ select public.create_expense(
       '00000000-0000-0000-0000-000000002311', 'Cross item', 1000,
       '00000000-0000-0000-0000-0000000023a1', 'equal',
       '[{"user_id":"00000000-0000-0000-0000-0000000023a1"},{"user_id":"00000000-0000-0000-0000-0000000023b2"}]'::jsonb,
       current_date, '00000000-0000-0000-0000-000000002362', null) $$,
  '22023', 'Item de compras inválido para este espaço',
  'create_expense rejeita p_shopping_item de outro espaço');

select throws_ok(
  $$ select public.create_expense(
       '00000000-0000-0000-0000-000000002311', 'Cross task', 1000,
       '00000000-0000-0000-0000-0000000023a1', 'equal',
       '[{"user_id":"00000000-0000-0000-0000-0000000023a1"},{"user_id":"00000000-0000-0000-0000-0000000023b2"}]'::jsonb,
       current_date, null, '00000000-0000-0000-0000-000000002352') $$,
  '22023', 'Tarefa inválida para este espaço',
  'create_expense rejeita p_task de outro espaço');

select lives_ok(
  $$ select public.create_expense(
       '00000000-0000-0000-0000-000000002311', 'Despesa válida', 1000,
       '00000000-0000-0000-0000-0000000023a1', 'equal',
       '[{"user_id":"00000000-0000-0000-0000-0000000023a1"},{"user_id":"00000000-0000-0000-0000-0000000023b2"}]'::jsonb,
       current_date, '00000000-0000-0000-0000-000000002361', '00000000-0000-0000-0000-000000002351') $$,
  'create_expense aceita p_shopping_item e p_task do próprio espaço');

select throws_ok(
  $$ select public.create_expense(
       '00000000-0000-0000-0000-000000002311', 'Peso zero', 1000,
       '00000000-0000-0000-0000-0000000023a1', 'shares',
       '[{"user_id":"00000000-0000-0000-0000-0000000023a1","weight":0},{"user_id":"00000000-0000-0000-0000-0000000023b2","weight":0}]'::jsonb) $$,
  '22023', 'Os pesos têm de ser maiores do que zero',
  'create_expense em shares rejeita peso <= 0 com 22023 em vez de divisão por zero');

-- ===== 3. SD-2: accept_invite guarda auth.uid() e preservação do convite =====
select pg_temp.login_without_sub();

select throws_ok(
  $$ select public.accept_invite('tok-23-valid') $$,
  '28000', 'Sessão necessária',
  'accept_invite sem auth.uid() falha com 28000 mesmo com token válido');

select throws_ok(
  $$ select public.accept_invite('tok-23-inexistente') $$,
  '28000', 'Sessão necessária',
  'accept_invite sem auth.uid() falha com 28000 também com token inválido (sem oráculo)');

-- Bruno já é membro do Espaço A: chamar accept_invite não deve queimar o convite
select pg_temp.login('00000000-0000-0000-0000-0000000023b2');
select is(public.accept_invite('tok-23-valid'),
  '00000000-0000-0000-0000-000000002311'::uuid,
  'accept_invite devolve o espaço de forma idempotente quando quem chama já é membro');

reset role;
select set_config('request.jwt.claims', '', true);
select is((select accepted_at is null from public.space_invites
            where id = '00000000-0000-0000-0000-000000002371'),
  true, 'accept_invite chamado por quem já é membro não consome o convite');

-- Carla (ainda não é membro do Espaço A) consegue aceitar o convite
select pg_temp.login('00000000-0000-0000-0000-0000000023c3');
select lives_ok($$ select public.accept_invite('tok-23-valid') $$,
  'Convidado legítimo aceita o convite preservado');

-- ===== 4. SD-3: set_my_ranking guarda auth.uid() e p_show =====
select pg_temp.login_without_sub();
select throws_ok(
  $$ select public.set_my_ranking('00000000-0000-0000-0000-000000002311', true) $$,
  '28000', 'Sessão necessária',
  'set_my_ranking sem auth.uid() falha com 28000');

select pg_temp.login('00000000-0000-0000-0000-0000000023b2');
select throws_ok(
  $$ select public.set_my_ranking('00000000-0000-0000-0000-000000002311', null) $$,
  '22023', 'Valor inválido para show_in_ranking',
  'set_my_ranking com p_show nulo falha com 22023');

select lives_ok(
  $$ select public.set_my_ranking('00000000-0000-0000-0000-000000002311', true) $$,
  'set_my_ranking autorizado atualiza show_in_ranking do próprio membro');

select throws_ok(
  $$ select public.set_my_ranking('00000000-0000-0000-0000-000000002312', true) $$,
  'P0001', 'Não és membro deste espaço',
  'set_my_ranking rejeita não-membro');

select * from finish();
rollback;
