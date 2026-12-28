-- 0049: perfis de crianças sem conta (PLANO_LUMINA_2_0, decisão 5 e secção 4.4).
--
-- Uma criança não é um utilizador: não tem email, não entra na app e não é membro
-- do espaço. Por isso não pode aparecer em despesas, compras, pontos ou convites,
-- que só aceitam contas. É um nome, um avatar e tarefas simples, em tabelas à
-- parte, para a app 1.0 continuar a ver só o que já via.
--
-- Só os admins do espaço criam, veem e mudam estes perfis. Os outros membros nem
-- sabem que existem. Guarda-se o mínimo: não há idade, data de nascimento, género
-- nem notas.

create table public.child_profiles (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 40),
  -- As mesmas peças e cores do editor (0042). Sem valor, usa o desenho de origem.
  recipe jsonb,
  -- O adulto que o criou. Nunca se escreve à mão.
  created_by uuid default auth.uid() references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  constraint child_profiles_recipe_check check (
    recipe is null or (jsonb_typeof(recipe) = 'object'
      and coalesce(recipe ->> 'type' = 'pessoa', false) and length(recipe::text) <= 4000))
);
create index on public.child_profiles (space_id);
create index on public.child_profiles (created_by);
comment on table public.child_profiles is
  'Crianças sem conta, geridas e vistas só pelos admins do espaço.';

create table public.child_tasks (
  id uuid primary key default gen_random_uuid(),
  child_id uuid not null references public.child_profiles(id) on delete cascade,
  title text not null check (length(btrim(title)) >= 1 and char_length(title) <= 120),
  status text not null default 'todo' check (status in ('todo', 'done', 'confirmed')),
  done_at timestamptz,
  confirmed_at timestamptz,
  confirmed_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  constraint child_tasks_dates_check check (
    (done_at is not null) = (status <> 'todo') and (confirmed_at is not null) = (status = 'confirmed'))
);
create index on public.child_tasks (child_id);
create index on public.child_tasks (confirmed_by);
comment on table public.child_tasks is
  'Tarefas simples de uma criança. Não dão pontos nem entram na lista de tarefas do espaço.';

create function public.limit_child_profiles() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  -- Dois pedidos ao mesmo tempo contam um de cada vez.
  perform pg_advisory_xact_lock(hashtextextended('child_profiles:' || new.space_id, 0));
  if (select count(*) from child_profiles where space_id = new.space_id) >= 10 then
    raise exception 'Cada espaço tem no máximo 10 perfis de crianças' using errcode = '23514';
  end if;
  return new;
end $$;
create trigger limit_child_profiles before insert on public.child_profiles
  for each row execute function public.limit_child_profiles();

-- Por fazer, feita, confirmada. As datas e quem confirmou são do servidor. Tal
-- como nas outras tarefas (0044), uma confirmada só volta atrás se a reabrirem:
-- um ecrã antigo que a marque outra vez como feita é recusado.
create function public.stamp_child_task() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if new.status = 'todo' then
    new.done_at := null;
    new.confirmed_at := null;
    new.confirmed_by := null;
  elsif new.status = 'done' then
    if old.status = 'confirmed' then
      raise exception 'Esta tarefa já foi confirmada. Reabre-a primeiro' using errcode = 'PT409';
    end if;
    new.done_at := now();
  elsif new.status = 'confirmed' then
    if old.status = 'todo' then
      raise exception 'Só se confirma uma tarefa que já está feita' using errcode = '22023';
    end if;
    new.confirmed_at := now();
    new.confirmed_by := auth.uid();
  end if;
  return new;
end $$;
create trigger stamp_child_task before update of status on public.child_tasks
  for each row when (new.status is distinct from old.status)
  execute function public.stamp_child_task();

revoke all on function public.limit_child_profiles(), public.stamp_child_task()
  from public, anon, authenticated;

-- =========================================================================
-- Só os admins do espaço
-- =========================================================================
alter table public.child_profiles enable row level security;
alter table public.child_tasks enable row level security;
create policy child_profiles_admin on public.child_profiles
  using (space_id in (select my_admin_space_ids())) with check (is_admin(space_id));
-- Quem vê a criança vê as tarefas dela: a política acima decide as duas coisas.
create policy child_tasks_admin on public.child_tasks
  using (child_id in (select id from child_profiles))
  with check (child_id in (select id from child_profiles));

revoke all on table public.child_profiles, public.child_tasks from public, anon, authenticated;
grant select, delete on table public.child_profiles, public.child_tasks to authenticated;
grant insert (id, space_id, name, recipe) on table public.child_profiles to authenticated;
grant update (name, recipe) on table public.child_profiles to authenticated;
grant insert (id, child_id, title) on table public.child_tasks to authenticated;
grant update (title, status) on table public.child_tasks to authenticated;

-- =========================================================================
-- Apagar a conta
-- =========================================================================
-- Se a pessoa era o único admin, a handle_user_deleted (0033) passa o espaço a
-- outro membro, que até aí não via as crianças. Para não as entregar a quem o
-- adulto não escolheu, os perfis são apagados antes. Havendo outro admin, ficam
-- com ele.
create function public.remove_children_on_delete() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_space uuid;
begin
  for v_space in
    select space_id from space_members where user_id = old.id and role = 'admin' order by space_id
  loop
    -- Dois admins a apagar a conta ao mesmo tempo: o segundo espera pelo primeiro.
    perform 1 from spaces where id = v_space for update;
    if not exists (select 1 from space_members
                    where space_id = v_space and role = 'admin' and user_id <> old.id) then
      delete from child_profiles where space_id = v_space;
    end if;
  end loop;
  return old;
end $$;
revoke all on function public.remove_children_on_delete() from public, anon, authenticated;
-- Corre antes do on_auth_user_deleted: a ordem é a do nome.
create trigger before_auth_user_deleted_children before delete on auth.users
  for each row execute function public.remove_children_on_delete();

-- =========================================================================
-- Exportar os dados: junta as crianças
-- =========================================================================
-- Igual à da 0042, mais a parte das crianças.
create or replace function public.export_my_data() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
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
    ),
    -- As crianças que a pessoa registou, enquanto ainda as gere
    'child_profiles', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', c.id,
            'space_id', c.space_id,
            'name', c.name,
            'recipe', c.recipe,
            'created_at', c.created_at,
            'tasks', (
              select coalesce(
                jsonb_agg(
                  jsonb_build_object(
                    'id', ct.id,
                    'title', ct.title,
                    'status', ct.status,
                    'done_at', ct.done_at,
                    'confirmed_at', ct.confirmed_at,
                    'created_at', ct.created_at
                  ) order by ct.created_at
                ),
                '[]'::jsonb
              )
                from child_tasks ct
               where ct.child_id = c.id
            )
          ) order by c.created_at
        ),
        '[]'::jsonb
      )
        from child_profiles c
       where c.created_by = v_uid
         and is_admin(c.space_id)
    )
  );
end $$;
revoke all on function public.export_my_data() from public, anon;
grant execute on function public.export_my_data() to authenticated;
