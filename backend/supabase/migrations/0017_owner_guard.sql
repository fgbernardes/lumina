-- 0017: posse do espaço (P1, alta, revisão do Claude de 16/12/2026, opção A)
-- Um admin convidado fazia update à própria linha com relationship = 'owner'
-- ou criava um convite já como owner, e passava a contar como dono. Pela
-- decisão 18 (S3, 14/12/2026) a linha do owner só é mudada ou removida pelo
-- próprio. Esta migração antecipa essa parte do R-01 k e fecha a promoção.
-- Funções e migrações (auth.uid() nulo) não são travadas, para a passagem
-- de posse futura (R-56) correr numa função própria.

update public.space_invites set relationship = 'other' where relationship = 'owner';
alter table public.space_invites
  add constraint invite_not_owner check (relationship <> 'owner');

create function public.guard_owner() returns trigger
language plpgsql set search_path = public as $$
begin
  if auth.uid() is not null and (
       (old.relationship = 'owner' and auth.uid() <> old.user_id)
    or (tg_op = 'UPDATE' and old.relationship <> 'owner' and new.relationship = 'owner')
  ) then
    raise exception 'Só o dono mexe na posse do espaço' using errcode = '42501';
  end if;
  return coalesce(new, old);
end $$;
revoke all on function public.guard_owner() from public, anon, authenticated;
create trigger guard_owner before update or delete on public.space_members
  for each row execute function public.guard_owner();
