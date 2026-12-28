-- 0025: R-01 k (S1, S2 e S5: saída de membros, convites, tarefas, Luma e materiais)
-- Testes escritos primeiro (TDD de segurança) com os nomes do ROADMAP e da auditoria de 13/12.
begin;
create extension if not exists pgtap with schema extensions;
select plan(19);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000025a1', 'a25@test.pt'),
  ('00000000-0000-0000-0000-0000000025b1', 'b25@test.pt'),
  ('00000000-0000-0000-0000-0000000025c1', 'c25@test.pt'),
  ('00000000-0000-0000-0000-0000000025d1', 'd25@test.pt'),
  ('00000000-0000-0000-0000-0000000025e1', 'e25@test.pt'),
  ('00000000-0000-0000-0000-0000000025f1', 'f25@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Espaço principal: A (owner/admin), E (admin convidado), B (membro), C (membro)
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-000000002501', 'Casa R01k', '00000000-0000-0000-0000-0000000025a1');
insert into public.space_members (space_id, user_id, role, relationship, can_see_others_tasks) values
  ('00000000-0000-0000-0000-000000002501', '00000000-0000-0000-0000-0000000025e1', 'admin', 'other', true),
  ('00000000-0000-0000-0000-000000002501', '00000000-0000-0000-0000-0000000025b1', 'member', 'other', true),
  ('00000000-0000-0000-0000-000000002501', '00000000-0000-0000-0000-0000000025c1', 'member', 'other', true);

-- =========================================================================
-- S1: convites pendentes quando um admin sai ou é despromovido
-- =========================================================================
-- E cria um convite de admin e A cria outro convite de membro
select pg_temp.login('00000000-0000-0000-0000-0000000025e1');
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into public.space_invites (id, space_id, token, role, invited_by)
  values ('00000000-0000-0000-0000-000000002511', '00000000-0000-0000-0000-000000002501', 'tok-e-admin', 'admin', '00000000-0000-0000-0000-0000000025e1');
set local role authenticated;

select pg_temp.login('00000000-0000-0000-0000-0000000025a1');
reset role;
insert into public.space_invites (id, space_id, token, role, invited_by)
  values ('00000000-0000-0000-0000-000000002512', '00000000-0000-0000-0000-000000002501', 'tok-a-member', 'member', '00000000-0000-0000-0000-0000000025a1');
set local role authenticated;

-- A remove o admin E do espaço
delete from public.space_members
 where space_id = '00000000-0000-0000-0000-000000002501'
   and user_id = '00000000-0000-0000-0000-0000000025e1';

-- E tenta voltar com o convite que criou
select pg_temp.login('00000000-0000-0000-0000-0000000025e1');
select throws_ok(
  $$select public.accept_invite('tok-e-admin')$$,
  'P0001', 'Convite inválido ou expirado',
  'Admin removido não volta com um convite que criou'
);

-- D tenta usar o convite criado por A antes de E ser removido (também caducou)
select pg_temp.login('00000000-0000-0000-0000-0000000025d1');
select throws_ok(
  $$select public.accept_invite('tok-a-member')$$,
  'P0001', 'Convite inválido ou expirado',
  'Convite de outro admin caduca quando um admin é removido'
);

-- Defesa em profundidade no accept_invite: mesmo se expires_at for no futuro,
-- um convite cujo autor já não é admin é recusado
reset role;
delete from public.space_members
 where space_id = '00000000-0000-0000-0000-000000002501'
   and user_id in ('00000000-0000-0000-0000-0000000025e1', '00000000-0000-0000-0000-0000000025d1');
insert into public.space_invites (id, space_id, token, role, invited_by, expires_at)
  values ('00000000-0000-0000-0000-000000002515', '00000000-0000-0000-0000-000000002501', 'tok-e-admin-future', 'admin', '00000000-0000-0000-0000-0000000025e1', now() + interval '1 day');

select pg_temp.login('00000000-0000-0000-0000-0000000025d1');
select throws_ok(
  $$select public.accept_invite('tok-e-admin-future')$$,
  'P0001', 'Convite inválido ou expirado',
  'accept_invite exige que quem convidou continue admin'
);

-- Despromoção de admin também faz caducar convites pendentes
reset role;
delete from public.space_members
 where space_id = '00000000-0000-0000-0000-000000002501'
   and user_id = '00000000-0000-0000-0000-0000000025d1';
insert into public.space_members (space_id, user_id, role, relationship)
  values ('00000000-0000-0000-0000-000000002501', '00000000-0000-0000-0000-0000000025e1', 'admin', 'other')
  on conflict (space_id, user_id) do update set role = 'admin';

select pg_temp.login('00000000-0000-0000-0000-0000000025a1');
reset role;
insert into public.space_invites (id, space_id, token, role, invited_by)
  values ('00000000-0000-0000-0000-000000002513', '00000000-0000-0000-0000-000000002501', 'tok-before-demote', 'member', '00000000-0000-0000-0000-0000000025a1');
set local role authenticated;

update public.space_members set role = 'member'
 where space_id = '00000000-0000-0000-0000-000000002501'
   and user_id = '00000000-0000-0000-0000-0000000025e1';

select pg_temp.login('00000000-0000-0000-0000-0000000025d1');
select throws_ok(
  $$select public.accept_invite('tok-before-demote')$$,
  'P0001', 'Convite inválido ou expirado',
  'Convite pendente caduca quando um admin é despromovido'
);

-- Saída de um membro comum NÃO mexe nos convites pendentes
select pg_temp.login('00000000-0000-0000-0000-0000000025a1');
reset role;
insert into public.space_invites (id, space_id, token, role, invited_by)
  values ('00000000-0000-0000-0000-000000002514', '00000000-0000-0000-0000-000000002501', 'tok-after-member-leave', 'member', '00000000-0000-0000-0000-0000000025a1');
set local role authenticated;

-- E agora é membro comum e sai por si próprio
select pg_temp.login('00000000-0000-0000-0000-0000000025e1');
delete from public.space_members
 where space_id = '00000000-0000-0000-0000-000000002501'
   and user_id = '00000000-0000-0000-0000-0000000025e1';

select pg_temp.login('00000000-0000-0000-0000-0000000025f1');
select lives_ok(
  $$select public.accept_invite('tok-after-member-leave')$$,
  'Saída de um membro comum não mexe nos convites'
);

-- =========================================================================
-- S2: saída de membro limpa tarefas abertas e propostas pendentes da Luma
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000025a1');

-- Tarefa aberta (todo) atribuída a B
insert into public.tasks (id, space_id, title, assignee_id, points, created_by)
  values ('00000000-0000-0000-0000-000000002521', '00000000-0000-0000-0000-000000002501', 'Varrer sala', '00000000-0000-0000-0000-0000000025b1', 10, '00000000-0000-0000-0000-0000000025a1');

-- Tarefa em curso (in_progress) atribuída a B
insert into public.tasks (id, space_id, title, status, assignee_id, points, created_by)
  values ('00000000-0000-0000-0000-000000002522', '00000000-0000-0000-0000-000000002501', 'Arrumar garagem', 'in_progress', '00000000-0000-0000-0000-0000000025b1', 10, '00000000-0000-0000-0000-0000000025a1');

-- Tarefa concluída por B (para C confirmar e A reabrir depois de B sair)
insert into public.tasks (id, space_id, title, assignee_id, points, created_by)
  values ('00000000-0000-0000-0000-000000002523', '00000000-0000-0000-0000-000000002501', 'Lavar loiça', '00000000-0000-0000-0000-0000000025b1', 10, '00000000-0000-0000-0000-0000000025a1');

select pg_temp.login('00000000-0000-0000-0000-0000000025b1');
update public.tasks set status = 'done'
 where id = '00000000-0000-0000-0000-000000002523';

-- Regra da Luma em rotação com B e C, e proposta pendente gerada
select pg_temp.login('00000000-0000-0000-0000-0000000025a1');
insert into public.task_rules (id, space_id, title, mode, recurrence, points, conceived_by)
  values ('00000000-0000-0000-0000-000000002531', '00000000-0000-0000-0000-000000002501', 'Levar lixo', 'rotation', 'daily', 5, '00000000-0000-0000-0000-0000000025a1');
insert into public.task_rule_members (rule_id, user_id, position) values
  ('00000000-0000-0000-0000-000000002531', '00000000-0000-0000-0000-0000000025b1', 0),
  ('00000000-0000-0000-0000-000000002531', '00000000-0000-0000-0000-0000000025c1', 1);

reset role;
insert into public.luma_proposals (id, space_id, period_start, period_end, status)
  values ('00000000-0000-0000-0000-000000002541', '00000000-0000-0000-0000-000000002501', current_date, current_date + 2, 'pending');
insert into public.luma_proposal_items (proposal_id, rule_id, assignee_id, due_at) values
  ('00000000-0000-0000-0000-000000002541', '00000000-0000-0000-0000-000000002531', '00000000-0000-0000-0000-0000000025b1', now() + interval '1 day'),
  ('00000000-0000-0000-0000-000000002541', '00000000-0000-0000-0000-000000002531', '00000000-0000-0000-0000-0000000025c1', now() + interval '2 days');

-- B (membro comum) sai por iniciativa própria
select pg_temp.login('00000000-0000-0000-0000-0000000025b1');
select lives_ok(
  $$delete from public.space_members
     where space_id = '00000000-0000-0000-0000-000000002501'
       and user_id = '00000000-0000-0000-0000-0000000025b1'$$,
  'Membro comum sai com tarefas abertas sem erro em guard_task_update'
);

reset role;
select is(
  (select assignee_id from public.tasks where id = '00000000-0000-0000-0000-000000002521'),
  null::uuid,
  'Depois de B sair, a tarefa aberta fica sem responsável'
);

select is(
  (select assignee_id from public.tasks where id = '00000000-0000-0000-0000-000000002522'),
  null::uuid,
  'Depois de B sair, a tarefa em curso fica sem responsável'
);

-- Admin edita título e cancela tarefa antiga de B
select pg_temp.login('00000000-0000-0000-0000-0000000025a1');
select lives_ok(
  $$update public.tasks set title = 'Varrer sala grande'
     where id = '00000000-0000-0000-0000-000000002521'$$,
  'Admin muda título da tarefa antiga de quem saiu'
);

select lives_ok(
  $$update public.tasks set status = 'cancelled'
     where id = '00000000-0000-0000-0000-000000002521'$$,
  'Admin cancela tarefa antiga de quem saiu'
);

-- C confirma tarefa concluída por B
select pg_temp.login('00000000-0000-0000-0000-0000000025c1');
select lives_ok(
  $$select public.verify_task('00000000-0000-0000-0000-000000002523')$$,
  'C confirma tarefa concluída por quem saiu'
);

-- Admin reabre tarefa de quem saiu
select pg_temp.login('00000000-0000-0000-0000-0000000025a1');
select lives_ok(
  $$update public.tasks set status = 'todo'
     where id = '00000000-0000-0000-0000-000000002523'$$,
  'Admin reabre tarefa de quem saiu'
);

-- Itens de B saíram da proposta pendente e luma_approve cria só para C
reset role;
select is(
  (select count(*)::int from public.luma_proposal_items
    where proposal_id = '00000000-0000-0000-0000-000000002541'
      and assignee_id = '00000000-0000-0000-0000-0000000025b1'),
  0,
  'Itens de quem saiu são removidos das propostas pendentes da Luma'
);

select pg_temp.login('00000000-0000-0000-0000-0000000025a1');
select is(
  public.luma_approve('00000000-0000-0000-0000-000000002541'),
  1,
  'luma_approve passa e não cria tarefas para quem saiu'
);

-- =========================================================================
-- S5: material que volta a faltar depois de comprado volta a needed
-- =========================================================================
insert into public.task_supplies (id, task_id, space_id, name, is_missing)
  values ('00000000-0000-0000-0000-000000002551', '00000000-0000-0000-0000-000000002522', '00000000-0000-0000-0000-000000002501', 'Tinta', true);

-- Marcar o item de compras como comprado (limpa is_missing no material)
update public.shopping_items set status = 'bought'
 where source_supply_id = '00000000-0000-0000-0000-000000002551';

-- Voltar a marcar o material em falta
update public.task_supplies set is_missing = true
 where id = '00000000-0000-0000-0000-000000002551';

select is(
  (select status::text from public.shopping_items where source_supply_id = '00000000-0000-0000-0000-000000002551'),
  'needed',
  'Remarcar depois de comprado volta a needed'
);

select ok(
  (select bought_at is null and bought_by is null
     from public.shopping_items where source_supply_id = '00000000-0000-0000-0000-000000002551'),
  'Remarcar depois de comprado limpa bought_at e bought_by'
);

-- =========================================================================
-- S3 / Decisão 29 + privilégios das funções de trigger
-- =========================================================================
reset role;
insert into public.space_members (space_id, user_id, role, relationship)
  values ('00000000-0000-0000-0000-000000002501', '00000000-0000-0000-0000-0000000025d1', 'admin', 'other')
  on conflict (space_id, user_id) do update set role = 'admin';

select pg_temp.login('00000000-0000-0000-0000-0000000025d1');
select throws_ok(
  $$delete from public.space_members
     where space_id = '00000000-0000-0000-0000-000000002501'
       and user_id = '00000000-0000-0000-0000-0000000025a1'$$,
  '42501', null,
  'Admin não remove o owner'
);

select throws_ok(
  $$update public.space_members set role = 'member'
     where space_id = '00000000-0000-0000-0000-000000002501'
       and user_id = '00000000-0000-0000-0000-0000000025a1'$$,
  '42501', null,
  'Admin não despromove o owner'
);
reset role;

select ok(
  not has_function_privilege('authenticated', 'public.expire_invites_on_admin_leave()', 'execute')
  and not has_function_privilege('anon', 'public.expire_invites_on_admin_leave()', 'execute'),
  'Trigger expire_invites_on_admin_leave não tem EXECUTE para authenticated nem anon'
);

select * from finish();
rollback;
