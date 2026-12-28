# Roteiro da Lumina até à versão final (Android e Web)

Atualizado em 2026-12-14 (Europe/Lisbon), ramo `feat/roadmap-decisoes`, e a 2026-12-20 no ramo `feat/roadmap-auditoria-20-12` (lacunas da auditoria do Claude de 10/12 e decisão 28), com as decisões do Filipe confirmadas no chat a 14/12/2026. Revisto no ramo `feat/roadmap-decisoes-2` com as decisões 21 e 22 (14/12/2026, 22:49). C2 feito a 15/12/2026 no ramo `feat/fix-settlements-c2`. R-01 e feito a 16/12/2026 no ramo `feat/fix-profile-columns`, com a revisão do Claude de 15/12 registada. Reconciliado a 2026-12-23 no ramo `docs/reconcile-status-fase3` (estado das migrações, PRs #13 e #14 e decisões de 23/12). Este ficheiro é a fila de trabalho. A rotina diária das 09:00 (Lisboa) e quem programa à mão leem-no, pegam no primeiro item por fazer e fazem um incremento por dia.

Fontes: plano da Fase 1 (`docs/superpowers/plans/2026-11-29-fase-1-incrementos.md`, cópia no Drive), registo de decisões (ADR-001 a ADR-010), requisitos e histórias de utilizador de 6/11 (RF-01 a RF-32, US-01 a US-12), caixa de ideias (só o texto de privacidade está aprovado para este ciclo) e o que já existe no código (`docs/STATUS.md`).

> **Nota de estado visual (23/12/2026, PR #16):** R-43 está implementado no PR #16 (pendente de merge e verificação em dispositivo real). R-37 e R-38 permanecem abertos até conclusão da revisão visual ADR-035 e aprovação pelo Filipe das propostas do Manual Mestre (30 páginas) e das 62 pranchas Android/Web. Sem Realtime na 1.0 (ADR-036) e sem `/onboarding` nem `/admin-panel` na 1.0 (ADR-032, ADR-033).

## Como se usa (contrato da rotina)

1. Lê `docs/STATUS.md`: a secção «Ramo de topo da cadeia» diz de que ramo se parte (desde 20/12/2026, o `main`). Faz `git fetch` e cria o ramo do item (`feat/<nome>`) a partir desse ramo.
2. O item é o primeiro `- [ ]` da secção «Fila», de cima para baixo. Não saltar itens. Se um item ficar bloqueado, escreve o motivo no STATUS (secção «Bloqueios») e passa ao seguinte só se não depender dele.
3. Um item é um dia de trabalho. Se não couber, faz a parte que fecha limpa, deixa o resto como novo item logo a seguir (`R-xx b`) e explica no STATUS.
4. Antes de qualquer push: `dart format`, `flutter analyze` limpo, `flutter test` todo verde. Se o item tem SQL, o pgTAP também (CI local do Supabase). Código e testes no mesmo commit. Se algo falhar, não há push: regista no STATUS.
5. Push só do ramo do item. Sem push para `main`, sem merge, sem PR, sem deploy nem publicação.
6. Fecha o item: troca `- [ ]` por `- [x]` e acrescenta a data e o commit, atualiza o STATUS (nova secção do ramo e «Ramo de topo da cadeia»), tudo no mesmo ramo.
7. Migrações SQL: ficheiro novo `backend/supabase/migrations/00NN_*.sql` com RLS e pgTAP. Só se aplicam no Supabase «Lumina dev» (ref `oilmnibrvcvppqzpfnyl`). Se a rotina não tiver acesso a esse projeto, deixa o SQL e o teste no repo, o CI valida num Postgres local, e o STATUS diz «migração por aplicar no Lumina dev».

Regras fixas: nunca tocar nos projetos Supabase «Cultura Grátis Lisboa» nem «CGL Ensaio SQL»; nunca usar a `service_role`; chaves só por `--dart-define`; orçamento zero (nada pago, nem APIs de IA); iOS fora; textos só em pt-PT no ARB, sem travessões; nada de ideias de concorrentes que o Filipe não tenha aprovado.

### Onde estão as decisões e auditorias (a partir de 14/12/2026)

Toda a informação sobre a Lumina fica na pasta do Drive «01 · Estúdio Índole» > «12 · Apps» > «Lumina» (`1Ax4my4Lmy9J4mjIqQo4WeUfbyRiEJ-ir`).

- Decisões do Filipe: subpasta «00 · Governação e Decisões» (`1WbOMIDXEboslQRx7JirfmoCa_9Vj4yhq`).
- Auditorias e relatórios: subpasta «06 · Relatórios e Estado» (`1mX_sIatV2zEBBt2U-80IwT3nWXI_UUYw`).
- Os ficheiros anteriores a 14/12/2026 continuam na «01 · Caixa de Troca - IAs» e valem na mesma.
- Antes de cada incremento, ver se há ficheiros novos nessas duas subpastas. Um documento de decisões só conta quando o Filipe o confirma no chat.

### Regras para cada correção de segurança

1. Primeiro o pgTAP que reproduz a falha (tem de falhar antes da correção), depois a migração nova `00NN`. Os testes existentes continuam verdes.
2. Usar os nomes de testes que o relatório da auditoria propõe.
3. Funções novas: `SECURITY DEFINER` só quando for preciso, sempre com `search_path` fixo, sem `EXECUTE` para `public` e `anon`. Funções de trigger sem `EXECUTE` para `authenticated`.
4. Escrever no STATUS que achado se fechou (código S, N, M, etc.) e o commit, para a auditoria seguinte confirmar.

## Direção visual

Pedido do Filipe em 10/12/2026: o design da app é inspirado no jogo The Sims, adaptado e nunca copiado.

- **Planta**: isométrica ou em vista de cima, com divisões e objetos, num ambiente lúdico e colorido.
- **Estado**: indicadores de «necessidades» por divisão e por espaço, com barras e cores.
- **Seleção**: um marcador por cima do elemento selecionado.
- **Luma**: apresentação e tom simpáticos.
- **Limites**: nada de nomes, logótipos, assets ou marca registada do jogo; tudo desenhado de raiz no código (`CustomPainter`, ícones do Material). Ninguém é comparado nem pontuado pelas barras; as barras falam de divisões e de coisas por fazer.
- **Acessibilidade**: o contraste e o resto mantêm-se. A cor nunca é a única informação (cada barra tem ícone e texto), o movimento respeita «reduzir animações», os alvos de toque têm 48 dp, e a planta tem sempre uma alternativa em lista.
- **Dados**: as «necessidades» saem de dados que já existem (tarefas por zona, compras). Sem decoração escolhida, os objetos das divisões são decoração por tipo de divisão. Desde a ADR-054 (27/12/2026) um admin pode escolher o chão, a cor das paredes e os objetos de cada divisão, guardados em `zone_styles` e `zone_objects` (`0039`).
- **Depois da versão final**: o Filipe e a Grok Bot afinam o visual e as correções em conjunto. Os itens `visual-*` entregam uma base consistente e fácil de mudar (tokens), não o acabamento final.

## Fila

Reordenada a 14/12/2026 pela ordem que o Filipe confirmou no chat, a partir das decisões de 13/12 e 14/12 e da auditoria semanal de 13/12/2026. Os itens já feitos ficam no topo, como referência. A seguir vem a ordem numerada, de 1 a 14; dentro de cada número, os itens seguem a ordem em que aparecem. Cada item diz o ramo e a aceitação.

### Já feitos

- [x] **R-01** · `feat/fix-task-insert-guard` · feito em 2026-12-11 · Fechar a lacuna do insert em `tasks` (migração). Hoje os triggers `protect_task_points` e `protect_task_assignment` só correm em update, e a política de insert só pede `is_member`, por isso um membro comum pode criar uma tarefa já com pontos altos, com responsável ou com estado `done`. Primeiro um pgTAP que reproduz a falha; depois um trigger BEFORE INSERT. Aceitação: membro comum só cria tarefas com `points` por defeito, sem `assignee_id`, sem `planned_by` e em `todo`; admin continua a poder tudo; `luma_approve` continua a funcionar; pgTAP novo verde; a app cria tarefas sem enviar esses campos.
- [x] **R-01 b** · `feat/fix-task-update-guard` · feito em 2026-12-12 · Fechar as colunas sensíveis de `tasks` em update (C3 da auditoria do Claude de 10/12/2026). Um membro comum ainda pode trocar `executed_by`, limpar `verified_at`/`verified_by`, mudar `due_at` depois de concluída, e mudar `space_id`, `created_by`, `conceived_by`, `completed_at` ou `rule_id`. Aceitação: pgTAP que reproduz cada caso antes da correção; trigger BEFORE UPDATE que só deixa passar admin e RPCs; reabrir, concluir e `verify_task` continuam a funcionar; testes 0003, 0004 e 0006 verdes.
- [x] **R-01 c** · `feat/fix-expense-update` · feito em 2026-12-13 · Impedir que o criador de uma despesa mude o valor, quem pagou, o espaço ou o rateio depois de criada (C1, confirmado). Aceitação: update de `amount_cents`, `paid_by`, `space_id` e `split` recusado; título e data continuam editáveis; saldo intacto; pgTAP novo. Inclui o N1 da auditoria de 13/12/2026 (rateio exato com um valor em falta saltava a verificação da soma).

### 1. R-01 d (feito)

- [x] **R-01 d** · `feat/fix-reopen-executor` · feito em 2026-12-14 · Ao reabrir uma tarefa ainda por confirmar, limpar `executed_by` para a próxima conclusão contar para quem a volta a fazer (A2, confirmado). Aceitação: B conclui, reabre, o admin passa a C, C conclui, e `executed_by` é C; pgTAP. Inclui o N3 da auditoria de 13/12/2026 (confirmado): nem o admin troca o executor de uma tarefa já confirmada; tem de reabrir primeiro, para o estorno ir para quem recebeu os pontos. Aceitação extra: B conclui, C confirma, o admin tenta trocar o executor e é recusado; ao reabrir, B e C ficam a zero. Feito com a 0014, que também impede o admin de limpar ou escrever a confirmação por update direto (variante do N3 encontrada ao testar: limpar a confirmação sem reabrir fugia ao estorno).

### 2. C2 com o S4 (feito)

- [x] **C2** · `feat/fix-settlements-c2` · feito em 2026-12-15 com a 0015 (`belongs_or_belonged` e nova política `settlements_insert`; o 0005 passou a registar o acerto por quem recebe) · Acertos de contas (C2, crítico, auditoria do Claude de 10/12/2026, confirmado): hoje quem deve consegue registar o próprio pagamento, até com alguém de fora do espaço. Decisões: opção A (decisão 16, 13/12): regista o acerto só quem recebe o dinheiro, ou um admin do espaço; não se acrescenta estado nem ecrã novo. S4, opção A (14/12): cada lado do acerto tem de ser membro atual do espaço, ou alguém que já teve movimentos nesse espaço, ou seja, uma linha em `expenses`, `expense_shares` ou `settlements` desse espaço. O aviso a quem sai com saldo diferente de zero fica no R-19. Onde: `0005_expenses.sql`, política `settlements_insert`. Aceitação: pgTAP «Acerto com não membro recusado», «Quem deve não regista o próprio pagamento», «Quem recebe regista o acerto de um ex-membro com movimentos» e «Acerto com quem nunca foi membro continua recusado», que falham antes da correção; quem recebe e o admin continuam a registar; testes 0005 e 0013 verdes. O diálogo de acerto na app é ajustado no R-01 j (S11).

### 3. R-01 e (A3 e N4, feito)

- [x] **R-01 e** · `feat/fix-profile-columns` · feito em 2026-12-16 com a 0016 (`profiles` só com SELECT em `id`, `display_name`, `avatar_url`, `locale` e `created_at`; RPC `my_profile()` para o próprio perfil completo; `space_members` só com UPDATE em `role`, `relationship`, `can_see_expenses` e `can_see_others_tasks`; assert 17 do 0004 passou a `throws_ok` 42501) · Impedir que um colega de espaço leia `birth_date` e `gender` (A3, confirmado). Aceitação: select dessas colunas por outro membro falha; a app continua a ler `id` e `display_name`; pgTAP. Inclui o N4 da auditoria de 13/12/2026 (confirmado, alta): o admin não troca `user_id` nem `space_id` de uma linha de `space_members` (privilégios por coluna: só `role`, `relationship`, `can_see_expenses` e `can_see_others_tasks`); o assert 17 do 0004 passa a `throws_ok` 42501; `set_my_ranking` continua a funcionar.

### 4. R-01 f (A1) com apagar a conta

- [x] **P1** · `feat/fix-owner-guard` · feito em 2026-12-20 · Posse do espaço (revisão do Claude de 16/12, alta): admin convidado não se faz owner nem convida owner; a linha do owner só é mudada ou removida pelo próprio (migração 0017, trigger `guard_owner` e `invite_not_owner`). Antecipa a parte do S3 do R-01 k.
- [x] **W1** · `feat/fix-exmember-delete` · Quem sai ou é removido de um espaço continuava a apagar, com um DELETE sem filtro, as tarefas, compras, despesas e acertos que lá criou (auditoria do Claude de 20/12/2026, alta, confirmado com pgTAP local e no Lumina dev). Migração 0018: `is_member(space_id)` nas quatro políticas de DELETE e no using de `tasks_update` e `expenses_update`. Feito a 21/12/2026, commit `216659f`.

- [x] **R-01 f** · `feat/fix-delete-space` e `feat/fix-delete-account` · Deixar apagar um espaço: hoje a cascata em `space_members` dispara «O espaço precisa de pelo menos um admin» (A1, confirmado para apagar espaço). Pela decisão S3 (14/12), só o owner apaga o espaço; a proteção da linha do owner entra no R-01 k. Vai junto o apagar a conta (decisão 8, 13/12): apaga o que é pessoal (perfil, pontos e histórico pessoal) e deixa as despesas e os acertos com a pessoa marcada como «membro removido», para os saldos dos outros continuarem a fechar. Rever as chaves estrangeiras para `auth.users` sem `on delete`, que hoje impedem apagar a conta e o espaço. Aceitação: `delete from spaces` pelo admin passa; quando o R-01 k estiver feito, só o owner o consegue fazer, e se o R-01 f vier antes, o R-01 k acrescenta essa restrição; o último admin continua impedido de sair ou de se despromover enquanto o espaço existe; apagar a conta remove o pessoal e as despesas e acertos ficam com «membro removido»; pgTAP, que falha antes da correção. O ecrã de apagar a conta pode ficar para o R-25 se não couber num dia. Revisão do Claude de 15/12 (M1, média): se o R-01 f deixar o admin apagar o espaço e a proteção do owner só vier no R-01 k, durante uns dias qualquer admin convidado apaga o espaço com o histórico todo. Opção A proposta: o R-01 f já escreve a `spaces_delete` como «só quem tem `relationship = 'owner'`» (só antecipa a decisão 18) e a aceitação passa a «delete pelo owner passa, pelo admin convidado não apaga nada e o espaço continua lá» (um delete travado pela RLS apaga 0 linhas, não dá erro), com os testes «Só o owner apaga o espaço» e «Admin convidado não apaga o espaço». Pergunta ao Filipe na decisão pendente 23; se ele não responder até lá, o R-01 f segue a opção A, que não contraria nenhuma decisão e evita a janela. A revisão de 16/12 mostrou que a opção A sozinha não chegava (P1, feito antes na 0017). Falta a pendente 27 (P2): o que acontece à posse quando o owner apaga a conta ou sai; teste previsto «Depois de o owner apagar a conta, o espaço continua a ter um owner». Revisão do Claude de 20/12 (lida a 21/12, por confirmar com teste neste item): aplicar primeiro Q1 e W4 (a linha do owner fica sempre `role = 'admin'` e `relationship = 'owner'`; só a passagem de posse as muda), Q2 (o bypass por `auth.uid()` nulo do `guard_owner` não vale dentro de funções SECURITY DEFINER; ver R-56 e a passagem automática da decisão 29), Q3 (o admin convidado a apagar o espaço leva 42501, não 0 linhas; acertar a aceitação ou a política) e Q4 (testes do 0017 em falta, incluindo «O owner não promove outra pessoa a owner»). **Parte 1 feita a 22/12/2026 (ramo `feat/fix-delete-space`, migração 0019):** só o owner apaga o espaço (admin convidado e membro apagam 0 linhas), a cascata já não dispara «pelo menos um admin», a linha do owner fica sempre admin e owner (Q1, W4), o owner não sai sem passar a posse (decisão 29) e os testes do Q4; Q3 confirmado (antes dava 42501). **Parte 2 feita a 22/12/2026 (ramo `feat/fix-delete-account`, migração 0020):** apagar a conta (`delete_my_account` e trigger `on_auth_user_deleted`), decisão 8 (apaga perfil, pontos, membro e `auth.users`; despesas e acertos mantêm saldos a fechar a zero com «Membro removido» no `space_dashboard`), decisão 29 + pendente 30 (`space_members.added_by` preenchido em `accept_invite`; passagem automática ao 1º adicionado pelo owner, seguinte, membro mais antigo ou apaga o espaço se não restar ninguém; quem recebe fica admin), FKs para `auth.users` revistas, e **Q2** fechado (`guard_owner` usa `lumina.owner_handover` só para funções `SECURITY DEFINER` com `current_user` fora de `authenticated`/`anon`).

### 5. R-01 g (N2, N5, N7, M2, M7 com S8, N8, feito)

- [x] **R-01 g** · `feat/fix-task-points-guards` · **Feito a 23/12/2026 (migração 0021, pgTAP `0021_task_points_guards` 34/34, local 374 de 374 em 21 ficheiros, Lumina dev com rollback verde; app esconde o total de pontos quando vem `null` e desliga «Pedir proposta» com uma proposta pendente).** Guardas em falta em tarefas, pontos e Luma (auditorias de 10/12 e 13/12). N2 (confirmado, decidido a 13/12, opção A): um prazo que já passou só o admin o muda; quem tem a tarefa continua a poder renegociar um prazo que ainda não venceu. Vinha do R-01 i, que fica absorvido aqui. Testes: «N2 responsável não empurra um prazo que já passou», «N2 prazo ainda por vencer continua editável», «N2 admin muda um prazo ultrapassado». N7 (decidido a 13/12): uma tarefa criada por um membro comum nasce com 0 pontos, e o admin atribui os pontos depois (R-07); a regra da 0011 que hoje exige 10 pontos muda, e o teste do 0011 que espera 10 é atualizado. Teste: «Tarefa criada por membro comum nasce com 0 pontos». N5 (confirmado): no insert, um membro comum só põe `conceived_by` igual a si ou vazio, e `created_at` é sempre `now()` para quem vem da API. M2: `adjust_points` só para membros do espaço, valor limitado e nota obrigatória (tem de ficar antes do R-18). M7: `luma_propose` com período até 31 dias e sem propostas sobrepostas pendentes ou aprovadas; com o S8 da auditoria semanal de 13/12 (lido, não reverificado), recusar também uma proposta nova enquanto houver outra pendente no espaço, e a app desliga «Propor» nesse caso. N8: os quatro guardas de tarefas passam ao critério da 0012 (SECURITY INVOKER e `current_user`) e o comentário da 0011 é corrigido. B1 da revisão do Claude de 14/12 (baixa, confirmado a 15/12): o admin escreve `executed_by` numa tarefa por fazer e quem a concluir a seguir não fica executor; no `validate_task`, sempre que `status <> 'done'`, limpar `completed_at` e `executed_by` (teste «Tarefa por fazer não tem executor»); juntar também os asserts sugeridos «concluída para cancelada limpa o executor» e «reabrir com o executor fora do espaço passa». Aceitação: pgTAP de cada caso, que falha antes da correção; 0003, 0004, 0006, 0011 e 0012 verdes. Junta três achados da auditoria do Claude de 10/12/2026 revista a 20/12 (todos confirmados com pgTAP contra o topo `dd8c699`): **B1** (decisão do Filipe a 13/12, ver decisão 28): ninguém confirma a própria tarefa sozinho, nem o admin; o `verify_task` deixa de abrir a exceção para admins, e quem confirma tem de poder ver a tarefa (`can_see(space, 'others_tasks')`, ou criou-a, ou é o responsável). Testes: «B1 admin não confirma a sua sozinho», «B1 outro membro dá o consenso e confirma a do admin», «B1 quem não vê a tarefa não a confirma». **B3**: o `space_dashboard` devolve `points_total` mesmo com 2 membros, e total menos os meus pontos dá os pontos do outro sem opt-in no ranking; só devolver com 3 ou mais membros (ou somar só quem fez opt-in), e a app esconde a linha quando vem `null` em vez de mostrar 0 (hoje `_int` transforma `null` em 0). Teste: «B3 sem total com 2 membros». **A3 b**: o `guard_task_insert` só trava membros comuns; um admin ainda cria uma tarefa já com `verified_at`/`verified_by`, que nunca dá pontos nem estorna. Teste: «A3 nem o admin cria tarefa já confirmada». **W3** (decisão 32, 21/12): reabrir uma tarefa confirmada só o admin, e concluir uma tarefa com responsável só o responsável ou o admin; testes na decisão 32.
- [x] **R-01 i** · ~~`feat/fix-overdue-due-date`~~ · Absorvido pelo R-01 g a 14/12/2026. O N2 ficou decidido (opção A, decisão 14) e, pela ordem do Filipe, entra no R-01 g.

### 6. R-01 h (M1 com S10, M3, B8, V1, peso do S6)

- [ ] **R-01 h** · `feat/fix-shopping-expense-origin` · Origens e autores falsos em compras e despesas. M1: `added_by` é sempre quem adiciona e `source_*` não se escreve à mão (fecha também a fuga entre espaços pelo `source_supply_id`). M3: `create_expense` recusa `p_shopping_item` e `p_task` de outro espaço (tem de ficar antes do R-27). B8: `expenses.currency` só aceita `EUR` por agora. V1 (revisão do Claude de 13/12, confirmado a 14/12: duas despesas de 9×10^18 cêntimos partem o `space_dashboard` com «bigint out of range»): teto de 100000000 cêntimos (1 000 000 €) no valor de despesas e acertos (`expenses.amount_cents` e `settlements.amount_cents`), na base de dados e no formulário da app (`parseEurosToCents`), decidido a 13/12 (decisão 17). Testes: despesa e acerto de 100000001 cêntimos recusados com 23514, despesa de 100000000 aceite. S6 (lido, não reverificado): validação do peso do rateio, no `create_expense` e na app, só entre 0,01 e 999999,99 com 2 casas. S10 (lido): item de compras nasce sempre por comprar. Aceitação: pgTAP de cada caso, que falha antes da correção. Junta o **A1 b** da auditoria do Claude de 10/12/2026 revista a 20/12 (confirmado com pgTAP contra `dd8c699`): qualquer membro muda o `space_id` de um item de compras para um espaço seu e tira-o da lista da casa, contornando o `shopping_delete`. Correção: `space_id` imutável em `shopping_items` (trigger BEFORE UPDATE ou privilégios por coluna, que também resolvem o M1). Teste: «A1 item de compras não muda de espaço». **W2** (decisão 31, 21/12): `expenses_delete` só para o admin ou para quem criou e pagou; `settlements_delete` só para o admin; testes na decisão 31. **Em PR por fundir (`feat/fix-shopping-expense-origin`, 24/12/2026): migração `0024_shopping_expense_origin.sql` (M1, S10, A1 b, M3 preservado da 0023, B8, V1, S6 e W2), pgTAP `0024` 29/29 (local 433/433 em 24 ficheiros) e Flutter `parseEurosToCents`/`parseShareWeight` 190/190; ainda fundido em `main` a 24/12/2026 e `0024` ainda não aplicada em dev.**

### 7. R-01 k (S1, S2, S3, S5)

- [ ] **R-01 k** · `feat/wave1-security-core` (em PR empilhado sobre PR #18, migração `0025`, fundido em `main` a 24/12/2026 e por aplicar em dev) · Saída de membros (auditoria semanal do Claude de 13/12/2026). S1 (alta, confirmado a 14/12): um admin removido volta a entrar como admin com um convite que criou antes de sair; correção: quando um admin sai ou é despromovido, os convites pendentes do espaço caducam, e o `accept_invite` exige que quem convidou continue admin. S2 (alta, confirmado a 14/12): depois de um membro sair, o admin não muda o título nem cancela as tarefas abertas dele e ninguém confirma as que ele concluiu («Responsável/executor tem de ser membro do espaço»); correção: o `validate_task` só verifica a pertença quando a coluna muda, o trigger de saída tira o responsável das tarefas abertas e os itens dessa pessoa saem das propostas pendentes da Luma (a parte da Luma não foi reverificada). S5 (média, confirmado a 14/12): um material que volta a faltar depois de comprado não volta à lista de compras (o item fica `bought`). Aceitação: pgTAP de cada caso, que falha antes da correção; 0001, 0003 e 0006 verdes. Tem de vir antes do R-02, R-19, R-20 e R-23. S3 (decidido a 14/12, opção A): a linha de `space_members` com `relationship = 'owner'` só é removida, despromovida ou mudada pelo próprio, e só o owner apaga o espaço (`members_update`, `members_delete`, `ensure_admin_left` e `spaces_delete`). Testes: «Admin não remove o owner», «Admin não despromove o owner», «Owner sai se houver outro admin» e «Só o owner apaga o espaço». Passar a posse fica para depois, na RPC `transfer_ownership` (ver «O resto»). Testes do S1 e do S2 com os nomes da auditoria: «Admin removido não volta com um convite que criou», «Convite de outro admin caduca quando um admin é removido», «Saída de um membro comum não mexe nos convites», «Depois de B sair, a tarefa aberta fica sem responsável», «Admin cancela tarefa antiga de quem saiu», «C confirma tarefa concluída por quem saiu», «Admin reabre tarefa de quem saiu», «luma_approve passa e não cria tarefas para quem saiu»; S5: «Remarcar depois de comprado volta a needed». Tem de vir antes também do R-24.

### 8. R-01 j (M6) com o S11

- [ ] **R-01 j** · `feat/wave1-security-core` (em PR empilhado sobre PR #18, fundido em `main` a 24/12/2026) · M6: com três ou mais membros, o diálogo de acerto não pré-preenche quem nem o valor (`members.length != 2`). Aceitação: teste de ecrã com três membros e saldo de 3000 cêntimos, campo do valor vazio; com dois membros continua a pré-preencher. Junta o S11 da auditoria semanal de 13/12 (baixo, lido): o diálogo de acerto deixa escolher pares que a RLS recusa e a pessoa só vê o erro genérico. Com o C2 (regista quem recebe, ou um admin), para um membro comum o «para» é sempre o próprio, e um admin escolhe os dois lados. Teste de ecrã: membro comum não consegue escolher outro destinatário. Desde a 0015 (15/12), até este item ficar feito, um membro comum que deve e abre o diálogo recebe o erro genérico, porque o diálogo pré-preenche «de» = o próprio. Junta o B3 da revisão do Claude de 15/12 (baixa, confirmado a 16/12: sem os ramos `paid_by` e `settlements` na `belongs_or_belonged`, o 0015 continua 13/13): acrescentar ao 0015 (plan 15) «Ex-membro que só pagou uma despesa conta como movimento» e «Ex-membro que só aparece num acerto conta como movimento» (`lives_ok`).

### 9. R-02, com a coluna «ex-membro»

- [ ] **R-02** · `feat/wave1-security-core` (em PR empilhado sobre PR #18, migração `0026`, fundido em `main` a 24/12/2026 e por aplicar em dev) · Matriz de testes de RLS para as tabelas com escrita direta (`tasks`, `shopping_items`, `task_supplies`, `zones`, `floorplans`, `space_members`, `space_invites`, `expenses`, `settlements`, `task_rules`, `task_rule_members`). Aceitação: para cada uma, pgTAP de não membro, membro e admin em insert, update e delete; qualquer falha encontrada fica corrigida em migração nova ou registada no STATUS. Inclui `profiles`, os DELETE em todas as tabelas e os convites depois de alguém sair, que a auditoria semanal apontou sem teste. Junta uma coluna «ex-membro»: alguém que saiu ou foi removido não lê, não escreve, não volta sem convite novo, e o que deixou para trás continua editável. Sugestão anotada: assert para a parte negativa do N1.

### 10. Fusão no main (feita pelo Filipe)

- [x] **Fusão no main** · sem ramo da rotina · feita a 20/12/2026 (merge commits no `main`, cadeia até `b58ba36` e `infra/github-pro-2026-12-12`) · **Antecipada pela pendente 24 (opção A, 20/12/2026): o Filipe funde já, sem esperar pelo R-02.** Logo a seguir ao R-02, fundir a cadeia de ramos no `main`, incluindo o ramo `infra/github-pro-2026-12-12` e sem o `feat/shopping` (decisão 11, 13/12). O ramo `feat/shopping` foi apagado do GitHub a 14/12/2026, depois de se confirmar que foi substituído pelo `feat/shopping-list`, com cópia de segurança em `/workspace/lumina-work/backups/feat-shopping-5ed3e4b.bundle` (decisão 22). A fusão é feita pelo Filipe. A rotina só deixa este item, não faz merge nem PR, e quando chegar aqui regista-o no STATUS e passa ao seguinte. O último commit do ramo `infra` retirou o `database-tests.yml`, por isso a preocupação com dois CI de base de dados já não se aplica.

### 11. Produção, autenticação, privacidade e termos

- [ ] **R-53** · `docs/production-supabase` · Projeto Supabase de produção, separado do `Lumina dev`, que fica para experiências. **Plano gratuito (decisão 21, 14/12):** o Supabase fica gratuito até a app estar pronta; não há gastos de qualquer tipo até lá, e só depois se reavalia. A decisão 7 de 13/12 (projeto pago) fica substituída por esta. Só documentação e plano: como se aplicam as migrações no projeto novo, cópias de segurança (o plano gratuito não garante cópias) e o que acontece aos dados de teste do `Lumina dev`. **Lugar livre:** o plano gratuito permite 2 projetos ativos; a 14/12/2026 estão ativos o `Lumina dev` e o «Cultura Grátis Lisboa», e o «CGL Ensaio SQL» está em pausa, por isso criar o projeto de produção precisa de um lugar livre. Não criar nenhum projeto nem pôr nenhum em pausa sem o OK do Filipe no chat. Os projetos «Cultura Grátis Lisboa» e «CGL Ensaio SQL» nunca são tocados.
- [ ] **R-54** · `feat/auth-email-confirmation` · Configuração da autenticação com confirmação de email obrigatória antes de entrar (decisão 8 de 13/12, «Entrada na app»): documentar e verificar confirmação obrigatória, mínimo de palavra-passe, limites de pedidos e endereços de redirecionamento. Na app, tratar o estado «conta por confirmar», com reenvio do email e mensagem clara em pt-PT; hoje só existe o deep link de confirmação. Aceitação: testes de ecrã dos estados por confirmar e reenvio; configuração descrita no `docs/RELEASE.md` sem segredos. A configuração no Supabase é feita com o Filipe.
- [ ] **R-55** · `docs/privacy-terms` · Política de privacidade e termos a sério: responsável pelo tratamento, base legal, prazos de conservação, como exercer os direitos e o que acontece aos dados quando se apaga a conta (decisão 8 / ADR-028). Rascunho inicial em `docs/PRIVACIDADE_E_TERMOS_RASCUNHO.md` (PR #16); falta revisão do Filipe e ligação definitiva no ecrã de privacidade.

### 12. R-03, R-47, R-33, R-26

- [x] **R-03** · **Implementado em PR #20 empilhado (`feat/wave2a-core-crud`, fundido em `main` a 24/12/2026; clockProvider, hora exata S13 e 0028 por aplicar em dev)** · `feat/clock-injection` · Relógio injetável. Um `clockProvider` (função que devolve a hora) usado onde a lista de tarefas, o detalhe e o painel decidem «atrasada» ou «a vencer». Aceitação: nenhum teste de ecrã depende da data real; um teste fixa a hora e confirma «Atrasada» e «Até …». Junta o S13 da auditoria semanal de 13/12 (baixo, lido): a lista marca «Atrasada» por dia, o painel e o bónus usam a hora exata; comparar com a hora exata na app, e na Luma usar `(d + time '20:00') at time zone 'Europe/Lisbon'`. Teste: tarefa de hoje às 20h com o relógio às 21h dá «Atrasada».
- [x] **R-47** · `feat/wave3-quality-release-readiness` · feito a 26/12/2026 (PR #41; a CLI do Supabase ficou fixa no PR #31) · CI que compila o web (`flutter build web --release`) e o APK de debug a cada push. Aceitação: job novo no workflow verde; sem publicar artefactos nem deploy. Junta o S19 da auditoria semanal de 13/12 (baixo): o `ci.yml` usa `supabase/setup-cli` com `version: latest`; fixar a versão e atualizá-la à mão.
- [x] **R-33** · **Implementado em PR #20 empilhado (`feat/wave2a-core-crud`, fundido em `main` a 24/12/2026; erros globais, mapa pt-PT, M4, S12, S15 e S16)** · `feat/error-handling` · Erros não tratados e erros de rede. `FlutterError.onError` e `runZonedGuarded` mostram um ecrã de erro amigável com «Tentar outra vez»; um mapa de erros (rede, RLS, RPC) para mensagens em pt-PT, sem texto técnico. Sem serviços externos de relatório. Aceitação: teste que força uma exceção num ecrã; nenhum ecrã mostra `toString()` de uma exceção. Junta o M4: os updates de tarefas, compras e visibilidade de membros pedem `.select('id')` e tratam zero linhas como erro. Junta achados baixos da app da auditoria semanal de 13/12 (lidos): S12, duas mudanças rápidas pisam-se no detalhe da tarefa e nos membros (mandar só a coluna que mudou e bloquear enquanto grava); S15, espaço de outra conta depois de uma sessão expirada (`restore` em `providers.dart` põe `state = null` quando não há espaço gravado); S16, regra da Luma gravada em dois passos (gravar tudo numa transação, ou passar a modo editar depois de criada).
- [ ] **R-26** · `feat/password-reset` · Recuperar a palavra-passe. Aceitação: «Esqueci-me» pede o email e chama `resetPasswordForEmail`; o link volta pela mesma ligação `login-callback` que já está nos redirects; ecrã para definir a palavra-passe nova; erros em pt-PT; testes com o repositório falso. (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)

### 13. R-04 a R-12, depois R-19, R-20, R-23 e R-24

- [x] **R-04** · **Implementado em PR #20 empilhado (`feat/wave2a-core-crud`, fundido em `main` a 24/12/2026; cancelar, reabrir cancelada e M5 canEditTask)** · `feat/task-cancel` · Cancelar uma tarefa e reabrir uma cancelada, por quem a pode editar. Aceitação: botão no detalhe com confirmação, a tarefa passa para a secção Canceladas, sem pontos; reabrir devolve a `todo`; testes de ecrã e de repositório. Junta o M5: `canEditTask(task, userId, isAdmin)` ao lado do `canReopenTask`, e o detalhe só mostra edição a quem pode.
- [x] **R-05** · **Implementado em PR #20 empilhado (`feat/wave2a-core-crud`, fundido em `main` a 24/12/2026; começar todo -> in_progress e voltar atrás)** · `feat/task-start` · Começar uma tarefa (`todo` para `in_progress`) e voltar atrás. Aceitação: ação no detalhe, a lista mantém `in_progress` em «Por fazer» com marca visível; concluir a partir de `in_progress` funciona.
- [x] **R-06** · **Implementado em PR #20 empilhado (`feat/wave2a-core-crud`, fundido em `main` a 24/12/2026; responsável pelo admin na criação e detalhe)** · `feat/task-assignee` · Responsável da tarefa. O admin escolhe ou limpa o responsável ao criar e no detalhe; o membro comum só vê. Aceitação: a lista mostra o nome; um membro comum não vê o seletor; teste com o erro da RPC/RLS traduzido.
- [x] **R-07** · **Implementado em PR #20 empilhado (`feat/wave2a-core-crud`, fundido em `main` a 24/12/2026; pontos 0..100 pelo admin na criação e detalhe)** · `feat/task-points` · Pontos da tarefa definidos pelo admin (0 a 100) ao criar e no detalhe. Aceitação: campo só para admin, validado antes da rede; membro comum não o vê; a confirmação continua a usar os pontos da tarefa.
- [x] **R-08** · **Implementado em PR #20 empilhado (`feat/wave2a-core-crud`, fundido em `main` a 24/12/2026; CPE no detalhe com nomes, Luma e fallback)** · `feat/task-cpe` · O detalhe da tarefa mostra o CPE: quem concebeu, quem planeou e quem executou. Aceitação: nomes dos membros (ou «Luma» quando veio de uma regra), sem pedir dados que a RLS esconda; testes.
- [x] **R-09** · **Implementado em PR #20 empilhado (`feat/wave2a-core-crud`, fundido em `main` a 24/12/2026; apagar tarefa por admin ou criador)** · `feat/task-delete` · Apagar tarefa (admin ou quem a criou), com confirmação. **Alterado a 25/12/2026 (Filipe, GA-04): depois de confirmada, só o admin edita ou apaga a tarefa (`0033`).** Aceitação: some da lista e dos materiais; erro tratado; teste.
- [x] **R-10** · **Implementado em PR #20 empilhado (`feat/wave2a-core-crud`, fundido em `main` a 24/12/2026; editar quantidade 1..999, cancelar, apagar e subtítulo decisão 22)** · `feat/shopping-edit` · Compras: editar quantidade, cancelar e apagar (admin ou quem adicionou). Aceitação: quantidade entre 1 e 999 validada; cancelado vai para Canceladas; apagar com confirmação; testes. Nota da decisão 22: o ramo apagado `feat/shopping` mostrava a quantidade e a unidade como subtítulo do item (`shoppingQuantityLabel`); a cadeia guarda `quantity` e `unit` mas não as mostra. Se fizer sentido, mostrar aqui a quantidade e a unidade quando não são 1 sem unidade.
- [x] **R-11** · **Implementado em PR #20 empilhado (`feat/wave2a-core-crud`, fundido em `main` a 24/12/2026; apagar despesa e acerto conforme W2 / decisão 31 da 0024)** · `feat/expense-delete` · Apagar uma despesa (admin ou quem a criou) e um acerto (admin ou quem o criou). Aceitação: confirmação, saldo (`my_balance`) atualiza-se a seguir, testes.
- [x] **R-12** · **Implementado em PR #20 empilhado (`feat/wave2a-core-crud`, fundido em `main` a 24/12/2026; coberto pelo LuminaScaffold do PR #16, i18n navHome e teste 360 dp)** · `feat/nav-menu` · Navegação principal. O painel tem hoje nove ícones na barra, demasiados num telemóvel. Passa a ter uma gaveta (ou menu) com todas as secções e, na barra, no máximo três ações. Aceitação: todas as rotas continuam acessíveis a partir do painel; testes de ecrã e do router; sem overflow a 360 dp de largura.
- [ ] **R-19** · `feat/leave-space` · Sair de um espaço. Aceitação: confirmação; se for o último admin, mensagem clara em pt-PT (o trigger recusa); o espaço atual é limpo e a app volta à escolha de espaços. Pelo S4 (opção A, 14/12), avisa quem sai com saldo diferente de zero. Vem depois do R-01 k. (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)
- [ ] **R-20** · `feat/member-manage` · O admin remove um membro e promove ou despromove (`members_update`, `members_delete`). Aceitação: confirmação; o último admin não se despromove nem se remove (erro tratado); a lista atualiza-se. Respeita a proteção do owner do R-01 k (S3): um admin não remove nem despromove o owner. (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)
- [ ] **R-23** · `feat/invite-revoke` · Revogar um convite pendente e escolher o papel ao criá-lo. Aceitação: o convite revogado deixa de aparecer e de funcionar (teste do repositório); papel mostrado na lista. Junta o S14 da auditoria semanal de 13/12 (baixo, lido): o ecrã do convite abre com `go()` e fica sem saída depois de «convite inválido»; acrescentar o botão «Ir para Espaços», com teste do router. (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)
- [ ] **R-24** · `feat/space-manage` · Renomear o espaço e apagá-lo (só o owner, pela decisão S3 de 14/12). Aceitação: nome 1 a 80 validado; apagar exige escrever o nome do espaço; depois de apagar, a app limpa o espaço atual. (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)

### 14. O resto

Segue a ordem anterior. Pela ADR-030 (23/12/2026), R-30, R-31 e R-36 passaram para logo após a 1.0 funcional e segura (alvo sugerido: fim de janeiro de 2027). Pela ADR-036, não há Realtime nem push na 1.0.

- [ ] **R-01 l** · `feat/wave1-security-core` (em PR empilhado sobre PR #18, fundido em `main` a 24/12/2026) · S7 da auditoria semanal de 13/12 (média, lido no código, não reverificado): colar a ligação inteira do convite em «Tenho um convite» dá «Convite inválido ou expirado». Correção: normalizar o texto colado com o `inviteRouteFromUri` que já existe e ficar só com o código. Aceitação: teste de unidade (ligação completa dá o código) e teste de ecrã (o repositório falso recebe só o código).
- [ ] **R-13** · `feat/visual-guide` · Guia da direção visual (`docs/VISUAL.md`), a partir da secção «Direção visual» deste roteiro. Aceitação: referências em palavras (nada de capturas nem assets de terceiros), regras de «inspirado, nunca copiado» (sem nomes, logótipos, assets ou marca do jogo), lista de verificação de contraste e de movimento reduzido, e a descrição dos tokens previstos. Só documentação.
- [ ] **R-14** · `feat/visual-tokens` · Tema e tokens visuais. Uma `ThemeExtension` (`LuminaTokens`) com paleta lúdica e colorida (cor por tipo de divisão, cores de estado bom, atenção e urgente), superfícies, raios, sombras, espaçamento e tipografia, em claro e escuro; `#00BFA6` fica como cor de partida (decisão pendente). Aceitação: o tema usa os tokens; teste de contraste (WCAG AA, 4,5:1 no texto) para todos os pares texto sobre fundo dos tokens; nenhuma cor nova hard-coded nos ecrãs já tocados.
- [ ] **R-15** · `feat/visual-components` · Componentes base: barra de necessidade (`NeedBar`, com cor, ícone e texto, nunca só cor), chip de estado, cartão de divisão e marcador de seleção. Aceitação: widget tests com `Semantics` (valor lido em voz alta, por exemplo «Cozinha: 70% em dia»); alvos de toque de 48 dp; ecrã de catálogo só em debug ou em teste de golden desligado do CI.
- [ ] **R-16** · `feat/ranking-optin` · Escolher aparecer no ranking (`set_my_ranking`, desligado por defeito). Aceitação: interruptor no ecrã de membros para o próprio; o painel do espaço só mostra quem aceitou; texto a explicar quem vê. (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)
- [ ] **R-17** · `feat/points-history` · «Os meus pontos»: histórico dos eventos de pontos do próprio, com a razão (tarefa feita, bónus, estorno, ajuste). Aceitação: lista paginada ou limitada, estado vazio, total igual ao do painel. (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)
- [ ] **R-18** · `feat/points-adjust` · O admin ajusta pontos a um membro com uma nota (`adjust_points`). Aceitação: só admin vê a ação; nota obrigatória; o histórico mostra o ajuste. (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)
- [ ] **R-21** · `feat/floorplan-topdown` · Planta em vista de cima, lúdica: divisões coloridas pelos tokens, cantos arredondados, nome visível e objetos decorativos por tipo de divisão (cama, fogão, sofá, bancada, etc.) desenhados no código (`CustomPainter`), originais, sem imagens externas. Aceitação: usa a grelha e as zonas atuais (sem migração); tocar numa divisão continua a abrir o que abre hoje; teste de widget por tipo de divisão; sem overflow a 360 dp. Junta achados baixos da planta da auditoria semanal de 13/12 (lidos): S17, aplicar um modelo tira a zona a todas as tarefas e regras (aviso explícito, confirmação quando já há planta e recarregar essas listas); S18, toques duplos em «Começar em branco», «Adicionar divisão» e modelos (flag de ocupado; teste: dois toques, uma chamada); S20 (cosmético), editar zona mostra a chave «zone.kitchen» em vez de «Cozinha» (mostrar o `zoneLabel` e guardar a chave se o campo não mudar).
- [ ] **R-21 b** · `feat/personalizacao-espacos` · Personalização dos espaços, primeiro incremento, incluída na 1.0 pela ADR-054 (27/12/2026). Substitui, só neste âmbito, a indicação do R-21 de que os objetos não precisam de migração. Um admin muda o chão e a cor das paredes de uma divisão e coloca, move, roda e retira objetos de um catálogo de 38, com prévia, desfazer, refazer e guardar. Fora deste incremento: avatares, animais, animação, planta isométrica (R-30) e geometria das divisões. Aceitação: divisão sem decoração igual à atual; membro vê e não edita; limites de 20 objetos por divisão e 200 por espaço; tudo com 48 dp e por botões; disposição certa a 360 dp e a 1280 px. (implementado no ramo, em PR, com a `0039` por aplicar)
- [ ] **R-21 c** · `claude/sharp-noether-x1sk5t` · Mudança de cor por partes (ADR-062) e plantas vivas (ADR-063), a 27/12/2026. O catálogo passa de 38 para 52 objetos, com 16 plantas. Aceitação: só muda a parte escolhida, com luz e sombra; a folhagem não muda de cor; murcha ou verde e tamanho por escrito, não só por cor; qualquer membro rega e poda; tudo com 48 dp. Falta: imagens ilustradas e máscaras ([IMAGENS_GEMINI.md](IMAGENS_GEMINI.md)) e ligar os avatares depois do PR #60. (implementado no ramo, em PR, com a `0040` por aplicar)
- [ ] **R-21 d** · `claude/trusting-keller-pznpcy` · Tema Azul Lumina e escolha do tema de cor (ADR-064), a 28/12/2026. Aceitação: Azul Lumina de origem, Verde-água com os valores de sempre, os dois em claro e escuro; escolha na Conta, guardada no aparelho; entrada sempre em Azul Lumina; WCAG 2.2 AA nos dois temas; um tema novo junta-se sem mexer nos ecrãs. Falta: aprovar os tons propostos e trocar logótipo, ícone, arranque e favicon quando houver ficheiros. (implementado no ramo, em PR)
- [ ] **R-22** · `feat/room-needs` · Indicadores de «necessidades» por divisão, só com dados que já existem (tarefas por zona: abertas, a vencer, atrasadas; compras ligadas). Aceitação: fórmula escrita no `docs/VISUAL.md` (por exemplo «em dia» = tarefas não atrasadas a dividir pelas abertas, 100% sem tarefas); cada divisão mostra uma `NeedBar` com cor, ícone e texto; nada compara pessoas; testes unitários da fórmula e do ecrã.
- [ ] **R-25** · `feat/account-screen` · Ecrã «A minha conta»: email, nome editável (`profiles_update`) e terminar sessão. Aceitação: nome 1 a 60 validado; o nome novo aparece nas listas depois de recarregar; terminar sessão limpa o espaço atual. Junta o S9 da auditoria semanal de 13/12 (baixo): `profiles.display_name` sem limites; check `char_length(btrim(display_name)) between 1 and 60`, com pgTAP `throws_ok` 23514 para vazio e para 61 caracteres. É também aqui que fica o ecrã de apagar a conta, se não couber no R-01 f. (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)
- [ ] **R-27** · `feat/expense-from-item` · Criar uma despesa a partir de um item de compras ou de uma tarefa (a RPC já aceita `p_shopping_item` e `p_task`). Aceitação: atalho no item comprado; o título vem preenchido; a despesa fica ligada à origem. (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)
- [ ] **R-28** · `feat/dashboard-links` · As estatísticas do painel pessoal (abertas, a vencer, atrasadas, compras) abrem a lista já filtrada. Aceitação: filtro visível na lista, com botão para o limpar; testes. (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)
- [ ] **R-29** · `feat/luma-rule-delete` · Apagar uma regra da Luma e ver o que a próxima proposta vai gerar. Aceitação: apagar com confirmação; as tarefas já criadas ficam (`rule_id` passa a nulo); estado vazio das regras explica os três passos (regra, pedir, aprovar). (implementado em `feat/wave2b-members-account-flows`, PR #21, fundido em `main` a 24/12/2026)
- [ ] **R-30** · `feat/floorplan-isometric` · Vista isométrica da mesma planta, com alternância vista de cima e isométrica. Aceitação: projeção calculada por matriz sobre a grelha, sem mudar os dados; o toque numa divisão acerta na divisão certa na projeção (teste de hit test); a escolha da vista guarda-se em `shared_preferences`; objetos e barras acompanham a projeção.
- [ ] **R-31** · `feat/selection-marker` · Marcador por cima do elemento selecionado (um losango ou seta suave, desenhado no código) na planta e nas listas. Aceitação: aparece por cima da divisão ou do item selecionado; respeita «reduzir animações» (`MediaQuery.disableAnimations`); a seleção também é anunciada por `Semantics(selected: true)`; testes.
- [ ] **R-32** · `feat/space-needs` · Necessidades do espaço no painel: três barras agregadas (tarefas em dia, compras em falta, convites ou membros por tratar). Contas e saldos ficam de fora até a decisão sobre a visibilidade do saldo. Aceitação: mesmas regras de acessibilidade das barras de divisão; estado vazio simpático; testes.
- [ ] **R-34** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · Estados de carregamento, vazio e erro de tarefas, compras e despesas revistos. Aceitação: cada um tem texto útil e, quando faz sentido, a ação para começar (criar a primeira); testes dos três estados por ecrã.
- [ ] **R-35** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · O mesmo para membros, planta, Luma, painéis e convites. Aceitação: igual ao anterior.
- [ ] **R-36** · `feat/luma-persona` · Apresentação da Luma com tom simpático. Avatar original desenhado no código, balão de fala nas propostas, no estado vazio e nas confirmações, textos curtos e calorosos em pt-PT no ARB. Aceitação: sem assets de terceiros; o texto das propostas continua claro sobre o que vai acontecer antes de aprovar; testes de ecrã.
- [ ] **R-37** · `feat/visual-apply-core` · Aplicar a linguagem visual a painel, tarefas, compras e despesas (cartões, cores de estado, barras, estados vazios ilustrados com a mesma linguagem). Aceitação: só tokens e componentes do guia; testes existentes verdes; contraste e `textScaler` a 1.5 sem overflow nesses ecrãs.
- [ ] **R-38** · `feat/visual-apply-more` · O mesmo para membros, convites, Luma, privacidade, conta e autenticação. Aceitação: igual ao anterior; ficam registadas no STATUS as diferenças que sobram para o Filipe rever.
- [ ] **R-39** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · i18n completo. Aceitação: um teste varre `lib/` e falha se houver texto visível fora do ARB; datas, números e plurais em pt-PT (`initializeDateFormatting`); sem pt-BR nem inglês.
- [ ] **R-40** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · Acessibilidade: etiquetas e alvos de toque. Aceitação: todos os `IconButton` com tooltip, imagens e ícones com semântica; `androidTapTargetGuideline` e `labeledTapTargetGuideline` verificados nos ecrãs principais.
- [ ] **R-41** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · Acessibilidade: tamanho do texto e contraste. Aceitação: os ecrãs principais sem overflow com `textScaler` a 1.5 e a 360 dp; `textContrastGuideline` nos temas claro e escuro.
- [ ] **R-42** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · Acessibilidade da planta lúdica. Aceitação: alternativa em lista com as mesmas divisões, estados e ações (também para leitores de ecrã); cada divisão tem `Semantics` com nome e necessidade; contraste dos objetos e das barras verificado nos dois temas; teste com `textScaler` a 1.5.
- [ ] **R-43** · `feat/app-icon` · Ícone e splash com placeholder, na cor `#00BFA6` (a cor continua por decidir). Android (ícone adaptativo e splash) e Web (favicon e ícones do manifest). PNG gerado por script no repo, só com ferramentas grátis. Aceitação: o APK de debug mostra o ícone e a splash; `web/manifest.json` aponta para ícones que existem.
- [ ] **R-44** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · Desempenho das listas. Aceitação: listas com `ListView.builder`; consultas com ordem e `limit` no servidor (por exemplo 200) e «Carregar mais»; teste do repositório a confirmar o limite; sem reconstruções desnecessárias nos ecrãs do painel.
- [ ] **R-45** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · Tamanho do APK. Aceitação: R8 e `shrinkResources` no release; medição com `flutter build apk --analyze-size`; o tamanho fica anotado no STATUS e o APK arm64 não cresce mais de 5% em relação ao atual (20,7 MB).
- [ ] **R-46** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · Web: estratégia de URL. Aceitação: URLs sem `#` (`usePathUrlStrategy`), `base href` configurável no build, ficheiro de fallback para páginas únicas (`404.html` e `_redirects`) para qualquer alojamento grátis; teste de que `/invite/<código>` e `/auth` resolvem; sem deploy.
- [ ] **R-48** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · Convites por link http. Aceitação: `--dart-define=WEB_BASE_URL` opcional; o ecrã do convite copia também `https://<base>/invite/<código>`; sem a variável, comporta-se como hoje; a rota web `/invite/:token` já existente é coberta por teste. App Links no Android (`assetlinks.json`) ficam à espera do domínio (ver decisões).
- [ ] **R-49** · `feat/wave1-security-core` (em PR empilhado sobre PR #18, migração `0027`, fundido em `main` a 24/12/2026 e por aplicar em dev) · Exportar os meus dados (migração `export_my_data`, só do próprio utilizador, em JSON). Aceitação: RPC SECURITY DEFINER com `search_path` fixo e `EXECUTE` só para `authenticated`; pgTAP (não vê dados de outros); botão em «Os teus dados» que copia ou guarda o JSON; o texto de privacidade passa a dizer o que já existe e o que falta.
- [ ] **R-50** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · `docs/RELEASE.md` e README. Como compilar o APK e o web, como se escolhe a versão (`pubspec.yaml`), como entram as chaves (`--dart-define`), assinatura de debug versus keystore (por decidir), e o que está fora (lojas, deploy). Aceitação: um leitor novo compila o APK só com o documento; sem segredos no texto.
- [ ] **R-51** · `feat/wave3-quality-release-readiness` (em PR #22 empilhado sobre PR #21, fundido em `main` a 24/12/2026) · Checklist manual de teste por ecrã (`docs/QA.md`) e teste de fumo que abre todas as rotas com sessão falsa sem exceções. Aceitação: o teste cobre as rotas de `AppRoutes`; a checklist cobre RF-01 a RF-32.
- [ ] **R-52** · `feat/final-verification` · Verificação final da versão 1.0. Só quando todos os itens acima estiverem feitos ou bloqueados por uma decisão. Aceitação: tabela no STATUS que liga cada RF e US ao código e ao teste; versão `1.0.0+N` no `pubspec.yaml`; APK arm64 compilado e anotado (tamanho, SHA-256); lista do que ficou fora e porquê.
- [ ] **R-56** · `feat/transfer-ownership` (em PR #23 empilhado sobre PR #22, migração `0030`, fundido em `main` a 24/12/2026 e por aplicar em dev) · Passar a posse do espaço a outra pessoa, numa RPC `transfer_ownership` (decisão S3, 14/12: fica para mais tarde). Entra antes do R-20 e do R-24 se o Filipe quiser, mas por agora fica aqui, para o fim. Aceitação: só o owner atual passa a posse a um membro do espaço; a linha do owner antigo deixa de ter `relationship = 'owner'`; pgTAP. Implementado a 24/12/2026: RPC `transfer_ownership(p_space, p_new_owner)` só para o owner atual, novo owner fica `owner` e `admin`, antigo owner fica `other` e continua `admin`; ação «Passar posse» em Membros com confirmação; pgTAP `0030` com 36 asserções.

## Decisões registadas (confirmadas pelo Filipe no chat a 14/12/2026)

Fontes lidas: «[CLAUDE] Lumina_DECISOES_Filipe_2026-12-13_v2.md» (Caixa de Troca, 8 decisões), «[CLAUDE] Lumina_DECISOES_Filipe_2026-12-14» («00 · Governação e Decisões», 2 decisões), «[CLAUDE] Lumina auditoria 2026-12-13 (semanal)» («06 · Relatórios e Estado», achados S1 a S21) e a lista do Filipe no chat de 14/12/2026, que prevalece quando há diferença.

- **14. Prazo e bónus (N2): decidida, opção A.** Um prazo que já passou só o admin o muda. Entra no R-01 g; o R-01 i fica absorvido.
- **15. Pontos de tarefas criadas por membros (N7): decidida.** Nascem com 0 pontos; o admin atribui-os depois (R-07). Entra no R-01 g.
- **16. Acertos (C2): decidida, opção A.** Regista o acerto só quem recebe o dinheiro, ou um admin. Item C2. Reconfirmada pelo Filipe a 20/12/2026 no chat do projeto (substitui a escolha de 13/12 por um acerto pendente com confirmação).
- **8. Apagar a conta: decidida (13/12).** Apaga o pessoal e deixa as despesas e os acertos com «membro removido». Vai junto com o R-01 f.
- **17. Teto nos valores (V1): decidida (13/12).** 100000000 cêntimos (1 000 000 €) em despesas e acertos, na base de dados e no formulário. Entra no R-01 h.
- **11. Fundir a cadeia no main: decidida (13/12).** Logo a seguir ao R-02, com o ramo `infra/github-pro-2026-12-12` e sem o `feat/shopping`. A fusão é feita pelo Filipe.
- **18. Dono do espaço (S3): decidida, opção A (14/12).** A linha com `relationship = 'owner'` só é removida, despromovida ou mudada pelo próprio. Só o owner apaga o espaço. Passar a posse fica para depois (`transfer_ownership`, R-56). Entra no R-01 k.
- **19. Dívidas de quem sai (S4): decidida, opção A (14/12).** Na regra do C2, o outro lado pode ser membro atual ou alguém que já teve movimentos no espaço (linha em `expenses`, `expense_shares` ou `settlements`). O R-19 avisa quem sai com saldo diferente de zero.
- **Entrada na app (decisão 8 da v2 de 13/12).** Confirmação de email obrigatória antes de entrar, e estado «conta por confirmar» na app. Item R-54.
- **Projeto Supabase de produção (decisão 7 da v2 de 13/12).** Item R-53. A decisão 21 (14/12) substitui a 7: plano gratuito até a app estar pronta.
- **Política de privacidade e termos.** Item R-55.
- **21. Orçamento do projeto de produção: decidida (14/12/2026, 22:49).** O Supabase fica gratuito até a app estar pronta. Até lá não há gastos de qualquer tipo; só depois de a app estar pronta é que esta decisão se reavalia. A regra fixa «orçamento zero» mantém-se. A decisão 7 de 13/12 (projeto Supabase pago) fica substituída. O projeto de produção (R-53) usa o plano gratuito. O plano gratuito permite 2 projetos ativos; a 14/12/2026 estão ativos o `Lumina dev` e o «Cultura Grátis Lisboa», e o «CGL Ensaio SQL» está em pausa, por isso criar o projeto de produção precisa de um lugar livre. Não se cria nenhum projeto nem se põe nenhum em pausa sem o OK do Filipe no chat.
- **22. Ramo `feat/shopping`: decidida (14/12/2026, 22:49).** O Filipe disse: se o ramo foi substituído por um parecido que envolva compras, pode ser apagado. Verificação: é uma versão anterior da lista de compras, com 2 commits próprios (`46a3ef1` e `5ed3e4b`, 29/11/2026) a partir de `0b9affe`, irmã do `feat/shopping-list` (`a6fa483`), que está na cadeia. Não mexe em migrações nem em SQL. O `git cherry` marca os 2 commits como diferentes, porque a implementação é outra, mas o conteúdo é a mesma funcionalidade: criar pelo nome e marcar comprado. A cadeia tem tudo o que ele faz, e mais (ligação à tarefa de origem, painéis atualizados depois de criar ou comprar, mais testes). A única diferença é mostrar a quantidade e a unidade como subtítulo do item (`shoppingQuantityLabel`), que a cadeia guarda mas não mostra; ficou anotada no R-10. Conclusão: substituído. Cópia de segurança em `/workspace/lumina-work/backups/feat-shopping-5ed3e4b.bundle` (ponta `5ed3e4b99afc0b25bddea0c70238e0b2ad25d0f0`), e o ramo foi apagado do GitHub a 14/12/2026.
- **20. Documento v3 de 13/12.** O Filipe apontou no chat a v2 de 13/12 e as decisões de 14/12, por isso a v3 não é usada como fonte. O que a v3 traz e não foi confirmado só vale com o OK do Filipe no chat; as questões 21 e 22 foram decididas por ele a 14/12 (ver abaixo).

- **28. Confirmar a própria tarefa (B1 da auditoria do Claude de 10/12): decidida pelo Filipe no chat do projeto a 13/12/2026.** «O admin pode confirmar as próprias tarefas com consenso de outro utilizador, independentemente do perfil.» Ou seja: ninguém confirma sozinho uma tarefa que fez; é sempre outra pessoa (admin ou não) que confirma. Registada a 20/12/2026 no ramo `feat/roadmap-auditoria-20-12`. Entra no R-01 g.

- **29. Posse do espaço quando o owner sai ou apaga a conta (P2): decidida pelo Filipe no chat do projeto a 20/12/2026.** Nas palavras dele: «O owner só sai depois de passar a ownership, se apagar a conta, passa para a primeira pessoa a ter sido adicionada pelo owner, se já não tiver, para a segunda, and so on.» Regras que daqui saem:
  1. **Sair:** o owner não sai do espaço enquanto não passar a posse (`transfer_ownership`, R-56). O R-56 tem de vir antes do R-19 e entra com o R-01 f.
  2. **Apagar a conta:** a posse passa sozinha para o membro atual que o owner adicionou primeiro; se esse já não estiver no espaço, para o segundo, e assim por diante. Numa função própria, que o `guard_owner` deixe passar. Quem recebe a posse fica também admin.
  3. **O que falta guardar na BD:** hoje não se sabe quem adicionou cada membro (`accept_invite` não regista quem aceitou cada convite, e `space_members` não tem `invited_by`). É preciso guardar, por exemplo `space_members.added_by` preenchido pelo `accept_invite` com o `invited_by` do convite. Para membros antigos sem esse dado, conta a ordem de entrada (`joined_at`).
  4. **Casos que a regra não cobre (decidido pelo Filipe a 20/12/2026, pendente 30):** se não restar ninguém adicionado pelo owner, a posse passa para o membro mais antigo (`joined_at`); se não restar ninguém no espaço, o espaço é apagado com a conta.
  Testes: «Owner não sai sem passar a posse», «Conta do owner apagada passa a posse ao primeiro que ele adicionou», «Se esse já saiu, passa ao segundo», «Sem ninguém adicionado pelo owner, passa ao membro mais antigo», «Sem mais ninguém, o espaço é apagado», «Quem recebe a posse fica admin».

- **31. Apagar despesas e acertos (W2 da auditoria do Claude de 20/12): decidida pelo Filipe no chat do projeto a 21/12/2026, opção A.** Nas palavras dele: «só o admin, ou quem criou a despesa e também a pagou». Uma despesa só a apaga o admin, ou quem a criou (`created_by`) se também for o pagador (`paid_by`); um acerto só o apaga o admin. Entra no R-01 h. Testes: «W2 quem criou e pagou apaga a despesa», «W2 quem criou mas não pagou não apaga», «W2 o pagador que não criou não apaga», «W2 admin apaga qualquer despesa», «W2 só o admin apaga um acerto».

- **32. Reabrir tarefas confirmadas (W3 da auditoria do Claude de 20/12): decidida pelo Filipe no chat do projeto a 21/12/2026, opção A.** Nas palavras dele: «Só o admin». Reabrir uma tarefa já confirmada só o admin; concluir uma tarefa com responsável só o responsável ou o admin. Entra no R-01 g. Testes: «W3 quem fez não reabre a tarefa confirmada», «W3 admin reabre a tarefa confirmada», «W3 membro que não é o responsável não conclui a tarefa».

- **33. Decisão 29 contra ADR-015: decidida pelo Filipe no chat do projeto a 21/12/2026.** «Sim, mantém a de ontem, corrige o ADR.» Vale a decisão 29. O ADR-015 do «[GROK] Lumina · Registo de decisões» foi corrigido a 21/12/2026 para dizer o mesmo que a decisão 29 (com o ponto 4) e regista a opção B como substituída.

## Decisões de 23/12/2026 (resumo; detalhe no registo de decisões do Drive)

- **Objetivo:** 1.0 funcional e segura primeiro, meta sugerida fim de janeiro de 2027 (ADR-030).
- **Distribuição:** domínio `lumina.indole.pt` e APK Android direto (ADR-025 e ADR-026); 2.ª conta gratuita do Supabase para produção (ADR-024).
- **Fora da 1.0:** `/onboarding` e `/admin-panel` (ADR-032 e ADR-033); Push e Realtime (ADR-036).
- **R-43** autorizado (ADR-034). Design visual a cargo de Produto e Experiência (ChatGPT) (ADR-035). Rotina diária pausada (ADR-037).
- **Merges:** Qualquer merge ou push para o `main`, deploy, fecho de PRs ou eliminação de ramos só acontece com autorização explícita do Filipe. Nenhum agente nem a rotina faz merge automático.
- **Ideia 1 (a Luma sugere o próximo responsável, ADR-042):** aprovada para a **Fase 2**, com condições de equidade: janela de 30 dias; considera conceção, planeamento, execução, esforço, disponibilidade, responsabilidades e preferências; conta o trabalho invisível (CPE); explicável e não punitiva; precisa de aprovação do admin; a metodologia é validada por Produto e Experiência e pelo Filipe antes de se implementar.
- **Ideias 2 e 3:** em espera. **Ideia 4:** princípio aprovado, sem código na 1.0. **Ideia 5:** em curso (ADR-043 a ADR-046).
- **Estado do código:** `0001` a `0021` no `main`; `0022` (G1 a G3) no PR #13 e `0023` (endurecimento `SECURITY DEFINER`) no PR #14, ambos por fundir. Ver [STATUS.md](STATUS.md).

## Decisões pendentes (não entram na fila até o Filipe decidir)

1. **Visibilidade do saldo.** Quem vê os saldos dos outros no painel do espaço: todos, só quem tem `can_see_expenses`, ou só admins. Hoje os admins veem sempre e cada pessoa vê o seu (`my_balance`). Também o indicador de equilíbrio (ideia 2) depende disto.
2. **Onboarding.** O `/onboarding` continua a ser «Em construção». Falta saber o que mostrar (passos, texto), a quem e quando (só no primeiro arranque?).
3. **Painel web de administração.** O `/admin-panel` é um placeholder (RNF-11). Decidir se há um mínimo útil (que ações) ou se fica fora da versão final.
4. **Cor `#00BFA6`: ultrapassada.** O tema segue a paleta de `LuminaTokens`, em que `#00BFA6` é o turquesa e `#00796B` o verde profundo. O manifest web usa `#00796B` (tema) e `#F7F5EF` (fundo).
5. **Keystore.** Decidido a 26/12/2026: a chave definitiva fica no ambiente `android-release` do GitHub, com cópia do Filipe (`docs/RELEASE.md`). Texto anterior: os APK de teste são assinados com a chave de debug, que serve para instalar mas não para publicar nem para atualizações seguras. Decidir quando gerar um keystore próprio e onde o guardar (fora do repo, nunca no Drive).
6. **Alojamento da web e domínio.** Onde publicar o web de graça (por exemplo GitHub Pages, Cloudflare Pages ou Vercel) e se usa um subdomínio de culturagratis.com. Sem isto não há links http de convite verificados nem App Links. Deploys continuam proibidos até ele decidir.
7. **Loja Android.** A Google Play cobra uma taxa única de registo, o que contraria o orçamento zero. Decidir entre Play, distribuição direta do APK ou só web. iOS fica de fora.
8. ~~**Apagar a conta e retenção.**~~ Decidida a 13/12: apaga o pessoal e deixa as despesas e os acertos com «membro removido» (ver «Decisões registadas»). O prazo de retenção do texto de privacidade fica para o R-55.
9. **Ideias da caixa de 18/11.** As ideias 1 (quem contribuiu menos), 2 (esforço e equilíbrio), 3 (API pública) e 4 (assinatura por espaço) continuam em «Proposta». Só avançam com o OK dele e as respostas às perguntas em aberto do doc de 18/11.
10. **Data-alvo.** O alvo de 30/11 (ADR-006) já passou. Rever a data da versão final.
11. ~~**Fundir a cadeia na `main`.**~~ Decidida a 13/12: logo a seguir ao R-02, pelo Filipe (ver «Decisões registadas» e o item «Fusão no main»).
12. **Direção visual.** Rever as capturas da base visual (tokens, planta de cima e isométrica, barras, Luma) antes de se aplicar o estilo a todos os ecrãs (`visual-apply-core` e `visual-apply-more`), e confirmar que a paleta e o tom da Luma estão certos.
13. **Notificações e tempo real.** Fora de âmbito na Fase 1 (requisitos, secção 6). Confirmar que a versão final não os inclui.

23. ~~**M1, apagar o espaço no R-01 f.**~~ Decidida pelo Filipe a 20/12/2026: opção A, a `spaces_delete` passa a exigir o owner já no R-01 f.
24. ~~**M2, fusão no main.**~~ Decidida pelo Filipe a 20/12/2026: opção A, fundir já. O Filipe funde a cadeia no `main` até ao topo atual (com o `infra/github-pro-2026-12-12`, sem o `feat/shopping`); depois da fusão a rotina passa a partir do `main`. Até ele fundir, a rotina continua a partir do ramo de topo do STATUS. Limite de ramos (Filipe, 20/12/2026, 19:06): passa de 15 para 30.
25. **B4, quem escreve a política de privacidade (R-55).** A v3 (decisão 13) diz que é o Grok e que a rotina só liga o ecrã; não foi confirmado no chat. Até o Filipe confirmar, o R-55 fica como está.
26. **B5, R-52 e a loja Android.** A v3 (decisão 11) diz «sem Google Play por agora» e manda marcar o R-52 como bloqueado; liga-se à decisão pendente 7. Só muda com o OK do Filipe.

21. ~~**Orçamento do projeto de produção.**~~ Decidida a 14/12/2026: Supabase gratuito até a app estar pronta, reavaliar depois (ver «Decisões registadas»).
22. ~~**Ramo `feat/shopping`.**~~ Decidida a 14/12/2026: substituído pelo `feat/shopping-list` e apagado, com cópia de segurança (ver «Decisões registadas»).
27. ~~**P2, espaço sem dono.**~~ Decidida a 20/12/2026 (ver decisão 29 em «Decisões registadas»).
30. ~~**Posse quando ninguém do owner resta.**~~ Decidida a 20/12/2026: passa ao membro mais antigo (ver decisão 29, ponto 4).

31. ~~**W2, apagar despesas e acertos.**~~ Decidida a 21/12/2026: opção A (ver decisão 31 em «Decisões registadas»).
32. ~~**W3, reabrir tarefas confirmadas.**~~ Decidida a 21/12/2026: opção A, só o admin (ver decisão 32).
33. ~~**Decisão 29 contra ADR-015.**~~ Decidida a 21/12/2026: vale a decisão 29; o ADR-015 foi corrigido no Drive (ver decisão 33).

## Fora de âmbito (versão final deste roteiro)

Notificações push, modo offline completo, outros idiomas, pagamentos reais, integração com calendários, edição gráfica avançada da planta, iOS, polish visual profundo, e qualquer serviço pago ou API de IA paga.

## Já feito (referência, sem caixas)

F1-A lista de compras, F1-B materiais da tarefa, F1-C despesas com rateio, F1-C b acertos, F1-D membros e convites, F1-D b deep link e visibilidade, F1-E planta simbólica, zona e prazo nas tarefas, F1-F Luma (regras, propostas e aprovação), F1-G texto de privacidade, confirmar e reabrir tarefas, correção do deep link e das janelas de gravação. Detalhe em `docs/STATUS.md`.

## Achados das auditorias do Claude ainda sem item próprio

Mapa dos achados da auditoria semanal de 13/12/2026 (S1 a S21), atualizado a 14/12/2026:

| Achado | Gravidade | Onde entra |
| :---- | :---- | :---- |
| S1 admin removido volta com convite pendente | alta | R-01 k |
| S2 saída de membro congela tarefas e a Luma | alta | R-01 k |
| S3 admin convidado expulsa o dono | média | R-01 k (decidido, opção A); passar a posse no R-56; `spaces_delete` só do owner talvez já no R-01 f (M1 de 15/12, pendente 23) |
| S4 dívidas de quem sai deixam de se poder acertar | média | C2 (decidido, opção A); aviso no R-19 |
| S5 material em falta outra vez não volta às compras | média | R-01 k |
| S6 pesos do rateio que a base de dados não guarda | média | R-01 h |
| S7 colar o link do convite dá «inválido» | média | R-01 l (no resto da fila) |
| S8 duas propostas da Luma seguidas repetem a rotação | média | fechado (R-01 g, 0021) |
| S9 nome do perfil sem limites | baixa | R-25 |
| S10 item de compras criado já como comprado | baixa | R-01 h (com o M1) |
| S11 diálogo de acerto deixa escolher pares que a RLS recusa | baixa | R-01 j |
| S12 duas mudanças rápidas pisam-se | baixa | R-33 |
| S13 horas dos prazos | baixa | R-03 |
| S14 ecrã do convite sem saída | baixa | R-23 |
| S15 espaço de outra conta depois de sessão expirada | baixa | R-33 |
| S16 regra da Luma gravada em dois passos | baixa | R-33 |
| S17 aplicar modelo de planta tira a zona às tarefas | baixa | R-21 |
| S18 toques duplos na planta | baixa | R-21 |
| S19 CI com a versão do Supabase CLI por fixar | baixa | R-47, fechado no PR #31 |
| S20 editar zona mostra a chave | cosmético | R-21 |
| S21 ramo `feat/shopping` órfão | cosmético | decisão 22: apagado a 14/12/2026, com cópia de segurança |

Auditoria do Claude de 10/12/2026 (thread do projeto), revista a 20/12/2026 contra o topo `dd8c699` com os testes dela (`0011_auditoria_seguranca` e `0012_auditoria_extra`, na pasta do projeto, não no repo):

| Achado | Gravidade | Estado a 20/12 |
| :---- | :---- | :---- |
| Despesa editada sem refazer partes; acerto pelo devedor; executor trocado; insert de tarefas; perfil; `user_id` em membros | crítica a média | fechados (R-01 a R-01 e, C2) |
| Apagar espaço e apagar conta | média | fechado (R-01 f, 0019 e 0020) |
| Tarefas de quem saiu; Luma com quem saiu; convite de admin que já saiu | média | R-01 k |
| `adjust_points` sem limites; propostas da Luma sobrepostas | baixa | fechado (R-01 g, 0021) |
| `added_by`, `create_expense` com origem de outro espaço | baixa | R-01 h (M1, M3) |
| **B1** admin confirma a própria tarefa; confirmar tarefa que não se vê | baixa | fechado (R-01 g, 0021) |
| **B3** `points_total` com 2 membros | baixa | fechado (R-01 g, 0021) |
| **A3 b** admin cria tarefa já confirmada | baixa | fechado (R-01 g, 0021) |
| **A1 b** `space_id` de compras editável | média | **R-01 h** |
| Convite gasto por quem já é membro; `email` do convite nunca verificado | baixa | R-02 (já listado como B3 de 15/12); o email só importa quando a app o enviar (R-23) |
| Endurecimento: `anon` com privilégios de tabela; escrita direta em tabelas que só mudam por RPC (`points_events`, `expense_shares`, `luma_*`) | baixa | R-02 (a RLS já recusa; tirar também o privilégio) |

Revisão do Claude de 22/12/2026 (vista a 23/12/2026):

| Achado | Gravidade | Estado a 23/12 |
| :---- | :---- | :---- |
| **F1** | já fechado | fechado no PR #11 (`feat/fix-delete-space`, fundido a 22/12) |
| **F2** `spaces.created_by` editável por um admin convidado (`spaces_update` só pede `is_admin(id)`, sem guarda de colunas) | baixa | confirmado a 23/12 com SQL local (o admin convidado passa `created_by` para si); sem item próprio ainda, entra no R-02 (matriz de RLS) ou numa migração pequena; a posse real vem de `space_members.relationship`, não deste campo |
| **F3** o teste do 0019 só conta 4 das 12 tabelas com `space_id` depois de apagar o espaço (`spaces`, `space_members`, `tasks`, `expenses`) | baixa | confirmado a 23/12 (leitura do `0019_delete_space.test.sql`); alargar o assert às 12 tabelas no R-02 |
| **Q2** | já fechado | fechado na 0020 (`feat/fix-delete-account`) |

Achados anteriores ainda abertos: M1, M3, B8 e V1 (R-01 h), M6 (R-01 j), M5 (R-04), M4 (R-33). A2 e N3 foram fechados no R-01 d (`769bccb`), C2 e S4 no C2 (`f71f08e`), A3 e N4 no R-01 e (`f4eeb05`), P1 da revisão de 16/12 no `feat/fix-owner-guard` (0017; o R-01 k fica com S1, S2 e S5). Revisão de 16/12: P2 (pendente 27, R-01 f). Revisão do Claude de 15/12: M1 (pendente 23, R-01 f), M2 (pendente 24), B2 (conhecido, R-01 j), B3 (confirmado, R-01 j), B4 (pendente 25), B5 (pendente 26).

- **B1 a B7, B9**: endurecimentos menores (B3 convites gastos por quem já é membro e convites expirados na lista; B5 confirmar uma tarefa que não se vê; B9 pré-visualização do convite, pode ir no R-23). Entram na matriz do R-02 ou no item da funcionalidade respetiva.
- **Sugestão de ordem do Claude (13/12)**: passar o polish visual (R-30, R-31, R-36) para depois da 1.0. Não aplicada; ficam onde estão até o Filipe decidir.


## Atualização Lote 5 (23/12/2026)
- **PR #17 fundido em `main` (`f820cfb`);** runbook de aplicação das migrações `0022` e `0023` em dev pronto em `docs/RUNBOOK_0022_0023_DEV.md` (aguarda autorização para aplicar em `oilmnibrvcvppqzpfnyl`).
- **R-37 / R-38 (PR #16, retargeted para `main`):** implementadas as 6 decisões visuais aprovadas (ADR-047 a ADR-052) e as correções obrigatórias de contraste, microcopy, botões integrados, 2 colunas Web, botão «Atualizar», esqueletos de carregamento e ampliação de texto 1.3x/1.5x; capturas `rev4` geradas para validação ADR-035 antes do merge.
- **R-43:** pacote de testes em dispositivo real (APK debug + guia e checklists) disponibilizado no Drive do projeto; permanece por validar em Samsung real.
- **R-55:** rascunho atualizado para `v0.2` em `docs/PRIVACIDADE_E_TERMOS_RASCUNHO.md`, mantendo placeholders pendentes até publicação.

## Revisão do Claude de 24/12/2026 (PRs #18 a #23)

| Achado | Gravidade | Estado |
| :---- | :---- | :---- |
| `bought_by` e `bought_at` de um item de compras escritos à mão num update, por qualquer membro; e um item que volta a por comprar guardava o comprador antigo | baixa | fechado na `0031` (`feat/fix-shopping-buyer`) |
| Quando um admin sai, caducam os convites pendentes de todos os admins (`0025`) | sem falha | é intencional (S1): os admins leem os tokens uns dos outros; caducar só os do próprio deixava-o voltar com o convite de outro admin (verificado com pgTAP). Fica como está, com teste de regressão no `0031` |

## Revisão do Gemini de 25/12/2026, Parte A (base de dados)

Reproduzida pelo Claude num Postgres local sobre o `main` `943eff5`. A gravidade é a do Claude. Correções na `0033` (`fix/gemini-parte-a`).

| Achado | Gravidade | Estado |
| :---- | :---- | :---- |
| GA-01: um material mudado de espaço deixava um ex-membro alterar as compras do espaço antigo | alta | fechado na `0033` |
| GA-02: um admin levava zonas, plantas e regras para outro espaço e mexia nelas depois de sair | alta | fechado na `0033` |
| GA-03: apagar a conta em simultâneo com uma saída ou passagem de posse deixava 0 ou 2 owners | média | fechado na `0033`; o cenário de alguém entrar enquanto o dono sozinho apaga a conta não se reproduz |
| GA-04: quem criou a tarefa editava-a e apagava-a depois de confirmada | média | fechado na `0033`, por decisão do Filipe (altera o R-09) |
| GA-05: email do convite nunca verificado e convite alterável por update | baixa | fechado na `0033`; um admin ainda pode escolher um código fraco pela API |
| GA-06: o email ficava nos convites depois de apagar a conta | baixa | fechado na `0033` |
| GA-07: `export_my_data` mostrava a um ex-membro alterações feitas depois de sair | média | fechado na `0033` |
| GA-08: modelo de planta, regra e quem planeou de outro espaço | baixa | fechado na `0033`; `conceived_by` fica sem validação de propósito |

## Revisão do Gemini de 25/12/2026, Parte B (lógica de negócio)

Reproduzida pelo Claude sobre o `main` `949d75c`, num Postgres local e com testes Flutter. A gravidade é a do Claude. Correções na `0034` e na app (`fix/gemini-parte-b`).

| Achado | Gravidade | Estado |
| :---- | :---- | :---- |
| GB-01: despesas, acertos, propostas da Luma e convites deixavam de abrir depois de alguém ligado a eles apagar a conta | alta | fechado na app |
| GB-02: no rateio igual e por partes, os cêntimos do arredondamento caíam todos em quem pagou | média | fechado na `0034`; as despesas já gravadas não mudam |
| GB-03: a app aceitava 32 dias na mudança para a hora de verão, e a base de dados recusava | baixa | fechado na app; o CI passa a correr em `Europe/Lisbon` |
| GB-04: trocar a rotação de uma regra podia deixá-la ativa e sem ninguém; a previsão mostrava tarefas que a Luma não cria | média | fechado na `0034` e na app |
| GB-05: apagar uma tarefa confirmada deixa os pontos | decisão | decidido pelo Filipe a 25/12/2026: os pontos ficam, e a confirmação ao apagar avisa disso |
| GB-06: cancelar ou apagar uma compra deixa o material em «Em falta» na tarefa | decisão | fechado na `0034`, por decisão do Filipe de 25/12/2026 |
| GB-07: o saldo dava erro interno a quem já saiu do espaço | baixa | fechado na app; a `0005` testa que a função devolve nulo, por isso não muda |
| GB-08: apagar uma zona sem permissão parecia ter resultado | baixa | fechado na app |
| GB-09: o título da despesa ia com espaços nas pontas | baixa | fechado na app |
| Extra: na semana da mudança para a hora de inverno, o período proposto pela Luma tinha 6 dias em vez de 7 | baixa | fechado na app |

## Revisão do Gemini de 25/12/2026, Parte C (app Flutter)

Confirmada pelo Claude sobre o `main` `0a3ec32`, com testes Flutter em `app/test/gemini_parte_c_test.dart`. A gravidade é a do Claude. Correções na app (`fix/gemini-parte-c`); o GC-10 na `0036` (`fix/gc10-nome-espaco`).

| Achado | Gravidade | Estado |
| :---- | :---- | :---- |
| GC-01: com sessão aberta, um link de email já usado ou um endereço que não existe davam «Page Not Found» | média | fechado na app; abrir o site e entrar com o Google já funcionavam |
| GC-02: quem se registava a partir de um convite perdia-o ao confirmar o email (Web); uma falha de rede no arranque escondia o botão do Google até recarregar | média | fechado na app; perder o erro do regresso do Google não se confirma |
| GC-03: sair do ecrã a meio de uma gravação deixava as listas por atualizar | média | fechado na app |
| GC-04: convites caducados continuavam na lista de pendentes | média | fechado na app |
| GC-05: zona apagada ou pessoa que já saiu nos formulários de tarefas e regras | baixa | fechado na app |
| GC-06: conta, membros, planta, pontos e privacidade sem botão de voltar depois de recarregar a página | média | fechado na app |
| GC-07: ecrãs com dados antigos depois de aprovar uma proposta, atualizar as despesas ou terminar a sessão | média | fechado na app |
| GC-08: toques duplos na entrada e ao sair do espaço; sem rede, a app dizia que a sessão tinha expirado | média | fechado na app |
| GC-09: o total de pontos podia ser a soma dos últimos 50 eventos | baixa | fechado na app |
| GC-10: um admin que não é dono conseguia mudar o nome do espaço pela API | baixa | fechado na `0036`, aplicada no Lumina prod a 26/12/2026 |

## Revisão do Gemini de 26/12/2026, Parte D (configuração, testes e documentação)

Confirmada pelo Claude no código. Nenhum ponto dava acesso a dados nem os alterava. Fecha a revisão do Gemini.

| Achado | Estado |
| :---- | :---- |
| GD-01 a GD-04: ligações `https` no Android, teste da Luma dependente do dia, CI sem ramos `fix/**` nem build, regras da Web para `/privacidade`, `404.html` e cabeçalhos | fechados no PR #41, publicados na Web a 26/12/2026 |
| GD-05: cópias automáticas do Android, nome interno e assinatura do APK | fechado nos PRs #41, #42 e #43; o APK assinado está por testar num telemóvel |
| GD-06: a `0013` não fechava o teste, a `0033` aceitava qualquer erro num convite com email, e a `0026` não testava UPDATE de não membros e ex-membros | fechado em `fix/gemini-parte-d-lote2`; as regras da base de dados estavam certas |
| GD-07: os testes de acessibilidade e de textos deixavam passar casos | fechado em `fix/gemini-parte-d-lote2`; revelou os dois erros abaixo |
| GD-08: os dados falsos dos testes perdiam campos e dependiam do dia | fechado em `fix/gemini-parte-d-lote2` |
| GD-09: documentação atrasada | fechado em `fix/gemini-parte-d-lote2` |
| GD-10: cor do fundo escuro no arranque da Web e memória pedida pelo Gradle | fechado em `fix/gemini-parte-d-lote2` |
| Extra (baixa): 18 textos fora do ARB no painel, tarefas, compras e despesas; com uma só tarefa aberta, o painel dizia «1 abertas» | fechado em `fix/gemini-parte-d-lote2` |
| Extra (baixa): o email da conta e o código do convite eram lidos como campos de texto pelos leitores de ecrã, com uma área de toque de 24 dp | fechado em `fix/gemini-parte-d-lote2` |

## Revisão do Claude de 25/12/2026: pontos em aberto

| Achado | Gravidade | Estado |
| :---- | :---- | :---- |
| K1: sem acesso aos saldos, o diálogo de acertar contas pode sugerir a pessoa errada quando um ex-membro ainda deve | média | à espera de decisão do Filipe |
| K2: pela API ainda é possível mexer nos materiais de uma tarefa já confirmada | baixa | à espera de decisão do Filipe |
| K3: apagar uma zona na planta não pede confirmação | baixa | por fazer |
| W6, W8, W9, W10, W12, N2 e parte da N3, com a numeração do relatório de 25/12/2026 | baixa, por reconfirmar | por mapear para itens da fila |
