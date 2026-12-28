-- 0043 (C1): testes pgTAP de segurança e limites. Cobre A-05, A-06, A-09, A-15,
-- A-16 e A-17, e confirma que os pedidos da app 1.0 continuam a passar.
begin;
create extension if not exists pgtap with schema extensions;
select plan(53);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000000043' || lpad(n::text, 2, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
-- Quem participa numa despesa, no formato da app
create function pg_temp.partes(variadic ns int[]) returns jsonb language sql immutable as $$
  select jsonb_agg(jsonb_build_object('user_id', pg_temp.pessoa(n))) from unnest(ns) n
$$;
grant execute on function pg_temp.pessoa(int), pg_temp.sou(int), pg_temp.partes(int[]) to authenticated;

-- 1 Ana (dona e admin), 2 Bruno (aceita aparecer no ranking), 3 Carla, 4 Duarte.
-- 5 Eva é de fora.
insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.pessoa(n), 'p' || n || '.43@test.pt', jsonb_build_object('display_name', 'Pessoa ' || n)
  from generate_series(1, 5) n;
insert into spaces (id, name, created_by)
values ('00000000-0000-0000-0000-00000043000a', 'Casa 43', pg_temp.pessoa(1));
insert into space_members (space_id, user_id, show_in_ranking)
select '00000000-0000-0000-0000-00000043000a', pg_temp.pessoa(n), n = 2 from generate_series(2, 4) n;
insert into points_events (space_id, user_id, reason, points, note, created_by) values
  ('00000000-0000-0000-0000-00000043000a', pg_temp.pessoa(2), 'manual_adjust', 5, 'Nota sobre o Bruno', pg_temp.pessoa(1)),
  ('00000000-0000-0000-0000-00000043000a', pg_temp.pessoa(3), 'manual_adjust', 3, 'Nota sobre a Carla', pg_temp.pessoa(1));
insert into floorplans (id, space_id, grid_cols, grid_rows)
values ('00000000-0000-0000-0000-00000043000f', '00000000-0000-0000-0000-00000043000a', 10, 8);
insert into zones (id, floorplan_id, space_id, name, x, y, width, height)
values ('00000000-0000-0000-0000-000000430f01', '00000000-0000-0000-0000-00000043000f',
        '00000000-0000-0000-0000-00000043000a', 'Sala', 6, 4, 4, 4);

-- =========================================================================
-- A-05: notas de pontos
-- =========================================================================
select pg_temp.sou(3);
select results_eq($$ select note from points_events $$, $$ values ('Nota sobre a Carla') $$,
  'A-05: a Carla só lê a nota dela, mesmo com o Bruno no ranking');
select results_eq($$ select user_id, total::int from points_balance $$,
  $$ select pg_temp.pessoa(3), 3 $$, 'A-05: e a vista dos saldos segue a mesma regra');
select is((select (r ->> 'total')::int
             from jsonb_array_elements(space_dashboard('00000000-0000-0000-0000-00000043000a') -> 'ranking') r
            where r ->> 'user_id' = pg_temp.pessoa(2)::text),
  5, 'A-05: o ranking continua a mostrar à Carla o total do Bruno');
select is(position('Nota sobre' in space_dashboard('00000000-0000-0000-0000-00000043000a')::text),
  0, 'A-05: mas nenhuma nota');
select pg_temp.sou(2);
select results_eq($$ select note from points_events $$, $$ values ('Nota sobre o Bruno') $$,
  'A-05: o Bruno lê a dele');
select pg_temp.sou(1);
select is((select count(*)::int from points_events), 2, 'A-05: a admin lê todas');
select pg_temp.sou(5);
select is((select count(*)::int from points_events), 0, 'A-05: quem é de fora não lê nenhuma');

-- =========================================================================
-- A-06: despesas entre terceiros
-- =========================================================================
select pg_temp.sou(2);
select throws_ok($$ select create_expense('00000000-0000-0000-0000-00000043000a', 'Entre os outros', 1000,
    pg_temp.pessoa(3), 'equal', pg_temp.partes(3, 4)) $$,
  '42501', 'Só registas despesas que pagaste ou em que participas',
  'A-06: o Bruno não regista uma despesa entre a Carla e o Duarte');
select lives_ok($$ select create_expense('00000000-0000-0000-0000-00000043000a', 'Paguei eu', 1000,
    pg_temp.pessoa(2), 'equal', pg_temp.partes(3, 4)) $$, 'A-06: regista uma que pagou');
select lives_ok($$ select create_expense('00000000-0000-0000-0000-00000043000a', 'Participo', 1000,
    pg_temp.pessoa(3), 'equal', pg_temp.partes(2, 3)) $$, 'A-06: e uma em que participa');
select pg_temp.sou(1);
select lives_ok($$ select create_expense('00000000-0000-0000-0000-00000043000a', 'Pela casa', 1000,
    pg_temp.pessoa(3), 'equal', pg_temp.partes(3, 4)) $$, 'A-06: a admin regista por outros');
reset role;
select is((select count(*)::int from expenses where space_id = '00000000-0000-0000-0000-00000043000a'),
  3, 'A-06: a recusa não deixa rasto');

-- =========================================================================
-- A-09 e A-15: limites de texto
-- =========================================================================
create temp table textos (n int generated always as identity, descricao text, comando text, maximo int) on commit drop;
grant select on textos to authenticated;
insert into textos (descricao, comando, maximo) values
  ('nome do espaço',       $$update spaces set name = %L where id = '00000000-0000-0000-0000-00000043000a'$$, null),
  ('nome da divisão',      $$update zones set name = %L where id = '00000000-0000-0000-0000-000000430f01'$$, null),
  ('título da tarefa',     $$insert into tasks (space_id, title) values ('00000000-0000-0000-0000-00000043000a', %L)$$, null),
  ('título da regra',      $$insert into task_rules (space_id, title, recurrence) values ('00000000-0000-0000-0000-00000043000a', %L, 'daily')$$, null),
  ('título da despesa',    $$select create_expense('00000000-0000-0000-0000-00000043000a', %L, 100, pg_temp.pessoa(1), 'equal', pg_temp.partes(1))$$, null),
  ('nome da compra',       $$insert into shopping_items (space_id, name) values ('00000000-0000-0000-0000-00000043000a', %L)$$, null),
  ('nome do modelo',       $$insert into floorplan_templates (space_id, space_kind, name_key) values ('00000000-0000-0000-0000-00000043000a', 'house', %L)$$, 80),
  ('descrição da tarefa',  $$insert into tasks (space_id, title, description) values ('00000000-0000-0000-0000-00000043000a', 'Varrer', %L)$$, 2000),
  ('unidade da compra',    $$insert into shopping_items (space_id, name, unit) values ('00000000-0000-0000-0000-00000043000a', 'Leite', %L)$$, 20),
  ('nota dos pontos',      $$select adjust_points('00000000-0000-0000-0000-00000043000a', pg_temp.pessoa(3), 1, %L)$$, 500),
  ('email do convite',     $$insert into space_invites (space_id, invited_by, email) values ('00000000-0000-0000-0000-00000043000a', pg_temp.pessoa(1), %L)$$, 254),
  ('endereço do avatar',   $$update profiles set avatar_url = %L where id = pg_temp.pessoa(1)$$, 2048);
select pg_temp.sou(1);
select throws_ok(format(comando, '   '), '23514', null, 'A-15: ' || descricao || ' só com espaços é recusado')
  from textos where maximo is null or descricao = 'nome do modelo' order by n;
select lives_ok(format(comando, repeat('a', maximo)), 'A-09: ' || descricao || ' com ' || maximo || ' é aceite')
  from textos where maximo is not null order by n;
select throws_ok(format(comando, repeat('a', maximo + 1)), '23514', null,
    'A-09: ' || descricao || ' com ' || maximo + 1 || ' é recusado')
  from textos where maximo is not null order by n;
select lives_ok($$ select adjust_points('00000000-0000-0000-0000-00000043000a', pg_temp.pessoa(3), 1,
    repeat(U&'\+01F469\200D\+01F33E', 160)) $$,
  'A-09: uma nota de 160 emojis compostos, que a app 1.0 aceita, passa');

-- O que já existia fora dos limites continua a poder usar-se
reset role;
alter table tasks disable trigger user;
insert into tasks (id, space_id, title, description, created_by, assignee_id) values
  ('00000000-0000-0000-0000-000000430701', '00000000-0000-0000-0000-00000043000a', '   ', repeat('a', 5000),
   pg_temp.pessoa(2), pg_temp.pessoa(2));
alter table tasks enable trigger user;
select pg_temp.sou(2);
select lives_ok($$ update tasks set status = 'done' where id = '00000000-0000-0000-0000-000000430701' $$,
  'A-15: uma tarefa antiga só com espaços no título ainda se conclui');
select lives_ok($$ update tasks set title = '   ', description = repeat('a', 5000)
    where id = '00000000-0000-0000-0000-000000430701' $$,
  'A-09: e gravar outra vez os mesmos textos também passa');
select throws_ok($$ update tasks set description = repeat('b', 5000) where id = '00000000-0000-0000-0000-000000430701' $$,
  '23514', null, 'A-09: mas um texto novo já tem de respeitar o limite');

-- =========================================================================
-- A-16: convites
-- =========================================================================
select pg_temp.sou(1);
select lives_ok($$ insert into space_invites (space_id, invited_by, role)
    values ('00000000-0000-0000-0000-00000043000a', pg_temp.pessoa(1), 'member') $$,
  'A-16: o convite da app 1.0 continua a criar-se');
select ok((select bool_and(length(token) >= 32 and expires_at between now() + interval '1 hour' and now() + interval '30 days')
             from space_invites where space_id = '00000000-0000-0000-0000-00000043000a'),
  'A-16: com o código e a validade do servidor');
select throws_ok($$ insert into space_invites (space_id, invited_by, token)
    values ('00000000-0000-0000-0000-00000043000a', pg_temp.pessoa(1), 'facil') $$,
  '42501', null, 'A-16: nem a admin escolhe o código');
select throws_ok($$ insert into space_invites (space_id, invited_by, expires_at)
    values ('00000000-0000-0000-0000-00000043000a', pg_temp.pessoa(1), '2099-01-01') $$,
  '42501', null, 'A-16: nem a validade');
select pg_temp.sou(2);
select throws_ok($$ insert into space_invites (space_id, invited_by, role)
    values ('00000000-0000-0000-0000-00000043000a', pg_temp.pessoa(2), 'admin') $$,
  '42501', null, 'A-16: um membro continua sem criar convites');

-- =========================================================================
-- A-17: grelha e rotação
-- =========================================================================
select pg_temp.sou(1);
select throws_ok($$ insert into zones (floorplan_id, space_id, name, x, y, width, height)
    values ('00000000-0000-0000-0000-00000043000f', '00000000-0000-0000-0000-00000043000a', 'Larga', 9, 0, 2, 1) $$,
  '23514', 'A divisão não cabe na grelha da planta', 'A-17: divisão que sai pela direita');
select throws_ok($$ insert into zones (floorplan_id, space_id, name, x, y, width, height)
    values ('00000000-0000-0000-0000-00000043000f', '00000000-0000-0000-0000-00000043000a', 'Alta', 0, 7, 1, 2) $$,
  '23514', 'A divisão não cabe na grelha da planta', 'A-17: divisão que sai por baixo');
select lives_ok($$ insert into zones (floorplan_id, space_id, name, x, y, width, height)
    values ('00000000-0000-0000-0000-00000043000f', '00000000-0000-0000-0000-00000043000a', 'Canto', 9, 7, 1, 1) $$,
  'A-17: divisão no último quadrado');
select throws_ok($$ update zones set x = 7 where id = '00000000-0000-0000-0000-000000430f01' $$,
  '23514', 'A divisão não cabe na grelha da planta', 'A-17: arrastar uma divisão para fora');
select throws_ok($$ update floorplans set grid_cols = 9 where id = '00000000-0000-0000-0000-00000043000f' $$,
  '23514', 'Há divisões que não cabem na grelha nova', 'A-17: encolher a grelha por cima das divisões');
select lives_ok($$ update floorplans set grid_cols = 12 where id = '00000000-0000-0000-0000-00000043000f' $$,
  'A-17: aumentar a grelha passa');
reset role;
alter table zones disable trigger user;
update zones set x = 40 where id = '00000000-0000-0000-0000-000000430f01';
alter table zones enable trigger user;
select pg_temp.sou(1);
select lives_ok($$ update zones set name = 'Sala antiga', x = 40, y = 4, width = 4, height = 4
    where id = '00000000-0000-0000-0000-000000430f01' $$,
  'A-17: uma divisão antiga fora da grelha ainda muda de nome');
select lives_ok($$ update zones set x = 0 where id = '00000000-0000-0000-0000-000000430f01' $$,
  'A-17: e pode voltar para dentro');
reset role;
insert into task_rules (id, space_id, title, recurrence)
values ('00000000-0000-0000-0000-000000430801', '00000000-0000-0000-0000-00000043000a', 'Lixo', 'daily');
select throws_ok($$ insert into task_rule_members (rule_id, user_id, position)
    values ('00000000-0000-0000-0000-000000430801', pg_temp.pessoa(2), -1) $$,
  '23514', null, 'A-17: posição negativa na rotação');
select pg_temp.sou(1);
select lives_ok($$ select replace_task_rule_members('00000000-0000-0000-0000-000000430801',
    array[pg_temp.pessoa(3), pg_temp.pessoa(2)]) $$, 'A-17: a rotação da app continua a gravar');

-- =========================================================================
-- Funções
-- =========================================================================
reset role;
select is((select string_agg(oid::regprocedure::text, ', ') from pg_proc
            where pronamespace = 'public'::regnamespace and prosecdef
              and not coalesce(proconfig, '{}') @> array['search_path=public, pg_temp']),
  null, 'todas as SECURITY DEFINER têm search_path = public, pg_temp');
select is((select string_agg(oid::regprocedure::text, ', ') from pg_proc p
            where pronamespace = 'public'::regnamespace
              and (has_function_privilege('anon', oid, 'execute')
                   or exists (select 1 from aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a where a.grantee = 0))),
  null, 'nenhuma função dá EXECUTE a public ou anon');

-- Uma tabela temporária com o nome de uma da app não engana as verificações
select pg_temp.sou(5);
create temp table space_members (space_id uuid, user_id uuid, role text) on commit drop;
insert into space_members values ('00000000-0000-0000-0000-00000043000a', pg_temp.pessoa(5), 'admin');
grant select on pg_temp.space_members to public;
select is(is_admin('00000000-0000-0000-0000-00000043000a'), false,
  'uma tabela temporária space_members não faz ninguém admin');

select * from finish();
rollback;
