-- 0036: só o dono muda o nome do espaço (GC-10, revisão do Gemini de 25/12/2026).
-- O R-24 e o QA (RF-06) dizem que só o owner renomeia, e a app só o mostra ao
-- owner, mas a spaces_update aceitava qualquer admin: um admin convidado
-- conseguia fazê-lo pela API. Fica igual à spaces_delete (0019): um admin
-- convidado altera 0 linhas. As colunas continuam limitadas ao nome (0032).
drop policy spaces_update on public.spaces;
create policy spaces_update on public.spaces for update using (
  exists (select 1 from public.space_members m
          where m.space_id = spaces.id and m.user_id = auth.uid()
            and m.relationship = 'owner'));
