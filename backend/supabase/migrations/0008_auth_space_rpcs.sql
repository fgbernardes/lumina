-- 0008: criar espaço por RPC e perfil automático ao registar

-- Criar espaço: o trigger on_space_created (0001) junta o criador como admin/owner.
-- Security definer evita o problema da RLS (spaces_select usa is_member, e o membro
-- só existe depois do AFTER INSERT), e devolve logo o id.
create function public.create_space(p_name text, p_kind space_kind default 'house')
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_name text := btrim(coalesce(p_name, ''));
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'Sessão necessária' using errcode = '28000';
  end if;
  if char_length(v_name) not between 1 and 80 then
    raise exception 'O nome do espaço tem de ter entre 1 e 80 caracteres'
      using errcode = '22023';
  end if;
  insert into spaces (name, kind, created_by)
  values (v_name, coalesce(p_kind, 'house'), v_uid)
  returning id into v_id;
  return v_id;
end $$;

revoke all on function public.create_space(text, space_kind) from public, anon;
grant execute on function public.create_space(text, space_kind) to authenticated;

-- Perfil automático para cada novo utilizador (idempotente)
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, display_name)
  values (
    new.id,
    coalesce(
      nullif(left(btrim(new.raw_user_meta_data ->> 'display_name'), 80), ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'Eu'))
  on conflict (id) do nothing;
  return new;
end $$;

revoke all on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Utilizadores já existentes sem perfil
insert into public.profiles (id, display_name)
select u.id,
       coalesce(nullif(left(btrim(u.raw_user_meta_data ->> 'display_name'), 80), ''),
                nullif(split_part(coalesce(u.email, ''), '@', 1), ''), 'Eu')
from auth.users u
on conflict (id) do nothing;
