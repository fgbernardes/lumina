# Lumina

App para gerir espaços partilhados (casas, garagens, armazéns, escritórios partilhados), com a assistente Luma.

- **Stack:** Flutter (Android e Web; pasta iOS existe mas iOS está fora da 1.0) + Supabase (Postgres, RLS e RPC; sem Realtime na 1.0, ADR-036)
- **Versão 1.0:** entrada/registo/recuperação de palavra-passe, espaços e membros (admin/membro), planta simbólica com zonas, tarefas e lista de compras automática, despesas com divisão, dashboards pessoal e do espaço, distribuição de tarefas pela Luma, i18n (pt-PT), segurança base e privacidade. As rotas `/onboarding` e `/admin-panel` foram retiradas da 1.0 (ADR-032 e ADR-033).

Estado atual: ver [docs/STATUS.md](docs/STATUS.md).

## Estado a 23/12/2026
- **No `main` (`221dcd4`):** migrações `0001` a `0022` (PR #13 fundido pelo Filipe a 23/12/2026).
- **Pendente no PR #17** (`feat/security-definer-audit` -> `main`, `e5d4603`, 4/4 checks verdes): migração `0023_security_definer_hardening`, auditoria [docs/SECURITY_DEFINER_AUDIT.md](docs/SECURITY_DEFINER_AUDIT.md) e reconciliação documental da Fase 3 (commits dos PRs #14 e #15).
- **Pendente no PR #16** (`feat/visual-v1-chatgpt` -> `feat/security-definer-audit`, 4/4 checks verdes): R-43 (Logótipo 03, ícones Android/Web, splash, manifest), Kit Visual Lumina 1.0 (fontes locais OFL Nunito e Inter, `tokens.json` claro e escuro WCAG 2.2 AA, `luma_estrela.png`), remoção de `/onboarding` e `/admin-panel`, 10 correções do ecrã de entrada e primeiros ecrãs representativos para revisão visual ADR-035.
- **Merges:** só com autorização explícita do Filipe. Nenhum agente nem a rotina faz merge ou deploy automático.
