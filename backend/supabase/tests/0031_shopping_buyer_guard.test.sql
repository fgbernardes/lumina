-- 0031: quem comprou e quando são sempre do servidor (revisão do Claude de 24/12)
-- e regressão do S1: porque é que caducam todos os convites do espaço
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000031a1', 'a31@test.pt'),
  ('00000000-0000-0000-0000-0000000031b1', 'b31@test.pt'),
  ('00000000-0000-0000-0000-0000000031e1', 'e31@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- A (owner/admin), E (admin convidado), B (membro)
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-000000003101', 'Casa 31', '00000000-0000-0000-0000-0000000031a1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-000000003101', '00000000-0000-0000-0000-0000000031e1', 'admin', 'other'),
  ('00000000-0000-0000-0000-000000003101', '00000000-0000-0000-0000-0000000031b1', 'member', 'other');

-- =========================================================================
-- Compras: bought_by e bought_at não se escrevem à mão
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000031b1');
insert into public.shopping_items (id, space_id, name) values
  ('00000000-0000-0000-0000-000000003111', '00000000-0000-0000-0000-000000003101', 'Leite');

select throws_ok(
  $$update public.shopping_items
       set status = 'bought', bought_by = '00000000-0000-0000-0000-0000000031a1'
     where id = '00000000-0000-0000-0000-000000003111'$$,
  '42501', 'Quem comprou e quando são preenchidos automaticamente',
  'Comprar em nome de outra pessoa é recusado'
);
select throws_ok(
  $$update public.shopping_items set bought_at = now() - interval '1 year'
     where id = '00000000-0000-0000-0000-000000003111'$$,
  '42501', 'Quem comprou e quando são preenchidos automaticamente',
  'bought_at não se escreve à mão'
);
select lives_ok(
  $$update public.shopping_items set status = 'bought'
     where id = '00000000-0000-0000-0000-000000003111'$$,
  'Marcar como comprado continua a funcionar'
);
select is(
  (select bought_by from public.shopping_items where id = '00000000-0000-0000-0000-000000003111'),
  '00000000-0000-0000-0000-0000000031b1'::uuid,
  'Quem comprou é quem marcou'
);

select pg_temp.login('00000000-0000-0000-0000-0000000031a1');
select throws_ok(
  $$update public.shopping_items set bought_by = '00000000-0000-0000-0000-0000000031a1'
     where id = '00000000-0000-0000-0000-000000003111'$$,
  '42501', 'Quem comprou e quando são preenchidos automaticamente',
  'Nem o admin troca quem comprou um item já comprado'
);
select lives_ok(
  $$update public.shopping_items set name = 'Leite magro'
     where id = '00000000-0000-0000-0000-000000003111'$$,
  'Mudar o nome de um item comprado continua a funcionar'
);

select lives_ok(
  $$update public.shopping_items set status = 'needed'
     where id = '00000000-0000-0000-0000-000000003111'$$,
  'Voltar a pôr por comprar continua a funcionar'
);
select ok(
  (select bought_by is null and bought_at is null
     from public.shopping_items where id = '00000000-0000-0000-0000-000000003111'),
  'Um item por comprar não tem comprador nem data'
);
update public.shopping_items set status = 'bought'
 where id = '00000000-0000-0000-0000-000000003111';
select is(
  (select bought_by from public.shopping_items where id = '00000000-0000-0000-0000-000000003111'),
  '00000000-0000-0000-0000-0000000031a1'::uuid,
  'Comprado de novo por outra pessoa, fica a pessoa nova'
);

-- Apagar a conta de quem comprou continua a pôr bought_by a null
reset role;
select set_config('request.jwt.claims', '', true);
update public.shopping_items set bought_by = '00000000-0000-0000-0000-0000000031b1'
 where id = '00000000-0000-0000-0000-000000003111';
select pg_temp.login('00000000-0000-0000-0000-0000000031b1');
select lives_ok(
  $$select public.delete_my_account()$$,
  'Quem comprou itens consegue apagar a conta'
);
reset role;
select ok(
  (select status = 'bought' and bought_by is null
     from public.shopping_items where id = '00000000-0000-0000-0000-000000003111'),
  'O item fica comprado, sem comprador'
);

-- =========================================================================
-- S1 (regressão): qualquer admin lê os tokens dos convites dos outros admins,
-- por isso caducam todos, e não só os que o admin removido criou
-- =========================================================================
select pg_temp.login('00000000-0000-0000-0000-0000000031a1');
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into public.space_invites (space_id, token, role, invited_by)
  values ('00000000-0000-0000-0000-000000003101', 'tok-31-a', 'admin', '00000000-0000-0000-0000-0000000031a1');
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-0000000031e1');
select is(
  (select count(*)::int from public.space_invites where token = 'tok-31-a'),
  1,
  'Um admin vê o token de um convite criado por outro admin'
);
select pg_temp.login('00000000-0000-0000-0000-0000000031a1');
delete from public.space_members
 where space_id = '00000000-0000-0000-0000-000000003101'
   and user_id = '00000000-0000-0000-0000-0000000031e1';
select pg_temp.login('00000000-0000-0000-0000-0000000031e1');
select throws_ok(
  $$select public.accept_invite('tok-31-a')$$,
  'P0001', 'Convite inválido ou expirado',
  'Admin removido não volta com o convite que outro admin criou'
);

select * from finish();
rollback;
