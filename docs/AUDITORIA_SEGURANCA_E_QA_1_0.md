# Auditoria de segurança e QA da Lumina 1.0

**Data:** 28/12/2026. **Tipo:** só leitura. Nada foi alterado no código, na base de dados de produção nem no alojamento.

## 1. Conclusão em 1 minuto

**A base está sólida, mas a 1.0 ainda não deve ser dada por fechada.** Não encontrei falhas críticas nem altas. Há 11 pontos médios de segurança, privacidade e dados (A-01 a A-11), e a maioria resolve-se com alterações pequenas.

| Área | Estado | Porquê |
|---|---|---|
| Isolamento entre espaços | 🟢 Bom | As 22 tabelas têm regras de acesso, e as leituras de outro espaço que tentei não devolveram nada |
| Funções da base de dados | 🟢 Bom | Nenhuma se pode chamar sem sessão, e todas têm `search_path` fixo |
| Testes da base de dados | 🟢 Bom | 1323 verificações passam com todos os PRs da 1.0 juntos |
| Privacidade dentro do espaço | 🟡 A corrigir | Notas de pontos visíveis a mais, e despesas entre terceiros |
| Site publicado | 🟡 A corrigir | Aceita ligações sem cifra e carrega uma medição que a política nega |
| Rede fraca | 🟡 A corrigir | Uma despesa pode ficar repetida, e os pedidos não têm tempo limite |
| Cópias de segurança | 🔴 Por fechar | É a prioridade 1 da 1.0 (R-53) e continua em aberto |

### O que fazer antes de fechar a 1.0

1. Ativar o redirecionamento para `https` (A-01) e desligar a medição da Cloudflare (A-02). São opções do painel, sem código.
2. Tratar da verificação de programador do Android (A-03).
3. Fechar as cópias de segurança (A-04).
4. Corrigir A-05 a A-09 num PR só de correções.
5. Correr a lista da secção 6 no site e no APK finais.

## 2. O que foi auditado

| Versão | Commit | Para quê |
|---|---|---|
| `main` | `1c31532` | O que está integrado hoje |
| PR #58 | `1d8b4da` | Endurecimento e acessibilidade |
| PR #59 | `2aee499` | Prioridades da 1.0 |
| PR #60 | `405ac06` | Editor de avatares |
| PR #61 | `6067799` | Personalização dos espaços |
| PR #62 | `9f21c27` | Cores e plantas |
| PR #63 | `f248fd4` | Azul Lumina |
| PR #64 | `b5ec10e` | Correção da confirmação de tarefas |

Juntei tudo numa cópia descartável, porque a 1.0 vai ser a soma destes PRs. As migrações estão em `backend/supabase/migrations/` (`0001` a `0041`).

**Como ler a coluna «Prova»:**

- **Testado:** reproduzi numa base de dados local ou observei no site publicado.
- **Lido:** confirmei no código, sem executar.
- **Anterior:** vem da auditoria de 27/12/2026 e a leitura atual não a contradiz.

**O que não verifiquei:** não corri os testes Flutter (não havia Flutter neste ambiente), não testei num telemóvel, não entrei com uma conta em produção e não vi as definições dos painéis da Supabase e da Cloudflare.

## 3. Segurança

### 3.1 O que está bem

- **Acesso sem sessão:** quem não entrou não lê nenhuma tabela nem chama nenhuma função.
- **Funções:** são 54, todas com `search_path` fixo. 37 correm com permissões elevadas e só 23 dessas se podem chamar com sessão.
- **Convites:** código longo e aleatório, com 7 dias de validade, usado uma só vez. Deixa de servir se quem convidou já não for admin.
- **Dono do espaço:** outro admin não o consegue despromover nem expulsar (testado).
- **Tarefas confirmadas:** quem as fez não as consegue reabrir para mexer nos pontos (testado).
- **Android:** as cópias automáticas do sistema estão desligadas, por isso a sessão não vai para a nuvem do telemóvel.
- **Chaves:** não há chaves no código, e a app nunca usa a `service_role`.
- **Mensagens de erro:** são em português e não mostram detalhes técnicos.
- **Convites na Web:** a página do convite não passa o endereço a outros sites.

### 3.2 Quem pode fazer o quê, tabela a tabela

«Admin» e «membro» são sempre **do próprio espaço**. Quem é de fora não vê nada.

| Tabela | Ler | Criar | Alterar | Apagar | Nota |
|---|---|---|---|---|---|
| `profiles` | O próprio e quem partilha um espaço | O próprio | O próprio | Só com a conta | 🟢 |
| `spaces` | Membros | O próprio | Dono | Dono | 🟢 |
| `space_members` | Membros | Só por função | Admin | Admin ou o próprio | 🟢 |
| `space_invites` | Admin | Admin | Ninguém | Admin | 🟡 A-16 |
| `floorplan_templates` e `floorplan_template_zones` | Todos com sessão nos modelos gerais, membros nos do espaço | Admin | Admin | Admin | 🟢 |
| `floorplans` e `zones` | Membros | Admin | Admin | Admin | 🟡 A-17 |
| `zone_styles` e `zone_objects` | Membros | Admin | Admin | Admin | 🟢 |
| `zone_plants` | Membros | Admin | Membros, só regar e podar | Com o objeto | 🟢 |
| `tasks` | Conforme a visibilidade | Membros | Admin, criador ou responsável | Admin, ou criador antes de confirmada | 🟡 A-08 |
| `task_supplies` | Quem vê a tarefa | Quem edita a tarefa | Quem edita a tarefa | Quem edita a tarefa | 🟢 |
| `shopping_items` | Membros | Membros | Membros | Admin ou quem juntou | 🟢 |
| `points_events` | O próprio, admin e quem está no ranking | Só por função | Ninguém | Ninguém | 🟡 A-05 |
| `expenses` e `expense_shares` | Conforme a visibilidade | Só por função | Admin ou criador, só título e data | Admin, ou quem criou e pagou | 🟡 A-06 |
| `settlements` | Conforme a visibilidade | Quem recebe, ou admin | Ninguém | Admin | 🟡 A-07 |
| `task_rules` e `task_rule_members` | Membros | Admin | Admin | Admin | 🟡 A-17 |
| `luma_proposals` e `luma_proposal_items` | Admin | Só por função | Só por função | Ninguém | 🟢 |

### 3.3 Achados médios

| N.º | O que acontece | O que fazer | Prova |
|---|---|---|---|
| **A-01** | O site responde em `http://` sem passar para `https://`, e não diz ao navegador para usar sempre `https`. Numa rede pública, alguém podia ler ou alterar a página. | Na Cloudflare: ligar «Always Use HTTPS» e depois HSTS. Gratuito. | Testado |
| **A-02** | O site carrega a medição de visitas da Cloudflare, mas a política diz «não usamos ferramentas de rastreio» e não a menciona. | **Recomendado:** desligar a medição no painel. Alternativa: explicá-la na política. | Testado |
| **A-03** | A Google vai exigir que os programadores se registem para instalar APK fora da loja. Começou em 4 países, para certas lojas, e alarga-se a todos em 2027. | Ver a secção 3.4. | Páginas oficiais |
| **A-04** | As cópias de segurança (R-53) continuam por fechar, e o plano gratuito da Supabase pausa um projeto ao fim de 1 semana sem uso. | Definir quem faz a cópia, quando e onde, e **testar uma reposição**. | Lido |
| **A-05** | Quem aceita aparecer no ranking expõe aos outros membros o histórico completo de pontos, com as notas que o admin escreveu. | Mostrar aos outros só o total. O histórico fica para o próprio e para o admin. | Testado |
| **A-06** | Um membro pode registar uma despesa entre duas outras pessoas, sem ter pago nem participado. | **Recomendado:** exigir que quem regista pague ou participe, exceto se for admin. Alternativa: permitir e avisar os envolvidos. Falta a tua decisão. | Testado |
| **A-07** | Se a rede falhar depois de gravar, a app mostra erro. Ao tentar outra vez, a despesa ou o acerto fica repetido. | Dar a cada pedido um número único, que a base de dados só aceita uma vez. | Lido |
| **A-08** | Um admin com um ecrã desatualizado pode reabrir ou cancelar uma tarefa que entretanto foi confirmada. | Enviar o estado que o ecrã mostrava. Se já mudou, avisar e atualizar. | Lido |
| **A-09** | Alguns campos de texto têm limite na app mas não na base de dados. | Pôr limites também na base de dados. | Testado |
| **A-10** | Se abrires o link do email noutro aparelho ou navegador, a entrada falha sem explicação. | Mostrar «Abre o link no aparelho onde o pediste» e um botão para pedir outro. | Anterior |
| **A-11** | Na Web não há uma lista de origens permitidas para código. Se um dia entrar código estranho na página, a sessão fica ao alcance dele. | Criar uma política de conteúdo, primeiro só a registar problemas e depois a bloquear. | Testado |

### 3.4 A-03 em detalhe: instalar o APK em 2027

A distribuição por APK direto (ADR-026) continua possível, mas quem não se registar passa a dar mais trabalho a quem instala: ativar opções de programador, reiniciar, esperar 24 horas e confirmar avisos.

| Opção | Custo | Limite | Quando serve |
|---|---|---|---|
| **A. Conta de distribuição limitada (recomendada)** | Gratuita, sem documento de identificação | 50 aparelhos, autorizados um a um | Agora, para a família e os primeiros utilizadores |
| **B. Conta de distribuição completa** | 25 USD, uma vez | Sem esse limite | Quando a app for pública. Obriga a rever o orçamento zero |
| **C. Não registar** | Nada | Instalação difícil | Só enquanto a regra não chegar a Portugal |

A opção A pode passar a B mais tarde, mas não o contrário. As páginas oficiais dizem «2027» sem data para Portugal, por isso convém tratar já. A versão Web não é afetada.

Fontes: [visão geral](https://developer.android.com/developer-verification), [perguntas frequentes](https://developer.android.com/developer-verification/guides/faq) e [distribuição limitada](https://developer.android.com/developer-verification/guides/limited-distribution).

### 3.5 Achados baixos

| N.º | O que acontece | O que fazer | Prova |
|---|---|---|---|
| A-12 | O motor gráfico e um tipo de letra vêm dos servidores da Google em todas as visitas. A política só fala de «alguns caracteres». | Compilar com `--no-web-resources-cdn` e incluir o tipo de letra na app, ou corrigir a política | Testado |
| A-13 | A palavra-passe pode ter só 6 caracteres. | Subir para 10, na app e na Supabase. Falta a tua decisão | Lido |
| A-14 | Ao recuperar a conta, repetir a palavra-passe antiga dá um erro genérico, e o ecrã não tem saída. | Explicar o motivo e juntar «Sair» | Lido |
| A-15 | Um título só com espaços é aceite pela base de dados nas tarefas. | Exigir texto | Testado |
| A-16 | A base de dados deixa um admin escolher o código e a validade de um convite. A app não o faz. | Gerar sempre os dois no servidor | Testado |
| A-17 | A base de dados aceita divisões fora da grelha e uma posição negativa na rotação da Luma. | Juntar limites | Testado |
| A-18 | O papel com sessão tem permissões técnicas de que não precisa em tabelas antigas. As regras de acesso impedem o uso. | Retirá-las | Testado |
| A-19 | A exportação dos dados não inclui regras da Luma, convites nem o que é novo na planta. | Completar a função | Testado |
| A-20 | A data de um acerto pode ser escolhida por quem fala diretamente com a base de dados. | Usar sempre a hora do servidor | Testado |

## 4. Desempenho e experiência

### 4.1 Web de computador

| N.º | O que acontece | Peso | O que fazer | Prova |
|---|---|---|---|---|
| D-01 | A primeira visita descarrega cerca de 1,2 MB de código, mais o motor gráfico. A página de entrada levou 3 a 4 segundos numa ligação de servidor. | Médio | Mostrar o logótipo e uma mensagem enquanto carrega, em vez de fundo vazio | Testado |
| D-02 | O editor da divisão redesenha o ecrã inteiro a cada movimento. | Baixo | Redesenhar só a divisão e o objeto | Lido |
| D-03 | Na Web, mudar a cor de uma imagem ilustrada faz as contas na mesma linha do ecrã, o que pode causar soluços. Hoje não se nota, porque as imagens ainda não estão no repositório. | Médio, quando entrarem | Entregar imagens já reduzidas (384 px) e preparar uma de cada vez | Lido |
| D-04 | O fundo e a barra do navegador continuam em verde no arranque, mesmo com o tema azul. | Baixo | Alinhar com o logótipo novo | Lido |

### 4.2 Android

| N.º | O que acontece | Peso | O que fazer | Prova |
|---|---|---|---|---|
| D-05 | Os pedidos não têm tempo limite (só um tem). Com rede fraca, um ecrã pode ficar muito tempo a carregar. | Médio | Limite de 15 segundos, com «Tentar outra vez» | Lido |
| D-06 | Tarefas e Compras montam todos os cartões de uma vez. Com centenas, a lista fica pesada em telemóveis modestos. | Médio | Montar só os visíveis, como já se faz nas Despesas | Lido |
| D-07 | Os dados não se atualizam ao voltar à app, só ao puxar ou ao recarregar. | Baixo | Atualizar ao regressar, se passou mais de 1 minuto | Lido |
| D-08 | A pasta das imagens está vazia. Os objetos usam o desenho em código, por isso nada falha. | Informação | Juntar as imagens uma a uma, já reduzidas | Lido |

### 4.3 Base de dados

Medi num espaço de teste com 5000 tarefas e 2000 despesas:

| Pedido | Hoje | Depois da melhoria |
|---|---|---|
| Listar 200 tarefas | 64 ms | 2,9 ms |
| Saldos das despesas | 69 ms | Por medir |
| Painel do espaço | 6,5 ms | Não precisa |

- **D-09 (médio, sem pressa):** a regra de acesso é verificada linha a linha. Verificá-la uma vez por pedido deu um ganho de cerca de 22 vezes. Só se nota em espaços grandes.
- **D-10 (baixo):** faltam índices em algumas ligações entre tabelas, sobretudo acertos, convites, regras e propostas.

### 4.4 Estados de erro e pormenores de uso

| N.º | O que acontece | O que fazer | Prova |
|---|---|---|---|
| U-01 | A planta diz «Em dia» enquanto as tarefas carregam, se falharem, ou se a pessoa não puder ver as dos outros. | Mostrar «A verificar» ou «Sem informação» | Lido |
| U-02 | Se o saldo falhar, desaparece também o botão de criar despesa. | Separar o botão do saldo | Lido |
| U-03 | Despesas e acertos mostram só os 200 mais recentes, sem o dizer. | Juntar «Ver mais» | Lido |
| U-04 | A Luma mostra sempre 10 pontos por tarefa na proposta, mesmo que a regra tenha outro valor. | Somar os pontos reais | Lido |
| U-05 | Depois de aprovar uma semana, a Luma volta a sugerir o mesmo período, que é recusado. | Sugerir o dia a seguir ao último aprovado | Testado |
| U-06 | Apagar uma regra esvazia as propostas antigas que a usaram. | Guardar o título na proposta | Testado |
| U-07 | Cancelar uma tarefa deixa os materiais dela na lista de compras. | Perguntar o que fazer. Falta a tua decisão | Testado |
| U-08 | Reabrir uma tarefa de quem já saiu mantém essa pessoa como responsável. | Limpar o responsável e avisar | Testado |
| U-09 | «Comprado» não tem volta na app, embora a base de dados permita. | Juntar «Anular» | Testado na base de dados |
| U-10 | O histórico das tarefas é cortado pela data de criação, e não pela de conclusão. | Ordenar pela conclusão | Lido |
| U-11 | No editor, passar diretamente de uma divisão para outra pode levar o rascunho atrás. | Reiniciar o editor quando a divisão muda | Lido |
| U-12 | A app liga à política de privacidade, mas não aos termos. | Juntar a ligação | Lido |

## 5. Notas para quem integra a 1.0

- **Ordem das migrações:** a produção tem `0001` a `0037`. As `0038` a `0041` têm de ser aplicadas por ordem, com o OK do Filipe, **antes** de publicar a app. Sem a `0039` e a `0040`, a planta abre com um aviso de erro.
- **Conflitos esperados:** o PR #60 e a cadeia #61, #62 e #63 acrescentam textos no fim do mesmo ficheiro (`app_pt_PT.arb`). Resolve-se mantendo os dois lados. O PR #64 toca também em `docs/STATUS.md`.
- **Avatares:** o editor do PR #60 ainda não está ligado a nenhum ecrã nem à base de dados.
- **Versão:** a app ainda diz `0.1.0`. Tem de passar a `1.0.0` antes do candidato final.
- **Documentos desatualizados:** o `CLAUDE.md` ainda indica a paleta antiga (a ADR-064 mudou-a), a ADR-065 não está no repositório, e o `STATUS.md` começa num estado de 26/12/2026.
- **Repositório público:** qualquer pessoa lê o código, estes documentos e os APK guardados nas execuções. Se deve ser privado, essa decisão continua por tomar.

## 6. Lista de verificação em produção

Faz esta lista **depois** de publicar a versão final. Demora menos se tiveres tudo preparado.

### 6.1 Preparação

- [ ] Um computador com Chrome e um telemóvel Android.
- [ ] Duas contas de teste: **Ana** (dona do espaço) e **Rui** (membro), com emails a que tenhas acesso.
- [ ] Um espaço só para testes, chamado «Teste 1.0». Não uses os dados da tua casa.
- [ ] Confirmação, de quem publicou, de que as migrações `0038` a `0041` estão aplicadas e de que há uma cópia de segurança feita antes.

**Regra:** se um passo marcado com ⛔ falhar, a 1.0 não fecha. Aponta o número do passo e tira uma captura de ecrã.

### 6.2 Site no computador (https://lumina.indole.pt)

| Feito | Passo | O que deves ver |
|---|---|---|
| [ ] | ⛔ 1. Escreve `http://lumina.indole.pt`, sem o «s» | O endereço passa sozinho a `https` |
| [ ] | 2. Abre o site numa janela privada | A entrada aparece em poucos segundos, em azul, sem erros |
| [ ] | ⛔ 3. Cria a conta da Ana | Aviso para confirmar o email, que chega em poucos minutos |
| [ ] | ⛔ 4. Abre o link do email no mesmo navegador | Ficas dentro da app |
| [ ] | 5. Abre outra vez o mesmo link, noutra janela privada | Aviso claro de que já não serve |
| [ ] | ⛔ 6. Sai e entra com palavra-passe. Repete com o Google | Entras das duas formas |
| [ ] | ⛔ 7. Pede para recuperar a palavra-passe e define uma nova | A nova funciona e a antiga não |
| [ ] | 8. Cria o espaço «Teste 1.0» | Abre logo o painel do espaço |
| [ ] | 9. Aplica um modelo de planta | As divisões aparecem com o nome inteiro |
| [ ] | 10. Personaliza uma divisão: chão, sofá, cor do sofá e uma planta. Guarda | Depois de recarregar a página, está tudo igual |
| [ ] | 11. Muda qualquer coisa e tenta sair sem guardar | A app pergunta se queres mesmo sair |
| [ ] | 12. Alarga e estreita a janela | Nada fica cortado nem sobreposto |
| [ ] | 13. Usa só a tecla Tab na entrada e no painel | Vês sempre onde estás |
| [ ] | 14. Na Conta, troca de tema de cor e de claro para escuro | Tudo continua legível, e a escolha mantém-se ao reabrir |

### 6.3 Duas pessoas ao mesmo tempo

Ana no computador, Rui no telemóvel.

| Feito | Passo | O que deves ver |
|---|---|---|
| [ ] | ⛔ 15. A Ana cria um convite e o Rui abre a ligação | O Rui vê o nome do espaço, aceita e entra |
| [ ] | 16. O Rui sai e tenta usar o mesmo convite | O convite já não serve |
| [ ] | ⛔ 17. O Rui procura outros espaços da Ana | Só vê o «Teste 1.0» |
| [ ] | 18. A Ana cria uma tarefa com prazo para o Rui, e o Rui conclui-a | A Ana vê a tarefa à espera de confirmação |
| [ ] | ⛔ 19. A Ana confirma a tarefa | O Rui ganha os pontos uma só vez |
| [ ] | 20. O Rui marca um material em falta numa tarefa dele | Aparece nas compras |
| [ ] | ⛔ 21. A Ana regista 30,00 € a dividir pelos dois | O Rui deve 15,00 € e a Ana tem 15,00 € a receber |
| [ ] | ⛔ 22. A Ana regista que o Rui lhe pagou 15,00 € | Os dois saldos ficam a zero |
| [ ] | 23. A Ana regista uma despesa só dela e desliga ao Rui a visibilidade das despesas | O Rui não vê essa despesa, mas continua a ver as que partilha |
| [ ] | 24. O Rui rega uma planta | A Ana vê a mudança depois de atualizar |
| [ ] | 25. A Ana cria uma regra semanal, pede uma proposta à Luma e aprova-a | As tarefas aparecem com responsável e prazo |

### 6.4 APK no Android

| Feito | Passo | O que deves ver |
|---|---|---|
| [ ] | ⛔ 26. Instala o APK assinado | Instala e abre. O nome é «Lumina» |
| [ ] | ⛔ 27. Instala por cima de uma versão anterior com a mesma assinatura | Não perdes a sessão |
| [ ] | ⛔ 28. Entra com o Google | Voltas à app já com sessão |
| [ ] | 29. Abre no telemóvel o link de confirmação de um email pedido na app | Abre a app e ficas com sessão |
| [ ] | 30. Põe a letra do telemóvel no máximo | Consegues ler e tocar em tudo |
| [ ] | 31. Usa o botão «voltar» do telemóvel em cada ecrã | Nunca ficas preso nem sais sem querer |
| [ ] | 32. Liga o TalkBack e percorre o painel e a planta em lista | Os botões dizem o que fazem |

### 6.5 Rede fraca e erros

| Feito | Passo | O que deves ver |
|---|---|---|
| [ ] | 33. Em modo de avião, abre Tarefas | Mensagem simples e «Tentar outra vez» |
| [ ] | 34. Volta a ligar a rede e carrega em «Tentar outra vez» | A lista aparece |
| [ ] | ⛔ 35. Regista uma despesa e corta a rede ao carregar em «Criar». Liga a rede e **atualiza a lista antes de repetir** | A despesa aparece uma vez ou nenhuma. Nunca duas |
| [ ] | 36. Abre a mesma tarefa nos dois aparelhos, confirma num e cancela no outro | A app avisa que a tarefa mudou |

O passo 36 só passa depois de corrigido o A-08. Se o A-07 ainda não estiver corrigido, no passo 35 não carregues duas vezes em «Criar».

### 6.6 Privacidade e fecho

| Feito | Passo | O que deves ver |
|---|---|---|
| [ ] | 37. Exporta os dados do Rui | Ficheiro só com dados dele e do que ele pode ver |
| [ ] | ⛔ 38. Apaga a conta do Rui | Ele já não entra, e na Ana aparece «Membro removido» |
| [ ] | 39. Abre a política de privacidade e os termos | As páginas abrem e o que dizem é verdade |
| [ ] | 40. Apaga o espaço «Teste 1.0» e a conta da Ana | Não fica nada de teste |
| [ ] | ⛔ 41. Confirma que houve uma reposição de teste da cópia de segurança | Há data e resultado apontados |

### 6.7 Decisão final

- **Fecha:** todos os ⛔ passaram, e o resto está corrigido ou aceite por escrito.
- **Não fecha:** falhou pelo menos um ⛔. Corrige-se, cria-se um novo candidato e repetem-se os ⛔ e a parte que falhou.

| Campo | Valor |
|---|---|
| Versão e commit testados | |
| Data | |
| Telemóvel e versão do Android | |
| Navegador | |
| Passos que falharam | |
| Decisão do Filipe | |
