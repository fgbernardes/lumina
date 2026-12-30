-- 0054: RGPD nas tabelas da 2.0 e fecho do K2.
--
-- Exportar: a 0049 e a 0053 já traziam as crianças, a manutenção registada, a
--   disponibilidade, os desbloqueios da pessoa e as edições aceites. Faltavam as
--   propostas de manutenção revistas, os convites de edição por aceitar e os
--   feitos, as confirmações de tarefas de crianças e o que é do espaço
--   (objetivos, peças ganhas, animais e compras silenciadas).
-- Apagar a conta: faltavam os convites de edição por aceitar que a pessoa fez.
--   Já não serviam (accept_edition_invite exige que quem convidou ainda seja
--   admin), mas guardavam o nome e o email de terceiros. O resto das tabelas da
--   2.0 já saía ou ficava sem ligação à pessoa pelas chaves estrangeiras.
-- K2: a 0037 travou os membros, mas um admin ainda mexia nos materiais de uma
--   tarefa confirmada. Agora ninguém mexe: primeiro reabre-se a tarefa.
--
-- space_goal_steps fica fora da exportação: é uma tabela interna, sem pessoas,
-- que só evita contar a mesma tarefa duas vezes.

-- =========================================================================
-- K2: materiais de uma tarefa confirmada
-- =========================================================================
-- Comprar ou cancelar o artigo ligado continua a tirar o «em falta», e apagar a
-- tarefa ou o espaço continua a levar os materiais: nesses casos quem escreve é o
-- servidor, e não a pessoa. O trigger é o da 0037.
create or replace function public.guard_task_supply_verified() returns trigger
language plpgsql security invoker set search_path = public, pg_temp as $$
declare
  v_verified_at timestamptz;
begin
  if current_user in ('authenticated', 'anon') then
    -- Se alguém estiver a confirmar neste momento, espera e já vê a confirmação.
    -- O RLS deixa bloquear a tarefa a quem pode mexer nos materiais. Aos outros
    -- não devolve nada, e é a política de task_supplies que recusa.
    select t.verified_at into v_verified_at
      from tasks t
     where t.id = case when tg_op = 'INSERT' then new.task_id else old.task_id end
       for share;
    if v_verified_at is not null then
      raise exception 'A tarefa já foi confirmada. Reabre-a antes de mexer nos materiais'
        using errcode = '42501';
    end if;
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
revoke all on function public.guard_task_supply_verified() from public, anon, authenticated;

-- =========================================================================
-- Apagar a conta
-- =========================================================================
-- Corre antes de a chave estrangeira pôr invited_by a null. Os convites já
-- aceites ficam, porque são de quem os aceitou.
create or replace function public.remove_edition_invites_on_delete() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from edition_invites
   where email = lower(btrim(old.email))
      or (invited_by = old.id and accepted_at is null);
  return old;
end $$;
revoke all on function public.remove_edition_invites_on_delete() from public, anon, authenticated;

-- =========================================================================
-- Exportar os dados
-- =========================================================================
-- Igual à da 0053, com mais campos na manutenção e as partes novas.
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
            'zone_id', mi.zone_id,
            'template_key', mi.template_key,
            'title', mi.title,
            'points', mi.points,
            'every_count', mi.every_count,
            'every_unit', mi.every_unit,
            'last_done_on', mi.last_done_on,
            'next_due_on', mi.next_due_on,
            'notice_days', mi.notice_days,
            'active', mi.active,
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
    -- As propostas de manutenção que a pessoa aceitou ou saltou
    'maintenance_reviews', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', mp.id,
            'space_id', mi.space_id,
            'title', mi.title,
            'due_on', mp.due_on,
            'status', mp.status,
            'task_id', mp.task_id,
            'reviewed_at', mp.reviewed_at
          ) order by mp.reviewed_at, mp.id
        ),
        '[]'::jsonb
      )
        from maintenance_proposals mp
        join maintenance_items mi on mi.id = mp.item_id
       where mp.reviewed_by = v_uid
         and is_member(mi.space_id)
    ),
    -- Convites por aceitar: têm o nome e o email da pessoa. Só com o email
    -- confirmado, e sem o código, que é entregue por quem convidou.
    'edition_invites_received', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'edition', se.name,
            'guest_name', ei.guest_name,
            'email', ei.email,
            'created_at', ei.created_at,
            'expires_at', ei.expires_at
          ) order by ei.created_at, ei.id
        ),
        '[]'::jsonb
      )
        from edition_invites ei
        join special_editions se on se.key = ei.edition_key
        join auth.users u on u.id = v_uid
       where ei.accepted_at is null
         and ei.email = lower(btrim(u.email))
         and u.email_confirmed_at is not null
    ),
    -- Convites que a pessoa fez. O nome, o email e o código (que tem o nome) são
    -- de quem foi convidado, e por isso ficam de fora.
    'edition_invites_sent', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'edition', se.name,
            'space_id', ei.space_id,
            'created_at', ei.created_at,
            'expires_at', ei.expires_at,
            'emailed_at', ei.emailed_at,
            'accepted_at', ei.accepted_at
          ) order by ei.created_at, ei.id
        ),
        '[]'::jsonb
      )
        from edition_invites ei
        join special_editions se on se.key = ei.edition_key
       where ei.invited_by = v_uid
         and is_admin(ei.space_id)
    ),
    -- O que a pessoa confirmou. Sem o nome da criança nem o título: esses só saem
    -- com quem a registou, em child_profiles.
    'child_task_confirmations', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'task_id', ct.id,
            'confirmed_at', ct.confirmed_at
          ) order by ct.confirmed_at, ct.id
        ),
        '[]'::jsonb
      )
        from child_tasks ct
        join child_profiles c on c.id = ct.child_id
       where ct.confirmed_by = v_uid
         and is_admin(c.space_id)
    ),
    -- Daqui até às crianças: o que é do espaço e não de uma pessoa. Sai com quem
    -- ainda é membro, que já o vê na app.
    'space_goals', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'space_id', sg.space_id,
            'goal_key', sg.goal_key,
            'target', sg.target,
            'progress', sg.progress,
            'started_at', sg.started_at,
            'paused_at', sg.paused_at,
            'completed_at', sg.completed_at
          ) order by sg.started_at, sg.id
        ),
        '[]'::jsonb
      )
        from space_goals sg
       where sg.space_id in (select my_space_ids())
    ),
    'space_unlocks', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'space_id', su.space_id,
            'item_key', su.item_key,
            'unlocked_at', su.unlocked_at
          ) order by su.unlocked_at, su.space_id, su.item_key
        ),
        '[]'::jsonb
      )
        from space_unlocks su
       where su.space_id in (select my_space_ids())
    ),
    'space_animals', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', sa.id,
            'space_id', sa.space_id,
            'zone_id', sa.zone_id,
            'species', sa.species,
            'name', sa.name,
            'recipe', sa.recipe,
            'petted_at', sa.petted_at,
            'played_at', sa.played_at,
            'fed_at', sa.fed_at,
            'created_at', sa.created_at
          ) order by sa.created_at, sa.id
        ),
        '[]'::jsonb
      )
        from space_animals sa
       where sa.space_id in (select my_space_ids())
    ),
    'shopping_mutes', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'space_id', sm.space_id,
            'name', sm.name
          ) order by sm.space_id, sm.name_key
        ),
        '[]'::jsonb
      )
        from shopping_mutes sm
       where sm.space_id in (select my_space_ids())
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
