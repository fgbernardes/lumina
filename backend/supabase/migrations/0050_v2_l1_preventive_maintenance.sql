-- 0050: manutenção preventiva (bloco L1 do PLANO_LUMINA_2_0).
--
-- Cada item diz o que é, onde está, de quanto em quanto tempo e quando foi feito.
-- Quando o prazo se aproxima, a Luma faz uma proposta. A tarefa só nasce depois
-- de um admin aceitar, e confirmá-la calcula o prazo seguinte.
--
-- Não há um serviço sempre ligado: a conta faz-se ao abrir a app, com
-- refresh_maintenance. As propostas têm tabela própria, porque as da
-- luma_proposals pedem sempre uma regra e a app 1.0 conta com isso.

-- Modelos para começar. São sugestões gerais: o manual do equipamento e a lei vêm
-- primeiro. Os nomes estão nos textos da app.
create table public.maintenance_catalog (
  key text primary key,
  space_kind space_kind not null,
  every_count int not null,
  every_unit text not null,
  sort_order smallint not null
);
comment on table public.maintenance_catalog is 'Modelos de manutenção por tipo de espaço, com o intervalo sugerido.';
insert into public.maintenance_catalog (key, space_kind, every_count, every_unit, sort_order) values
  ('hood_filters',       'house',      3, 'month', 1),
  ('boiler',             'house',     12, 'month', 2),
  ('smoke_detector',     'house',      6, 'month', 3),
  ('sealing',            'house',     12, 'month', 4),
  ('tyre_pressure',      'garage',     1, 'month', 5),
  ('car_service',        'garage',    12, 'month', 6),
  ('garage_door',        'garage',     6, 'month', 7),
  ('car_battery',        'garage',     6, 'month', 8),
  ('fire_extinguishers', 'warehouse', 12, 'month', 9),
  ('shelving',           'warehouse',  6, 'month', 10),
  ('expiry_dates',       'warehouse',  1, 'month', 11),
  ('pest_control',       'warehouse',  3, 'month', 12);

create table public.maintenance_items (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  zone_id uuid references public.zones(id) on delete set null,
  template_key text references public.maintenance_catalog(key),
  title text not null check (length(btrim(title)) >= 1 and char_length(title) <= 120),
  points int not null default 10 check (points between 0 and 100),
  every_count int not null check (every_count between 1 and 365),
  every_unit text not null default 'month' check (every_unit in ('day', 'week', 'month')),
  last_done_on date,
  -- Sem valor, calcula-se a partir da última vez. Nunca feito conta como para hoje.
  next_due_on date not null,
  -- Com quantos dias de antecedência a Luma avisa
  notice_days int not null default 7 check (notice_days between 0 and 90),
  active boolean not null default true,
  created_by uuid default auth.uid() references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);
create index on public.maintenance_items (space_id);
create index on public.maintenance_items (zone_id);
create index on public.maintenance_items (created_by);
comment on table public.maintenance_items is 'O que precisa de manutenção em cada espaço, e quando.';

create table public.maintenance_proposals (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.maintenance_items(id) on delete cascade,
  -- O prazo do item quando a proposta foi feita
  due_on date not null,
  status proposal_status not null default 'pending',
  task_id uuid references public.tasks(id) on delete set null,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create unique index maintenance_proposals_one_pending on public.maintenance_proposals (item_id) where status = 'pending';
create index on public.maintenance_proposals (item_id);
create index on public.maintenance_proposals (task_id);
create index on public.maintenance_proposals (reviewed_by);
comment on table public.maintenance_proposals is
  'Avisos de manutenção à espera de um admin. Só as funções do servidor escrevem aqui.';

-- =========================================================================
-- Prazos
-- =========================================================================
create function public.stamp_maintenance_item() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if new.zone_id is not null
     and not exists (select 1 from zones where id = new.zone_id and space_id = new.space_id) then
    raise exception 'A divisão não pertence a este espaço' using errcode = '22023';
  end if;
  if new.last_done_on > (now() at time zone 'Europe/Lisbon')::date then
    raise exception 'A última vez não pode ser no futuro' using errcode = '22023';
  end if;
  -- Um prazo escolhido à mão neste pedido fica. Se só mudou o intervalo ou a
  -- última vez, faz-se a conta outra vez.
  if tg_op = 'INSERT' then
    new.next_due_on := coalesce(new.next_due_on,
      (new.last_done_on + (new.every_count || ' ' || new.every_unit)::interval)::date,
      (now() at time zone 'Europe/Lisbon')::date);
  elsif new.next_due_on is not distinct from old.next_due_on
        and (new.last_done_on, new.every_count, new.every_unit)
            is distinct from (old.last_done_on, old.every_count, old.every_unit) then
    new.next_due_on := coalesce(
      (new.last_done_on + (new.every_count || ' ' || new.every_unit)::interval)::date, new.next_due_on);
  end if;
  return new;
end $$;
create trigger stamp_maintenance_item before insert or update on public.maintenance_items
  for each row execute function public.stamp_maintenance_item();

-- Se o prazo mudou ou o item ficou parado, a proposta que estava à espera já não
-- serve. A próxima abertura da app faz outra, se for preciso.
create function public.drop_stale_maintenance_proposal() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from maintenance_proposals
   where item_id = new.id and status = 'pending' and (due_on <> new.next_due_on or not new.active);
  return null;
end $$;
create trigger drop_stale_maintenance_proposal after update of next_due_on, last_done_on, every_count, every_unit, active
  on public.maintenance_items for each row execute function public.drop_stale_maintenance_proposal();

-- Confirmar a tarefa calcula o prazo seguinte, a partir do dia em que foi feita
create function public.maintenance_on_task_verified() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  update maintenance_items i
     set last_done_on = d.day,
         next_due_on = (d.day + (i.every_count || ' ' || i.every_unit)::interval)::date
    from maintenance_proposals p,
         (select (new.completed_at at time zone 'Europe/Lisbon')::date as day) d
   where p.task_id = new.id and i.id = p.item_id
     -- uma tarefa antiga, confirmada tarde, não faz o prazo andar para trás
     and (i.last_done_on is null or i.last_done_on <= d.day);
  return null;
end $$;
create trigger maintenance_on_task_verified after update on public.tasks
  for each row when (new.verified_at is not null and old.verified_at is null)
  execute function public.maintenance_on_task_verified();

revoke all on function public.stamp_maintenance_item(), public.drop_stale_maintenance_proposal(),
  public.maintenance_on_task_verified() from public, anon, authenticated;

-- =========================================================================
-- Propor, aceitar e saltar
-- =========================================================================
-- Ao abrir a app. Repetir não faz mal: cada item tem no máximo uma proposta à
-- espera, e nenhuma enquanto a tarefa anterior ainda estiver por fechar.
create function public.refresh_maintenance(p_space uuid) returns int
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_created int;
begin
  if not is_member(p_space) then
    raise exception 'Não és membro deste espaço' using errcode = '42501';
  end if;
  -- Se um admin estiver a aceitar neste momento, espera e já vê a tarefa dele. O
  -- item bloqueia-se sempre antes da proposta, para dois pedidos não se prenderem.
  perform 1 from maintenance_items where space_id = p_space and active order by id for update;
  insert into maintenance_proposals (item_id, due_on)
  select i.id, i.next_due_on
    from maintenance_items i
   where i.space_id = p_space and i.active
     and i.next_due_on - i.notice_days <= (now() at time zone 'Europe/Lisbon')::date
     and not exists (
       select 1 from maintenance_proposals p join tasks t on t.id = p.task_id
        where p.item_id = i.id
          and (t.status in ('todo', 'in_progress')
               or (t.status = 'done' and t.verified_at is null and p.due_on = i.next_due_on)))
   order by i.id
  on conflict (item_id) where status = 'pending' do nothing;
  get diagnostics v_created = row_count;
  return v_created;
end $$;

create function public.accept_maintenance(
  p_proposal uuid, p_assignee uuid default null, p_due_at timestamptz default null) returns uuid
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  p maintenance_proposals;
  i maintenance_items;
  v_task uuid;
begin
  select * into i from maintenance_items
   where id = (select item_id from maintenance_proposals where id = p_proposal) for update;
  if not found or not is_admin(i.space_id) then
    raise exception 'Só admins aceitam uma manutenção' using errcode = '42501';
  end if;
  select * into p from maintenance_proposals where id = p_proposal for update;
  if p.status is distinct from 'pending' then
    raise exception 'Esta proposta já foi revista' using errcode = 'PT409';
  end if;
  insert into tasks (space_id, zone_id, title, points, assignee_id, due_at, created_by, conceived_by, planned_by)
  values (i.space_id, i.zone_id, i.title, i.points, p_assignee,
          coalesce(p_due_at, (greatest(p.due_on, (now() at time zone 'Europe/Lisbon')::date) + time '20:00')
                             at time zone 'Europe/Lisbon'),
          auth.uid(), i.created_by, auth.uid())
  returning id into v_task;
  update maintenance_proposals
     set status = 'approved', task_id = v_task, reviewed_by = auth.uid(), reviewed_at = now()
   where id = p.id;
  return v_task;
end $$;

-- Saltar: o aviso volta no dia indicado ou, sem dia, daqui a um intervalo. A
-- última vez não muda, porque nada foi feito.
create function public.skip_maintenance(p_proposal uuid, p_next date default null) returns date
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  p maintenance_proposals;
  i maintenance_items;
  v_today date := (now() at time zone 'Europe/Lisbon')::date;
  v_next date;
begin
  select * into i from maintenance_items
   where id = (select item_id from maintenance_proposals where id = p_proposal) for update;
  if not found or not is_admin(i.space_id) then
    raise exception 'Só admins saltam uma manutenção' using errcode = '42501';
  end if;
  select * into p from maintenance_proposals where id = p_proposal for update;
  if p.status is distinct from 'pending' then
    raise exception 'Esta proposta já foi revista' using errcode = 'PT409';
  end if;
  v_next := coalesce(p_next, (v_today + (i.every_count || ' ' || i.every_unit)::interval)::date);
  if v_next <= v_today then
    raise exception 'Escolhe um dia a partir de amanhã' using errcode = '22023';
  end if;
  update maintenance_proposals set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now()
   where id = p.id;
  update maintenance_items set next_due_on = v_next where id = i.id;
  return v_next;
end $$;

revoke all on function public.refresh_maintenance(uuid), public.accept_maintenance(uuid, uuid, timestamptz),
  public.skip_maintenance(uuid, date) from public, anon;
grant execute on function public.refresh_maintenance(uuid), public.accept_maintenance(uuid, uuid, timestamptz),
  public.skip_maintenance(uuid, date) to authenticated;

-- =========================================================================
-- Quem vê e quem muda
-- =========================================================================
-- Todos veem o que há para manter. Só admins criam, mudam e veem as propostas,
-- como já acontece com as da Luma.
alter table public.maintenance_catalog enable row level security;
alter table public.maintenance_items enable row level security;
alter table public.maintenance_proposals enable row level security;
create policy maintenance_catalog_select on public.maintenance_catalog for select to authenticated using (true);
create policy maintenance_items_select on public.maintenance_items for select
  using (space_id in (select my_space_ids()));
create policy maintenance_items_insert on public.maintenance_items for insert with check (is_admin(space_id));
create policy maintenance_items_update on public.maintenance_items for update
  using (space_id in (select my_admin_space_ids())) with check (is_admin(space_id));
create policy maintenance_items_delete on public.maintenance_items for delete
  using (space_id in (select my_admin_space_ids()));
create policy maintenance_proposals_admin on public.maintenance_proposals for select
  using (item_id in (select id from maintenance_items where space_id in (select my_admin_space_ids())));

revoke all on table public.maintenance_catalog, public.maintenance_items, public.maintenance_proposals
  from public, anon, authenticated;
grant select on table public.maintenance_catalog, public.maintenance_proposals to authenticated;
grant select, delete on table public.maintenance_items to authenticated;
grant insert (id, space_id, zone_id, template_key, title, points, every_count, every_unit, last_done_on, next_due_on, notice_days, active)
  on table public.maintenance_items to authenticated;
grant update (zone_id, title, points, every_count, every_unit, last_done_on, next_due_on, notice_days, active)
  on table public.maintenance_items to authenticated;
