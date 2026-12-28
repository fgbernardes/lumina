-- 0053: desbloqueios e Edições Especiais (bloco D1 do PLANO_LUMINA_2_0, secção
-- 3.6.1, Lumina AVA).
--
-- Uma peça premium nova só se grava se estiver desbloqueada. Quem decide é a base
-- de dados, e não só o ecrã:
--   - Casa: pertence ao espaço (space_unlocks, da 0047).
--   - Avatar: pertence à pessoa (person_unlocks).
--   - Edição Especial: a pessoa convidada usa tudo, em qualquer espaço. O acesso é
--     dela: quem vive com ela não o herda.
-- O que já lá estava nunca é recusado. O símbolo premium é da peça (is_premium,
-- 0046) e por isso continua visível para toda a gente.
--
-- Ainda não há venda: só o servidor desbloqueia. Como nenhuma peça da 1.0 é
-- premium, nada muda para a app 1.0.

-- =========================================================================
-- Peças de avatar premium e desbloqueios da pessoa
-- =========================================================================
-- As peças de avatar vivem na app. Aqui só entram as premium: uma peça que não
-- esteja nesta lista é gratuita.
create table public.avatar_premium_items (
  key text primary key,
  price_cents int check (price_cents > 0)
);
comment on table public.avatar_premium_items is
  'Peças de avatar com o símbolo premium. A chave é a da receita (por exemplo avatar-cabelo-01).';

create table public.person_unlocks (
  user_id uuid not null references auth.users(id) on delete cascade,
  item_key text not null references public.avatar_premium_items (key),
  unlocked_at timestamptz not null default now(),
  primary key (user_id, item_key)
);
comment on table public.person_unlocks is
  'Peças de avatar que a pessoa desbloqueou. Acompanham-na em todos os espaços. Só o servidor escreve aqui.';
comment on table public.space_unlocks is
  'Peças da casa que o espaço ganhou ou desbloqueou. Ficam no espaço, mesmo que a pessoa saia. Só o servidor escreve aqui.';

-- =========================================================================
-- Edições Especiais
-- =========================================================================
create table public.special_editions (
  key text primary key,
  name text not null,
  invite_prefix text not null check (invite_prefix ~ '^[A-Z]{2,10}$'),
  -- Desligada, não aceita convites nem dá acesso a peças novas
  active boolean not null default true,
  -- Contagem única dos convites da edição
  last_number int not null default 0
);
comment on table public.special_editions is 'Versões da Lumina feitas para uma organização ou um local. Só o servidor as cria.';
insert into public.special_editions (key, name, invite_prefix) values
  ('lumina_ava', 'Lumina AVA · Edição Especial', 'AVA');

create table public.edition_spaces (
  space_id uuid primary key references public.spaces(id) on delete cascade,
  edition_key text not null references public.special_editions (key)
);
comment on table public.edition_spaces is
  'Os espaços da edição. Os admins deles podem convidar. Só o servidor escreve aqui.';

create table public.edition_guests (
  edition_key text not null references public.special_editions (key),
  user_id uuid not null references auth.users(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (edition_key, user_id)
);
create index on public.edition_guests (user_id);
comment on table public.edition_guests is 'Pessoas convidadas para uma edição. O benefício é delas, e não dos seus espaços.';

create table public.edition_invites (
  id uuid primary key default gen_random_uuid(),
  edition_key text not null references public.special_editions (key),
  -- Onde o convite foi feito. Aceitar não faz da pessoa membro deste espaço.
  space_id uuid not null references public.spaces(id) on delete cascade,
  guest_name text not null check (length(btrim(guest_name)) >= 1 and char_length(guest_name) <= 60),
  email text not null check (email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' and char_length(email) <= 254),
  code text not null,
  invited_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '30 days',
  -- Vazio: por enviar. Quem tratar do envio preenche-o no servidor.
  emailed_at timestamptz,
  accepted_by uuid references auth.users(id) on delete cascade,
  accepted_at timestamptz
);
create unique index edition_invites_code on public.edition_invites (lower(code));
create index on public.edition_invites (space_id);
create index on public.edition_invites (edition_key, email);
create index on public.edition_invites (invited_by);
create index on public.edition_invites (accepted_by);
comment on table public.edition_invites is
  'Convites para uma edição. O código só serve à pessoa com aquele email, e uma só vez.';

-- Diz se quem pergunta tem acesso por uma edição
create function public.has_edition_access() returns boolean
language sql stable set search_path = public, pg_temp as $$
  select exists (select 1 from edition_guests g join special_editions e on e.key = g.edition_key
                  where g.user_id = auth.uid() and e.active)
$$;

-- =========================================================================
-- Convidar e aceitar
-- =========================================================================
create function public.create_edition_invite(p_space uuid, p_name text, p_email text) returns text
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  e special_editions;
  v_email text := lower(btrim(p_email));
  v_name text;
  v_code text;
begin
  if not is_admin(p_space) then
    raise exception 'Só admins convidam para a edição' using errcode = '42501';
  end if;
  -- Um convite de cada vez em cada edição: é isto que torna a contagem única
  select se.* into e from special_editions se join edition_spaces s on s.edition_key = se.key
   where s.space_id = p_space and se.active for update of se;
  if not found then
    raise exception 'Este espaço não faz parte de uma Edição Especial' using errcode = '42501';
  end if;
  if exists (select 1 from edition_invites i join edition_guests g
               on g.edition_key = i.edition_key and g.user_id = i.accepted_by
              where i.edition_key = e.key and i.email = v_email) then
    raise exception 'Esta pessoa já aceitou um convite para a edição' using errcode = '23505';
  end if;
  -- Carregar duas vezes no botão devolve o mesmo código
  select i.code into v_code from edition_invites i
    join space_members m on m.space_id = i.space_id and m.user_id = i.invited_by and m.role = 'admin'
   where i.edition_key = e.key and i.space_id = p_space and i.email = v_email
     and i.accepted_at is null and i.expires_at > now()
   limit 1;
  if found then
    return v_code;
  end if;

  -- O primeiro nome, só com letras simples. Sem números, para dois convites nunca
  -- darem o mesmo código.
  v_name := left(regexp_replace(split_part(normal_name(p_name), ' ', 1), '[^a-z]', '', 'g'), 20);
  update special_editions set last_number = last_number + 1 where key = e.key;
  insert into edition_invites (edition_key, space_id, guest_name, email, code, invited_by)
  values (e.key, p_space, btrim(p_name), v_email,
          e.invite_prefix || coalesce(nullif(v_name, ''), 'convite') || (e.last_number + 1), auth.uid())
  returning code into v_code;
  return v_code;
end $$;

-- Adivinhar o número seguinte não chega: o email da conta tem de ser o do convite
-- e estar confirmado. A mensagem é sempre a mesma, para não dar pistas.
create function public.accept_edition_invite(p_code text) returns text
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  i edition_invites;
begin
  if v_uid is null then
    raise exception 'Sessão necessária' using errcode = '28000';
  end if;
  select * into i from edition_invites where lower(code) = lower(btrim(p_code)) for update;
  if found and i.accepted_by = v_uid
     and exists (select 1 from edition_guests where edition_key = i.edition_key and user_id = v_uid) then
    return i.edition_key;  -- a mesma pessoa carregou duas vezes
  end if;
  if i.id is null or i.accepted_at is not null or i.expires_at <= now()
     or not exists (select 1 from auth.users u where u.id = v_uid
                       and lower(btrim(u.email)) = i.email and u.email_confirmed_at is not null)
     -- a edição continua ativa e quem convidou ainda é admin de um espaço dela
     or not exists (select 1 from special_editions e
                      join edition_spaces s on s.edition_key = e.key and s.space_id = i.space_id
                      join space_members m on m.space_id = s.space_id and m.user_id = i.invited_by and m.role = 'admin'
                     where e.key = i.edition_key and e.active) then
    raise exception 'Convite inválido ou expirado';
  end if;
  update edition_invites set accepted_by = v_uid, accepted_at = now() where id = i.id;
  insert into edition_guests (edition_key, user_id) values (i.edition_key, v_uid) on conflict do nothing;
  return i.edition_key;
end $$;

revoke all on function public.has_edition_access(), public.create_edition_invite(uuid, text, text),
  public.accept_edition_invite(text) from public, anon;
grant execute on function public.has_edition_access(), public.create_edition_invite(uuid, text, text),
  public.accept_edition_invite(text) to authenticated;

-- =========================================================================
-- Uma peça premium nova tem de estar desbloqueada
-- =========================================================================
create function public.check_premium_decor() returns trigger
language plpgsql set search_path = public, pg_temp as $$
declare
  v_new text[];
  v_old text[];
begin
  if tg_table_name = 'zone_styles' then
    -- Gravar uma divisão chega aqui como linha nova mesmo quando já existe, por
    -- isso compara-se com o que está gravado.
    v_new := array[new.floor_key, new.wall_color_key];
    select array[floor_key, wall_color_key] into v_old from zone_styles where zone_id = new.zone_id;
  else
    v_new := array[new.catalog_key, case when new.pebbles then 'pebbles_white' end];
    if tg_op = 'UPDATE' then
      v_old := array[old.catalog_key, case when old.pebbles then 'pebbles_white' end];
    end if;
  end if;
  if exists (select 1 from decor_catalog c
              where c.is_premium and c.key = any (v_new) and not coalesce(c.key = any (v_old), false)
                and not exists (select 1 from space_unlocks u
                                 where u.space_id = new.space_id and u.item_key = c.key))
     and not has_edition_access() then
    raise exception 'Esta peça é premium e ainda não está desbloqueada' using errcode = '23514';
  end if;
  return new;
end $$;
create trigger check_premium_decor before insert or update of catalog_key, pebbles on public.zone_objects
  for each row execute function public.check_premium_decor();
create trigger check_premium_decor before insert or update of floor_key, wall_color_key on public.zone_styles
  for each row execute function public.check_premium_decor();

-- Serve para o avatar da pessoa, os animais e as crianças: conta quem está a
-- gravar. Uma peça é qualquer texto da receita que esteja na lista das premium.
create function public.check_premium_avatar() returns trigger
language plpgsql set search_path = public, pg_temp as $$
declare v_old jsonb;
begin
  if tg_op = 'UPDATE' then
    v_old := old.recipe;
  end if;
  if exists (
    select 1 from avatar_premium_items a
     where a.key in (select p #>> '{}' from jsonb_path_query(new.recipe, 'strict $.** ? (@.type() == "string")') p)
       and a.key not in (select p #>> '{}' from jsonb_path_query(v_old, 'strict $.** ? (@.type() == "string")') p)
       and not exists (select 1 from person_unlocks u where u.user_id = auth.uid() and u.item_key = a.key))
     and not has_edition_access() then
    raise exception 'Esta peça é premium e ainda não está desbloqueada' using errcode = '23514';
  end if;
  return new;
end $$;
create trigger check_premium_avatar before insert or update of recipe on public.avatars
  for each row execute function public.check_premium_avatar();
create trigger check_premium_avatar before insert or update of recipe on public.space_animals
  for each row execute function public.check_premium_avatar();
create trigger check_premium_avatar before insert or update of recipe on public.child_profiles
  for each row execute function public.check_premium_avatar();

-- =========================================================================
-- Quem vê
-- =========================================================================
alter table public.avatar_premium_items enable row level security;
alter table public.person_unlocks enable row level security;
alter table public.special_editions enable row level security;
alter table public.edition_spaces enable row level security;
alter table public.edition_guests enable row level security;
alter table public.edition_invites enable row level security;
create policy avatar_premium_items_select on public.avatar_premium_items for select to authenticated using (true);
create policy person_unlocks_select on public.person_unlocks for select using (user_id = (select auth.uid()));
create policy special_editions_select on public.special_editions for select to authenticated using (true);
create policy edition_spaces_select on public.edition_spaces for select using (space_id in (select my_space_ids()));
create policy edition_guests_select on public.edition_guests for select using (user_id = (select auth.uid()));
-- O nome e o email de quem foi convidado são só para os admins do espaço que
-- convidou. Podem apagar um convite que ainda não foi aceite.
create policy edition_invites_select on public.edition_invites for select
  using (space_id in (select my_admin_space_ids()));
create policy edition_invites_delete on public.edition_invites for delete
  using (space_id in (select my_admin_space_ids()) and accepted_at is null);

revoke all on table public.avatar_premium_items, public.person_unlocks, public.special_editions,
  public.edition_spaces, public.edition_guests, public.edition_invites from public, anon, authenticated;
grant select on table public.avatar_premium_items, public.person_unlocks, public.edition_spaces, public.edition_guests
  to authenticated;
grant select (key, name, invite_prefix, active) on table public.special_editions to authenticated;
grant select, delete on table public.edition_invites to authenticated;

-- =========================================================================
-- Apagar a conta
-- =========================================================================
-- Os desbloqueios, a edição e o convite aceite saem com a pessoa. Falta o convite
-- que recebeu e não aceitou, que tem o nome e o email dela.
create function public.remove_edition_invites_on_delete() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from edition_invites where email = lower(btrim(old.email));
  return old;
end $$;
create trigger before_auth_user_deleted_invites before delete on auth.users
  for each row execute function public.remove_edition_invites_on_delete();
revoke all on function public.check_premium_decor(), public.check_premium_avatar(),
  public.remove_edition_invites_on_delete() from public, anon, authenticated;

-- =========================================================================
-- Exportar os dados: junta as tabelas da 0050 à 0053
-- =========================================================================
-- Igual à da 0049, mais as quatro partes novas.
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
    -- As manutenções que a pessoa registou, nos espaços de que ainda é membro
    'maintenance_items', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', mi.id,
            'space_id', mi.space_id,
            'title', mi.title,
            'every_count', mi.every_count,
            'every_unit', mi.every_unit,
            'last_done_on', mi.last_done_on,
            'next_due_on', mi.next_due_on,
            'created_at', mi.created_at
          ) order by mi.created_at
        ),
        '[]'::jsonb
      )
        from maintenance_items mi
       where mi.created_by = v_uid
         and is_member(mi.space_id)
    ),
    'availability', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'space_id', ma.space_id,
            'level', ma.level,
            'away_from', ma.away_from,
            'away_until', ma.away_until
          ) order by ma.space_id
        ),
        '[]'::jsonb
      )
        from member_availability ma
       where ma.user_id = v_uid
    ),
    'unlocks', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object('item_key', pu.item_key, 'unlocked_at', pu.unlocked_at) order by pu.unlocked_at
        ),
        '[]'::jsonb
      )
        from person_unlocks pu
       where pu.user_id = v_uid
    ),
    'special_editions', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'name', se.name,
            'joined_at', eg.joined_at,
            'invites', (
              select coalesce(
                jsonb_agg(
                  jsonb_build_object('code', ei.code, 'guest_name', ei.guest_name, 'email', ei.email, 'accepted_at', ei.accepted_at)
                  order by ei.accepted_at
                ),
                '[]'::jsonb
              )
                from edition_invites ei
               where ei.edition_key = eg.edition_key
                 and ei.accepted_by = v_uid
            )
          ) order by eg.joined_at
        ),
        '[]'::jsonb
      )
        from edition_guests eg
        join special_editions se on se.key = eg.edition_key
       where eg.user_id = v_uid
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
