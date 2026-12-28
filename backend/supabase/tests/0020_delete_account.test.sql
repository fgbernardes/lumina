-- 0020: apagar a conta (R-01 f, parte 2: decisão 8, decisão 29 com pendente 30, Q2)
-- Apagar a conta remove os dados pessoais (perfil, pontos, membros), mantém
-- despesas e acertos marcados como «Membro removido» no space_dashboard com
-- saldos a fechar a zero, e passa a posse do espaço automaticamente ao primeiro
-- membro adicionado pelo owner (ou seguinte, ou mais antigo; sem mais ninguém,
-- o espaço é apagado). Q2: o bypass do guard_owner funciona dentro de funções
-- SECURITY DEFINER com auth.uid() não nulo e recusa forja por authenticated.
begin;
create extension if not exists pgtap with schema extensions;
select plan(15);

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- 1. Permissões das funções novas e do trigger
select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = 'handle_user_deleted'
              and p.prosecdef
              and coalesce(p.proconfig, '{}') @> array['search_path=public, pg_temp']
              and not has_function_privilege('authenticated', p.oid, 'execute')
              and not has_function_privilege('anon', p.oid, 'execute')
              and not has_function_privilege('public', p.oid, 'execute')),
  1, 'handle_user_deleted é SECURITY DEFINER com search_path=public e sem EXECUTE para public, anon e authenticated');

select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = 'delete_my_account'
              and p.prosecdef
              and coalesce(p.proconfig, '{}') @> array['search_path=public, pg_temp']
              and has_function_privilege('authenticated', p.oid, 'execute')
              and not has_function_privilege('anon', p.oid, 'execute')
              and not has_function_privilege('public', p.oid, 'execute')),
  1, 'delete_my_account é SECURITY DEFINER com search_path=public e executável só por authenticated');

-- Utilizadores de teste
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000020a1', 'a20@test.pt', '{"display_name":"Ana"}'),
  ('00000000-0000-0000-0000-0000000020b2', 'b20@test.pt', '{"display_name":"Bruno"}'),
  ('00000000-0000-0000-0000-0000000020c3', 'c20@test.pt', '{"display_name":"Carla"}'),
  ('00000000-0000-0000-0000-0000000020d4', 'd20@test.pt', '{"display_name":"Diogo"}'),
  ('00000000-0000-0000-0000-0000000020e5', 'e20@test.pt', '{"display_name":"Eva"}');

-- ===== Cenário 1: owner A convida B (1º) e C (2º); também cria tarefa, convite, pontos, despesa, acerto e regra fixa =====
select pg_temp.login('00000000-0000-0000-0000-0000000020a1');
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-0000000020f1', 'Casa 1', '00000000-0000-0000-0000-0000000020a1');
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into public.space_invites (space_id, token, role, relationship, invited_by) values
  ('00000000-0000-0000-0000-0000000020f1', 'tok-20-b', 'member', 'tenant', '00000000-0000-0000-0000-0000000020a1'),
  ('00000000-0000-0000-0000-0000000020f1', 'tok-20-c', 'member', 'tenant', '00000000-0000-0000-0000-0000000020a1'),
  ('00000000-0000-0000-0000-0000000020f1', 'tok-20-pend', 'member', 'other', '00000000-0000-0000-0000-0000000020a1');
set local role authenticated;

select pg_temp.login('00000000-0000-0000-0000-0000000020b2');
select public.accept_invite('tok-20-b');
select pg_temp.login('00000000-0000-0000-0000-0000000020c3');
select public.accept_invite('tok-20-c');

reset role;
-- 3. accept_invite regista added_by com o invited_by do convite
select is((select added_by from public.space_members
            where space_id = '00000000-0000-0000-0000-0000000020f1'
              and user_id = '00000000-0000-0000-0000-0000000020b2'),
  '00000000-0000-0000-0000-0000000020a1'::uuid,
  'accept_invite regista added_by com o invited_by do convite');

-- Fixar ordem de entrada distinta (B entrou antes de C)
update public.space_members set joined_at = now() - interval '2 days'
 where space_id = '00000000-0000-0000-0000-0000000020f1' and user_id = '00000000-0000-0000-0000-0000000020b2';
update public.space_members set joined_at = now() - interval '1 day'
 where space_id = '00000000-0000-0000-0000-0000000020f1' and user_id = '00000000-0000-0000-0000-0000000020c3';

-- Q2: utilizador autenticado NÃO pode forjar lumina.owner_handover com set_config
select pg_temp.login('00000000-0000-0000-0000-0000000020a1');
select set_config('lumina.owner_handover', 'on', true);
select throws_ok($$update public.space_members set relationship = 'tenant'
  where space_id = '00000000-0000-0000-0000-0000000020f1'
    and user_id = '00000000-0000-0000-0000-0000000020a1'$$,
  '42501', null, 'Q2 utilizador autenticado não contorna guard_owner com set_config');
select set_config('lumina.owner_handover', '', true);

-- Dados ligados a A em Casa 1: tarefa, pontos, despesa, acerto, regra fixa da Luma
insert into public.tasks (space_id, title, created_by)
  values ('00000000-0000-0000-0000-0000000020f1', 'Limpar sala', '00000000-0000-0000-0000-0000000020a1');
select public.adjust_points('00000000-0000-0000-0000-0000000020f1', '00000000-0000-0000-0000-0000000020a1', 15, 'teste');
select public.create_expense('00000000-0000-0000-0000-0000000020f1', 'Luz', 2000,
  '00000000-0000-0000-0000-0000000020a1', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-0000000020a1"},{"user_id":"00000000-0000-0000-0000-0000000020b2"}]');
insert into public.settlements (space_id, from_user, to_user, amount_cents, created_by)
  values ('00000000-0000-0000-0000-0000000020f1', '00000000-0000-0000-0000-0000000020b2', '00000000-0000-0000-0000-0000000020a1', 400, '00000000-0000-0000-0000-0000000020a1');
insert into public.task_rules (space_id, title, recurrence, mode, fixed_user_id, conceived_by)
  values ('00000000-0000-0000-0000-0000000020f1', 'Lixo', 'daily', 'fixed',
          '00000000-0000-0000-0000-0000000020a1', '00000000-0000-0000-0000-0000000020a1');

-- A apaga a própria conta com sessão authenticated (testa Q2 + FKs + decisão 8 + decisão 29)
select lives_ok($$select public.delete_my_account()$$,
  'Q2 delete_my_account funciona com sessão authenticated (auth.uid não nulo)');

reset role;
-- 6. Dados pessoais de A removidos (perfil, pontos, membro, auth.users)
select is(
    (select count(*)::int from auth.users where id = '00000000-0000-0000-0000-0000000020a1')
  + (select count(*)::int from public.profiles where id = '00000000-0000-0000-0000-0000000020a1')
  + (select count(*)::int from public.points_events where user_id = '00000000-0000-0000-0000-0000000020a1')
  + (select count(*)::int from public.space_members where user_id = '00000000-0000-0000-0000-0000000020a1'),
  0, 'Apagar a conta remove perfil, pontos e linha de membro');

-- 7. Depois de o owner apagar a conta, o espaço continua a ter um owner e é o 1º que ele adicionou (B)
select is((select user_id from public.space_members
            where space_id = '00000000-0000-0000-0000-0000000020f1' and relationship = 'owner'),
  '00000000-0000-0000-0000-0000000020b2'::uuid,
  'Conta do owner apagada passa a posse ao primeiro que ele adicionou');

-- 8. Quem recebe a posse fica admin
select is((select role from public.space_members
            where space_id = '00000000-0000-0000-0000-0000000020f1'
              and user_id = '00000000-0000-0000-0000-0000000020b2'),
  'admin'::space_role, 'Quem recebe a posse fica admin');

-- 9. Despesas e acertos ficam com «Membro removido» no space_dashboard e os saldos fecham a zero
select pg_temp.login('00000000-0000-0000-0000-0000000020b2');
create temp table d20(j jsonb);
grant all on d20 to public;
insert into pg_temp.d20 select public.space_dashboard('00000000-0000-0000-0000-0000000020f1');
select is((select b->>'display_name' from pg_temp.d20, jsonb_array_elements(j->'balances') b
            where b->>'user_id' = '00000000-0000-0000-0000-0000000020a1'),
  'Membro removido', 'Despesas e acertos mostram Membro removido no space_dashboard');
select is((select sum((b->>'balance_cents')::bigint)::bigint from pg_temp.d20, jsonb_array_elements(j->'balances') b),
  0::bigint, 'Saldos continuam a fechar a zero depois de apagar a conta');

reset role;
-- 11. Regra fixa da Luma ficou desativada (não falhou o check) e tarefa continuou no espaço
select ok(
  exists (select 1 from public.task_rules
           where space_id = '00000000-0000-0000-0000-0000000020f1' and title = 'Lixo'
             and not active and fixed_user_id is null)
  and exists (select 1 from public.tasks
               where space_id = '00000000-0000-0000-0000-0000000020f1' and title = 'Limpar sala'
                 and created_by is null),
  'Apagar a conta com tarefas, convites e regra fixa da Luma passa sem erro de FK');

-- ===== Cenário 2: 1º adicionado pelo owner já saiu -> passa ao 2º adicionado pelo owner =====
-- Em Casa 2: B é owner; B adiciona C (1º) e D (2º); C sai; B apaga a conta -> passa a D
select pg_temp.login('00000000-0000-0000-0000-0000000020b2');
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-0000000020f2', 'Casa 2', '00000000-0000-0000-0000-0000000020b2');
reset role;
insert into public.space_invites (space_id, token, role, relationship, invited_by) values
  ('00000000-0000-0000-0000-0000000020f2', 'tok-20-2c', 'member', 'tenant', '00000000-0000-0000-0000-0000000020b2'),
  ('00000000-0000-0000-0000-0000000020f2', 'tok-20-2d', 'member', 'tenant', '00000000-0000-0000-0000-0000000020b2');
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-0000000020c3');
select public.accept_invite('tok-20-2c');
select pg_temp.login('00000000-0000-0000-0000-0000000020d4');
select public.accept_invite('tok-20-2d');

reset role;
-- E entrou sem ser adicionado por B (ex.: membro antigo, mais antigo que D)
insert into public.space_members (space_id, user_id, role, relationship, joined_at)
  values ('00000000-0000-0000-0000-0000000020f2', '00000000-0000-0000-0000-0000000020e5', 'member', 'other', now() - interval '10 days');
update public.space_members set joined_at = now() - interval '3 days'
 where space_id = '00000000-0000-0000-0000-0000000020f2' and user_id = '00000000-0000-0000-0000-0000000020c3';
update public.space_members set joined_at = now() - interval '1 day'
 where space_id = '00000000-0000-0000-0000-0000000020f2' and user_id = '00000000-0000-0000-0000-0000000020d4';
-- C sai de Casa 2
delete from public.space_members
 where space_id = '00000000-0000-0000-0000-0000000020f2' and user_id = '00000000-0000-0000-0000-0000000020c3';

-- ===== Cenário 3: sem ninguém adicionado pelo owner -> passa ao membro mais antigo =====
-- Em Casa 3: B é owner; D (mais antigo) e E (mais recente) têm added_by = null
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-0000000020f3', 'Casa 3', '00000000-0000-0000-0000-0000000020b2');
insert into public.space_members (space_id, user_id, role, relationship, joined_at) values
  ('00000000-0000-0000-0000-0000000020f3', '00000000-0000-0000-0000-0000000020d4', 'member', 'tenant', now() - interval '5 days'),
  ('00000000-0000-0000-0000-0000000020f3', '00000000-0000-0000-0000-0000000020e5', 'admin',  'other',  now() - interval '1 day');

-- ===== Cenário 4: sem mais ninguém -> o espaço é apagado com a conta =====
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-0000000020f4', 'Casa Só B', '00000000-0000-0000-0000-0000000020b2');

-- B apaga a conta (dispara cenários 2, 3 e 4 ao mesmo tempo!)
select pg_temp.login('00000000-0000-0000-0000-0000000020b2');
select public.delete_my_account();
reset role;

-- 12. Se o 1º adicionado já saiu, passa ao 2º (D em Casa 2, mesmo E sendo mais antigo)
select is((select user_id from public.space_members
            where space_id = '00000000-0000-0000-0000-0000000020f2' and relationship = 'owner'),
  '00000000-0000-0000-0000-0000000020d4'::uuid,
  'Se esse já saiu, passa ao segundo');

-- 13. Sem ninguém adicionado pelo owner, passa ao membro mais antigo (D em Casa 3) e fica admin
select ok(exists (select 1 from public.space_members
                   where space_id = '00000000-0000-0000-0000-0000000020f3'
                     and user_id = '00000000-0000-0000-0000-0000000020d4'
                     and relationship = 'owner' and role = 'admin'),
  'Sem ninguém adicionado pelo owner, passa ao membro mais antigo');

-- 14. Sem mais ninguém, o espaço é apagado (Casa 4)
select is((select count(*)::int from public.spaces where id = '00000000-0000-0000-0000-0000000020f4'),
  0, 'Sem mais ninguém, o espaço é apagado');

-- 15. Casa 1 também manteve um owner (C, único que restou depois de B apagar a conta)
select is((select user_id from public.space_members
            where space_id = '00000000-0000-0000-0000-0000000020f1' and relationship = 'owner'),
  '00000000-0000-0000-0000-0000000020c3'::uuid,
  'Depois de o owner apagar a conta, o espaço continua a ter um owner');

select * from finish();
rollback;
