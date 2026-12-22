-- 0019: apagar o espaço (R-01 f, A1 da auditoria de 10/12/2026)
-- Apagar um espaço falhava sempre: a cascata em space_members disparava
-- «O espaço precisa de pelo menos um admin» (e, com um admin convidado, o
-- guard_owner dava 42501, Q3 da revisão de 20/12). Pela decisão 18 (S3) e pela
-- pendente 23 (opção A, 20/12) só o owner apaga o espaço; um admin convidado
-- apaga 0 linhas. Q1 e W4 (revisões de 20/12): a linha do owner fica sempre
-- role = 'admin' e relationship = 'owner'. Decisão 29 (20/12, confirmada a
-- 21/12): o owner só sai depois de passar a posse (R-56). Com auth.uid() nulo
-- (migrações e, por agora, apagar a conta) os guardas não travam; a parte de
-- apagar a conta fica para o resto do R-01 f.

drop policy spaces_delete on public.spaces;
create policy spaces_delete on public.spaces for delete using (
  exists (select 1 from public.space_members m
          where m.space_id = spaces.id and m.user_id = auth.uid()
            and m.relationship = 'owner'));

-- Quando o espaço já foi apagado (cascata), as linhas dos membros saem sem guarda
create or replace function public.ensure_admin_left() returns trigger
language plpgsql set search_path = public as $$
begin
  if tg_op = 'DELETE' and not exists (select 1 from spaces where id = old.space_id) then
    return old;
  end if;
  if old.role = 'admin' and not exists (
    select 1 from space_members
    where space_id = old.space_id and role = 'admin' and user_id <> old.user_id
  ) and (tg_op = 'DELETE' or new.role <> 'admin') then
    raise exception 'O espaço precisa de pelo menos um admin';
  end if;
  return coalesce(new, old);
end $$;
revoke all on function public.ensure_admin_left() from public, anon, authenticated;

create or replace function public.guard_owner() returns trigger
language plpgsql set search_path = public as $$
begin
  if auth.uid() is null then
    return coalesce(new, old);
  end if;
  if tg_op = 'DELETE' and not exists (select 1 from spaces where id = old.space_id) then
    return old;
  end if;
  if old.relationship = 'owner' and (
       auth.uid() <> old.user_id
    -- sem outro admin, quem trava é o ensure_admin_left (mensagem de sempre)
    or (tg_op = 'DELETE' and exists (select 1 from space_members
          where space_id = old.space_id and role = 'admin' and user_id <> old.user_id))
    or new.role <> 'admin' or new.relationship <> 'owner'
    or new.user_id <> old.user_id or new.space_id <> old.space_id
  ) then
    raise exception 'Só o dono mexe na posse do espaço, e só a passa com a passagem de posse'
      using errcode = '42501';
  end if;
  if tg_op = 'UPDATE' and old.relationship <> 'owner' and new.relationship = 'owner' then
    raise exception 'Só o dono mexe na posse do espaço' using errcode = '42501';
  end if;
  return coalesce(new, old);
end $$;
revoke all on function public.guard_owner() from public, anon, authenticated;
