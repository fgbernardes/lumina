-- 0038: mostrar o nome do espaço antes de aceitar um convite.
--
-- Só para quem tem sessão e um convite que podia aceitar agora mesmo: as
-- condições são as da accept_invite (0033). Quem tem um código válido já pode
-- entrar no espaço e ver-lhe o nome, por isso isto não revela nada de novo.
-- Devolve apenas o nome. Um convite que não serve devolve null, sem dizer
-- porquê. Não escreve nada e não gasta o convite.
create function public.invite_space_name(p_token text) returns text
language plpgsql stable security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Sessão necessária' using errcode = '28000';
  end if;
  return (
    select s.name
      from public.space_invites i
      join public.spaces s on s.id = i.space_id
      join public.space_members m
        on m.space_id = i.space_id
       and m.user_id = i.invited_by
       and m.role = 'admin'
     where i.token = p_token
       and i.accepted_at is null
       and i.expires_at > now()
       and (
         btrim(coalesce(i.email, '')) = ''
         or exists (
           select 1 from auth.users u
            where u.id = v_uid
              and lower(btrim(u.email)) = lower(btrim(i.email))
         )
       )
  );
end $$;

revoke all on function public.invite_space_name(text) from public, anon;
grant execute on function public.invite_space_name(text) to authenticated;

comment on function public.invite_space_name(text) is
  'Nome do espaço de um convite que a pessoa com sessão pode aceitar; null se não servir.';
