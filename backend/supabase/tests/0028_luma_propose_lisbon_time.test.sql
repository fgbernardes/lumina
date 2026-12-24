-- 0028: R-03 / S13 (luma_propose usa 20:00 no fuso Europe/Lisbon)
begin;
create extension if not exists pgtap with schema extensions;
set local timezone = 'UTC';
select plan(3);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000028a1', 'a28@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

insert into public.spaces (id, name, created_by)
  values ('00000000-0000-0000-0000-000000002801', 'Casa S13', '00000000-0000-0000-0000-0000000028a1');

select pg_temp.login('00000000-0000-0000-0000-0000000028a1');

insert into public.task_rules (id, space_id, title, points, recurrence, mode, fixed_user_id, active)
  values ('00000000-0000-0000-0000-000000002811', '00000000-0000-0000-0000-000000002801',
          'Regar plantas', 10, 'daily', 'fixed', '00000000-0000-0000-0000-0000000028a1', true);

-- Proposta num dia de verão em Lisboa (WEST = UTC+1): 20:00 Lisboa = 19:00 UTC
select public.luma_propose('00000000-0000-0000-0000-000000002801', date '2026-07-15', date '2026-07-15') as pid \gset

select is(
  (select due_at from public.luma_proposal_items where proposal_id = :'pid'::uuid limit 1),
  timestamptz '2026-07-15 19:00:00+00',
  'S13 verão: due_at em julho é 20:00 Europe/Lisbon (19:00 UTC)'
);

-- Rejeitar a proposta para poder testar também o inverno
select public.luma_reject(:'pid'::uuid);

-- Proposta num dia de inverno em Lisboa (WET = UTC+0): 20:00 Lisboa = 20:00 UTC
select public.luma_propose('00000000-0000-0000-0000-000000002801', date '2026-01-15', date '2026-01-15') as pid2 \gset

select is(
  (select due_at from public.luma_proposal_items where proposal_id = :'pid2'::uuid limit 1),
  timestamptz '2026-01-15 20:00:00+00',
  'S13 inverno: due_at em janeiro é 20:00 Europe/Lisbon (20:00 UTC)'
);

-- Privilégios: anon não pode executar luma_propose
select is(
  has_function_privilege('anon', 'public.luma_propose(uuid, date, date)', 'EXECUTE'),
  false,
  'anon não pode executar luma_propose'
);

select * from finish();
rollback;
