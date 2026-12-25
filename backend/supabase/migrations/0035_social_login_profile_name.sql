-- 0035: nome do perfil nas contas criadas com Google ou Spotify
-- Estes fornecedores não enviam `display_name` (é o campo do registo por email
-- da app): o Supabase Auth guarda o nome em `full_name` e `name`. Sem isto, o
-- perfil ficava com o início do email.

create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(
      nullif(btrim(left(btrim(new.raw_user_meta_data ->> 'display_name'), 60)), ''),
      nullif(btrim(left(btrim(new.raw_user_meta_data ->> 'full_name'), 60)), ''),
      nullif(btrim(left(btrim(new.raw_user_meta_data ->> 'name'), 60)), ''),
      nullif(btrim(left(split_part(coalesce(new.email, ''), '@', 1), 60)), ''),
      'Membro'
    )
  )
  on conflict (id) do nothing;
  return new;
end $$;

revoke all on function public.handle_new_user() from public, anon, authenticated;
