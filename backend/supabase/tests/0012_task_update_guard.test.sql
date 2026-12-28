begin;
create extension if not exists pgtap with schema extensions;
select plan(23);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- A admin de Casa e de Outra; B e C membros comuns de Casa; B admin de Dele
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into spaces (id, name, created_by) values
  ('11111111-1111-1111-1111-111111111111', 'Casa', '00000000-0000-0000-0000-00000000000a'),
  ('11111111-1111-1111-1111-111111111112', 'Outra', '00000000-0000-0000-0000-00000000000a');
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into space_invites (space_id, token, invited_by) values
  ('11111111-1111-1111-1111-111111111111', 'tok-b', '00000000-0000-0000-0000-00000000000a'),
  ('11111111-1111-1111-1111-111111111111', 'tok-c', '00000000-0000-0000-0000-00000000000a');
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000b'); select accept_invite('tok-b');
insert into spaces (id, name, created_by) values
  ('11111111-1111-1111-1111-111111111113', 'Dele', '00000000-0000-0000-0000-00000000000b');
select pg_temp.login('00000000-0000-0000-0000-00000000000c'); select accept_invite('tok-c');
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into task_rules (id, space_id, title, recurrence, mode, fixed_user_id)
values ('77777777-7777-7777-7777-777777777701',
        '11111111-1111-1111-1111-111111111111', 'Regra', 'daily', 'fixed',
        '00000000-0000-0000-0000-00000000000b');

-- B cria duas tarefas (uma com prazo já passado)
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
insert into tasks (id, space_id, title) values
  ('55555555-5555-5555-5555-555555555521', '11111111-1111-1111-1111-111111111111', 'T1');
insert into tasks (id, space_id, title, due_at) values
  ('55555555-5555-5555-5555-555555555522', '11111111-1111-1111-1111-111111111111', 'T2',
   now() - interval '1 day');

-- Identidade da tarefa: membro comum não mexe
select throws_ok(
  $$ update tasks set space_id = '11111111-1111-1111-1111-111111111113'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Membro comum não passa a tarefa para outro espaço (mesmo onde é admin)');

select throws_ok(
  $$ update tasks set created_by = '00000000-0000-0000-0000-00000000000c'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Membro comum não muda quem criou');

select throws_ok(
  $$ update tasks set conceived_by = '00000000-0000-0000-0000-00000000000c'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Membro comum não muda quem concebeu');

select throws_ok(
  $$ update tasks set rule_id = '77777777-7777-7777-7777-777777777701'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Membro comum não liga a tarefa a uma regra');

select throws_ok(
  $$ update tasks set created_at = now() - interval '1 year'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Membro comum não muda a data de criação');

-- Numa tarefa por fazer, título, zona e prazo continuam editáveis
select lives_ok(
  $$ update tasks set title = 'T1 novo', due_at = now() + interval '2 days'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  'Membro comum muda título e prazo de uma tarefa por fazer');

-- Concluir ao mesmo tempo que empurra o prazo: recusado
select throws_ok(
  $$ update tasks set status = 'done', due_at = now() + interval '1 day'
      where id = '55555555-5555-5555-5555-555555555522' $$,
  '42501', null, 'Membro comum não muda o prazo no mesmo update em que conclui');

select lives_ok(
  $$ update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555555521' $$,
  'Membro comum conclui a tarefa');

-- Depois de concluída
select throws_ok(
  $$ update tasks set executed_by = '00000000-0000-0000-0000-00000000000c'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Membro comum não troca o executor');

select throws_ok(
  $$ update tasks set completed_at = now() - interval '5 days'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Membro comum não muda a data de conclusão');

select throws_ok(
  $$ update tasks set due_at = now() + interval '30 days'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Membro comum não muda o prazo de uma tarefa concluída');

select throws_ok(
  $$ update tasks set verified_at = now(), verified_by = '00000000-0000-0000-0000-00000000000b'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Membro comum não se confirma a si próprio por update');

-- C confirma pela RPC (membro comum, caminho permitido)
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select lives_ok(
  $$ select verify_task('55555555-5555-5555-5555-555555555521') $$,
  'verify_task continua a funcionar para um membro comum');

-- B tenta limpar a confirmação para receber os pontos outra vez
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ update tasks set verified_at = null, verified_by = null
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Membro comum não limpa a confirmação');

-- W3 (0021): reabrir uma tarefa confirmada só o admin
select throws_ok(
  $$ update tasks set status = 'todo' where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Membro comum já não reabre a tarefa confirmada (W3)');

-- O admin reabre e os pontos são estornados
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok(
  $$ update tasks set status = 'todo' where id = '55555555-5555-5555-5555-555555555521' $$,
  'Admin reabre a tarefa confirmada');

select is(
  (select coalesce(verified_at::text, '-') || '/' || coalesce(executed_by::text, '-')
     from tasks where id = '55555555-5555-5555-5555-555555555521'),
  '-/-', 'Reabrir limpa confirmação e executor (reset_verification)');

select is(
  (select sum(points)::int from points_events
    where task_id = '55555555-5555-5555-5555-555555555521'),
  0, 'Os pontos da confirmação foram estornados');

-- Concluir e confirmar outra vez
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select lives_ok(
  $$ update tasks set status = 'done' where id = '55555555-5555-5555-5555-555555555521' $$,
  'Membro comum volta a concluir');

-- Admin continua a poder corrigir executor e prazo de uma tarefa concluída
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok(
  $$ update tasks set executed_by = '00000000-0000-0000-0000-00000000000c',
                      due_at = now() + interval '3 days'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  'Admin corrige executor e prazo de uma tarefa concluída');

select is(
  (select executed_by from tasks where id = '55555555-5555-5555-5555-555555555521'),
  '00000000-0000-0000-0000-00000000000c'::uuid, 'A correção do admin fica gravada');

-- Mas ninguém muda uma tarefa de espaço nem de autor por update direto
select throws_ok(
  $$ update tasks set space_id = '11111111-1111-1111-1111-111111111112'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Admin dos dois espaços também não muda a tarefa de espaço');

select throws_ok(
  $$ update tasks set created_by = '00000000-0000-0000-0000-00000000000a'
      where id = '55555555-5555-5555-5555-555555555521' $$,
  '42501', null, 'Admin não muda quem criou a tarefa');

select * from finish();
rollback;
