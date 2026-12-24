-- 0030: R-56, passar a posse do espaço (transfer_ownership)
--
-- Decisão 18 (S3, 14/12/2026): a linha com relationship = 'owner' só é mudada
-- pelo próprio; passar a posse fica para uma RPC própria, transfer_ownership.
-- Decisão 29 (20/12/2026, confirmada pela decisão 33 a 21/12/2026): o owner só
-- sai do espaço depois de passar a posse. Até aqui só havia a passagem
-- automática quando o owner apaga a conta (0020/0022).
--
-- Regras da RPC public.transfer_ownership(p_space, p_new_owner):
--   - exige sessão (28000) e espaço e novo dono não nulos (22023);
--   - só o owner atual do espaço passa a posse (42501);
--   - não passa a posse a si próprio nem a quem não é membro atual (22023);
--   - o novo owner fica relationship = 'owner' e role = 'admin';
--   - o owner antigo fica relationship = 'other' (relationship não aceita nulo,
--     'other' é o valor por omissão) e mantém role = 'admin'.
--
-- SECURITY DEFINER porque o guard_owner (0017/0019/0020) impede qualquer
-- escrita direta de relationship = 'owner' pelos clientes. A função abre a
-- janela lumina.owner_handover = 'on' (Q2, 0020) só durante as duas
-- atualizações e fecha-a logo a seguir, tal como handle_user_deleted.
-- O guard_owner não muda: a escrita direta pelos clientes continua travada.
--
-- Corridas: bloqueia primeiro a linha do espaço (FOR NO KEY UPDATE, compatível
-- com as verificações de FK) e depois as linhas dos membros por ordem de
-- user_id (FOR UPDATE), para duas passagens simultâneas no mesmo espaço
-- correrem em série e nunca ficar 0 ou 2 owners.

create function public.transfer_ownership(p_space uuid, p_new_owner uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Sessão necessária' using errcode = '28000';
  end if;
  if p_space is null or p_new_owner is null then
    raise exception 'Espaço e novo dono são obrigatórios' using errcode = '22023';
  end if;

  perform 1 from spaces where id = p_space for no key update;
  perform 1 from space_members
   where space_id = p_space
   order by user_id
     for update;

  if not exists (
    select 1 from space_members
     where space_id = p_space and user_id = v_uid and relationship = 'owner'
  ) then
    raise exception 'Só o dono passa a posse do espaço' using errcode = '42501';
  end if;
  if p_new_owner = v_uid then
    raise exception 'Não podes passar a posse a ti próprio' using errcode = '22023';
  end if;
  if not exists (
    select 1 from space_members
     where space_id = p_space and user_id = p_new_owner
  ) then
    raise exception 'O novo dono tem de ser membro do espaço' using errcode = '22023';
  end if;

  perform set_config('lumina.owner_handover', 'on', true);
  begin
    -- Primeiro o owner antigo deixa a posse, depois o novo owner recebe-a
    update space_members
       set relationship = 'other'
     where space_id = p_space and user_id = v_uid;

    update space_members
       set relationship = 'owner', role = 'admin'
     where space_id = p_space and user_id = p_new_owner;
  exception when others then
    perform set_config('lumina.owner_handover', '', true);
    raise;
  end;
  perform set_config('lumina.owner_handover', '', true);
end $$;

revoke all on function public.transfer_ownership(uuid, uuid) from public, anon;
grant execute on function public.transfer_ownership(uuid, uuid) to authenticated;

comment on function public.transfer_ownership(uuid, uuid) is
  'R-56: o owner atual passa a posse do espaço a outro membro atual. O novo owner fica admin; o antigo continua admin sem a posse.';
