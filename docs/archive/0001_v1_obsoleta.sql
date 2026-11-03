-- Tipos
create type space_role as enum ('admin', 'member');
create type space_kind as enum ('house', 'garage', 'warehouse', 'other');

-- Perfis (1:1 com auth.users)
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  avatar_url text,
  locale text not null default 'pt-PT',
  created_at timestamptz not null default now()
);

-- Espaços
create table public.spaces (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 80),
  kind space_kind not null default 'house',
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

-- Membros
create table public.space_members (
  space_id uuid not null references public.spaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role space_role not null default 'member',
  joined_at timestamptz not null default now(),
  primary key (space_id, user_id)
);
create index on public.space_members (user_id);

-- Convites
create table public.space_invites (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  email text,
  token text not null unique default encode(gen_random_bytes(24), 'hex'),
  role space_role not null default 'member',
  invited_by uuid not null references auth.users(id),
  expires_at timestamptz not null default now() + interval '7 days',
  accepted_at timestamptz
);

-- Helpers (security definer evita recursão nas políticas)
create function public.is_member(sid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from space_members
                 where space_id = sid and user_id = auth.uid());
$$;

create function public.is_admin(sid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from space_members
                 where space_id = sid and user_id = auth.uid() and role = 'admin');
$$;

-- Quem cria o espaço fica admin automaticamente
create function public.handle_new_space() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into space_members (space_id, user_id, role)
  values (new.id, new.created_by, 'admin');
  return new;
end $$;
create trigger on_space_created after insert on public.spaces
  for each row execute function public.handle_new_space();

-- Não deixar o espaço sem admin
create function public.ensure_admin_left() returns trigger
language plpgsql as $$
begin
  if old.role = 'admin' and not exists (
    select 1 from space_members
    where space_id = old.space_id and role = 'admin' and user_id <> old.user_id
  ) and (tg_op = 'DELETE' or new.role <> 'admin') then
    raise exception 'O espaço precisa de pelo menos um admin';
  end if;
  return coalesce(new, old);
end $$;
create trigger keep_one_admin before update or delete on public.space_members
  for each row execute function public.ensure_admin_left();

-- RLS
alter table public.profiles enable row level security;
alter table public.spaces enable row level security;
alter table public.space_members enable row level security;
alter table public.space_invites enable row level security;

-- profiles: vês o teu e o de quem partilha espaço contigo
create policy profiles_select on public.profiles for select using (
  id = auth.uid() or exists (
    select 1 from space_members a join space_members b using (space_id)
    where a.user_id = auth.uid() and b.user_id = profiles.id));
create policy profiles_upsert on public.profiles for insert with check (id = auth.uid());
create policy profiles_update on public.profiles for update using (id = auth.uid());

-- spaces
create policy spaces_select on public.spaces for select using (is_member(id));
create policy spaces_insert on public.spaces for insert with check (created_by = auth.uid());
create policy spaces_update on public.spaces for update using (is_admin(id));
create policy spaces_delete on public.spaces for delete using (is_admin(id));

-- space_members
create policy members_select on public.space_members for select using (is_member(space_id));
create policy members_update on public.space_members for update using (is_admin(space_id));
create policy members_delete on public.space_members for delete
  using (is_admin(space_id) or user_id = auth.uid());  -- sair do espaço
-- não há insert direto: entra-se pelo trigger ou ao aceitar um convite

-- space_invites: só os admins gerem
create policy invites_admin on public.space_invites for all
  using (is_admin(space_id)) with check (is_admin(space_id) and invited_by = auth.uid());

-- Aceitar convite (RPC)
create function public.accept_invite(p_token text) returns uuid
language plpgsql security definer set search_path = public as $$
declare inv space_invites;
begin
  select * into inv from space_invites
   where token = p_token and accepted_at is null and expires_at > now()
   for update;
  if not found then raise exception 'Convite inválido ou expirado'; end if;
  insert into space_members (space_id, user_id, role)
  values (inv.space_id, auth.uid(), inv.role) on conflict do nothing;
  update space_invites set accepted_at = now() where id = inv.id;
  return inv.space_id;
end $$;