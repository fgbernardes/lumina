for p in select (e->>'user_id')::uuid as uid,
                  coalesce((e->>'weight')::numeric, 1) as w,
                  (e->>'amount_cents')::bigint as exact
             from jsonb_array_elements(p_participants) e
            order by ((e->>'user_id')::uuid = p_paid_by), e->>'user_id'  -- pagador no fim
  loop
