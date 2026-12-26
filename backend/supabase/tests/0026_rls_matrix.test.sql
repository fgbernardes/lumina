-- 0026: R-02 matriz de testes de RLS e endurecimento de privilégios
-- Cobre anon, não membro, membro comum, admin, owner e ex-membro nas tabelas
-- com escrita direta (tasks, shopping_items, task_supplies, zones, floorplans,
-- space_members, space_invites, expenses, settlements, task_rules,
-- task_rule_members e profiles), bem como tabelas só por RPC.
begin;
create extension if not exists pgtap with schema extensions;
select plan(86);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000026a1', 'a26@test.pt'),
  ('00000000-0000-0000-0000-0000000026e1', 'e26@test.pt'),
  ('00000000-0000-0000-0000-0000000026b1', 'b26@test.pt'),
  ('00000000-0000-0000-0000-0000000026d1', 'd26@test.pt'),
  ('00000000-0000-0000-0000-0000000026f1', 'x26@test.pt');

insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-0000000026a1', 'Alice'),
  ('00000000-0000-0000-0000-0000000026e1', 'Eva'),
  ('00000000-0000-0000-0000-0000000026b1', 'Bruno'),
  ('00000000-0000-0000-0000-0000000026d1', 'Diogo'),
  ('00000000-0000-0000-0000-0000000026f1', 'Xavier')
on conflict (id) do update set display_name = excluded.display_name;

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

create or replace function pg_temp.login_anon() returns void language sql as $$
  select set_config('role', 'anon', true),
         set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);
$$;

-- Quantas linhas um comando altera com o papel atual (o RLS esconde sem dar erro).
create or replace function pg_temp.linhas(p_sql text) returns int language plpgsql as $$
declare v int;
begin
  execute p_sql;
  get diagnostics v = row_count;
  return v;
end $$;

-- UPDATE direto por tabela. Os mesmos comandos correm como não membro, ex-membro
-- e admin: se o admin não alterasse 1 linha, os 0 dos outros não provavam nada.
create temp table updates_diretos (tabela text, comando text) on commit drop;
insert into updates_diretos values
  ('tasks', $$update public.tasks set title = 'Mexida' where id = '00000000-0000-0000-0000-000000002621'$$),
  ('shopping_items', $$update public.shopping_items set name = 'Mexido' where id = '00000000-0000-0000-0000-000000002624'$$),
  ('task_supplies', $$update public.task_supplies set name = 'Mexido' where id = '00000000-0000-0000-0000-000000002623'$$),
  ('zones', $$update public.zones set name = 'Mexida' where id = '00000000-0000-0000-0000-000000002611'$$),
  ('floorplans', $$update public.floorplans set grid_cols = 14 where id = '00000000-0000-0000-0000-000000002612'$$),
  ('space_members', $$update public.space_members set can_see_expenses = true where space_id = '00000000-0000-0000-0000-000000002601' and user_id = '00000000-0000-0000-0000-0000000026b1'$$),
  ('expenses', $$update public.expenses set title = 'Mexida' where space_id = '00000000-0000-0000-0000-000000002601'$$),
  ('task_rules', $$update public.task_rules set title = 'Mexida' where id = '00000000-0000-0000-0000-000000002626'$$),
  ('task_rule_members', $$update public.task_rule_members set position = 3 where rule_id = '00000000-0000-0000-0000-000000002626'$$);
grant select on updates_diretos to authenticated;

-- =========================================================================
-- 1. Endurecimento de privilégios: anon sem acesso e tabelas RPC sem escrita direta
-- =========================================================================
select is(
  (select count(*)::int
     from information_schema.role_table_grants
    where table_schema = 'public'
      and grantee = 'anon'
      and table_name in (
        'spaces', 'space_members', 'space_invites', 'profiles',
        'zones', 'floorplans', 'floorplan_templates', 'floorplan_template_zones',
        'tasks', 'task_supplies', 'shopping_items', 'points_events',
        'expenses', 'expense_shares', 'settlements',
        'task_rules', 'task_rule_members', 'luma_proposals', 'luma_proposal_items',
        'expense_balances', 'points_balance'
      )),
  0,
  'anon não tem privilégios em nenhuma tabela ou vista da aplicação'
);

select is(
  (select count(*)::int
     from information_schema.role_table_grants
    where table_schema = 'public'
      and grantee = 'authenticated'
      and table_name in ('points_events', 'expense_shares', 'luma_proposals', 'luma_proposal_items')
      and privilege_type in ('INSERT', 'UPDATE', 'DELETE')),
  0,
  'authenticated não tem INSERT/UPDATE/DELETE direto em tabelas só por RPC'
);

select is(
  (select count(*)::int
     from information_schema.role_table_grants
    where table_schema = 'public'
      and grantee = 'authenticated'
      and table_name = 'expenses'
      and privilege_type = 'INSERT'),
  0,
  'authenticated não tem INSERT direto em expenses (só via create_expense)'
);

-- =========================================================================
-- Setup do Espaço 1: A (owner), E (admin), B (membro), X (ex-membro), D (não membro)
-- =========================================================================
insert into public.spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-000000002601', 'Casa Matriz', '00000000-0000-0000-0000-0000000026a1'),
  ('00000000-0000-0000-0000-000000002602', 'Espaço de D', '00000000-0000-0000-0000-0000000026d1'),
  ('00000000-0000-0000-0000-000000002603', 'Espaço Apagável', '00000000-0000-0000-0000-0000000026a1');

insert into public.space_members (space_id, user_id, role, relationship, can_see_expenses, can_see_others_tasks) values
  ('00000000-0000-0000-0000-000000002601', '00000000-0000-0000-0000-0000000026e1', 'admin', 'other', true, true),
  ('00000000-0000-0000-0000-000000002601', '00000000-0000-0000-0000-0000000026b1', 'member', 'other', false, true),
  ('00000000-0000-0000-0000-000000002601', '00000000-0000-0000-0000-0000000026f1', 'member', 'other', false, true),
  ('00000000-0000-0000-0000-000000002603', '00000000-0000-0000-0000-0000000026e1', 'admin', 'other', true, true);

insert into public.floorplans (id, space_id, grid_cols, grid_rows) values
  ('00000000-0000-0000-0000-000000002612', '00000000-0000-0000-0000-000000002601', 12, 12);
insert into public.zones (id, floorplan_id, space_id, name, x, y, width, height) values
  ('00000000-0000-0000-0000-000000002611', '00000000-0000-0000-0000-000000002612', '00000000-0000-0000-0000-000000002601', 'Cozinha', 0, 0, 4, 4);
insert into public.tasks (id, space_id, title, created_by, assignee_id, points) values
  ('00000000-0000-0000-0000-000000002621', '00000000-0000-0000-0000-000000002601', 'Tarefa de A', '00000000-0000-0000-0000-0000000026a1', '00000000-0000-0000-0000-0000000026a1', 10),
  ('00000000-0000-0000-0000-000000002622', '00000000-0000-0000-0000-000000002601', 'Tarefa de X', '00000000-0000-0000-0000-0000000026f1', '00000000-0000-0000-0000-0000000026f1', 0);
insert into public.task_supplies (id, task_id, space_id, name, is_missing) values
  ('00000000-0000-0000-0000-000000002623', '00000000-0000-0000-0000-000000002621', '00000000-0000-0000-0000-000000002601', 'Esfregão', false);
insert into public.shopping_items (id, space_id, name, added_by) values
  ('00000000-0000-0000-0000-000000002624', '00000000-0000-0000-0000-000000002601', 'Leite', '00000000-0000-0000-0000-0000000026a1');
insert into public.space_invites (id, space_id, token, role, invited_by) values
  ('00000000-0000-0000-0000-000000002625', '00000000-0000-0000-0000-000000002601', 'tok-matrix-1', 'member', '00000000-0000-0000-0000-0000000026a1');
insert into public.task_rules (id, space_id, title, recurrence, mode, points, conceived_by) values
  ('00000000-0000-0000-0000-000000002626', '00000000-0000-0000-0000-000000002601', 'Regra lixo', 'daily', 'rotation', 5, '00000000-0000-0000-0000-0000000026a1');
insert into public.task_rule_members (rule_id, user_id, position) values
  ('00000000-0000-0000-0000-000000002626', '00000000-0000-0000-0000-0000000026a1', 0);

select pg_temp.login('00000000-0000-0000-0000-0000000026a1');
select public.create_expense(
  '00000000-0000-0000-0000-000000002601', 'Luz Matriz', 2000,
  '00000000-0000-0000-0000-0000000026a1', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-0000000026a1"},{"user_id":"00000000-0000-0000-0000-0000000026b1"}]'::jsonb
);
insert into public.settlements (id, space_id, from_user, to_user, amount_cents, created_by) values
  ('00000000-0000-0000-0000-000000002627', '00000000-0000-0000-0000-000000002601', '00000000-0000-0000-0000-0000000026b1', '00000000-0000-0000-0000-0000000026a1', 500, '00000000-0000-0000-0000-0000000026a1');

-- X sai do Espaço 1 e passa a ex-membro
select pg_temp.login('00000000-0000-0000-0000-0000000026f1');
delete from public.space_members
 where space_id = '00000000-0000-0000-0000-000000002601'
   and user_id = '00000000-0000-0000-0000-0000000026f1';

-- =========================================================================
-- 2. anon recusado por privilégio (42501)
-- =========================================================================
select pg_temp.login_anon();
select throws_ok($$select * from public.spaces$$, '42501', null, 'anon não lê spaces');
select throws_ok($$select * from public.profiles$$, '42501', null, 'anon não lê profiles');
select throws_ok($$select * from public.tasks$$, '42501', null, 'anon não lê tasks');

-- =========================================================================
-- 3. Não membro (D): 0 linhas em SELECT/UPDATE/DELETE, 42501 em INSERT
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000026d1');

select is((select count(*)::int from public.tasks where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Não membro não lê tasks');
select throws_ok($$insert into public.tasks (space_id, title) values ('00000000-0000-0000-0000-000000002601', 'Intruso')$$, '42501', null, 'Não membro não insere tasks');
select is((select count(*)::int from public.shopping_items where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Não membro não lê shopping_items');
select throws_ok($$insert into public.shopping_items (space_id, name) values ('00000000-0000-0000-0000-000000002601', 'Intruso')$$, '42501', null, 'Não membro não insere shopping_items');
select is((select count(*)::int from public.task_supplies where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Não membro não lê task_supplies');
select throws_ok($$insert into public.task_supplies (task_id, space_id, name) values ('00000000-0000-0000-0000-000000002621', '00000000-0000-0000-0000-000000002601', 'Intruso')$$, '42501', null, 'Não membro não insere task_supplies');
select is((select count(*)::int from public.zones where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Não membro não lê zones');
select throws_ok($$insert into public.zones (floorplan_id, space_id, name, x, y, width, height) values ('00000000-0000-0000-0000-000000002612', '00000000-0000-0000-0000-000000002601', 'Intruso', 0, 0, 2, 2)$$, '42501', null, 'Não membro não insere zones');
select is((select count(*)::int from public.floorplans where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Não membro não lê floorplans');
select throws_ok($$insert into public.floorplans (space_id, grid_cols, grid_rows) values ('00000000-0000-0000-0000-000000002601', 8, 8)$$, '42501', null, 'Não membro não insere floorplans');
select is((select count(*)::int from public.space_members where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Não membro não lê space_members');
select throws_ok($$insert into public.space_members (space_id, user_id, role) values ('00000000-0000-0000-0000-000000002601', '00000000-0000-0000-0000-0000000026d1', 'member')$$, '42501', null, 'Não membro não insere space_members');
select is((select count(*)::int from public.space_invites where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Não membro não lê space_invites');
select throws_ok($$insert into public.space_invites (space_id, invited_by) values ('00000000-0000-0000-0000-000000002601', '00000000-0000-0000-0000-0000000026d1')$$, '42501', null, 'Não membro não insere space_invites');
select is((select count(*)::int from public.expenses where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Não membro não lê expenses');
select is((select count(*)::int from public.settlements where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Não membro não lê settlements');
select throws_ok($$insert into public.settlements (space_id, from_user, to_user, amount_cents, created_by) values ('00000000-0000-0000-0000-000000002601', '00000000-0000-0000-0000-0000000026b1', '00000000-0000-0000-0000-0000000026d1', 100, '00000000-0000-0000-0000-0000000026d1')$$, '42501', null, 'Não membro não insere settlements');
select is((select count(*)::int from public.task_rules where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Não membro não lê task_rules');
select throws_ok($$insert into public.task_rules (space_id, title, recurrence) values ('00000000-0000-0000-0000-000000002601', 'Intruso', 'daily')$$, '42501', null, 'Não membro não insere task_rules');
select is((select count(*)::int from public.task_rule_members where rule_id = '00000000-0000-0000-0000-000000002626'), 0, 'Não membro não lê task_rule_members');
select throws_ok($$insert into public.task_rule_members (rule_id, user_id, position) values ('00000000-0000-0000-0000-000000002626', '00000000-0000-0000-0000-0000000026d1', 9)$$, '42501', null, 'Não membro não insere task_rule_members');
select is((select count(*)::int from public.profiles where id = '00000000-0000-0000-0000-0000000026a1'), 0, 'Não membro não lê profile de outro utilizador');
select is(pg_temp.linhas(comando), 0, 'Não membro não altera ' || tabela) from updates_diretos;

-- =========================================================================
-- 4. Ex-membro (X): não lê, não escreve, não volta sem convite novo
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000026f1');

select is((select count(*)::int from public.tasks where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Ex-membro não lê tasks (nem a que criou)');
select is((select count(*)::int from public.shopping_items where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Ex-membro não lê shopping_items');
select is((select count(*)::int from public.zones where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Ex-membro não lê zones');
select is((select count(*)::int from public.expenses where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Ex-membro não lê expenses');
select throws_ok($$insert into public.tasks (space_id, title) values ('00000000-0000-0000-0000-000000002601', 'Voltar')$$, '42501', null, 'Ex-membro não insere tasks');
select throws_ok($$insert into public.space_members (space_id, user_id, role) values ('00000000-0000-0000-0000-000000002601', '00000000-0000-0000-0000-0000000026f1', 'member')$$, '42501', null, 'Ex-membro não volta sem convite novo');
select is(pg_temp.linhas(comando), 0, 'Ex-membro não altera ' || tabela) from updates_diretos;

-- O que X deixou para trás continua editável pelo admin A
select pg_temp.login('00000000-0000-0000-0000-0000000026a1');
select lives_ok($$update public.tasks set title = 'Tarefa de X revista' where id = '00000000-0000-0000-0000-000000002622'$$, 'O que o ex-membro deixou para trás continua editável pelo admin');

-- =========================================================================
-- 5. Membro comum (B): matriz de permissões por tabela
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000026b1');

select throws_ok($$insert into public.zones (floorplan_id, space_id, name, x, y, width, height) values ('00000000-0000-0000-0000-000000002612', '00000000-0000-0000-0000-000000002601', 'Sala', 0, 0, 2, 2)$$, '42501', null, 'Membro comum não insere zones');
select throws_ok($$insert into public.floorplans (space_id, grid_cols, grid_rows) values ('00000000-0000-0000-0000-000000002601', 8, 8)$$, '42501', null, 'Membro comum não insere floorplans');
select is((select count(*)::int from public.space_invites where space_id = '00000000-0000-0000-0000-000000002601'), 0, 'Membro comum não lê space_invites');
select throws_ok($$insert into public.space_invites (space_id, invited_by) values ('00000000-0000-0000-0000-000000002601', '00000000-0000-0000-0000-0000000026b1')$$, '42501', null, 'Membro comum não cria space_invites');
select throws_ok($$insert into public.task_rules (space_id, title, recurrence) values ('00000000-0000-0000-0000-000000002601', 'R', 'daily')$$, '42501', null, 'Membro comum não cria task_rules');
select throws_ok($$insert into public.task_rule_members (rule_id, user_id, position) values ('00000000-0000-0000-0000-000000002626', '00000000-0000-0000-0000-0000000026b1', 1)$$, '42501', null, 'Membro comum não escreve task_rule_members');
select throws_ok($$insert into public.task_supplies (task_id, space_id, name) values ('00000000-0000-0000-0000-000000002621', '00000000-0000-0000-0000-000000002601', 'Sabão')$$, '42501', null, 'Membro comum não adiciona material a tarefa alheia');
select throws_ok($$insert into public.expenses (space_id, title, amount_cents, paid_by, created_by) values ('00000000-0000-0000-0000-000000002601', 'Direta', 100, '00000000-0000-0000-0000-0000000026b1', '00000000-0000-0000-0000-0000000026b1')$$, '42501', null, 'Membro comum não insere diretamente em expenses');

-- Membro comum não apaga tarefa alheia, item de compras alheio, despesa alheia, acerto nem perfil alheio
delete from public.tasks where id = '00000000-0000-0000-0000-000000002621';
delete from public.shopping_items where id = '00000000-0000-0000-0000-000000002624';
delete from public.settlements where id = '00000000-0000-0000-0000-000000002627';
delete from public.zones where id = '00000000-0000-0000-0000-000000002611';
delete from public.floorplans where id = '00000000-0000-0000-0000-000000002612';
delete from public.task_rules where id = '00000000-0000-0000-0000-000000002626';
delete from public.profiles where id = '00000000-0000-0000-0000-0000000026a1';
update public.profiles set display_name = 'Hack' where id = '00000000-0000-0000-0000-0000000026a1';

-- B tenta aceitar convite já sendo membro: convite NÃO é gasto (regressão B3/0023)
select lives_ok($$select public.accept_invite('tok-matrix-1')$$, 'Quem já é membro chama accept_invite sem erro');

reset role;
select is((select count(*)::int from public.tasks where id = '00000000-0000-0000-0000-000000002621'), 1, 'DELETE de membro comum em tarefa alheia apaga 0 linhas');
select is((select count(*)::int from public.shopping_items where id = '00000000-0000-0000-0000-000000002624'), 1, 'DELETE de membro comum em shopping_items alheio apaga 0 linhas');
select is((select count(*)::int from public.settlements where id = '00000000-0000-0000-0000-000000002627'), 1, 'DELETE de membro comum em settlements apaga 0 linhas');
select is((select count(*)::int from public.zones where id = '00000000-0000-0000-0000-000000002611'), 1, 'DELETE de membro comum em zones apaga 0 linhas');
select is((select count(*)::int from public.floorplans where id = '00000000-0000-0000-0000-000000002612'), 1, 'DELETE de membro comum em floorplans apaga 0 linhas');
select is((select count(*)::int from public.task_rules where id = '00000000-0000-0000-0000-000000002626'), 1, 'DELETE de membro comum em task_rules apaga 0 linhas');
select is((select display_name from public.profiles where id = '00000000-0000-0000-0000-0000000026a1'), 'Alice', 'Membro comum não altera nem apaga profile alheio');
select is((select accepted_at from public.space_invites where id = '00000000-0000-0000-0000-000000002625'), null::timestamptz, 'Convite não é gasto por quem já é membro');

-- =========================================================================
-- 6. Admin (E) e Owner (A): escrita e DELETE legítimos
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000026e1');
select lives_ok($$insert into public.zones (id, floorplan_id, space_id, name, x, y, width, height) values ('00000000-0000-0000-0000-000000002691', '00000000-0000-0000-0000-000000002612', '00000000-0000-0000-0000-000000002601', 'Varanda', 5, 5, 2, 2)$$, 'Admin insere zones');
select lives_ok($$update public.zones set name = 'Varanda sul' where id = '00000000-0000-0000-0000-000000002691'$$, 'Admin atualiza zones');
select lives_ok($$delete from public.zones where id = '00000000-0000-0000-0000-000000002691'$$, 'Admin apaga zones');
-- Contraprova dos UPDATE das secções 3 e 4
select is(pg_temp.linhas(comando), 1, 'Admin altera ' || tabela) from updates_diretos;
select lives_ok($$delete from public.settlements where id = '00000000-0000-0000-0000-000000002627'$$, 'Admin apaga settlements');
select lives_ok($$delete from public.space_invites where id = '00000000-0000-0000-0000-000000002625'$$, 'Admin apaga space_invites');

-- Admin convidado não apaga espaço (só owner)
delete from public.spaces where id = '00000000-0000-0000-0000-000000002603';
reset role;
select is((select count(*)::int from public.spaces where id = '00000000-0000-0000-0000-000000002603'), 1, 'Admin convidado não apaga espaço');

-- Owner apaga espaço
select pg_temp.login('00000000-0000-0000-0000-0000000026a1');
delete from public.spaces where id = '00000000-0000-0000-0000-000000002603';
reset role;
select is((select count(*)::int from public.spaces where id = '00000000-0000-0000-0000-000000002603'), 0, 'Owner apaga espaço');

select * from finish();
rollback;
