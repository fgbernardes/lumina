-- Templates globais (space_id null), grelha 12x12
insert into public.floorplan_templates (id, space_id, name_key, space_kind) values
  ('a0000000-0000-0000-0000-000000000001', null, 'template.t2_apartment', 'house'),
  ('a0000000-0000-0000-0000-000000000002', null, 'template.garage',       'garage'),
  ('a0000000-0000-0000-0000-000000000003', null, 'template.warehouse',    'warehouse')
on conflict (id) do nothing;

-- T2
insert into public.floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values
  ('a0000000-0000-0000-0000-000000000001', 'zone.living_room', 'living_room', 0, 0, 7, 5),
  ('a0000000-0000-0000-0000-000000000001', 'zone.kitchen',     'kitchen',     7, 0, 5, 5),
  ('a0000000-0000-0000-0000-000000000001', 'zone.hallway',     'hallway',     0, 5, 12, 2),
  ('a0000000-0000-0000-0000-000000000001', 'zone.bedroom_1',   'bedroom',     0, 7, 5, 5),
  ('a0000000-0000-0000-0000-000000000001', 'zone.bedroom_2',   'bedroom',     5, 7, 4, 5),
  ('a0000000-0000-0000-0000-000000000001', 'zone.bathroom',    'bathroom',    9, 7, 3, 3),
  ('a0000000-0000-0000-0000-000000000001', 'zone.laundry',     'laundry',     9, 10, 3, 2);

-- Garagem
insert into public.floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values
  ('a0000000-0000-0000-0000-000000000002', 'zone.garage_bay_1', 'garage_bay',   0, 0, 6, 8),
  ('a0000000-0000-0000-0000-000000000002', 'zone.garage_bay_2', 'garage_bay',   6, 0, 6, 8),
  ('a0000000-0000-0000-0000-000000000002', 'zone.workbench',    'workspace',    0, 8, 7, 4),
  ('a0000000-0000-0000-0000-000000000002', 'zone.shelving',     'storage_area', 7, 8, 5, 4);

-- Armazém
insert into public.floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values
  ('a0000000-0000-0000-0000-000000000003', 'zone.receiving',  'workspace',    0, 0, 12, 3),
  ('a0000000-0000-0000-0000-000000000003', 'zone.aisle_a',    'storage_area', 0, 3, 4, 7),
  ('a0000000-0000-0000-0000-000000000003', 'zone.aisle_b',    'storage_area', 4, 3, 4, 7),
  ('a0000000-0000-0000-0000-000000000003', 'zone.aisle_c',    'storage_area', 8, 3, 4, 7),
  ('a0000000-0000-0000-0000-000000000003', 'zone.office',     'workspace',    0, 10, 6, 2),
  ('a0000000-0000-0000-0000-000000000003', 'zone.restroom',   'bathroom',     6, 10, 6, 2);