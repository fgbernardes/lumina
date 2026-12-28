-- 0051: testes pgTAP da distribuição justa. A mesma história dá sempre a mesma
-- sugestão, com o motivo em português simples, e a carga de cada pessoa é só dela
-- e dos admins.
begin;
create extension if not exists pgtap with schema extensions;
select plan(44);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-000000051' || lpad(n::text, 3, '0'))::uuid
$$;
create function pg_temp.id(p text) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-00051' || lpad(p, 7, '0'))::uuid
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
-- A segunda-feira da próxima semana
create function pg_temp.seg(n int default 0) returns date language sql stable as $$ select date_trunc('week', pg_temp.hoje())::date + 7 + n $$;
grant execute on function pg_temp.seg(int) to authenticated;

-- 1: admin. 2, 3 e 4: membros. 5: de fora.
insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.pessoa(n), 'p' || n || '.51@test.pt', jsonb_build_object('display_name', 'Pessoa' || n) from generate_series(1, 5) n;
insert into spaces (id, name, created_by) values
  (pg_temp.id('a'), 'Casa 51', pg_temp.pessoa(1)), (pg_temp.id('b'), 'Casa de fora', pg_temp.pessoa(5));
insert into space_members (space_id, user_id) select pg_temp.id('a'), pg_temp.pessoa(n) from generate_series(2, 4) n;
insert into task_rules (id, space_id, title, points, recurrence, weekday, mode, fixed_user_id, created_at) values
  (pg_temp.id('1'), pg_temp.id('a'), 'Loiça', 10, 'daily', null, 'rotation', null, '2026-01-01'),
  (pg_temp.id('2'), pg_temp.id('a'), 'Lixo', 5, 'weekly', 2, 'fixed', pg_temp.pessoa(4), '2026-01-02');
insert into task_rule_members (rule_id, user_id, position) select pg_temp.id('1'), pg_temp.pessoa(n), n from generate_series(2, 4) n;

create function pg_temp.pessoas(p uuid) returns text language sql stable as $$
  select string_agg(right(i.assignee_id::text, 1), '' order by i.due_at) from luma_proposal_items i
   where i.proposal_id = p and i.rule_id = pg_temp.id('1')
$$;
create function pg_temp.motivos(p uuid) returns setof text language sql stable as $$
  select i.reason from luma_proposal_items i where i.proposal_id = p and i.rule_id = pg_temp.id('1') order by i.due_at
$$;
-- Uma proposta que se desfaz: devolve as pessoas e o motivo do primeiro dia
create function pg_temp.simula(p_dias int default 7, p_funcao text default 'luma_propose_fair') returns text language plpgsql as $$
declare v uuid; r text;
begin
  execute format('select %I($1, $2, $3)', p_funcao) into v using pg_temp.id('a'), pg_temp.seg(), pg_temp.seg(p_dias - 1);
  r := pg_temp.pessoas(v) || ' ' || (select m from pg_temp.motivos(v) m limit 1);
  raise exception using errcode = 'LM051', message = r;
exception when sqlstate 'LM051' then return r;
end $$;
grant execute on function pg_temp.pessoas(uuid), pg_temp.motivos(uuid), pg_temp.simula(int, text) to authenticated;

-- Tarefas concluídas há n dias
create function pg_temp.fez(p_quem int, p_pontos int, p_quantas int, p_dias int default 5, p_pensou int default null, p_planeou int default null)
returns void language plpgsql as $$
begin
  alter table tasks disable trigger user;
  insert into tasks (space_id, title, points, status, completed_at, executed_by, conceived_by, planned_by)
  select pg_temp.id('a'), 'Feita', p_pontos, 'done', now() - p_dias * interval '1 day',
         pg_temp.pessoa(p_quem), pg_temp.pessoa(p_pensou), pg_temp.pessoa(p_planeou) from generate_series(1, p_quantas);
  alter table tasks enable trigger user;
end $$;

-- =========================================================================
-- 1. Com pouca história, é a rotação de sempre
-- =========================================================================
select pg_temp.fez(2, 100, 9);
select pg_temp.sou(1);
select is(split_part(pg_temp.simula(), ' ', 1), '2342342', 'com 9 tarefas, segue a rotação, mesmo com a carga toda numa pessoa');
select is(split_part(pg_temp.simula(), ' ', 1), split_part(pg_temp.simula(7, 'luma_propose'), ' ', 1), 'as mesmas pessoas que a app 1.0 sugere');
select matches(pg_temp.simula(), 'menos de 10 tarefas concluídas nos últimos 30 dias', 'e diz porquê');
reset role;
select pg_temp.fez(2, 0, 5, 40);
select pg_temp.sou(1);
select matches(pg_temp.simula(), 'menos de 10', 'as tarefas com mais de 30 dias não contam');

-- =========================================================================
-- 2. Com 10 tarefas, conta a carga
-- =========================================================================
reset role;
delete from tasks where space_id = pg_temp.id('a');
select pg_temp.fez(2, 10, 6);
select pg_temp.fez(3, 10, 3);
select pg_temp.fez(4, 10, 1);
select pg_temp.fez(4, 100, 3, 40);  -- antigas: já não pesam
select pg_temp.sou(1);
-- Cargas: 36, 18 e 6. Cada loiça soma 6 e o lixo de terça, sempre da 4, soma 3.
-- 4 (12), 4 (15 com o lixo, 21), 3 (24), 4 (27), 3 (30), 4 (33), 3.
select is(split_part(pg_temp.simula(), ' ', 1), '4434343', 'vai para quem tem menos carga, a contar com o que já foi sugerido');
select matches(pg_temp.simula(), 'Tem a menor carga .* Está disponível na segunda-feira\.', 'com o motivo em português simples');
select is(pg_temp.simula(), pg_temp.simula(), 'a mesma história dá a mesma sugestão');
select set_config('teste.antes', pg_temp.simula(), true);
reset role;
create temp table copia on commit drop as select * from tasks where space_id = pg_temp.id('a');
alter table tasks disable trigger user;
delete from tasks where space_id = pg_temp.id('a');
insert into tasks select * from copia order by md5(id::text || 'x');
alter table tasks enable trigger user;
select pg_temp.sou(1);
select is(pg_temp.simula(), current_setting('teste.antes'), 'mesmo com as linhas gravadas por outra ordem');

-- =========================================================================
-- 3. Conceber 20%, planear 20%, executar 60%
-- =========================================================================
reset role;
delete from tasks where space_id = pg_temp.id('a');
select pg_temp.fez(2, 10, 10, 5, 3, 4);
select pg_temp.sou(1);
select results_eq($$ select right(user_id::text, 1), conceived, planned, executed, total from luma_workload(pg_temp.id('a')) $$,
  $$ values ('1', 0::bigint, 0::bigint, 0::bigint, 0.0), ('2', 0, 0, 100, 60.0), ('3', 100, 0, 0, 20.0), ('4', 0, 100, 0, 20.0) $$,
  'o trabalho invisível também conta, com os pesos aprovados');
select is(split_part(pg_temp.simula(1), ' ', 1), '3', 'num empate entre a 3 e a 4, segue a rotação');
select matches(pg_temp.simula(1), 'empate na carga', 'e diz que foi um empate');

-- =========================================================================
-- 4. A carga é só do próprio e dos admins
-- =========================================================================
select pg_temp.sou(3);
select results_eq($$ select user_id, total from luma_workload(pg_temp.id('a')) $$, $$ select pg_temp.pessoa(3), 20.0 $$, 'um membro só vê a sua carga');
select throws_ok($$ select * from luma_load(pg_temp.id('a')) $$, '42501', null, 'e não chega às contas por outro caminho');
select throws_ok($$ select luma_propose_fair(pg_temp.id('a'), pg_temp.seg(), pg_temp.seg(6)) $$, 'P0001', 'Só admins', 'nem pede uma proposta');
select pg_temp.sou(5);
select throws_ok($$ select * from luma_workload(pg_temp.id('a')) $$, '42501', null, 'quem é de fora não vê nada');

-- =========================================================================
-- 5. Disponibilidade
-- =========================================================================
select throws_ok($$ insert into member_availability (space_id, level) values (pg_temp.id('a'), 'half') $$, '23503', null, 'só se indica num espaço de que se faz parte');
select pg_temp.sou(3);
select lives_ok($$ insert into member_availability (space_id, level) values (pg_temp.id('a'), 'half') $$, 'cada pessoa indica a sua');
select throws_ok($$ insert into member_availability (space_id, user_id, level) values (pg_temp.id('a'), pg_temp.pessoa(4), 'little') $$, '42501', null, 'e não a de outra');
select lives_ok($$ insert into member_availability (space_id, away_from, away_until) values (pg_temp.id('a'), pg_temp.seg(), pg_temp.seg(1))
  on conflict (space_id, user_id) do update set space_id = excluded.space_id, away_from = excluded.away_from, away_until = excluded.away_until $$,
  'marca uma ausência');
select is((select level from member_availability), 'half', 'e o que não veio no pedido fica igual');
select pg_temp.sou(4);
select is_empty($$ select 1 from member_availability $$, 'outro membro não a vê');
select pg_temp.sou(1);
select is((select count(*)::int from member_availability), 1, 'um admin vê');
with x as (update member_availability set level = 'all' returning 1) select is((select count(*)::int from x), 0, 'mas não a muda');

-- Cargas 60, 20 e 20. A 3 está ausente na segunda e na terça, e tem metade do tempo:
-- a carga dela vale 40, e cada loiça soma-lhe 12.
select is(split_part(pg_temp.simula(), ' ', 1), '4443443', 'quem está ausente não entra, e metade do tempo pesa o dobro');
reset role;
update member_availability set away_from = null, away_until = null, level = 'little';
select pg_temp.sou(1);
select is(split_part(pg_temp.simula(), ' ', 1), '4444444', 'com pouco tempo pesa o quádruplo');

-- Só uma pessoa disponível, nenhuma, e uma regra fixa de alguém ausente
reset role;
delete from member_availability;
insert into member_availability (space_id, user_id, away_from, away_until)
select pg_temp.id('a'), pg_temp.pessoa(n), pg_temp.seg(), pg_temp.seg(n - 3) from generate_series(3, 4) n;
insert into member_availability (space_id, user_id, away_from, away_until) values (pg_temp.id('a'), pg_temp.pessoa(2), pg_temp.seg(1), pg_temp.seg(1));
update member_availability set away_until = pg_temp.seg(1) where user_id = pg_temp.pessoa(3);
select pg_temp.sou(1);
select set_config('teste.p', luma_propose_fair(pg_temp.id('a'), pg_temp.seg(), pg_temp.seg(2))::text, true);
select results_eq($$ select right(assignee_id::text, 1), reason from luma_proposal_items
    where proposal_id = current_setting('teste.p')::uuid order by due_at, rule_id $$,
  $$ values ('2', 'É a única pessoa da rotação disponível na segunda-feira.'),
            (null, 'Ninguém da rotação está disponível na terça-feira. Escolhe alguém, ou a tarefa não é criada.'),
            ('4', 'Esta tarefa é sempre da mesma pessoa, que está ausente na terça-feira.'),
            ('3', 'Tem a menor carga para a disponibilidade que indicou, a contar com os últimos 30 dias e esta proposta. Está disponível na quarta-feira.') $$, 'cada caso tem o seu motivo');
select is_empty($$ select 1 from luma_proposal_items where reason ~ 'Pessoa\d' $$, 'os motivos não levam nomes');

-- =========================================================================
-- 6. O admin aprova e pode trocar
-- =========================================================================
select throws_ok($$ select luma_propose_fair(pg_temp.id('a'), pg_temp.seg(), pg_temp.seg(2)) $$, '23505', null, 'uma proposta de cada vez, como antes');
select throws_ok($$ select luma_propose_fair(pg_temp.id('a'), pg_temp.seg(), pg_temp.seg(40)) $$, '22023', null, 'com os mesmos limites de datas');
select set_config('teste.i', (select id::text from luma_proposal_items where assignee_id is null), true);
select throws_ok($$ select luma_reassign_item(current_setting('teste.i')::uuid, pg_temp.pessoa(5)) $$, '22023', null, 'não se troca para quem é de fora');
select pg_temp.sou(2);
select throws_ok($$ select luma_reassign_item(current_setting('teste.i')::uuid, pg_temp.pessoa(2)) $$, '42501', null, 'um membro não troca');
select is_empty($$ select 1 from luma_proposal_items $$, 'nem vê a proposta');
select pg_temp.sou(1);
select lives_ok($$ select luma_reassign_item(current_setting('teste.i')::uuid, pg_temp.pessoa(1)) $$, 'um admin troca');
select is((select count(*)::int from tasks where status = 'todo'), 0, 'até aqui não nasceu nenhuma tarefa');
select is(luma_approve(current_setting('teste.p')::uuid), 4, 'aprovar é o mesmo pedido da app 1.0, e cria as quatro');
select ok(exists (select 1 from tasks where title = 'Loiça' and assignee_id = pg_temp.pessoa(1)), 'com a pessoa que o admin escolheu');
select is((select rotation_index from task_rules where id = pg_temp.id('1')), 3, 'e a rotação avança');
select throws_ok($$ select luma_reassign_item(current_setting('teste.i')::uuid, pg_temp.pessoa(2)) $$, 'PT409', null, 'depois de aprovada já não se troca');

-- A app 1.0 continua com a rotação de sempre
select set_config('teste.p1', luma_propose(pg_temp.id('a'), pg_temp.seg(7), pg_temp.seg(9))::text, true);
select is(pg_temp.pessoas(current_setting('teste.p1')::uuid), '234', 'a luma_propose não mudou');
select set_eq($$ select distinct reason from luma_proposal_items i join luma_proposals p on p.id = i.proposal_id and p.status = 'pending' $$,
  $$ values ('rotação'), ('fixa') $$, 'nem os motivos que a app 1.0 traduz');

-- =========================================================================
-- 7. Sair do espaço e apagar a conta
-- =========================================================================
delete from space_members where user_id = pg_temp.pessoa(3);
reset role;
select is_empty($$ select 1 from member_availability where user_id = pg_temp.pessoa(3) $$, 'a disponibilidade sai com quem deixa o espaço');
select pg_temp.sou(4);
select lives_ok($$ select delete_my_account() $$, 'apagar a conta continua a funcionar');
reset role;
select is_empty($$ select 1 from member_availability where user_id = pg_temp.pessoa(4) $$, 'e leva a disponibilidade');
select pg_temp.sou(1);
select is((select count(*)::int from luma_workload(pg_temp.id('a'))), 2, 'quem saiu deixa de aparecer nas cargas');

select * from finish();
rollback;
