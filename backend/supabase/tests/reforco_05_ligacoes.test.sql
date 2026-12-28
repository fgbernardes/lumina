-- Reforço pré-1.0, parte 5: o que acontece às ligações quando algo se apaga.
-- R-25: uma conta ligada a tudo o que a app sabe guardar apaga-se sem erro e
-- sem levar atrás a história do espaço. E apagar uma divisão, uma regra, um
-- item, um modelo ou uma proposta também não estraga o que lhes estava ligado.
begin;
create extension if not exists pgtap with schema extensions;
select plan(39);

-- Colunas que apontam para contas e quantas linhas do Bruno há em cada uma
create function pg_temp.ligacoes(p_uid uuid) returns table (coluna text, linhas bigint) language plpgsql as $$
declare r record;
begin
  for r in select c.conrelid::regclass::text as tabela, a.attname::text as nome
             from pg_constraint c
             join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
            where c.contype = 'f' and c.confrelid = 'auth.users'::regclass
              and c.connamespace = 'public'::regnamespace
  loop
    coluna := r.tabela || '.' || r.nome;
    execute format('select count(*) from %s where %I = $1', r.tabela, r.nome) into linhas using p_uid;
    return next;
  end loop;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000055a1', 'ana55@test.pt',   '{"display_name":"Ana"}'),
  ('00000000-0000-0000-0000-0000000055b1', 'bruno55@test.pt', '{"display_name":"Bruno"}');

-- O Bruno cria a casa, chama a Ana e mexe em tudo
insert into spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-000000005501', 'Casa 55', '00000000-0000-0000-0000-0000000055b1');
insert into space_members (space_id, user_id, added_by) values
  ('00000000-0000-0000-0000-000000005501', '00000000-0000-0000-0000-0000000055a1', '00000000-0000-0000-0000-0000000055b1');
insert into space_invites (space_id, token, invited_by) values
  ('00000000-0000-0000-0000-000000005501', 'codigo-55', '00000000-0000-0000-0000-0000000055b1');
insert into floorplan_templates (id, space_id, name_key, space_kind) values
  ('00000000-0000-0000-0000-000000005511', '00000000-0000-0000-0000-000000005501', 'modelo55', 'house');
insert into floorplans (id, space_id, template_id) values
  ('00000000-0000-0000-0000-000000005512', '00000000-0000-0000-0000-000000005501', '00000000-0000-0000-0000-000000005511');
insert into zones (id, floorplan_id, space_id, name, x, y, width, height, responsible_user_id) values
  ('00000000-0000-0000-0000-000000005513', '00000000-0000-0000-0000-000000005512', '00000000-0000-0000-0000-000000005501',
   'Cozinha', 0, 0, 2, 2, '00000000-0000-0000-0000-0000000055b1');
insert into task_rules (id, space_id, zone_id, title, recurrence, mode, fixed_user_id, conceived_by) values
  ('00000000-0000-0000-0000-000000005521', '00000000-0000-0000-0000-000000005501', '00000000-0000-0000-0000-000000005513',
   'Lixo', 'daily', 'fixed', '00000000-0000-0000-0000-0000000055b1', '00000000-0000-0000-0000-0000000055b1'),
  ('00000000-0000-0000-0000-000000005522', '00000000-0000-0000-0000-000000005501', null,
   'Regar', 'daily', 'rotation', null, '00000000-0000-0000-0000-0000000055a1');
insert into task_rule_members (rule_id, user_id, position) values
  ('00000000-0000-0000-0000-000000005522', '00000000-0000-0000-0000-0000000055b1', 0),
  ('00000000-0000-0000-0000-000000005522', '00000000-0000-0000-0000-0000000055a1', 1);
insert into luma_proposals (id, space_id, period_start, period_end, status, reviewed_by, reviewed_at) values
  ('00000000-0000-0000-0000-000000005531', '00000000-0000-0000-0000-000000005501', '2026-12-01', '2026-12-07', 'approved',
   '00000000-0000-0000-0000-0000000055b1', now());
insert into luma_proposal_items (proposal_id, rule_id, assignee_id, due_at) values
  ('00000000-0000-0000-0000-000000005531', '00000000-0000-0000-0000-000000005522', '00000000-0000-0000-0000-0000000055b1', '2026-12-01 20:00+00'),
  ('00000000-0000-0000-0000-000000005531', '00000000-0000-0000-0000-000000005522', '00000000-0000-0000-0000-0000000055a1', '2026-12-02 20:00+00');
insert into tasks (id, space_id, zone_id, rule_id, title, status, assignee_id, executed_by, created_by, conceived_by, planned_by, verified_by, verified_at) values
  ('00000000-0000-0000-0000-000000005541', '00000000-0000-0000-0000-000000005501', '00000000-0000-0000-0000-000000005513',
   '00000000-0000-0000-0000-000000005522', 'Regar', 'todo', '00000000-0000-0000-0000-0000000055b1', null,
   '00000000-0000-0000-0000-0000000055b1', '00000000-0000-0000-0000-0000000055b1', '00000000-0000-0000-0000-0000000055b1', null, null),
  ('00000000-0000-0000-0000-000000005542', '00000000-0000-0000-0000-000000005501', null, null, 'Aspirar', 'done', null,
   '00000000-0000-0000-0000-0000000055b1', '00000000-0000-0000-0000-0000000055a1', null, null, null, null),
  ('00000000-0000-0000-0000-000000005543', '00000000-0000-0000-0000-000000005501', null, null, 'Passar a ferro', 'done', null,
   '00000000-0000-0000-0000-0000000055a1', '00000000-0000-0000-0000-0000000055a1', null, null,
   '00000000-0000-0000-0000-0000000055b1', now());
insert into task_supplies (id, task_id, space_id, name) values
  ('00000000-0000-0000-0000-000000005551', '00000000-0000-0000-0000-000000005541', '00000000-0000-0000-0000-000000005501', 'Adubo');
insert into shopping_items (id, space_id, name, status, source_task_id, source_supply_id, added_by, bought_by, bought_at) values
  ('00000000-0000-0000-0000-000000005561', '00000000-0000-0000-0000-000000005501', 'Adubo', 'needed',
   '00000000-0000-0000-0000-000000005541', '00000000-0000-0000-0000-000000005551', '00000000-0000-0000-0000-0000000055b1', null, null);
update shopping_items set status = 'bought', bought_by = '00000000-0000-0000-0000-0000000055b1' where id = '00000000-0000-0000-0000-000000005561';
insert into expenses (id, space_id, title, amount_cents, paid_by, created_by, shopping_item_id, task_id) values
  ('00000000-0000-0000-0000-000000005571', '00000000-0000-0000-0000-000000005501', 'Adubo', 1000,
   '00000000-0000-0000-0000-0000000055b1', '00000000-0000-0000-0000-0000000055b1',
   '00000000-0000-0000-0000-000000005561', '00000000-0000-0000-0000-000000005541');
insert into expense_shares (expense_id, space_id, user_id, amount_cents) values
  ('00000000-0000-0000-0000-000000005571', '00000000-0000-0000-0000-000000005501', '00000000-0000-0000-0000-0000000055b1', 500),
  ('00000000-0000-0000-0000-000000005571', '00000000-0000-0000-0000-000000005501', '00000000-0000-0000-0000-0000000055a1', 500);
insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
  ('00000000-0000-0000-0000-000000005501', '00000000-0000-0000-0000-0000000055a1', '00000000-0000-0000-0000-0000000055b1', 200, '00000000-0000-0000-0000-0000000055b1');
insert into avatars (owner_id, kind, recipe) values
  ('00000000-0000-0000-0000-0000000055b1', 'pessoa', '{"type": "pessoa"}');
insert into child_profiles (id, space_id, name, created_by) values
  ('00000000-0000-0000-0000-000000005581', '00000000-0000-0000-0000-000000005501', 'Rita', '00000000-0000-0000-0000-0000000055b1');
insert into child_tasks (child_id, title, status, done_at, confirmed_at, confirmed_by) values
  ('00000000-0000-0000-0000-000000005581', 'Arrumar os brinquedos', 'confirmed', now(), now(), '00000000-0000-0000-0000-0000000055b1');
insert into maintenance_items (id, space_id, title, every_count, created_by) values
  ('00000000-0000-0000-0000-000000005591', '00000000-0000-0000-0000-000000005501', 'Caldeira', 12, '00000000-0000-0000-0000-0000000055b1');
insert into maintenance_proposals (item_id, due_on, status, reviewed_by, reviewed_at) values
  ('00000000-0000-0000-0000-000000005591', '2026-12-01', 'rejected', '00000000-0000-0000-0000-0000000055b1', now());
insert into avatar_premium_items (key) values ('avatar-coroa-55');
insert into person_unlocks (user_id, item_key) values ('00000000-0000-0000-0000-0000000055b1', 'avatar-coroa-55');
insert into edition_guests (edition_key, user_id) values ('lumina_ava', '00000000-0000-0000-0000-0000000055b1');
insert into edition_invites (edition_key, space_id, guest_name, email, code, invited_by, accepted_by, accepted_at) values
  ('lumina_ava', '00000000-0000-0000-0000-000000005501', 'Bruno', 'bruno55@test.pt', 'AVAbruno55', '00000000-0000-0000-0000-0000000055b1', '00000000-0000-0000-0000-0000000055b1', now());
insert into points_events (space_id, user_id, reason, points, note, created_by) values
  ('00000000-0000-0000-0000-000000005501', '00000000-0000-0000-0000-0000000055b1', 'manual_adjust', 5, 'do Bruno', '00000000-0000-0000-0000-0000000055a1'),
  ('00000000-0000-0000-0000-000000005501', '00000000-0000-0000-0000-0000000055a1', 'manual_adjust', 9, 'da Ana',   '00000000-0000-0000-0000-0000000055b1');

-- =========================================================================
-- 1. R-25: apagar a conta de quem está em todo o lado
-- =========================================================================
select is((select string_agg(c.conrelid::regclass || '.' || c.conname, ', ' order by c.conname)
             from pg_constraint c
            where c.contype = 'f' and c.confrelid = 'auth.users'::regclass
              and c.connamespace = 'public'::regnamespace and c.confdeltype not in ('c', 'n')),
  null, 'nenhuma ligação a contas impede que se apague a conta');
select is((select string_agg(coluna, ', ' order by coluna) from pg_temp.ligacoes('00000000-0000-0000-0000-0000000055b1') where linhas = 0),
  null, 'antes de apagar, o Bruno aparece em todas as colunas que apontam para contas');

savepoint conta;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000055b1","role":"authenticated"}', true),
       set_config('role', 'authenticated', true);
select lives_ok($$ select delete_my_account() $$, 'o Bruno apaga a conta');
reset role;

select is((select string_agg(coluna, ', ' order by coluna) from pg_temp.ligacoes('00000000-0000-0000-0000-0000000055b1') where linhas > 0),
  null, 'depois de apagar, nenhuma coluna aponta para o Bruno');
select results_eq(
  $$ select user_id, role::text, relationship::text, added_by from space_members where space_id = '00000000-0000-0000-0000-000000005501' $$,
  $$ values ('00000000-0000-0000-0000-0000000055a1'::uuid, 'admin', 'owner', null::uuid) $$,
  'a Ana fica dona e admin');
select is((select created_by from spaces where id = '00000000-0000-0000-0000-000000005501'), null, 'a casa continua, sem autor');
select results_eq(
  $$ select title, status::text, assignee_id, executed_by, planned_by, verified_by from tasks
      where space_id = '00000000-0000-0000-0000-000000005501' order by title $$,
  $$ values ('Aspirar',        'done', null::uuid, null::uuid, null::uuid, null::uuid),
            ('Passar a ferro', 'done', null, '00000000-0000-0000-0000-0000000055a1'::uuid, null, null),
            ('Regar',          'todo', null, null, null, null) $$,
  'as tarefas ficam, sem o nome dele');
select isnt((select verified_at from tasks where id = '00000000-0000-0000-0000-000000005543'), null,
  'uma tarefa que ele confirmou continua confirmada');
select results_eq(
  $$ select active, fixed_user_id, conceived_by from task_rules where id = '00000000-0000-0000-0000-000000005521' $$,
  $$ values (false, null::uuid, null::uuid) $$, 'a regra fixa dele fica parada');
select results_eq(
  $$ select user_id from task_rule_members where rule_id = '00000000-0000-0000-0000-000000005522' $$,
  $$ values ('00000000-0000-0000-0000-0000000055a1'::uuid) $$, 'na rotação só fica a Ana');
select results_eq(
  $$ select status::text, reviewed_by, (select count(*)::int from luma_proposal_items i where i.proposal_id = p.id),
            (select count(*)::int from luma_proposal_items i where i.proposal_id = p.id and i.assignee_id is null)
       from luma_proposals p where id = '00000000-0000-0000-0000-000000005531' $$,
  $$ values ('approved', null::uuid, 2, 1) $$, 'a proposta aprovada fica, com o item dele sem pessoa');
select results_eq(
  $$ select status::text, added_by, bought_by from shopping_items where id = '00000000-0000-0000-0000-000000005561' $$,
  $$ values ('bought', null::uuid, null::uuid) $$, 'a compra continua comprada');
select results_eq(
  $$ select amount_cents, paid_by, created_by, (select sum(amount_cents)::bigint from expense_shares s where s.expense_id = e.id)
       from expenses e where id = '00000000-0000-0000-0000-000000005571' $$,
  $$ values (1000::bigint, '00000000-0000-0000-0000-0000000055b1'::uuid, null::uuid, 1000::bigint) $$,
  'a despesa fica inteira, com as contas certas');
select results_eq(
  $$ select amount_cents, created_by from settlements where space_id = '00000000-0000-0000-0000-000000005501' $$,
  $$ values (200::bigint, null::uuid) $$, 'o acerto fica');
select results_eq(
  $$ select note, points, created_by from points_events where space_id = '00000000-0000-0000-0000-000000005501' $$,
  $$ values ('da Ana', 9, null::uuid) $$, 'vão os pontos dele e ficam os que ele deu');
select is((select responsible_user_id from zones where id = '00000000-0000-0000-0000-000000005513'), null, 'a cozinha fica sem responsável');
select ok((select invited_by is null and expires_at <= now() from space_invites where token = 'codigo-55'), 'o convite dele deixa de servir');
select is((select count(*)::int from profiles where id = '00000000-0000-0000-0000-0000000055b1'), 0, 'o perfil dele desaparece');
rollback to savepoint conta;

-- =========================================================================
-- 2. Apagar uma coisa não estraga o que lhe estava ligado
-- =========================================================================
savepoint coisas;
select lives_ok($$ delete from shopping_items where id = '00000000-0000-0000-0000-000000005561' $$, 'apaga-se um item já ligado a uma despesa');
select results_eq($$ select title, shopping_item_id from expenses where id = '00000000-0000-0000-0000-000000005571' $$,
  $$ values ('Adubo', null::uuid) $$, 'a despesa fica, sem o item');
rollback to savepoint coisas;

select lives_ok($$ delete from tasks where id = '00000000-0000-0000-0000-000000005541' $$, 'apaga-se uma tarefa já ligada a uma despesa');
select results_eq($$ select title, task_id from expenses where id = '00000000-0000-0000-0000-000000005571' $$,
  $$ values ('Adubo', null::uuid) $$, 'a despesa fica, sem a tarefa');
select is((select count(*)::int from task_supplies where id = '00000000-0000-0000-0000-000000005551'), 0, 'os materiais vão com a tarefa');
select results_eq($$ select name, source_task_id, source_supply_id from shopping_items where id = '00000000-0000-0000-0000-000000005561' $$,
  $$ values ('Adubo', null::uuid, null::uuid) $$, 'a compra fica, sem origem');
rollback to savepoint coisas;

select lives_ok($$ delete from zones where id = '00000000-0000-0000-0000-000000005513' $$, 'apaga-se uma divisão com tarefas e regras');
select results_eq($$ select title, zone_id from tasks where id = '00000000-0000-0000-0000-000000005541' $$,
  $$ values ('Regar', null::uuid) $$, 'a tarefa fica, sem divisão');
select results_eq($$ select title, zone_id, active from task_rules where id = '00000000-0000-0000-0000-000000005521' $$,
  $$ values ('Lixo', null::uuid, true) $$, 'a regra fica ativa, sem divisão');
rollback to savepoint coisas;

select lives_ok($$ delete from floorplans where id = '00000000-0000-0000-0000-000000005512' $$, 'apaga-se a planta');
select is((select count(*)::int from zones where space_id = '00000000-0000-0000-0000-000000005501'), 0, 'as divisões vão com a planta');
select is((select count(*)::int from tasks where space_id = '00000000-0000-0000-0000-000000005501'), 3, 'as tarefas ficam todas');
rollback to savepoint coisas;

select lives_ok($$ delete from floorplan_templates where id = '00000000-0000-0000-0000-000000005511' $$, 'apaga-se um modelo que está a uso');
select results_eq($$ select template_id, (select count(*)::int from zones z where z.floorplan_id = f.id) from floorplans f where id = '00000000-0000-0000-0000-000000005512' $$,
  $$ values (null::uuid, 1) $$, 'a planta e as divisões ficam');
rollback to savepoint coisas;

select lives_ok($$ delete from task_rules where id = '00000000-0000-0000-0000-000000005522' $$, 'apaga-se uma regra que já criou tarefas');
select results_eq($$ select title, rule_id from tasks where id = '00000000-0000-0000-0000-000000005541' $$,
  $$ values ('Regar', null::uuid) $$, 'a tarefa fica, sem regra');
select is((select count(*)::int from task_rule_members where rule_id = '00000000-0000-0000-0000-000000005522')
        + (select count(*)::int from luma_proposal_items where rule_id = '00000000-0000-0000-0000-000000005522'),
  0, 'a rotação e os itens de proposta vão com a regra');
rollback to savepoint coisas;

select lives_ok($$ delete from luma_proposals where id = '00000000-0000-0000-0000-000000005531' $$, 'apaga-se uma proposta');
select is((select count(*)::int from luma_proposal_items where proposal_id = '00000000-0000-0000-0000-000000005531'), 0, 'os itens vão com a proposta');
select is((select count(*)::int from task_rules where space_id = '00000000-0000-0000-0000-000000005501'), 2, 'as regras ficam');
rollback to savepoint coisas;

-- O rollback também recua a conta do pgTAP: a última asserção vem depois dele
select is((select count(*)::int from pg_temp.ligacoes('00000000-0000-0000-0000-0000000055b1') where linhas = 0), 0,
  'no fim está tudo como no princípio');

select * from finish();
rollback;
