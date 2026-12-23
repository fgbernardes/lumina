# Proposta de Limpeza dos Ramos Remotos (Lumina)

- **Data da análise:** 23/12/2026 (após merge do PR #17 em `main` no commit `f820cfb`).
- **Total de ramos remotos analisados (excluindo `origin/HEAD`):** 42.
- **Ação executada:** NENHUM ramo foi eliminado. Esta é apenas uma proposta para decisão explícita do Filipe.

## Resumo
- **Manter obrigatoriamente:** 2 (`origin/main` e `origin/feat/visual-v1-chatgpt` do PR #16 ativo).
- **Já fundidos em `origin/main` (candidatos seguros a eliminar após OK):** 38.
- **Não fundidos em `origin/main` (rever individualmente antes de qualquer eliminação):** 2.

## 1. Ramos a manter obrigatoriamente
| Ramo | Commit | Data | Estado | Recomendação |
|---|---|---|---|---|
| `origin/main` | `f820cfb` | 2026-12-23 | Ramo principal | Manter (obrigatório) |
| `origin/feat/visual-v1-chatgpt` | `16e4b47` | 2026-12-23 | PR #16 aberto (ativo) | Manter (PR #16 em curso) |

## 2. Ramos já fundidos em `origin/main` (candidatos a eliminar após OK)
| Ramo | Commit | Data | Última mensagem |
|---|---|---|---|
| `origin/feat/security-definer-audit` | `e5d4603` | 2026-12-23 | Merge pull request #15 from fgbernardes/docs/reconcile-status-fase3 |
| `origin/docs/reconcile-status-fase3` | `b44c6af` | 2026-12-23 | docs: reconciliar README, ROADMAP, STATUS e estrutura (Fase 3) |
| `origin/feat/fix-task-points-guards` | `2c013d6` | 2026-12-23 | db+app: guardas de tarefas, pontos e Luma (R-01 g) |
| `origin/feat/fix-delete-account` | `fecb39b` | 2026-12-22 | db: apagar conta, passagem automática de posse e Q2 (R-01 f, parte 2) |
| `origin/merge/fix-delete-space-2026-12-22` | `6f4de75` | 2026-12-22 | docs(STATUS): ramo de topo volta a ser o main; o Claude funde cada ramo da rotina por PR |
| `origin/feat/fix-delete-space` | `9530cac` | 2026-12-22 | db: só o owner apaga o espaço e a linha do owner fica admin e owner (R-01 f, parte 1) |
| `origin/docs/decisoes-31-33` | `bc34f3f` | 2026-12-21 | docs: decisões 31, 32 e 33 do Filipe (21/12); W2 no R-01 h, W3 no R-01 g |
| `origin/feat/fix-exmember-delete` | `08ede6a` | 2026-12-21 | docs: W1 feito; auditoria e revisão de 20/12 registadas, pendentes 31 a 33 |
| `origin/merge/cadeia-no-main-2026-12-20` | `617908a` | 2026-12-20 | docs: a cadeia está no main; a rotina passa a partir do main |
| `origin/feat/roadmap-auditoria-20-12` | `b58ba36` | 2026-12-20 | docs: limite de ramos passa a 30 (pendente 24) |
| `origin/feat/fix-owner-guard` | `dd8c699` | 2026-12-20 | db: só o dono mexe na posse do espaço; admin convidado não se faz owner nem convida owner (P1 da revisão de 16/12) |
| `origin/feat/fix-profile-columns` | `f4eeb05` | 2026-12-16 | db: colegas não leem data de nascimento nem género, e o admin só muda papel, relação e visibilidade de um membro (R-01 e, A3, N4) |
| `origin/feat/fix-settlements-c2` | `f71f08e` | 2026-12-15 | db: só quem recebe ou um admin regista um acerto, e os dois lados são do espaço ou já lá tiveram movimentos (C2, S4) |
| `origin/feat/roadmap-decisoes-2` | `30639a3` | 2026-12-14 | docs: decisões 21 (Supabase gratuito até a app estar pronta) e 22 (feat/shopping substituído e apagado) |
| `origin/feat/roadmap-decisoes` | `92a3506` | 2026-12-14 | docs: regista as decisões do Filipe de 13/12 e 14/12 e reordena a fila (só documentação) |
| `origin/feat/fix-reopen-executor` | `769bccb` | 2026-12-14 | db: reabrir limpa o executor e o executor de uma tarefa confirmada só muda depois de reabrir (R-01 d, A2 e N3) |
| `origin/feat/fix-expense-update` | `34179c2` | 2026-12-13 | db: fecha o dinheiro das despesas depois de criadas e a soma do rateio exato (R-01 c, N1) |
| `origin/feat/fix-task-update-guard` | `6615b6b` | 2026-12-12 | db: fecha as colunas sensíveis de tarefas em update (R-01 b) |
| `origin/infra/github-pro-2026-12-12` | `8bcafbd` | 2026-12-12 | GitHub Pro: controlar consumo do CI existente |
| `origin/feat/fix-task-insert-guard` | `abcb301` | 2026-12-11 | db: fecha o insert de tarefas por membro comum (R-01) |
| `origin/feat/roadmap` | `5d1ce3f` | 2026-12-10 | docs: roteiro até à versão final e teste da lista sem data fixa |
| `origin/feat/fix-deeplink-dialogs` | `db65960` | 2026-11-29 | docs: redirects do Lumina dev já estão no painel |
| `origin/feat/task-verify` | `f7f84ac` | 2026-11-29 | app: confirmar e reabrir tarefas (pontos na verificação) |
| `origin/feat/privacy` | `570cb7e` | 2026-11-29 | app: texto honesto de privacidade (F1-G) |
| `origin/feat/luma` | `85a2ea6` | 2026-11-29 | app: regras, propostas e aprovação da Luma (F1-F) |
| `origin/feat/task-zone` | `ee67782` | 2026-11-29 | app: zona e prazo nas tarefas (passo curto depois do F1-E) |
| `origin/feat/floorplan` | `29d6c23` | 2026-11-29 | test: formata floorplan_screen_test (CI dart format) |
| `origin/feat/members-extras` | `def42ec` | 2026-11-29 | app: deep link de convite e visibilidade dos membros (F1-D b) |
| `origin/feat/members` | `06a80bd` | 2026-11-29 | app: membros, convites e aceitar convite (F1-D) |
| `origin/feat/settlements` | `ef11737` | 2026-11-29 | app: acertos entre membros no ecrã de despesas (F1-C b) |
| `origin/feat/expenses` | `4d7742a` | 2026-11-29 | app: despesas com rateio e saldo (F1-C) |
| `origin/feat/task-materials` | `d2f161a` | 2026-11-29 | app: materiais da tarefa ligados à lista de compras (F1-B) |
| `origin/feat/shopping-list` | `a6fa483` | 2026-11-29 | app: lista de compras e plano de incrementos da Fase 1 |
| `origin/feat/platforms` | `0b9affe` | 2026-11-28 | app: deep link de confirmação de email (LD-5) |
| `origin/feat/tasks-list` | `b4f0bd3` | 2026-11-23 | app: tarefas com secção Canceladas e cabeçalhos fixos + spec e plano |
| `origin/feat/dashboards` | `cce7036` | 2026-11-05 | app: remove MemberNamesRepository (já sem usos) |
| `origin/feat/auth-spaces` | `93af198` | 2026-11-03 | docs(tests): padrão do sed cobre todas as asserções pgTAP (isnt, matches, ...) e verificação 1..N; STATUS sem a nota |
| `origin/feat/flutter-skeleton` | `e2da0aa` | 2026-11-03 | ci: job Supabase passa a bloquear; STATUS regista CI verde |

## 3. Ramos não fundidos em `origin/main` (rever antes de eliminar)
| Ramo | Commit | Data | Última mensagem |
|---|---|---|---|
| `origin` | `f820cfb` | 2026-12-23 | Merge pull request #17 from fgbernardes/feat/security-definer-audit |
| `origin/feat/fix-g1-g2-g3` | `13a6632` | 2026-12-23 | Merge pull request #14 from fgbernardes/feat/security-definer-audit |

## Próximo passo (só após autorização explícita do Filipe)
Se aprovares a eliminação do grupo 2, o comando será executado ramo a ramo com `git push origin --delete <ramo>`, mantendo sempre `main` e `feat/visual-v1-chatgpt` intactos.
