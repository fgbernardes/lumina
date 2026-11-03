-- Tipos
create type zone_kind as enum (
  'kitchen', 'living_room', 'bedroom', 'bathroom', 'laundry', 'balcony',
  'hallway', 'garage_bay', 'storage_area', 'workspace', 'outdoor', 'other');

-- Templates de planta (globais = space_id null, ou próprios do espaço)
create table public.floorplan_templates (
  id uuid primary key default gen_random_uuid(),
  space_id uuid references public.spaces(id) on delete cascade,
  name_key text not null,            -- chave i18n, ex.: 'template.t2_apartment'
  space_kind space_kind not null,
  created_at timestamptz not null default now()
);

create table public.floorplan_template_zones (
  id uuid primary key default gen_random_uuid(),
  template_id uuid not null references public.floorplan_templates(id) on delete cascade,
  name_key text not null,            -- ex.: 'zone.kitchen'
  kind zone_kind not null,
  x int not null check (x >= 0), y int not null check (y >= 0),
  width int not null check (width > 0), height int not null check (height > 0)
);

-- Planta do espaço (1 por espaço na Fase 1)
create table public.floorplans (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null unique references public.spaces(id) on delete cascade,
  template_id uuid references public.floorplan_templates(id) on delete set null,
  grid_cols int not null default 12 check (grid_cols between 4 and 48),
  grid_rows int not null default 12 check (grid_rows between 4 and 48),
  updated_at timestamptz not null default now()
);

-- Zonas
create table public.zones (
  id uuid primary key default gen_random_uuid(),
  floorplan_id uuid not null references public.floorplans(id) on delete cascade,
  space_id uuid not null references public.spaces(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  kind zone_kind not null default 'other',
  x int not null check (x >= 0), y int not null check (y >= 0),
  width int not null check (width > 0), height int not null check (height > 0),
  color text check (color ~ '^#[0-9A-Fa-f]{6}$'),
  responsible_user_id uuid references auth.users(id) on delete set null,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on public.zones (space_id);
create index on public.zones (responsible_user_id);

-- Coerência: space_id da zona = space_id da planta; responsável tem de ser membro
create function public.validate_zone() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.space_id <> (select space_id from floorplans where id = new.floorplan_id) then
    raise exception 'Zona e planta pertencem a espaços diferentes';
  end if;
  if new.responsible_user_id is not null and not exists (
    select 1 from space_members
    where space_id = new.space_id and user_id = new.responsible_user_id) then
    raise exception 'O responsável tem de ser membro do espaço';
  end if;
  new.updated_at := now();
  return new;
end $$;
create trigger validate_zone before insert or update on public.zones
  for each row execute function public.validate_zone();

-- Se alguém sai do espaço, deixa de ser responsável pelas zonas
create function public.clear_zone_responsible() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update zones set responsible_user_id = null
   where space_id = old.space_id and responsible_user_id = old.user_id;
  return old;
end $$;
create trigger clear_zone_responsible after delete on public.space_members
  for each row execute function public.clear_zone_responsible();

-- Aplicar template (copia as zonas para a planta do espaço)
create function public.apply_floorplan_template(p_space uuid, p_template uuid)
returns uuid language plpgsql security definer set search_path = public as $$
declare fp uuid;
begin
  if not is_admin(p_space) then raise exception 'Só admins'; end if;
  if not exists (select 1 from floorplan_templates
                 where id = p_template and (space_id is null or space_id = p_space)) then
    raise exception 'Template inválido';
  end if;
  insert into floorplans (space_id, template_id) values (p_space, p_template)
  on conflict (space_id) do update set template_id = excluded.template_id, updated_at = now()
  returning id into fp;
  delete from zones where floorplan_id = fp;
  insert into zones (floorplan_id, space_id, name, kind, x, y, width, height, sort_order)
  select fp, p_space, name_key, kind, x, y, width, height,
         row_number() over (order by y, x)
    from floorplan_template_zones where template_id = p_template;
  return fp;
end $$;

-- RLS
alter table public.floorplan_templates enable row level security;
alter table public.floorplan_template_zones enable row level security;
alter table public.floorplans enable row level security;
alter table public.zones enable row level security;

create policy templates_select on public.floorplan_templates for select
  using (space_id is null or is_member(space_id));
create policy templates_admin on public.floorplan_templates for all
  using (space_id is not null and is_admin(space_id))
  with check (space_id is not null and is_admin(space_id));

create policy tzones_select on public.floorplan_template_zones for select
  using (exists (select 1 from floorplan_templates t where t.id = template_id
                 and (t.space_id is null or is_member(t.space_id))));
create policy tzones_admin on public.floorplan_template_zones for all
  using (exists (select 1 from floorplan_templates t where t.id = template_id
                 and t.space_id is not null and is_admin(t.space_id)))
  with check (exists (select 1 from floorplan_templates t where t.id = template_id
                 and t.space_id is not null and is_admin(t.space_id)));

create policy floorplans_select on public.floorplans for select using (is_member(space_id));
create policy floorplans_admin on public.floorplans for all
  using (is_admin(space_id)) with check (is_admin(space_id));

create policy zones_select on public.zones for select using (is_member(space_id));
create policy zones_admin on public.zones for all
  using (is_admin(space_id)) with check (is_admin(space_id));