# Roteiro da Lumina até à versão final (Android e Web)

Atualizado em 2026-12-14 (Europe/Lisbon), ramo `feat/roadmap-decisoes`, com as decisões do Filipe confirmadas no chat a 14/12/2026. Revisto no ramo `feat/roadmap-decisoes-2` com as decisões 21 e 22 (14/12/2026, 22:49). C2 feito a 15/12/2026 no ramo `feat/fix-settlements-c2`. Este ficheiro é a fila de trabalho. A rotina diária das 09:00 (Lisboa) e quem programa à mão leem-no, pegam no primeiro item por fazer e fazem um incremento por dia.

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
- **Dados**: as «necessidades» saem de dados que já existem (tarefas por zona, compras). Os objetos das divisões são decoração por tipo de divisão, sem esquema novo na base de dados.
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

### 3. R-01 e (A3 e N4)

- [ ] **R-01 e** · `feat/fix-profile-columns` · Impedir que um colega de espaço leia `birth_date` e `gender` (A3, confirmado). Aceitação: select dessas colunas por outro membro falha; a app continua a ler `id` e `display_name`; pgTAP. Inclui o N4 da auditoria de 13/12/2026 (confirmado, alta): o admin não troca `user_id` nem `space_id` de uma linha de `space_members` (privilégios por coluna: só `role`, `relationship`, `can_see_expenses` e `can_see_others_tasks`); o assert 17 do 0004 passa a `throws_ok` 42501; `set_my_ranking` continua a funcionar.

### 4. R-01 f (A1) com apagar a conta

- [ ] **R-01 f** · `feat/fix-delete-space` · Deixar apagar um espaço: hoje a cascata em `space_members` dispara «O espaço precisa de pelo menos um admin» (A1, confirmado para apagar espaço). Pela decisão S3 (14/12), só o owner apaga o espaço; a proteção da linha do owner entra no R-01 k. Vai junto o apagar a conta (decisão 8, 13/12): apaga o que é pessoal (perfil, pontos e histórico pessoal) e deixa as despesas e os acertos com a pessoa marcada como «membro removido», para os saldos dos outros continuarem a fechar. Rever as chaves estrangeiras para `auth.users` sem `on delete`, que hoje impedem apagar a conta e o espaço. Aceitação: `delete from spaces` pelo admin passa; quando o R-01 k estiver feito, só o owner o consegue fazer, e se o R-01 f vier antes, o R-01 k acrescenta essa restrição; o último admin continua impedido de sair ou de se despromover enquanto o espaço existe; apagar a conta remove o pessoal e as despesas e acertos ficam com «membro removido»; pgTAP, que falha antes da correção. O ecrã de apagar a conta pode ficar para o R-25 se não couber num dia.

### 5. R-01 g (N2, N5, N7, M2, M7 com S8, N8)

- [ ] **R-01 g** · `feat/fix-task-points-guards` · Guardas em falta em tarefas, pontos e Luma (auditorias de 10/12 e 13/12). N2 (confirmado, decidido a 13/12, opção A): um prazo que já passou só o admin o muda; quem tem a tarefa continua a poder renegociar um prazo que ainda não venceu. Vinha do R-01 i, que fica absorvido aqui. Testes: «N2 responsável não empurra um prazo que já passou», «N2 prazo ainda por vencer continua editável», «N2 admin muda um prazo ultrapassado». N7 (decidido a 13/12): uma tarefa criada por um membro comum nasce com 0 pontos, e o admin atribui os pontos depois (R-07); a regra da 0011 que hoje exige 10 pontos muda, e o teste do 0011 que espera 10 é atualizado. Teste: «Tarefa criada por membro comum nasce com 0 pontos». N5 (confirmado): no insert, um membro comum só põe `conceived_by` igual a si ou vazio, e `created_at` é sempre `now()` para quem vem da API. M2: `adjust_points` só para membros do espaço, valor limitado e nota obrigatória (tem de ficar antes do R-18). M7: `luma_propose` com período até 31 dias e sem propostas sobrepostas pendentes ou aprovadas; com o S8 da auditoria semanal de 13/12 (lido, não reverificado), recusar também uma proposta nova enquanto houver outra pendente no espaço, e a app desliga «Propor» nesse caso. N8: os quatro guardas de tarefas passam ao critério da 0012 (SECURITY INVOKER e `current_user`) e o comentário da 0011 é corrigido. B1 da revisão do Claude de 14/12 (baixa, confirmado a 15/12): o admin escreve `executed_by` numa tarefa por fazer e quem a concluir a seguir não fica executor; no `validate_task`, sempre que `status <> 'done'`, limpar `completed_at` e `executed_by` (teste «Tarefa por fazer não tem executor»); juntar também os asserts sugeridos «concluída para cancelada limpa o executor» e «reabrir com o executor fora do espaço passa». Aceitação: pgTAP de cada caso, que falha antes da correção; 0003, 0004, 0006, 0011 e 0012 verdes.
- [x] **R-01 i** · ~~`feat/fix-overdue-due-date`~~ · Absorvido pelo R-01 g a 14/12/2026. O N2 ficou decidido (opção A, decisão 14) e, pela ordem do Filipe, entra no R-01 g.

### 6. R-01 h (M1 com S10, M3, B8, V1, peso do S6)

- [ ] **R-01 h** · `feat/fix-shopping-expense-origin` · Origens e autores falsos em compras e despesas. M1: `added_by` é sempre quem adiciona e `source_*` não se escreve à mão (fecha também a fuga entre espaços pelo `source_supply_id`). M3: `create_expense` recusa `p_shopping_item` e `p_task` de outro espaço (tem de ficar antes do R-27). B8: `expenses.currency` só aceita `EUR` por agora. V1 (revisão do Claude de 13/12, confirmado a 14/12: duas despesas de 9×10^18 cêntimos partem o `space_dashboard` com «bigint out of range»): teto de 100000000 cêntimos (1 000 000 €) no valor de despesas e acertos (`expenses.amount_cents` e `settlements.amount_cents`), na base de dados e no formulário da app (`parseEurosToCents`), decidido a 13/12 (decisão 17). Testes: despesa e acerto de 100000001 cêntimos recusados com 23514, despesa de 100000000 aceite. S6 (lido, não reverificado): validação do peso do rateio, no `create_expense` e na app, só entre 0,01 e 999999,99 com 2 casas. S10 (lido): item de compras nasce sempre por comprar. Aceitação: pgTAP de cada caso, que falha antes da correção.

### 7. R-01 k (S1, S2, S3, S5)

- [ ] **R-01 k** · `feat/fix-member-leave` · Saída de membros (auditoria semanal do Claude de 13/12/2026). S1 (alta, confirmado a 14/12): um admin removido volta a entrar como admin com um convite que criou antes de sair; correção: quando um admin sai ou é despromovido, os convites pendentes do espaço caducam, e o `accept_invite` exige que quem convidou continue admin. S2 (alta, confirmado a 14/12): depois de um membro sair, o admin não muda o título nem cancela as tarefas abertas dele e ninguém confirma as que ele concluiu («Responsável/executor tem de ser membro do espaço»); correção: o `validate_task` só verifica a pertença quando a coluna muda, o trigger de saída tira o responsável das tarefas abertas e os itens dessa pessoa saem das propostas pendentes da Luma (a parte da Luma não foi reverificada). S5 (média, confirmado a 14/12): um material que volta a faltar depois de comprado não volta à lista de compras (o item fica `bought`). Aceitação: pgTAP de cada caso, que falha antes da correção; 0001, 0003 e 0006 verdes. Tem de vir antes do R-02, R-19, R-20 e R-23. S3 (decidido a 14/12, opção A): a linha de `space_members` com `relationship = 'owner'` só é removida, despromovida ou mudada pelo próprio, e só o owner apaga o espaço (`members_update`, `members_delete`, `ensure_admin_left` e `spaces_delete`). Testes: «Admin não remove o owner», «Admin não despromove o owner», «Owner sai se houver outro admin» e «Só o owner apaga o espaço». Passar a posse fica para depois, na RPC `transfer_ownership` (ver «O resto»). Testes do S1 e do S2 com os nomes da auditoria: «Admin removido não volta com um convite que criou», «Convite de outro admin caduca quando um admin é removido», «Saída de um membro comum não mexe nos convites», «Depois de B sair, a tarefa aberta fica sem responsável», «Admin cancela tarefa antiga de quem saiu», «C confirma tarefa concluída por quem saiu», «Admin reabre tarefa de quem saiu», «luma_approve passa e não cria tarefas para quem saiu»; S5: «Remarcar depois de comprado volta a needed». Tem de vir antes também do R-24.

### 8. R-01 j (M6) com o S11

- [ ] **R-01 j** · `feat/fix-settlement-prefill` · M6: com três ou mais membros, o diálogo de acerto não pré-preenche quem nem o valor (`members.length != 2`). Aceitação: teste de ecrã com três membros e saldo de 3000 cêntimos, campo do valor vazio; com dois membros continua a pré-preencher. Junta o S11 da auditoria semanal de 13/12 (baixo, lido): o diálogo de acerto deixa escolher pares que a RLS recusa e a pessoa só vê o erro genérico. Com o C2 (regista quem recebe, ou um admin), para um membro comum o «para» é sempre o próprio, e um admin escolhe os dois lados. Teste de ecrã: membro comum não consegue escolher outro destinatário. Desde a 0015 (15/12), até este item ficar feito, um membro comum que deve e abre o diálogo recebe o erro genérico, porque o diálogo pré-preenche «de» = o próprio.

### 9. R-02, com a coluna «ex-membro»

- [ ] **R-02** · `feat/rls-matrix` · Matriz de testes de RLS para as tabelas com escrita direta (`tasks`, `shopping_items`, `task_supplies`, `zones`, `floorplans`, `space_members`, `space_invites`, `expenses`, `settlements`, `task_rules`, `task_rule_members`). Aceitação: para cada uma, pgTAP de não membro, membro e admin em insert, update e delete; qualquer falha encontrada fica corrigida em migração nova ou registada no STATUS. Inclui `profiles`, os DELETE em todas as tabelas e os convites depois de alguém sair, que a auditoria semanal apontou sem teste. Junta uma coluna «ex-membro»: alguém que saiu ou foi removido não lê, não escreve, não volta sem convite novo, e o que deixou para trás continua editável. Sugestão anotada: assert para a parte negativa do N1.

### 10. Fusão no main (feita pelo Filipe)

- [ ] **Fusão no main** · sem ramo da rotina · Logo a seguir ao R-02, fundir a cadeia de ramos no `main`, incluindo o ramo `infra/github-pro-2026-12-12` e sem o `feat/shopping` (decisão 11, 13/12). O ramo `feat/shopping` foi apagado do GitHub a 14/12/2026, depois de se confirmar que foi substituído pelo `feat/shopping-list`, com cópia de segurança em `/workspace/lumina-work/backups/feat-shopping-5ed3e4b.bundle` (decisão 22). A fusão é feita pelo Filipe. A rotina só deixa este item, não faz merge nem PR, e quando chegar aqui regista-o no STATUS e passa ao seguinte. O último commit do ramo `infra` retirou o `database-tests.yml`, por isso a preocupação com dois CI de base de dados já não se aplica.

### 11. Produção, autenticação, privacidade e termos

- [ ] **R-53** · `docs/production-supabase` · Projeto Supabase de produção, separado do `Lumina dev`, que fica para experiências. **Plano gratuito (decisão 21, 14/12):** o Supabase fica gratuito até a app estar pronta; não há gastos de qualquer tipo até lá, e só depois se reavalia. A decisão 7 de 13/12 (projeto pago) fica substituída por esta. Só documentação e plano: como se aplicam as migrações no projeto novo, cópias de segurança (o plano gratuito não garante cópias) e o que acontece aos dados de teste do `Lumina dev`. **Lugar livre:** o plano gratuito permite 2 projetos ativos; a 14/12/2026 estão ativos o `Lumina dev` e o «Cultura Grátis Lisboa», e o «CGL Ensaio SQL» está em pausa, por isso criar o projeto de produção precisa de um lugar livre. Não criar nenhum projeto nem pôr nenhum em pausa sem o OK do Filipe no chat. Os projetos «Cultura Grátis Lisboa» e «CGL Ensaio SQL» nunca são tocados.
- [ ] **R-54** · `feat/auth-email-confirmation` · Configuração da autenticação com confirmação de email obrigatória antes de entrar (decisão 8 de 13/12, «Entrada na app»): documentar e verificar confirmação obrigatória, mínimo de palavra-passe, limites de pedidos e endereços de redirecionamento. Na app, tratar o estado «conta por confirmar», com reenvio do email e mensagem clara em pt-PT; hoje só existe o deep link de confirmação. Aceitação: testes de ecrã dos estados por confirmar e reenvio; configuração descrita no `docs/RELEASE.md` sem segredos. A configuração no Supabase é feita com o Filipe.
- [ ] **R-55** · `docs/privacy-terms` · Política de privacidade e termos a sério: responsável pelo tratamento, base legal, prazos de conservação, como exercer os direitos e o que acontece aos dados quando se apaga a conta (decisão 8). O texto atual do ecrã de privacidade não chega. Aceitação: documentos em `docs/` em pt-PT, coerentes com o que a app faz, e o ecrã de privacidade aponta para eles.

### 12. R-03, R-47, R-33, R-26

- [ ] **R-03** · `feat/clock-injection` · Relógio injetável. Um `clockProvider` (função que devolve a hora) usado onde a lista de tarefas, o detalhe e o painel decidem «atrasada» ou «a vencer». Aceitação: nenhum teste de ecrã depende da data real; um teste fixa a hora e confirma «Atrasada» e «Até …». Junta o S13 da auditoria semanal de 13/12 (baixo, lido): a lista marca «Atrasada» por dia, o painel e o bónus usam a hora exata; comparar com a hora exata na app, e na Luma usar `(d + time '20:00') at time zone 'Europe/Lisbon'`. Teste: tarefa de hoje às 20h com o relógio às 21h dá «Atrasada».
- [ ] **R-47** · `feat/web-build-ci` · CI que compila o web (`flutter build web --release`) e o APK de debug a cada push. Aceitação: job novo no workflow verde; sem publicar artefactos nem deploy. Junta o S19 da auditoria semanal de 13/12 (baixo): o `ci.yml` usa `supabase/setup-cli` com `version: latest`; fixar a versão e atualizá-la à mão.
- [ ] **R-33** · `feat/error-handling` · Erros não tratados e erros de rede. `FlutterError.onError` e `runZonedGuarded` mostram um ecrã de erro amigável com «Tentar outra vez»; um mapa de erros (rede, RLS, RPC) para mensagens em pt-PT, sem texto técnico. Sem serviços externos de relatório. Aceitação: teste que força uma exceção num ecrã; nenhum ecrã mostra `toString()` de uma exceção. Junta o M4: os updates de tarefas, compras e visibilidade de membros pedem `.select('id')` e tratam zero linhas como erro. Junta achados baixos da app da auditoria semanal de 13/12 (lidos): S12, duas mudanças rápidas pisam-se no detalhe da tarefa e nos membros (mandar só a coluna que mudou e bloquear enquanto grava); S15, espaço de outra conta depois de uma sessão expirada (`restore` em `providers.dart` põe `state = null` quando não há espaço gravado); S16, regra da Luma gravada em dois passos (gravar tudo numa transação, ou passar a modo editar depois de criada).
- [ ] **R-26** · `feat/password-reset` · Recuperar a palavra-passe. Aceitação: «Esqueci-me» pede o email e chama `resetPasswordForEmail`; o link volta pela mesma ligação `login-callback` que já está nos redirects; ecrã para definir a palavra-passe nova; erros em pt-PT; testes com o repositório falso.

### 13. R-04 a R-12, depois R-19, R-20, R-23 e R-24

- [ ] **R-04** · `feat/task-cancel` · Cancelar uma tarefa e reabrir uma cancelada, por quem a pode editar. Aceitação: botão no detalhe com confirmação, a tarefa passa para a secção Canceladas, sem pontos; reabrir devolve a `todo`; testes de ecrã e de repositório. Junta o M5: `canEditTask(task, userId, isAdmin)` ao lado do `canReopenTask`, e o detalhe só mostra edição a quem pode.
- [ ] **R-05** · `feat/task-start` · Começar uma tarefa (`todo` para `in_progress`) e voltar atrás. Aceitação: ação no detalhe, a lista mantém `in_progress` em «Por fazer» com marca visível; concluir a partir de `in_progress` funciona.
- [ ] **R-06** · `feat/task-assignee` · Responsável da tarefa. O admin escolhe ou limpa o responsável ao criar e no detalhe; o membro comum só vê. Aceitação: a lista mostra o nome; um membro comum não vê o seletor; teste com o erro da RPC/RLS traduzido.
- [ ] **R-07** · `feat/task-points` · Pontos da tarefa definidos pelo admin (0 a 100) ao criar e no detalhe. Aceitação: campo só para admin, validado antes da rede; membro comum não o vê; a confirmação continua a usar os pontos da tarefa.
- [ ] **R-08** · `feat/task-cpe` · O detalhe da tarefa mostra o CPE: quem concebeu, quem planeou e quem executou. Aceitação: nomes dos membros (ou «Luma» quando veio de uma regra), sem pedir dados que a RLS esconda; testes.
- [ ] **R-09** · `feat/task-delete` · Apagar tarefa (admin ou quem a criou), com confirmação. Aceitação: some da lista e dos materiais; erro tratado; teste.
- [ ] **R-10** · `feat/shopping-edit` · Compras: editar quantidade, cancelar e apagar (admin ou quem adicionou). Aceitação: quantidade entre 1 e 999 validada; cancelado vai para Canceladas; apagar com confirmação; testes. Nota da decisão 22: o ramo apagado `feat/shopping` mostrava a quantidade e a unidade como subtítulo do item (`shoppingQuantityLabel`); a cadeia guarda `quantity` e `unit` mas não as mostra. Se fizer sentido, mostrar aqui a quantidade e a unidade quando não são 1 sem unidade.
- [ ] **R-11** · `feat/expense-delete` · Apagar uma despesa (admin ou quem a criou) e um acerto (admin ou quem o criou). Aceitação: confirmação, saldo (`my_balance`) atualiza-se a seguir, testes.
- [ ] **R-12** · `feat/nav-menu` · Navegação principal. O painel tem hoje nove ícones na barra, demasiados num telemóvel. Passa a ter uma gaveta (ou menu) com todas as secções e, na barra, no máximo três ações. Aceitação: todas as rotas continuam acessíveis a partir do painel; testes de ecrã e do router; sem overflow a 360 dp de largura.
- [ ] **R-19** · `feat/leave-space` · Sair de um espaço. Aceitação: confirmação; se for o último admin, mensagem clara em pt-PT (o trigger recusa); o espaço atual é limpo e a app volta à escolha de espaços. Pelo S4 (opção A, 14/12), avisa quem sai com saldo diferente de zero. Vem depois do R-01 k.
- [ ] **R-20** · `feat/member-manage` · O admin remove um membro e promove ou despromove (`members_update`, `members_delete`). Aceitação: confirmação; o último admin não se despromove nem se remove (erro tratado); a lista atualiza-se. Respeita a proteção do owner do R-01 k (S3): um admin não remove nem despromove o owner.
- [ ] **R-23** · `feat/invite-revoke` · Revogar um convite pendente e escolher o papel ao criá-lo. Aceitação: o convite revogado deixa de aparecer e de funcionar (teste do repositório); papel mostrado na lista. Junta o S14 da auditoria semanal de 13/12 (baixo, lido): o ecrã do convite abre com `go()` e fica sem saída depois de «convite inválido»; acrescentar o botão «Ir para Espaços», com teste do router.
- [ ] **R-24** · `feat/space-manage` · Renomear o espaço e apagá-lo (só o owner, pela decisão S3 de 14/12). Aceitação: nome 1 a 80 validado; apagar exige escrever o nome do espaço; depois de apagar, a app limpa o espaço atual.

### 14. O resto

Segue a ordem anterior. R-30, R-31 e R-36 ficam onde estão até o Filipe decidir.

- [ ] **R-01 l** · `feat/fix-invite-paste` · S7 da auditoria semanal de 13/12 (média, lido no código, não reverificado): colar a ligação inteira do convite em «Tenho um convite» dá «Convite inválido ou expirado». Correção: normalizar o texto colado com o `inviteRouteFromUri` que já existe e ficar só com o código. Aceitação: teste de unidade (ligação completa dá o código) e teste de ecrã (o repositório falso recebe só o código).
- [ ] **R-13** · `feat/visual-guide` · Guia da direção visual (`docs/VISUAL.md`), a partir da secção «Direção visual» deste roteiro. Aceitação: referências em palavras (nada de capturas nem assets de terceiros), regras de «inspirado, nunca copiado» (sem nomes, logótipos, assets ou marca do jogo), lista de verificação de contraste e de movimento reduzido, e a descrição dos tokens previstos. Só documentação.
- [ ] **R-14** · `feat/visual-tokens` · Tema e tokens visuais. Uma `ThemeExtension` (`LuminaTokens`) com paleta lúdica e colorida (cor por tipo de divisão, cores de estado bom, atenção e urgente), superfícies, raios, sombras, espaçamento e tipografia, em claro e escuro; `#00BFA6` fica como cor de partida (decisão pendente). Aceitação: o tema usa os tokens; teste de contraste (WCAG AA, 4,5:1 no texto) para todos os pares texto sobre fundo dos tokens; nenhuma cor nova hard-coded nos ecrãs já tocados.
- [ ] **R-15** · `feat/visual-components` · Componentes base: barra de necessidade (`NeedBar`, com cor, ícone e texto, nunca só cor), chip de estado, cartão de divisão e marcador de seleção. Aceitação: widget tests com `Semantics` (valor lido em voz alta, por exemplo «Cozinha: 70% em dia»); alvos de toque de 48 dp; ecrã de catálogo só em debug ou em teste de golden desligado do CI.
- [ ] **R-16** · `feat/ranking-optin` · Escolher aparecer no ranking (`set_my_ranking`, desligado por defeito). Aceitação: interruptor no ecrã de membros para o próprio; o painel do espaço só mostra quem aceitou; texto a explicar quem vê.
- [ ] **R-17** · `feat/points-history` · «Os meus pontos»: histórico dos eventos de pontos do próprio, com a razão (tarefa feita, bónus, estorno, ajuste). Aceitação: lista paginada ou limitada, estado vazio, total igual ao do painel.
- [ ] **R-18** · `feat/points-adjust` · O admin ajusta pontos a um membro com uma nota (`adjust_points`). Aceitação: só admin vê a ação; nota obrigatória; o histórico mostra o ajuste.
- [ ] **R-21** · `feat/floorplan-topdown` · Planta em vista de cima, lúdica: divisões coloridas pelos tokens, cantos arredondados, nome visível e objetos decorativos por tipo de divisão (cama, fogão, sofá, bancada, etc.) desenhados no código (`CustomPainter`), originais, sem imagens externas. Aceitação: usa a grelha e as zonas atuais (sem migração); tocar numa divisão continua a abrir o que abre hoje; teste de widget por tipo de divisão; sem overflow a 360 dp. Junta achados baixos da planta da auditoria semanal de 13/12 (lidos): S17, aplicar um modelo tira a zona a todas as tarefas e regras (aviso explícito, confirmação quando já há planta e recarregar essas listas); S18, toques duplos em «Começar em branco», «Adicionar divisão» e modelos (flag de ocupado; teste: dois toques, uma chamada); S20 (cosmético), editar zona mostra a chave «zone.kitchen» em vez de «Cozinha» (mostrar o `zoneLabel` e guardar a chave se o campo não mudar).
- [ ] **R-22** · `feat/room-needs` · Indicadores de «necessidades» por divisão, só com dados que já existem (tarefas por zona: abertas, a vencer, atrasadas; compras ligadas). Aceitação: fórmula escrita no `docs/VISUAL.md` (por exemplo «em dia» = tarefas não atrasadas a dividir pelas abertas, 100% sem tarefas); cada divisão mostra uma `NeedBar` com cor, ícone e texto; nada compara pessoas; testes unitários da fórmula e do ecrã.
- [ ] **R-25** · `feat/account-screen` · Ecrã «A minha conta»: email, nome editável (`profiles_update`) e terminar sessão. Aceitação: nome 1 a 60 validado; o nome novo aparece nas listas depois de recarregar; terminar sessão limpa o espaço atual. Junta o S9 da auditoria semanal de 13/12 (baixo): `profiles.display_name` sem limites; check `char_length(btrim(display_name)) between 1 and 60`, com pgTAP `throws_ok` 23514 para vazio e para 61 caracteres. É também aqui que fica o ecrã de apagar a conta, se não couber no R-01 f.
- [ ] **R-27** · `feat/expense-from-item` · Criar uma despesa a partir de um item de compras ou de uma tarefa (a RPC já aceita `p_shopping_item` e `p_task`). Aceitação: atalho no item comprado; o título vem preenchido; a despesa fica ligada à origem.
- [ ] **R-28** · `feat/dashboard-links` · As estatísticas do painel pessoal (abertas, a vencer, atrasadas, compras) abrem a lista já filtrada. Aceitação: filtro visível na lista, com botão para o limpar; testes.
- [ ] **R-29** · `feat/luma-rule-delete` · Apagar uma regra da Luma e ver o que a próxima proposta vai gerar. Aceitação: apagar com confirmação; as tarefas já criadas ficam (`rule_id` passa a nulo); estado vazio das regras explica os três passos (regra, pedir, aprovar).
- [ ] **R-30** · `feat/floorplan-isometric` · Vista isométrica da mesma planta, com alternância vista de cima e isométrica. Aceitação: projeção calculada por matriz sobre a grelha, sem mudar os dados; o toque numa divisão acerta na divisão certa na projeção (teste de hit test); a escolha da vista guarda-se em `shared_preferences`; objetos e barras acompanham a projeção.
- [ ] **R-31** · `feat/selection-marker` · Marcador por cima do elemento selecionado (um losango ou seta suave, desenhado no código) na planta e nas listas. Aceitação: aparece por cima da divisão ou do item selecionado; respeita «reduzir animações» (`MediaQuery.disableAnimations`); a seleção também é anunciada por `Semantics(selected: true)`; testes.
- [ ] **R-32** · `feat/space-needs` · Necessidades do espaço no painel: três barras agregadas (tarefas em dia, compras em falta, convites ou membros por tratar). Contas e saldos ficam de fora até a decisão sobre a visibilidade do saldo. Aceitação: mesmas regras de acessibilidade das barras de divisão; estado vazio simpático; testes.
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
- [ ] **R-48** · `feat/invite-http-link` · Convites por link http. Aceitação: `--dart-define=WEB_BASE_URL` opcional; o ecrã do convite copia também `https://<base>/invite/<código>`; sem a variável, comporta-se como hoje; a rota web `/invite/:token` já existente é coberta por teste. App Links no Android (`assetlinks.json`) ficam à espera do domínio (ver decisões).
- [ ] **R-49** · `feat/data-export` · Exportar os meus dados (migração `export_my_data`, só do próprio utilizador, em JSON). Aceitação: RPC SECURITY DEFINER com `search_path` fixo e `EXECUTE` só para `authenticated`; pgTAP (não vê dados de outros); botão em «Os teus dados» que copia ou guarda o JSON; o texto de privacidade passa a dizer o que já existe e o que falta.
- [ ] **R-50** · `feat/release-docs` · `docs/RELEASE.md` e README. Como compilar o APK e o web, como se escolhe a versão (`pubspec.yaml`), como entram as chaves (`--dart-define`), assinatura de debug versus keystore (por decidir), e o que está fora (lojas, deploy). Aceitação: um leitor novo compila o APK só com o documento; sem segredos no texto.
- [ ] **R-51** · `feat/qa-smoke` · Checklist manual de teste por ecrã (`docs/QA.md`) e teste de fumo que abre todas as rotas com sessão falsa sem exceções. Aceitação: o teste cobre as rotas de `AppRoutes`; a checklist cobre RF-01 a RF-32.
- [ ] **R-52** · `feat/final-verification` · Verificação final da versão 1.0. Só quando todos os itens acima estiverem feitos ou bloqueados por uma decisão. Aceitação: tabela no STATUS que liga cada RF e US ao código e ao teste; versão `1.0.0+N` no `pubspec.yaml`; APK arm64 compilado e anotado (tamanho, SHA-256); lista do que ficou fora e porquê.
- [ ] **R-56** · `feat/transfer-ownership` · Passar a posse do espaço a outra pessoa, numa RPC `transfer_ownership` (decisão S3, 14/12: fica para mais tarde). Entra antes do R-20 e do R-24 se o Filipe quiser, mas por agora fica aqui, para o fim. Aceitação: só o owner atual passa a posse a um membro do espaço; a linha do owner antigo deixa de ter `relationship = 'owner'`; pgTAP.

## Decisões registadas (confirmadas pelo Filipe no chat a 14/12/2026)

Fontes lidas: «[CLAUDE] Lumina_DECISOES_Filipe_2026-12-13_v2.md» (Caixa de Troca, 8 decisões), «[CLAUDE] Lumina_DECISOES_Filipe_2026-12-14» («00 · Governação e Decisões», 2 decisões), «[CLAUDE] Lumina auditoria 2026-12-13 (semanal)» («06 · Relatórios e Estado», achados S1 a S21) e a lista do Filipe no chat de 14/12/2026, que prevalece quando há diferença.

- **14. Prazo e bónus (N2): decidida, opção A.** Um prazo que já passou só o admin o muda. Entra no R-01 g; o R-01 i fica absorvido.
- **15. Pontos de tarefas criadas por membros (N7): decidida.** Nascem com 0 pontos; o admin atribui-os depois (R-07). Entra no R-01 g.
- **16. Acertos (C2): decidida, opção A.** Regista o acerto só quem recebe o dinheiro, ou um admin. Item C2.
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

## Decisões pendentes (não entram na fila até o Filipe decidir)

1. **Visibilidade do saldo.** Quem vê os saldos dos outros no painel do espaço: todos, só quem tem `can_see_expenses`, ou só admins. Hoje os admins veem sempre e cada pessoa vê o seu (`my_balance`). Também o indicador de equilíbrio (ideia 2) depende disto.
2. **Onboarding.** O `/onboarding` continua a ser «Em construção». Falta saber o que mostrar (passos, texto), a quem e quando (só no primeiro arranque?).
3. **Painel web de administração.** O `/admin-panel` é um placeholder (RNF-11). Decidir se há um mínimo útil (que ações) ou se fica fora da versão final.
4. **Cor `#00BFA6`.** Usada como cor do tema e do manifest web. Confirmar como cor da marca ou dar a paleta final; afeta o ícone, a splash e o tema.
5. **Keystore.** Os APK de teste são assinados com a chave de debug, que serve para instalar mas não para publicar nem para atualizações seguras. Decidir quando gerar um keystore próprio e onde o guardar (fora do repo, nunca no Drive).
6. **Alojamento da web e domínio.** Onde publicar o web de graça (por exemplo GitHub Pages, Cloudflare Pages ou Vercel) e se usa um subdomínio de culturagratis.com. Sem isto não há links http de convite verificados nem App Links. Deploys continuam proibidos até ele decidir.
7. **Loja Android.** A Google Play cobra uma taxa única de registo, o que contraria o orçamento zero. Decidir entre Play, distribuição direta do APK ou só web. iOS fica de fora.
8. ~~**Apagar a conta e retenção.**~~ Decidida a 13/12: apaga o pessoal e deixa as despesas e os acertos com «membro removido» (ver «Decisões registadas»). O prazo de retenção do texto de privacidade fica para o R-55.
9. **Ideias da caixa de 18/11.** As ideias 1 (quem contribuiu menos), 2 (esforço e equilíbrio), 3 (API pública) e 4 (assinatura por espaço) continuam em «Proposta». Só avançam com o OK dele e as respostas às perguntas em aberto do doc de 18/11.
10. **Data-alvo.** O alvo de 30/11 (ADR-006) já passou. Rever a data da versão final.
11. ~~**Fundir a cadeia na `main`.**~~ Decidida a 13/12: logo a seguir ao R-02, pelo Filipe (ver «Decisões registadas» e o item «Fusão no main»).
12. **Direção visual.** Rever as capturas da base visual (tokens, planta de cima e isométrica, barras, Luma) antes de se aplicar o estilo a todos os ecrãs (`visual-apply-core` e `visual-apply-more`), e confirmar que a paleta e o tom da Luma estão certos.
13. **Notificações e tempo real.** Fora de âmbito na Fase 1 (requisitos, secção 6). Confirmar que a versão final não os inclui.

21. ~~**Orçamento do projeto de produção.**~~ Decidida a 14/12/2026: Supabase gratuito até a app estar pronta, reavaliar depois (ver «Decisões registadas»).
22. ~~**Ramo `feat/shopping`.**~~ Decidida a 14/12/2026: substituído pelo `feat/shopping-list` e apagado, com cópia de segurança (ver «Decisões registadas»).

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
| S3 admin convidado expulsa o dono | média | R-01 k (decidido, opção A); passar a posse no R-56 |
| S4 dívidas de quem sai deixam de se poder acertar | média | C2 (decidido, opção A); aviso no R-19 |
| S5 material em falta outra vez não volta às compras | média | R-01 k |
| S6 pesos do rateio que a base de dados não guarda | média | R-01 h |
| S7 colar o link do convite dá «inválido» | média | R-01 l (no resto da fila) |
| S8 duas propostas da Luma seguidas repetem a rotação | média | R-01 g (alarga o M7) |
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
| S19 CI com a versão do Supabase CLI por fixar | baixa | R-47 |
| S20 editar zona mostra a chave | cosmético | R-21 |
| S21 ramo `feat/shopping` órfão | cosmético | decisão 22: apagado a 14/12/2026, com cópia de segurança |

Achados anteriores ainda abertos: C2 (item C2), A1 (R-01 f), A3 e N4 (R-01 e), N2, N5, N7, M2, M7 e N8 (R-01 g), M1, M3, B8 e V1 (R-01 h), M6 (R-01 j), M5 (R-04), M4 (R-33). A2 e N3 foram fechados no R-01 d (`769bccb`).

- **B1 a B7, B9**: endurecimentos menores (B3 convites gastos por quem já é membro e convites expirados na lista; B5 confirmar uma tarefa que não se vê; B9 pré-visualização do convite, pode ir no R-23). Entram na matriz do R-02 ou no item da funcionalidade respetiva.
- **Sugestão de ordem do Claude (13/12)**: passar o polish visual (R-30, R-31, R-36) para depois da 1.0. Não aplicada; ficam onde estão até o Filipe decidir.
