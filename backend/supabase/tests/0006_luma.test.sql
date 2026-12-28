begin;
create extension if not exists pgtap with schema extensions;
select plan(21);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Setup: A admin, B e C members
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

-- Regras: lixo diário em rotação (B, C); casa de banho semanal fixa (A)
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into task_rules (id, space_id, title, recurrence, mode, conceived_by) values
  ('66666666-6666-6666-6666-666666666661', '11111111-1111-1111-1111-111111111111',
   'Lixo', 'daily', 'rotation', '00000000-0000-0000-0000-00000000000a');
insert into task_rules (id, space_id, title, recurrence, weekday, mode, fixed_user_id, conceived_by) values
  ('66666666-6666-6666-6666-666666666662', '11111111-1111-1111-1111-111111111111',
   'Casa de banho', 'weekly', 1, 'fixed', '00000000-0000-0000-0000-00000000000a',
   '00000000-0000-0000-0000-00000000000a');
insert into task_rule_members (rule_id, user_id, position) values
  ('66666666-6666-6666-6666-666666666661', '00000000-0000-0000-0000-00000000000b', 0),
  ('66666666-6666-6666-6666-666666666661', '00000000-0000-0000-0000-00000000000c', 1);

create temp table ids (k text primary key, v uuid);
grant all on ids to authenticated;

-- ========== Permissões ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ select luma_propose('11111111-1111-1111-1111-111111111111', '2026-11-02', '2026-11-08') $$,
  'P0001', 'Só admins', 'Member não gera propostas');
select throws_ok(
  $$ insert into task_rules (space_id, title, recurrence) values
     ('11111111-1111-1111-1111-111111111111', 'Hack', 'daily') $$,
  '42501', null, 'Member não cria regras');
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select throws_ok(
  $$ insert into task_rules (space_id, title, recurrence, mode, fixed_user_id) values
     ('11111111-1111-1111-1111-111111111111', 'X', 'daily', 'fixed',
      '00000000-0000-0000-0000-0000000000ff') $$,
  'P0001', 'O responsável fixo tem de ser membro do espaço', 'Fixo não-membro bloqueado');

-- ========== Proposta ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
-- 2026-11-02 é segunda-feira
insert into ids select 'p1', luma_propose('11111111-1111-1111-1111-111111111111',
                                           '2026-11-02', '2026-11-08');
select is((select count(*)::int from luma_proposal_items
            where proposal_id = (select v from ids where k = 'p1')), 8,
  '7 lixos + 1 casa de banho');
select is((select count(*)::int from luma_proposal_items
            where proposal_id = (select v from ids where k = 'p1')
              and assignee_id = '00000000-0000-0000-0000-00000000000b'), 4,
  'Rotação: B fica com 4');
select is((select count(*)::int from luma_proposal_items
            where proposal_id = (select v from ids where k = 'p1')
              and assignee_id = '00000000-0000-0000-0000-00000000000c'), 3,
  'Rotação: C fica com 3');
select is((select assignee_id from luma_proposal_items
            where proposal_id = (select v from ids where k = 'p1')
              and rule_id = '66666666-6666-6666-6666-666666666662'),
  '00000000-0000-0000-0000-00000000000a'::uuid, 'Fixa vai sempre para A');
select is((select count(*)::int from tasks), 0, 'Proposta não cria tarefas');

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select is((select count(*)::int from luma_proposals), 0, 'Member não vê propostas');
select throws_ok(
  $$ select luma_approve((select v from ids where k = 'p1')) $$,
  'P0001', 'Só admins', 'Member não aprova');

-- ========== Rejeição não avança rotação ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select luma_reject((select v from ids where k = 'p1'));
select is((select rotation_index from task_rules
            where id = '66666666-6666-6666-6666-666666666661'), 0,
  'Rejeitar não avança a rotação');

-- ========== Aprovação ==========
insert into ids select 'p2', luma_propose('11111111-1111-1111-1111-111111111111',
                                           '2026-11-02', '2026-11-08');
select is(luma_approve((select v from ids where k = 'p2')), 8, 'Aprovar cria 8 tarefas');
select is((select rotation_index from task_rules
            where id = '66666666-6666-6666-6666-666666666661'), 7,
  'Rotação avança 7');
select is((select count(*)::int from tasks
            where planned_by = '00000000-0000-0000-0000-00000000000a'
              and rule_id is not null), 8,
  'CPE: planned_by = admin que aprovou');
select throws_ok(
  $$ select luma_approve((select v from ids where k = 'p2')) $$,
  'P0001', 'Proposta já revista', 'Não se aprova duas vezes');

-- Próxima semana começa em C (índice 7 % 2 = 1)
insert into ids select 'p3', luma_propose('11111111-1111-1111-1111-111111111111',
                                           '2026-11-09', '2026-11-09');
select is((select assignee_id from luma_proposal_items
            where proposal_id = (select v from ids where k = 'p3')
              and rule_id = '66666666-6666-6666-6666-666666666661'),
  '00000000-0000-0000-0000-00000000000c'::uuid, 'Rotação continua onde ficou');

-- ========== Reatribuição protegida ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ update tasks set assignee_id = '00000000-0000-0000-0000-00000000000c'
      where assignee_id = '00000000-0000-0000-0000-00000000000b' $$,
  'P0001', 'Só admins alteram a atribuição de uma tarefa', 'Member não reatribui');

-- ========== Saída do membro ==========
delete from space_members where user_id = '00000000-0000-0000-0000-00000000000b';
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select is((select count(*)::int from task_rule_members
            where user_id = '00000000-0000-0000-0000-00000000000b'), 0,
  'B sai da rotação');
select ok((select active from task_rules
            where id = '66666666-6666-6666-6666-666666666662'),
  'Regra fixa de A continua ativa');

-- no fim: regra fixa de C fica inativa quando C sai
insert into task_rules (id, space_id, title, recurrence, mode, fixed_user_id) values
  ('66666666-6666-6666-6666-666666666663', '11111111-1111-1111-1111-111111111111',
   'Plantas', 'weekly', 'fixed', '00000000-0000-0000-0000-00000000000c');
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select lives_ok(
  $$ delete from space_members where user_id = '00000000-0000-0000-0000-00000000000c' $$,
  'C sai mesmo sendo responsável fixo');
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select ok(not (select active from task_rules
                where id = '66666666-6666-6666-6666-666666666663'),
  'Regra fixa de C fica inativa');

select * from finish();
rollback;