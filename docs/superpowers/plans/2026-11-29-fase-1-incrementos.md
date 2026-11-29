# Plano de incrementos da Fase 1 da Lumina

**Data:** 2026-11-29 (Europe/Lisbon)
**Estado:** plano em curso. Atualizado em 2026-11-29 depois do F1-A, do F1-B, do F1-C, do F1-C b, do F1-D, do F1-D b, do F1-E, do passo curto das zonas e prazos nas tarefas, do F1-F, do F1-G e de confirmar e reabrir tarefas.
**Base:** `feat/platforms` (`0b9affe`). Cadeia: `feat/shopping-list` (F1-A) → `feat/task-materials` (F1-B) → `feat/expenses` (F1-C) → `feat/settlements` (F1-C b) → `feat/members` (F1-D) → `feat/members-extras` (F1-D b) → `feat/floorplan` (F1-E) → `feat/task-zone` (zonas e prazo nas tarefas) → `feat/luma` (F1-F) → `feat/privacy` (F1-G) → `feat/task-verify` (confirmar e reabrir).
**Pedido:** o Filipe pediu para continuar a construção, aplicar o que ficou fechado na conversa inicial e as ideias da caixa, e deixar a app pronta o quanto antes. Orçamento zero: só opções grátis.

Este plano não substitui as specs já fechadas. Serve para ordenar o trabalho que ainda falta na Fase 1 e para situar as cinco ideias da caixa (18/11), que continuam adaptadas à Lumina e nunca copiadas dos concorrentes.

## O que já está fechado (e não se discute de novo)

- App de espaços partilhados (casas, garagens, armazéns e outros), Android, iOS e Web, com a assistente Luma.
- Flutter e Riverpod no cliente; Supabase (Postgres, RLS) no backend; textos só em pt-PT via ARB.
- Modelo CPE (quem concebeu, quem planeou, quem executou). Pontos só depois de outra pessoa ou um admin verificar, em eventos que não se reescrevem. Despesas em cêntimos inteiros, com rateio igual, por pesos ou valores exactos.
- A Luma propõe distribuição de tarefas (responsável fixo ou rotação) e só cria tarefas depois de um admin aprovar.
- Correções e testes pendentes antes de features novas. Código e testes no mesmo push. O Filipe cria o PR pelo link de compare; o merge é com merge commit e o branch fica.
- Identificador da app: `com.culturagratis.lumina` (domínio do Filipe). Sem orçamento para lojas pagas neste momento.
- Nunca mexer nos projetos Supabase «Cultura Grátis Lisboa» nem «CGL Ensaio SQL». Chaves só por `--dart-define`.

O alvo de 30 de novembro de 2026 (ADR-006) é amanhã. A Fase 1 utilizável não cabe num dia: o backend já está, mas vários ecrãs ainda são placeholder. Este plano continua esse alvo com incrementos curtos e testáveis, um a um, sem fingir que amanhã está tudo nas lojas.

## O que já existe

### Backend (migrações 0001 a 0010, testes pgTAP 193/193)

Espaços e membros, convites, planta e zonas, templates de planta, tarefas, materiais da tarefa ligados à lista de compras, pontos e verificação, despesas e acertos, regras e propostas da Luma, painéis `my_dashboard` e `space_dashboard`, criação de perfil e de espaço, e os grants das funções SECURITY DEFINER. Não falta schema da Fase 1. Os incrementos abaixo, salvo indicação em contrário, não precisam de migração nova: usam `select` / `insert` / `update` ou as RPCs que já existem, sob RLS.

### App Flutter (o que já se usa)

- Entrar e criar conta, com deep link `com.culturagratis.lumina://login-callback` (no Lumina dev, em 2026-11-29: Site URL esse deep link; redirects também `http://localhost:*` e `http://127.0.0.1:*`).
- Lista e criação de espaços, espaço actual gravado, arranque a repor o espaço.
- Lista de tarefas: criar só com título, marcar como feita, secções Por fazer / Feitas / Canceladas. No branch `feat/task-materials`, cada tarefa abre os materiais (acrescentar e marcar «em falta»).
- Lista de compras no branch `feat/shopping-list`: criar item, marcar comprado, atalho no painel. No `feat/task-materials`, os itens vindos de uma tarefa mostram o título da tarefa.
- Painel com os dois separadores (pessoal e do espaço), a ler as RPCs, e atalhos para tarefas e compras.
- Pastas android, ios e web no branch `feat/platforms` (ainda não está na main).
- i18n pt-PT no sítio certo; CI com analyze, testes Flutter e pgTAP local.

### App Flutter (ainda placeholder)

`/onboarding` e `/admin-panel` mostram só «Em construção».

## Ideias da caixa (18/11), estado Proposta

Nenhuma foi marcada como Aprovada na folha. O pedido de 29/11 em chat é o OK para as aplicar com critério: a Fase 1 primeiro (para a app servir), e das cinco ideias só a do texto de privacidade entra já neste ciclo. As outras ficam desenhadas, sem implementação agora.

| # | Ideia | Fase neste plano | Porquê |
|---|---|---|---|
| 5 | Texto honesto de privacidade (dados na UE, RLS, sem cifra ponta a ponta) | Incremento F1-G, curto | Barato, alinha o discurso, e era a primeira da ordem recomendada. Exportar e apagar a conta ficam para antes das lojas (M). |
| 1 | A Luma sugere o responsável com base no contributo (`executed_by` e pontos verificados) | Fase 2 | Precisa da UI da Luma e de respostas às perguntas em aberto (janela de tempo e o que conta). |
| 2 | Esforço por tarefa e indicador de equilíbrio no painel | Fase 2, com ou depois da 1 | Precisa da pergunta: o indicador é só para admins, para quem fez opt-in, ou para toda a gente? |
| 4 | Assinatura por espaço | Lançamento, não agora | Orçamento zero e a app ainda não está nas lojas. Quando houver produto para cobrar, a unidade é o espaço, não a pessoa. |
| 3 | API pública (primeiro só leitura) e tokens por espaço | Mais tarde | Só depois da app estável e da segurança dos tokens fechada. |

## Ordem dos incrementos

Todos os branches nascem de `feat/platforms` (ou do último incremento já na cadeia, se o anterior ainda não tiver merge). Compare: `feat/platforms...feat/<nome>` até a main receber as plataformas. Sem PR aberto por mim e sem merge.

### Bloqueio (não é branch): resolvido em 2026-11-29

No Lumina dev, Site URL `com.culturagratis.lumina://login-callback`. Redirect URLs: o mesmo deep link, `http://localhost:*` e `http://127.0.0.1:*` (para o `flutter run -d chrome`). Um origin web de produção, quando existir, entra também nesta lista.

### F1-A. Lista de compras (`feat/shopping-list`): feito (`a6fa483`)

O passo mais natural depois das tarefas: a lista partilhada do espaço já existe na base de dados.

- Listar itens do espaço (`select` em `shopping_items`, RLS).
- Criar item só com o nome (1 a 80 caracteres) via FAB; quantidade 1 por defeito.
- Marcar `needed` como `bought` por `update`. O trigger preenche `bought_at` / `bought_by` e, se o item veio de um material, limpa `is_missing`.
- Secções Por comprar e Comprados sempre visíveis quando há itens; Canceladas só com itens. Comprados só de leitura. A UI não cancela.
- Atalho no painel para `/shopping`.
- Sem migração nova. Sem ecrã de materiais da tarefa neste incremento (fica no F1-B).
- Testes de repositório e de ecrã, no mesmo push.

### F1-B. Materiais da tarefa ligados às compras (`feat/task-materials`): feito

Fecha a frase da Fase 1 «tarefas ligadas a compras». Branch empilhado em `feat/shopping-list`. Compare: `feat/shopping-list...feat/task-materials`.

- Ao tocar numa tarefa, abre o ecrã de materiais. Nas tarefas por fazer ou em curso, pode-se acrescentar um material (nome 1 a 80) e marcá-lo «em falta» (ligado por defeito, vai para as compras). Tarefas feitas ou canceladas só deixam ver os materiais.
- O trigger `sync_supply_to_shopping` já põe o item na lista e cancela-o se a falta for desmarcada.
- Na lista de compras, o item mostra «Da tarefa: …» quando o título é visível, ou «De uma tarefa» se só houver o id (por exemplo, se a RLS esconder a tarefa).
- Sem migração nova.

### F1-C. Despesas com rateio (`feat/expenses`): feito

- `/expenses` deixa de ser placeholder: lista as despesas do espaço (select em `expenses` sob RLS), mostra o saldo (`my_balance`) e cria com título, valor em euros (convertido para cêntimos), data, quem pagou e rateio igual, por pesos ou valores exactos, via `create_expense`.
- Os nomes de quem pagou e a lista de participantes vêm de `space_members` + `profiles` (consulta mínima, sem o ecrã de membros do F1-D).
- Sem migração nova. Sem acertos (`settlements`) neste passo: fica um passo imediato a seguir, antes ou a par do F1-D.
- Atalho no painel para `/expenses`. Correção: `ExpenseParticipant.toJson` envia `amount_cents`, como a RPC espera (antes ia `amount`).

### F1-C b. Acertos entre membros (`feat/settlements`): feito

- No ecrã de despesas, «Registar acerto»: quem pagou, quem recebeu e o valor em euros (cêntimos na base). Insert directo em `settlements` sob RLS (quem cria tem de ser um dos dois, ou admin).
- A lista de acertos aparece abaixo das despesas. O saldo (`my_balance`) atualiza-se a seguir. Com dois membros e saldo diferente de zero, o diálogo pré-preenche o sentido e o valor absoluto.
- Sem migração nova. Sem apagar acertos neste passo.

### F1-D. Membros e convites (`feat/members`): feito

- `/members` deixa de ser placeholder: lista os membros com nome e papel. Um admin cria um convite (insert em `space_invites` sob RLS), vê os pendentes e pode copiar o código ou a ligação `com.culturagratis.lumina://invite/…`.
- Em Espaços, «Tenho um convite» cola o código e chama `accept_invite`; o espaço passa a ser o escolhido. O deep link e as flags de visibilidade ficaram no F1-D b.
- Sem migração nova.
- Atalho no painel para `/members`.

### F1-D b. Deep link do convite e visibilidade (`feat/members-extras`): feito

- A ligação `com.culturagratis.lumina://invite/<código>` abre a app: intent-filter Android com `host=invite`, tipo de URL iOS já existente (o esquema cobre qualquer host), rota `/invite/:token`.
- Sem sessão, o ecrã pede para entrar e, depois do login, volta ao convite (`/auth?from=/invite/…`). Com sessão, aceita o convite, escolhe o espaço e vai ao painel. Continua a valer colar o código em Espaços.
- No ecrã de membros, um admin muda `can_see_expenses` e `can_see_others_tasks` nos membros comuns (os admins ficam sempre com as duas flags ligadas, pela restrição `admin_full_visibility`).
- Sem migração nova.

### F1-E. Planta simbólica (`feat/floorplan`): feito

- `/floorplan` deixa de ser placeholder: vê a grelha e a lista de zonas. Um admin aplica um modelo (`apply_floorplan_template`, que substitui as zonas), começa uma planta em branco, cria, ajusta ou apaga uma zona (nome, tipo e posição na grelha, sem sobreposição).
- Sem migração nova. Select / insert / update / delete em `floorplans` e `zones` sob RLS; aplicar modelo só pela RPC (só admin).
- Atalho no painel para `/floorplan`. Ligar a tarefa a uma zona e o prazo ficaram no passo curto `feat/task-zone`.

### Zonas e prazo nas tarefas (`feat/task-zone`): feito

- Ao criar uma tarefa, pode escolher-se uma zona da planta e um prazo (data). A lista mostra a zona e «Até …» ou «Atrasada (…)».
- No detalhe, uma tarefa aberta (`todo` / `in_progress`) deixa mudar ou limpar zona e prazo. Feitas e canceladas são só de leitura neste ponto.
- Sem migração nova. `zone_id` e `due_at` já existem na tabela `tasks` (validação: a zona tem de ser do mesmo espaço). Update sob RLS (`tasks_update`).
- Reabrir, verificação e pontos continuam de fora (como o plano já previa para um passo à parte).

### F1-F. Luma, propostas e aprovação (`feat/luma`): feito

- `/luma` deixa de ser placeholder. Só um admin pede uma proposta (`luma_propose`) para um período (no máximo 31 dias), vê os itens (regra, responsável, prazo e motivo) e aprova ou rejeita. Aprovar cria as tarefas; o CPE já vai na RPC (`planned_by` e `created_by` = admin que aprovou, `conceived_by` da regra).
- O admin gere regras: título, pontos, repetição (diária, semanal com dia ISO 1–7, mensal no dia 1), responsável fixo ou rotação (ordem dos membros escolhidos), zona opcional, e pode desativar a regra.
- Sem serviços pagos e sem APIs de IA: só regras locais e as RPCs SQL da migração 0006. A sugestão «quem contribuiu menos» (ideia 1) continua na Fase 2.
- Sem migração nova. Select / insert / update em `task_rules`, `task_rule_members`, `luma_proposals` e `luma_proposal_items` sob RLS (propostas só o admin vê); gerar, aprovar e rejeitar só pelas RPCs (só admin).
- Atalho no painel para `/luma`.

### F1-G. Texto honesto de privacidade (`feat/privacy`): feito

- `/privacy` mostra «Os teus dados» em pt-PT: dados na União Europeia (eu-west-1), isolamento por espaço e RLS, cifra em repouso do fornecedor, sem cifra ponta a ponta, e a promessa de exportar e apagar a conta antes das lojas.
- Só texto. Sem RPC de exportação e sem prazo de retenção inventado. O pedido usou a branch `feat/privacy` (o plano previa também `feat/privacy-text`).
- Atalho «Os teus dados» no painel (ícone na barra).

### Confirmar e reabrir tarefas (`feat/task-verify`): feito

- Uma tarefa feita mostra os pontos e se está por confirmar ou confirmada. Confirmar chama `verify_task` (outra pessoa, ou um admin; quem a fez não confirma a sua). Reabrir volta a `todo`; se já estava confirmada, o trigger estorna os pontos.
- Sem migração nova. Os pontos continuam a ser só eventos da migração 0004, não um número editável no ecrã.

### A seguir, ainda na Fase 1, se o tempo chegar

- Atalhos no painel: planta, membros, despesas, tarefas, compras, Luma e privacidade já estão.
- Nas tarefas: zona, prazo, reabrir, verificação e pontos já estão. Cancelar na UI, `in_progress` e realtime continuam de fora.
- Correção de 2026-11-29 (`feat/fix-deeplink-dialogs`): o handler nativo de links do Flutter fica desligado no Android e no iOS, para não competir com o `app_links`. As janelas que gravam não fecham por toque fora nem pelo botão de voltar enquanto o pedido está a decorrer.
- Onboarding curto.
- Painel admin só na web, no mínimo útil, sem polish profundo (fora do alvo original de novembro).

### Fora deste ciclo

- Notificações, modo offline, outros idiomas, polish visual profundo.
- Ideias 1 e 2 (Fase 2), ideia 4 (lançamento, orçamento zero por agora), ideia 3 (mais tarde).
- Exportar e apagar conta: antes das lojas, não bloqueia a Fase 1 utilizável.

## Como corre cada incremento

1. Branch novo a partir de `feat/platforms` (ou da cadeia acordada).
2. Se houver SQL novo, vai em ficheiro no repo, com RLS e pgTAP, e aplica-se só no Lumina dev.
3. UI em Flutter (Riverpod, go_router), textos só no ARB pt-PT.
4. Testes primeiro quando fizer sentido; `flutter analyze` limpo; todos os testes a passar.
5. Código e testes no mesmo push. CI verde. Sem abrir PR e sem merge.
6. APK release arm64 para o Filipe instalar no telemóvel, quando houver código novo.

## Decisões que ainda precisam do Filipe

- Quando fundir o `feat/platforms` na main (as plataformas ainda não estão lá). Os redirects do Lumina dev já estão: deep link, `http://localhost:*` e `http://127.0.0.1:*` (2026-11-29).
- Nas ideias 1, 2, 4 e 5, as perguntas em aberto do doc de 18/11 (janela e critério do contributo; quem vê o indicador de equilíbrio e quem define o esforço; preço único para casa e armazém; se o texto de privacidade leva já um prazo de retenção). Até lá, a implementação da Fase 2 não arranca, e o F1-G usa só o que já é verdade, sem prazo de retenção inventado.
- Se o alvo formal de 30/11 se revê (sugestão: manter a Fase 1 utilizável como prioridade, sem data-compromisso nova até tu a fechares).

## Fonte

Conversa e decisões já registadas (STATUS, specs da lista de tarefas, ADRs no doc «Registo de decisões», folha «Caixa de ideias» ainda em Proposta, doc «Ideias adaptadas de concorrentes» de 18/11). A pasta Drive da Lumina é `01 · Estúdio Índole/12 · Apps/Lumina`.
