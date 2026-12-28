begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- A admin, B e C membros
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

-- Membro comum: insert limitado
select pg_temp.login('00000000-0000-0000-0000-00000000000b');

select throws_ok(
  $$ insert into tasks (space_id, title, points)
     values ('11111111-1111-1111-1111-111111111111', 'pontos', 100) $$,
  '42501', null, 'Membro comum não cria tarefa com pontos altos');

select throws_ok(
  $$ insert into tasks (space_id, title, status)
     values ('11111111-1111-1111-1111-111111111111', 'feita', 'done') $$,
  '42501', null, 'Membro comum não cria tarefa já concluída');

select throws_ok(
  $$ insert into tasks (space_id, title, assignee_id)
     values ('11111111-1111-1111-1111-111111111111', 'resp',
             '00000000-0000-0000-0000-00000000000c') $$,
  '42501', null, 'Membro comum não cria tarefa com responsável');

select throws_ok(
  $$ insert into tasks (space_id, title, planned_by)
     values ('11111111-1111-1111-1111-111111111111', 'plano',
             '00000000-0000-0000-0000-00000000000a') $$,
  '42501', null, 'Membro comum não cria tarefa com planned_by');

select throws_ok(
  $$ insert into tasks (space_id, title, executed_by)
     values ('11111111-1111-1111-1111-111111111111', 'exec',
             '00000000-0000-0000-0000-00000000000c') $$,
  '42501', null, 'Membro comum não escreve o executor ao criar');

select throws_ok(
  $$ insert into tasks (space_id, title, verified_at, verified_by)
     values ('11111111-1111-1111-1111-111111111111', 'conf', now(),
             '00000000-0000-0000-0000-00000000000c') $$,
  '42501', null, 'Membro comum não cria tarefa já confirmada');

select lives_ok(
  $$ insert into tasks (id, space_id, title)
     values ('55555555-5555-5555-5555-555555555511',
             '11111111-1111-1111-1111-111111111111', 'Só título') $$,
  'Membro comum cria tarefa só com o título');

select is(
  (select points || '/' || status::text || '/' || coalesce(assignee_id::text, '-')
     from tasks where id = '55555555-5555-5555-5555-555555555511'),
  '0/todo/-',
  'A tarefa do membro nasce com 0 pontos, em todo e sem responsável (N7, 0021)');

select lives_ok(
  $$ insert into tasks (space_id, title, points, status)
     values ('11111111-1111-1111-1111-111111111111', 'defeito explícito', 10, 'todo') $$,
  'Membro comum pode repetir os valores por defeito');

-- Admin continua a poder definir pontos, responsável e estado
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok(
  $$ insert into tasks (id, space_id, title, points, assignee_id, planned_by)
     values ('55555555-5555-5555-5555-555555555512',
             '11111111-1111-1111-1111-111111111111', 'Admin', 40,
             '00000000-0000-0000-0000-00000000000b',
             '00000000-0000-0000-0000-00000000000a') $$,
  'Admin cria tarefa com pontos, responsável e planned_by');

select is(
  (select points from tasks where id = '55555555-5555-5555-5555-555555555512'),
  40, 'Os pontos escolhidos pelo admin ficam gravados');

-- Luma: o admin aprova e a RPC cria tarefas com pontos e responsável
insert into task_rules (id, space_id, title, points, recurrence, mode, fixed_user_id)
values ('77777777-7777-7777-7777-777777777701',
        '11111111-1111-1111-1111-111111111111', 'Regra Luma', 25, 'daily', 'fixed',
        '00000000-0000-0000-0000-00000000000b');

select lives_ok(
  $$ select luma_propose('11111111-1111-1111-1111-111111111111', current_date, current_date) $$,
  'Admin pede proposta da Luma');

select lives_ok(
  $$ select luma_approve((select id from luma_proposals
        where space_id = '11111111-1111-1111-1111-111111111111'
        order by created_at desc limit 1)) $$,
  'luma_approve continua a criar tarefas');

select is(
  (select count(*)::int from tasks
    where rule_id = '77777777-7777-7777-7777-777777777701'
      and points = 25
      and assignee_id = '00000000-0000-0000-0000-00000000000b'),
  1, 'A tarefa da Luma guarda pontos e responsável da regra');

select * from finish();
rollback;
