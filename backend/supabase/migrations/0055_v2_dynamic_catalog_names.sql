alter table public.decor_catalog
  add column name_pt text
  constraint decor_catalog_name_pt_check check (
    char_length(btrim(name_pt)) between 1 and 60
    and name_pt !~ '[[:cntrl:]]'
    and strpos(name_pt, chr(8211)) = 0
    and strpos(name_pt, chr(8212)) = 0
  );

comment on column public.decor_catalog.name_pt is
  'Nome opcional em português de Portugal. Sem nome, a app usa a categoria.';
