# Lumina

App para gerir espaços partilhados (casas, garagens, armazéns, escritórios partilhados), com a assistente Luma.

- **Stack:** Flutter (Android, iOS, Web + painel admin) + Supabase (Postgres, RLS, Edge Functions)
- **Fase 1:** onboarding, espaços e membros (admin/membro), planta simbólica com zonas, tarefas e lista de compras automática, despesas com divisão, dashboards, distribuição de tarefas pela Luma, i18n (pt-PT), segurança base.

Estado atual: ver [docs/STATUS.md](docs/STATUS.md).

## Estado a 23/12/2026
- **No `main` (`e9ebab1`):** migrações `0001` a `0021` (o PR #12, com `0020_delete_account` e `0021_task_points_guards`, foi fundido pelo Filipe a 23/12/2026).
- **Pendente no PR #13** (`feat/fix-g1-g2-g3`): migração `0022_delete_account_points_verify` (G1, G2 e G3).
- **Pendente no PR #14** (`feat/security-definer-audit`, empilhado no #13): migração `0023_security_definer_hardening` e a auditoria [docs/SECURITY_DEFINER_AUDIT.md](docs/SECURITY_DEFINER_AUDIT.md).
- Supabase Lumina dev em `eu-west-1` (Irlanda, UE): 19 tabelas em `public`, todas com RLS ativo.
- Roteiro e fila de trabalho: [docs/ROADMAP.md](docs/ROADMAP.md). Estrutura: [docs/estrutura.md](docs/estrutura.md).

**Merges:** Qualquer merge ou push para o `main`, deploy, fecho de PRs ou eliminação de ramos só acontece com autorização explícita do Filipe. Nenhum agente nem a rotina faz merge automático.
