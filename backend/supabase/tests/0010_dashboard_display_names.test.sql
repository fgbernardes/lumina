begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-000000010a01', 'eva@test.pt', '{"display_name":"Eva"}'),
  ('00000000-0000-0000-0000-000000010b02', 'fabio@test.pt', '{"display_name":"Fábio"}');

select pg_temp.login('00000000-0000-0000-0000-000000010a01');
insert into spaces (id, name, created_by) values
  ('10101010-1010-1010-1010-101010101010', 'Casa', '00000000-0000-0000-0000-000000010a01');
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into space_invites (space_id, token, invited_by) values
  ('10101010-1010-1010-1010-101010101010', 'tok-10', '00000000-0000-0000-0000-000000010a01');
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-000000010b02');
select accept_invite('tok-10');
select set_my_ranking('10101010-1010-1010-1010-101010101010', true);

select pg_temp.login('00000000-0000-0000-0000-000000010a01');
select adjust_points('10101010-1010-1010-1010-101010101010', '00000000-0000-0000-0000-000000010b02', 7, 'x');
select create_expense('10101010-1010-1010-1010-101010101010', 'Água', 2000,
  '00000000-0000-0000-0000-000000010a01', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-000000010a01"},
    {"user_id":"00000000-0000-0000-0000-000000010b02"}]');

create temp table d10(j jsonb);
grant all on d10 to public;
insert into pg_temp.d10 select space_dashboard('10101010-1010-1010-1010-101010101010');

select is((select r->>'display_name' from pg_temp.d10, jsonb_array_elements(j->'ranking') r
            where r->>'user_id' = '00000000-0000-0000-0000-000000010b02'),
  'Fábio', 'Ranking traz display_name');
select is((select (r->>'total')::int from pg_temp.d10, jsonb_array_elements(j->'ranking') r
            where r->>'user_id' = '00000000-0000-0000-0000-000000010b02'),
  7, 'Ranking mantém o total');
select is((select b->>'display_name' from pg_temp.d10, jsonb_array_elements(j->'balances') b
            where b->>'user_id' = '00000000-0000-0000-0000-000000010a01'),
  'Eva', 'Saldos trazem display_name (Eva)');
select is((select b->>'display_name' from pg_temp.d10, jsonb_array_elements(j->'balances') b
            where b->>'user_id' = '00000000-0000-0000-0000-000000010b02'),
  'Fábio', 'Saldos trazem display_name (Fábio)');
select is((select (b->>'balance_cents')::bigint from pg_temp.d10, jsonb_array_elements(j->'balances') b
            where b->>'user_id' = '00000000-0000-0000-0000-000000010a01'),
  1000::bigint, 'Saldos mantêm balance_cents');
select ok(not has_function_privilege('anon', 'public.space_dashboard(uuid)', 'execute')
  and has_function_privilege('authenticated', 'public.space_dashboard(uuid)', 'execute'),
  'space_dashboard mantém grants (só authenticated)');

select * from finish();
rollback;
