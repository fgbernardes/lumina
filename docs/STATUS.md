# Estado do repositório

## Presentes
- `backend/supabase/migrations/0001_spaces_members.sql`
- `backend/supabase/migrations/0002_floorplan.sql`
- `backend/supabase/migrations/0003_tasks_shopping.sql`
- `backend/supabase/seed/0002_floorplan_templates.sql`
- `backend/supabase/tests/0001_rls_spaces_members.test.sql`
- `docs/estrutura.md`
- `docs/archive/0001_v1_obsoleta.sql` (versão antiga da 0001, só para referência)

## Em falta
- Testes da 0002 e da 0003
- Migrações 0004 (pontos), 0005 (despesas), 0006 (Luma)
- Testes da 0004, 0005 e 0006

## Resultados de testes
- 0001: 20/20 passaram em Postgres 15 + pgTAP local (emulação de auth/roles do Supabase).
- 0001: **20/20 passaram no Supabase real**, projeto `Lumina dev` (ref `oilmnibrvcvppqzpfnyl`, eu-west-1), em 2026-11-03.
  - Execução via `execute_sql` do MCP com captura TAP adaptada (ver `backend/supabase/tests/tools/README.md`). A lógica dos testes não foi alterada.

## Projeto Supabase `Lumina dev`
- Migrações aplicadas: 0001 `spaces_members`, 0002 `floorplan`, 0003 `tasks_shopping` (sem erros).
- Seed `0002_floorplan_templates` aplicado (sem erros).
- Extensão `pgtap` ativa no schema `extensions`.
