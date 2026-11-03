-- ========== Ranking opt-in ==========
select is((select count(*)::int from points_events
            where user_id = '00000000-0000-0000-0000-00000000000b'), 0,
  'C não vê pontos de B (ranking desligado)');

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select is((select total from points_balance), 30, 'B vê os seus pontos');

update space_members set show_in_ranking = true
 where user_id = '00000000-0000-0000-0000-00000000000b';
select ok(not (select show_in_ranking from space_members
                where user_id = '00000000-0000-0000-0000-00000000000b'),
  'Update direto continua bloqueado');

select lives_ok(
  $$ select set_my_ranking('11111111-1111-1111-1111-111111111111', true) $$,
  'B liga o seu ranking');

select pg_temp.login('00000000-0000-0000-0000-00000000000d');
select throws_ok(
  $$ select set_my_ranking('11111111-1111-1111-1111-111111111111', true) $$,
  'P0001', 'Não és membro deste espaço', 'Estranho não entra no ranking');

select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select is((select total from points_balance
            where user_id = '00000000-0000-0000-0000-00000000000b'), 30,
  'Com opt-in, C vê pontos de B');