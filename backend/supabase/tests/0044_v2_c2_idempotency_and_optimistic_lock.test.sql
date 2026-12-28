-- 0044 (C2): testes pgTAP dos pedidos sem repetição (A-07) e dos ecrãs
-- desatualizados (A-08), com os pedidos da app 1.0 a funcionar como antes.
begin;
create extension if not exists pgtap with schema extensions;
select plan(48);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000000044' || lpad(n::text, 2, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
create function pg_temp.partes(variadic ns int[]) returns jsonb language sql immutable as $$
  select jsonb_agg(jsonb_build_object('user_id', pg_temp.pessoa(n))) from unnest(ns) n
$$;
create function pg_temp.pedido(n int) returns uuid language sql immutable as $$
  select ('44444444-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid
$$;
grant execute on function pg_temp.pessoa(int), pg_temp.sou(int), pg_temp.partes(int[]), pg_temp.pedido(int) to authenticated;

-- 1 Ana (dona e admin), 2 Bruno, 3 Carla (não vê as tarefas dos outros), 5 Eva (de fora)
insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.pessoa(n), 'p' || n || '.44@test.pt', jsonb_build_object('display_name', 'Pessoa ' || n)
  from unnest(array[1, 2, 3, 5]) n;
insert into spaces (id, name, created_by)
values ('00000000-0000-0000-0000-00000044000a', 'Casa 44', pg_temp.pessoa(1));
insert into space_members (space_id, user_id, can_see_others_tasks) values
  ('00000000-0000-0000-0000-00000044000a', pg_temp.pessoa(2), true),
  ('00000000-0000-0000-0000-00000044000a', pg_temp.pessoa(3), false);

-- =========================================================================
-- A-07: despesas
-- =========================================================================
select pg_temp.sou(2);
create temp table ids (id uuid) on commit drop;
insert into ids select create_expense_once(pg_temp.pedido(1), '00000000-0000-0000-0000-00000044000a', 'Luz', 1001,
    pg_temp.pessoa(2), 'equal', pg_temp.partes(1, 2)) from generate_series(1, 5);
select is((select count(*)::int from ids), 5, 'despesa: os 5 pedidos têm resposta');
select is((select count(distinct id)::int from ids), 1, 'despesa: e é sempre a mesma despesa');
select is((select count(*)::int from expenses where title = 'Luz'), 1, 'despesa: só ficou 1 registo');
select is((select string_agg(amount_cents::text, ', ' order by amount_cents) from expense_shares
            where expense_id = (select id from ids limit 1)), '500, 501', 'despesa: com as partes gravadas uma só vez');
select isnt(create_expense_once(pg_temp.pedido(2), '00000000-0000-0000-0000-00000044000a', 'Luz', 1001,
    pg_temp.pessoa(2), 'equal', pg_temp.partes(1, 2)), (select id from ids limit 1),
  'despesa: outro número cria outra, mesmo com os mesmos dados');
select lives_ok($$ update expenses set title = 'Luz de dezembro' where id = (select id from ids limit 1) $$,
  'despesa: o título corrige-se depois');
select is(create_expense_once(pg_temp.pedido(1), '00000000-0000-0000-0000-00000044000a', 'Luz', 1001,
    pg_temp.pessoa(2), 'equal', pg_temp.partes(2, 1)), (select id from ids limit 1),
  'despesa: e o pedido repetido continua a ser o mesmo');
select throws_ok($$ select create_expense_once(pg_temp.pedido(1), '00000000-0000-0000-0000-00000044000a', 'Luz', 2000,
    pg_temp.pessoa(2), 'equal', pg_temp.partes(1, 2)) $$,
  '22023', 'Este número de pedido já foi usado noutra despesa', 'despesa: o mesmo número com outro valor é recusado');
select throws_ok($$ select create_expense_once(pg_temp.pedido(1), '00000000-0000-0000-0000-00000044000a', 'Luz', 1001,
    pg_temp.pessoa(2), 'equal', pg_temp.partes(1, 2, 3)) $$,
  '22023', 'Este número de pedido já foi usado noutra despesa', 'despesa: com mais uma pessoa também');
select throws_ok($$ select create_expense_once(null, '00000000-0000-0000-0000-00000044000a', 'Luz', 1001,
    pg_temp.pessoa(2), 'equal', pg_temp.partes(1, 2)) $$,
  '22023', 'O pedido precisa de um número', 'despesa: sem número não entra por aqui');
select throws_ok($$ select create_expense_once(pg_temp.pedido(3), '00000000-0000-0000-0000-00000044000a', 'Entre os outros', 1000,
    pg_temp.pessoa(1), 'equal', pg_temp.partes(1, 3)) $$,
  '42501', null, 'despesa: a regra das despesas entre terceiros vale aqui também');
select throws_ok($$ select create_expense_once(pg_temp.pedido(4), '00000000-0000-0000-0000-00000044000a', 'Exata', 1000,
    pg_temp.pessoa(2), 'exact', jsonb_build_array(jsonb_build_object('user_id', pg_temp.pessoa(2), 'amount_cents', 999))) $$,
  'P0001', 'As partes não somam o total', 'despesa: um pedido que falha não gasta o número');
select lives_ok($$ select create_expense_once(pg_temp.pedido(4), '00000000-0000-0000-0000-00000044000a', 'Exata', 1000,
    pg_temp.pessoa(2), 'exact', jsonb_build_array(jsonb_build_object('user_id', pg_temp.pessoa(2), 'amount_cents', 1000))) $$,
  'despesa: e pode tentar-se outra vez já corrigido');
select throws_ok($$ update expenses set request_id = null $$, '42501', null, 'despesa: ninguém muda o número de um pedido');
select pg_temp.sou(1);
select isnt(create_expense_once(pg_temp.pedido(1), '00000000-0000-0000-0000-00000044000a', 'Da Ana', 1001,
    pg_temp.pessoa(1), 'equal', pg_temp.partes(1, 2)), (select id from expenses where title = 'Luz de dezembro'),
  'despesa: o número é de cada pessoa e a Ana não recebe a do Bruno');
select pg_temp.sou(5);
select throws_ok($$ select create_expense_once(pg_temp.pedido(1), '00000000-0000-0000-0000-00000044000a', 'Luz', 1001,
    pg_temp.pessoa(2), 'equal', pg_temp.partes(1, 2)) $$,
  'P0001', 'Não és membro deste espaço', 'despesa: quem é de fora não cria nem descobre nada');
-- App 1.0: dois pedidos iguais são duas despesas, como sempre
select pg_temp.sou(2);
select isnt(create_expense('00000000-0000-0000-0000-00000044000a', 'Da 1.0', 100, pg_temp.pessoa(2), 'equal', pg_temp.partes(2)),
  create_expense('00000000-0000-0000-0000-00000044000a', 'Da 1.0', 100, pg_temp.pessoa(2), 'equal', pg_temp.partes(2)),
  'despesa: a função da app 1.0 continua igual');

-- =========================================================================
-- A-07: acertos
-- =========================================================================
truncate ids;
insert into ids select create_settlement_once(pg_temp.pedido(1), '00000000-0000-0000-0000-00000044000a',
    pg_temp.pessoa(1), pg_temp.pessoa(2), 501) from generate_series(1, 5);
select is((select count(distinct id)::int from ids), 1, 'acerto: os 5 pedidos dão o mesmo acerto');
select is((select count(*)::int from settlements where space_id = '00000000-0000-0000-0000-00000044000a'), 1,
  'acerto: só ficou 1 registo');
select throws_ok($$ select create_settlement_once(pg_temp.pedido(1), '00000000-0000-0000-0000-00000044000a',
    pg_temp.pessoa(1), pg_temp.pessoa(2), 502) $$,
  '22023', 'Este número de pedido já foi usado noutro acerto', 'acerto: o mesmo número com outro valor é recusado');
select throws_ok($$ select create_settlement_once(null, '00000000-0000-0000-0000-00000044000a',
    pg_temp.pessoa(1), pg_temp.pessoa(2), 501) $$, '22023', null, 'acerto: sem número não entra por aqui');
select throws_ok($$ select create_settlement_once(pg_temp.pedido(2), '00000000-0000-0000-0000-00000044000a',
    pg_temp.pessoa(2), pg_temp.pessoa(1), 501) $$,
  '42501', null, 'acerto: só quem recebe o regista, como antes');
select lives_ok($$ insert into settlements (space_id, from_user, to_user, amount_cents, created_by)
    select '00000000-0000-0000-0000-00000044000a', pg_temp.pessoa(1), pg_temp.pessoa(2), 10, pg_temp.pessoa(2)
      from generate_series(1, 2) $$, 'acerto: os pedidos da app 1.0 continuam a entrar');

-- =========================================================================
-- A-08: tarefas
-- =========================================================================
reset role;
insert into tasks (id, space_id, title, status, points, created_by, assignee_id, executed_by) values
  ('00000000-0000-0000-0000-000000440701', '00000000-0000-0000-0000-00000044000a', 'Loiça', 'done', 10,
   pg_temp.pessoa(1), pg_temp.pessoa(2), pg_temp.pessoa(2)),
  ('00000000-0000-0000-0000-000000440702', '00000000-0000-0000-0000-00000044000a', 'Chão', 'todo', 10,
   pg_temp.pessoa(1), pg_temp.pessoa(2), null);
-- Num teste o relógio não anda. Isto dá às tarefas uma versão anterior.
create function pg_temp.antiga(p_task uuid) returns void language plpgsql as $$
begin
  alter table tasks disable trigger user;
  update tasks set updated_at = '2026-12-01 10:00+00' where id = p_task;
  alter table tasks enable trigger user;
end $$;
create function pg_temp.versao(p_task uuid) returns timestamptz language sql security definer as $$
  select updated_at from public.tasks where id = p_task
$$;
grant execute on function pg_temp.versao(uuid) to authenticated;
select pg_temp.antiga('00000000-0000-0000-0000-000000440701');
select pg_temp.antiga('00000000-0000-0000-0000-000000440702');

-- A Ana abre o ecrã (versão das 10:00) e entretanto a tarefa é confirmada
select pg_temp.sou(1);
select throws_ok($$ select verify_task_if_current('00000000-0000-0000-0000-000000440701', '2026-12-01 09:00+00') $$,
  'PT409', 'A tarefa foi alterada por outra pessoa', 'confirmar com um ecrã antigo é recusado');
select lives_ok($$ select verify_task_if_current('00000000-0000-0000-0000-000000440701', '2026-12-01 10:00+00') $$,
  'confirmar com o ecrã atual funciona');
select is((select verified_by from tasks where id = '00000000-0000-0000-0000-000000440701'), pg_temp.pessoa(1),
  'e a tarefa fica confirmada');
select throws_ok($$ select set_task_status('00000000-0000-0000-0000-000000440701', 'todo', '2026-12-01 10:00+00') $$,
  'PT409', 'A tarefa foi alterada por outra pessoa', 'reabrir com o ecrã de antes da confirmação é recusado');
select throws_ok($$ select set_task_status('00000000-0000-0000-0000-000000440701', 'cancelled', '2026-12-01 10:00+00') $$,
  'PT409', null, 'cancelar também');
select throws_ok($$ select set_task_status('00000000-0000-0000-0000-000000440701', 'todo', null) $$,
  'PT409', null, 'e sem dizer que versão se viu também');
-- App 1.0: não manda a versão, mas nenhum ecrã dela cancela ou começa uma confirmada
select throws_ok($$ update tasks set status = 'cancelled' where id = '00000000-0000-0000-0000-000000440701' $$,
  'PT409', 'Esta tarefa já foi confirmada. Reabre-a primeiro', 'app 1.0: um ecrã antigo não cancela uma confirmada');
select throws_ok($$ update tasks set status = 'in_progress' where id = '00000000-0000-0000-0000-000000440701' $$,
  'PT409', 'Esta tarefa já foi confirmada. Reabre-a primeiro', 'app 1.0: nem a volta a começar');
select is((select status::text || ' ' || (verified_at is not null) from tasks where id = '00000000-0000-0000-0000-000000440701'),
  'done true', 'depois de tudo isto continua confirmada');
reset role;
select is((select sum(points)::int from points_events where task_id = '00000000-0000-0000-0000-000000440701'), 10,
  'e os pontos ficam onde estavam');
select pg_temp.sou(1);
select lives_ok($$ update tasks set title = 'Loiça do jantar', status = 'done' where id = '00000000-0000-0000-0000-000000440701' $$,
  'app 1.0: gravar uma confirmada sem lhe mudar o estado passa');
select lives_ok($$ update tasks set status = 'todo' where id = '00000000-0000-0000-0000-000000440701' $$,
  'app 1.0: o admin continua a poder reabrir');
select is((select verified_at from tasks where id = '00000000-0000-0000-0000-000000440701'), null,
  'app 1.0: e reabrir limpa a confirmação');
select lives_ok($$ update tasks set status = 'cancelled' where id = '00000000-0000-0000-0000-000000440701' $$,
  'app 1.0: depois de reaberta já se cancela');

-- set_task_status no dia a dia
select pg_temp.sou(2);
select is(set_task_status('00000000-0000-0000-0000-000000440702', 'in_progress', '2026-12-01 10:00+00'),
  pg_temp.versao('00000000-0000-0000-0000-000000440702'), 'mudar o estado devolve a versão nova');
select throws_ok($$ select set_task_status('00000000-0000-0000-0000-000000440702', 'todo', '2026-12-01 10:00+00') $$,
  'PT409', null, 'a versão antiga já não serve');
select lives_ok($$ select set_task_status('00000000-0000-0000-0000-000000440702', 'done',
    pg_temp.versao('00000000-0000-0000-0000-000000440702')) $$, 'a versão nova serve');
select is((select executed_by from tasks where id = '00000000-0000-0000-0000-000000440702'), pg_temp.pessoa(2),
  'e concluir por aqui preenche quem fez, como antes');
select pg_temp.sou(3);
select throws_ok($$ select set_task_status('00000000-0000-0000-0000-000000440702', 'todo', now()) $$,
  '42501', 'Sem permissão para mudar esta tarefa', 'quem não pode alterar a tarefa não a muda');
select throws_ok($$ select verify_task_if_current('00000000-0000-0000-0000-000000440702', '2026-12-01 09:00+00') $$,
  '42501', 'Não podes confirmar uma tarefa que não vês', 'quem não a vê não fica a saber que mudou');
select pg_temp.sou(5);
select throws_ok($$ select verify_task_if_current('00000000-0000-0000-0000-000000440702', '2026-12-01 09:00+00') $$,
  'P0001', 'Tarefa inválida', 'nem quem é de fora');
select pg_temp.sou(2);
select throws_ok($$ select verify_task_if_current('00000000-0000-0000-0000-000000440702', now()) $$,
  'P0001', 'Não podes confirmar a tua própria tarefa', 'ninguém confirma a própria por aqui');

-- =========================================================================
-- Dados pessoais e permissões
-- =========================================================================
select is(jsonb_array_length(export_my_data() -> 'settlements'), 3, 'a exportação inclui os acertos criados por aqui');
reset role;
select lives_ok($$ delete from auth.users where id = pg_temp.pessoa(2) $$, 'apagar a conta funciona com pedidos numerados');
select is((select count(*)::int from pg_proc
            where proname in ('create_expense_once', 'create_settlement_once', 'set_task_status', 'verify_task_if_current')
              and pronamespace = 'public'::regnamespace
              and proconfig @> array['search_path=public, pg_temp']
              and has_function_privilege('authenticated', oid, 'execute')
              and not has_function_privilege('anon', oid, 'execute')),
  4, 'as 4 funções novas são só para quem tem sessão');

select * from finish();
rollback;
