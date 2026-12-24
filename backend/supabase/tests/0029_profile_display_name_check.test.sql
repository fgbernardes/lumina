-- 0029: S9 (R-25) profiles.display_name entre 1 e 60 caracteres após btrim
begin;
select plan(4);

insert into auth.users (id, email) values
  ('99999999-0000-0000-0000-000000000001', 's9@lumina.test')
on conflict (id) do nothing;

insert into public.profiles (id, display_name) values
  ('99999999-0000-0000-0000-000000000001', 'Ana Silva')
on conflict (id) do update set display_name = excluded.display_name;

set local role authenticated;
select set_config('request.jwt.claim.sub', '99999999-0000-0000-0000-000000000001', true);

select throws_ok(
  $$update public.profiles set display_name = '   ' where id = '99999999-0000-0000-0000-000000000001'$$,
  '23514',
  null,
  'S9: display_name só com espaços é recusado (23514)'
);

select throws_ok(
  $$update public.profiles set display_name = '' where id = '99999999-0000-0000-0000-000000000001'$$,
  '23514',
  null,
  'S9: display_name vazio é recusado (23514)'
);

select throws_ok(
  $$update public.profiles set display_name = repeat('a', 61) where id = '99999999-0000-0000-0000-000000000001'$$,
  '23514',
  null,
  'S9: display_name com 61 caracteres é recusado (23514)'
);

select lives_ok(
  $$update public.profiles set display_name = repeat('a', 60) where id = '99999999-0000-0000-0000-000000000001'$$,
  'S9: display_name com 60 caracteres é aceite'
);

select * from finish();
rollback;
