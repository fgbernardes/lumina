# Roteiro da Lumina até à versão final (Android e Web)

Atualizado em 2026-12-12 (Europe/Lisbon). Este ficheiro é a fila de trabalho. A rotina diária das 09:00 (Lisboa) e quem programa à mão leem-no, pegam no primeiro item por fazer e fazem um incremento por dia.

Fontes: plano da Fase 1 (`docs/superpowers/plans/2026-11-29-fase-1-incrementos.md`, cópia no Drive), registo de decisões (ADR-001 a ADR-010), requisitos e histórias de utilizador de 6/11 (RF-01 a RF-32, US-01 a US-12), caixa de ideias (só o texto de privacidade está aprovado para este ciclo) e o que já existe no código (`docs/STATUS.md`).

## Como se usa (contrato da rotina)

1. Lê `docs/STATUS.md`: a secção «Ramo de topo da cadeia» diz de que ramo se parte. Faz `git fetch` e cria o ramo do item (`feat/<nome>`) a partir desse ramo.
2. O item é o primeiro `- [ ]` da secção «Fila», de cima para baixo. Não saltar itens. Se um item ficar bloqueado, escreve o motivo no STATUS (secção «Bloqueios») e passa ao seguinte só se não depender dele.
3. Um item é um dia de trabalho. Se não couber, faz a parte que fecha limpa, deixa o resto como novo item logo a seguir (`R-xx b`) e explica no STATUS.
4. Antes de qualquer push: `dart format`, `flutter analyze` limpo, `flutter test` todo verde. Se o item tem SQL, o pgTAP também (CI local do Supabase). Código e testes no mesmo commit. Se algo falhar, não há push: regista no STATUS.
5. Push só do ramo do item. Sem push para `main`, sem merge, sem PR, sem deploy nem publicação.
6. Fecha o item: troca `- [ ]` por `- [x]` e acrescenta a data e o commit, atualiza o STATUS (nova secção do ramo e «Ramo de topo da cadeia»), tudo no mesmo ramo.
7. Migrações SQL: ficheiro novo `backend/supabase/migrations/00NN_*.sql` com RLS e pgTAP. Só se aplicam no Supabase «Lumina dev» (ref `oilmnibrvcvppqzpfnyl`). Se a rotina não tiver acesso a esse projeto, deixa o SQL e o teste no repo, o CI valida num Postgres local, e o STATUS diz «migração por aplicar no Lumina dev».

Regras fixas: nunca tocar nos projetos Supabase «Cultura Grátis Lisboa» nem «CGL Ensaio SQL»; nunca usar a `service_role`; chaves só por `--dart-define`; orçamento zero (nada pago, nem APIs de IA); iOS fora; textos só em pt-PT no ARB, sem travessões; nada de ideias de concorrentes que o Filipe não tenha aprovado.

## Direção visual

Pedido do Filipe em 10/12/2026: o design da app é inspirado no jogo The Sims, adaptado e nunca copiado.

- **Planta**: isométrica ou em vista de cima, com divisões e objetos, num ambiente lúdico e colorido.
- **Estado**: indicadores de «necessidades» por divisão e por espaço, com barras e cores.
- **Seleção**: um marcador por cima do elemento selecionado.
- **Luma**: apresentação e tom simpáticos.
- **Limites**: nada de nomes, logótipos, assets ou marca registada do jogo; tudo desenhado de raiz no código (`CustomPainter`, ícones do Material). Ninguém é comparado nem pontuado pelas barras; as barras falam de divisões e de coisas por fazer.
- **Acessibilidade**: o contraste e o resto mantêm-se. A cor nunca é a única informação (cada barra tem ícone e texto), o movimento respeita «reduzir animações», os alvos de toque têm 48 dp, e a planta tem sempre uma alternativa em lista.
- **Dados**: as «necessidades» saem de dados que já existem (tarefas por zona, compras). Os objetos das divisões são decoração por tipo de divisão, sem esquema novo na base de dados.
- **Depois da versão final**: o Filipe e a Grok Bot afinam o visual e as correções em conjunto. Os itens `visual-*` entregam uma base consistente e fácil de mudar (tokens), não o acabamento final.

## Fila

A lista segue a ordem de trabalho. Começa pelas correções da Fase 1 (R-01 a R-12), depois vêm a base visual e o que falta da Fase 1, e a seguir a preparação do lançamento sem custos. Os itens de visual (`visual-*`, `floorplan-*`, `room-needs`, `selection-marker`, `space-needs`, `luma-persona`) estão intercalados com o resto de propósito, para a app ir ganhando a cara nova enquanto as funcionalidades fecham. Cada item diz o ramo e a aceitação.

- [x] **R-01** · `feat/fix-task-insert-guard` · feito em 2026-12-11 · Fechar a lacuna do insert em `tasks` (migração). Hoje os triggers `protect_task_points` e `protect_task_assignment` só correm em update, e a política de insert só pede `is_member`, por isso um membro comum pode criar uma tarefa já com pontos altos, com responsável ou com estado `done`. Primeiro um pgTAP que reproduz a falha; depois um trigger BEFORE INSERT. Aceitação: membro comum só cria tarefas com `points` por defeito, sem `assignee_id`, sem `planned_by` e em `todo`; admin continua a poder tudo; `luma_approve` continua a funcionar; pgTAP novo verde; a app cria tarefas sem enviar esses campos.
- [x] **R-01 b** · `feat/fix-task-update-guard` · feito em 2026-12-12 · Fechar as colunas sensíveis de `tasks` em update (C3 da auditoria do Claude de 10/12/2026). Um membro comum ainda pode trocar `executed_by`, limpar `verified_at`/`verified_by`, mudar `due_at` depois de concluída, e mudar `space_id`, `created_by`, `conceived_by`, `completed_at` ou `rule_id`. Aceitação: pgTAP que reproduz cada caso antes da correção; trigger BEFORE UPDATE que só deixa passar admin e RPCs; reabrir, concluir e `verify_task` continuam a funcionar; testes 0003, 0004 e 0006 verdes.
- [ ] **R-01 c** · `feat/fix-expense-update` · Impedir que o criador de uma despesa mude o valor, quem pagou, o espaço ou o rateio depois de criada (C1, confirmado). Aceitação: update de `amount_cents`, `paid_by`, `space_id` e `split` recusado; título e data continuam editáveis; saldo intacto; pgTAP novo.
- [ ] **R-01 d** · `feat/fix-reopen-executor` · Ao reabrir uma tarefa ainda por confirmar, limpar `executed_by` para a próxima conclusão contar para quem a volta a fazer (A2, confirmado). Aceitação: B conclui, reabre, o admin passa a C, C conclui, e `executed_by` é C; pgTAP.
- [ ] **R-01 e** · `feat/fix-profile-columns` · Impedir que um colega de espaço leia `birth_date` e `gender` (A3, confirmado). Aceitação: select dessas colunas por outro membro falha; a app continua a ler `id` e `display_name`; pgTAP.
- [ ] **R-01 f** · `feat/fix-delete-space` · Deixar o admin apagar um espaço: hoje a cascata em `space_members` dispara «O espaço precisa de pelo menos um admin» (A1, confirmado para apagar espaço). Apagar a conta fica na decisão 8. Aceitação: `delete from spaces` pelo admin passa; o último admin continua impedido de sair ou de se despromover enquanto o espaço existe; pgTAP.
- [ ] **R-02** · `feat/rls-matrix` · Matriz de testes de RLS para as tabelas com escrita direta (`tasks`, `shopping_items`, `task_supplies`, `zones`, `floorplans`, `space_members`, `space_invites`, `expenses`, `settlements`, `task_rules`, `task_rule_members`). Aceitação: para cada uma, pgTAP de não membro, membro e admin em insert, update e delete; qualquer falha encontrada fica corrigida em migração nova ou registada no STATUS.
- [ ] **R-03** · `feat/clock-injection` · Relógio injetável. Um `clockProvider` (função que devolve a hora) usado onde a lista de tarefas, o detalhe e o painel decidem «atrasada» ou «a vencer». Aceitação: nenhum teste de ecrã depende da data real; um teste fixa a hora e confirma «Atrasada» e «Até …».
- [ ] **R-04** · `feat/task-cancel` · Cancelar uma tarefa e reabrir uma cancelada, por quem a pode editar. Aceitação: botão no detalhe com confirmação, a tarefa passa para a secção Canceladas, sem pontos; reabrir devolve a `todo`; testes de ecrã e de repositório.
- [ ] **R-05** · `feat/task-start` · Começar uma tarefa (`todo` para `in_progress`) e voltar atrás. Aceitação: ação no detalhe, a lista mantém `in_progress` em «Por fazer» com marca visível; concluir a partir de `in_progress` funciona.
- [ ] **R-06** · `feat/task-assignee` · Responsável da tarefa. O admin escolhe ou limpa o responsável ao criar e no detalhe; o membro comum só vê. Aceitação: a lista mostra o nome; um membro comum não vê o seletor; teste com o erro da RPC/RLS traduzido.
- [ ] **R-07** · `feat/task-points` · Pontos da tarefa definidos pelo admin (0 a 100) ao criar e no detalhe. Aceitação: campo só para admin, validado antes da rede; membro comum não o vê; a confirmação continua a usar os pontos da tarefa.
- [ ] **R-08** · `feat/task-cpe` · O detalhe da tarefa mostra o CPE: quem concebeu, quem planeou e quem executou. Aceitação: nomes dos membros (ou «Luma» quando veio de uma regra), sem pedir dados que a RLS esconda; testes.
- [ ] **R-09** · `feat/task-delete` · Apagar tarefa (admin ou quem a criou), com confirmação. Aceitação: some da lista e dos materiais; erro tratado; teste.
- [ ] **R-10** · `feat/shopping-edit` · Compras: editar quantidade, cancelar e apagar (admin ou quem adicionou). Aceitação: quantidade entre 1 e 999 validada; cancelado vai para Canceladas; apagar com confirmação; testes.
- [ ] **R-11** · `feat/expense-delete` · Apagar uma despesa (admin ou quem a criou) e um acerto (admin ou quem o criou). Aceitação: confirmação, saldo (`my_balance`) atualiza-se a seguir, testes.
- [ ] **R-12** · `feat/nav-menu` · Navegação principal. O painel tem hoje nove ícones na barra, demasiados num telemóvel. Passa a ter uma gaveta (ou menu) com todas as secções e, na barra, no máximo três ações. Aceitação: todas as rotas continuam acessíveis a partir do painel; testes de ecrã e do router; sem overflow a 360 dp de largura.
- [ ] **R-13** · `feat/visual-guide` · Guia da direção visual (`docs/VISUAL.md`), a partir da secção «Direção visual» deste roteiro. Aceitação: referências em palavras (nada de capturas nem assets de terceiros), regras de «inspirado, nunca copiado» (sem nomes, logótipos, assets ou marca do jogo), lista de verificação de contraste e de movimento reduzido, e a descrição dos tokens previstos. Só documentação.
- [ ] **R-14** · `feat/visual-tokens` · Tema e tokens visuais. Uma `ThemeExtension` (`LuminaTokens`) com paleta lúdica e colorida (cor por tipo de divisão, cores de estado bom, atenção e urgente), superfícies, raios, sombras, espaçamento e tipografia, em claro e escuro; `#00BFA6` fica como cor de partida (decisão pendente). Aceitação: o tema usa os tokens; teste de contraste (WCAG AA, 4,5:1 no texto) para todos os pares texto sobre fundo dos tokens; nenhuma cor nova hard-coded nos ecrãs já tocados.
- [ ] **R-15** · `feat/visual-components` · Componentes base: barra de necessidade (`NeedBar`, com cor, ícone e texto, nunca só cor), chip de estado, cartão de divisão e marcador de seleção. Aceitação: widget tests com `Semantics` (valor lido em voz alta, por exemplo «Cozinha: 70% em dia»); alvos de toque de 48 dp; ecrã de catálogo só em debug ou em teste de golden desligado do CI.
- [ ] **R-16** · `feat/ranking-optin` · Escolher aparecer no ranking (`set_my_ranking`, desligado por defeito). Aceitação: interruptor no ecrã de membros para o próprio; o painel do espaço só mostra quem aceitou; texto a explicar quem vê.
- [ ] **R-17** · `feat/points-history` · «Os meus pontos»: histórico dos eventos de pontos do próprio, com a razão (tarefa feita, bónus, estorno, ajuste). Aceitação: lista paginada ou limitada, estado vazio, total igual ao do painel.
- [ ] **R-18** · `feat/points-adjust` · O admin ajusta pontos a um membro com uma nota (`adjust_points`). Aceitação: só admin vê a ação; nota obrigatória; o histórico mostra o ajuste.
- [ ] **R-19** · `feat/leave-space` · Sair de um espaço. Aceitação: confirmação; se for o último admin, mensagem clara em pt-PT (o trigger recusa); o espaço atual é limpo e a app volta à escolha de espaços.
- [ ] **R-20** · `feat/member-manage` · O admin remove um membro e promove ou despromove (`members_update`, `members_delete`). Aceitação: confirmação; o último admin não se despromove nem se remove (erro tratado); a lista atualiza-se.
- [ ] **R-21** · `feat/floorplan-topdown` · Planta em vista de cima, lúdica: divisões coloridas pelos tokens, cantos arredondados, nome visível e objetos decorativos por tipo de divisão (cama, fogão, sofá, bancada, etc.) desenhados no código (`CustomPainter`), originais, sem imagens externas. Aceitação: usa a grelha e as zonas atuais (sem migração); tocar numa divisão continua a abrir o que abre hoje; teste de widget por tipo de divisão; sem overflow a 360 dp.
- [ ] **R-22** · `feat/room-needs` · Indicadores de «necessidades» por divisão, só com dados que já existem (tarefas por zona: abertas, a vencer, atrasadas; compras ligadas). Aceitação: fórmula escrita no `docs/VISUAL.md` (por exemplo «em dia» = tarefas não atrasadas a dividir pelas abertas, 100% sem tarefas); cada divisão mostra uma `NeedBar` com cor, ícone e texto; nada compara pessoas; testes unitários da fórmula e do ecrã.
- [ ] **R-23** · `feat/invite-revoke` · Revogar um convite pendente e escolher o papel ao criá-lo. Aceitação: o convite revogado deixa de aparecer e de funcionar (teste do repositório); papel mostrado na lista.
- [ ] **R-24** · `feat/space-manage` · Renomear o espaço e apagá-lo (admin). Aceitação: nome 1 a 80 validado; apagar exige escrever o nome do espaço; depois de apagar, a app limpa o espaço atual.
- [ ] **R-25** · `feat/account-screen` · Ecrã «A minha conta»: email, nome editável (`profiles_update`) e terminar sessão. Aceitação: nome 1 a 60 validado; o nome novo aparece nas listas depois de recarregar; terminar sessão limpa o espaço atual.
- [ ] **R-26** · `feat/password-reset` · Recuperar a palavra-passe. Aceitação: «Esqueci-me» pede o email e chama `resetPasswordForEmail`; o link volta pela mesma ligação `login-callback` que já está nos redirects; ecrã para definir a palavra-passe nova; erros em pt-PT; testes com o repositório falso.
- [ ] **R-27** · `feat/expense-from-item` · Criar uma despesa a partir de um item de compras ou de uma tarefa (a RPC já aceita `p_shopping_item` e `p_task`). Aceitação: atalho no item comprado; o título vem preenchido; a despesa fica ligada à origem.
- [ ] **R-28** · `feat/dashboard-links` · As estatísticas do painel pessoal (abertas, a vencer, atrasadas, compras) abrem a lista já filtrada. Aceitação: filtro visível na lista, com botão para o limpar; testes.
- [ ] **R-29** · `feat/luma-rule-delete` · Apagar uma regra da Luma e ver o que a próxima proposta vai gerar. Aceitação: apagar com confirmação; as tarefas já criadas ficam (`rule_id` passa a nulo); estado vazio das regras explica os três passos (regra, pedir, aprovar).
- [ ] **R-30** · `feat/floorplan-isometric` · Vista isométrica da mesma planta, com alternância vista de cima e isométrica. Aceitação: projeção calculada por matriz sobre a grelha, sem mudar os dados; o toque numa divisão acerta na divisão certa na projeção (teste de hit test); a escolha da vista guarda-se em `shared_preferences`; objetos e barras acompanham a projeção.
- [ ] **R-31** · `feat/selection-marker` · Marcador por cima do elemento selecionado (um losango ou seta suave, desenhado no código) na planta e nas listas. Aceitação: aparece por cima da divisão ou do item selecionado; respeita «reduzir animações» (`MediaQuery.disableAnimations`); a seleção também é anunciada por `Semantics(selected: true)`; testes.
- [ ] **R-32** · `feat/space-needs` · Necessidades do espaço no painel: três barras agregadas (tarefas em dia, compras em falta, convites ou membros por tratar). Contas e saldos ficam de fora até a decisão sobre a visibilidade do saldo. Aceitação: mesmas regras de acessibilidade das barras de divisão; estado vazio simpático; testes.
- [ ] **R-33** · `feat/error-handling` · Erros não tratados e erros de rede. `FlutterError.onError` e `runZonedGuarded` mostram um ecrã de erro amigável com «Tentar outra vez»; um mapa de erros (rede, RLS, RPC) para mensagens em pt-PT, sem texto técnico. Sem serviços externos de relatório. Aceitação: teste que força uma exceção num ecrã; nenhum ecrã mostra `toString()` de uma exceção.
- [ ] **R-34** · `feat/empty-states-core` · Estados de carregamento, vazio e erro de tarefas, compras e despesas revistos. Aceitação: cada um tem texto útil e, quando faz sentido, a ação para começar (criar a primeira); testes dos três estados por ecrã.
- [ ] **R-35** · `feat/empty-states-more` · O mesmo para membros, planta, Luma, painéis e convites. Aceitação: igual ao anterior.
- [ ] **R-36** · `feat/luma-persona` · Apresentação da Luma com tom simpático. Avatar original desenhado no código, balão de fala nas propostas, no estado vazio e nas confirmações, textos curtos e calorosos em pt-PT no ARB. Aceitação: sem assets de terceiros; o texto das propostas continua claro sobre o que vai acontecer antes de aprovar; testes de ecrã.
- [ ] **R-37** · `feat/visual-apply-core` · Aplicar a linguagem visual a painel, tarefas, compras e despesas (cartões, cores de estado, barras, estados vazios ilustrados com a mesma linguagem). Aceitação: só tokens e componentes do guia; testes existentes verdes; contraste e `textScaler` a 1.5 sem overflow nesses ecrãs.
- [ ] **R-38** · `feat/visual-apply-more` · O mesmo para membros, convites, Luma, privacidade, conta e autenticação. Aceitação: igual ao anterior; ficam registadas no STATUS as diferenças que sobram para o Filipe rever.
- [ ] **R-39** · `feat/i18n-audit` · i18n completo. Aceitação: um teste varre `lib/` e falha se houver texto visível fora do ARB; datas, números e plurais em pt-PT (`initializeDateFormatting`); sem pt-BR nem inglês.
- [ ] **R-40** · `feat/a11y-labels` · Acessibilidade: etiquetas e alvos de toque. Aceitação: todos os `IconButton` com tooltip, imagens e ícones com semântica; `androidTapTargetGuideline` e `labeledTapTargetGuideline` verificados nos ecrãs principais.
- [ ] **R-41** · `feat/a11y-scale-contrast` · Acessibilidade: tamanho do texto e contraste. Aceitação: os ecrãs principais sem overflow com `textScaler` a 1.5 e a 360 dp; `textContrastGuideline` nos temas claro e escuro.
- [ ] **R-42** · `feat/floorplan-a11y` · Acessibilidade da planta lúdica. Aceitação: alternativa em lista com as mesmas divisões, estados e ações (também para leitores de ecrã); cada divisão tem `Semantics` com nome e necessidade; contraste dos objetos e das barras verificado nos dois temas; teste com `textScaler` a 1.5.
- [ ] **R-43** · `feat/app-icon` · Ícone e splash com placeholder, na cor `#00BFA6` (a cor continua por decidir). Android (ícone adaptativo e splash) e Web (favicon e ícones do manifest). PNG gerado por script no repo, só com ferramentas grátis. Aceitação: o APK de debug mostra o ícone e a splash; `web/manifest.json` aponta para ícones que existem.
- [ ] **R-44** · `feat/perf-lists` · Desempenho das listas. Aceitação: listas com `ListView.builder`; consultas com ordem e `limit` no servidor (por exemplo 200) e «Carregar mais»; teste do repositório a confirmar o limite; sem reconstruções desnecessárias nos ecrãs do painel.
- [ ] **R-45** · `feat/apk-size` · Tamanho do APK. Aceitação: R8 e `shrinkResources` no release; medição com `flutter build apk --analyze-size`; o tamanho fica anotado no STATUS e o APK arm64 não cresce mais de 5% em relação ao atual (20,7 MB).
- [ ] **R-46** · `feat/web-url-strategy` · Web: estratégia de URL. Aceitação: URLs sem `#` (`usePathUrlStrategy`), `base href` configurável no build, ficheiro de fallback para páginas únicas (`404.html` e `_redirects`) para qualquer alojamento grátis; teste de que `/invite/<código>` e `/auth` resolvem; sem deploy.
- [ ] **R-47** · `feat/web-build-ci` · CI que compila o web (`flutter build web --release`) e o APK de debug a cada push. Aceitação: job novo no workflow verde; sem publicar artefactos nem deploy.
- [ ] **R-48** · `feat/invite-http-link` · Convites por link http. Aceitação: `--dart-define=WEB_BASE_URL` opcional; o ecrã do convite copia também `https://<base>/invite/<código>`; sem a variável, comporta-se como hoje; a rota web `/invite/:token` já existente é coberta por teste. App Links no Android (`assetlinks.json`) ficam à espera do domínio (ver decisões).
- [ ] **R-49** · `feat/data-export` · Exportar os meus dados (migração `export_my_data`, só do próprio utilizador, em JSON). Aceitação: RPC SECURITY DEFINER com `search_path` fixo e `EXECUTE` só para `authenticated`; pgTAP (não vê dados de outros); botão em «Os teus dados» que copia ou guarda o JSON; o texto de privacidade passa a dizer o que já existe e o que falta.
- [ ] **R-50** · `feat/release-docs` · `docs/RELEASE.md` e README. Como compilar o APK e o web, como se escolhe a versão (`pubspec.yaml`), como entram as chaves (`--dart-define`), assinatura de debug versus keystore (por decidir), e o que está fora (lojas, deploy). Aceitação: um leitor novo compila o APK só com o documento; sem segredos no texto.
- [ ] **R-51** · `feat/qa-smoke` · Checklist manual de teste por ecrã (`docs/QA.md`) e teste de fumo que abre todas as rotas com sessão falsa sem exceções. Aceitação: o teste cobre as rotas de `AppRoutes`; a checklist cobre RF-01 a RF-32.
- [ ] **R-52** · `feat/final-verification` · Verificação final da versão 1.0. Só quando todos os itens acima estiverem feitos ou bloqueados por uma decisão. Aceitação: tabela no STATUS que liga cada RF e US ao código e ao teste; versão `1.0.0+N` no `pubspec.yaml`; APK arm64 compilado e anotado (tamanho, SHA-256); lista do que ficou fora e porquê.

## Decisões pendentes (não entram na fila até o Filipe decidir)

1. **Visibilidade do saldo.** Quem vê os saldos dos outros no painel do espaço: todos, só quem tem `can_see_expenses`, ou só admins. Hoje os admins veem sempre e cada pessoa vê o seu (`my_balance`). Também o indicador de equilíbrio (ideia 2) depende disto.
2. **Onboarding.** O `/onboarding` continua a ser «Em construção». Falta saber o que mostrar (passos, texto), a quem e quando (só no primeiro arranque?).
3. **Painel web de administração.** O `/admin-panel` é um placeholder (RNF-11). Decidir se há um mínimo útil (que ações) ou se fica fora da versão final.
4. **Cor `#00BFA6`.** Usada como cor do tema e do manifest web. Confirmar como cor da marca ou dar a paleta final; afeta o ícone, a splash e o tema.
5. **Keystore.** Os APK de teste são assinados com a chave de debug, que serve para instalar mas não para publicar nem para atualizações seguras. Decidir quando gerar um keystore próprio e onde o guardar (fora do repo, nunca no Drive).
6. **Alojamento da web e domínio.** Onde publicar o web de graça (por exemplo GitHub Pages, Cloudflare Pages ou Vercel) e se usa um subdomínio de culturagratis.com. Sem isto não há links http de convite verificados nem App Links. Deploys continuam proibidos até ele decidir.
7. **Loja Android.** A Google Play cobra uma taxa única de registo, o que contraria o orçamento zero. Decidir entre Play, distribuição direta do APK ou só web. iOS fica de fora.
8. **Apagar a conta e retenção.** O que acontece aos dados partilhados quando alguém apaga a conta (anonimizar o nome ou apagar tarefas e despesas) e se o texto de privacidade leva um prazo de retenção. Só depois disto se faz a RPC de apagar conta.
9. **Ideias da caixa de 18/11.** As ideias 1 (quem contribuiu menos), 2 (esforço e equilíbrio), 3 (API pública) e 4 (assinatura por espaço) continuam em «Proposta». Só avançam com o OK dele e as respostas às perguntas em aberto do doc de 18/11.
10. **Data-alvo.** O alvo de 30/11 (ADR-006) já passou. Rever a data da versão final.
11. **Fundir a cadeia na `main`.** Os ramos estão empilhados sobre `feat/platforms`, que ainda não está na `main`. O merge (com merge commit) e os PR são dele; a rotina continua a empilhar até lá.
12. **Direção visual.** Rever as capturas da base visual (tokens, planta de cima e isométrica, barras, Luma) antes de se aplicar o estilo a todos os ecrãs (`visual-apply-core` e `visual-apply-more`), e confirmar que a paleta e o tom da Luma estão certos.
13. **Notificações e tempo real.** Fora de âmbito na Fase 1 (requisitos, secção 6). Confirmar que a versão final não os inclui.

## Fora de âmbito (versão final deste roteiro)

Notificações push, modo offline completo, outros idiomas, pagamentos reais, integração com calendários, edição gráfica avançada da planta, iOS, polish visual profundo, e qualquer serviço pago ou API de IA paga.

## Já feito (referência, sem caixas)

F1-A lista de compras, F1-B materiais da tarefa, F1-C despesas com rateio, F1-C b acertos, F1-D membros e convites, F1-D b deep link e visibilidade, F1-E planta simbólica, zona e prazo nas tarefas, F1-F Luma (regras, propostas e aprovação), F1-G texto de privacidade, confirmar e reabrir tarefas, correção do deep link e das janelas de gravação. Detalhe em `docs/STATUS.md`.

## Achados da auditoria do Claude (10/12/2026) ainda por tratar

Gravidade média ou baixa. Entram depois das correções críticas e altas acima:

- **M1** compras: `added_by` pode ser outra pessoa e a origem pode ligar materiais de outro espaço.
- **M2** `adjust_points` aceita quem não é membro, qualquer valor e nota vazia. Fazer antes do R-18.
- **M7** `luma_propose` não limita o período e aceita propostas sobrepostas.
- **B8** `expenses.currency` aceita qualquer texto de 3 letras.

Lidos no código, ainda sem teste próprio nesta execução: M3, M4, M5, M6, B1 a B7.
