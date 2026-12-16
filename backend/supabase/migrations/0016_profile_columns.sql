-- 0016: colunas do perfil e da linha de membro (R-01 e)
-- Fecha dois achados das auditorias do Claude:
--
-- A3 (alta, 10/12 e 13/12/2026): a política profiles_select deixa qualquer
-- colega de espaço ler a linha inteira do perfil, incluindo a data de
-- nascimento e o género. A RLS decide linhas, não colunas, por isso a
-- correção é por privilégios de coluna. A app só lê "id, display_name" dos
-- colegas (space_members_repository.dart). Para a pessoa continuar a ver o
-- seu próprio perfil completo fica a RPC my_profile() (para o R-25).
--
-- N4 (alta, 13/12/2026): a política members_update deixa o admin mudar
-- qualquer coluna de space_members, incluindo user_id e space_id. Bastava
-- trocar o user_id para meter outra pessoa no espaço sem convite, ou passar
-- um membro para outro espaço onde o admin manda. O admin passa a mudar só
-- role, relationship, can_see_expenses e can_see_others_tasks. O
-- show_in_ranking continua a mudar-se só pelo set_my_ranking (SECURITY
-- DEFINER, 0004).
--
-- A proteção da linha do owner (S3) e a regra «só o owner apaga o espaço»
-- ficam para o R-01 k (decisão 18, 14/12/2026).

-- ===== A3: colunas do perfil =====
revoke select on public.profiles from anon, authenticated;
grant select (id, display_name, avatar_url, locale, created_at)
  on public.profiles to authenticated;

-- SECURITY DEFINER é preciso: authenticated deixou de ter SELECT em
-- birth_date e gender. Só devolve a linha de quem chama.
create or replace function public.my_profile()
returns public.profiles
language sql stable security definer set search_path = public as $$
  select * from profiles where id = auth.uid();
$$;
comment on function public.my_profile() is
  'Perfil completo de quem chama (inclui birth_date e gender, que os colegas não leem). A3, 0016.';
revoke all on function public.my_profile() from public, anon;
grant execute on function public.my_profile() to authenticated;

-- ===== N4: colunas da linha de membro =====
revoke update on public.space_members from anon, authenticated;
grant update (role, relationship, can_see_expenses, can_see_others_tasks)
  on public.space_members to authenticated;
