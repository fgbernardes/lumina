-- 0047 (V2): testes pgTAP dos objetivos do espaço. O progresso é de todos, não se
-- perde e não diz quem contribuiu. A recompensa entra uma só vez, só se coloca
-- depois de ganha e nunca é uma peça à venda. Com o interruptor desligado, ou com
-- a app 1.0, tudo funciona como antes.
begin;
create extension if not exists pgtap with schema extensions;
select plan(73);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000000047' || lpad(n::text, 2, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
grant execute on function pg_temp.pessoa(int), pg_temp.sou(int) to authenticated;

-- 1: admin da casa. 2: membro. 3: de fora. 4: membro que não vê as tarefas dos outros.
insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.pessoa(n), 'p' || n || '.47@test.pt', jsonb_build_object('display_name', 'Pessoa ' || n)
  from generate_series(1, 4) n;
insert into spaces (id, name, kind, created_by) values
  ('00000000-0000-0000-0000-00000047000a', 'Casa 47', 'house', pg_temp.pessoa(1)),
  ('00000000-0000-0000-0000-00000047000b', 'Garagem 47', 'garage', pg_temp.pessoa(1)),
  ('00000000-0000-0000-0000-00000047000c', 'Casa de fora', 'house', pg_temp.pessoa(3));
insert into space_members (space_id, user_id, can_see_others_tasks) values
  ('00000000-0000-0000-0000-00000047000a', pg_temp.pessoa(2), true),
  ('00000000-0000-0000-0000-00000047000a', pg_temp.pessoa(4), false),
  ('00000000-0000-0000-0000-00000047000b', pg_temp.pessoa(2), true);
insert into floorplans (id, space_id) values ('00000000-0000-0000-0000-00000047000f', '00000000-0000-0000-0000-00000047000a');
insert into zones (id, floorplan_id, space_id, name, kind, x, y, width, height) values
  ('00000000-0000-0000-0000-000000470f01', '00000000-0000-0000-0000-00000047000f', '00000000-0000-0000-0000-00000047000a', 'Sala', 'living_room', 0, 0, 4, 4),
  ('00000000-0000-0000-0000-000000470f02', '00000000-0000-0000-0000-00000047000f', '00000000-0000-0000-0000-00000047000a', 'Garagem', 'garage_bay', 4, 0, 4, 4);

create function pg_temp.tarefa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000004710' || lpad(n::text, 2, '0'))::uuid
$$;
create function pg_temp.artigo(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000004720' || lpad(n::text, 2, '0'))::uuid
$$;
-- Progresso, meta e se já está cumprido, lidos por cima do RLS
create function pg_temp.meta(p_goal text, p_space uuid default '00000000-0000-0000-0000-00000047000a')
returns text language sql security definer set search_path = public as $$
  select progress || '/' || target || case when completed_at is null then '' else ' cumprido' end
    from space_goals where space_id = p_space and goal_key = p_goal
$$;
create function pg_temp.pecas(p_space uuid default '00000000-0000-0000-0000-00000047000a')
returns text language sql security definer set search_path = public as $$
  select string_agg(item_key, ', ' order by item_key) from space_unlocks where space_id = p_space
$$;
grant execute on function pg_temp.tarefa(int), pg_temp.artigo(int), pg_temp.meta(text, uuid), pg_temp.pecas(uuid) to authenticated;

-- 14 tarefas feitas e por confirmar: da 11 à 13 são da garagem. A 20 é da outra garagem.
insert into tasks (id, space_id, zone_id, title, status, assignee_id, executed_by, created_by)
select pg_temp.tarefa(n), '00000000-0000-0000-0000-00000047000a',
       case when n between 11 and 13 then '00000000-0000-0000-0000-000000470f02'::uuid
            when n = 1 then '00000000-0000-0000-0000-000000470f01' end,
       'Tarefa ' || n, 'done', pg_temp.pessoa(2), pg_temp.pessoa(2), pg_temp.pessoa(1)
  from generate_series(1, 14) n;
insert into tasks (id, space_id, title, status, executed_by, created_by) values
  (pg_temp.tarefa(20), '00000000-0000-0000-0000-00000047000b', 'Arrumar', 'done', pg_temp.pessoa(2), pg_temp.pessoa(1));
insert into shopping_items (id, space_id, name)
select pg_temp.artigo(n), '00000000-0000-0000-0000-00000047000a', 'Artigo ' || n from generate_series(1, 17) n;

-- =========================================================================
-- 1. O catálogo: os quatro exemplos do plano e recompensas que não se vendem
-- =========================================================================
select results_eq($$ select key, metric, target, reward_key from goal_catalog order by sort_order $$,
  $$ values ('light_week', 'tasks', 10, 'plant_daisy'), ('happy_garden', 'garden_weeks', 2, 'watering_can'),
            ('tidy_garage', 'garage_tasks', 5, 'tool_board'), ('full_pantry', 'items_bought', 15, 'fruit_basket') $$,
  'semana leve, jardim feliz, garagem em ordem e despensa cheia');
select is_empty($$ select g.key from goal_catalog g join decor_catalog c on c.key = g.reward_key
                    where not c.is_reward or c.is_premium or c.price_cents is not null $$,
  'todas as recompensas são peças que só se ganham');
select throws_ok($$ update decor_catalog set is_premium = true, price_cents = 50 where key = 'plant_daisy' $$, '23514', null,
  'uma recompensa não pode passar a ser vendida');
select is((select count(*)::int from decor_catalog where kind = 'object' and not is_reward), 52,
  'os 52 objetos da 1.0 continuam livres');

-- =========================================================================
-- 2. Com o interruptor desligado, nada muda
-- =========================================================================
select is((select enabled from feature_flags where key = 'space_goals'), false, 'os objetivos chegam desligados');
select pg_temp.sou(1);
select throws_ok($$ select choose_space_goal('00000000-0000-0000-0000-00000047000a', 'light_week') $$, '0A000', null,
  'desligados, nem um admin os escolhe');
select lives_ok($$ select verify_task(pg_temp.tarefa(14)) $$, 'e confirmar tarefas funciona como na 1.0');
reset role;
select is((select count(*)::int from space_goals), 0, 'sem criar nada');
update feature_flags set enabled = true where key = 'space_goals';

-- =========================================================================
-- 3. Escolher um objetivo
-- =========================================================================
select pg_temp.sou(3);
select throws_ok($$ select choose_space_goal('00000000-0000-0000-0000-00000047000a', 'light_week') $$, '42501', null,
  'quem é de fora não escolhe');
select pg_temp.sou(2);
select lives_ok($$ select choose_space_goal('00000000-0000-0000-0000-00000047000a', 'light_week') $$, 'um membro escolhe');
select is(pg_temp.meta('light_week'), '0/10', 'o que foi feito antes de escolher não conta');
select is(choose_space_goal('00000000-0000-0000-0000-00000047000a', 'light_week'),
  (select id from space_goals where goal_key = 'light_week'), 'escolher outra vez devolve o mesmo');
select throws_ok($$ select choose_space_goal('00000000-0000-0000-0000-00000047000a', 'nada') $$, '22023', null,
  'um objetivo que não existe é recusado');
select throws_ok($$ select choose_space_goal(null, 'light_week') $$, '42501', null, 'sem espaço também');
select throws_ok($$ select pause_space_goal('00000000-0000-0000-0000-00000047000a', 'light_week') $$, '42501', null,
  'um membro não o põe em pausa');
select throws_ok($$ insert into space_goals (space_id, goal_key, target) values ('00000000-0000-0000-0000-00000047000a', 'full_pantry', 1) $$,
  '42501', null, 'nem o escreve à mão');
select throws_ok($$ update space_goals set progress = 10 $$, '42501', null, 'nem muda o progresso');
select throws_ok($$ insert into space_unlocks (space_id, item_key) values ('00000000-0000-0000-0000-00000047000a', 'tool_board') $$,
  '42501', null, 'nem se dá uma peça');
select throws_ok($$ select * from space_goal_steps $$, '42501', null, 'nem lê o que já contou');
select throws_ok($$ select advance_space_goals('00000000-0000-0000-0000-00000047000a', '{tasks}', 'x') $$, '42501', null,
  'nem chama a função que faz avançar');
select pg_temp.sou(1);
select throws_ok($$ delete from space_goals $$, '42501', null, 'um admin também não apaga');
select lives_ok($$ select choose_space_goal('00000000-0000-0000-0000-00000047000a', 'tidy_garage') $$, 'há mais do que um ao mesmo tempo');
select lives_ok($$ select choose_space_goal('00000000-0000-0000-0000-00000047000b', 'tidy_garage') $$, 'e o mesmo noutro espaço');

-- =========================================================================
-- 4. Semana leve e garagem em ordem: as tarefas confirmadas
-- =========================================================================
select verify_task(pg_temp.tarefa(1));
select is(pg_temp.meta('light_week'), '1/10', 'uma tarefa confirmada faz avançar');
select is(pg_temp.meta('tidy_garage'), '0/5', 'mas não conta para a garagem');
select throws_ok($$ select verify_task(pg_temp.tarefa(1)) $$, null, null, 'confirmar duas vezes já era recusado');
update tasks set status = 'todo' where id = pg_temp.tarefa(1);
select is(pg_temp.meta('light_week'), '1/10', 'reabrir não tira progresso');
update tasks set status = 'done' where id = pg_temp.tarefa(1);
select pg_temp.sou(2);
select verify_task(pg_temp.tarefa(1));
select is(pg_temp.meta('light_week'), '1/10', 'e a mesma tarefa não conta outra vez');
select pg_temp.sou(1);
select verify_task(pg_temp.tarefa(11));
select is(pg_temp.meta('light_week') || ' ' || pg_temp.meta('tidy_garage'), '2/10 1/5', 'uma tarefa da garagem conta para os dois');
select verify_task(pg_temp.tarefa(20));
select is(pg_temp.meta('tidy_garage', '00000000-0000-0000-0000-00000047000b'), '1/5', 'num espaço que é uma garagem, contam todas');
select is(pg_temp.meta('tidy_garage'), '1/5', 'sem misturar os espaços');

select pause_space_goal('00000000-0000-0000-0000-00000047000a', 'light_week');
select verify_task(pg_temp.tarefa(2));
select is(pg_temp.meta('light_week'), '2/10', 'em pausa, não avança');
select choose_space_goal('00000000-0000-0000-0000-00000047000a', 'light_week');
select is(pg_temp.meta('light_week'), '2/10', 'e retoma-se onde ficou');
reset role;
update space_goals set started_at = now() - interval '2 years' where goal_key = 'light_week';
select pg_temp.sou(1);
select verify_task(pg_temp.tarefa(n)) from generate_series(3, 9) n;
select is(pg_temp.meta('light_week'), '9/10', 'dois anos depois, continua a contar: não há prazo');
select is(pg_temp.pecas(), null, 'a recompensa só vem no fim');

-- Antes de a ganhar, a peça não se põe, por nenhum caminho
create function pg_temp.guardar(p_zone uuid, p_objects jsonb) returns timestamptz language sql as $$
  select save_zone_decoration(p_zone, null, null, p_objects, (select greatest(
    (select updated_at from zone_styles where zone_id = p_zone), (select max(updated_at) from zone_objects where zone_id = p_zone))))
$$;
select throws_ok($$ select pg_temp.guardar('00000000-0000-0000-0000-000000470f01',
  '[{"id": "00000000-0000-0000-0000-000000473001", "catalog_key": "plant_daisy", "x": 1, "y": 1, "rotation": 0, "sort_order": 0}]') $$,
  '23514', 'O espaço ainda não ganhou esta peça', 'uma recompensa por ganhar não se coloca');
select lives_ok($$ select pg_temp.guardar('00000000-0000-0000-0000-000000470f01',
  '[{"id": "00000000-0000-0000-0000-000000473001", "catalog_key": "chair", "x": 1, "y": 1, "rotation": 0, "sort_order": 0}]') $$,
  'os objetos da 1.0 colocam-se como sempre');
select throws_ok($$ update zone_objects set catalog_key = 'plant_daisy' where id = '00000000-0000-0000-0000-000000473001' $$,
  '23514', null, 'nem se troca um objeto pela recompensa');

-- O fim, com a entrega
select verify_task(pg_temp.tarefa(10));
select is(pg_temp.meta('light_week'), '10/10 cumprido', 'à décima, está cumprido');
select is(pg_temp.pecas(), 'plant_daisy', 'e o espaço ganha a planta');
select verify_task(pg_temp.tarefa(12));
select is(pg_temp.meta('light_week'), '10/10 cumprido', 'as tarefas seguintes não passam da meta');
select is(pg_temp.meta('tidy_garage'), '2/5', 'e contam para os outros objetivos');

-- O mesmo aviso repetido, como se viesse de dois aparelhos
reset role;
select advance_space_goals('00000000-0000-0000-0000-00000047000a', '{tasks,garage_tasks}', pg_temp.tarefa(12)::text)
  from generate_series(1, 5);
select is(pg_temp.meta('tidy_garage'), '2/5', 'repetir o mesmo aviso 5 vezes não conta 5 vezes');
select is((select count(*)::int from space_unlocks where item_key = 'plant_daisy'), 1, 'nem entrega outra recompensa');
select throws_ok($$ insert into space_unlocks (space_id, item_key) values ('00000000-0000-0000-0000-00000047000a', 'plant_daisy') $$,
  '23505', null, 'a própria tabela não aceita a mesma peça duas vezes');
select pg_temp.sou(2);
select is(choose_space_goal('00000000-0000-0000-0000-00000047000a', 'light_week'),
  (select id from space_goals where goal_key = 'light_week' and space_id = '00000000-0000-0000-0000-00000047000a'),
  'escolher um objetivo cumprido não o recomeça');
select is(pg_temp.meta('light_week'), '10/10 cumprido', 'continua cumprido');

-- =========================================================================
-- 5. Colocar a recompensa
-- =========================================================================
select throws_ok($$ select pg_temp.guardar('00000000-0000-0000-0000-000000470f01', '[]') $$, '42501', null,
  'decorar continua a ser só dos admins');
select pg_temp.sou(1);
select lives_ok($$ select pg_temp.guardar('00000000-0000-0000-0000-000000470f01',
  '[{"id": "00000000-0000-0000-0000-000000473001", "catalog_key": "chair", "x": 1, "y": 1, "rotation": 0, "sort_order": 0},
    {"id": "00000000-0000-0000-0000-000000473002", "catalog_key": "plant_daisy", "x": 200, "y": 1, "rotation": 0, "sort_order": 1}]') $$,
  'depois de ganha, coloca-se');
select is((select size from zone_plants where object_id = '00000000-0000-0000-0000-000000473002'), 'small', 'e cresce como as outras plantas');
reset role;
delete from space_unlocks where item_key = 'plant_daisy';
select pg_temp.sou(1);
select lives_ok($$ select pg_temp.guardar('00000000-0000-0000-0000-000000470f01',
  '[{"id": "00000000-0000-0000-0000-000000473002", "catalog_key": "plant_daisy", "x": 300, "y": 1, "rotation": 0, "sort_order": 1}]') $$,
  'uma peça que já está na divisão nunca é recusada, nem numa gravação da 1.0');

-- =========================================================================
-- 6. Despensa cheia: os artigos comprados
-- =========================================================================
select choose_space_goal('00000000-0000-0000-0000-00000047000a', 'full_pantry');
select pg_temp.sou(2);
update shopping_items set status = 'bought' where id = pg_temp.artigo(1);
select is(pg_temp.meta('full_pantry'), '1/15', 'um artigo comprado conta');
update shopping_items set status = 'needed' where id = pg_temp.artigo(1);
update shopping_items set status = 'bought' where id = pg_temp.artigo(1);
select is(pg_temp.meta('full_pantry'), '1/15', 'desmarcar e voltar a marcar não conta duas vezes');
select pg_temp.sou(1);
update shopping_items set status = 'cancelled' where id = pg_temp.artigo(2);
select is(pg_temp.meta('full_pantry'), '1/15', 'um artigo cancelado não conta');
select pg_temp.sou(2);
update shopping_items set status = 'bought' where id in (select pg_temp.artigo(n) from generate_series(3, 17) n);
select is(pg_temp.meta('full_pantry'), '15/15 cumprido', 'vários de uma vez param na meta');
select is(pg_temp.pecas(), 'fruit_basket', 'e entregam uma recompensa');
select pg_temp.sou(1);
delete from shopping_items where id = pg_temp.artigo(1);
select is(pg_temp.meta('full_pantry'), '15/15 cumprido', 'apagar um artigo não desfaz nada');

-- =========================================================================
-- 7. Jardim feliz: semanas com todas as plantas regadas
-- =========================================================================
select pg_temp.sou(1);
select pg_temp.guardar('00000000-0000-0000-0000-000000470f01',
  '[{"id": "00000000-0000-0000-0000-000000473002", "catalog_key": "plant_daisy", "x": 300, "y": 1, "rotation": 0, "sort_order": 0},
    {"id": "00000000-0000-0000-0000-000000473003", "catalog_key": "plant_fern", "x": 500, "y": 1, "rotation": 0, "sort_order": 1}]');
select choose_space_goal('00000000-0000-0000-0000-00000047000a', 'happy_garden');
reset role;
update space_goals set started_at = now() - interval '1 day' where goal_key = 'happy_garden';
update zone_plants set watered_at = now() - interval '5 days';
create function pg_temp.regar(n int) returns void language sql as $$
  update zone_plants set last_care = 'water' where object_id = ('00000000-0000-0000-0000-00000047300' || n)::uuid
$$;
grant execute on function pg_temp.regar(int) to authenticated;
select pg_temp.sou(2);
select pg_temp.regar(2);
select is(pg_temp.meta('happy_garden'), '0/2', 'regar só uma das plantas ainda não conta');
select pg_temp.regar(3);
select is(pg_temp.meta('happy_garden'), '1/2', 'com todas regadas, a semana conta');
select pg_temp.regar(2);
select is(pg_temp.meta('happy_garden'), '1/2', 'uma vez por semana');
reset role;
-- Passaram três semanas sem ninguém regar
update space_goals set started_at = now() - interval '23 days' where goal_key = 'happy_garden';
update zone_plants set watered_at = now() - interval '22 days';
select is(pg_temp.meta('happy_garden'), '1/2', 'as semanas falhadas não tiram as que já contaram');
select pg_temp.sou(4);
update zone_plants set last_care = 'prune' where object_id = '00000000-0000-0000-0000-000000473003' and size <> 'small';
select pg_temp.regar(2);
select pg_temp.regar(3);
select is(pg_temp.meta('happy_garden'), '2/2 cumprido', 'não precisam de ser seguidas');
select is(pg_temp.pecas(), 'fruit_basket, watering_can', 'e vem o regador');

-- =========================================================================
-- 8. Quem lê, e sem comparar pessoas
-- =========================================================================
select is((select count(*)::int from space_goals where space_id = '00000000-0000-0000-0000-00000047000a'), 4,
  'todos os membros veem o progresso, mesmo sem verem as tarefas dos outros');
select is((select count(*)::int from space_unlocks), 2, 'e as peças ganhas');
select pg_temp.sou(3);
select is((select count(*)::int from space_goals) + (select count(*)::int from space_unlocks), 0, 'quem é de fora não vê nada');
select is((select count(*)::int from goal_catalog), 4, 'mas lê os objetivos que existem');
reset role;
set local role anon;
select throws_ok($$ select * from space_goals $$, '42501', null, 'sem sessão não se lê o progresso');
select throws_ok($$ select choose_space_goal('00000000-0000-0000-0000-00000047000a', 'light_week') $$, '42501', null, 'nem se escolhe');
reset role;
select is_empty($$ select conrelid::regclass::text from pg_constraint
    where contype = 'f' and confrelid in ('auth.users'::regclass, 'public.profiles'::regclass)
      and conrelid in ('public.goal_catalog'::regclass, 'public.space_goals'::regclass,
                       'public.space_goal_steps'::regclass, 'public.space_unlocks'::regclass) $$,
  'nenhuma destas tabelas aponta para pessoas: a exportação não muda');

-- =========================================================================
-- 9. Desligar a meio e apagar
-- =========================================================================
update feature_flags set enabled = false where key = 'space_goals';
select pg_temp.sou(1);
select verify_task(pg_temp.tarefa(13));
select is(pg_temp.meta('tidy_garage'), '2/5', 'desligar o interruptor para tudo, sem perder o que está feito');
reset role;
select lives_ok($$ delete from spaces where id = '00000000-0000-0000-0000-00000047000a' $$, 'apagar o espaço leva os objetivos');
select is((select count(*)::int from space_goals where space_id = '00000000-0000-0000-0000-00000047000a')
        + (select count(*)::int from space_unlocks where space_id = '00000000-0000-0000-0000-00000047000a'), 0, 'e as peças ganhas');

select * from finish();
rollback;
