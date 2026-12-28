begin;
create extension if not exists pgtap with schema extensions;
select plan(20);

-- Utilizadores de teste: A (admin), B (member), C (estranho)
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.pt'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.pt'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.pt');

-- Helper para trocar de utilizador
create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- ========== Criação de espaço ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
insert into public.spaces (id, name, kind, created_by)
values ('11111111-1111-1111-1111-111111111111', 'Casa Teste', 'house',
        '00000000-0000-0000-0000-00000000000a');

select is(
  (select role::text || '/' || relationship::text from space_members
    where user_id = '00000000-0000-0000-0000-00000000000a'),
  'admin/owner', 'Criador fica admin e owner');

select throws_ok(
  $$ insert into spaces (name, created_by)
     values ('Falso', '00000000-0000-0000-0000-00000000000b') $$,
  '42501', null, 'Não se cria espaço em nome de outro');

select lives_ok(
  $$ insert into spaces (name, kind, created_by)
     values ('Escritório', 'shared_office', '00000000-0000-0000-0000-00000000000a') $$,
  'Novo tipo shared_office aceite');

-- ========== Convite e entrada de B ==========
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into space_invites (id, space_id, token, role, relationship, invited_by)
values ('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111',
        'tok-b', 'member', 'tenant', '00000000-0000-0000-0000-00000000000a');
set local role authenticated;

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select throws_ok(
  $$ insert into space_members (space_id, user_id)
     values ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000b') $$,
  '42501', null, 'Insert direto em space_members bloqueado');

select is(accept_invite('tok-b'), '11111111-1111-1111-1111-111111111111'::uuid,
  'B aceita convite');
select is((select relationship::text from space_members
            where user_id = '00000000-0000-0000-0000-00000000000b'),
  'tenant', 'Relação do convite é aplicada');
select throws_ok($$ select accept_invite('tok-b') $$, 'P0001', null,
  'Convite não pode ser reutilizado');

-- ========== Leitura ==========
select is((select count(*) from spaces)::int, 1, 'B vê apenas o espaço onde é membro');
select is((select count(*) from space_members)::int, 2, 'B vê os membros do espaço');
select is((select count(*) from space_invites)::int, 0, 'Member não vê convites');

select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select is((select count(*) from spaces)::int, 0, 'Estranho não vê espaços');
select is((select count(*) from space_members)::int, 0, 'Estranho não vê membros');
select throws_ok($$ select accept_invite('nao-existe') $$, 'P0001', null,
  'Token inválido falha');

-- ========== Papéis ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
update space_members set role = 'admin'
 where user_id = '00000000-0000-0000-0000-00000000000b';
select is((select role::text from space_members
            where user_id = '00000000-0000-0000-0000-00000000000b'),
  'member', 'Member não se promove a admin');

update spaces set name = 'Hack' where id = '11111111-1111-1111-1111-111111111111';
select is((select name from spaces where id = '11111111-1111-1111-1111-111111111111'),
  'Casa Teste', 'Member não altera o espaço');

-- ========== Visibilidade ==========
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
update space_members set can_see_expenses = false
 where user_id = '00000000-0000-0000-0000-00000000000b';

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select ok(not can_see('11111111-1111-1111-1111-111111111111', 'expenses'),
  'Admin pode esconder despesas a um member');
select ok(can_see('11111111-1111-1111-1111-111111111111', 'others_tasks'),
  'Restantes flags mantêm-se');

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
update space_members set role = 'admin'
 where user_id = '00000000-0000-0000-0000-00000000000b';
select ok((select can_see_expenses from space_members
            where user_id = '00000000-0000-0000-0000-00000000000b'),
  'Promover a admin repõe visibilidade total');

-- ========== Último admin ==========
update space_members set role = 'member'
 where user_id = '00000000-0000-0000-0000-00000000000b';
select throws_ok(
  $$ delete from space_members
     where space_id = '11111111-1111-1111-1111-111111111111'
       and user_id = '00000000-0000-0000-0000-00000000000a' $$,
  'P0001', 'O espaço precisa de pelo menos um admin', 'Último admin não pode sair');

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
delete from space_members where user_id = '00000000-0000-0000-0000-00000000000b';
select is((select count(*) from spaces)::int, 0, 'Member pode sair do espaço');

select * from finish();
rollback;