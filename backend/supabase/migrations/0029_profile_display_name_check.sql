-- 0029: S9 (R-25) limite de comprimento de profiles.display_name (1 a 60 caracteres após btrim)
-- Garante consistência entre a validação da UI no ecrã «A minha conta» e a base de dados.

update public.profiles
set display_name = coalesce(nullif(left(btrim(display_name), 60), ''), 'Membro')
where char_length(btrim(display_name)) < 1
   or char_length(btrim(display_name)) > 60;

alter table public.profiles
  add constraint profiles_display_name_len
  check (char_length(btrim(display_name)) between 1 and 60);

-- Alinhar o trigger de criação de perfil (0008) ao limite de 60 caracteres.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(
      nullif(left(btrim(new.raw_user_meta_data ->> 'display_name'), 60), ''),
      nullif(left(split_part(coalesce(new.email, ''), '@', 1), 60), ''),
      'Membro'
    )
  )
  on conflict (id) do nothing;
  return new;
end $$;

revoke all on function public.handle_new_user() from public, anon, authenticated;
