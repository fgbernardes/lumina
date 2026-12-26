-- 0036: só o dono muda o nome do espaço (GC-10).
begin;
create extension if not exists pgtap with schema extensions;
select plan(8);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000036a1', 'a36@test.pt'),
  ('00000000-0000-0000-0000-0000000036e1', 'e36@test.pt'),
  ('00000000-0000-0000-0000-0000000036b1', 'b36@test.pt'),
  ('00000000-0000-0000-0000-0000000036f1', 'f36@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- Tenta renomear e devolve quantas linhas mudaram.
create or replace function pg_temp.rename(p_name text) returns int language plpgsql as $$
declare n int;
begin
  update public.spaces set name = p_name
   where id = '00000000-0000-0000-0000-000000003601';
  get diagnostics n = row_count;
  return n;
end $$;

-- A (owner), E (admin convidado), B (membro) e F (de fora)
insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-000000003601', 'Casa 36', '00000000-0000-0000-0000-0000000036a1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-000000003601', '00000000-0000-0000-0000-0000000036e1', 'admin', 'other'),
  ('00000000-0000-0000-0000-000000003601', '00000000-0000-0000-0000-0000000036b1', 'member', 'tenant');

select pg_temp.login('00000000-0000-0000-0000-0000000036e1');
select is(pg_temp.rename('Do admin'), 0, 'Admin convidado não renomeia o espaço');
select pg_temp.login('00000000-0000-0000-0000-0000000036b1');
select is(pg_temp.rename('Do membro'), 0, 'Membro não renomeia o espaço');
select pg_temp.login('00000000-0000-0000-0000-0000000036f1');
select is(pg_temp.rename('De fora'), 0, 'Quem é de fora não renomeia o espaço');
reset role;
select is((select name from public.spaces where id = '00000000-0000-0000-0000-000000003601'),
  'Casa 36', 'O nome ficou como estava');

select pg_temp.login('00000000-0000-0000-0000-0000000036a1');
select is(pg_temp.rename('Casa nova'), 1, 'O dono renomeia o espaço');

-- Depois de passar a posse, a permissão segue com ela.
select lives_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003601',
                                     '00000000-0000-0000-0000-0000000036e1')$$,
  'O dono passa a posse ao admin');
select is(pg_temp.rename('Do antigo dono'), 0, 'O antigo dono, ainda admin, já não renomeia');
select pg_temp.login('00000000-0000-0000-0000-0000000036e1');
select is(pg_temp.rename('Do novo dono'), 1, 'O novo dono renomeia');

select * from finish();
rollback;
