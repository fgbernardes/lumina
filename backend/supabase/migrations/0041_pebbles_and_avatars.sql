-- 0041: pedras brancas nas plantas (ADR-065) e avatares guardados (ADR-066),
-- decididos a 28/12/2026.

-- =========================================================================
-- Pedras brancas
-- =========================================================================
-- Uma escolha por planta, desligada de origem.
alter table public.zone_objects add column pebbles boolean not null default false;
alter table public.zone_objects add constraint zone_objects_pebbles_check
  check (not pebbles or catalog_key like 'plant%');

-- Igual à da 0040, mais a coluna pebbles. Uma app antiga não manda as pedras e
-- por isso não as tira.
create or replace function public.save_zone_decoration(
  p_zone uuid,
  p_floor_key text,
  p_wall_color_key text,
  p_objects jsonb,
  p_expected_updated_at timestamptz default null
) returns timestamptz
language plpgsql security invoker set search_path = public as $$
declare
  v_space uuid;
  v_current timestamptz;
  v_saved timestamptz;
begin
  select space_id into v_space from zones where id = p_zone;
  if v_space is null or not is_admin(v_space) then
    raise exception 'Sem permissão para decorar esta divisão' using errcode = '42501';
  end if;

  -- Primeiro a planta e só depois a divisão, a mesma ordem de aplicar um modelo.
  perform 1 from floorplans where space_id = v_space for no key update;
  perform 1 from zones where id = p_zone for no key update;
  if not found then
    raise exception 'Sem permissão para decorar esta divisão' using errcode = '42501';
  end if;

  select greatest(
    (select updated_at from zone_styles where zone_id = p_zone),
    (select max(updated_at) from zone_objects where zone_id = p_zone)
  ) into v_current;
  if v_current is distinct from p_expected_updated_at then
    raise exception 'A divisão foi alterada por outra pessoa' using errcode = 'PT409';
  end if;

  if p_objects is null or jsonb_typeof(p_objects) <> 'array' then
    raise exception 'A lista de objetos é inválida' using errcode = '22023';
  end if;
  if jsonb_array_length(p_objects) > 20 then
    raise exception 'Uma divisão tem no máximo 20 objetos' using errcode = '23514';
  end if;
  if exists (
    select 1 from jsonb_to_recordset(p_objects) as o(id uuid)
     group by o.id having o.id is null or count(*) > 1
  ) then
    raise exception 'Cada objeto precisa de um id próprio' using errcode = '22023';
  end if;
  if exists (
    select 1 from zone_objects z
      join jsonb_to_recordset(p_objects) as o(id uuid) on o.id = z.id
     where z.zone_id <> p_zone
  ) then
    raise exception 'Há um objeto que é de outra divisão' using errcode = '42501';
  end if;

  insert into zone_styles (zone_id, space_id, floor_key, wall_color_key)
  values (p_zone, v_space, p_floor_key, p_wall_color_key)
  on conflict (zone_id) do update
    set floor_key = excluded.floor_key, wall_color_key = excluded.wall_color_key
  returning updated_at into v_saved;

  delete from zone_objects z
   where z.zone_id = p_zone
     and not exists (select 1 from jsonb_to_recordset(p_objects) as o(id uuid) where o.id = z.id);

  update zone_objects z
     set catalog_key = o.catalog_key, x = o.x, y = o.y,
         rotation = o.rotation, sort_order = o.sort_order,
         colors = coalesce(o.colors, z.colors),
         pebbles = coalesce(o.pebbles, z.pebbles)
    from jsonb_to_recordset(p_objects)
      as o(id uuid, catalog_key text, x smallint, y smallint, rotation smallint, sort_order smallint, colors jsonb, pebbles boolean)
   where z.id = o.id and z.zone_id = p_zone;

  insert into zone_objects (id, zone_id, space_id, catalog_key, x, y, rotation, sort_order, colors, pebbles)
  select o.id, p_zone, v_space, o.catalog_key, o.x, o.y, o.rotation, o.sort_order,
         coalesce(o.colors, '{}'), coalesce(o.pebbles, false)
    from jsonb_to_recordset(p_objects)
      as o(id uuid, catalog_key text, x smallint, y smallint, rotation smallint, sort_order smallint, colors jsonb, pebbles boolean)
   where not exists (select 1 from zone_objects z where z.id = o.id and z.zone_id = p_zone);

  return v_saved;
end $$;
revoke all on function public.save_zone_decoration(uuid, text, text, jsonb, timestamptz) from public, anon;
grant execute on function public.save_zone_decoration(uuid, text, text, jsonb, timestamptz) to authenticated;

-- =========================================================================
-- Avatares
-- =========================================================================
-- Cada pessoa tem um avatar seu e até 10 animais. A receita é a lista de peças
-- e cores que a app sabe desenhar: não há imagens guardadas. A app confirma as
-- peças ao ler, e troca as que não conhece pelas de origem.
create table public.avatars (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  kind text not null check (kind in ('pessoa', 'animal')),
  -- Só os animais têm nome: o da pessoa é o do perfil.
  name text,
  recipe jsonb not null,
  created_at timestamptz not null default now(),
  constraint avatars_name_check check (
    case kind when 'pessoa' then name is null
              else name is not null and length(btrim(name)) between 1 and 40 end),
  constraint avatars_recipe_check check (
    jsonb_typeof(recipe) = 'object' and coalesce(recipe ->> 'type' = kind, false)
    and length(recipe::text) <= 4000)
);
create unique index avatars_one_person on public.avatars (owner_id) where kind = 'pessoa';
create index on public.avatars (owner_id);

create function public.limit_animal_avatars() returns trigger
language plpgsql set search_path = public as $$
begin
  -- Dois pedidos ao mesmo tempo contam um de cada vez.
  perform pg_advisory_xact_lock(hashtextextended('avatars:' || new.owner_id, 0));
  if (select count(*) from avatars where owner_id = new.owner_id and kind = 'animal') >= 10 then
    raise exception 'Cada pessoa tem no máximo 10 animais' using errcode = '23514';
  end if;
  return new;
end $$;
revoke all on function public.limit_animal_avatars() from public, anon, authenticated;
create trigger limit_animal_avatars before insert on public.avatars
  for each row when (new.kind = 'animal') execute function public.limit_animal_avatars();

-- Quem vê o perfil vê também os avatares: o próprio e quem partilha um espaço.
alter table public.avatars enable row level security;
create policy avatars_select on public.avatars for select using (
  owner_id = auth.uid() or exists (
    select 1 from space_members a join space_members b using (space_id)
     where a.user_id = auth.uid() and b.user_id = avatars.owner_id));
create policy avatars_insert on public.avatars for insert with check (owner_id = auth.uid());
create policy avatars_update on public.avatars for update
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy avatars_delete on public.avatars for delete using (owner_id = auth.uid());

revoke all on table public.avatars from public, anon, authenticated;
grant select, delete on table public.avatars to authenticated;
-- O dono e o tipo não se escolhem nem se mudam à mão.
grant insert (kind, name, recipe) on table public.avatars to authenticated;
grant update (name, recipe) on table public.avatars to authenticated;

comment on table public.avatars is
  'Avatar de cada pessoa e dos animais dela, guardado como lista de peças e cores.';

-- =========================================================================
-- Exportar os dados: junta os avatares
-- =========================================================================
-- Igual à da 0033, mais a parte dos avatares. Já era SECURITY DEFINER e continua
-- a ser, porque lê os dados da própria pessoa em várias tabelas.
create or replace function public.export_my_data() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Sessão necessária' using errcode = '28000';
  end if;

  return jsonb_build_object(
    'exported_at', now(),
    'user_id', v_uid,
    'profile', (
      select coalesce(to_jsonb(p), '{}'::jsonb)
        from profiles p
       where p.id = v_uid
    ),
    'avatars', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', a.id,
            'kind', a.kind,
            'name', a.name,
            'recipe', a.recipe,
            'created_at', a.created_at
          ) order by a.created_at
        ),
        '[]'::jsonb
      )
        from avatars a
       where a.owner_id = v_uid
    ),
    'memberships', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'space_id', m.space_id,
            'space_name', s.name,
            'space_kind', s.kind,
            'role', m.role,
            'relationship', m.relationship,
            'show_in_ranking', m.show_in_ranking,
            'can_see_expenses', m.can_see_expenses,
            'can_see_others_tasks', m.can_see_others_tasks,
            'joined_at', m.joined_at
          ) order by m.joined_at
        ),
        '[]'::jsonb
      )
        from space_members m
        join spaces s on s.id = m.space_id
       where m.user_id = v_uid
    ),
    'tasks', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', t.id,
            'space_id', t.space_id,
            'title', t.title,
            'status', t.status,
            'points', t.points,
            'due_at', t.due_at,
            'completed_at', t.completed_at,
            'verified_at', t.verified_at,
            'created_by', t.created_by,
            'assignee_id', t.assignee_id,
            'executed_by', t.executed_by,
            'created_at', t.created_at
          ) order by t.created_at
        ),
        '[]'::jsonb
      )
        from tasks t
       where (t.created_by = v_uid or t.assignee_id = v_uid or t.executed_by = v_uid)
         and is_member(t.space_id)
    ),
    'shopping_items', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', si.id,
            'space_id', si.space_id,
            'name', si.name,
            'quantity', si.quantity,
            'unit', si.unit,
            'status', si.status,
            'added_by', si.added_by,
            'bought_by', si.bought_by,
            'bought_at', si.bought_at,
            'created_at', si.created_at
          ) order by si.created_at
        ),
        '[]'::jsonb
      )
        from shopping_items si
       where (si.added_by = v_uid or si.bought_by = v_uid)
         and is_member(si.space_id)
    ),
    'points_events', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', pe.id,
            'space_id', pe.space_id,
            'task_id', pe.task_id,
            'reason', pe.reason,
            'points', pe.points,
            'note', pe.note,
            'created_at', pe.created_at
          ) order by pe.created_at
        ),
        '[]'::jsonb
      )
        from points_events pe
       where pe.user_id = v_uid
    ),
    'expenses_paid_or_created', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', e.id,
            'space_id', e.space_id,
            'title', e.title,
            'amount_cents', e.amount_cents,
            'currency', e.currency,
            'paid_by', e.paid_by,
            'split', e.split,
            'spent_at', e.spent_at,
            'created_by', e.created_by,
            'created_at', e.created_at
          ) order by e.created_at
        ),
        '[]'::jsonb
      )
        from expenses e
       where e.paid_by = v_uid
          or e.created_by = v_uid
    ),
    'expense_shares', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'expense_id', es.expense_id,
            'space_id', es.space_id,
            'weight', es.weight,
            'amount_cents', es.amount_cents
          ) order by es.expense_id
        ),
        '[]'::jsonb
      )
        from expense_shares es
       where es.user_id = v_uid
    ),
    'settlements', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', st.id,
            'space_id', st.space_id,
            'from_user', st.from_user,
            'to_user', st.to_user,
            'amount_cents', st.amount_cents,
            'settled_at', st.settled_at,
            'created_by', st.created_by
          ) order by st.settled_at
        ),
        '[]'::jsonb
      )
        from settlements st
       where st.from_user = v_uid
          or st.to_user = v_uid
          or st.created_by = v_uid
    )
  );
end $$;
revoke all on function public.export_my_data() from public, anon;
grant execute on function public.export_my_data() to authenticated;
