begin;
select plan(11);

select has_column('public', 'decor_catalog', 'name_pt', 'Nome disponível');
select lives_ok($$update public.decor_catalog set name_pt = null where key = 'chair'$$);
select lives_ok($$update public.decor_catalog set name_pt = ' A ' where key = 'chair'$$);
select lives_ok($$update public.decor_catalog set name_pt = repeat('á',60) where key = 'chair'$$);
select throws_ok($$update public.decor_catalog set name_pt = '  ' where key = 'chair'$$,'23514');
select throws_ok($$update public.decor_catalog set name_pt = repeat('a',61) where key = 'chair'$$,'23514');
select throws_ok($$update public.decor_catalog set name_pt = chr(8211) where key = 'chair'$$,'23514');
select throws_ok($$update public.decor_catalog set name_pt = chr(8212) where key = 'chair'$$,'23514');

select ok(not has_table_privilege('anon', 'public.decor_catalog', 'INSERT, UPDATE, DELETE'));
set local role authenticated;
select is((select name_pt from public.decor_catalog where key = 'chair'), repeat('á',60));
select throws_ok($$update public.decor_catalog set name_pt = null$$,'42501');
reset role;
select * from finish();
rollback;
