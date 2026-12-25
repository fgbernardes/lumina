-- 0019: apagar o espaço (R-01 f, A1 da auditoria de 10/12, decisões 18, 23 e 29;
-- Q1, Q3, Q4 e W4 das revisões do Claude de 20/12). Só o owner apaga o espaço,
-- a linha do owner fica sempre admin e owner, e o owner não sai sem passar a posse.
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'a@test.pt'), ('00000000-0000-0000-0000-0000000000b1', 'b@test.pt'), ('00000000-0000-0000-0000-0000000000c1', 'c@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('guard_owner', 'ensure_admin_left')
              and not has_function_privilege('authenticated', p.oid, 'execute')
              and not has_function_privilege('anon', p.oid, 'execute')
              and not has_function_privilege('public', p.oid, 'execute')),
  2, 'guard_owner e ensure_admin_left não são executáveis por public, anon nem authenticated');

-- S1: A owner, B admin convidado, C membro, com tarefa, compra, despesa e acerto
insert into public.spaces (id, name, created_by) values ('00000000-0000-0000-0000-0000000005f1', 'Casa', '00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000005f2', 'Garagem', '00000000-0000-0000-0000-0000000000a1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-0000000005f1', '00000000-0000-0000-0000-0000000000b1', 'admin', 'other'), ('00000000-0000-0000-0000-0000000005f1', '00000000-0000-0000-0000-0000000000c1', 'member', 'tenant'),
  ('00000000-0000-0000-0000-0000000005f2', '00000000-0000-0000-0000-0000000000b1', 'admin', 'other');
insert into public.tasks (space_id, title, created_by) values ('00000000-0000-0000-0000-0000000005f1', 'Lavar a loiça', '00000000-0000-0000-0000-0000000000a1');
insert into public.shopping_items (space_id, name, added_by) values ('00000000-0000-0000-0000-0000000005f1', 'Leite', '00000000-0000-0000-0000-0000000000c1');
insert into public.expenses (space_id, title, amount_cents, paid_by, created_by)
  values ('00000000-0000-0000-0000-0000000005f1', 'Renda', 1000, '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a1');
insert into public.settlements (space_id, from_user, to_user, amount_cents, created_by)
  values ('00000000-0000-0000-0000-0000000005f1', '00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a1', 500, '00000000-0000-0000-0000-0000000000a1');

-- F3 (revisão do Claude de 24/12/2026 v2): dados em todas as tabelas com space_id
insert into public.space_invites (id, space_id, token, role, invited_by) values
  ('00000000-0000-0000-0000-0000000019a1', '00000000-0000-0000-0000-0000000005f1', 'tok-19-a', 'member', '00000000-0000-0000-0000-0000000000a1');
insert into public.floorplan_templates (id, space_id, name_key, space_kind) values
  ('00000000-0000-0000-0000-0000000019a2', '00000000-0000-0000-0000-0000000005f1', 'template.proprio', 'house');
insert into public.floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values
  ('00000000-0000-0000-0000-0000000019a2', 'zone.kitchen', 'kitchen', 0, 0, 4, 4);
insert into public.floorplans (id, space_id, grid_cols, grid_rows) values
  ('00000000-0000-0000-0000-0000000019a3', '00000000-0000-0000-0000-0000000005f1', 12, 12);
insert into public.zones (id, floorplan_id, space_id, name, x, y, width, height) values
  ('00000000-0000-0000-0000-0000000019a4', '00000000-0000-0000-0000-0000000019a3', '00000000-0000-0000-0000-0000000005f1', 'Cozinha', 0, 0, 4, 4);
insert into public.task_supplies (id, task_id, space_id, name, is_missing)
  select '00000000-0000-0000-0000-0000000019a5', id, space_id, 'Detergente', false
    from public.tasks where space_id = '00000000-0000-0000-0000-0000000005f1';
insert into public.points_events (space_id, user_id, reason, points, created_by) values
  ('00000000-0000-0000-0000-0000000005f1', '00000000-0000-0000-0000-0000000000c1', 'manual_adjust', 5, '00000000-0000-0000-0000-0000000000a1');
insert into public.expense_shares (expense_id, space_id, user_id, amount_cents)
  select id, space_id, '00000000-0000-0000-0000-0000000000c1', 500
    from public.expenses where space_id = '00000000-0000-0000-0000-0000000005f1';
insert into public.task_rules (id, space_id, title, recurrence, mode, points, conceived_by) values
  ('00000000-0000-0000-0000-0000000019a6', '00000000-0000-0000-0000-0000000005f1', 'Levar lixo', 'daily', 'rotation', 5, '00000000-0000-0000-0000-0000000000a1');
insert into public.task_rule_members (rule_id, user_id, position) values
  ('00000000-0000-0000-0000-0000000019a6', '00000000-0000-0000-0000-0000000000c1', 0);
insert into public.luma_proposals (id, space_id, period_start, period_end, status) values
  ('00000000-0000-0000-0000-0000000019a7', '00000000-0000-0000-0000-0000000005f1', current_date, current_date + 2, 'pending');
insert into public.luma_proposal_items (proposal_id, rule_id, assignee_id, due_at) values
  ('00000000-0000-0000-0000-0000000019a7', '00000000-0000-0000-0000-0000000019a6', '00000000-0000-0000-0000-0000000000c1', now() + interval '1 day');

select pg_temp.login('00000000-0000-0000-0000-0000000000b1');
select lives_ok($$delete from public.spaces where id = '00000000-0000-0000-0000-0000000005f1'$$,
  'Admin convidado a apagar o espaço não dá erro (a RLS apaga 0 linhas)');
reset role;
select is((select count(*)::int from public.spaces where id = '00000000-0000-0000-0000-0000000005f1'), 1, 'Admin convidado não apaga o espaço');

select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select lives_ok($$delete from public.spaces where id = '00000000-0000-0000-0000-0000000005f1'$$, 'Membro comum a apagar o espaço não dá erro');
reset role;
select is((select count(*)::int from public.spaces where id = '00000000-0000-0000-0000-0000000005f1'), 1, 'Membro comum não apaga o espaço');

select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select lives_ok($$delete from public.spaces where id = '00000000-0000-0000-0000-0000000005f1'$$, 'Só o owner apaga o espaço');
reset role;
select is((select count(*)::int from public.spaces where id = '00000000-0000-0000-0000-0000000005f1')
        + (select count(*)::int from public.space_members where space_id = '00000000-0000-0000-0000-0000000005f1')
        + (select count(*)::int from public.tasks where space_id = '00000000-0000-0000-0000-0000000005f1')
        + (select count(*)::int from public.expenses where space_id = '00000000-0000-0000-0000-0000000005f1'),
  0, 'Apagar o espaço leva membros, tarefas e despesas');

-- As 14 tabelas base com space_id (a revisão falava em 12; há 14: space_members,
-- space_invites, floorplan_templates, floorplans, zones, tasks, task_supplies,
-- shopping_items, points_events, expenses, expense_shares, settlements,
-- task_rules e luma_proposals) e as 3 tabelas filhas sem space_id
-- (floorplan_template_zones, task_rule_members e luma_proposal_items).
-- As vistas expense_balances e points_balance também têm space_id, mas saem
-- das tabelas base.
select is(
  (select count(*)::int from public.space_members where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.space_invites where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.floorplan_templates where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.floorplans where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.zones where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.tasks where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.task_supplies where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.shopping_items where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.points_events where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.expenses where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.expense_shares where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.settlements where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.task_rules where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.luma_proposals where space_id = '00000000-0000-0000-0000-0000000005f1')
  + (select count(*)::int from public.floorplan_template_zones where template_id = '00000000-0000-0000-0000-0000000019a2')
  + (select count(*)::int from public.task_rule_members where rule_id = '00000000-0000-0000-0000-0000000019a6')
  + (select count(*)::int from public.luma_proposal_items where proposal_id = '00000000-0000-0000-0000-0000000019a7'),
  0, 'Apagar o espaço não deixa linhas em nenhuma das 14 tabelas');

-- S2: a linha do owner (Q1 e W4) e sair sem passar a posse (decisão 29)
select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select throws_ok($$update public.space_members set role = 'member'
  where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000a1'$$, '42501', null, 'O owner continua admin');
select throws_ok($$update public.space_members set relationship = 'tenant'
  where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000a1'$$, '42501', null, 'O owner não larga a posse sem a passar');
select throws_ok($$delete from public.space_members
  where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000a1'$$, '42501', null, 'O owner não sai sem passar a posse');
select throws_ok($$update public.space_members set relationship = 'owner'
  where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000b1'$$, '42501', null, 'O owner não promove outra pessoa a owner');

select pg_temp.login('00000000-0000-0000-0000-0000000000b1');
select lives_ok($$delete from public.space_members
  where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000b1'$$, 'Um admin que não é owner continua a poder sair');

reset role;
select is((select count(*)::int from public.space_members
            where space_id = '00000000-0000-0000-0000-0000000005f2' and user_id = '00000000-0000-0000-0000-0000000000a1' and role = 'admin' and relationship = 'owner'),
  1, 'A linha do owner fica admin e owner');

select * from finish();
rollback;
