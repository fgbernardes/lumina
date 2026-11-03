# Estado do repositório

## Presentes
- `backend/supabase/migrations/0001_spaces_members.sql`
- `backend/supabase/migrations/0002_floorplan.sql`
- `backend/supabase/migrations/0003_tasks_shopping.sql`
- `backend/supabase/seed/0002_floorplan_templates.sql`
- `backend/supabase/tests/0001_rls_spaces_members.test.sql`
- `backend/supabase/tests/0003_rls_tasks_shopping.test.sql` (plan 20)
- `backend/supabase/migrations/0004_points.sql` (versão original, **sem** as correções)
- `docs/pending/0004_fixes_patch.sql` (correções da 0004: task_reopened, points_events sem unique, set_my_ranking...)
- `docs/pending/0004_test_original_plan18.sql` (teste original da 0004, plan 18)
- `docs/pending/0004_test_fragment_ranking_optin.sql` e `docs/pending/0004_test_fragment_reabrir.sql` (fragmentos do teste corrigido)
- `docs/pending/0003_fix_shopping_bought_proposta.sql` (correção proposta, por aprovar)
- `backend/supabase/migrations/0005_expenses.sql` (versão original, **sem** as correções)
- `backend/supabase/tests/0005_rls_expenses.test.sql` (plan 19; versão recebida, pode não refletir as correções)
- `docs/pending/0005_fixes_patch.sql` (política expenses_select com `expenses.id`, `my_balance`)
- `docs/pending/0005_fragment_create_expense_loop.sql` (loop do create_expense com o pagador no fim, para o resto dos cêntimos)
- `docs/estrutura.md`
- `docs/archive/0001_v1_obsoleta.sql` (versão antiga da 0001, só para referência)

## Em falta
- Testes da 0002
- 0004 completa já corrigida e teste 0004 completo (há só original + patch + fragmentos; falta o Filipe enviar a versão final ou autorizar que se monte a partir destas peças)
- 0005 completa já corrigida (há original + patch + fragmento; falta versão final ou OK para montar) e confirmação de que o teste 0005 é a versão final
- Migração 0006 (Luma) e respetivo teste

## Resultados de testes
- 0001: 20/20 passaram em Postgres 15 + pgTAP local (emulação de auth/roles do Supabase).
- 0001: **20/20 passaram no Supabase real**, projeto `Lumina dev` (ref `oilmnibrvcvppqzpfnyl`, eu-west-1), em 2026-11-03.
  - Execução via `execute_sql` do MCP com captura TAP adaptada (ver `backend/supabase/tests/tools/README.md`). A lógica dos testes não foi alterada.

## Projeto Supabase `Lumina dev`
- Migrações aplicadas: 0001 `spaces_members`, 0002 `floorplan`, 0003 `tasks_shopping` (sem erros).
- Seed `0002_floorplan_templates` aplicado (sem erros).
- Extensão `pgtap` ativa no schema `extensions`.

## Teste 0003 (Lumina dev, 2026-11-03)
- Com a 0003 atual: **falha** antes de terminar, no `update shopping_items set status = 'bought'`:
  `ERROR: 27000: tuple to be updated was already modified by an operation triggered by the current command`
  - Causa: o trigger BEFORE `shopping_bought` atualiza `task_supplies`; o trigger AFTER `sync_supply_to_shopping` volta a atualizar a mesma linha de `shopping_items`.
  - Correção proposta (por aprovar): `docs/pending/0003_fix_shopping_bought_proposta.sql` (o BEFORE só preenche bought_at/bought_by; a atualização de `task_supplies` passa para um trigger AFTER).
- Com a correção aplicada só dentro de uma transação desfeita: **20/20 passaram**.
