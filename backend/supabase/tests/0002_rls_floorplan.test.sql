begin;
create extension if not exists pgtap with schema extensions;
select plan(24);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Setup: A admin de Casa e Garagem, B member de Casa, C estranho
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into spaces (id, name, created_by) values
  ('11111111-1111-1111-1111-111111111111', 'Casa', '00000000-0000-0000-0000-00000000000a'),
  ('22222222-2222-2222-2222-222222222222', 'Garagem', '00000000-0000-0000-0000-00000000000a');
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into space_invites (space_id, token, invited_by) values
  ('11111111-1111-1111-1111-111111111111', 'tok-b', '00000000-0000-0000-0000-00000000000a');
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000b'); select accept_invite('tok-b');

-- ========== Templates ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ select apply_floorplan_template('11111111-1111-1111-1111-111111111111',
                                     'a0000000-0000-0000-0000-000000000001') $$,
  'P0001', 'Só admins', 'Member não aplica templates');

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select apply_floorplan_template('11111111-1111-1111-1111-111111111111',
                                'a0000000-0000-0000-0000-000000000001');
select is((select count(*) from zones where space_id = '11111111-1111-1111-1111-111111111111')::int,
  (select count(*) from floorplan_template_zones where template_id = 'a0000000-0000-0000-0000-000000000001')::int,
  'Template T2 cria as zonas do template');
select apply_floorplan_template('11111111-1111-1111-1111-111111111111',
                                'a0000000-0000-0000-0000-000000000002');
select is((select count(*) from zones where space_id = '11111111-1111-1111-1111-111111111111')::int,
  (select count(*) from floorplan_template_zones where template_id = 'a0000000-0000-0000-0000-000000000002')::int,
  'Novo template substitui as zonas');
select is((select count(*) from floorplans where space_id = '11111111-1111-1111-1111-111111111111')::int,
  1, 'Continua a haver uma só planta');
select apply_floorplan_template('11111111-1111-1111-1111-111111111111',
                                'a0000000-0000-0000-0000-000000000001');
select apply_floorplan_template('22222222-2222-2222-2222-222222222222',
                                'a0000000-0000-0000-0000-000000000002');

-- ========== Visibilidade ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select is((select count(*) from floorplans)::int, 1, 'B vê só a planta de Casa');
select is((select count(*) from zones)::int, 7, 'B vê as zonas de Casa');
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select is((select count(*) from floorplans)::int, 0, 'Estranho não vê plantas');
select is((select count(*) from zones)::int, 0, 'Estranho não vê zonas');
select is((select count(*) from floorplan_templates where space_id is null)::int, 3,
  'Templates globais visíveis para todos');

-- ========== Member não edita zonas ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ insert into zones (floorplan_id, space_id, name, x, y, width, height)
     select id, space_id, 'Hack', 0, 0, 1, 1 from floorplans $$,
  '42501', null, 'Member não cria zonas');
update zones set name = 'Hack' where name = 'zone.kitchen';
delete from zones where name = 'zone.bathroom';
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select is((select count(*) from zones where name = 'zone.kitchen'
            and space_id = '11111111-1111-1111-1111-111111111111')::int, 1, 'Update de member não tem efeito');
select is((select count(*) from zones where space_id = '11111111-1111-1111-1111-111111111111')::int,
  7, 'Delete de member não tem efeito');

-- ========== Admin edita zonas ==========
update zones set name = 'Cozinha', color = '#FFAA00' where name = 'zone.kitchen'
   and space_id = '11111111-1111-1111-1111-111111111111';
select is((select count(*) from zones where name = 'Cozinha')::int, 1, 'Admin edita zonas');
select lives_ok(
  $$ insert into zones (floorplan_id, space_id, name, x, y, width, height)
     select id, space_id, 'Despensa', 0, 0, 1, 1 from floorplans
      where space_id = '11111111-1111-1111-1111-111111111111' $$,
  'Admin cria zonas');
delete from zones where name = 'Despensa';
select is((select count(*) from zones where name = 'Despensa')::int, 0, 'Admin apaga zonas');

-- ========== validate_zone ==========
select throws_ok(
  $$ update zones set responsible_user_id = '00000000-0000-0000-0000-00000000000c'
      where name = 'Cozinha' $$,
  'P0001', 'O responsável tem de ser membro do espaço', 'Responsável não-membro rejeitado');
select throws_ok(
  $$ insert into zones (floorplan_id, space_id, name, x, y, width, height)
     select id, '11111111-1111-1111-1111-111111111111', 'Errada', 0, 0, 1, 1 from floorplans
      where space_id = '22222222-2222-2222-2222-222222222222' $$,
  'P0001', 'Zona e planta pertencem a espaços diferentes', 'Zona de outro espaço rejeitada');

-- ========== Grelha 4-48 ==========
select throws_ok(
  $$ update floorplans set grid_cols = 3 where space_id = '11111111-1111-1111-1111-111111111111' $$,
  '23514', null, 'Grelha abaixo de 4 rejeitada');
select throws_ok(
  $$ update floorplans set grid_rows = 49 where space_id = '11111111-1111-1111-1111-111111111111' $$,
  '23514', null, 'Grelha acima de 48 rejeitada');
select lives_ok(
  $$ select create_space('Casa vazia', 'house');
     insert into floorplans (space_id, grid_cols, grid_rows)
     select id, 4, 48 from spaces where name = 'Casa vazia' $$,
  'Limites 4 e 48 aceites');

-- ========== Templates globais só de leitura ==========
select throws_ok(
  $$ insert into floorplan_templates (space_id, name_key, space_kind) values (null, 'template.hack', 'house') $$,
  '42501', null, 'Ninguém cria templates globais');
update floorplan_templates set name_key = 'hack' where id = 'a0000000-0000-0000-0000-000000000001';
delete from floorplan_template_zones where template_id = 'a0000000-0000-0000-0000-000000000001';
select is((select name_key from floorplan_templates where id = 'a0000000-0000-0000-0000-000000000001'),
  'template.t2_apartment', 'Admin não altera template global');
select is((select count(*) from floorplan_template_zones where template_id = 'a0000000-0000-0000-0000-000000000001')::int,
  7, 'Admin não apaga zonas de template global');

-- ========== clear_zone_responsible ==========
update zones set responsible_user_id = '00000000-0000-0000-0000-00000000000b' where name = 'Cozinha';
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
delete from space_members where user_id = '00000000-0000-0000-0000-00000000000b';
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select is((select responsible_user_id from zones where name = 'Cozinha'), null::uuid,
  'Quem sai deixa de ser responsável');

select * from finish();
rollback;
