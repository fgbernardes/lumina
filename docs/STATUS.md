# Estado do repositório

## Ramo de topo da cadeia
- **No `main`:** `377c263` (28/12/2026, PR #72), com as migrações `0001` a `0053`. A `0054` está no ramo `feat/v2-gdpr-e-revisao-db`, por fundir. Os PRs #67 a #74 estão todos fundidos, a 28/12/2026 e por esta ordem: #67 (`3777944`, plano das Edições Especiais), #68 (`48a607f`, onda 1A, `0043` a `0046`), #69 (`0155081`, app sem rede e casa viva), #70 (`1d50840`, onda 2A, `0047` a `0049`), #71 (`6fea2e5`, onda 2B, `0050` a `0053`), #73 (`0fe6fd6`, onda 2 na app), #74 (`4e50493`, onda 3 na app) e #72 (`377c263`, tons do Azul Lumina). O que as secções abaixo dizem sobre estes ramos estarem por fundir ficou ultrapassado.
- **Lumina prod** (`eyksbutypmiavtmfodsf`, criado a 25/12/2026): continua na `0037_settlement_people_and_supply_guard`, sem deploy. As migrações `0038` a `0054` estão **por aplicar** e só entram com o OK do Filipe, por ordem de número e antes de publicar a app 2.0. Última confirmação registada na tabela de migrações: 26/12/2026.
- **Lumina dev** (`oilmnibrvcvppqzpfnyl`): pausado (`INACTIVE`) desde 25/12/2026, para ficarem só os 2 projetos ativos permitidos no plano gratuito, com o Cultura Grátis Lisboa. Antes da pausa tinha as migrações `0001` a `0033` desde 25/12/2026, verificado com o `list_migrations`. Funções, políticas, triggers, restrições, índices e privilégios de tabela comparados com uma base local criada a partir do `main`, sem diferenças. O que as secções abaixo dizem sobre `0022` a `0032` estarem por aplicar ficou ultrapassado.
- **Site publicado:** `https://lumina.indole.pt`, última atualização registada a 26/12/2026 às 19:37 (hora de Lisboa) com o `main` `49aed10` (PR #51), ligado ao Lumina prod. Nada do que entrou depois está publicado.
- **Revisão do Claude de 25/12/2026:** K1, K3, W6, W8, W9, W10 e W12 ficaram corrigidos nos PRs #47 e #48, e N2 e N3 no PR #49. O K2 ficou fechado só em parte na `0037` (um admin ainda podia mexer nos materiais de uma tarefa confirmada) e fecha por completo na `0054`.
- **Merges:** Qualquer merge ou push para o `main`, deploy, fecho de PRs ou eliminação de ramos só acontece com autorização explícita do Filipe. Nenhum agente nem a rotina faz merge automático.
- Rotina diária pausada (ADR-037). Fila de trabalho: [ROADMAP.md](ROADMAP.md).

## Branch `feat/v2-gdpr-e-revisao-db` (RGPD nas tabelas da 2.0 e K2)

- **Só base de dados.** Branch a partir do `main` (`377c263`) a 28/12/2026. A pasta `app/` não muda. Uma migração nova, `0054_v2_gdpr_and_k2_hardening.sql`, testada só na base local e **por aplicar** no Lumina prod. Entra depois da `0053`.
- **O que já estava coberto:** a `0049` e a `0053` já exportavam as crianças, a manutenção registada, a disponibilidade, os desbloqueios da pessoa e as edições aceites. Ao apagar a conta, quase tudo já saía ou ficava sem ligação à pessoa.
- **Exportar, o que faltava:** propostas de manutenção revistas, convites de edição recebidos e feitos, confirmações de tarefas de crianças, objetivos, peças ganhas, animais e compras silenciadas. A manutenção passa a trazer todos os campos. O que é do espaço só sai para quem ainda é membro.
- **Dados de terceiros:** os convites feitos saem sem o nome, o email e o código de quem foi convidado. As confirmações saem sem o nome da criança nem o título. Um convite recebido só aparece com o email confirmado, e sem o código.
- **Apagar a conta, o que faltava:** saem os convites de edição por aceitar que a pessoa fez. Já não serviam e guardavam o nome e o email de terceiros. Um convite já aceite fica, porque é de quem o aceitou.
- **K2:** numa tarefa confirmada ninguém acrescenta, muda ou apaga materiais, nem um admin. Primeiro reabre-se a tarefa. Comprar ou cancelar o artigo ligado continua a tirar o «em falta», e apagar a tarefa ou o espaço continua a funcionar. Os três testes da `0037` que davam essa permissão ao admin passam a exigir a recusa.
- **Por fazer na app:** o detalhe de uma tarefa confirmada ainda mostra ao admin os controlos dos materiais, e usá-los passa a dar erro. Falta escondê-los.
- **Por fazer nos documentos:** a tabela da revisão de 25/12/2026 no `ROADMAP.md` ainda dá K1, K2 e K3 como abertos.
- **Validação local (28/12/2026):** 62 ficheiros pgTAP (2095 asserções) sem falhas, com a CLI 3.8.0. Os testes novos falham sem a migração e apanharam as 15 regras estragadas de propósito. Com duas ligações em paralelo, acrescentar um material enquanto a tarefa é confirmada espera e é recusado. Os testes Flutter correm no CI, porque não há Flutter neste ambiente.

## Branch `feat/v2-onda2b-backend` (2.0, onda 2B: Luma 2.0 e Edições Especiais)

- **Só base de dados.** Branch a partir do `main` (`1d50840`) a 28/12/2026, já com a onda 2A. A pasta `app/` não muda. Quatro migrações novas, testadas só na base local e **por aplicar** no Lumina prod. Entram depois da `0049`.
- **`0050` (L1, manutenção preventiva):** itens com divisão, intervalo editável, última vez e próximo prazo, e 12 modelos (casa, garagem e armazém). Ao abrir a app, `refresh_maintenance` faz uma proposta para o que está a chegar (7 dias antes, editável). A tarefa só nasce com `accept_maintenance`, de um admin. Confirmá-la calcula o prazo seguinte, e `skip_maintenance` salta uma vez.
- **`0051` (L2, distribuição justa):** `luma_propose_fair` soma os pontos dos últimos 30 dias (20% conceber, 20% planear, 60% executar), ajusta à disponibilidade (metade pesa o dobro, pouco pesa o quádruplo), tira quem está ausente e desempata pela rotação. Com menos de 10 tarefas concluídas, usa só a rotação. A `luma_propose` da app 1.0 não muda. `luma_workload` mostra a carga ao próprio e aos admins.
- **`0052` (L3, compras sugeridas):** `suggest_shopping` calcula na hora, sem gravar nada. O artigo tem de ter sido comprado em 3 dias diferentes no último ano. «Não sugerir mais» fica em `shopping_mutes`, para o espaço todo.
- **`0053` (D1, desbloqueios e Edições Especiais):** uma peça premium nova é recusada se não estiver desbloqueada para o espaço (casa) ou para a pessoa (avatar). Um convidado de uma edição usa tudo em qualquer espaço, e a família não herda. Convites com código único, ligado ao email confirmado e de uso único.
- **Email dos convites:** não há no repositório uma integração que envie emails próprios (a app só usa os da autenticação do Supabase). O convite fica gravado com `emailed_at` vazio, e o admin vê o código para o entregar.
- **Para a edição funcionar:** falta ligar os espaços da AVA em `edition_spaces`, no servidor, com o OK do Filipe.
- **Por decidir pelo Filipe:** aceitar um convite da edição dá o acesso premium, mas não faz da pessoa membro do espaço que convidou.
- **Ficou de fora:** a preferência «prefiro não», que só desempatava, e a sugestão da peça de um item de manutenção.
- **Limites:** num espaço com uma só pessoa ninguém confirma as próprias tarefas, por isso o prazo da manutenção atualiza-se ao editar a última vez. Mudar uma peça premium de divisão conta como peça nova.
- **Validação local (28/12/2026):** 61 ficheiros pgTAP (2050 asserções) sem falhas, com a CLI 3.8.0. Os testes novos falham sem as migrações e apanharam as 34 regras estragadas de propósito. Com ligações em paralelo, 12 aparelhos a abrir a app fizeram uma só proposta, 6 a aceitar criaram uma só tarefa e 20 convites deram 20 números seguidos. Os testes Flutter correm no CI.

## Branch `feat/v2-onda2a-backend` (2.0, onda 2A: objetivos, animais e crianças)

- **Só base de dados.** Branch a partir do `main` (`48a607f`) a 28/12/2026. A pasta `app/` não muda, por causa do PR #69. Três migrações novas, testadas só na base local e **por aplicar** no Lumina prod. Entram depois da `0046` e a app 1.0 funciona antes e depois delas.
- **`0047` (V2, objetivos do espaço):** quatro objetivos (semana leve, jardim feliz, garagem em ordem e despensa cheia). Qualquer membro escolhe e só um admin põe em pausa, sem perder progresso. Guarda-se o total do espaço, e nunca quem contribuiu. A recompensa entra sozinha quando o objetivo se cumpre, uma vez por espaço. São quatro peças novas (`plant_daisy`, `watering_can`, `tool_board` e `fruit_basket`), que só se colocam depois de ganhas e que a base de dados não deixa ter preço. Tudo atrás do interruptor `space_goals`, que continua desligado.
- **Como conta o jardim feliz:** duas semanas, contadas a partir do dia da escolha, em que todas as plantas foram regadas. Não precisam de ser seguidas.
- **`0048` (A2, animais do espaço):** até 10 cães e gatos por espaço, com nome, divisão e desenho opcional. Todos os membros dão festas, brincam, alimentam e mudam de divisão. Só admins criam, mudam ou retiram. Não há estados de doença, fuga ou morte. Os animais que cada pessoa desenha na sua conta (`avatars`) ficam como estavam.
- **`0049` (crianças sem conta):** até 10 perfis por espaço, só com nome e avatar, e tarefas simples que um admin confirma. Só os admins do espaço os veem. Sem idade, email, pontos, compras ou despesas. A exportação passa a trazer as crianças a quem as registou. Se o único admin apagar a conta, os perfis são apagados, para não passarem a quem fica com o espaço.
- **Por decidir pelo Filipe:** as tarefas das crianças não contam para os objetivos, para o progresso não revelar nada a quem não as vê. Num espaço com uma só pessoa, a semana leve e a garagem em ordem não avançam, porque ninguém confirma a própria tarefa (decisão 28).
- **Antes de a app mostrar isto:** faltam as imagens das quatro recompensas, os textos dos objetivos, o aviso ao apagar a conta e juntar os dados de crianças à política de privacidade.
- **Validação local (28/12/2026):** 57 ficheiros pgTAP (1826 asserções) sem falhas, com a CLI 3.8.0. Os testes novos falham sem as migrações e apanharam as 19 regras que foram estragadas de propósito. Com ligações em paralelo, 16 confirmações ao mesmo tempo entregaram uma só recompensa. Os testes Flutter correm no CI, porque não há Flutter neste ambiente.

## Branch `feat/v2-onda1a-backend` (2.0, onda 1A: blocos C1, C2, C3 e F1)

- **Só base de dados.** Branch a partir do `main` (`3777944`) a 28/12/2026. A pasta `app/` não muda. Quatro migrações novas, testadas só na base local e **por aplicar** no Lumina prod. Aplicam-se por ordem e a app 1.0 funciona antes e depois delas.
- **`0043` (C1, segurança e limites):** o histórico de pontos, com as notas, é só do próprio e do admin, e o ranking continua a mostrar os totais (A-05). Quem regista uma despesa pagou-a ou participa nela, exceto o admin (A-06). Limites de texto (A-09 e A-15), código e validade dos convites sempre do servidor (A-16), divisões dentro da grelha e rotação sem posições negativas (A-17). O que já está gravado fora dos limites continua a poder usar-se. Todas as funções passam a ter `search_path = public, pg_temp`: até aqui, quem falasse diretamente com a base de dados podia pôr uma tabela temporária à frente de `space_members` e enganar a `is_admin`.
- **`0044` (C2, pedidos sem repetição e ecrãs antigos):** `create_expense_once` e `create_settlement_once` recebem o número do pedido, e repeti-lo devolve o registo que já existe (A-07). `set_task_status` e `verify_task_if_current` recebem o `updated_at` que o ecrã mostrava e dão conflito (`PT409`) se já mudou (A-08). Começar ou cancelar uma tarefa confirmada é recusado em todas as apps, incluindo a 1.0.
- **`0045` (C3, desempenho):** as regras de acesso calculam os espaços da pessoa uma vez por pedido, em vez de uma vez por linha. Os resultados são iguais, comparados política a política e linha a linha. Num espaço com 5000 tarefas, na base local, a lista do histórico passou de cerca de 70 ms para menos de 1 ms.
- **`0046` (F1, catálogo):** tabela `decor_catalog` com os 52 objetos, 8 chãos, 6 paredes e as pedras brancas, com `price_cents` e `is_premium`, e tabela `feature_flags` com a loja e os objetivos desligados. Uma cópia com os 52 objetos, os 8 chãos e as 16 plantas ficou igual, byte a byte, depois da migração. Sem dados pessoais novos: exportar e apagar a conta não mudam.
- **O que a app 1.0 ainda não aproveita:** não manda o número do pedido nem o `updated_at`, por isso continua a poder repetir uma despesa, e um ecrã antigo de admin ainda pode reabrir uma tarefa confirmada. A base de dados não distingue esse pedido de um reabrir normal. Fica resolvido quando a app chamar as funções novas.
- **Por confirmar pelo Filipe:** a regra das despesas entre terceiros (A-06) segue a opção recomendada na auditoria, que estava à espera de decisão.
- **Fora deste ramo:** A-18, A-19 e A-20. A recusa de peças premium bloqueadas é o bloco D1. O número ADR-066 está usado para os avatares (mais abaixo) e para as Edições Especiais (no plano), e falta separar os dois.
- **Validação local (28/12/2026):** 54 ficheiros pgTAP (1609 asserções) sem falhas, com a CLI 3.8.0. Os testes novos falham sem as migrações. Cinco pedidos iguais ao mesmo tempo, em cinco ligações, criaram uma só despesa. Os testes Flutter correm no CI, porque não há Flutter neste ambiente.

## Branch `claude/serene-clarke-mgntcb` (imagens ilustradas, pedras brancas e avatares, ADR-065 e ADR-066)
- **ADR-065 (decisão do Filipe, 28/12/2026):** cada planta pode ter pedras brancas por cima da terra, desligadas por defeito. Os itens de personalização ficam com um campo opcional de preço e outro de desbloqueio (`CustomizationItem`), a pensar numa venda futura por valores simbólicos. Na 1.0 não há pagamentos e todos os itens estão disponíveis, com teste.
- **ADR-066 (28/12/2026, por confirmar pelo Filipe):** cada pessoa guarda um avatar seu e até 10 animais. Quem partilha um espaço com ela vê-os. Só a própria os muda.
- Branch a partir de `claude/trusting-keller-pznpcy` (PR #63) a 28/12/2026. Tem de entrar depois dele. Inclui o `feat/avatares-editor` (PR #60), que pode ser fechado quando este entrar. Migração nova: `0042_pebbles_and_avatars.sql`, testada só na base local e **por aplicar** no Lumina prod. Tem de entrar antes de publicar a app: sem ela a decoração não carrega.
- **Móveis e plantas:** os 52 objetos têm imagem ilustrada, com todas as máscaras. As 16 plantas têm versão verde e murcha e uma máscara da terra. Recortadas com o script do Codex, em `app/tool/decor/`. Pesam 2,7 MB no total.
- **Pedras:** as imagens `pebbles_round` e `pebbles_planter` não vieram. Desenham-se em código, só onde a máscara mostra terra. Na planta comum e na monstera, verdes, mal se notam, porque as folhas tapam quase toda a terra.
- **Avatares, um só modelo:** a receita e a validação são as do editor do PR #60 (`app/lib/domain/models/avatar_*.dart`); a base do Codex dá o desenho em código (`app/lib/shared/avatars/avatar_painter.dart`). Os tipos repetidos e o ecrã de demonstração saíram.
- **Peças ilustradas:** 42 peças, 1 MB, geradas por `app/tool/avatars/preparar_pecas_avatar.py`. Cada uma muda de cor (ADR-062). A silhueta, o rosto e a idade fazem-se deformando as mesmas peças.
- **Peças provisórias:** rastas, franja, careca lateral, bigode, barba cheia, casaco, colete, jardineiras, vestido, sandálias, hijab, turbante, chapéu, brincos, mochila, bengala e aparelhos auditivos não vieram no zip. Foram derivadas de outras peças ou modeladas, e podem ser trocadas por ilustrações com o mesmo nome.
- **Ainda em código:** animais, pose sentada e cadeira de rodas.
- **Na app:** «A minha conta», «O meu avatar e os meus animais». O avatar aparece nos Membros, na Luma e nas tarefas. Quem não criou o seu fica com o desenho de sempre.
- **Correção na Web (vinha do PR #62):** a leitura das imagens usava `ImageDescriptor.width`, que a Web não tem. O erro ficava calado e via-se sempre o desenho em código. Corrigido em `recolor_image.dart`, com um teste que impede o regresso.
- **Correção no editor:** os botões das categorias não tinham nome para o leitor de ecrã.
- **Política de privacidade:** falta juntar os avatares ao texto publicado. Um avatar pode sugerir a aparência, a religião ou uma deficiência, por isso vale a pena dizer que é opcional e quem o vê.
- **Validação local (28/12/2026):** `dart format` e `flutter analyze` limpos, 1673 testes Flutter e 49 ficheiros pgTAP (1364 asserções) sem falhas, com o defeito da `verify_task` assinalado, e `flutter build web` a compilar. A app Web foi aberta no navegador com uma base local: planta, pedras, criar e guardar um avatar, e vê-lo noutra conta. O APK e um telemóvel real ficam por verificar.

## Branch `fix/confirmar-tarefa-sem-responsavel`

- **Defeito:** um membro sem acesso às tarefas dos outros conseguia confirmar, por chamada direta à `verify_task`, uma tarefa que não vê, se ela não tivesse responsável ou se quem a criou já tivesse apagado a conta.
- **Correção:** migração nova `0041_verify_task_unseen.sql`, só na base local. Muda uma condição, o resto da função fica como na `0022`. A app não muda.
- **Número da migração:** a `0038`, a `0039` e a `0040` já estão usadas noutros ramos com PR aberto. A `0041` não depende delas, mas em produção as migrações aplicam-se por ordem de número.
- **Branch a partir de** `feat/pre-1-0-hardening-a11y-e2e-tests` (PR #58), onde o defeito estava assinalado como conhecido. Tem de entrar depois dele.
- **Testes:** `0041_verify_task_unseen.test.sql` (14 asserções) falha antes da correção e passa depois. O caso em `reforco_07_regras.test.sql` deixou de ser um defeito conhecido.
- **Validação local (28/12/2026):** `dart format` e `flutter analyze` limpos, 898 testes Flutter e 46 ficheiros pgTAP (1181 asserções) sem falhas e sem defeitos conhecidos assinalados. Por cima das migrações `0038` a `0040` dos outros ramos: 49 ficheiros e 1323 asserções, sem falhas.

## Branch `claude/trusting-keller-pznpcy` (tema Azul Lumina e escolha do tema, ADR-064)
- **ADR-064 (decisão do Filipe, 28/12/2026):** o Azul Lumina passa a ser o tema de origem da app. O Verde-água, com os valores de sempre, passa a ser a segunda opção. Os dois têm modo claro e modo escuro. A entrada usa sempre o Azul Lumina.
- Branch a partir de `claude/sharp-noether-x1sk5t` (PR #62) a 28/12/2026. Tem de entrar depois dele. Sem migrações novas.
- **Onde se escolhe:** na Conta, cartão «Aparência», com o tema de cor e o modo. A escolha fica guardada só no aparelho (`lumina_color_theme`), à parte do modo.
- **Como juntar um tema:** criar uma `LuminaPalette` clara e uma escura e acrescentar uma linha a `LuminaColorTheme` e ao nome no ARB. Os ecrãs pedem as cores por `context.palette`; um teste impede cores fixas fora dos desenhos.
- **Tons aprovados pelo Filipe (28/12/2026):** as bordas, o texto secundário e os fundos escuros dos Tokens 1.0, e os tons de apoio que faltavam e foram tirados deles (fundos suaves, fundos dos avisos e as divisões que não são quarto, casa de banho, sala ou cozinha). Estão todos em `app/lib/core/theme/azul_lumina_tokens.dart`. A paleta do `CLAUDE.md` passou a indicar os dois temas.
- **Sem alterações:** logótipo, ícone, ecrã de arranque, favicon e cores dos objetos ilustrados. A cor da barra do navegador e do arranque continua a verde até haver logótipo novo.
- **Verde-água comparado com o ramo de origem:** 264 imagens (132 cenários, claro e escuro, a 360 px). Só mudam a entrada, agora azul, e o cartão «Aparência». O resto difere no máximo 1 em 255, por arredondamento do desenho.
- **Foco no editor:** o aro do foco por teclado ganhou uma linha de contraste por dentro, porque a Íris não chegava a 3:1 sobre alguns chãos.
- **Validação local (28/12/2026):** `dart format` e `flutter analyze` limpos, 1552 testes Flutter sem falhas e `flutter build web` a compilar. O pgTAP não foi corrido aqui, porque não há alterações em SQL; corre no CI.

## Branch `claude/sharp-noether-x1sk5t` (mudança de cor e plantas, ADR-062 e ADR-063)
- **ADR-062 (decisão do Filipe, 27/12/2026):** todos os componentes dos avatares e todos os móveis, eletrodomésticos e elementos de decoração permitem mudar de cor, com critério. Cada objeto declara que partes podem mudar de cor. Numa planta a folhagem não muda de cor, mas o vaso pode.
- **ADR-063 (decisão do Filipe, 27/12/2026):** há uma variedade considerável de plantas. Cada planta está murcha ou verde e esplendorosa, e é pequena (jovem), média ou grande. As interações são regar e podar.
- Branch a partir de `feat/personalizacao-espacos` (PR #61) a 27/12/2026. Tem de entrar depois dele. Migração nova: `0040_decor_colors_and_plants.sql`, testada só na base local e **por aplicar** no Lumina prod. Tem de entrar antes de publicar a app: sem ela a decoração não carrega.
- **Motor de cor (`app/lib/shared/recolor/`):** separa a luz da cor (OKLab), troca só a cor da parte com máscara e mantém sombra e brilho. O que está fora da máscara não muda nem um ponto. Serve para móveis e avatares; o editor de avatares não foi alterado.
- **Partes e cores:** os 52 objetos têm pelo menos uma parte. As cores são as 6 da paleta aprovada; a madeira aceita 3 tons de madeira, marfim, verde e petróleo. As listas são iguais na app e na `0040`, com teste.
- **Imagens ilustradas:** a app usa-as assim que existirem em `app/assets/decor/`, pelo nome. Até lá fica o desenho em código, que já muda de cor. Lista em [IMAGENS_GEMINI.md](IMAGENS_GEMINI.md).
- **Plantas:** 16 espécies (a planta e a floreira que já havia, e 14 novas), numa categoria própria. O estado vive em `zone_plants`. A app só escreve `last_care`; um trigger `security invoker` faz o resto. Sem RPC nova nem `SECURITY DEFINER`.
- **Regras por confirmar pelo Filipe:** a planta murcha ao fim de 7 dias sem água; nasce jovem; cresce um tamanho ao ser regada, ainda verde, 14 dias ou mais depois da última mudança de tamanho; regar uma murcha recupera-a; podar baixa um tamanho; todos os membros regam e podam, só admins mudam cores.
- **Validação local (27/12/2026):** `dart format` e `flutter analyze` limpos, 1393 testes Flutter, 48 ficheiros pgTAP (1309 asserções) sem falhas, com o defeito da `verify_task` assinalado, e `flutter build web` a compilar.

## Branch `feat/personalizacao-espacos` (personalização dos espaços, ADR-054)
- **ADR-054 (decisão do Filipe, 27/12/2026):** o primeiro incremento da personalização dos espaços entra na 1.0. Substitui, só neste âmbito, a indicação de não antecipar a personalização e a nota do ROADMAP de que os objetos não teriam esquema novo. Avatares, animais, animação e planta isométrica continuam fora.
- Branch a partir de `feat/prioridades-1-0` (PR #59) a 27/12/2026. Tem de entrar depois dele. Migração nova: `0039_zone_decoration.sql`, testada só na base local e **por aplicar** no Lumina prod.
- **Base de dados:** `zone_styles` e `zone_objects`, com listas fechadas de 8 chãos, 6 cores e 38 objetos, RLS como em `zones` (membros leem, admins escrevem), limites de 20 objetos por divisão e 200 por espaço, e a RPC `save_zone_decoration`, a única que a app usa para gravar.
- **Conflito com `PT409`:** o pedido previa o código `40001` quando outra pessoa alterou a divisão. O PostgREST repete sem fim as RPCs que devolvem `40001`, por isso a função devolve `PT409` (HTTP 409). Nada é alterado, como pedido.
- **Planta:** chão, paredes e objetos desenhados em código. Cada divisão pinta só o seu lado da parede. Sem decoração, a planta fica igual, comparada ponto por ponto a 320, 360 e 1280 px nos dois temas. Se a decoração não carregar, a planta abre na mesma, com aviso.
- **Editor:** `/floorplan/personalizar/:zoneId`, só para admins, a partir do diálogo da divisão. Prévia, desfazer, refazer, guardar uma só vez, falha, conflito e confirmação ao sair (seta, menu lateral, navegador e botão do Android). Tudo se faz por botões de 48 dp; arrastar e o teclado são alternativas.
- **Apagar uma divisão ou trocar de modelo** avisa que a decoração também se perde.
- **Contraste:** sobre o chão escuro por defeito, o contorno de erro usa `#FF9B9F`, porque o `#A02038` pedido não chega a 3:1.
- **Validação local (27/12/2026):** `dart format` e `flutter analyze` limpos, 1340 testes Flutter e 47 ficheiros pgTAP (1255 asserções) sem falhas, com o defeito da `verify_task` assinalado.

## Branch `feat/prioridades-1-0` (prioridades da 1.0 aprovadas a 27/12/2026)
- Branch a partir de `feat/pre-1-0-hardening-a11y-e2e-tests` (PR #58) a 27/12/2026. Tem de entrar depois dele. Migração nova: `0038_invite_space_name.sql`, **por aplicar** no Lumina prod.
- **Correções:** um link de email expirado ou já usado (`otp_expired`) mostra um aviso e diz como pedir outro; com sessão iniciada continua a ir para a app. Ao sair de um espaço, se o saldo não carregar, a confirmação avisa e deixa tentar de novo.
- **Primeiro uso:** criar um espaço abre logo o painel dele. O espaço vazio propõe a planta e o convite a quem é admin. Os estados vazios principais usam `LuminaEmptyState`, com ação quando faz sentido. «Tenho um convite» tem sempre texto.
- **Convite:** o código deixa de aparecer no ecrã do convite. A função `invite_space_name` (`0038`) devolve só o nome do espaço, a quem tem sessão e um convite válido, com as mesmas regras do `accept_invite`. Enquanto a `0038` não estiver aplicada, ou se falhar, fica um texto neutro.
- **Visual:** `dialogTheme`, cabeçalho comum dos diálogos (`LuminaDialogTitle`) e cartão de lista comum (`LuminaItemCard`). Convite, pontos, detalhe da tarefa e regra da Luma com a linguagem da 1.0. Corrigidos os textos cortados no O meu dia, em Membros e nas Despesas, e o menu do painel passa a escurecer o fundo.
- **Web de computador:** conteúdo até 1120 px, duas colunas ou grelha a partir de 1024 px (`lumina_page_list.dart`) e botões do tamanho do texto. `desktop_width_test.dart` percorre todos os ecrãs a 1280 e a 1920 px.
- **Planta:** nomes inteiros nos modelos T2, garagem e armazém, a 320 e a 360 dp, e chão próprio para cada tipo de divisão (`zone_floor.dart`). `floorplan_templates_test.dart` lê os modelos do `0002_floorplan_templates.sql`.
- **Avatares:** o desenho vem sempre do `userId`, em todos os ecrãs. O anel e o ponto especiais do dono em Membros saíram, para o avatar ser igual ao dos outros ecrãs; «Dono» continua escrito.
- **Por decidir:** o mínimo de 6 caracteres da palavra-passe não foi alterado.
- **Validação local (27/12/2026):** `dart format` e `flutter analyze` limpos, 1152 testes Flutter e 46 ficheiros pgTAP (1185 asserções) sem falhas, com o defeito da `verify_task` assinalado.

## Branch `feat/pre-1-0-hardening-a11y-e2e-tests` (endurecimento antes da 1.0)
- Branch a partir do `main` (`99a30d5`) a 27/12/2026, já com o `1c31532`. Sem migrações.
- **Modo escuro e contraste:** todos os ecrãs, diálogos, menus e avisos revistos em claro e em escuro: texto com pelo menos 4,5:1, contornos e ícones com pelo menos 3:1, só com a paleta oficial. O turquesa não é cor de ação sobre fundos claros.
- **Toque:** controlos com 48 dp. As ações de apagar passam para um menu do cartão e pedem confirmação. Exceção registada: a 320 px os dias do calendário têm 40 dp de largura (sete colunas); a data também se escreve à mão no mesmo diálogo.
- **Teclado:** anel de foco visível em toda a app e ordem coerente. O menu lateral percorre-se inteiro antes do conteúdo.
- **Tamanhos:** sem cortes nem transbordos a 320, 360 e 1280 px, com letra a 200% e com a barra do Android.
- **Duplo clique:** cada ação que grava só segue uma vez. Um diálogo a fechar segura o segundo clique, que antes chegava ao ecrã de baixo.
- **Conta:** «Guardar nome» só fica ativo quando o nome muda e não está vazio.
- **Textos corrigidos:** apagar uma zona dizia que as regras da Luma eram removidas, mas ficam apenas sem zona. «Os teus dados» dizia que o ecrã de eliminar a conta não existia.
- **Testes da app:** `hardening_*_test.dart` (108 cenários em 3 tamanhos, em claro e escuro, mais alvos, foco, letra grande e cores) e `e2e_*_test.dart` (fluxos completos com um servidor em memória que segue as regras da base de dados).
- **Testes da base de dados:** 8 ficheiros `reforco_*.test.sql` com 408 asserções novas. Para medir a cobertura, estragaram-se de propósito 1475 regras, uma de cada vez: as que passavam sem ninguém dar por isso baixaram de pelo menos 405 para 113, e essas não têm efeito prático.
- **Defeito encontrado, corrigido na `0041`:** a `verify_task` (`0022`) não tratava bem as tarefas feitas sem responsável quando quem confirma não vê as tarefas dos outros. Gravidade baixa: só entre membros da mesma casa e sem caminho pelos ecrãs da app. Ver a secção do branch `fix/confirmar-tarefa-sem-responsavel`.
- **Validação local (27/12/2026):** `dart format` e `flutter analyze` limpos, 896 testes Flutter e 45 ficheiros pgTAP (1167 asserções) sem falhas, com o defeito acima assinalado.

## Branch `feat/visual-qa-and-sims-r2` (correções de Design QA e upgrades visuais The Sims R2)
- Branch a partir do `main` (`2d3fde9`) a 26/12/2026. Apenas visual/UI, sem migrações e sem alterações de lógica de negócio ou RPCs.
- **Design QA crítico:** Despesas substitui o botão flutuante por botão integrado no cartão de topo (alinhado com Tarefas e Compras, eliminando a sobreposição sobre o valor); menu de 3 pontos ancorado abaixo da barra superior (`PopupMenuPosition.under`) com borda e sombra definidas; Luma coloca Início e Fim lado a lado em 2 colunas com folga inferior acima da navegação.
- **Contraste e entrada:** sublinhado ativo em «O meu dia» usa Verde profundo (`#00796B`) em modo claro (zero `#00BFA6` funcional em fundo claro); metadados secundários em `#4A5D62`; aba ativa da entrada em modo escuro com texto Marfim; «Recuperar palavra-passe» alinhado consistentemente; «Política de privacidade» sempre visível mesmo com aviso de serviço indisponível.
- **Upgrades no espírito The Sims (100% original):** Planta com parede exterior mais firme, divisórias com aberturas de porta, texturas subtis de pavimento (4% a 8%), planta verde na sala, legenda curta e omissão de repetição nome/tipo na lista; `LuminaMemberAvatar` ilustrado com variação determinística na paleta; cartões individuais para convites pendentes e botão «Pontos» etiquetado em Membros; medalhas de pontos `LuminaPointsBadge` em Âmbar, brilho subtil nas barras de progresso, mascote Luma unificada sobre tapete na entrada e grelha compacta 2x2 em «O meu dia».
- **Validação local:** `flutter analyze` sem avisos, `dart format` limpo e `flutter test` **476/476** verdes (6 novos testes de widget em `visual_sims_polish_test.dart`).

## Branch `chore/audit-legal-redirects-status` (auditoria SECURITY DEFINER, páginas legais, `_redirects` e estado)
- Branch a partir do `main` (`49aed10`) a 26/12/2026. Sem migrações e sem alterações SQL.
- **No `main`:** `49aed10` (26/12/2026, PR #51), com as migrações `0001` a `0037`. Depois do PR #43 entraram, por esta ordem, os PRs #44, #45 e #46, o PR #49 (`a1577b5`, testes da `0018` e cancelamento de corridas de CI só em Pull Requests, N2 e N3), o PR #47 (`1386588`, migração `0037`: `settlement_people` e guarda dos materiais em tarefas confirmadas, K1 e K2), o PR #48 (`373b719`, correções da app K1, K3, W6, W8, W9, W10 e W12), o PR #50 (`b635e82`, `CLAUDE.md` e página pública de termos de utilização, R-55) e o PR #51 (`49aed10`, eliminar a conta na app e reenviar o email de confirmação, R-25 e R-54).
- **Lumina prod** (`eyksbutypmiavtmfodsf`): a migração `0037_settlement_people_and_supply_guard` está aplicada, confirmada a 26/12/2026 na tabela de migrações (versão `20261226161445`).
- **Site publicado:** `https://lumina.indole.pt` foi atualizado a 26/12/2026 às 19:37 (hora de Lisboa) com o `main` `49aed10` (PR #51), incluindo `/termos`, eliminar a conta e reenviar a confirmação.
- **Auditoria final `SECURITY DEFINER` (ADR-041), Lumina prod, 26/12/2026, só leitura:** 36 funções `SECURITY DEFINER` no schema `public`, todas conformes, sem falhas. As 36 têm `search_path=public` fixo. Nenhuma dá `EXECUTE` a `public` nem a `anon`. As 14 funções de trigger também não dão `EXECUTE` a `authenticated` (só `postgres` e `service_role`). As outras 22 dão `EXECUTE` a `authenticated`, como é preciso para as RPCs e as políticas RLS. Não há outros schemas criados pelo projeto. As 6 funções `SECURITY DEFINER` dos schemas da plataforma (`storage` 3, `vault` 2, `pgbouncer` 1) também têm `search_path` fixo e não dão `EXECUTE` a `public`, `anon` nem `authenticated`.
- **Páginas `/privacidade` e `/termos`:** «Apagar a conta» passa a indicar «Eliminar conta» em «A minha conta» na app, e o email lumina@indole.pt fica para quem não consegue entrar. A privacidade indica a atualização de 26 de dezembro de 2026.
- **`_redirects`:** sai a linha `/* /index.html 200`, que o Wrangler rejeita com o erro 100324 nos deploys diretos; o modo SPA do Worker já serve esse fallback. Ficam as 4 regras de `/privacidade`, `/privacidade/`, `/termos` e `/termos/`. O teste `privacy_policy_link_test.dart` passa a exigir estas 4 regras e a ausência do fallback.

## Branch `claude/r25-r54-account-delete-and-resend` (eliminar conta e reenviar a confirmação)
- Branch a partir do `main` (`373b719`) a 26/12/2026. Sem migrações.
- **R-25, eliminar a conta:** «Eliminar conta» em «A minha conta» chama a RPC `delete_my_account` (0020), depois de um diálogo que explica o que se apaga e o que fica como «Membro removido». A seguir termina a sessão e volta à entrada. Se a base de dados recusar, a mensagem indica o contacto lumina@indole.pt.
- **R-54, reenviar o email:** o botão aparece na entrada depois do registo e quando o email está por confirmar. Espera 60 segundos entre pedidos, o mesmo mínimo que o Supabase usa por omissão. Os limites de pedidos do servidor passam a ter mensagem própria. A configuração da autenticação do R-54 continua por fazer com o Filipe.
- **Páginas `/privacidade` e `/termos`:** passam a indicar «Eliminar conta» na app, e o email para quem não consegue entrar (ramo `claude/privacidade-eliminar-conta`, com o OK do Filipe a 26/12/2026). Publicar só com uma versão da app que já tenha o botão.
- **Testes:** `account_delete_test.dart` e `auth_resend_test.dart`.

## Branch `fix/gemini-parte-d-lote2` (revisão do Gemini de 26/12: GD-06 a GD-10)
- Branch a partir do `main` (`012cec7`) a 26/12/2026. Sem migrações. Fecha a Parte D; a tabela está no fim do [ROADMAP.md](ROADMAP.md).
- **Base de dados (só testes):** a `0013` fecha com `finish()` e `rollback`; a `0033` exige a mensagem certa e testa que o convite serve à pessoa certa; a `0026` testa UPDATE de não membros e ex-membros em 9 tabelas, com o admin como contraprova.
- **App:** textos que estavam no código passam ao ARB, com singular e plural; o email da conta e os códigos de convite deixam de ser campos de texto para os leitores de ecrã.
- **Testes da app:** `source_scan.dart` lê o código a sério para as auditorias de textos e de tooltips; mais 8 ecrãs na auditoria de acessibilidade; os dados falsos copiam todos os campos e usam uma hora fixa.
- **Configuração:** fundo escuro do arranque da Web igual ao da app (`#101D20`); o Gradle pede 4 GB em vez de 8.

## Branch `feat/privacy-page` (política de privacidade pública)
- Branch a partir do `main` (`43f61e4`) a 25/12/2026. Sem migrações.
- **Página:** `app/web/privacidade.html`, servida em `/privacidade`, com o texto aprovado pelo Filipe a 25/12/2026. Contacto: lumina@indole.pt, reencaminhado pelo Cloudflare.
- **App:** ligação «Política de privacidade» no ecrã de entrada e em «Os teus dados» (`url_launcher` passa a dependência direta). O `index.html` tem a mesma ligação para quem não corre JavaScript.
- **Porquê agora:** o Google exige esta página, com ligação na página inicial, para abrir o login a toda a gente.
- **Testes:** `privacy_policy_link_test.dart` (4).

## Branch `feat/social-login` (entrar com o Google; Spotify preparado)
- Branch a partir do `main` (`c83e3e4`) a 25/12/2026. Fundido pelo PR #35 (`a06c64a`) a 25/12/2026, depois de juntar o `main` com o PR #36. Migração `0035_social_login_profile_name.sql`, aplicada no Lumina prod a 25/12/2026.
- **Decisão do Filipe (25/12/2026, chat do projeto):** só o Google, por agora. O Spotify fica escondido: o nível Personal só deixa entrar 5 pessoas e o Supabase não recebe do Spotify um email verificado.
- **Botões:** a app lê `/auth/v1/settings` e só mostra as contas externas ligadas no Supabase. Ligar ou desligar um fornecedor não pede uma versão nova. Sem resposta, fica só o email.
- **Contas:** um email já confirmado com palavra-passe junta-se à mesma conta ao entrar com o Google. Com o Spotify não se junta: a pessoa vê o aviso para entrar com o email.
- **Perfil (`0035`):** `handle_new_user` passa a usar `full_name` ou `name` quando não há `display_name`.
- **Convites na Web:** o convite vai no endereço de regresso, porque a página recarrega.
- **Testes:** `social_login_test.dart` (9) e `0035_social_login_profile_name.test.sql` (7 asserções). A entrada real com o Google está por testar até haver credenciais.

## Branch `fix/gemini-parte-a` (revisão do Gemini de 25/12: base de dados)
- Branch a partir do `main` (`943eff5`) a 25/12/2026. Fundido pelo PR #32. Migração `0033_cross_space_guards.sql`, aplicada no Lumina dev a 25/12/2026, com autorização do Filipe. Fecha GA-01 a GA-08; a tabela está no fim do [ROADMAP.md](ROADMAP.md).
- **Decisão do Filipe (25/12/2026, chat do projeto):** depois de confirmada, só o admin edita ou apaga uma tarefa. Altera o R-09. Na app, `canDeleteTask` deixa de mostrar o botão a quem criou.
- **Antes de aplicar no dev:** o índice `space_members_one_owner_idx` falha se já houver um espaço com dois owners. Confirmar com `select space_id from space_members where relationship = 'owner' group by 1 having count(*) > 1;`.
- **Diferenças para as correções do Gemini:** o trigger que gerava o código do convite falhava (`gen_random_bytes` fora do `search_path`) e ficou de fora; `conceived_by` não é validado, porque partia a aprovação da Luma.
- **Testes:** `0033_cross_space_guards.test.sql` (25 asserções; 22 falhavam antes da `0033`). As corridas do GA-03 foram testadas à parte, com duas ligações.

## Branch `feat/fix-shopping-buyer` (revisão do Claude de 24/12: quem comprou é sempre do servidor)
- Branch a partir do `main` (`1f8f66a`) a 24/12/2026. Migração `0031_shopping_buyer_guard.sql`, por aplicar no Lumina dev. Sem alterações na app, que só envia `status`.
- **Compras:** o `guard_shopping` recusa (`42501`) escrever `bought_by` ou `bought_at` num update da API, também a um admin. O `shopping_bought` preenche sempre o comprador com quem marcou e limpa os dois campos quando o item deixa de estar comprado.
- **Convites (sem alteração):** quando um admin sai ou é despromovido, continuam a caducar todos os convites pendentes do espaço (S1, `0025`). Limitar aos do próprio foi testado e reabria a falha, porque os admins leem os tokens uns dos outros.
- **Testes:** `0031_shopping_buyer_guard.test.sql` (13 asserções; 5 falhavam antes da `0031`). Os 31 ficheiros pgTAP passam num Postgres 16 local.

## Branch `feat/transfer-ownership` (R-56: passar a posse do espaço)
- Branch empilhado a partir de `feat/wave3-quality-release-readiness` (`aa0745a`, PR #22) a 24/12/2026 (PR #23). Ainda por fundir em `main`; migração `0030_transfer_ownership.sql` por aplicar no Lumina dev, junto com `0022`..`0029`.
- **R-56 (`0030_transfer_ownership.sql`):** nova RPC `public.transfer_ownership(p_space uuid, p_new_owner uuid) returns void`, `SECURITY DEFINER` com `search_path = public`, `EXECUTE` revogado a `public` e `anon` e dado só a `authenticated`. Exige sessão (`28000`), espaço e novo dono não nulos (`22023`), e só o owner atual do espaço passa a posse (`42501` para admin comum, membro comum ou utilizador de outro espaço). Recusa passar a posse a si próprio e a quem não é membro atual, incluindo ex-membros e membros de outros espaços (`22023`).
- **Resultado:** o novo owner fica `relationship = 'owner'` e `role = 'admin'`; o owner antigo fica `relationship = 'other'` (a coluna não aceita nulo e `other` é o valor por omissão) e mantém `role = 'admin'`, pelo que continua a gerir o espaço e, pela decisão 29, já pode sair depois de passar a posse. Alinhado com a decisão 18 (S3) e as decisões 29 e 33.
- **Concorrência:** a função bloqueia primeiro a linha do espaço (`FOR NO KEY UPDATE`) e depois as linhas de `space_members` do espaço por ordem de `user_id` (`FOR UPDATE`), para duas passagens simultâneas correrem em série e nunca ficar 0 ou 2 owners.
- **`guard_owner` inalterado:** a função abre a janela `lumina.owner_handover = 'on'` (Q2, `0020`) só durante as duas atualizações e fecha-a a seguir, como `handle_user_deleted`. A escrita direta de `relationship` pelos clientes continua travada (testado).
- **Inventário `SECURITY DEFINER`:** passam a ser 21 as funções `SECURITY DEFINER` de API/RLS executáveis por `authenticated` (antes 20). O teste `0023_security_definer_hardening.test.sql` foi atualizado de 20 para 21; a migração `0023` não mudou. `export_my_data`, vistas e restantes funções não precisaram de alteração.
- **TDD:** `backend/supabase/tests/0030_transfer_ownership.test.sql` (36 asserções) escrito primeiro; antes da `0030` falhava (20 not ok, função inexistente). Depois da `0030`, os 30 ficheiros pgTAP ficam verdes (569/569 asserções), incluindo `0026_rls_matrix.test.sql`.
- **App (Membros):** `SpaceMembersRepository.transferOwnership({spaceId, newOwnerUserId})` chama a RPC. Para o owner atual, o menu de ações dos outros membros mostra «Passar posse», com confirmação que diz o nome de quem recebe e avisa que deixa de ser o dono do espaço. Depois de confirmar, a lista e a lista de espaços são atualizadas; erros passam por `friendlyErrorMessage`. Textos novos no ARB `pt_PT`. Admin que não é owner e membro comum não veem a ação.
- **Sem alterações visuais** na Luma nem na planta simbólica.

## Branch `feat/wave3-quality-release-readiness` (Onda 3: R-34, R-35, R-39 a R-42, R-44 a R-48, R-50 e R-51)
- Branch empilhado a partir de `feat/wave2b-members-account-flows` (`5bf5f1a`, PR #21) a 24/12/2026 (PR #22). Ainda por fundir em `main`; sem migrações novas (migrações `0022`..`0029` continuam por aplicar no Lumina dev).
- **R-34 (estados core):** ação de criar no estado vazio de despesas e retry sincronizado com saldo/acertos; 9 novos testes em `app/test/empty_states_core_test.dart` cobrindo carregamento (esqueleto), vazio e erro com «Tentar outra vez» em tarefas, compras e despesas.
- **R-35 (estados restantes):** `app/test/empty_states_more_test.dart` cobrindo carregamento, vazio e erro com «Tentar outra vez» em membros, planta, Luma, painéis e convites (sem alterar direção visual da Luma nem da planta).
- **R-39 (auditoria i18n):** `initializeDateFormatting('pt_PT')` em `app/lib/main.dart`, migração para ARB das 3 etiquetas de saldo em `expenses_screen.dart` e teste automático `app/test/i18n_audit_test.dart` que varre `app/lib/` e `app/l10n/app_pt_PT.arb`.
- **R-40 (a11y etiquetas e alvos):** `app/test/a11y_labels_test.dart` valida tooltips em todos os `IconButton` de `lib/` e verifica `androidTapTargetGuideline` (>= 48dp) e `labeledTapTargetGuideline` nos ecrãs principais.
- **R-41 (a11y escala e contraste):** `app/test/a11y_scale_contrast_test.dart` valida zero overflows a 360 dp com `TextScaler.linear(1.5)` e `2.0` nos ecrãs principais (claro e escuro) e `textContrastGuideline`.
- **R-42 (a11y planta simbólica):** alternância para vista em lista acessível (`floorplan-view-toggle`), `Semantics` com nome, tipo e tarefas em aberto por divisão, contraste de texto sobre fundos pastel no tema escuro e `app/test/floorplan_a11y_test.dart`, preservando o desenho visual da planta.
- **R-44 (desempenho das listas):** limites documentados `.order(...).limit(...)` nos repositórios Supabase (200 em tarefas/compras/despesas/acertos, 100 em membros, 50 em pontos), `SliverList.builder` em despesas, `ListView.builder` em pontos e `app/test/perf_lists_test.dart`.
- **R-45 (tamanho do APK):** R8 (`isMinifyEnabled = true`), `isShrinkResources = true` e `proguard-rules.pro` no release Android. Compilação `flutter build apk --release --target-platform android-arm64`: **22 706 445 bytes (21,65 MB)**, SHA-256 `e8de0ac0cca52cadb3927085bfdbcd1e327516587d3fb8b4422cb279ad06ac48`.
- **R-46 (Web URL strategy):** `flutter_web_plugins` com `usePathUrlStrategy()` (import condicional em `app/lib/core/router/url_strategy*.dart`), `base href` configurável e fallbacks SPA `app/web/_redirects` e `app/web/404.html`; `flutter build web --release` verde.
- **R-47 e S19 (CI de build):** workflow atualizado pronto em `docs/ci-build-job-r47.yml` (novo job `Flutter build Web + APK debug` sem segredos nem deploy + versão fixa `v3.8.0` em `supabase/setup-cli`); aplicado ao `.github/workflows/ci.yml` no PR #41, a 26/12/2026.
- **R-48 (convites http):** `--dart-define=WEB_BASE_URL` opcional com validação de esquema (`https://` ou `http://localhost` / `127.0.0.1`), normalização de barra final, exibição/cópia no diálogo de convite e testes em `app/test/space_invites_repository_test.dart`.
- **R-50 (docs release):** criado `docs/RELEASE.md` e atualizado `README.md` (sem segredos nem travessões).
- **R-51 (QA e fumo de rotas):** criada checklist manual `docs/QA.md` (RF-01 a RF-32) e teste de fumo `app/test/routes_smoke_test.dart` que abre todas as 15 rotas de `AppRoutes` sem exceções.
- **R-52 (verificação final 1.0.0+N):** continua pendente até merges em `main`, aplicação de `0022`..`0029` em dev, revisão visual da Luma e planta simbólica (`R-21`, `R-22`, `R-32`, `R-36`..`R-38`), validação no Samsung real (`R-43`) e infra/legal (`R-53`..`R-55`).
- **Validação local:** `flutter gen-l10n` OK, `dart format` sem alterações, `flutter analyze` com 0 issues, **283/283** testes Flutter verdes (+41 novos), `flutter build web --release` verde e APK arm64 release compilado com R8.

## Branch `feat/wave2b-members-account-flows` (Onda 2B: B1, R-16 a R-20, R-23 a R-29)
- Branch empilhado a partir de `feat/wave2a-core-crud` (`a3359cc`, PR #20) a 24/12/2026 (PR #21). Ainda por fundir em `main` e migração `0029` ainda por aplicar no Lumina dev.
- **Alinhamento cliente B1 (0021 / decisão 28):** `canVerifyTask` passa a impedir autoconfirmação por qualquer utilizador, incluindo admin; testes atualizados.
- **R-26 (recuperar palavra-passe):** `AuthRepository` expõe `isPasswordRecovery`, `userEmail` e `updatePassword`; rota `/reset-password` com `ResetPasswordScreen` e redirect automático no evento `passwordRecovery`.
- **R-16 (ranking opt-in):** `SpaceMember` lê `show_in_ranking` e `relationship`; interruptor do próprio no ecrã de membros ligado à RPC `set_my_ranking`.
- **R-17 («Os meus pontos»):** `PointsRepository` + ecrã `/points` com histórico de `points_events`, razões em pt-PT (tarefa feita, bónus a tempo, estorno, ajuste) e total igual ao painel; atalho no cartão de pontos do painel pessoal.
- **R-18 (admin ajusta pontos):** ação só para admin no ecrã de membros com diálogo validado (-10000..10000, diferente de zero, nota obrigatória) ligado à RPC `adjust_points`.
- **R-19 (sair do espaço):** confirmação com aviso de saldo pendente (S4) quando `balanceCents != 0`, mensagem clara para último admin, limpeza do espaço atual e regresso a `/spaces`.
- **R-20 (gerir membros):** promover, despromover e remover membro com confirmação, erro de último admin tratado e proteção do owner (S3).
- **R-23 e S14 (convites):** escolha de papel (`member`/`admin`) ao criar convite, papel visível na lista, revogação de convite pendente e botão «Ir para Espaços» em `InviteScreen` quando há erro (S14).
- **R-24 (gerir espaço):** renomear (1..80) e apagar espaço exigindo o nome exato, disponíveis apenas para o owner (S3), limpando o espaço atual após apagar.
- **R-25 e S9 («A minha conta» + `0029`):** ecrã `/account` com email em leitura, nome editável (1..60), atalho para privacidade e terminar sessão limpando espaço atual; migração `0029_profile_display_name_check.sql` acrescenta check `char_length(btrim(display_name)) between 1 and 60` e alinha `handle_new_user`, com 4 asserções pgTAP em `0029_profile_display_name_check.test.sql`.
- **R-27 (despesa ligada à origem):** `showCreateExpenseDialog` pré-preenche título e passa `shoppingItemId` (atalho em itens comprados) ou `taskId` (atalho no detalhe da tarefa).
- **R-28 (atalhos filtrados do painel):** estatísticas do painel pessoal abrem `/tasks?filter=open|due_soon|overdue` e `/shopping?filter=needed` com chip de filtro ativo e botão para limpar.
- **R-29 (Luma funcional):** apagar regra com confirmação (mantendo tarefas já geradas), pré-visualização local da próxima proposta (7 dias) e estado vazio com os 3 passos, sem mexer na direção visual da Luma.
- Validação local: 29/29 ficheiros pgTAP (533/533 asserções verdes), `dart format` sem alterações (100 ficheiros), `flutter analyze` com 0 issues e **242/242** testes Flutter verdes.

## Branch `feat/wave2a-core-crud` (Onda 2A: R-03, R-33, R-04 a R-12)
- Branch empilhado a partir de `feat/wave1-security-core` (`0a863c7`, PR #19) a 24/12/2026. Ainda por fundir em `main` e migração `0028` ainda por aplicar no Lumina dev.
- **R-03 (relógio injetável e S13):** `clockProvider` em `providers.dart` usado em tarefas, prazo, despesas e Luma; `isTaskOverdue` passa a comparar com a hora exata (S13); migração `0028_luma_propose_lisbon_time.sql` fixa `luma_propose` em `(d + time '20:00') at time zone 'Europe/Lisbon'` com pgTAP em sessão UTC.
- **R-33 (erros globais, mapa pt-PT, M4, S12, S15 e S16):** `installGlobalErrorHandlers` (`FlutterError.onError`, `PlatformDispatcher.instance.onError`, `ErrorWidget.builder`) e `runZonedGuarded` em `main.dart` com `LuminaErrorScreen` amigável; `friendlyErrorMessage` em pt-PT sem `toString()`; M4 (`.select('id')` + `ensureRowUpdated` em updates/deletes de tarefas, compras, membros e despesas); S12 (payloads parciais e bloqueio `_busy` no detalhe da tarefa e nos membros); S15 (`CurrentSpaceNotifier.restore` limpa `state` quando não há espaço gravado); S16 (`PartialRuleSaveException` passa o formulário da Luma a modo editar se falhar a gravação dos membros).
- **R-04 a R-09 (CRUD essencial de tarefas):** cancelar e reabrir cancelada com confirmação e M5 (`canEditTask`) em R-04; começar tarefa (`todo` -> `in_progress`) e voltar atrás em R-05; responsável da tarefa pelo admin na criação e detalhe em R-06; pontos 0..100 pelo admin validados antes da rede em R-07; secção CPE (`conceived_by`, `planned_by`, `executed_by` com suporte a Luma e fallback seguro) em R-08; apagar tarefa (admin ou criador) com confirmação em R-09.
- **R-10 (compras):** editar quantidade (1 a 999 validada), cancelar e apagar (admin ou quem adicionou) com confirmação, respeitando as guardas da `0024` e mostrando quantidade/unidade no subtítulo (decisão 22).
- **R-11 (despesas e acertos, W2 / decisão 31):** apagar despesa só para admin ou quem criou E pagou (`createdBy == userId && paidBy == userId`); apagar acerto só para admin, com confirmação e atualização do saldo (`my_balance`).
- **R-12 (navegação principal):** já resolvido pelo `LuminaScaffold` do Lote 5 (PR #16, `NavigationBar` em mobile com <= 3 ações na barra do painel e `NavigationRail` em desktop); substituído o literal `'Início'` por `t.navHome` no ARB e adicionado teste explícito a 360 dp sem overflow.
- **Validação local:** 28/28 ficheiros pgTAP (**529/529** asserções verdes sobre `0001`..`0028`), `dart format` limpo, `flutter analyze` sem avisos e `flutter test` **224/224** verdes.

## Branch `feat/wave1-security-core` (Onda 1: R-01 k, R-01 j, R-01 l, R-02 e R-49)
- Branch empilhado a partir de `feat/fix-shopping-expense-origin` (`2ca5f3d`, PR #18) a 24/12/2026. Ainda por fundir em `main` e migrações `0025`, `0026` e `0027` ainda por aplicar no Lumina dev.
- **R-01 k (`0025_member_leave_guards.sql`):** S1 (trigger `expire_invites_on_admin_leave` faz caducar convites pendentes quando um admin sai ou é despromovido; `accept_invite` exige que `invited_by` continue admin), S2 (`cleanup_rules_on_leave` limpa `assignee_id` em tarefas abertas/em curso e remove itens de quem saiu nas propostas pendentes da Luma; `luma_approve` filtra também por membros atuais; `validate_task` já validava só quando a coluna muda desde a `0022`) e S5 (`sync_supply_to_shopping` reativa para `needed` e limpa `bought_at`/`bought_by` quando o item estava `bought`). S3/decisão 29 já coberto pela `0017`/`0019`/`0020`; `R-56` (`transfer_ownership`) mantém-se fora conforme `docs/ROADMAP.md`.
- **R-01 j (M6, S11 e B3):** diálogo de acerto em `expenses_screen.dart` deixa de pré-preencher quem/valor quando `members.length != 2` (M6) e fixa o destinatário no próprio para membros comuns (S11); `0015_settlement_guard.test.sql` alargado para 15 testes com os dois casos B3 (`paid_by` e `settlements`).
- **R-01 l (S7):** `normalizeInviteToken` em `space_invites_repository.dart` extrai o código de ligações completas (`com.culturagratis.lumina://invite/...`, `https://.../invite/...`, `/invite/...`), recusa esquemas inválidos e é usado no diálogo «Tenho um convite».
- **R-02 (`0026_rls_matrix_hardening.sql` + `0026_rls_matrix.test.sql`):** matriz RLS de 59 testes cobrindo `anon`, não membro, ex-membro, membro comum, admin e owner em todas as tabelas com escrita direta e `profiles`. A matriz apanhou 144 privilégios de tabela/vista para `anon`, 12 privilégios de escrita direta de `authenticated` em tabelas só por RPC (`points_events`, `expense_shares`, `luma_proposals`, `luma_proposal_items`) e 1 `INSERT` direto em `expenses`, todos revogados na `0026`.
- **R-49 (`0027_export_my_data.sql` + UI em «Os teus dados»):** RPC `public.export_my_data()` em `SECURITY DEFINER` com `search_path = public` e `EXECUTE` só para `authenticated`, botão de exportação e cópia de JSON em `PrivacyScreen` (pt-PT no ARB) e atualização honesta de `docs/PRIVACIDADE_E_TERMOS_RASCUNHO.md`.
- **Validação local:** 27/27 ficheiros pgTAP (**526/526** asserções verdes sobre `0001`..`0027`), `dart format` limpo, `flutter analyze` sem avisos e `flutter test` **198/198** verdes.

## Branch `feat/fix-shopping-expense-origin` (R-01 h: M1, S10, A1 b, M3, B8, V1, S6 e W2)
- Branch a partir de `origin/main` (`4a766cd`) a 24/12/2026. Migração `0024_shopping_expense_origin.sql` (ainda não aplicada no Lumina dev), teste `0024_shopping_expense_origin.test.sql` e ajuste do setup de `0007_dashboards.test.sql` para respeitar S10.
- **Códigos fechados:** M1 (`added_by` forçado/validado para `auth.uid()` e imutável; `source_task_id` e `source_supply_id` bloqueados à escrita manual pela API), S10 (item de compras nasce sempre `needed` sem `bought_at`/`bought_by`), A1 b (`space_id` imutável em `shopping_items`), M3 (já fechado na `0023` como SD-1 e preservado na `0024`), B8 (`expenses.currency = 'EUR'`), V1 (teto de `100000000` cêntimos em `expenses`, `settlements` e `parseEurosToCents`), S6 (pesos do rateio entre `0,01` e `999999,99` com até 2 casas em `create_expense` e `parseShareWeight`) e W2 (`expenses_delete` só admin ou quem criou e pagou; `settlements_delete` só admin).
- **TDD e testes:** antes da `0024`, 20 testes do `0024_shopping_expense_origin.test.sql` falharam sobre `0001`..`0023` (19 `not ok` mais função `guard_shopping` inexistente); depois da `0024`, local **433 de 433** verdes em 24 ficheiros pgTAP (29/29 no `0024`). Flutter: `dart format` limpo, `flutter analyze` sem problemas e `flutter test` **190/190** verdes.

## Segurança da base de dados (Lumina dev, `eu-west-1` Irlanda, UE, a 23/12/2026)
- **19 tabelas** em `public`, todas com RLS ativo.
- **31 funções `SECURITY DEFINER`** em `public`: 19 executáveis por `authenticated` (3 endurecidas no PR #14: `accept_invite`, `create_expense` e `set_my_ranking`; 16 mantidas; 0 revogadas; todas com `search_path=public` e sem `EXECUTE` para `public` e `anon`) e 12 internas ou trigger (sem `EXECUTE` para `public`, `anon` e `authenticated`). Detalhe em [SECURITY_DEFINER_AUDIT.md](SECURITY_DEFINER_AUDIT.md) (PR #14).
- **Aviso `auth_leaked_password_protection`:** a proteção nativa (HaveIBeenPwned) do Supabase só existe no plano Pro ou superior. No plano Free (orçamento zero) o aviso mantém-se; a checklist manual e a alternativa gratuita futura (API k-anonymity SHA-1) estão em [SECURITY_DEFINER_AUDIT.md](SECURITY_DEFINER_AUDIT.md).
- `schema_migrations` em dev: 22 registos (`0001` a `0021` e a entrada histórica `20261103120312 | tasks_shopping_fix`, de 03/11/2026, sem ficheiro próprio). `0022` e `0023` só foram validadas com rollback; aplicam-se depois do merge autorizado.
- **Ramos remotos:** 37 no inventário de 23/12, acima do limite de 30 da decisão 24. Limpeza pendente de autorização explícita do Filipe.

## Branch `feat/security-definer-audit` (Fase 2: auditoria `SECURITY DEFINER`, PR #14)
- Branch a partir de `feat/fix-g1-g2-g3` (`33e0fa7`) a 23/12/2026. Migração `0023_security_definer_hardening.sql` e teste `0023_security_definer_hardening.test.sql`; auditoria em [SECURITY_DEFINER_AUDIT.md](SECURITY_DEFINER_AUDIT.md).
- pgTAP: antes da migração reproduziram-se falhas em `create_expense`, `accept_invite` e `set_my_ranking`; depois, local **404 de 404** em 23 ficheiros. Lumina dev com rollback: 17/17, `schema_migrations` intacto.

## Branch `feat/fix-g1-g2-g3` (Fase 1: achados G1, G2 e G3 da revisão de 23/12/2026)
- Branch a partir de `origin/main` (`e9ebab1`, PR #12 fundido) a 23/12/2026. Migração `0022_delete_account_points_verify.sql`, sem mexer em migrações já aplicadas (`0001` a `0021`).
- **Achados fechados:** G1 (`handle_user_deleted()` solta `assignee_id` e `executed_by` na mesma instrução antes da cascata de `space_members`, e `validate_task()` só valida pertença quando a coluna é inserida ou muda), G2 (`space_dashboard()` soma no `points_total` apenas eventos de membros atuais com `show_in_ranking = true`, mantendo `null` com menos de 3 membros) e G3 (`verify_task()` levanta erro claro `22023` «A tarefa concluída não tem executor, reabre-a» quando `executed_by is null`).
- Testes pgTAP: `0022_delete_account_points_verify.test.sql` (13 testes) e ajuste de 1 asserção em `0007_dashboards.test.sql` (linha 106: `18` -> `10` por G2/B3). Antes da migração falhavam 7 de 13 testes de `0022` (reproduzindo G1, G2 e G3); depois, local **387 de 387** em 22 ficheiros.
- Lumina dev (`oilmnibrvcvppqzpfnyl`): validação transacional com rollback (13/13 `ok` em `0022`), mantendo `schema_migrations` intacto (22 registos; `0022` só se aplica após merge/aprovação).

## Branch `feat/fix-task-points-guards` (R-01 g: guardas em tarefas, pontos e Luma)
- Branch a partir de `feat/fix-delete-account` (`fecb39b`) a 23/12/2026. Migração `0021_task_points_guards.sql`, sem mexer em migrações já aplicadas.
- **Achados fechados:** N2 (prazo vencido só o admin muda; prazo por vencer continua editável), N5 (`conceived_by` só o próprio ou vazio para membro comum; `created_at` sempre `now()` vindo da API), N7 (tarefa de membro comum nasce com 0 pontos; 0 e 10, o valor por defeito da coluna, são aceites e gravados como 0), N8 (`guard_task_insert`, `guard_task_update`, `protect_task_points` e `protect_task_assignment` em SECURITY INVOKER com `current_user not in ('authenticated', 'anon')`; comentário errado da 0011 corrigido com `comment on function`), M2 (`adjust_points`: só membros do espaço, valor entre -10000 e 10000 sem ser 0, nota obrigatória), M7 com S8 (`luma_propose`: período de 1 a 31 dias, sem sobrepor propostas aprovadas, recusa com outra pendente no espaço), B1 da revisão de 14/12 (`validate_task` limpa `executed_by` e `completed_at` sempre que `status <> 'done'`), B1 da auditoria de 10/12 (decisão 28: ninguém confirma a própria tarefa, nem o admin; quem confirma tem de ver a tarefa), B3 (`points_total` `null` com menos de 3 membros), A3 b (nem o admin cria tarefa já confirmada) e W3 (decisão 32: reabrir tarefa confirmada só o admin; concluir tarefa com responsável só o responsável ou o admin).
- Testes antigos atualizados: 0011 (a tarefa do membro nasce com 0 pontos), 0012 (o membro comum já não reabre a confirmada, o admin reabre; +1 teste, 23) e 0004 (é o admin que reabre a confirmada).
- pgTAP `0021_task_points_guards.test.sql` (34 testes). Antes da migração falhavam 21 de 34 (e o 0011 n.º 8 e o 0012 n.º 15 já atualizados), `/workspace/lumina-work/r01g/pre-fix-tap.txt`; depois, local **374 de 374** em 21 ficheiros (`/workspace/lumina-work/r01g/tap.txt`).
- Lumina dev (`oilmnibrvcvppqzpfnyl`): migração `0021_task_points_guards` aplicada; com rollback, 0021 34/34, 0011 14/14, 0012 23/23, 0006 21/21, 0004 25/25 e 0003 20/20 (`/workspace/lumina-work/r01g/dev-tap.txt`).
- App: `SpaceDashboard.pointsTotal` passa a `int?` e o painel do espaço esconde a linha «Pontos do espaço» quando vem `null` (B3); no ecrã da Luma, «Pedir proposta» fica desligado com uma proposta pendente e aparece «Já tens uma proposta pendente. Aprova-a ou rejeita-a antes de pedires outra.» (S8). Ecrãs de tarefas sem mudanças (os erros do N7, B1 e W3 chegam pelo erro genérico que já existe). Testes novos: «B3: sem total de pontos com menos de 3 membros» e «S8: com uma proposta pendente o Propor fica desligado». `dart format` limpo, `flutter analyze` sem problemas, `flutter test` 169 verdes.
- APK `/workspace/lumina-work/apk/lumina-dev-2026-12-23.apk` (arm64-v8a, 20 697 622 bytes) e web preview em `/workspace/lumina-work/web-preview` servido em `http://127.0.0.1:8080` (200).

## Revisão do Claude de 22/12/2026 (vista a 23/12/2026)
- **F1:** já fechado no PR #11 (`feat/fix-delete-space`).
- **F2 (baixa), confirmado com SQL local a 23/12:** um admin convidado muda `spaces.created_by` para si (`spaces_update` só pede `is_admin(id)`). Não corrigido na 0021; registado no ROADMAP (R-02 ou migração pequena).
- **F3 (baixa), confirmado:** o `0019_delete_space.test.sql` só conta 4 das 12 tabelas (`spaces`, `space_members`, `tasks`, `expenses`). Registado no ROADMAP (R-02).
- **Q2:** já fechado na 0020.

## Branch `feat/fix-delete-account` (R-01 f, parte 2: apagar a conta, passagem automática de posse e Q2)
- Branch a partir do `main` (`00dff5f`) a 22/12/2026 (23h40, hora de Lisboa). Fecha o **R-01 f** por completo.
- **P2 (decisão 29 e pendente 30), decisão 8 e Q2 confirmados e fechados neste ramo (migração `0020_delete_account.sql`).**
  - `space_members.added_by` (nullable, `on delete set null`) preenchido por `accept_invite` com `inv.invited_by`.
  - Revistas todas as chaves estrangeiras para `auth.users(id)` sem `on delete`: colunas de autoria/referência (`spaces.created_by`, `space_invites.invited_by`, `tasks.created_by` com remoção de `created_by_or_rule`, `points_events.created_by`, `task_rules.conceived_by`, `luma_proposals.reviewed_by`, `luma_proposal_items.assignee_id`, `expenses.created_by`, `settlements.created_by`) passam a `on delete set null`; colunas contabilísticas (`expenses.paid_by`, `expense_shares.user_id`, `settlements.from_user`, `settlements.to_user`) deixam de ter FK para `auth.users` para manter o `uuid` opaco e a PK de `expense_shares` quando a conta é apagada (os novos movimentos continuam validados em `create_expense` e `settlements_insert`).
  - **Q2 fechado:** `guard_owner` (sem SECURITY DEFINER, `search_path = public`, sem EXECUTE para public/anon/authenticated) deixa de depender de `auth.uid() is null` para funções SECURITY DEFINER e aceita a GUC local `lumina.owner_handover = 'on'` apenas quando `current_user not in ('authenticated', 'anon')`, impedindo forja por utilizadores autenticados.
  - Trigger `on_auth_user_deleted` (`BEFORE DELETE ON auth.users`) -> `handle_user_deleted()` (SECURITY DEFINER, `search_path = public`, sem EXECUTE para public/anon/authenticated): desativa regras fixas da Luma atribuídas ao utilizador, passa a posse ao primeiro membro atual adicionado pelo owner (`added_by = old.id`, por `joined_at`), ou ao seguinte se o anterior já saiu, ou ao membro atual mais antigo se não restar ninguém adicionado pelo owner (quem recebe fica também `role = 'admin'`), ou apaga o espaço se não restar mais ninguém; limpa `added_by = null` ainda dentro da janela protegida.
  - RPC `delete_my_account()` (SECURITY DEFINER, `search_path = public`, EXECUTE só para `authenticated`): apaga o próprio utilizador em `auth.users` com sessão ativa (`auth.uid()`), disparando `on_auth_user_deleted` e todas as cascatas (perfil, pontos, linha de membro).
  - `space_dashboard(p_space)`: nos saldos (`balances`), utilizadores sem perfil (`p.id is null`) aparecem como `Membro removido` e os saldos continuam a fechar a zero.
- pgTAP `0020_delete_account.test.sql` (15 testes). Antes da migração falhava (0/15, `/workspace/lumina-work/r01f2/pre-fix-tap.txt`); depois, local **339 de 339** em 20 ficheiros (`/workspace/lumina-work/r01f2/tap.txt`).
- Lumina dev (`oilmnibrvcvppqzpfnyl`): migração `0020_delete_account` aplicada; com rollback, 0020 15/15, 0019 13/13, 0017 8/8, 0010 6/6, 0009 12/12 e 0001 20/20.
- App sem mudanças visuais: `dart format` limpo, `flutter analyze` sem problemas, `flutter test` 167 verdes. Sem APK nem web preview novos.

## Branch `feat/fix-delete-space` (R-01 f, parte 1: apagar o espaço e a linha do owner)
- Branch a partir do `feat/fix-exmember-delete` (`08ede6a`, topo registado, ainda por fundir) a 22/12/2026.
- **A1 (apagar o espaço), confirmado e fechado neste ramo (commit no topo do ramo).** `delete from spaces` pelo owner falhava com «O espaço precisa de pelo menos um admin» (cascata em `space_members`). Migração `0019_delete_space.sql`: `spaces_delete` só para quem tem `relationship = 'owner'` (decisão 18, pendente 23 opção A); `ensure_admin_left` e `guard_owner` deixam passar as linhas quando o espaço já foi apagado; ambas sem EXECUTE para public, anon e authenticated, `search_path` fixo, sem SECURITY DEFINER.
- **Q3 confirmado e fechado:** antes, o admin convidado a apagar o espaço levava 42501 (do `guard_owner`, na cascata); agora apaga 0 linhas sem erro.
- **Q1 e W4 confirmados e fechados:** o owner conseguia despromover-se (`role = 'member'`) e largar a posse (`relationship = 'tenant'`) havendo outro admin; agora leva 42501.
- **Decisão 29 (sair):** o owner já não sai do espaço sem passar a posse (42501 havendo outro admin; sem outro admin fica a mensagem de sempre do último admin). A passagem de posse é o R-56.
- **Q4:** acrescentados «O owner não promove outra pessoa a owner» e «A linha do owner fica admin e owner».
- pgTAP `0019_delete_space.test.sql` (13 testes). Antes da migração falhavam 9 de 13, local e no Lumina dev (`/workspace/lumina-work/r01f/pre-fix-tap.txt` e `pre-fix-dev-tap.txt`); depois, local 324 de 324 em 19 ficheiros.
- Lumina dev: migração `0019_delete_space` aplicada; com rollback, 0019 13/13, 0018 9/9, 0017 8/8, 0001 20/20, 0009 12/12.
- App sem mudanças: dart format limpo, flutter analyze sem problemas, flutter test 167 verdes. Sem APK nem web novos.
- Falta no R-01 f (parte 2): apagar a conta (decisão 8 e passagem automática da posse da decisão 29) e o Q2 (bypass por `auth.uid()` nulo dentro de funções SECURITY DEFINER).

## Relatórios e decisões novos no Drive (vistos a 22/12/2026)
- «[GROK] Lumina · Registo de decisões» (mudado a 21/12, 11:02): ADR-015 corrigido, vale a decisão 29, confirmada pelo Filipe a 21/12. Fecha a pendente 33.
- «[GROK] Lumina · Resumo semanal 2026-12-21» e «[GROK] Lumina · Vigia técnica» (22/12): documentos do próprio Grok, sem achados novos para a fila.
- Pendentes 31 (W2) e 32 (W3) continuam à espera do Filipe.

## Branch `feat/fix-exmember-delete` (W1 da auditoria do Claude de 20/12, ex-membro apaga o que criou)
- Branch a partir do `main` (`d89dc93`) a 21/12/2026. Correção alta que passou à frente do R-01 f.
- **W1 (alta), confirmado e fechado no commit `216659f`.** As políticas `tasks_delete`, `shopping_delete`, `expenses_delete` e `settlements_delete` só pediam «fui eu que criei»; um ex-membro com um DELETE sem filtro apagava tudo o que tinha criado. Migração `0018_exmember_delete.sql`: `is_member(space_id)` nas quatro políticas e, por defesa, no using de `tasks_update` e `expenses_update`. Sem funções novas.
- pgTAP `0018_exmember_delete.test.sql` (9 testes, nomes da auditoria). Antes da migração falhavam o 2, 4, 5 e 6, local e no Lumina dev (`/workspace/lumina-work/w1/pre-fix-tap.txt`); depois, local 311 de 311 em 18 ficheiros.
- Lumina dev: migração `0018_exmember_delete` aplicada; com rollback, 0018 9/9, 0017 8/8, 0001 20/20.
- App sem mudanças: dart format limpo, flutter analyze sem problemas, flutter test 167 verdes. Sem APK nem web novos (nada visível mudou).

## Relatórios e decisões novos no Drive (vistos a 21/12/2026)
- «[CLAUDE] Lumina auditoria 2026-12-20» («06 · Relatórios e Estado», sobre o `dd8c699`): W1 alta, confirmado com teste e fechado acima. W2 e W3 (médias, precisam de decisão) nas pendentes 31 e 32. W4 (média) junta-se ao Q1 no R-01 f. W5 (média, app, lista de espaços da conta anterior) e W6 a W12 (baixas e cosmético) lidos, ainda não confirmados com teste; ficam por mapear para itens (W7 com o V1 no R-01 h, W9 com o W3 no R-01 g, W11 com o S10 no R-01 h). Sem falsos positivos até agora.
- «[CLAUDE] Lumina revisão 2026-12-20» (Caixa de Troca): Q1 a Q4 (médias e baixas), lidos e não reconfirmados; entram no R-01 f, como o Claude pede.
- «[GROK] Lumina · Registo de decisões» («00 · Governação e Decisões», 20/12, 17:06): ADR-015 diz opção B para o P2, diferente da decisão 29 do chat (19:01). Pendente 33 para o Filipe confirmar.
- «Caixa de Troca · LUM · Lumina» (nova, 20/12): sem entradas.

## Branch `feat/roadmap-auditoria-20-12` (incremento só de documentação, auditoria do Claude de 10/12 revista a 20/12/2026)
- Branch a partir de `feat/fix-owner-guard` (`dd8c699`). Feito pelo Claude a pedido do Filipe no chat do projeto a 20/12/2026. Só muda `docs/ROADMAP.md` e `docs/STATUS.md`; sem código, sem migrações e sem alterações no Supabase.
- Os testes da auditoria (`0011_auditoria_seguranca`, 16 asserts, e `0012_auditoria_extra`) correram num Postgres 16 local com as migrações 0001 a 0017 e o seed `0002_floorplan_templates`: os 17 ficheiros pgTAP do repo passam todos (302); dos testes da auditoria ainda falham o A1 das compras, o email do convite, apagar espaço (R-01 f) e tarefas de quem saiu (R-01 k), e no complementar B1, B3, A3 b, B4/B5/B6 (já no R-01 g e R-01 h) e a Luma com quem saiu (R-01 k).
- Lacunas sem item, agora na fila: B1 (decisão 28), B3 e A3 b no R-01 g; A1 b (`space_id` de compras) no R-01 h. Mapa completo em «Achados das auditorias do Claude ainda sem item próprio».
- **Acertos, resolvido a 20/12/2026:** no chat do projeto, a 13/12, o Filipe tinha escolhido «acerto pendente com confirmação de quem recebe»; a 20/12 confirmou que vale a decisão 16 (só quem recebe, ou um admin, regista), já feita na 0015. Nada a mudar.
- **Decisão 29 (20/12/2026, 19:01):** posse do espaço quando o owner sai ou apaga a conta. Fecha a pendente 27 e desbloqueia a parte de apagar a conta do R-01 f. Para isso é preciso guardar quem adicionou cada membro e fazer o R-56 antes do R-19. Pendente 30 decidida a 20/12: se não restar ninguém adicionado pelo owner, a posse passa ao membro mais antigo; sem ninguém, o espaço é apagado.
- **Pendentes 23 e 24 (20/12/2026, 19:05), ambas opção A:** o R-01 f faz já `spaces_delete` só do owner; a fusão no `main` é antecipada e fica com o Filipe. O limite de ramos passa de 15 para 30 (19:06). Depois da fusão, a rotina parte do `main` (atualizar esta secção «Ramo de topo» nessa altura).
- **Fusão no main feita a 20/12/2026** pelo Claude, a pedido do Filipe no chat: merge commit da cadeia inteira (até `b58ba36`, CI verde no último commit de código `dd8c699`) e merge commit do `infra/github-pro-2026-12-12` (`8bcafbd`, só `.github/`), sem conflitos; `feat/shopping` fica de fora (apagado a 14/12). Os ramos da cadeia ficam no GitHub como histórico.
- Migrações propostas pelo Claude a 13/12 (`0011_security_fixes_lote1` a `0013_security_fixes_lote3`, na pasta do projeto) **não entram no repo**: colidem com as 0011 a 0017 que já estão na cadeia. Ficam só como referência para os itens acima.

## Branch `feat/fix-owner-guard` (P1 da revisão do Claude de 16/12, posse do espaço)
- Branch a partir de `feat/fix-profile-columns` (`f4eeb05`) a 20/12/2026. Correção alta que passou à frente do R-01 f.
- **P1 (alta), confirmado e fechado.** Um admin convidado fazia-se owner com um update à própria linha, ou criava um convite com `relationship = 'owner'`. Com o R-01 f a dar o delete ao owner, apagava o espaço. Migração `0017_owner_guard.sql`: os convites deixam de poder ser owner (`invite_not_owner`) e o trigger `guard_owner` (sem SECURITY DEFINER, `search_path` fixo, sem EXECUTE para public, anon e authenticated) só deixa o próprio mexer ou remover a linha do owner e impede promover alguém a owner. Antecipa a parte do S3 (decisão 18) que estava no R-01 k.
- pgTAP `0017_owner_guard.test.sql` (8 testes, nomes da revisão). Antes da migração falhavam o 1, 2, 3, 4, 6 e 8 (`/workspace/lumina-work/p1/pre-fix-tap.txt`); depois, local 302 de 302 em 17 ficheiros.
- Lumina dev: sem espaços com mais de um owner nem convites owner antes de aplicar; migração `0017_owner_guard` aplicada; com rollback, 0017 8/8, 0016 16/16, 0001 20/20, 0009 12/12.
- App sem mudanças (não usa `relationship`): dart format limpo, flutter analyze sem problemas, flutter test 167 verdes. Sem APK nem web novos (nada visível mudou).
- Nota: o owner a apagar o espaço em cascata não é travado pelo `guard_owner` (a linha do owner é dele); o A1 continua no R-01 f.

## Revisão do Claude de 16/12/2026 (vista a 20/12/2026)
- «[CLAUDE] Lumina revisão 2026-12-16» (Caixa de Troca, sobre o `f4eeb05`). Confirma A3 e N4 fechados.
  - **P1** (alta): confirmado com teste e fechado no `feat/fix-owner-guard`.
  - **P2** (média, de desenho, só existe depois do R-01 f): se o owner apagar a conta ou sair, o espaço fica sem dono e ninguém o apaga. Não testável hoje. Decisão pendente 27 do ROADMAP.
  - Sem falsos positivos.
- «00 · Governação e Decisões» e «06 · Relatórios e Estado»: nada novo desde 14/12. Outro ficheiro novo: «[GROK] Lumina · Concorrentes 2026-12-16» (pesquisa; não muda a fila sem a folha de propostas e o OK do Filipe).

## Branch `feat/roadmap-decisoes` (incremento só de documentação, decisões do Filipe de 13/12 e 14/12/2026)
- Branch a partir de `feat/fix-reopen-executor` (`769bccb`). Pedido do Filipe no chat a 14/12/2026. Só muda `docs/ROADMAP.md`, `docs/STATUS.md` e `docs/estrutura.md`; sem código, sem migrações e sem alterações no Supabase.
- Documentos lidos antes de mexer:
  - «[CLAUDE] Lumina_DECISOES_Filipe_2026-12-13_v2.md» (Caixa de Troca, agora com o nome «[SUBSTITUÍDO pela v3 de 2026-12-13] ...»): 8 decisões.
  - «[CLAUDE] Lumina_DECISOES_Filipe_2026-12-14» («00 · Governação e Decisões»): 2 decisões, S3 e S4, ambas opção A.
  - «[CLAUDE] Lumina auditoria 2026-12-13 (semanal)» («06 · Relatórios e Estado»): achados S1 a S21.
  - A lista do Filipe no chat de 14/12/2026, que prevalece quando há diferença. A v3 de 13/12 não foi usada como fonte, porque o Filipe apontou a v2.
- Decisões registadas no ROADMAP:
  - 14 (N2): opção A, prazo vencido só o admin muda. Vai para o R-01 g; o R-01 i fica absorvido.
  - 15 (N7): tarefas de membro comum nascem com 0 pontos. Vai para o R-01 g.
  - 16 (C2): opção A, regista o acerto só quem recebe, ou um admin. Item novo C2.
  - 19 (S4, 14/12): opção A, na regra do C2 o outro lado pode ser membro atual ou alguém que já teve movimentos no espaço (linha em `expenses`, `expense_shares` ou `settlements`). O R-19 avisa quem sai com saldo diferente de zero.
  - 18 (S3, 14/12): opção A, a linha com `relationship = 'owner'` só é removida, despromovida ou mudada pelo próprio; só o owner apaga o espaço. Vai para o R-01 k. Passar a posse fica para depois, item novo R-56 (`transfer_ownership`).
  - 8 (apagar a conta, 13/12): apaga o pessoal e deixa as despesas e os acertos com «membro removido». Vai junto com o R-01 f.
  - 17 (V1): teto de 100000000 cêntimos em despesas e acertos, na base de dados e no formulário. Vai para o R-01 h.
  - 11 (fusão no main): logo a seguir ao R-02, com o ramo `infra/github-pro-2026-12-12` e sem o `feat/shopping`. Feita pelo Filipe.
  - Itens novos: R-53 (projeto Supabase de produção, bloqueado pela decisão 21), R-54 (autenticação com confirmação de email obrigatória e estado «conta por confirmar» na app), R-55 (política de privacidade e termos).
- Fila reordenada: 1 R-01 d (feito, `769bccb`, A2 e N3); 2 C2 com S4; 3 R-01 e; 4 R-01 f com apagar a conta; 5 R-01 g (N2, N5, N7, M2, M7 com S8, N8); 6 R-01 h (M1 com S10, M3, B8, V1, peso do S6); 7 R-01 k (S1, S2, S3, S5); 8 R-01 j com S11; 9 R-02 com a coluna «ex-membro»; 10 fusão no main (Filipe); 11 R-53, R-54, R-55; 12 R-03, R-47, R-33, R-26; 13 R-04 a R-12, depois R-19, R-20, R-23, R-24; 14 o resto, com R-01 l (S7), R-30, R-31 e R-36 onde estavam e o R-56 no fim. O próximo item é o C2.
- Mapa dos achados da auditoria semanal: S1, S2, S3, S5 no R-01 k; S4 no C2 (aviso no R-19); S6 e S10 no R-01 h; S7 no R-01 l; S8 no R-01 g; S9 no R-25; S11 no R-01 j; S12, S15 e S16 no R-33; S13 no R-03; S14 no R-23; S17, S18 e S20 no R-21; S19 no R-47; S21 na decisão pendente 22 e no item da fusão.
- Contrato da rotina: acrescentadas as regras para cada correção de segurança (primeiro o pgTAP que reproduz a falha, depois a migração `00NN`, testes existentes verdes; nomes de testes do relatório; `SECURITY DEFINER` só quando preciso, `search_path` fixo, sem `EXECUTE` para `public` e `anon`; funções de trigger sem `EXECUTE` para `authenticated`; STATUS diz o achado fechado e o commit) e onde estão as decisões e auditorias no Drive («00 · Governação e Decisões» `1WbOMIDXEboslQRx7JirfmoCa_9Vj4yhq`, «06 · Relatórios e Estado» `1mX_sIatV2zEBBt2U-80IwT3nWXI_UUYw`; ficheiros anteriores a 14/12 na Caixa de Troca continuam válidos).
- `docs/estrutura.md`: saiu a pasta `functions/` (luma-distribute, expense-split, shopping-sync), que não existe; `docs/decisions/`, que também não existe, passou a `docs/` com o conteúdo real; acrescentadas as pastas `startup/` e `privacy/`.
- Diferenças entre os documentos:
  - A v2 diz «os dois lados de um acerto têm de ser membros»; o S4 de 14/12 alarga a quem já teve movimentos no espaço.
  - A v2 punha o C2 em sexto lugar e o N2 no R-01 i; a ordem do Filipe põe o C2 a seguir ao R-01 d e o N2 no R-01 g.
  - A v3 diz que a fusão é «já», até à 0013, com limite de 15 ramos; a lista do Filipe põe a fusão a seguir ao R-02 e não fala do limite.
  - A v3 diz que a produção é um segundo projeto gratuito; a v2 diz pago; o Filipe manda deixar o orçamento por confirmar.
  - A v3 diz apagar o `feat/shopping`; o Filipe manda deixar por confirmar.
  - A v3 põe a proteção do owner (S3) no R-01 e; a decisão de 14/12 e a lista põem-na no R-01 k.
  - A v3 fala de distribuição da app e da taxa da Play (decisão 11 da v3) e de quem escreve a política de privacidade (o Grok). Não foram confirmadas no chat e não entraram.
- Por confirmar (decisões pendentes 21 e 22): orçamento do projeto de produção (a decisão 7, Supabase pago, contra a regra «orçamento zero», que fica como está) e apagar ou manter o ramo `feat/shopping`.
- Achados fechados neste ramo: nenhum (só documentação).
- Testes: `dart format --set-exit-if-changed` sem alterações, `flutter analyze` sem problemas, `flutter test` 167/167.

## Branch `feat/roadmap-decisoes-2` (só documentação, decisões 21 e 22)
- Branch a partir de `feat/roadmap-decisoes` (`92a3506`). Decisões do Filipe no chat a 14/12/2026, 22:49 (hora de Lisboa). Só muda `docs/ROADMAP.md` e `docs/STATUS.md`.
- **Decisão 21, decidida:** o Supabase fica gratuito até a app estar pronta. Até lá não há gastos de qualquer tipo; só depois se reavalia. A regra «orçamento zero» mantém-se e a decisão 7 de 13/12 (projeto pago) fica substituída. O R-53 usa o plano gratuito. O plano gratuito permite 2 projetos ativos; a 14/12/2026 estão ativos o `Lumina dev` e o «Cultura Grátis Lisboa», e o «CGL Ensaio SQL» está em pausa, por isso criar o projeto de produção precisa de um lugar livre. Não se criou nenhum projeto nem se pôs nenhum em pausa; isso precisa do OK do Filipe no chat.
- **Decisão 22, decidida:** o Filipe autorizou apagar o `feat/shopping` se tivesse sido substituído por um ramo parecido de compras.
  - Origem: `origin/feat/shopping` @ `5ed3e4b99afc0b25bddea0c70238e0b2ad25d0f0`, 2 commits próprios (`46a3ef1` «lista de compras (criar pelo nome e marcar comprada)» e `5ed3e4b` «evita o lint use_null_aware_elements no payload de compras»), de 29/11/2026.
  - Base comum: com a `main` é `b16435a`; com o topo `feat/roadmap-decisoes` e com o `feat/shopping-list` é `0b9affe`. O `feat/shopping-list` (`a6fa483`) é irmão e está na cadeia.
  - `git cherry` contra o topo e contra o `feat/shopping-list`: os 2 commits aparecem como `+` (patch diferente), porque a implementação foi reescrita.
  - Conteúdo: 10 ficheiros, todos da app (lista de compras, repositório, modelo, textos, testes) e `docs/STATUS.md`; nenhuma migração nem SQL.
  - Comparação com a cadeia: a mesma funcionalidade (criar pelo nome, marcar comprado, secções Por comprar, Comprados e Cancelados, estados de carga, erro e vazio). A cadeia acrescenta a ligação à tarefa de origem, a atualização dos painéis e mais testes. Única diferença a favor do `feat/shopping`: o subtítulo com quantidade e unidade (`shoppingQuantityLabel`), anotado no R-10.
  - Conclusão: substituído pelo `feat/shopping-list`.
  - Cópia de segurança: `/workspace/lumina-work/backups/feat-shopping-5ed3e4b.bundle` (verificado com `git bundle verify`), ponta `5ed3e4b99afc0b25bddea0c70238e0b2ad25d0f0`, também em `feat-shopping-5ed3e4b.sha`.
  - Ramo remoto apagado com `git push origin --delete feat/shopping`; `git ls-remote` já não o mostra. O `feat/shopping-list` continua.
- Item «Fusão no main» atualizado: sem o `feat/shopping`, que já foi apagado.
- Achados fechados neste ramo: nenhum (só documentação). S21 (ramo órfão) deixa de se aplicar, porque o ramo foi apagado.

## Branch `feat/fix-settlements-c2` (C2 com o S4, quem regista um acerto)
- Branch a partir de `feat/roadmap-decisoes-2` (`30639a3`). Item 2 da fila. Fecha o **C2** (crítico, auditoria do Claude de 10/12/2026) com a decisão 16 (13/12, opção A) e o **S4** (auditoria semanal de 13/12) com a decisão 19 (14/12, opção A).
- Reproduzido antes da correção (Postgres local com 0001 a 0014, pgTAP novo): 6 dos 13 testes falhavam e a transação abortava no fim (a função nova ainda não existia). Quem deve registou o próprio pagamento; quem recebe registou um «pagamento» de alguém que nunca foi do espaço; o admin registou um acerto para alguém de fora; um ex-membro sem movimentos entrou num acerto; o saldo de C ficou em -600 em vez de 0. Captura em `/workspace/lumina-work/c2/pre-fix-tap.txt` (fora do repo).
- Migração `backend/supabase/migrations/0015_settlement_guard.sql`:
  - Função `belongs_or_belonged(p_space, p_user)`: verdadeiro se a pessoa é membro atual ou já teve movimentos no espaço (pagou uma despesa, tem parte numa despesa, ou está num acerto). `SECURITY DEFINER` porque a política corre com a RLS de quem insere e um membro sem `can_see_expenses` não vê os movimentos dos outros; `search_path=public`; sem `EXECUTE` para `public` e `anon`, só `authenticated`. Só responde a membros do espaço (`is_member(p_space) and ...`), para ninguém de fora sondar quem lá teve movimentos. Quem só criou uma despesa sem a pagar nem ter parte nela não conta como movimento.
  - Política `settlements_insert` nova: membro do espaço, `created_by = auth.uid()`, `to_user = auth.uid()` ou admin, e os dois lados passam a `belongs_or_belonged`. Sem estado nem ecrã novo.
- pgTAP `backend/supabase/tests/0015_settlement_guard.test.sql` (plan 13), com os nomes do ROADMAP e da revisão do Claude: «Quem deve não regista o próprio pagamento», «Acerto com não membro recusado», «Admin não regista acerto com quem não é do espaço», «Quem recebe regista o acerto», «Admin regista um acerto entre dois membros», «Ninguém regista um acerto em nome de outra pessoa», «Ex-membro sem movimentos recusado», «Quem recebe regista o acerto de um ex-membro com movimentos», «O saldo de C fecha com os acertos», «Acerto com quem nunca foi membro continua recusado», «Ex-membro não regista acertos», «Quem não é do espaço não sonda os movimentos» e os privilégios da função. «Quem recebe regista o acerto de um ex-membro com movimentos» já passava antes (quem recebe já podia), os outros casos de recusa falhavam.
- `0005_rls_expenses.test.sql`: o acerto de 320 € passa a ser registado por A (quem recebe) em vez de B (quem deve); os mesmos 22 testes e os mesmos saldos.
- App: sem mudança neste ramo. O diálogo de acerto pré-preenche «de» = o próprio quando a pessoa deve, e isso agora dá o erro genérico a um membro comum. Fica para o R-01 j (S11), como o ROADMAP já previa.
- Testes: Postgres local com 0001 a 0015, pgTAP 278/278 (0001 a 0014 com 265, 0015 com 13). Lumina dev: 0015 aplicada a 15/12/2026, pgTAP 0005 22/22, 0009 12/12, 0013 22/22 e 0015 13/13 (69, captura TAP com rollback). `dart format` sem alterações, `flutter analyze` sem problemas, `flutter test` 167/167.
- Achados fechados: **C2** e **S4** (commit deste ramo, ver `git log feat/fix-settlements-c2`).
- Sem alteração visível na app, por isso não há APK novo.

## Branch `feat/fix-profile-columns` (R-01 e: A3 e N4, colunas do perfil e da linha de membro)
- Branch a partir de `feat/fix-settlements-c2` (`f71f08e`). Item 3 da fila. Fecha o **A3** (alta, auditorias do Claude de 10/12 e 13/12/2026) e o **N4** (alta, auditoria de 13/12/2026).
- Reproduzido antes da correção (Postgres local com 0001 a 0015, pgTAP novo): 9 dos 16 testes falhavam e o último abortava (a `my_profile()` ainda não existia). C leu a data de nascimento e o género de B; o admin trocou o `user_id` de C pelo de D e D entrou no espaço sem convite; `authenticated` tinha UPDATE em `user_id`, `space_id`, `joined_at` e `show_in_ranking`. Captura em `/workspace/lumina-work/r01e/pre-fix-tap.txt` (fora do repo).
- Migração `backend/supabase/migrations/0016_profile_columns.sql`:
  - A3: `revoke select on profiles from anon, authenticated` e `grant select (id, display_name, avatar_url, locale, created_at)` a `authenticated`. A RLS `profiles_select` fica igual (decide as linhas; os privilégios decidem as colunas).
  - RPC `my_profile()`: devolve a linha completa de quem chama. `SECURITY DEFINER` porque `authenticated` deixou de ler `birth_date` e `gender`; `search_path=public`; sem `EXECUTE` para `public` e `anon`, só `authenticated`. Fica para o ecrã de conta (R-25).
  - N4: `revoke update on space_members from anon, authenticated` e `grant update (role, relationship, can_see_expenses, can_see_others_tasks)` a `authenticated`. O `show_in_ranking` continua a mudar-se só pelo `set_my_ranking`.
  - Sem a parte do S3 do ficheiro do Claude «0016_profile_member_owner.sql» (14/12): a proteção do owner é o R-01 k (decisão 18).
- pgTAP `backend/supabase/tests/0016_profile_columns.test.sql` (plan 16), com os nomes do ficheiro de testes do Claude de 14/12: «Colega não lê a data de nascimento», «Colega não lê o género», «Colega continua a ler o nome de apresentação», «A pessoa vê o seu próprio perfil completo», «Admin não troca o user_id de um membro», «Admin continua a mudar a visibilidade», «Admin continua a mudar o papel», «O ranking continua a mudar-se pela função própria»; e ainda «Admin não passa um membro para outro espaço», «D continua fora dos espaços», «A pessoa continua a mudar o próprio nome», «O nome novo fica gravado» e os privilégios (colunas de `profiles`, `anon` sem leitura, UPDATE de `space_members` só nas quatro colunas via `information_schema.column_privileges`, como o Claude sugeriu para o R-02, e `my_profile` só para `authenticated`).
- `0004_rls_points.test.sql`: o assert 17 («Update direto continua bloqueado») passa a `throws_ok` 42501, como o ROADMAP previa; o plan continua 25.
- App: sem mudança. Só lê `id, display_name` dos perfis e só escreve as duas flags de visibilidade em `space_members`; nenhum ficheiro lê `birth_date` nem `gender`.
- Testes: Postgres local com 0001 a 0016, pgTAP 294/294 (0001 a 0015 com 278, 0016 com 16). Lumina dev: 0016 aplicada a 16/12/2026; pgTAP 0001 20/20, 0004 25/25, 0008 19/19 (o assert 6 é um `matches`, que a captura não apanha, verificado à parte com a mesma expressão), 0009 12/12 e 0016 16/16 (92, captura TAP com rollback). `dart format` sem alterações, `flutter analyze` sem problemas, `flutter test` 167/167.
- Achados fechados: **A3** e **N4** (commit deste ramo, ver `git log feat/fix-profile-columns`).
- Sem alteração visível na app, por isso não há APK novo.

## Revisão do Claude de 15/12/2026 (vista a 16/12/2026)
- «[CLAUDE] Lumina revisão 2026-12-15» (Caixa de Troca, sobre o `f71f08e`). Confirma que a 0015 fecha o C2 e o S4 sem furos novos.
  - **M1** (média, processo): janela entre o R-01 f e o R-01 k em que um admin convidado apagaria o espaço. Hoje não se reproduz, porque o A1 ainda impede apagar o espaço (`spaces_delete` é `is_admin(id)` e a cascata bate no `keep_one_admin`). Anotado no R-01 f e na decisão pendente 23: por defeito o R-01 f segue a opção A (a `spaces_delete` passa logo a exigir o owner, o que só antecipa a decisão 18), com os testes «Só o owner apaga o espaço» e «Admin convidado não apaga o espaço».
  - **M2** (média): fusão no main já (v3, limite de 15 ramos) contra a decisão 11 confirmada no chat (a seguir ao R-02). Decisão pendente 24. Com este ramo ficam 28 ramos no GitHub, contando o `main`. Nada fundido.
  - **B2** (baixa, conhecido): o diálogo de acerto dá o erro genérico a quem deve. Continua no R-01 j; a sugestão de o subir para logo a seguir ao R-01 e não foi aplicada sem o Filipe.
  - **B3** (baixa, testes): **confirmado** no Postgres local (sonda `/workspace/lumina-work/r01e/probe-b3-mutant.sql`): com a `belongs_or_belonged` sem os ramos `paid_by` e `settlements`, o 0015 continua 13/13. Os dois testes propostos entram no R-01 j.
  - **B4** (baixa): R-55 escrito pelo Grok (v3, decisão 13), por confirmar no chat. Decisão pendente 25.
  - **B5** (baixa): R-52 bloqueado pela loja (v3, decisão 11), por confirmar no chat. Decisão pendente 26.
  - Sem falsos positivos.
- «00 · Governação e Decisões» e «06 · Relatórios e Estado»: nada novo desde 14/12.
- Outros ficheiros novos com «Lumina» desde 15/12: imagens de ecrãs e catálogos do ChatGPT (15/12) e a «Vigia técnica» do Grok. Não são decisões nem relatórios; não mudaram a fila.

## Revisão do Claude de 14/12/2026 e ficheiros novos no Drive (vistos a 15/12/2026)
- «[CLAUDE] Lumina revisão 2026-12-14» (Caixa de Troca, sobre o `769bccb`):
  - **D1** (crítica, processo): o C2 estava fora da fila. Já resolvido pelas decisões do Filipe de 14/12 (C2 em segundo lugar) e fechado neste ramo.
  - **B1** (baixa): confirmado no Postgres local com a 0015 (sonda `/workspace/lumina-work/c2/probe-b1.sql`): o admin escreve `executed_by = B` numa tarefa por fazer, C conclui e o executor continua B. Entra no R-01 g, com o teste «Tarefa por fazer não tem executor».
  - A2 e N3: o Claude confirma que estão fechados. Os dois asserts sugeridos (concluída para cancelada limpa o executor; reabrir com o executor fora do espaço passa) entram no R-01 g.
  - Sem falsos positivos.
- «00 · Governação e Decisões» e «06 · Relatórios e Estado»: nada novo desde 14/12 (os ficheiros lá já estavam tratados).
- Outros ficheiros novos de 14/12 e 15/12 com «Lumina» no nome: imagens de ecrãs e catálogos feitas pelo ChatGPT e documentos de pesquisa de concorrentes. Não são decisões nem relatórios: não mudaram a fila. As ideias de concorrentes só entram com a folha de propostas aprovada e o OK do Filipe no chat.

## Bloqueios
- Nenhum.

## Presentes (versões finais)
- `backend/supabase/migrations/0001_spaces_members.sql`
- `backend/supabase/migrations/0002_floorplan.sql`
- `backend/supabase/migrations/0003_tasks_shopping.sql` (inclui a correção do `shopping_bought`: o BEFORE só preenche bought_at/bought_by; o trigger AFTER `shopping_bought_sync` limpa a falta em `task_supplies`)
- `backend/supabase/migrations/0004_points.sql` (montada: original + `0004_fixes_patch`)
- `backend/supabase/migrations/0005_expenses.sql` (montada: original + `0005_fixes_patch` + fragmento do loop)
- `backend/supabase/migrations/0006_luma.sql` (montada: original + `0006_fragments`)
- `backend/supabase/migrations/0007_dashboards.sql` (RPCs `my_dashboard` e `space_dashboard`)
- `backend/supabase/migrations/0008_auth_space_rpcs.sql` (RPC `create_space` e trigger `on_auth_user_created` → `handle_new_user`)
- `backend/supabase/migrations/0009_security_definer_grants.sql` (search_path fixo e grants das funções SECURITY DEFINER)
- `backend/supabase/migrations/0010_dashboard_display_names.sql` (`space_dashboard` com `display_name` no ranking e nos saldos)
- `backend/supabase/migrations/0011_task_insert_guard.sql` (R-01)
- `backend/supabase/migrations/0012_task_update_guard.sql` (R-01 b)
- `backend/supabase/migrations/0013_expense_guard.sql` (R-01 c e N1)
- `backend/supabase/migrations/0014_task_executor_guard.sql` (R-01 d: A2 e N3)
- `backend/supabase/migrations/0015_settlement_guard.sql` (C2 e S4)
- `backend/supabase/migrations/0016_profile_columns.sql` (R-01 e: A3 e N4)
- `backend/supabase/seed/0002_floorplan_templates.sql`
- `backend/supabase/tests/0001_rls_spaces_members.test.sql` (plan 20)
- `backend/supabase/tests/0002_rls_floorplan.test.sql` (plan 24)
- `backend/supabase/tests/0003_rls_tasks_shopping.test.sql` (plan 20)
- `backend/supabase/tests/0004_rls_points.test.sql` (plan 25, montado)
- `backend/supabase/tests/0005_rls_expenses.test.sql` (plan 22, montado)
- `backend/supabase/tests/0006_luma.test.sql` (plan 21, montado)
- `backend/supabase/tests/0007_dashboards.test.sql` (plan 24)
- `backend/supabase/tests/0008_auth_space_rpcs.test.sql` (plan 19)
- `backend/supabase/tests/0009_security_definer_grants.test.sql` (plan 12)
- `backend/supabase/tests/0010_dashboard_display_names.test.sql` (plan 6)
- `backend/supabase/tests/0011_task_insert_guard.test.sql` (plan 14)
- `backend/supabase/tests/0012_task_update_guard.test.sql` (plan 22)
- `backend/supabase/tests/0013_expense_guard.test.sql` (plan 22)
- `backend/supabase/tests/0014_task_executor_guard.test.sql` (plan 14)
- `backend/supabase/tests/0015_settlement_guard.test.sql` (plan 13)
- `backend/supabase/tests/0016_profile_columns.test.sql` (plan 16)
- `docs/estrutura.md`
- `docs/archive/`: originais, patches e fragmentos substituídos (só para referência)

Nota: os planos 25/22/21 foram calculados na montagem (não vinham indicados); batem certo com o número de asserts e passaram todos.

## Em falta
- Nada nas migrações 0001-0014.

## Projeto Supabase `Lumina dev` (ref `oilmnibrvcvppqzpfnyl`, eu-west-1)
- Migrações aplicadas: `spaces_members`, `floorplan`, `tasks_shopping`, `tasks_shopping_fix` (correção da 0003, idempotente), `points`, `expenses`, `luma`, `dashboards`, `auth_space_rpcs` (0008) (sem erros, 2026-11-03), `0009_security_definer_grants` e `0010_dashboard_display_names` (sem erros, 2026-11-05), `0011_task_insert_guard` e `0012_task_update_guard` (sem erros, 2026-12-12), `0013_expense_guard` (sem erros, 2026-12-13), `0014_task_executor_guard` (sem erros, 2026-12-14), `0015_settlement_guard` (sem erros, 2026-12-15), `0016_profile_columns` (sem erros, 2026-12-16).
  - Num projeto novo basta a 0003 atual; `tasks_shopping_fix` só existe no Lumina dev porque a 0003 original já lá estava.
- Seed `0002_floorplan_templates` aplicado.
- Extensão `pgtap` ativa no schema `extensions`.

## Resultados de testes (Lumina dev, 2026-11-05, captura TAP com rollback)
- 0001: 20/20
- 0002: 24/24
- 0003: 20/20
- 0004: 25/25
- 0005: 22/22
- 0006: 21/21
- 0007: 24/24 (teste 16 atualizado: o ranking traz agora `display_name`)
- 0008: 19/19
- 0009: 12/12
- 0010: 6/6 (total 193; antes 175)

Repetido a 2026-11-23, depois de o projeto voltar da pausa automática: 193/193, sem falhas.

Execução via `execute_sql` do MCP com captura TAP adaptada (ver `backend/supabase/tests/tools/README.md`). A lógica dos testes não foi alterada.

## 0009 Segurança: funções SECURITY DEFINER
- Origem: consultor de segurança do Supabase (2026-11-05) apontava 24 funções SECURITY DEFINER executáveis por `anon` (o Postgres dá `EXECUTE` a `PUBLIC` por defeito), triggers executáveis por `authenticated` e 3 funções sem `search_path` fixo (`admin_visibility`, `ensure_admin_left`, `protect_task_points`).
- Correção: `search_path = public` nas 3; funções de trigger sem `EXECUTE` para `public`, `anon` e `authenticated`; as 16 RPCs da API sem `EXECUTE` para `public` e `anon`, com `EXECUTE` só para `authenticated`.
- Consultor depois da correção: `anon_security_definer_function_executable` 0, `function_search_path_mutable` 0, `authenticated_security_definer_function_executable` só nas 16 RPCs da API (intencional; nenhuma trigger).

## 0010 Nomes no painel do espaço
- `space_dashboard` devolve `display_name` em cada entrada de `ranking` e `balances` (junção a `profiles`; sem perfil ou nome vazio dá `Membro`). Grants iguais aos da 0007.
- A app usa o nome que vem na RPC e deixou de ler `profiles` à parte: `MemberNamesRepository` removido.

## Histórico
- O teste 0003 falhava com a 0003 original (`ERROR: 27000: tuple to be updated was already modified by an operation triggered by the current command`): o BEFORE `shopping_bought` atualizava `task_supplies` e o `sync_supply_to_shopping` voltava a mexer na mesma linha. Corrigido na própria 0003.

## 0007 Dashboards: decisões
- `my_dashboard(space)` e `space_dashboard(space)` devolvem `jsonb`; são `security definer` com `search_path = public` e verificam pertença (não-membro: exceção `Não és membro deste espaço`). Execução só para `authenticated`.
- Pessoal: `open_tasks` (todo/in_progress atribuídas a mim), `due_soon` (prazo nas próximas 48h), `overdue`, `balance_cents` (= `my_balance`), `points`, `my_shopping_needed` (needed adicionados por mim).
- Espaço: `zones` com contagens por estado (entrada `zone_id` null para tarefas sem zona); sem `can_see_others_tasks` só conta tarefas atribuídas ou criadas pelo próprio (igual à RLS de tasks). `shopping_needed`, `points_total` (agregado de todos), `ranking` só com opt-in, `balances` só com `can_see_expenses` (admins sempre), senão `null`.

## App Flutter (`app/`, vinda do branch `feat/flutter-skeleton`)
- `app/` com Flutter 3.47.9 / Dart 3.13.7; pacotes `supabase_flutter`, `flutter_riverpod`, `go_router`, `intl`, `flutter_localizations`.
- `lib/core`: `config/env.dart` (`--dart-define SUPABASE_URL / SUPABASE_ANON_KEY`), `router/app_router.dart` (go_router, redirect sem sessão para `/auth`), `theme/app_theme.dart` (Material 3, claro/escuro), `i18n/gen` (gerado, não versionado).
- `lib/data`: `RpcClient` (abstração testável sobre `rpc`) e repositórios para `accept_invite`, `apply_floorplan_template`, `verify_task`, `set_my_ranking`, `create_expense`, `my_balance`, `luma_propose/approve/reject`, `my_dashboard`, `space_dashboard`.
- `lib/domain/models`: enums (snake_case na BD), dashboards, participantes de despesa.
- `lib/features/*`: 11 ecrãs placeholder; `lib/shared/widgets/placeholder_screen.dart`.
- `l10n/app_pt_PT.arb` (+ `app_pt.arb` vazio, exigido pelo gen-l10n como fallback).
- Chaves nunca versionadas: `.env` ignorado, `.env.example` só com o URL.
- Pastas `android/ios/web` versionadas desde o branch `feat/platforms` (ver secção própria).
- Local (box, 2026-11-03): `flutter analyze` sem problemas; `flutter test` 14/14.
- CI `.github/workflows/ci.yml`: job Flutter (format, analyze, test) e job Supabase (CLI local, migrações, seed, `supabase test db`).

## CI (GitHub Actions)
- Verde em 2026-11-03 no branch `feat/flutter-skeleton`: run https://github.com/fgbernardes/lumina/actions/runs/41634864821
  - Flutter: format, `flutter analyze` e `flutter test` passaram.
  - Supabase: migrações 0001-0007 + seed num Supabase local limpo; 156 testes pgTAP passaram.
- O job Supabase deixou de ter `continue-on-error`: agora bloqueia quando falha.

## Branch `feat/auth-spaces` (entrada na conta + espaços)
- Auth Supabase com email e palavra-passe (`AuthRepository`, `SupabaseAuthRepository`): entrar, criar conta (nome vai em `user_metadata.display_name`), sair. Erros do GoTrue traduzidos para PT-PT (`mapAuthCode`). Sem chaves configuradas usa `UnconfiguredAuthRepository` e mostra `configMissing`.
- Router: `refreshListenable` ligado a `onAuthStateChange`; com sessão `/auth` vai para `/spaces` (ecrã inicial).
- Espaços (`MySpacesRepository`): lista via `space_members?select=role,spaces(id,name,kind)` do utilizador, ordenada por nome; criar espaço pela RPC `create_space` (0008), que valida o nome (1 a 80) e devolve o id; o trigger `on_space_created` torna o criador admin/owner. Escolha do espaço atual em `currentSpaceProvider` (memória) e segue para o painel.
- Estados de carregamento, erro (com "Tentar outra vez") e vazio. Todo o texto em ARB PT-PT.
- Testes Flutter: 28 (fakes de auth e espaços em `test/fakes.dart`). `flutter analyze` limpo, `dart format` sem alterações.

### Lacunas de backend encontradas
1. ~~INSERT em `spaces` com RETURNING recusado pela RLS~~ **Corrigido na 0008**: RPC `create_space(p_name, p_kind) returns uuid` (security definer, exige sessão, nome 1 a 80, só `authenticated`). A app usa a RPC; o `uuidV4` foi removido.
2. ~~Não há perfil criado no registo~~ **Corrigido na 0008**: trigger `on_auth_user_created` em `auth.users` chama `handle_new_user` (idempotente, `on conflict do nothing`), com `display_name` dos metadados ou, em falta, a parte do email antes do @ (último recurso `Eu`). Perfis em falta de utilizadores antigos criados na própria migração. A app deixou de criar o perfil.
3. ~~Espaço atual só em memória~~ **Corrigido no branch `feat/dashboards`**: persistido com `shared_preferences` (ver abaixo).

## Branch `feat/dashboards` (espaço persistido + painéis)
- Espaço atual persistido por utilizador (`CurrentSpaceStore`, chave `current_space.<user_id>`, `shared_preferences`).
  - Arranque com sessão passa por `/start` (`StartupScreen`): repõe o espaço só se o utilizador ainda for membro (confirma em `listMine`) e vai para `/dashboard`; se já não for membro apaga o valor gravado e vai para `/spaces`; sem rede vai para `/spaces` e mantém o valor.
  - Sair (`signOutAndClear`) limpa o espaço em memória e no disco antes de fechar a sessão.
  - Depois de entrar, `/auth` redireciona para `/start`.
- Painel (`/dashboard`) com dois separadores, ligados às RPCs da 0007 pelo `DashboardRepository`:
  - **Eu** (`my_dashboard`): tarefas abertas, a vencer em 48 h, atrasadas, saldo em euros pt-PT (`formatEuros`), pontos, compras que adicionei por comprar; mensagem "Está tudo em dia." quando não há nada pendente.
  - **Espaço** (`space_dashboard`): zonas com contagens por estado (chaves `zone.*` traduzidas por `zoneLabel`; a entrada `zone_id` null aparece como "Sem zona" só quando tem tarefas), por comprar, pontos do espaço, ranking (só opt-in) e saldos (secção escondida quando `balances` é null).
  - Nomes do ranking e dos saldos vêm do `display_name` do `space_dashboard` (0010); se vier vazio ou faltar mostra "Membro". O próprio aparece como "Nome (tu)".
  - Estados de carregamento, erro com "Tentar outra vez", vazio e puxar para atualizar. Sem retry automático do Riverpod nestes providers.
- Todo o texto novo em `l10n/app_pt_PT.arb`.
- Testes Flutter: 53 (2026-11-05; saiu o teste de `namesFromRows` com o `MemberNamesRepository`, o parsing de `display_name` ficou coberto nos testes existentes; store, notifier, arranque, formatadores, ecrãs do painel com fakes). `flutter analyze` limpo, `dart format` sem alterações.

### Lacunas de backend encontradas
- ~~`space_dashboard` devolve `ranking` e `balances` só com `user_id`~~ **Corrigido na 0010**: as duas listas trazem `display_name`.

## Branch `feat/tasks-list` (lista de tarefas)
- `/tasks` deixa de ser placeholder. Com espaço escolhido: lista em "Por fazer" (`todo` e `in_progress`), "Feitas" (`done`) e "Canceladas" (`cancelled`, só leitura, só se houver itens). Com pelo menos uma tarefa, os cabeçalhos Por fazer e Feitas aparecem sempre (mesmo vazios). Lista vazia usa `tasksEmpty`.
- Não há RPC de criar nem de concluir nas migrações 0001 a 0010. A app faz `select` / `insert` / `update` em `tasks`, sob RLS. O trigger `validate_task` preenche `created_by`, `conceived_by` e, ao passar a `done`, `completed_at` e `executed_by`. Sem migração nova.
- Criar pede o título (1 a 120, validado na app antes da rede) via FAB; no `feat/task-zone` também se pode escolher zona e prazo. Concluir é a checkbox em Por fazer; feitas ficam só de leitura (não reabre). A UI não cancela. Sem pontos, verificação nem realtime. Os materiais estão no F1-B.
- O painel ganha um atalho para `/tasks` (ícone, `push`), senão a rota ficava sem entrada a partir do ecrã que a app abre.
- Texto novo em `l10n/app_pt_PT.arb` (inclui `tasksSectionCancelled`). Estados de carregamento, erro ("Tentar outra vez"), vazio e puxar para atualizar. Sem retry automático do Riverpod.
- Spec: `docs/superpowers/specs/2026-11-06-tasks-list-design.md`. Plano: `docs/superpowers/plans/2026-11-06-tasks-list.md`.
- Testes Flutter: 64/64 (2026-11-23), `flutter analyze` sem avisos.

## Branch `feat/platforms` (pastas Android, iOS e Web)
- Geradas com `flutter create --platforms android,ios,web --org pt.lumina --project-name lumina .` (Flutter 3.47.9), a org que já estava no `app/README.md`. `lib/`, `test/`, `pubspec.yaml`, `pubspec.lock` e `analysis_options.yaml` ficaram iguais (o `test/widget_test.dart` de exemplo foi apagado).
- **Atualização de 26/12/2026:** o identificador e o esquema das ligações passam a `pt.indole.lumina` (decisão do Filipe). As referências abaixo ao nome antigo são históricas. Passos no `docs/RELEASE.md`.
- Identificador: `com.culturagratis.lumina` (Android `applicationId`/`namespace`/pacote Kotlin e iOS `PRODUCT_BUNDLE_IDENTIFIER`). Decisão de 2026-11-28: é o domínio do Filipe (culturagratis.com) e não há orçamento para outro. O nome visível continua "Lumina".
- Nome visível "Lumina" em Android (`android:label`), iOS (`CFBundleDisplayName`, `CFBundleName`) e Web (`<title>`, `apple-mobile-web-app-title`, manifest).
- Locale pt-PT: `CFBundleDevelopmentRegion` e `CFBundleLocalizations` no `Info.plist`, `developmentRegion`/`knownRegions` no projeto Xcode, `lang="pt-PT"` no `index.html` e `lang` no `manifest.json`.
- Web: descrição em pt-PT no `index.html` e no manifest; cor do manifest igual à semente do tema (`#00BFA6` nessa altura; hoje `#00796B`, com fundo `#F7F5EF`).
- Android: permissão `INTERNET` no manifest principal (sem ela o release não chegava ao Supabase).
- Ícones e ecrã de arranque continuam os de origem do Flutter.
- Sem chaves nem segredos nas pastas de plataforma: as chaves continuam a entrar por `--dart-define`.
- Local (box, 2026-11-23): `flutter analyze` sem problemas, `flutter test` 64/64, `flutter build web` ok, `flutter build apk --debug` ok (JDK 21, Android SDK 36). iOS não compilado (precisa de macOS com Xcode).

- Deep link de auth: `com.culturagratis.lumina://login-callback`. Intent-filter no Android, `CFBundleURLTypes` no iOS. No `feat/members-extras` há um segundo intent-filter Android para `host=invite` (o tipo de URL iOS já cobria o esquema). O `signUp` envia `emailRedirectTo` com este URI (na web, o origin atual). Não há ecrã de reset de palavra-passe ainda. O `supabase_flutter` 2.18.3 trata o callback sozinho (`detectSessionInUri` ligado por defeito, via `app_links` 7.2.2).
- Redirect URLs no Supabase Lumina dev (2026-11-29): Site URL `com.culturagratis.lumina://login-callback`. Additional Redirect URLs: o mesmo deep link, `http://localhost:*` e `http://127.0.0.1:*`. Quando houver um origin web de produção, acrescentá-lo também.

## Plano de incrementos da Fase 1 (2026-11-29)
- Doc no repo: `docs/superpowers/plans/2026-11-29-fase-1-incrementos.md`.
- Cópia no Drive (pasta 06 · Relatórios e Estado): https://docs.google.com/document/d/1i6OTro2sgOauz_DbnAqIhrMPzLLTqWU0XqbIDrNVvcM/edit?usp=drivesdk
- Ordem: compras (F1-A, feito em `feat/shopping-list`), materiais da tarefa (F1-B, `feat/task-materials`), despesas (F1-C, `feat/expenses`), acertos entre membros (F1-C b, `feat/settlements`), membros e convites (F1-D, `feat/members`), deep link e visibilidade (F1-D b, `feat/members-extras`), planta simbólica (F1-E, `feat/floorplan`), zonas e prazo nas tarefas (`feat/task-zone`), Luma (F1-F, `feat/luma`), texto de privacidade (F1-G, `feat/privacy`), confirmar e reabrir tarefas (`feat/task-verify`). Das ideias da caixa de 18/11, só o texto de privacidade entra neste ciclo. As outras ficam para a Fase 2, o lançamento ou mais tarde.

## Branch `feat/shopping-list` (lista de compras)
- `/shopping` deixa de ser placeholder. Com espaço escolhido: lista em "Por comprar" (`needed`), "Comprados" (`bought`) e "Cancelados" (`cancelled`, só leitura, só se houver itens). Com pelo menos um item, os cabeçalhos Por comprar e Comprados aparecem sempre (mesmo vazios). Lista vazia usa `shoppingEmpty`.
- Sem migração nova. A app faz `select` / `insert` / `update` em `shopping_items`, sob RLS. O trigger `shopping_bought` preenche `bought_at` e `bought_by` ao passar a `bought`. Se o item veio de um material da tarefa, o trigger `shopping_bought_sync` limpa `is_missing`.
- Criar pede só o nome (1 a 80, validado na app antes da rede) via FAB; a quantidade fica 1 por defeito. Marcar comprado é a checkbox em Por comprar; comprados ficam só de leitura. A UI não cancela. Os materiais da tarefa (ligação completa) ficam no incremento F1-B.
- O painel ganha um atalho para `/shopping`.
- Texto novo em `l10n/app_pt_PT.arb`. Sem retry automático do Riverpod.

## Branch `feat/task-materials` (materiais da tarefa)
- Ao tocar numa tarefa em `/tasks`, abre o ecrã de materiais. Nas tarefas `todo` e `in_progress` pode-se acrescentar um material (nome 1 a 80) e ligar ou desligar «Em falta (vai para as compras)» (ligado por defeito). Feitas e canceladas são só de leitura.
- Sem migração nova. `insert` / `update` em `task_supplies` sob RLS. O trigger `sync_supply_to_shopping` cria ou atualiza o item na lista quando `is_missing` passa a verdadeiro, e cancela-o (se ainda estiver `needed`) quando a falta é desmarcada. Marcar o item como comprado já limpava `is_missing` (F1-A).
- Na lista de compras, um item com tarefa de origem mostra «Da tarefa: {título}» (select com `tasks!source_task_id(title)`). Se o id existir mas o título não for visível, mostra «De uma tarefa».
- Texto novo em `l10n/app_pt_PT.arb`.

## Branch `feat/expenses` (despesas com rateio)
- Branch a partir de `feat/task-materials` (`d2f161a`). F1-C.
- `/expenses` deixa de ser placeholder. Com espaço escolhido: saldo (`my_balance`: a receber, a dever, ou em dia), lista de despesas (título, valor, data, quem pagou, modo de rateio) e criação via RPC `create_expense` com rateio igual, por pesos ou valores exactos. Valor escrito em euros (ex. 12,50) e gravado em cêntimos. Quem pagou e os participantes saem dos membros do espaço (`space_members` + `profiles`).
- Sem migração nova. Select em `expenses` sob RLS; criar só pela RPC (não há insert directo). Acertos (`settlements`) ficam para o passo seguinte.
- O painel ganha um atalho para `/expenses`. `ExpenseParticipant.toJson` passa a enviar `amount_cents`, como o SQL espera.
- Texto novo em `l10n/app_pt_PT.arb`. Sem retry automático do Riverpod.

## Branch `feat/settlements` (acertos entre membros)
- Branch a partir de `feat/expenses` (`4d7742a`). F1-C b.
- No ecrã de despesas: botão «Registar acerto», lista de acertos e atualização do saldo. Quem pagou, quem recebeu e o valor (euros na UI, cêntimos na base). Insert em `settlements` sob RLS: o autor tem de ser um dos dois, ou admin. Com dois membros e saldo diferente de zero, o diálogo pré-preenche o sentido e o valor.
- Sem migração nova. Sem apagar acertos neste passo.
- Texto novo em `l10n/app_pt_PT.arb`.

## Branch `feat/members` (membros e convites)
- Branch a partir de `feat/settlements` (`ef11737`). F1-D.
- `/members` deixa de ser placeholder. Lista nome e papel. Um admin cria convite (insert em `space_invites` sob RLS), vê os pendentes e copia o código ou a ligação. Em Espaços, «Tenho um convite» aceita o código via `accept_invite` e escolhe esse espaço.
- Sem migração nova. O deep link e as flags de visibilidade ficaram no F1-D b.
- O painel ganha um atalho para `/members`.
- Texto novo em `l10n/app_pt_PT.arb`.

## Branch `feat/members-extras` (deep link do convite e visibilidade)
- Branch a partir de `feat/members` (`06a80bd`). F1-D b.
- A ligação `com.culturagratis.lumina://invite/<código>` abre a app (intent-filter Android `host=invite`; no iOS o tipo de URL do esquema já cobria qualquer host) e a rota `/invite/:token`. Sem sessão pede para entrar e volta ao convite a seguir. Com sessão, aceita, escolhe o espaço e vai ao painel.
- No ecrã de membros, um admin liga ou desliga `can_see_expenses` e `can_see_others_tasks` nos membros comuns. Os admins não têm estes interruptores (restrição `admin_full_visibility`).
- Sem migração nova. Update em `space_members` sob RLS (`members_update`, só admin).
- Texto novo em `l10n/app_pt_PT.arb`.

## Branch `feat/floorplan` (planta simbólica)
- Branch a partir de `feat/members-extras` (`def42ec`). F1-E.
- `/floorplan` deixa de ser placeholder. Com espaço escolhido: grelha e lista de zonas. Um admin aplica um modelo (`apply_floorplan_template`, substitui as zonas), começa em branco, cria, ajusta ou apaga uma zona (nome, tipo, coluna, linha, largura e altura; a app rejeita o que não cabe ou se sobrepõe).
- Sem migração nova. Select / insert / update / delete em `floorplans` e `zones` sob RLS (`floorplans_admin` / `zones_admin` só para admin). Aplicar modelo só pela RPC.
- O painel ganha um atalho para `/floorplan`. Ligar a tarefa a uma zona e o prazo ficaram no `feat/task-zone`.
- Texto novo em `l10n/app_pt_PT.arb`.

## Branch `feat/task-zone` (zona e prazo nas tarefas)
- Branch a partir de `feat/floorplan` (`29d6c23`). Passo curto depois do F1-E.
- Ao criar uma tarefa, pode escolher-se uma zona da planta e um prazo. A lista mostra a zona e «Até …» ou «Atrasada (…)». No detalhe, uma tarefa aberta deixa mudar ou limpar zona e prazo; feitas e canceladas são só de leitura neste ponto.
- Sem migração nova. Select / insert / update de `zone_id` e `due_at` em `tasks` sob RLS. A zona tem de pertencer ao espaço (trigger `validate_task`).
- Reabrir, verificação e pontos ficaram para o `feat/task-verify`.
- Texto novo em `l10n/app_pt_PT.arb`.

## Branch `feat/luma` (regras, propostas e aprovação)
- Branch a partir de `feat/task-zone` (`ee67782`). F1-F. O nome no plano também previa `feat/luma-proposals`; o pedido usou `feat/luma`.
- `/luma` deixa de ser placeholder. Só um admin pede uma proposta (`luma_propose`) para um período (no máximo 31 dias), vê os itens (regra, responsável, prazo e motivo: responsável fixo ou rotação) e aprova ou rejeita, com confirmação. Aprovar cria as tarefas; o CPE já vai na RPC (`planned_by` = admin que aprovou).
- O admin gere regras: título, pontos (0 a 100), repetição (diária, semanal com dia, mensal no dia 1), responsável fixo ou rotação, zona opcional, e pode desativar a regra.
- Sem serviços pagos e sem APIs de IA. A ideia 1 («quem contribuiu menos») continua na Fase 2.
- Sem migração nova. Select / insert / update sob RLS; gerar, aprovar e rejeitar só pelas RPCs da 0006 (só admin). As propostas só os admins as vêem.
- Atalho no painel para `/luma`.
- Texto novo em `l10n/app_pt_PT.arb`.

## Branch `feat/privacy` (texto honesto de privacidade)
- Branch a partir de `feat/luma` (`85a2ea6`). F1-G. O plano também previa `feat/privacy-text`; o pedido usou `feat/privacy`.
- `/privacy` mostra «Os teus dados» em pt-PT: dados na União Europeia (eu-west-1), isolamento por espaço e RLS, cifra em repouso do fornecedor, sem cifra ponta a ponta, e a promessa de exportar e apagar a conta antes das lojas.
- Só texto. Sem RPC de exportação e sem prazo de retenção inventado.
- Atalho «Os teus dados» no painel (ícone na barra).
- Texto novo em `l10n/app_pt_PT.arb`.

## Branch `feat/task-verify` (confirmar e reabrir tarefas)
- Branch a partir de `feat/privacy` (`570cb7e`). O plano deixava reabrir, verificação e pontos para um passo à parte (ficaram de fora do PR #4; zona e prazo já estão no `feat/task-zone`).
- Uma tarefa feita mostra os pontos e se está por confirmar ou confirmada. Confirmar chama `verify_task`: outra pessoa, ou um admin, é que confirma; quem a fez não confirma a sua, salvo se for admin. A RPC é que escreve os pontos (`task_done` e, se houve prazo e foi a tempo, o bónus).
- Reabrir põe a tarefa de novo em `todo`. Só quem a pode editar (admin, quem criou, ou o responsável). Se já estava confirmada, o trigger `reset_verification` estorna os pontos e limpa a confirmação.
- Sem migração nova. O select de `tasks` passa a trazer `points`, `executed_by`, `verified_at`, `created_by` e `assignee_id`. Reabrir é `update` de `status` sob RLS. Confirmar só pela RPC.
- Texto novo em `l10n/app_pt_PT.arb`.

## Branch `feat/fix-deeplink-dialogs` (links e janelas de gravação)
- Branch a partir de `feat/task-verify` (`f7f84ac`). Correção pedida por uma revisão estática, não uma feature nova.
- Android e iOS passam a desligar o tratamento nativo de links do Flutter (`flutter_deeplinking_enabled` / `FlutterDeepLinkingEnabled` = false). Desde o Flutter 3.27 esse tratamento vem ligado e entra em conflito com o `app_links`, que é quem entrega a confirmação de email e o convite ao Supabase. Não substitui um teste com um email real no telemóvel.
- Enquanto uma janela grava (compras, tarefas, materiais, despesas, acertos, espaços, convite, zona, regra da Luma), não fecha por toque fora nem pelo botão de voltar. O botão de cancelar continua, mas só antes ou depois da gravação. Assim a lista não fica desatualizada se a gravação acabar depois de a janela ter sido fechada.

## Branch `feat/roadmap` (roteiro e teste da lista de tarefas)
- Branch a partir de `feat/fix-deeplink-dialogs` (`db65960`). Sem migração nova nem código de funcionalidade.
- `docs/ROADMAP.md`: fila ordenada de itens pequenos (um dia cada, com aceitação), decisões pendentes, direção visual (inspirada em jogos de simulação de casa, adaptada, sem copiar nada) e o contrato da rotina diária das 09:00 (Lisboa).
- Teste «mostra zona e prazo na lista» (`tasks_screen_test.dart`) corrigido: usava o prazo fixo 3/12/2026, que passou a «atrasada» e deixou de mostrar «Até 3/12/2026». Agora o prazo é hoje mais três dias, calculado no teste, e a verificação usa `formatDay`. Os testes já não dependem da data de execução.
- Achado a corrigir primeiro (R-01 do roteiro): os triggers `protect_task_points` e `protect_task_assignment` só correm em update. Um membro comum pode criar uma tarefa com pontos altos, com responsável ou já concluída. Ainda por reproduzir com pgTAP e corrigir em migração.

## Branch `feat/fix-task-insert-guard` (R-01, lacuna do insert em tarefas)
- Branch a partir de `feat/roadmap` (`5d1ce3f`).
- Migração `backend/supabase/migrations/0011_task_insert_guard.sql`: trigger `guard_task_insert` BEFORE INSERT em `tasks`. Se o papel é `authenticated` e quem cria não é admin do espaço, recusa estado diferente de `todo`, pontos diferentes de 10, `assignee_id`, `planned_by`, `executed_by`, `verified_at`/`verified_by` e `rule_id`. O admin continua a poder definir esses campos. `luma_approve` é SECURITY DEFINER, por isso `current_setting(`role`)` não é `authenticated` e as tarefas da Luma passam.
- pgTAP `backend/supabase/tests/0011_task_insert_guard.test.sql` (plan 14).
- A app já cria tarefas só com `space_id`, `title`, `zone_id` e `due_at` (`createTaskPayload`), por isso não muda.
- Postgres local (migrações 0001 a 0011): pgTAP 0001 a 0010 continuam verdes (193) e o 0011 passa 14/14. Total 207.
- Migração 0011 aplicada no Lumina dev a 2026-12-12 (na execução do R-01 b), pgTAP 0011 lá 14/14.
- Sem alteração visível na app, por isso não há APK novo.

## Branch `feat/fix-task-update-guard` (R-01 b, colunas sensíveis de tarefas em update)
- Branch a partir de `feat/fix-task-insert-guard` (`abcb301`). C3 da auditoria do Claude de 10/12/2026, parte do update.
- Reproduzido antes da correção (Postgres local com 0001 a 0011, pgTAP novo): 17 dos 22 testes falhavam. Um membro comum passou a tarefa para outro espaço onde é admin, trocou `created_by`, `conceived_by`, `created_at` e `rule_id`, concluiu e empurrou o prazo no mesmo update, mudou `completed_at` e o prazo de uma tarefa feita, escreveu e limpou `verified_at`/`verified_by`. O executor não deu para trocar nesse teste só porque a tarefa já tinha mudado de espaço.
- Migração `backend/supabase/migrations/0012_task_update_guard.sql`: trigger `guard_task_update` BEFORE UPDATE em `tasks`, SECURITY INVOKER, que só atua quando `current_user` é `authenticated` (ou `anon`). Dentro de RPCs e triggers SECURITY DEFINER (`verify_task`, `reset_verification`) o `current_user` é o dono das funções, por isso passam.
  - Para todos, admin incluído: `space_id`, `created_by` e `created_at` não mudam por update direto.
  - Membro comum: também não muda `conceived_by`, `rule_id`, `executed_by`, `completed_at`, `verified_at`/`verified_by`, nem `due_at` se a tarefa está feita ou fica feita nesse update. Título, descrição, zona, estado (concluir e reabrir) e prazo de uma tarefa aberta continuam livres. Pontos, responsável e `planned_by` continuam nos triggers que já existiam.
  - Admin: pode corrigir o resto (executor, prazo de tarefa feita, etc.).
  - O nome começa por `guard_`, por isso corre antes de `protect_*`, `reset_verification` e `validate_task` e vê os valores tal como o pedido os mandou.
- pgTAP `backend/supabase/tests/0012_task_update_guard.test.sql` (plan 22): cada caso acima, `verify_task` por um membro comum, reabrir com estorno dos pontos, voltar a concluir, correções do admin.
- Nota sobre a 0011: o comentário diz que `luma_approve` passa porque `current_setting('role')` não é `authenticated` dentro de uma SECURITY DEFINER. Não é bem assim: esse GUC não muda dentro dessas funções. Passa porque `luma_approve` só corre para admins e o guard deixa os admins. O comportamento está certo e testado; só o comentário é impreciso (a 0011 já está aplicada, por isso fica como está).
- App: sem mudanças de código. Os updates que a app faz (`markDonePayload`, `reopenPayload`, `updateTaskDetailsPayload`) só mandam `status`, `zone_id` e `due_at`, e o detalhe só edita zona e prazo em tarefas abertas. Teste Flutter novo confirma que nenhum payload de update leva colunas guardadas.
- Testes: Postgres local com 0001 a 0012, pgTAP 229/229 (0001 a 0011 com 207, 0012 com 22). Lumina dev: 0011 e 0012 aplicadas, pgTAP 0011 14/14 e 0012 22/22 (captura TAP com rollback). `dart format` sem alterações, `flutter analyze` sem problemas, `flutter test` 164/164.
- Sem alteração visível na app, por isso não há APK novo.
- Relatórios do Claude: nenhum novo sobre a Lumina depois da auditoria de 10/12 (procurado na Caixa de Troca a 2026-12-12).
- Ramo `origin/infra/github-pro-2026-12-12` (CODEOWNERS, modelo de PR, workflow `database-tests.yml`): não faz parte da cadeia, parte de outro ponto, e não foi tocado.

## Branch `feat/fix-expense-update` (R-01 c, dinheiro das despesas fechado depois de criadas, mais o N1)
- Branch a partir de `feat/fix-task-update-guard` (`6615b6b`). C1 da auditoria do Claude de 10/12/2026 e N1 da de 13/12/2026, no mesmo ramo porque mexem os dois nas despesas.
- Reproduzido antes da correção (Postgres local com 0001 a 0012, pgTAP novo): 16 dos 22 testes falhavam. O criador mudou o valor, quem pagou, o espaço (para um onde é admin), o rateio, a moeda, quem criou e a origem; o admin também mudou o valor; o saldo de B deixou de bater certo. No rateio exato, uma parte sem `amount_cents` (ou com `null`) passou e os saldos do espaço deixaram de somar zero; participantes num objeto em vez de lista davam um erro técnico em vez da mensagem em pt-PT. Captura em `/workspace/lumina-work/r01c/pre-fix-tap.txt` (fora do repo).
- Migração `backend/supabase/migrations/0013_expense_guard.sql`:
  - Privilégios por coluna em `expenses`: `revoke update` a `anon` e `authenticated`, `grant update (title, spent_at)` a `authenticated`. Por update direto só se mudam título e data, para toda a gente, admin incluído (para corrigir um valor, apaga-se e cria-se de novo; apagar fica no R-11). A política `expenses_update` fica igual (quem pode editar a linha). As partes (`expense_shares`) continuam sem política de escrita.
  - `create_expense` (create or replace, os grants da 0009 mantêm-se): `p_participants` tem de ser uma lista; no rateio exato cada participante leva `amount_cents` («No rateio exato cada participante leva um valor»); a verificação final passa a `acc is distinct from p_amount`. O `coalesce(part, 0)` saiu, já não é preciso.
- pgTAP `backend/supabase/tests/0013_expense_guard.test.sql` (plan 22): privilégios por coluna (`authenticated` só `title` e `spent_at`, `anon` nenhuma), cada coluna de dinheiro recusada ao criador, valor recusado ao admin, partes intactas, título e data editáveis, saldo de B intacto, os casos do N1, rateio exato certo e saldos do espaço a somar zero.
- App: sem mudanças de código. A app nunca faz update de despesas (só lista e cria pela RPC) e o formulário já manda `amount_cents` para cada participante no rateio exato. Dois testes Flutter novos: o rateio exato leva sempre `amount_cents` (incluindo 0) e o repositório de despesas não tem `.update(` nem `.upsert(`.
- Testes: Postgres local com 0001 a 0013, pgTAP 251/251 (0001 a 0012 com 229, 0013 com 22). Lumina dev: 0013 aplicada, pgTAP 0013 22/22 e 0005 22/22 (captura TAP com rollback). `dart format` sem alterações, `flutter analyze` sem problemas, `flutter test` 166/166.
- Sem alteração visível na app, por isso não há APK novo.

## Branch `feat/fix-reopen-executor` (R-01 d, executor ao reabrir e executor de tarefas confirmadas)
- Branch a partir de `feat/fix-expense-update` (`34179c2`). A2 da auditoria do Claude de 10/12/2026 e N3 da de 13/12/2026.
- Reproduzido antes da correção (Postgres local com 0001 a 0013, pgTAP novo): 10 dos 14 testes falhavam e a transação abortava no fim. Depois de reabrir uma tarefa por confirmar, `executed_by` ficava com B; quando C voltava a concluir, o executor continuava B e a confirmação não dava pontos a C. O admin trocou o executor de uma tarefa confirmada (sozinho ou no mesmo pedido em que reabria) e, ao reabrir, B ficou com +50 e C com -50. Variante nova: o admin limpou `verified_at`/`verified_by` por update direto sem reabrir, e aí o reabrir já não estornava nada. Captura em `/workspace/lumina-work/r01d/pre-fix-tap.txt` (fora do repo).
- Migração `backend/supabase/migrations/0014_task_executor_guard.sql` (create or replace de duas funções, sem triggers novos):
  - `validate_task`: ao sair de `done`, `executed_by` passa sempre a nulo, para toda a gente. A limpeza vem antes da verificação de pertença, por isso reabrir uma tarefa cujo executor já saiu do espaço deixa de falhar por esse motivo (parte pequena do S2; o resto do S2 fica no R-01 k).
  - `guard_task_update`: para todos, admin incluído, `verified_at`/`verified_by` só mudam pela `verify_task` (SECURITY DEFINER) e pelo reabrir (o `reset_verification` corre depois do guard e limpa-os); numa tarefa confirmada o executor só muda depois de reabrir («Reabre a tarefa antes de mudar quem a fez», 42501). O admin continua a corrigir o executor de uma tarefa concluída por confirmar. O resto do guard da 0012 fica igual.
  - Grants iguais aos da 0009 e da 0012 (repetidos no fim).
- pgTAP `backend/supabase/tests/0014_task_executor_guard.test.sql` (plan 14): o cenário do A2 com os pontos a irem para C, o N3 com os três caminhos do admin recusados, o membro comum recusado, o reabrir pelo admin com B e C a zero nessa tarefa, o admin a não confirmar por update, a correção do executor numa tarefa por confirmar e a confirmação a pagar a quem ficou.
- App: sem mudança de comportamento. O `reopenPayload` só manda `status` (o comentário passou a explicar a 0014). Teste Flutter novo: reabrir não leva executor nem confirmação. O falso do repositório já limpava o executor ao reabrir.
- Testes: Postgres local com 0001 a 0014, pgTAP 265/265 (0001 a 0013 com 251, 0014 com 14). Lumina dev: 0014 aplicada, pgTAP 0003 20/20, 0004 25/25, 0006 21/21, 0009 12/12, 0011 14/14, 0012 22/22 e 0014 14/14 (128, captura TAP com rollback). `dart format` sem alterações, `flutter analyze` sem problemas, `flutter test` 167/167.
- Sem alteração visível na app, por isso não há APK novo.
- Nota da box: o Postgres local (embedded-postgres) e o `.git` do SDK do Flutter perderam pastas vazias numa substituição da box. Reinstalei o pacote em `/workspace/lumina-work/pg-local`, criei um diretório de dados novo (`data-2026-12-14`, o antigo ficou intacto), instalei o pgTAP 1.3.3 nesse Postgres e recriei as pastas vazias em falta no `.git` do Flutter. Nada disto mexe no repo.

## Revisão do Claude de 13/12/2026 e auditoria semanal de 13/12/2026
- Relatórios «[CLAUDE] Lumina revisão 2026-12-13» e «[CLAUDE] Lumina auditoria 2026-12-13 (semanal)», os dois sobre o commit `34179c2`. Tratados nesta execução (ramo `feat/fix-reopen-executor`). Na mesma pasta estão a nota «[CLAUDE] Lumina_NOTA_migracoes_0014_0015_0016» com SQL proposto (0014 a 0016, não corrido pelo Claude) e o documento de decisões v3 (decisão 20 do ROADMAP). A 0014 deste ramo partiu do 0014 proposto, com os testes refeitos e corridos, e acrescenta a variante de limpar a confirmação. A 0015 e a 0016 propostas não foram usadas: dependem das decisões 16, 18 e 19.
- Revisão: o C1 e o N1 estão fechados, sem problemas na 0013. **V1** (média): confirmado com SQL no Postgres local (duas despesas de 9×10^18 cêntimos e o `space_dashboard` dá «bigint out of range»); vai para o R-01 h, com o valor do teto na decisão 17. Sugestão de juntar ao 0013 um assert para a parte negativa do N1: anotada, o caso já é coberto pelo check da 0005, fica para o R-02.
- Semanal, confirmados com SQL no Postgres local (com a 0014 aplicada), sondas em `/workspace/lumina-work/r01d/probe-semanal.sql` e `probe-s5-v1.sql`:
  - **S1** (alta): E, admin, criou um convite de admin, foi removido e voltou a entrar como admin com esse código. Passa à frente como correção no R-01 k.
  - **S2** (alta): depois de B sair, o admin não mudou o título nem cancelou a tarefa aberta de B, e C não confirmou a tarefa que B concluiu («Responsável/executor tem de ser membro do espaço»). Não reverifiquei a parte da Luma. R-01 k.
  - **S5** (média): material marcado em falta depois de comprado fica em falta, e o item continua `bought`. R-01 k.
- Semanal, lidos e não reverificados: S3 e S4 (decisões 18 e 19), S6 e S10 (R-01 h), S7 (R-01 l novo), S8 (R-01 g), S9 e S11 a S21 (lista de baixos no ROADMAP).
- Sem falsos positivos encontrados nesta execução.
- O Claude volta a recomendar fundir a cadeia na `main` e apagar `feat/shopping`. A rotina não faz merge nem apaga ramos; fica com o Filipe (decisões 11 e 20).

## Auditoria do Claude de 10/12/2026
- Relatório «[CLAUDE] Lumina auditoria 2026-12-10», ramo `feat/roadmap`, commit `5d1ce3f`. Tratado nesta execução.
- Confirmados num Postgres local com as migrações 0001 a 0010, antes da 0011:
  - C3 / R-01: membro comum criou tarefa com `points` 100, `status` done, responsável e `planned_by`. Corrigido neste ramo.
  - C1: o criador mudou `amount_cents` de 100 para 1000000 e o `my_balance` passou de 50 para 999950. Fica no R-01 c.
  - C2: quem devia registou um acerto para alguém de fora do espaço e o saldo mudou. A correção depende de decidir quem regista o acerto (quem recebe, ou confirmação). Pergunta anotada abaixo.
  - A1: apagar o espaço falhou com «O espaço precisa de pelo menos um admin». Fica no R-01 f. Apagar a conta continua na decisão 8.
  - A2: depois de reabrir sem confirmação e passar a tarefa a outra pessoa, `executed_by` ficou o executor antigo. Fica no R-01 d.
  - A3: um colega leu `birth_date` e `gender` de outro perfil. Fica no R-01 e.
- O resto das variantes de update do C3 (trocar executor, limpar confirmação, mudar prazo depois de feita) não foi repetido uma a uma nesta execução; entra no R-01 b para ser reproduzido antes da correção.
- Médias e baixas ficaram no fim do ROADMAP. M1, M2, M7 e B8 foram descritos como testados pelo Claude, mas não os voltei a correr aqui.

## Auditoria do Claude de 13/12/2026
- Relatório «[CLAUDE] Lumina auditoria 2026-12-13», ramo `feat/fix-task-update-guard`, commit `6615b6b`. Tratado nesta execução (ramo `feat/fix-expense-update`).
- Confirmados com pgTAP no Postgres local:
  - **N1** (crítica): rateio exato com uma parte em falta saltava a verificação da soma. Corrigido neste ramo (0013).
  - **C1** (crítica, de 10/12): testado outra vez antes da correção, o criador e o admin mudavam o valor. Corrigido neste ramo (0013).
  - **N2** (média): o responsável empurrou um prazo já vencido num update à parte. Vai para o R-01 i, à espera da decisão 14 (opção A ou B).
  - **N3** (média): o admin trocou o executor de uma tarefa confirmada e, ao reabrir, B ficou com +60 e C com -60. Junto ao R-01 d.
  - **N4** (alta): o admin trocou o `user_id` de uma linha de membro e meteu lá outra pessoa. Junto ao R-01 e, que já está à frente na fila.
  - **N5** (baixa): um membro comum criou uma tarefa com `conceived_by` de outra pessoa e `created_at` de há três anos. No R-01 g.
  - Sondas em `/workspace/lumina-work/r01c/probe-anexoB.sql` (anexo B do Claude, corrido com a 0013 já aplicada: N1 4/4 verde, N2 a N5 falham como descrito).
- **N6** (processo): aceite. M1, M2, M3, M7 e B8 passaram para a Fila com caixa (R-01 g e R-01 h), M6 é o R-01 j, M5 juntou-se ao R-04 e M4 ao R-33.
- **N7** (pontos de tarefas criadas por membros) e **N2**: decisões do Filipe (14 e 15 do ROADMAP).
- **N8** (critérios diferentes nos guardas): lido, sem falha hoje; entra no R-01 g.
- Sem falsos positivos encontrados nesta execução. Não reverifiquei M3 a M6 nem B1 a B9 (lidos pelo Claude no código).
- Sugestão de reordenar a fila (polish visual depois da 1.0, adiantar R-26, R-33 e R-47) e de um teste à `information_schema.column_privileges` no R-02: anotadas no ROADMAP, a ordem não mudou sem o Filipe. O 0013 já verifica os privilégios por coluna de `expenses`.
- Nota do Claude: o ramo `infra/github-pro-2026-12-12` traz outro workflow de base de dados (`database-tests.yml`); ao fundir a cadeia pode haver dois CI de BD. Fica para a decisão 11.

## Decisões à espera do Filipe
- Revisto a 20/12/2026 no ramo `feat/fix-owner-guard`: P2 (pendente 27), quando o owner apaga a conta ou sai, a posse passa para o admin mais antigo (A, recomendada pelo Claude) ou fica bloqueado até a passar (B, puxa o R-56). O R-01 f é o próximo; a parte de apagar o espaço pode avançar, a de apagar a conta espera pela 27. Continuam as pendentes 23 a 26.
- Revisto a 16/12/2026 no ramo `feat/fix-profile-columns`: nenhuma decisão nova na «00». Da revisão do Claude de 15/12 ficam quatro perguntas (pendentes 23 a 26 do ROADMAP): M1, se a `spaces_delete` passa a exigir o owner já no R-01 f (por defeito sim, opção A, só antecipa a decisão 18); M2, fundir já e limite de 15 ramos ou manter a fusão a seguir ao R-02; B4, se a política de privacidade (R-55) é escrita pelo Grok; B5, se o R-52 fica bloqueado por não haver Google Play. Revisto a 15/12/2026 no ramo `feat/fix-settlements-c2`: nenhuma decisão nova. Atualizado a 14/12/2026 no ramo `feat/roadmap-decisoes-2`. As decisões 21 (Supabase gratuito até a app estar pronta) e 22 (`feat/shopping` substituído e apagado) ficaram decididas.
- Criar o projeto Supabase de produção (R-53, plano gratuito) precisa de um lugar livre e do OK do Filipe no chat.
- Continuam as decisões 1 a 7, 9, 10, 12 e 13 do ROADMAP (visibilidade do saldo, onboarding, painel web, cor, keystore, alojamento, loja Android, ideias da caixa, data-alvo, direção visual, notificações).

### Bloco visual e 1.0 (PR #16, ramo `feat/visual-v1-chatgpt`, pendente de merge e revisão ADR-035)

- **R-43 (implementado no PR #16, falta validação em dispositivo real):** Logótipo 03 integrado em `app/assets/brand/`, ícones Android legados e adaptativos, splash screen claro/escuro e ícones + favicons corrigidos + `manifest.json` + `index.html` Web.
- **Kit Visual Lumina 1.0 e Manual Mestre (23/12/2026):** fontes locais OFL `Nunito` (400/700) e `Inter` (400/700) em `app/assets/fonts/` (zero CDNs, zero pesos sintéticos); `tokens.json` reconciliado em claro e escuro (`#00796B` no botão principal com texto branco, 5.32:1 WCAG 2.2 AA; `#263D42` sobre `#F7F5EF`, 10.53:1); mascote `luma_estrela.png` integrada via `LuminaMascot` com 8 dp livres à volta; logótipo horizontal em modo escuro sobre pílula branca (pranchas 54 e 57).
- **ADR-032 e ADR-033:** rotas `/onboarding` e `/admin-panel` retiradas da 1.0 com redirecionamento limpo para `/auth` ou `/start`.
- **ADR-035 (em revisão, R-37 e R-38 ainda abertos):** aplicadas as 10 correções do parecer de 23/12 ao ecrã de entrada e primeiros ecrãs representativos (O meu dia, O nosso espaço, Tarefas, Compras, Despesas) com shell responsiva `LuminaScaffold`. Aprovação visual global de R-37/R-38 e propostas pendentes do Manual Mestre (30 páginas, 62 pranchas, Estrela estática, novos ecrãs) aguardam validação do ChatGPT e do Filipe.
- **ADR-036:** sem Realtime na 1.0 (atualização por pull-to-refresh e invalidação de providers após mutação).
- **R-55 (rascunho):** criado `docs/PRIVACIDADE_E_TERMOS_RASCUNHO.md` em pt-PT para revisão e validação jurídica do Filipe (ADR-028).


## Lote 5 (23/12/2026): execução ADR-035 rev3 e preparação rev4
- **PR #17:** fundido em `main` (`f820cfb`).
- **PR #16:** base alterada para `main` e `origin/main` integrado (`fe88550`); **ainda não fundido** (aguarda validação visual das capturas `rev4`).
- **Migrações `0022` e `0023` em dev (`oilmnibrvcvppqzpfnyl`):** confirmadas ainda por aplicar em dev (última aplicada: `0021_task_points_guards`); runbook pronto em [RUNBOOK_0022_0023_DEV.md](RUNBOOK_0022_0023_DEV.md).
- **Decisões visuais ADR-047 a ADR-052:** registadas no Registo Oficial de Decisões e implementadas no PR #16 (Estrela estática da Luma, separadores «O meu dia» e «O nosso espaço», botões integrados de largura total sem FAB em Tarefas e Compras, layout Web desktop em 2 colunas sem atalhos redundantes na AppBar, botão explícito «Atualizar», esqueletos `LuminaSkeletonList`, e barras de progresso WCAG 2.2 AA: Claro `#00796B` sobre `#CBDAD7` com rácio 3,69:1; Escuro `#64E5D2` sobre `#41595B` com rácio 4,88:1).
- **R-55:** segunda versão de rascunho (`v0.2 Rascunho`) em [PRIVACIDADE_E_TERMOS_RASCUNHO.md](PRIVACIDADE_E_TERMOS_RASCUNHO.md), baseada na SQL real de `0020` e `0022`.
- **R-43:** pacote de validação em dispositivo real preparado no Drive do projeto (APK debug + checklists Samsung, splash, ícone adaptativo, PWA e acessibilidade); testes em dispositivo real ainda **não** realizados.
- **Ramos remotos:** 42 ramos analisados em [PROPOSTA_LIMPEZA_RAMOS.md](PROPOSTA_LIMPEZA_RAMOS.md) (2 a manter, 38 já fundidos candidatos a eliminar após OK, 2 não fundidos a rever); zero ramos eliminados.
