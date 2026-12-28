-- 0052: testes pgTAP das compras sugeridas. Não sugere com menos de 3 compras, compara
-- nomes sem maiúsculas nem acentos e não revela despesas a quem não as vê.
begin;
create extension if not exists pgtap with schema extensions;
select plan(31);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-000000052' || lpad(n::text, 3, '0'))::uuid
$$;
create function pg_temp.id(p text) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-00052' || lpad(p, 7, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
grant execute on function pg_temp.pessoa(int), pg_temp.id(text), pg_temp.sou(int) to authenticated;
-- 1: admin. 2: membro que vê tudo. 3: não vê despesas nem tarefas dos outros. 4: de fora.
insert into auth.users (id, email) select pg_temp.pessoa(n), 'p' || n || '.52@test.pt' from generate_series(1, 4) n;
insert into spaces (id, name, created_by) values
  (pg_temp.id('a'), 'Casa 52', pg_temp.pessoa(1)), (pg_temp.id('b'), 'Casa de fora', pg_temp.pessoa(4));
insert into space_members (space_id, user_id, can_see_expenses, can_see_others_tasks) values
  (pg_temp.id('a'), pg_temp.pessoa(2), true, true), (pg_temp.id('a'), pg_temp.pessoa(3), false, false);

-- Compras feitas há tantos dias
create function pg_temp.comprou(p_nome text, p_dias int[], p_espaco text default 'a') returns void language sql as $$
  insert into shopping_items (space_id, name, quantity, unit, status, bought_at)
  select pg_temp.id(p_espaco), p_nome, 2, 'un', 'bought', now() - d * interval '1 day' from unnest(p_dias) d
$$;
create function pg_temp.sugere() returns text language sql stable as $$
  select coalesce(string_agg(kind || ':' || name, ', '), '') from suggest_shopping(pg_temp.id('a'))
$$;
grant execute on function pg_temp.sugere() to authenticated;

select is(normal_name('  PÃO   de Açúcar '), 'pao de acucar', 'compara sem maiúsculas, acentos nem espaços a mais');
select isnt(normal_name('leite'), normal_name('leite magro'), 'e sem tentar adivinhar mais');

-- =========================================================================
-- 1. Está na altura
-- =========================================================================
select pg_temp.comprou('Detergente', '{42, 21}');
select pg_temp.sou(2);
select is(pg_temp.sugere(), '', 'com 2 compras não sugere');
reset role;
select pg_temp.comprou('DETERGENTE', '{21}');
select pg_temp.sou(2);
select is(pg_temp.sugere(), '', 'duas no mesmo dia contam como uma');
reset role;
select pg_temp.comprou('detergênte ', '{63}');
select pg_temp.sou(2);
select results_eq($$ select kind, lower(name), quantity, unit, every_days, last_bought_on from suggest_shopping(pg_temp.id('a')) $$,
  $$ select 'usual', 'detergente', 2::numeric, 'un', 21, (now() at time zone 'Europe/Lisbon')::date - 21 $$,
  'com 3, junta as grafias e diz de quantos em quantos dias');
select is((select count(*)::int from shopping_items where status = 'needed'), 0, 'e não mete nada na lista');
insert into shopping_items (space_id, name) values (pg_temp.id('a'), 'Detérgente');
select is(pg_temp.sugere(), '', 'se já está na lista, não sugere');
delete from shopping_items where name = 'Detérgente';
reset role;
select pg_temp.comprou('Arroz', '{50, 30, 10}');
select pg_temp.comprou('Sal', '{900, 800, 700}');
select pg_temp.sou(2);
select is(lower(pg_temp.sugere()), 'usual:detergente', 'antes da altura não sugere, nem o que ninguém compra há mais de um ano');

-- =========================================================================
-- 2. Não sugerir mais
-- =========================================================================
select lives_ok($$ insert into shopping_mutes (space_id, name) values (pg_temp.id('a'), 'Detergente') $$, 'qualquer membro diz «Não sugerir mais»');
select is(pg_temp.sugere(), '', 'e deixa de aparecer');
select pg_temp.sou(1);
select is(pg_temp.sugere(), '', 'para o espaço todo');
select throws_ok($$ insert into shopping_mutes (space_id, name) values (pg_temp.id('a'), 'DETERGÊNTE') $$, '23505', null, 'o mesmo nome escrito de outra forma não se repete');
select pg_temp.sou(4);
select throws_ok($$ insert into shopping_mutes (space_id, name) values (pg_temp.id('a'), 'Arroz') $$, '42501', null, 'quem é de fora não mexe');
select is_empty($$ select 1 from shopping_mutes $$, 'nem vê');
select is(pg_temp.sugere(), '', 'nem recebe sugestões da casa dos outros');
select pg_temp.sou(2);
delete from shopping_mutes;
select is(lower(pg_temp.sugere()), 'usual:detergente', 'e pode voltar-se atrás');

-- =========================================================================
-- 3. Comprado e sem despesa: só para quem vê as despesas
-- =========================================================================
reset role;
delete from shopping_items;
select pg_temp.comprou('Café', '{40, 20, 1}');
select pg_temp.sou(2);
select is(pg_temp.sugere(), 'expense:Café', 'quem vê despesas é lembrado de a registar');
select ok((select shopping_item_id = (select id from shopping_items order by bought_at desc limit 1) from suggest_shopping(pg_temp.id('a'))), 'com a compra certa');
select pg_temp.sou(3);
select is(pg_temp.sugere(), '', 'quem não vê despesas não recebe a sugestão');
reset role;
insert into expenses (space_id, title, amount_cents, paid_by, shopping_item_id)
select pg_temp.id('a'), 'Café', 500, pg_temp.pessoa(1), id from shopping_items order by bought_at desc limit 1;
select pg_temp.sou(2);
select is(pg_temp.sugere(), '', 'com a despesa registada, deixa de lembrar');
select pg_temp.sou(3);
select is(pg_temp.sugere(), '', 'e quem não a vê não nota diferença nenhuma');
reset role;
delete from expenses where space_id = pg_temp.id('a');
delete from shopping_items;
select pg_temp.comprou('Chá', '{2, 1}');
select pg_temp.sou(2);
select is(pg_temp.sugere(), '', 'também aqui são precisas 3 compras');

-- =========================================================================
-- 4. Material de uma tarefa que se repete
-- =========================================================================
reset role;
delete from shopping_items;
insert into task_rules (id, space_id, title, recurrence) values (pg_temp.id('1'), pg_temp.id('a'), 'Limpar o forno', 'monthly');
alter table tasks disable trigger user;
insert into tasks (id, space_id, rule_id, title, status, completed_at, due_at, assignee_id)
select pg_temp.id('e' || n), pg_temp.id('a'), pg_temp.id('1'), 'Limpar o forno', 'done', now() - n * interval '30 days', now(), pg_temp.pessoa(1) from generate_series(1, 3) n;
insert into tasks (id, space_id, rule_id, title, due_at, assignee_id) values
  (pg_temp.id('e9'), pg_temp.id('a'), pg_temp.id('1'), 'Limpar o forno', now() + interval '3 days', pg_temp.pessoa(1));
alter table tasks enable trigger user;
alter table task_supplies disable trigger user;
insert into task_supplies (task_id, space_id, name) select pg_temp.id('e' || n), pg_temp.id('a'), 'Limpa-fornos' from generate_series(1, 2) n;
alter table task_supplies enable trigger user;
-- Comprado de 45 em 45 dias: pela altura, ainda faltava
select pg_temp.comprou('Limpa-Fornos', '{125, 80, 35}');
select pg_temp.sou(2);
select is(pg_temp.sugere(), '', 'usado em 2 das últimas 3 vezes, não sugere');
reset role;
alter table task_supplies disable trigger user;
update tasks set due_at = now() + interval '20 days' where id = pg_temp.id('e9');
insert into task_supplies (task_id, space_id, name) values (pg_temp.id('e3'), pg_temp.id('a'), 'LIMPA-FORNOS');
alter table task_supplies enable trigger user;
select pg_temp.sou(2);
select is(pg_temp.sugere(), '', 'a tarefa ainda vem longe');
reset role;
update tasks set due_at = now() + interval '3 days' where id = pg_temp.id('e9');
select pg_temp.sou(2);
select results_eq($$ select kind, task_id from suggest_shopping(pg_temp.id('a')) $$, $$ select 'task', pg_temp.id('e9') $$, 'quando se aproxima, sugere o material');
select pg_temp.sou(3);
select is(pg_temp.sugere(), '', 'quem não vê a tarefa não fica a saber dela');
reset role;
select pg_temp.comprou('Limpa-fornos', '{8}');
select pg_temp.sou(2);
select is(pg_temp.sugere(), '', 'se já o compraram entretanto, não sugere');
select ok(not has_function_privilege('anon', 'public.suggest_shopping(uuid)', 'execute'), 'só para quem tem sessão');

-- =========================================================================
-- 5. A lista da app 1.0 continua igual
-- =========================================================================
select lives_ok($$ insert into shopping_items (space_id, name) values (pg_temp.id('a'), 'Pão') $$, 'juntar um artigo');
select lives_ok($$ update shopping_items set status = 'bought' where name = 'Pão' $$, 'e marcá-lo como comprado');
select throws_ok($$ insert into shopping_mutes (space_id, name) values (pg_temp.id('a'), ' ') $$, '23514', null, 'um nome vazio não se silencia');

select * from finish();
rollback;
