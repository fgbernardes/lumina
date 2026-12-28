-- 0037: testes pgTAP para K1 (settlement_people) e K2 (guarda em task_supplies confirmadas)
begin;
create extension if not exists pgtap with schema extensions;
select plan(25);

create function pg_temp.sou(p text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub',
    '00000000-0000-0000-0000-0000000036'||p, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
grant execute on function pg_temp.sou(text) to authenticated;

-- 01 Ana (dona/admin), 02 Bruno (membro sem acesso a saldos),
-- 03 Carla (ex-membro com despesa paga por Bruno),
-- 04 Diogo (ex-membro com despesa so com Ana),
-- 05 Eva (ex-membro com acerto com Bruno),
-- 06 Fabio (ex-membro sem perfil, partilhou parte na mesma despesa que Bruno),
-- 07 Gina (fora do espaco).
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-000000003601', 'ana36@test.pt',   '{"display_name":"Ana"}'),
  ('00000000-0000-0000-0000-000000003602', 'bruno36@test.pt', '{"display_name":"Bruno"}'),
  ('00000000-0000-0000-0000-000000003603', 'carla36@test.pt', '{"display_name":"Carla"}'),
  ('00000000-0000-0000-0000-000000003604', 'diogo36@test.pt', '{"display_name":"Diogo"}'),
  ('00000000-0000-0000-0000-000000003605', 'eva36@test.pt',   '{"display_name":"Eva"}'),
  ('00000000-0000-0000-0000-000000003606', 'fabio36@test.pt', '{"display_name":"Fabio"}'),
  ('00000000-0000-0000-0000-000000003607', 'gina36@test.pt',  '{"display_name":"Gina"}');

insert into spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-00000036000a', 'Casa 36', '00000000-0000-0000-0000-000000003601');

insert into space_members (space_id, user_id, role, can_see_expenses) values
  ('00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003602', 'member', false),
  ('00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003603', 'member', true),
  ('00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003604', 'member', true),
  ('00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003605', 'member', true),
  ('00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003606', 'member', true);

-- Caso K1: Bruno paga despesa a meias com Carla; Carla sai sem nunca pagar
insert into expenses (id, space_id, title, amount_cents, paid_by, split, created_by) values
  ('00000000-0000-0000-0000-00000036e001', '00000000-0000-0000-0000-00000036000a', 'Luz', 2000,
   '00000000-0000-0000-0000-000000003602', 'equal', '00000000-0000-0000-0000-000000003602');
insert into expense_shares (expense_id, space_id, user_id, amount_cents) values
  ('00000000-0000-0000-0000-00000036e001', '00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003602', 1000),
  ('00000000-0000-0000-0000-00000036e001', '00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003603', 1000);

-- Despesa so entre Ana e Diogo (Bruno nao participa)
insert into expenses (id, space_id, title, amount_cents, paid_by, split, created_by) values
  ('00000000-0000-0000-0000-00000036e002', '00000000-0000-0000-0000-00000036000a', 'Agua', 1000,
   '00000000-0000-0000-0000-000000003601', 'equal', '00000000-0000-0000-0000-000000003601');
insert into expense_shares (expense_id, space_id, user_id, amount_cents) values
  ('00000000-0000-0000-0000-00000036e002', '00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003601', 500),
  ('00000000-0000-0000-0000-00000036e002', '00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003604', 500);

-- Despesa paga por Ana com partes de Bruno e Fabio (ambos tem parte na mesma despesa)
insert into expenses (id, space_id, title, amount_cents, paid_by, split, created_by) values
  ('00000000-0000-0000-0000-00000036e003', '00000000-0000-0000-0000-00000036000a', 'Internet', 3000,
   '00000000-0000-0000-0000-000000003601', 'equal', '00000000-0000-0000-0000-000000003601');
insert into expense_shares (expense_id, space_id, user_id, amount_cents) values
  ('00000000-0000-0000-0000-00000036e003', '00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003602', 1500),
  ('00000000-0000-0000-0000-00000036e003', '00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003606', 1500);

-- Acerto entre Eva e Bruno
insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
  ('00000000-0000-0000-0000-00000036000a', '00000000-0000-0000-0000-000000003605',
   '00000000-0000-0000-0000-000000003602', 500, '00000000-0000-0000-0000-000000003602');

-- Carla, Diogo, Eva e Fabio saem do espaco; Fabio perde o perfil (conta/perfil removido)
delete from space_members
 where space_id = '00000000-0000-0000-0000-00000036000a'
   and user_id in (
     '00000000-0000-0000-0000-000000003603',
     '00000000-0000-0000-0000-000000003604',
     '00000000-0000-0000-0000-000000003605',
     '00000000-0000-0000-0000-000000003606'
   );
delete from profiles where id = '00000000-0000-0000-0000-000000003606';

-- ===== K1: settlement_people =====
select pg_temp.sou('02');

select is(
  (select array_agg(id order by display_name nulls last, id)
     from public.settlement_people('00000000-0000-0000-0000-00000036000a')),
  array[
    '00000000-0000-0000-0000-000000003603',
    '00000000-0000-0000-0000-000000003605',
    '00000000-0000-0000-0000-000000003606'
  ]::uuid[],
  'K1: settlement_people so devolve ex-membros com contas comigo (inclui Carla, Eva e Fabio)'
);

select is(
  (select array_agg(display_name order by display_name nulls last, id)
     from public.settlement_people('00000000-0000-0000-0000-00000036000a')),
  array['Carla', 'Eva', null]::text[],
  'K1: settlement_people devolve display_name ordenado com nulls last e null sem perfil'
);

select ok(
  not exists (
    select 1 from public.settlement_people('00000000-0000-0000-0000-00000036000a')
     where id in (
       '00000000-0000-0000-0000-000000003601',
       '00000000-0000-0000-0000-000000003602',
       '00000000-0000-0000-0000-000000003604'
     )
  ),
  'K1: membros atuais e ex-membro sem contas comigo nao aparecem'
);

select pg_temp.sou('01');
select is(
  (select array_agg(id order by display_name nulls last, id)
     from public.settlement_people('00000000-0000-0000-0000-00000036000a')),
  array[
    '00000000-0000-0000-0000-000000003604',
    '00000000-0000-0000-0000-000000003606'
  ]::uuid[],
  'K1: Ana ve apenas Diogo e Fabio (ex-membros com contas com ela)'
);

select pg_temp.sou('07');
select throws_ok(
  $$select * from public.settlement_people('00000000-0000-0000-0000-00000036000a')$$,
  '42501', null,
  'K1: quem nao e membro nao recebe nomes'
);

reset role;
select is(
  (select array_agg(a.attname::text order by a.attnum)
     from pg_proc p
     join pg_namespace n on n.oid = p.pronamespace
     join lateral unnest(p.proargnames) with ordinality as a(attname, attnum) on true
    where n.nspname = 'public' and p.proname = 'settlement_people' and a.attnum > 1),
  array['id', 'display_name']::text[],
  'K1: settlement_people so devolve id e display_name, sem valores monetarios'
);

select ok(
  not has_function_privilege('public', 'public.settlement_people(uuid)', 'execute')
  and not has_function_privilege('anon', 'public.settlement_people(uuid)', 'execute'),
  'K1: public e anon nao tem EXECUTE em settlement_people'
);

select ok(
  has_function_privilege('authenticated', 'public.settlement_people(uuid)', 'execute'),
  'K1: authenticated tem EXECUTE em settlement_people'
);

select ok(
  coalesce((select proconfig from pg_proc where oid = 'public.settlement_people(uuid)'::regprocedure), '{}')
    @> array['search_path=public, pg_temp'],
  'K1: settlement_people tem search_path=public fixo'
);

-- ===== K2: guarda em task_supplies para tarefas confirmadas =====
-- T1: criada e atribuida a Bruno, com 3 materiais, depois confirmada por Ana
insert into tasks (id, space_id, title, status, assignee_id, executed_by, created_by) values
  ('00000000-0000-0000-0000-00000036a101', '00000000-0000-0000-0000-00000036000a',
   'Limpar cozinha', 'done', '00000000-0000-0000-0000-000000003602',
   '00000000-0000-0000-0000-000000003602', '00000000-0000-0000-0000-000000003602'),
  ('00000000-0000-0000-0000-00000036a102', '00000000-0000-0000-0000-00000036000a',
   'Arrumar sala', 'todo', '00000000-0000-0000-0000-000000003602',
   null, '00000000-0000-0000-0000-000000003602'),
  ('00000000-0000-0000-0000-00000036a103', '00000000-0000-0000-0000-00000036000a',
   'Limpar varanda', 'done', '00000000-0000-0000-0000-000000003602',
   '00000000-0000-0000-0000-000000003602', '00000000-0000-0000-0000-000000003602');

-- Materiais inseridos antes de confirmar
select pg_temp.sou('02');
insert into task_supplies (id, task_id, space_id, name, is_missing) values
  ('00000000-0000-0000-0000-00000036b001', '00000000-0000-0000-0000-00000036a101', '00000000-0000-0000-0000-00000036000a', 'Detergente', true),
  ('00000000-0000-0000-0000-00000036b002', '00000000-0000-0000-0000-00000036a101', '00000000-0000-0000-0000-00000036000a', 'Pano', true),
  ('00000000-0000-0000-0000-00000036b003', '00000000-0000-0000-0000-00000036a101', '00000000-0000-0000-0000-00000036000a', 'Esponja', false),
  ('00000000-0000-0000-0000-00000036b004', '00000000-0000-0000-0000-00000036a103', '00000000-0000-0000-0000-00000036000a', 'Vassoura', false);

-- Ana (admin) confirma T1 e T3
select pg_temp.sou('01');
select public.verify_task('00000000-0000-0000-0000-00000036a101');
select public.verify_task('00000000-0000-0000-0000-00000036a103');

-- Bruno (criador e responsavel, nao admin) tenta mexer em materiais da tarefa confirmada T1
select pg_temp.sou('02');
select throws_ok(
  $$insert into task_supplies (task_id, space_id, name, is_missing)
    values ('00000000-0000-0000-0000-00000036a101', '00000000-0000-0000-0000-00000036000a', 'Luvas', false)$$,
  '42501', null,
  'K2: quem criou nao acrescenta materiais a uma tarefa confirmada'
);

select throws_ok(
  $$update task_supplies set quantity = 2 where id = '00000000-0000-0000-0000-00000036b003'$$,
  '42501', null,
  'K2: quem criou nao altera materiais de uma tarefa confirmada'
);

select throws_ok(
  $$delete from task_supplies where id = '00000000-0000-0000-0000-00000036b003'$$,
  '42501', null,
  'K2: quem criou nao apaga materiais de uma tarefa confirmada'
);

-- Tarefa nao confirmada T2 continua editavel pelo criador
select lives_ok(
  $$insert into task_supplies (id, task_id, space_id, name, is_missing)
    values ('00000000-0000-0000-0000-00000036b010', '00000000-0000-0000-0000-00000036a102', '00000000-0000-0000-0000-00000036000a', 'Saco', false)$$,
  'K2: criador acrescenta material numa tarefa ainda nao confirmada'
);
select lives_ok(
  $$update task_supplies set quantity = 3 where id = '00000000-0000-0000-0000-00000036b010'$$,
  'K2: criador altera material numa tarefa ainda nao confirmada'
);
select lives_ok(
  $$delete from task_supplies where id = '00000000-0000-0000-0000-00000036b010'$$,
  'K2: criador apaga material numa tarefa ainda nao confirmada'
);

-- Sincronizacao compras -> materiais numa tarefa confirmada (como membro nao admin!)
select lives_ok(
  $$update shopping_items set status = 'bought'
     where source_supply_id = '00000000-0000-0000-0000-00000036b001'$$,
  'K2: membro nao admin pode comprar o artigo ligado a tarefa confirmada'
);
select is(
  (select is_missing from task_supplies where id = '00000000-0000-0000-0000-00000036b001'),
  false,
  'K2: comprar o artigo continua a tirar o Em falta numa tarefa confirmada'
);

select lives_ok(
  $$update shopping_items set status = 'cancelled'
     where source_supply_id = '00000000-0000-0000-0000-00000036b002'$$,
  'K2: membro nao admin pode cancelar o artigo ligado a tarefa confirmada'
);
select is(
  (select is_missing from task_supplies where id = '00000000-0000-0000-0000-00000036b002'),
  false,
  'K2: cancelar o artigo continua a tirar o Em falta numa tarefa confirmada'
);

-- Admin continua a poder acrescentar, alterar e apagar materiais numa tarefa confirmada
select pg_temp.sou('01');
select lives_ok(
  $$insert into task_supplies (id, task_id, space_id, name, is_missing)
    values ('00000000-0000-0000-0000-00000036b020', '00000000-0000-0000-0000-00000036a101', '00000000-0000-0000-0000-00000036000a', 'Lixivia', false)$$,
  'K2: admin continua a poder acrescentar material numa tarefa confirmada'
);
select lives_ok(
  $$update task_supplies set quantity = 2 where id = '00000000-0000-0000-0000-00000036b020'$$,
  'K2: admin continua a poder alterar material numa tarefa confirmada'
);
select lives_ok(
  $$delete from task_supplies where id = '00000000-0000-0000-0000-00000036b020'$$,
  'K2: admin continua a poder apagar material numa tarefa confirmada'
);

-- Cascata ao apagar tarefa confirmada e ao apagar espaco com tarefa confirmada e materiais
select lives_ok(
  $$delete from tasks where id = '00000000-0000-0000-0000-00000036a101'$$,
  'K2: apagar tarefa confirmada com materiais em cascata continua a funcionar'
);
select lives_ok(
  $$delete from spaces where id = '00000000-0000-0000-0000-00000036000a'$$,
  'K2: apagar espaco com tarefa confirmada e materiais em cascata continua a funcionar'
);

-- Seguranca da funcao de trigger
reset role;
select ok(
  not has_function_privilege('public', 'public.guard_task_supply_verified()', 'execute')
  and not has_function_privilege('anon', 'public.guard_task_supply_verified()', 'execute')
  and not has_function_privilege('authenticated', 'public.guard_task_supply_verified()', 'execute')
  and coalesce((select proconfig from pg_proc where oid = 'public.guard_task_supply_verified()'::regprocedure), '{}')
    @> array['search_path=public, pg_temp'],
  'K2: guard_task_supply_verified tem search_path=public e zero EXECUTE para public/anon/authenticated'
);

select * from finish();
rollback;
