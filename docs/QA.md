# Checklist Manual de QA (Lumina 1.0)

Lista prática de verificação manual por ecrã, cobrindo os requisitos funcionais RF-01 a RF-32 e a qualidade de lançamento.
Testar em Android (360 dp) e Web, nos temas claro e escuro, com texto normal e escala 1.5x.

## 1. Entrada, Conta e Privacidade (RF-01 a RF-04, RF-29 a RF-32)
- [ ] **RF-01 (Registo e entrada):** criar conta com email e palavra-passe; validar mensagens claras em pt-PT para credenciais inválidas ou campos vazios; sair da conta limpa o espaço atual em memória.
- [ ] **RF-02 (Recuperação de palavra-passe):** usar «Esqueci-me da palavra-passe» em `/auth`, abrir o link de recuperação e definir nova palavra-passe em `/reset-password`.
- [ ] **RF-03 (Perfil e conta):** abrir `/account`, alterar o nome visível e confirmar que atualiza nos cartões e listas.
- [ ] **Tema de cor (ADR-064):** em `/account`, «Aparência», trocar entre Azul Lumina e Verde-água, em claro, escuro e sistema. Fechar e abrir a app e confirmar que a escolha ficou. Com o Verde-água escolhido, terminar sessão e confirmar que a entrada continua azul. No editor de uma divisão, confirmar que os filtros e a seleção seguem o tema.
- [ ] **Avatares (ADR-066):** em `/account`, «O meu avatar e os meus animais», criar o meu avatar, mudar peças e cores, guardar e confirmar que aparece nos Membros, também a outra pessoa do espaço. Juntar um animal, mudar-lhe o nome e apagá-lo. Sair do editor sem guardar pede confirmação. Precisa da migração `0041`.
- [ ] **RF-04 (Apagar conta):** em `/account`, apagar a conta com confirmação; confirmar remoção dos dados pessoais e manutenção dos saldos do espaço como «Membro removido».
- [ ] **RF-29 / RF-30 (Privacidade e transparência):** abrir `/privacy`, confirmar explicação clara em pt-PT sobre dados guardados, direitos e ausência de rastreio externo.
- [ ] **RF-31 (Exportar os meus dados):** em `/privacy`, tocar em «Exportar os meus dados» e confirmar JSON apenas do próprio utilizador.
- [ ] **RF-32 (Erros amigáveis):** simular ausência de rede e confirmar mensagem pt-PT sem jargão técnico nem stacktrace, com botão «Tentar outra vez».

## 2. Espaços, Convites e Membros (RF-05 a RF-11)
- [ ] **RF-05 (Criar e alternar espaços):** em `/spaces`, criar casa, garagem ou armazém; alternar entre espaços e confirmar atualização imediata do painel e das listas.
- [ ] **RF-06 (Renomear e apagar espaço):** confirmar que apenas o owner consegue renomear ou apagar o espaço; admin convidado e membro comum não veem ou não executam eliminação.
- [ ] **RF-07 (Convidar por código ou link):** em `/members`, criar convite como admin escolhendo papel (membro ou admin), copiar código e ligação (`WEB_BASE_URL` quando definido).
- [ ] **RF-08 (Aceitar convite):** abrir `/invite/<código>` ou colar a ligação completa em `/spaces`; testar convite inválido/expirado e confirmar botão «Ir para Espaços».
- [ ] **RF-09 (Revogar convite):** revogar convite pendente e confirmar que deixa de poder ser aceite.
- [ ] **RF-10 (Gerir membros e papéis):** promover/despromover membro e remover membro; confirmar que o owner está protegido contra despromoção ou remoção por outros admins.
- [ ] **RF-11 (Sair do espaço e visibilidade):** testar sair do espaço (com aviso se saldo diferente de zero, e bloqueio se for último admin); testar interruptores de visibilidade (despesas e tarefas de outros) e opt-in no ranking.

## 3. Planta Simbólica (RF-12 a RF-14)
- [ ] **RF-12 (Aplicar modelo ou começar em branco):** em `/floorplan`, aplicar modelo de planta ou criar planta vazia.
- [ ] **RF-13 (Gerir divisões):** criar, editar e apagar divisões como admin; confirmar que membro comum vê mas não altera.
- [ ] **RF-14 (Acessibilidade da planta):** alternar para «Ver em lista acessível», confirmar divisões, contagem de tarefas em aberto e navegação por teclado/leitor de ecrã sem overflow a 1.5x.
- [ ] **Personalizar uma divisão (ADR-054):** como admin, tocar numa divisão, «Personalizar divisão», mudar o chão e as paredes, adicionar, mover, rodar e retirar um objeto, desfazer e guardar. Confirmar que um membro comum vê a decoração e não vê o botão, e que sair com alterações pede confirmação. Precisa da migração `0039`.
- [ ] **Mudar a cor (ADR-062):** no editor, escolher um objeto, «Cor», mudar uma parte, ver a prévia, desfazer e guardar. Confirmar que numa planta só o vaso muda. Precisa da migração `0040`.
- [ ] **Regar e podar (ADR-063):** como membro comum, tocar numa divisão com plantas, regar e podar. Confirmar o estado e o tamanho por escrito, que uma planta jovem não se poda e que a lista de divisões diz quantas estão murchas. Precisa da migração `0040`.
- [ ] **Pedras brancas (ADR-065):** no editor, escolher uma planta, «Cor», ligar «Pedras brancas», guardar e voltar a abrir. Confirmar que começam desligadas e que um sofá não tem a opção. Precisa da migração `0041`.
- [ ] **Imagens ilustradas:** abrir uma planta com muitos objetos num telemóvel real e confirmar que o nome das divisões se lê e que a app não fica lenta.

## 4. Tarefas e Compras Ligadas (RF-15 a RF-21)
- [ ] **RF-15 (Criar e editar tarefa):** em `/tasks`, criar tarefa com título, divisão, prazo, responsável e pontos (0 a 100); abrir detalhe e editar campos.
- [ ] **RF-16 (Ciclo de vida da tarefa):** iniciar (`in_progress`), concluir (`done`), verificar (respeitando regra de verificação), cancelar, reabrir e apagar.
- [ ] **RF-17 (Crédito CPE):** confirmar conceção, planeamento e execução visíveis no detalhe da tarefa.
- [ ] **RF-18 (Materiais em falta -> Compras):** marcar um material como em falta numa tarefa e confirmar criação automática na lista de compras ligada à tarefa.
- [ ] **RF-19 (Gerir lista de compras):** em `/shopping`, adicionar artigo, ajustar quantidade, marcar como comprado, cancelar e apagar.
- [ ] **RF-20 (Filtros de tarefas e compras):** testar atalhos filtrados a partir do painel (minhas tarefas, atrasadas, compras em falta).
- [ ] **RF-21 (Estados de lista):** verificar carregamento (esqueleto), estado vazio com botão de criar e erro com «Tentar outra vez».

## 5. Despesas, Rateio e Acertos (RF-22 a RF-24)
- [ ] **RF-22 (Criar despesa):** em `/expenses`, criar despesa com rateio igual, por partes (pesos) e por valores exatos; testar também criação a partir de um artigo de compras ou de uma tarefa.
- [ ] **RF-23 (Registar acerto):** registar acerto entre membros e confirmar atualização imediata do saldo pessoal e do painel do espaço.
- [ ] **RF-24 (Apagar despesa ou acerto):** confirmar que apenas quem criou e pagou (ou admin) apaga despesa, e apenas admin apaga acerto, com recálculo imediato dos saldos.

## 6. Painéis, Pontos e Assistente Luma (RF-25 a RF-28)
- [ ] **RF-25 (Painel pessoal e do espaço):** em `/dashboard`, confirmar resumo das minhas tarefas, saldo pessoal, visão por divisões, ranking opt-in e saldos do espaço.
- [ ] **RF-26 (Pontos):** em `/points`, confirmar histórico de pontos com motivos em pt-PT e total igual ao painel; testar ajuste manual de pontos pelo admin com nota obrigatória.
- [ ] **RF-27 (Regras da Luma):** em `/luma`, criar, editar e apagar regra recorrente; confirmar pré-visualização da próxima proposta.
- [ ] **RF-28 (Propostas da Luma):** pedir proposta, rever tarefas sugeridas antes de aprovar, aprovar (gera tarefas) ou rejeitar sem efeitos secundários.

## 7. Qualidade Transversal (i18n, Acessibilidade, Desempenho e Builds)
- [ ] Todos os textos visíveis em português europeu informal (pt-PT), sem inglês, pt-BR nem travessões.
- [ ] Todos os botões de ícone com tooltip e alvos de toque mínimos de 48x48 dp.
- [ ] Zero overflows a 360 dp com `TextScaler` 1.5x nos ecrãs principais (claro e escuro).
- [ ] Compilação Web (`flutter build web --release`) abre `/auth` e `/invite/<código>` sem `#`.
- [ ] APK release arm64 instala e abre sem falhas num dispositivo Android real (R-43).
