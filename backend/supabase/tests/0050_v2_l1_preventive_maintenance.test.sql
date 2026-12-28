-- 0050: testes pgTAP da manutenção preventiva. Um item vencido dá uma proposta, e
-- nunca uma tarefa sem um admin aceitar. Confirmar a tarefa calcula o prazo seguinte.
begin;
create extension if not exists pgtap with schema extensions;
select plan(45);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-000000050' || lpad(n::text, 3, '0'))::uuid
$$;
create function pg_temp.id(p text) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-00050' || lpad(p, 7, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
grant execute on function pg_temp.pessoa(int), pg_temp.id(text), pg_temp.sou(int) to authenticated;
create function pg_temp.hoje() returns date language sql stable as $$ select (now() at time zone 'Europe/Lisbon')::date $$;
grant execute on function pg_temp.hoje() to authenticated;

-- 1 e 2: admins da casa. 3: membro. 4: de fora.
insert into auth.users (id, email) select pg_temp.pessoa(n), 'p' || n || '.50@test.pt' from generate_series(1, 4) n;
insert into spaces (id, name, created_by) values
  (pg_temp.id('a'), 'Casa 50', pg_temp.pessoa(1)), (pg_temp.id('b'), 'Casa de fora', pg_temp.pessoa(4));
insert into space_members (space_id, user_id, role) values
  (pg_temp.id('a'), pg_temp.pessoa(2), 'admin'), (pg_temp.id('a'), pg_temp.pessoa(3), 'member');
insert into floorplans (id, space_id) values (pg_temp.id('fa'), pg_temp.id('a')), (pg_temp.id('fb'), pg_temp.id('b'));
insert into zones (id, floorplan_id, space_id, name, x, y, width, height) values
  (pg_temp.id('c1'), pg_temp.id('fa'), pg_temp.id('a'), 'Cozinha', 0, 0, 2, 2),
  (pg_temp.id('c2'), pg_temp.id('fb'), pg_temp.id('b'), 'Cozinha', 0, 0, 2, 2);

-- =========================================================================
-- 1. Modelos e itens
-- =========================================================================
select pg_temp.sou(1);
select results_eq($$ select space_kind::text, count(*)::int from maintenance_catalog group by 1 order by 1 $$,
  $$ values ('garage', 4), ('house', 4), ('warehouse', 4) $$, 'há modelos para a casa, a garagem e o armazém');
select lives_ok($$ insert into maintenance_items (id, space_id, zone_id, template_key, title, every_count, last_done_on) values
  (pg_temp.id('1'), pg_temp.id('a'), pg_temp.id('c1'), 'hood_filters', 'Filtros do exaustor', 3, '2026-01-31') $$, 'um admin cria um item');
select results_eq($$ select next_due_on, created_by from maintenance_items $$,
  $$ select '2026-04-30'::date, pg_temp.pessoa(1) $$, 'o prazo sai da última vez mais o intervalo, mesmo no fim do mês');
update maintenance_items set every_count = 2, every_unit = 'week';
select is((select next_due_on from maintenance_items), '2026-02-14'::date, 'o intervalo muda-se, e o prazo acompanha');
update maintenance_items set title = 'Filtros';
select results_eq($$ select next_due_on, last_done_on, every_count, zone_id from maintenance_items $$,
  $$ select '2026-02-14'::date, '2026-01-31'::date, 2, pg_temp.id('c1') $$, 'o que não veio no pedido fica igual');
update maintenance_items set next_due_on = '2026-03-01';
select is((select next_due_on from maintenance_items), '2026-03-01'::date, 'também se escolhe um prazo à mão');
insert into maintenance_items (id, space_id, title, every_count) values (pg_temp.id('2'), pg_temp.id('a'), 'Caldeira', 12);
select is((select next_due_on from maintenance_items where id = pg_temp.id('2')), pg_temp.hoje(), 'um item nunca feito fica para hoje');
insert into maintenance_items (id, space_id, title, every_count, last_done_on) values
  (pg_temp.id('3'), pg_temp.id('a'), 'Detetor de fumo', 6, pg_temp.hoje());
insert into maintenance_items (id, space_id, title, every_count, every_unit, last_done_on) values
  (pg_temp.id('4'), pg_temp.id('a'), 'Pilhas', 10, 'day', pg_temp.hoje() - 3);
select throws_ok($$ update maintenance_items set last_done_on = pg_temp.hoje() + 1 $$, '22023', null, 'a última vez não é no futuro');
select throws_ok($$ update maintenance_items set zone_id = pg_temp.id('c2') $$, '22023', null, 'nem numa divisão de outra casa');
select throws_ok($$ update maintenance_items set space_id = pg_temp.id('b') $$, '42501', null, 'um item não muda de espaço');
select throws_ok($$ insert into maintenance_items (space_id, title, every_count) values (pg_temp.id('b'), 'X', 1) $$, '42501', null,
  'nem se cria no espaço dos outros');

select pg_temp.sou(3);
select is((select count(*)::int from maintenance_items), 4, 'um membro vê o que há para manter');
select throws_ok($$ insert into maintenance_items (space_id, title, every_count) values (pg_temp.id('a'), 'X', 1) $$, '42501', null, 'mas não cria');
with x as (update maintenance_items set title = 'X' returning 1) select is((select count(*)::int from x), 0, 'nem muda');
with x as (delete from maintenance_items returning 1) select is((select count(*)::int from x), 0, 'nem apaga');

-- =========================================================================
-- 2. Ao abrir a app: propostas, e nenhuma tarefa
-- =========================================================================
select is(refresh_maintenance(pg_temp.id('a')), 3, 'qualquer membro, ao abrir a app, faz a conta: dois vencidos e um a 7 dias');
select is(refresh_maintenance(pg_temp.id('a')), 0, 'abrir outra vez não repete');
select is_empty($$ select 1 from maintenance_proposals $$, 'as propostas são só para os admins');
select throws_ok($$ insert into maintenance_proposals (item_id, due_on) values (pg_temp.id('3'), '2026-01-01') $$, '42501', null, 'ninguém as escreve à mão');
select throws_ok($$ select accept_maintenance(gen_random_uuid()) $$, '42501', null, 'uma proposta que não existe');
select pg_temp.sou(4);
select throws_ok($$ select refresh_maintenance(pg_temp.id('a')) $$, '42501', null, 'quem é de fora não faz a conta');
select is_empty($$ select 1 from maintenance_items $$, 'nem vê os itens');

select pg_temp.sou(2);
select set_eq($$ select item_id, due_on from maintenance_proposals where status = 'pending' $$,
  $$ values (pg_temp.id('1'), '2026-03-01'::date), (pg_temp.id('2'), pg_temp.hoje()), (pg_temp.id('4'), pg_temp.hoje() + 7) $$,
  'o admin vê as três, com o prazo de cada uma');
select is((select count(*)::int from tasks), 0, 'e não nasceu nenhuma tarefa');

-- Guarda os ids, para experimentar como membro
select set_config('teste.p1', (select id::text from maintenance_proposals where item_id = pg_temp.id('1')), true);
select set_config('teste.p2', (select id::text from maintenance_proposals where item_id = pg_temp.id('2')), true);
select pg_temp.sou(3);
select throws_ok($$ select accept_maintenance(current_setting('teste.p1')::uuid) $$, '42501', null, 'um membro não aceita');
select throws_ok($$ select skip_maintenance(current_setting('teste.p1')::uuid) $$, '42501', null, 'nem salta');

-- =========================================================================
-- 3. Aceitar, fazer e confirmar
-- =========================================================================
select pg_temp.sou(2);
select throws_ok($$ select accept_maintenance(current_setting('teste.p1')::uuid, pg_temp.pessoa(4)) $$, 'P0001', null, 'não se dá a tarefa a quem é de fora');
select lives_ok($$ select set_config('teste.t1', accept_maintenance(current_setting('teste.p1')::uuid, pg_temp.pessoa(3))::text, true) $$, 'um admin aceita');
select results_eq($$ select title, zone_id, assignee_id, conceived_by, planned_by, due_at from tasks $$,
  $$ select 'Filtros', pg_temp.id('c1'), pg_temp.pessoa(3), pg_temp.pessoa(1), pg_temp.pessoa(2),
            (pg_temp.hoje() + time '20:00') at time zone 'Europe/Lisbon' $$,
  'nasce a tarefa, com quem a pensou, quem a planeou e um prazo que ainda não passou');
select throws_ok($$ select accept_maintenance(current_setting('teste.p1')::uuid) $$, 'PT409', null, 'aceitar outra vez não cria outra');
select is(refresh_maintenance(pg_temp.id('a')), 0, 'com a tarefa por fazer, não há proposta nova');
select pg_temp.sou(3);
update tasks set status = 'done' where id = current_setting('teste.t1')::uuid;
select is((select last_done_on from maintenance_items where id = pg_temp.id('1')), '2026-01-31'::date, 'feita mas por confirmar, o prazo não mexe');
select is(refresh_maintenance(pg_temp.id('a')), 0, 'nem aparece outra proposta');
select pg_temp.sou(1);
select verify_task(current_setting('teste.t1')::uuid);
select results_eq($$ select last_done_on, next_due_on from maintenance_items where id = pg_temp.id('1') $$,
  $$ select pg_temp.hoje(), pg_temp.hoje() + 14 $$, 'ao confirmar, o prazo seguinte calcula-se sozinho');
select is(refresh_maintenance(pg_temp.id('a')), 0, 'e só volta a avisar quando se aproximar');

-- Se a tarefa for apagada, o item não fica esquecido
update maintenance_items set next_due_on = pg_temp.hoje() where id = pg_temp.id('1');
select refresh_maintenance(pg_temp.id('a'));
select set_config('teste.t2', accept_maintenance((select id from maintenance_proposals where item_id = pg_temp.id('1') and status = 'pending'))::text, true);
delete from tasks where id = current_setting('teste.t2')::uuid;
select is(refresh_maintenance(pg_temp.id('a')), 1, 'apagar a tarefa faz a proposta voltar');

-- =========================================================================
-- 4. Saltar, parar e registar à mão
-- =========================================================================
select throws_ok($$ select skip_maintenance(current_setting('teste.p2')::uuid, pg_temp.hoje()) $$, '22023', null, 'saltar para hoje não é saltar');
select is(skip_maintenance(current_setting('teste.p2')::uuid), (pg_temp.hoje() + interval '12 months')::date, 'saltar passa para o intervalo seguinte');
select is((select last_done_on from maintenance_items where id = pg_temp.id('2')), null, 'sem dizer que foi feito');
select throws_ok($$ select skip_maintenance(current_setting('teste.p2')::uuid) $$, 'PT409', null, 'não se salta duas vezes');
update maintenance_items set last_done_on = pg_temp.hoje() where id = pg_temp.id('1');
select is_empty($$ select 1 from maintenance_proposals where item_id = pg_temp.id('1') and status = 'pending'
                     and due_on <> (select next_due_on from maintenance_items where id = pg_temp.id('1')) $$,
  'registar à mão que já foi feito tira a proposta antiga');
update maintenance_items set active = false where id = pg_temp.id('4');
select is_empty($$ select 1 from maintenance_proposals where item_id = pg_temp.id('4') $$, 'parar um item tira o aviso');
select is(refresh_maintenance(pg_temp.id('a')), 0, 'e um item parado não volta a avisar');

-- Uma tarefa que não é de manutenção continua como na app 1.0
reset role;
insert into tasks (id, space_id, title, status, executed_by, created_by) values
  (pg_temp.id('d1'), pg_temp.id('a'), 'Varrer', 'done', pg_temp.pessoa(3), pg_temp.pessoa(3));
create temp table itens_antes on commit drop as select * from maintenance_items;
select pg_temp.sou(1);
select lives_ok($$ select verify_task(pg_temp.id('d1')) $$, 'confirma-se uma tarefa normal como sempre');
reset role;
select set_eq($$ select * from maintenance_items $$, $$ select * from itens_antes $$, 'e nenhum prazo mexe');

select * from finish();
rollback;
