-- 0027: exportar os meus dados em JSON (R-49)
-- RPC SECURITY DEFINER com search_path fixo e EXECUTE só para authenticated.
-- Devolve exclusivamente dados do próprio utilizador (auth.uid()).

create or replace function public.export_my_data() returns jsonb
language plpgsql stable security definer set search_path = public as $$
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
       where t.created_by = v_uid
          or t.assignee_id = v_uid
          or t.executed_by = v_uid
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
       where si.added_by = v_uid
          or si.bought_by = v_uid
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
    )
  );
end $$;

revoke all on function public.export_my_data() from public, anon;
grant execute on function public.export_my_data() to authenticated;
