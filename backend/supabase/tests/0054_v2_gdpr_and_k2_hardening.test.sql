-- 0054: testes pgTAP do RGPD nas tabelas da 2.0 e do fecho do K2. A exportação
-- traz tudo o que a 2.0 guarda, sem dados de terceiros, apagar a conta não deixa
-- rasto da pessoa, e ninguém mexe nos materiais de uma tarefa confirmada.
begin;
create extension if not exists pgtap with schema extensions;
select plan(45);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-000000054' || lpad(n::text, 3, '0'))::uuid
$$;
create function pg_temp.id(p text) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-00054' || lpad(p, 7, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
grant execute on function pg_temp.pessoa(int), pg_temp.id(text), pg_temp.sou(int) to authenticated;

-- 1: Ana, dona da casa. 2: Bruno, admin. 3: Carla, membro. 4: Duarte, de fora.
-- 5: conta com o email por confirmar.
insert into auth.users (id, email, email_confirmed_at)
select pg_temp.pessoa(n), 'p' || n || '.54@test.pt', case when n <> 5 then now() end from generate_series(1, 5) n;
insert into spaces (id, name, created_by) values
  (pg_temp.id('a'), 'Casa', pg_temp.pessoa(1)), (pg_temp.id('b'), 'Casa de fora', pg_temp.pessoa(4));
insert into space_members (space_id, user_id, role) values
  (pg_temp.id('a'), pg_temp.pessoa(2), 'admin'), (pg_temp.id('a'), pg_temp.pessoa(3), 'member');

-- =========================================================================
-- 1. K2: materiais de uma tarefa confirmada
-- =========================================================================
insert into tasks (id, space_id, title, status, assignee_id, executed_by, created_by) values
  (pg_temp.id('71'), pg_temp.id('a'), 'Limpar cozinha', 'done', pg_temp.pessoa(3), pg_temp.pessoa(3), pg_temp.pessoa(3)),
  (pg_temp.id('72'), pg_temp.id('a'), 'Arrumar sala', 'todo', pg_temp.pessoa(3), null, pg_temp.pessoa(3));
select pg_temp.sou(3);
insert into task_supplies (id, task_id, space_id, name, is_missing) values
  (pg_temp.id('81'), pg_temp.id('71'), pg_temp.id('a'), 'Detergente', true),
  (pg_temp.id('82'), pg_temp.id('71'), pg_temp.id('a'), 'Esponja', false),
  (pg_temp.id('83'), pg_temp.id('72'), pg_temp.id('a'), 'Saco', false);
select pg_temp.sou(1);
select lives_ok($$ update task_supplies set quantity = 2 where id = pg_temp.id('82') $$, 'K2: antes de confirmar, os materiais mudam-se');
select verify_task(pg_temp.id('71'));

create function pg_temp.k2(quem text) returns setof text language plpgsql as $$
begin
  return next throws_ok($q$ insert into task_supplies (task_id, space_id, name) values (pg_temp.id('71'), pg_temp.id('a'), 'Luvas') $q$,
    '42501', 'A tarefa já foi confirmada. Reabre-a antes de mexer nos materiais', 'K2: ' || quem || ' não acrescenta um material');
  return next throws_ok($q$ update task_supplies set quantity = 9 where id = pg_temp.id('82') $q$, '42501', null, 'K2: ' || quem || ' não muda a quantidade');
  return next throws_ok($q$ update task_supplies set is_missing = true where id = pg_temp.id('82') $q$, '42501', null, 'K2: ' || quem || ' não marca em falta');
  return next throws_ok($q$ delete from task_supplies where id = pg_temp.id('82') $q$, '42501', null, 'K2: ' || quem || ' não apaga um material');
  return next throws_ok($q$ update task_supplies set task_id = pg_temp.id('72') where id = pg_temp.id('82') $q$, '42501', null, 'K2: ' || quem || ' não o passa para outra tarefa');
  return next throws_ok($q$ update task_supplies set task_id = pg_temp.id('71') where id = pg_temp.id('83') $q$, '42501', null, 'K2: ' || quem || ' não traz um de outra tarefa');
end $$;
grant execute on function pg_temp.k2(text) to authenticated;
select pg_temp.k2('a dona');
select pg_temp.sou(2);
select pg_temp.k2('outro admin');
select pg_temp.sou(3);
select pg_temp.k2('quem criou e fez a tarefa');
select results_eq($$ select name, quantity from task_supplies where task_id = pg_temp.id('71') order by name $$,
  $$ values ('Detergente', 1::numeric), ('Esponja', 2::numeric) $$, 'K2: os materiais ficaram como estavam');

select lives_ok($$ update task_supplies set quantity = 3 where id = pg_temp.id('83') $$, 'K2: numa tarefa por confirmar nada muda');
select lives_ok($$ update shopping_items set status = 'bought' where source_supply_id = pg_temp.id('81') $$, 'K2: o artigo em falta ainda se compra');
select is((select is_missing from task_supplies where id = pg_temp.id('81')), false, 'K2: e deixa de estar em falta');
select pg_temp.sou(1);
select lives_ok($$ update tasks set status = 'todo' where id = pg_temp.id('71') $$, 'K2: um admin reabre a tarefa');
select lives_ok($$ delete from task_supplies where id = pg_temp.id('82') $$, 'K2: e só então mexe nos materiais');

-- =========================================================================
-- 2. Exportar
-- =========================================================================
reset role;
insert into maintenance_items (id, space_id, title, every_count, notice_days, template_key, created_by) values
  (pg_temp.id('31'), pg_temp.id('a'), 'Caldeira', 12, 15, 'boiler', pg_temp.pessoa(1)),
  (pg_temp.id('32'), pg_temp.id('a'), 'Portão', 6, 7, null, pg_temp.pessoa(2));
insert into maintenance_proposals (item_id, due_on, status, reviewed_by, reviewed_at) values
  (pg_temp.id('32'), '2026-12-01', 'rejected', pg_temp.pessoa(1), now()),
  (pg_temp.id('31'), '2026-12-02', 'rejected', pg_temp.pessoa(2), now());
insert into member_availability (space_id, user_id, level) values
  (pg_temp.id('a'), pg_temp.pessoa(1), 'half'), (pg_temp.id('a'), pg_temp.pessoa(3), 'little');
insert into avatar_premium_items (key) values ('avatar-teste-54');
insert into person_unlocks (user_id, item_key) values (pg_temp.pessoa(1), 'avatar-teste-54');
insert into space_goals (space_id, goal_key, target, progress) values
  (pg_temp.id('a'), 'light_week', 10, 4), (pg_temp.id('b'), 'full_pantry', 15, 1);
insert into space_unlocks (space_id, item_key) values (pg_temp.id('a'), 'plant_daisy'), (pg_temp.id('b'), 'tool_board');
insert into space_animals (space_id, species, name) values (pg_temp.id('a'), 'cao', 'Bobi'), (pg_temp.id('b'), 'gato', 'Tareco');
insert into shopping_mutes (space_id, name) values (pg_temp.id('a'), 'Leite'), (pg_temp.id('b'), 'Café');
insert into child_profiles (id, space_id, name, created_by) values
  (pg_temp.id('c1'), pg_temp.id('a'), 'Rita', pg_temp.pessoa(1)), (pg_temp.id('c2'), pg_temp.id('a'), 'Tomás', pg_temp.pessoa(2));
insert into child_tasks (id, child_id, title, status, done_at, confirmed_at, confirmed_by) values
  (pg_temp.id('d1'), pg_temp.id('c1'), 'Livros', 'confirmed', now(), now(), pg_temp.pessoa(2)),
  (pg_temp.id('d2'), pg_temp.id('c2'), 'Brinquedos', 'confirmed', now(), now(), pg_temp.pessoa(1));
insert into edition_spaces (space_id, edition_key) values (pg_temp.id('a'), 'lumina_ava'), (pg_temp.id('b'), 'lumina_ava');
insert into edition_guests (edition_key, user_id) values ('lumina_ava', pg_temp.pessoa(1));
insert into edition_invites (edition_key, space_id, guest_name, email, code, invited_by, accepted_by, accepted_at) values
  ('lumina_ava', pg_temp.id('b'), 'Ana', 'p1.54@test.pt', 'AVAt541', pg_temp.pessoa(4), pg_temp.pessoa(1), now()),
  ('lumina_ava', pg_temp.id('a'), 'Vizinho', 'vizinho@test.pt', 'AVAt542', pg_temp.pessoa(1), null, null),
  ('lumina_ava', pg_temp.id('a'), 'Outro', 'outro@test.pt', 'AVAt543', pg_temp.pessoa(2), null, null),
  ('lumina_ava', pg_temp.id('a'), 'Duarte', 'p4.54@test.pt', 'AVAt544', pg_temp.pessoa(1), pg_temp.pessoa(4), now()),
  ('lumina_ava', pg_temp.id('b'), 'Carla', 'p3.54@test.pt', 'AVAt545', pg_temp.pessoa(4), null, null),
  ('lumina_ava', pg_temp.id('b'), 'Alguém', 'p5.54@test.pt', 'AVAt546', pg_temp.pessoa(4), null, null);

create function pg_temp.campo(p_seccao text, p_campo text) returns text language sql as $$
  select string_agg(x ->> p_campo, ', ' order by x ->> p_campo) from jsonb_array_elements(export_my_data() -> p_seccao) x
$$;
grant execute on function pg_temp.campo(text, text) to authenticated;

select pg_temp.sou(1);
select results_eq($$ select x ->> 'title', x ->> 'template_key', x ->> 'notice_days', x ->> 'points', x ->> 'active'
    from jsonb_array_elements(export_my_data() -> 'maintenance_items') x $$,
  $$ values ('Caldeira', 'boiler', '15', '10', 'true') $$, 'exportar: a manutenção que registou, completa');
select is(pg_temp.campo('maintenance_reviews', 'title'), 'Portão', 'exportar: só as propostas que a própria reviu');
select is(pg_temp.campo('availability', 'level'), 'half', 'exportar: só a sua disponibilidade');
select is(pg_temp.campo('unlocks', 'item_key'), 'avatar-teste-54', 'exportar: os seus desbloqueios');
select is(pg_temp.campo('child_profiles', 'name'), 'Rita', 'exportar: as crianças que registou, e não as outras');
select results_eq($$ select x from jsonb_array_elements(export_my_data() -> 'child_task_confirmations') x $$,
  $$ select jsonb_build_object('task_id', pg_temp.id('d2'), 'confirmed_at', now()) $$, 'exportar: o que confirmou, sem o nome nem o título');
select results_eq($$ select pg_temp.campo('space_goals', 'goal_key'), pg_temp.campo('space_goals', 'progress'), pg_temp.campo('space_unlocks', 'item_key'),
    pg_temp.campo('space_animals', 'name'), pg_temp.campo('shopping_mutes', 'name') $$,
  $$ values ('light_week', '4', 'plant_daisy', 'Bobi', 'Leite') $$, 'exportar: objetivos, peças, animais e compras silenciadas só dos seus espaços');
select is(jsonb_array_length(export_my_data() -> 'edition_invites_sent'), 2, 'exportar: os convites que fez');
select is(jsonb_array_length(export_my_data() -> 'edition_invites_received'), 0, 'exportar: um convite aceite já vem em special_editions');
select ok(export_my_data()::text !~ '(vizinho|outro|p[2-5]\.54)@test\.pt|Vizinho|AVAt54[2-6]|Tomás|Brinquedos',
  'exportar: sem nomes, emails nem códigos de terceiros');
select pg_temp.sou(3);
select results_eq($$ select x ->> 'guest_name', x ->> 'email', x ? 'code' from jsonb_array_elements(export_my_data() -> 'edition_invites_received') x $$,
  $$ values ('Carla', 'p3.54@test.pt', false) $$, 'exportar: o convite por aceitar chega a quem é dele, sem o código');
select pg_temp.sou(5);
select is(jsonb_array_length(export_my_data() -> 'edition_invites_received'), 0, 'exportar: com o email por confirmar, não se vê o convite');

-- Quem sai do espaço deixa de o levar
reset role;
savepoint sair;
delete from space_members where space_id = pg_temp.id('a') and user_id = pg_temp.pessoa(2);
select pg_temp.sou(2);
select is((select sum(jsonb_array_length(export_my_data() -> k))::int from unnest(array['maintenance_items', 'maintenance_reviews', 'space_goals',
    'space_unlocks', 'space_animals', 'shopping_mutes', 'edition_invites_sent', 'child_profiles', 'child_task_confirmations']) k), 0,
  'exportar: um ex-membro não leva nada do espaço');
rollback to savepoint sair;

-- =========================================================================
-- 3. Apagar a conta
-- =========================================================================
select pg_temp.sou(1);
select lives_ok($$ select delete_my_account() $$, 'apagar: a dona apaga a conta');
reset role;
-- Procura a pessoa em todas as linhas de todas as tabelas, incluindo as futuras
create function pg_temp.rasto(p_texto text) returns text language plpgsql as $$
declare t text; n int; r text := '';
begin
  for t in select tablename from pg_tables where schemaname = 'public' order by 1 loop
    execute format('select count(*) from public.%I x where to_jsonb(x)::text ilike %L', t, '%' || p_texto || '%') into n;
    if n > 0 then r := r || t || ' '; end if;
  end loop;
  return r;
end $$;
select is(pg_temp.rasto(pg_temp.pessoa(1)::text), '', 'apagar: nenhuma tabela guarda o número da pessoa');
select is(pg_temp.rasto('p1.54@test.pt'), '', 'apagar: nem o email');
select is(pg_temp.rasto('vizinho@test.pt'), '', 'apagar: sai o convite por aceitar que ela fez, com o email de um terceiro');
select is((select string_agg(code, ',' order by code) from edition_invites), 'AVAt543,AVAt544,AVAt545,AVAt546',
  'apagar: ficam os convites dos outros e o que já foi aceite');
select is((select count(*)::int from maintenance_items) + (select count(*)::int from child_profiles) + (select count(*)::int from space_goals where space_id = pg_temp.id('a')), 5,
  'apagar: o que é da casa fica com o outro admin');

-- =========================================================================
-- 4. Privilégios
-- =========================================================================
select is((select string_agg(p.proname, ',') from pg_proc p
    where p.oid in ('public.export_my_data()'::regprocedure, 'public.delete_my_account()'::regprocedure,
                    'public.remove_edition_invites_on_delete()'::regprocedure, 'public.guard_task_supply_verified()'::regprocedure)
      and (has_function_privilege('public', p.oid, 'execute') or has_function_privilege('anon', p.oid, 'execute')
           or (p.prorettype = 'trigger'::regtype and has_function_privilege('authenticated', p.oid, 'execute'))
           or not coalesce(p.proconfig, '{}') @> array['search_path=public, pg_temp'])),
  null, 'search_path fixo, nada para public nem anon, e triggers sem EXECUTE');

select * from finish();
rollback;
