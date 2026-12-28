begin;
create extension if not exists pgtap with schema extensions;
select plan(24);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.pt'),
  ('00000000-0000-0000-0000-00000000000d', 'd@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- zona do dashboard do espaço pelo nome (null = tarefas sem zona)
create or replace function pg_temp.zc(zname text, st text) returns int language sql as $$
  select (z->>st)::int
    from jsonb_array_elements(space_dashboard('11111111-1111-1111-1111-111111111111')->'zones') z
   where z->>'name' is not distinct from zname;
$$;

-- Setup: A admin, B member, C member sem flags, D estranho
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

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
update space_members set can_see_expenses = false, can_see_others_tasks = false
 where user_id = '00000000-0000-0000-0000-00000000000c';
select apply_floorplan_template('11111111-1111-1111-1111-111111111111',
                                'a0000000-0000-0000-0000-000000000001');

-- Tarefas criadas por A
insert into tasks (space_id, zone_id, title, assignee_id, due_at, status)
select space_id, id, v.title, v.assignee::uuid, now() + v.due, v.status::task_status
  from zones, (values
    ('zone.kitchen',  'Atrasada',  '00000000-0000-0000-0000-00000000000b', interval '-1 day',   'todo'),
    ('zone.kitchen',  'Amanhã',    '00000000-0000-0000-0000-00000000000b', interval '1 day',    'todo'),
    ('zone.kitchen',  'Mais tarde','00000000-0000-0000-0000-00000000000b', interval '10 days',  'todo'),
    ('zone.kitchen',  'Da C',      '00000000-0000-0000-0000-00000000000c', null,                'todo'),
    ('zone.bathroom', 'Da A',      '00000000-0000-0000-0000-00000000000a', null,                'in_progress')
  ) v(zname, title, assignee, due, status)
 where zones.name = v.zname;
insert into tasks (space_id, title, assignee_id) values
  ('11111111-1111-1111-1111-111111111111', 'Sem zona', '00000000-0000-0000-0000-00000000000a');
-- Tarefa criada por C, sem responsável
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
insert into tasks (space_id, zone_id, title)
select space_id, id, 'Criada pela C' from zones where name = 'zone.bathroom';

-- Compras
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
insert into shopping_items (space_id, name, added_by) values
  ('11111111-1111-1111-1111-111111111111', 'Leite', '00000000-0000-0000-0000-00000000000b'),
  ('11111111-1111-1111-1111-111111111111', 'Pão',   '00000000-0000-0000-0000-00000000000b');
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into shopping_items (space_id, name, added_by) values
  ('11111111-1111-1111-1111-111111111111', 'Ovos', '00000000-0000-0000-0000-00000000000a'),
  ('11111111-1111-1111-1111-111111111111', 'Sal',  '00000000-0000-0000-0000-00000000000a');
update shopping_items set status = 'cancelled'
 where space_id = '11111111-1111-1111-1111-111111111111' and name = 'Sal';

-- Pontos e ranking (só B faz opt-in)
select adjust_points('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b', 10, 'x');
select adjust_points('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000c', 5, 'x');
select adjust_points('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000a', 3, 'x');
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select set_my_ranking('11111111-1111-1111-1111-111111111111', true);

-- Despesa: A paga 30€ a três
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select create_expense('11111111-1111-1111-1111-111111111111', 'Luz', 3000,
  '00000000-0000-0000-0000-00000000000a', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-00000000000a"},
    {"user_id":"00000000-0000-0000-0000-00000000000b"},
    {"user_id":"00000000-0000-0000-0000-00000000000c"}]');

-- ========== Dashboard pessoal (B) ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select is((my_dashboard('11111111-1111-1111-1111-111111111111')->>'open_tasks')::int, 3, 'B: 3 tarefas abertas');
select is((my_dashboard('11111111-1111-1111-1111-111111111111')->>'due_soon')::int, 1, 'B: 1 a vencer em 48h');
select is((my_dashboard('11111111-1111-1111-1111-111111111111')->>'overdue')::int, 1, 'B: 1 atrasada');
select is((my_dashboard('11111111-1111-1111-1111-111111111111')->>'balance_cents')::int, -1000, 'B: saldo -10€');
select is((my_dashboard('11111111-1111-1111-1111-111111111111')->>'points')::int, 10, 'B: 10 pontos');
select is((my_dashboard('11111111-1111-1111-1111-111111111111')->>'my_shopping_needed')::int, 2, 'B: 2 compras por si adicionadas');
select is(pg_temp.zc('zone.kitchen', 'todo'), 4, 'B com flag conta todas as tarefas da cozinha');

-- ========== Estranho ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000d');
select throws_ok($$ select my_dashboard('11111111-1111-1111-1111-111111111111') $$,
  'P0001', 'Não és membro deste espaço', 'Estranho sem dashboard pessoal');
select throws_ok($$ select space_dashboard('11111111-1111-1111-1111-111111111111') $$,
  'P0001', 'Não és membro deste espaço', 'Estranho sem dashboard do espaço');

-- ========== Dashboard do espaço (A, admin) ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select is(pg_temp.zc('zone.kitchen', 'todo'), 4, 'Admin: 4 por fazer na cozinha');
select is(pg_temp.zc('zone.bathroom', 'in_progress'), 1, 'Admin: 1 em curso na casa de banho');
select is(pg_temp.zc('zone.bathroom', 'todo'), 1, 'Admin vê a tarefa criada pela C');
select is(pg_temp.zc(null, 'todo'), 1, 'Admin: 1 tarefa sem zona');
select is((space_dashboard('11111111-1111-1111-1111-111111111111')->>'shopping_needed')::int, 3, 'Lista: 3 por comprar');
-- G2 / B3 (0022): total coletivo soma apenas quem fez opt-in no ranking (B = 10; A sem opt-in = 8 não entra)
select is((space_dashboard('11111111-1111-1111-1111-111111111111')->>'points_total')::int, 10, 'Total coletivo de pontos');
select is(space_dashboard('11111111-1111-1111-1111-111111111111')->'ranking',
  '[{"user_id":"00000000-0000-0000-0000-00000000000b","display_name":"b","total":10}]'::jsonb, 'Ranking só com quem fez opt-in');
select is(jsonb_array_length(space_dashboard('11111111-1111-1111-1111-111111111111')->'balances'), 3, 'Admin vê saldos');
select is((select sum((b->>'balance_cents')::int) from
  jsonb_array_elements(space_dashboard('11111111-1111-1111-1111-111111111111')->'balances') b)::int,
  0, 'Saldos somam zero');

-- ========== Dashboard do espaço (C, sem flags) ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select is(pg_temp.zc('zone.kitchen', 'todo'), 1, 'C sem flag só conta a sua na cozinha');
select is(pg_temp.zc('zone.bathroom', 'todo'), 1, 'C conta a que criou');
select is(pg_temp.zc('zone.bathroom', 'in_progress'), 0, 'C não conta a tarefa da A');
select is(pg_temp.zc(null, 'todo'), 0, 'C não conta tarefas sem zona alheias');
select is(space_dashboard('11111111-1111-1111-1111-111111111111')->'balances', 'null'::jsonb, 'C sem flag: saldos a null');
select is((my_dashboard('11111111-1111-1111-1111-111111111111')->>'balance_cents')::int, -1000,
  'C vê o seu saldo mesmo sem flag');

select * from finish();
rollback;
