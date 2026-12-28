-- 0047: objetivos e recompensas do espaço (bloco V2 do PLANO_LUMINA_2_0).
--
-- O espaço escolhe um objetivo, todos contribuem e a recompensa é do espaço.
-- Não se guarda quem contribuiu, por isso não há como comparar pessoas. Também
-- não há prazos: o que já está feito nunca se perde.
--
-- Tudo depende do interruptor space_goals (0046), que está desligado. A app 1.0
-- não precisa de saber de nada: continua a confirmar tarefas, a comprar e a
-- regar como antes, e é isso que faz o objetivo avançar.

-- =========================================================================
-- Peças que só se ganham
-- =========================================================================
-- Uma recompensa nunca tem preço nem símbolo premium. Assim, uma peça que se
-- ganha não pode passar a ser vendida mais tarde.
alter table public.decor_catalog
  add column is_reward boolean not null default false,
  add constraint decor_catalog_reward_check check (
    not is_reward or (kind = 'object' and price_cents is null and not is_premium));
comment on column public.decor_catalog.is_reward is
  'Só se coloca depois de o espaço a ganhar num objetivo. Nunca se vende.';

insert into public.decor_catalog (key, kind, category, width, height, color_parts, extras, is_reward, sort_order) values
  ('plant_daisy',  'object', 'plants',  1, 1, '{pot}',  '{pebbles_white}', true, 53),
  ('watering_can', 'object', 'decor',   1, 1, '{body}', '{}',              true, 54),
  ('tool_board',   'object', 'garage',  2, 1, '{wood}', '{}',              true, 55),
  ('fruit_basket', 'object', 'kitchen', 1, 1, '{wood}', '{}',              true, 56);

-- =========================================================================
-- Objetivos que se podem escolher
-- =========================================================================
-- O nome e a explicação de cada um estão nos textos da app.
create table public.goal_catalog (
  key text primary key check (key ~ '^[a-z0-9_]{1,60}$'),
  metric text not null check (metric in ('tasks', 'garage_tasks', 'items_bought', 'garden_weeks')),
  target int not null check (target > 0),
  reward_key text not null unique references public.decor_catalog (key),
  sort_order smallint not null default 0
);
comment on table public.goal_catalog is 'Objetivos que um espaço pode escolher, o que contam e a recompensa.';
comment on column public.goal_catalog.metric is
  'tasks: tarefas confirmadas. garage_tasks: as da garagem. items_bought: artigos comprados. garden_weeks: semanas com todas as plantas regadas.';

insert into public.goal_catalog (key, metric, target, reward_key, sort_order) values
  ('light_week',    'tasks',        10, 'plant_daisy',  1),
  ('happy_garden',  'garden_weeks',  2, 'watering_can', 2),
  ('tidy_garage',   'garage_tasks',  5, 'tool_board',   3),
  ('full_pantry',   'items_bought', 15, 'fruit_basket', 4);

alter table public.goal_catalog enable row level security;
create policy goal_catalog_select on public.goal_catalog for select to authenticated using (true);
revoke all on table public.goal_catalog from public, anon, authenticated;
grant select on table public.goal_catalog to authenticated;

-- =========================================================================
-- Objetivos escolhidos e peças ganhas
-- =========================================================================
create table public.space_goals (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  goal_key text not null references public.goal_catalog (key),
  -- Copiado ao escolher: se o catálogo mudar, quem já começou não é prejudicado.
  target int not null check (target > 0),
  progress int not null default 0,
  started_at timestamptz not null default now(),
  paused_at timestamptz,
  completed_at timestamptz,
  -- Cada objetivo cumpre-se uma vez por espaço
  unique (space_id, goal_key),
  constraint space_goals_progress_check check (progress between 0 and target),
  constraint space_goals_completed_check check ((completed_at is not null) = (progress = target))
);
comment on table public.space_goals is
  'Objetivos de cada espaço e o progresso em conjunto. Não guarda quem escolheu nem quem contribuiu.';

-- O que já contou para cada objetivo. Serve só para a mesma tarefa ou o mesmo
-- artigo não contar duas vezes. Ninguém o lê na app.
create table public.space_goal_steps (
  goal_id uuid not null references public.space_goals(id) on delete cascade,
  source text not null,
  primary key (goal_id, source)
);

create table public.space_unlocks (
  space_id uuid not null references public.spaces(id) on delete cascade,
  item_key text not null references public.decor_catalog (key),
  unlocked_at timestamptz not null default now(),
  primary key (space_id, item_key)
);
comment on table public.space_unlocks is 'Peças que o espaço ganhou. Só o servidor escreve aqui.';

alter table public.space_goals enable row level security;
alter table public.space_goal_steps enable row level security;
alter table public.space_unlocks enable row level security;
create policy space_goals_select on public.space_goals for select
  using (space_id in (select my_space_ids()));
create policy space_unlocks_select on public.space_unlocks for select
  using (space_id in (select my_space_ids()));
-- Fechada a todos: só as funções do servidor lhe mexem
create policy space_goal_steps_none on public.space_goal_steps for select using (false);
revoke all on table public.space_goals, public.space_goal_steps, public.space_unlocks
  from public, anon, authenticated;
grant select on table public.space_goals, public.space_unlocks to authenticated;

-- =========================================================================
-- Escolher e pôr em pausa
-- =========================================================================
-- Qualquer membro escolhe. Escolher outra vez não recomeça: devolve o mesmo
-- objetivo, e retoma-o se estava em pausa.
create function public.choose_space_goal(p_space uuid, p_goal text) returns uuid
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_id uuid;
begin
  if not is_member(p_space) then
    raise exception 'Não és membro deste espaço' using errcode = '42501';
  end if;
  if not exists (select 1 from feature_flags where key = 'space_goals' and enabled) then
    raise exception 'Os objetivos ainda não estão disponíveis' using errcode = '0A000';
  end if;
  insert into space_goals (space_id, goal_key, target)
  select p_space, key, target from goal_catalog where key = p_goal
  on conflict (space_id, goal_key) do update set paused_at = null
  returning id into v_id;
  if v_id is null then
    raise exception 'Este objetivo não existe' using errcode = '22023';
  end if;
  return v_id;
end $$;
revoke all on function public.choose_space_goal(uuid, text) from public, anon;
grant execute on function public.choose_space_goal(uuid, text) to authenticated;

create function public.pause_space_goal(p_space uuid, p_goal text) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not is_admin(p_space) then
    raise exception 'Só admins põem um objetivo em pausa' using errcode = '42501';
  end if;
  update space_goals set paused_at = coalesce(paused_at, now())
   where space_id = p_space and goal_key = p_goal and completed_at is null;
end $$;
revoke all on function public.pause_space_goal(uuid, text) from public, anon;
grant execute on function public.pause_space_goal(uuid, text) to authenticated;

-- =========================================================================
-- Avançar e entregar a recompensa
-- =========================================================================
create function public.advance_space_goals(p_space uuid, p_metrics text[], p_source text) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  g record;
  v_source text;
  v_week int;
  v_done timestamptz;
begin
  if not exists (select 1 from feature_flags where key = 'space_goals' and enabled) then
    return;
  end if;
  -- Dois aparelhos ao mesmo tempo: o segundo espera aqui e já lê o que o
  -- primeiro gravou. Se o primeiro cumpriu o objetivo, a linha deixa de servir.
  for g in
    select s.id, s.started_at, c.metric, c.reward_key
      from space_goals s join goal_catalog c on c.key = s.goal_key
     where s.space_id = p_space and c.metric = any (p_metrics)
       and s.completed_at is null and s.paused_at is null
     order by s.id
       for update of s
  loop
    v_source := p_source;
    if g.metric = 'garden_weeks' then
      -- As semanas contam-se a partir do dia em que o objetivo foi escolhido. Uma
      -- semana em que falhe uma planta não conta, mas também não tira as outras.
      v_week := floor(extract(epoch from now() - g.started_at) / 604800);
      if exists (select 1 from zone_plants
                  where space_id = p_space and watered_at < g.started_at + v_week * interval '7 days') then
        continue;
      end if;
      v_source := 'week:' || v_week;
    end if;

    insert into space_goal_steps (goal_id, source) values (g.id, v_source) on conflict do nothing;
    continue when not found;

    update space_goals
       set progress = progress + 1,
           completed_at = case when progress + 1 = target then now() end
     where id = g.id
    returning completed_at into v_done;
    if v_done is not null then
      insert into space_unlocks (space_id, item_key) values (p_space, g.reward_key)
      on conflict do nothing;
    end if;
  end loop;
end $$;
revoke all on function public.advance_space_goals(uuid, text[], text) from public, anon, authenticated;

-- Uma tarefa conta quando é confirmada, e só da primeira vez
create function public.goal_on_task_verified() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform advance_space_goals(new.space_id,
    case when exists (select 1 from spaces where id = new.space_id and kind = 'garage')
           or exists (select 1 from zones where id = new.zone_id and kind = 'garage_bay')
      then '{tasks,garage_tasks}'::text[] else '{tasks}' end,
    new.id::text);
  return null;
end $$;
create trigger goal_on_task_verified after update on public.tasks
  for each row when (new.verified_at is not null and old.verified_at is null)
  execute function public.goal_on_task_verified();

create function public.goal_on_item_bought() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform advance_space_goals(new.space_id, '{items_bought}', new.id::text);
  return null;
end $$;
create trigger goal_on_item_bought after update on public.shopping_items
  for each row when (new.status = 'bought' and old.status <> 'bought')
  execute function public.goal_on_item_bought();

create function public.goal_on_plant_watered() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform advance_space_goals(new.space_id, '{garden_weeks}', null);
  return null;
end $$;
create trigger goal_on_plant_watered after update of last_care on public.zone_plants
  for each row when (new.last_care = 'water')
  execute function public.goal_on_plant_watered();

revoke all on function public.goal_on_task_verified(), public.goal_on_item_bought(), public.goal_on_plant_watered()
  from public, anon, authenticated;

-- =========================================================================
-- Uma recompensa só se coloca depois de ganha
-- =========================================================================
-- Só olha para peças acabadas de pôr. O que já está na divisão nunca é recusado.
create function public.check_reward_unlocked() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if tg_op = 'UPDATE' and (new.catalog_key, new.space_id) = (old.catalog_key, old.space_id) then
    return new;
  end if;
  if exists (select 1 from decor_catalog where key = new.catalog_key and is_reward)
     and not exists (select 1 from space_unlocks
                      where space_id = new.space_id and item_key = new.catalog_key) then
    raise exception 'O espaço ainda não ganhou esta peça' using errcode = '23514';
  end if;
  return new;
end $$;
revoke all on function public.check_reward_unlocked() from public, anon, authenticated;
create trigger check_reward_unlocked before insert or update of catalog_key, space_id on public.zone_objects
  for each row execute function public.check_reward_unlocked();
