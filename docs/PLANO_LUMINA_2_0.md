# Plano da Lumina 2.0

**Data:** 28/12/2026. **Plataformas:** Android e Web. O iOS está fora do âmbito.

**Quando começa:** depois de a 1.0 estar publicada e de o Filipe dar o OK. Este plano não altera nada por si.

## 1. A 2.0 em 1 minuto

A 1.0 organiza a casa. A 2.0 dá vontade de voltar a ela, sem deixar de ser simples nem de ser gratuita no essencial.

| Pilar | O que muda para quem usa | Decisões de origem |
|---|---|---|
| 🎨 **Loja de personalização** | Pedras brancas, móveis, plantas e roupas por valores simbólicos | ADR-065 |
| 🏡 **Casa viva** | A planta reage ao que a família faz, com objetivos em conjunto | ADR-054, ADR-062, ADR-063 |
| ✨ **Luma mais útil** | Distribuição mais justa, avisos de manutenção e compras sugeridas | ADR-042 |

### Princípios que não mudam

- **Tarefas, compras, despesas e saldos nunca se pagam.** Só se vende decoração.
- **Custo fixo zero.** Só há comissão quando há uma venda.
- **Nada de pressão:** sem caixas surpresa, contagens decrescentes, sequências diárias a perder ou publicidade.
- **Original:** inspirada em jogos de gestão de casas, sem nomes, imagens nem sons de terceiros.
- **Para todos:** cumpre WCAG 2.2 AA, e nenhuma informação depende só da cor, do som ou do movimento.
- **Sem serviços de IA pagos:** a Luma funciona com regras claras, que se conseguem explicar.

### O que precisa do teu OK antes de começar

| N.º | Decisão | Recomendação | Alternativa |
|---|---|---|---|
| 1 | Como cobrar itens de 0,20 € | Cesto com mínimo de 2,00 € | Pacotes temáticos já fechados |
| 2 | De quem é o que se compra | Casa: do espaço. Avatar: da pessoa | Tudo da pessoa que pagou |
| 3 | Onde se paga no Android | No site, aberto a partir da app | Só vender na Web |
| 4 | Fórmula da distribuição justa | Pontos com pesos por papel | Contagem simples de tarefas |
| 5 | Crianças | Perfil sem conta, criado por um adulto | Só avatares, sem perfil próprio |
| 6 | Som | Desligado de origem | Ligado de origem |

## 2. De onde partimos

Analisei o `main` (`1c31532`) e os PRs #58 a #64, que formam a 1.0.

| Peça da 1.0 | O que já dá | O que falta para a 2.0 |
|---|---|---|
| Objetos da planta (`zone_objects`) | 52 objetos, 20 por divisão e 200 por espaço | A lista é fixa na base de dados: cada objeto novo obriga a uma migração |
| Cores por parte (`colors`) | Campo opcional, já aceita ausência de valor | Não há lugar para extras, como as pedras brancas |
| Plantas (`zone_plants`) | Regar, podar, crescer e murchar | Mais interações e estados |
| Imagens (`app/assets/decor/`) | Entram pelo nome, com desenho de reserva | As imagens, que ainda não estão no repositório |
| Editor de avatares (PR #60) | Pessoas, cães e gatos, com validação | Ligação à app e gravação na base de dados |
| Luma (`task_rules`, `luma_proposals`) | Regras diárias, semanais e mensais, com rotação | Equidade, manutenção e compras |
| Pontos (`points_events`) | Histórico que não se altera | Objetivos em conjunto |

**Uma boa notícia da análise:** a 1.0 guarda a chave de um objeto mesmo que não o conheça. Uma app antiga que abra uma divisão com um móvel da 2.0 não o apaga ao gravar.

**Um cuidado:** a app antiga não envia campos que não conhece. A base de dados tem de tratar «não veio» como «mantém», e nunca como «apaga». É o que a `0040` já faz com as cores.

## 3. Loja de personalização

### 3.1 O que se vende

Os valores são exemplos para validares.

| Família | Exemplos | Preço indicativo | Fica com |
|---|---|---|---|
| Acabamentos | Pedras brancas, casca de pinheiro, musgo | 0,20 € | Espaço |
| Plantas | Bonsai, girassol, trepadeira | 0,30 € a 0,50 € | Espaço |
| Móveis | Canto de leitura, cozinha rústica, quarto infantil | 0,40 € a 0,80 € por peça | Espaço |
| Pacotes | «Varanda verde», «Oficina arrumada», «Sala de inverno» | 2,00 € a 3,00 € | Espaço |
| Roupa e acessórios | Casacos, chapéus, óculos, mochilas | 0,30 € a 0,60 € | Pessoa |
| Animais | Coleiras, camas, brinquedos | 0,30 € a 0,50 € | Espaço |

**Regras do catálogo:**

- Tudo o que existe na 1.0 continua gratuito para sempre.
- As pedras brancas são um **extra**: põem-se e tiram-se, e a terra escura continua a ser a de origem.
- Apoios de mobilidade, tons de pele, aparelhos auditivos e outras peças de representação **nunca se pagam**.
- Cada coleção nova traz também peças gratuitas.
- Vê-se sempre a peça na divisão antes de comprar.

### 3.2 Porque é que 0,20 € não se cobra sozinho

A Stripe não aceita cobranças abaixo de 0,50 € e fica com 1,5% mais 0,25 € por pagamento (cartões europeus normais e MB WAY). Contas antes de impostos:

| Pagamento | Comissão aproximada | Fica contigo |
|---|---|---|
| 0,20 € | Não é aceite | Nada |
| 0,50 € | 0,26 € | 0,24 € (48%) |
| 1,00 € | 0,27 € | 0,73 € (73%) |
| **2,00 €** | **0,28 €** | **1,72 € (86%)** |
| 5,00 € | 0,33 € | 4,67 € (93%) |

| Opção | Como funciona | A favor | Contra |
|---|---|---|---|
| **A. Cesto com mínimo (recomendada)** | Juntas peças de 0,20 € até chegar a 2,00 € | Preços reais em euros, simples de perceber | Quem só quer uma peça tem de escolher mais |
| **B. Pacotes fechados** | Só se vendem conjuntos de 2,00 € ou mais | O mais fácil de construir | Perde-se a ideia das pedras a 0,20 € |
| **C. Moeda da Lumina** | Carregas saldo e gastas aos poucos | Compras pequenas depois do carregamento | Saldos por gastar, reembolsos e regras de consumo mais exigentes |

**Recomendação:** A, com alguns pacotes de B dentro do mesmo cesto. Evita C.

### 3.3 Arquitetura de pagamentos

```mermaid
sequenceDiagram
    participant P as Pessoa
    participant A as App (Web ou Android)
    participant B as Base de dados
    participant F as Função do servidor
    participant S as Stripe
    P->>A: Escolhe peças e carrega em Comprar
    A->>B: Pede para criar a encomenda (só as chaves das peças)
    B-->>A: Encomenda com o preço calculado no servidor
    A->>F: Pede a página de pagamento
    F->>S: Cria o pagamento
    S-->>P: Página segura da Stripe no navegador
    P->>S: Paga com cartão ou MB WAY
    S->>F: Aviso assinado de que foi pago
    F->>B: Desbloqueia as peças, uma só vez
    A->>B: Volta e lê o que está desbloqueado
```

**Regras de segurança:**

- A app **nunca** envia preços nem diz que algo foi pago.
- Só o aviso assinado da Stripe desbloqueia peças. Voltar à app depois de pagar não chega.
- O mesmo aviso pode chegar duas vezes, por isso o número dele só é aceite uma.
- A `service_role` existe só na função do servidor, nunca na app nem no repositório.
- A Lumina não vê nem guarda dados de cartões.
- Se houver reembolso, a peça deixa de se poder colocar de novo, mas não desaparece da divisão.

**Custos fixos:**

| Peça | Custo fixo | Limite gratuito |
|---|---|---|
| Stripe, preço normal | 0 € | Só comissão por venda |
| Funções da Supabase | 0 € | 500 000 chamadas por mês |
| Página de pagamento | 0 € | É da Stripe |

### 3.4 Android

| Opção | Custo | Quando serve |
|---|---|---|
| **A. APK direto, pagamento no site (recomendada)** | Só a comissão da Stripe | Enquanto a app não estiver na Google Play |
| **B. Google Play com o pagamento da Google** | 25 USD de registo, mais a comissão da loja | Se um dia for para a loja. A regra geral exige o pagamento da Google para itens digitais |

A arquitetura serve as duas: o desbloqueio é igual, e só muda quem envia o aviso de pagamento. Antes de passar a B, é preciso rever a ADR-026 e as regras e comissões em vigor.

**Atenção à distribuição do APK:** em 2027 a Google passa a pedir registo aos programadores também fora da loja. A conta gratuita dá para 50 aparelhos. Vê a secção 3.4 da [auditoria](AUDITORIA_SEGURANCA_E_QA_1_0.md).

### 3.5 Modelo de dados

```mermaid
erDiagram
    catalog_items ||--o{ catalog_prices : "tem"
    catalog_items ||--o{ zone_objects : "é colocado como"
    catalog_items ||--o{ space_unlocks : "desbloqueia"
    catalog_items ||--o{ user_unlocks : "desbloqueia"
    orders ||--|{ order_items : "contém"
    orders ||--o{ payment_events : "recebe"
    spaces ||--o{ space_unlocks : "possui"
    profiles ||--o{ user_unlocks : "possui"
```

| Tabela | Para que serve | Quem lê | Quem escreve |
|---|---|---|---|
| `catalog_items` | Chave, família, tamanho, partes, extras aceites, se é gratuito, versão mínima da app | Quem tem sessão | Só migrações |
| `catalog_prices` | Preço em cêntimos e datas em que vale | Quem tem sessão | Só migrações |
| `catalog_pack_items` | Que peças vêm em cada pacote | Quem tem sessão | Só migrações |
| `space_unlocks` | O que o espaço já tem | Membros | Só o servidor |
| `user_unlocks` | O que a pessoa já tem | O próprio | Só o servidor |
| `orders` e `order_items` | Encomenda, com o preço **copiado no momento** | Quem comprou | Só por função |
| `payment_events` | Avisos de pagamento já tratados | Ninguém na app | Só o servidor |

O modelo terá também de guardar que Edições Especiais existem e que pessoas foram convidadas para cada uma (secção 3.6.1). O desenho fica para o D1.

O campo novo nos objetos fica assim:

```sql
-- Exemplo. Sem valor, o vaso tem a terra escura de sempre.
alter table public.zone_objects
  add column extras jsonb not null default '{}'
  check (jsonb_typeof(extras) = 'object');
-- {"topping": "pebbles_white"}
```

### 3.6 Desbloqueios

- **Casa, pertence ao espaço:** se quem comprou sair, a decoração fica. A app avisa disto antes de pagar.
- **Avatar, pertence à pessoa:** acompanha-a em todos os espaços.
- **Quem compra para a casa:** só admins, os mesmos que hoje decoram.
- **Confirmação na base de dados:** ao gravar, cada peça **nova** paga tem de estar desbloqueada. As que já lá estavam nunca são recusadas.
- **Apagar a conta:** a decoração do espaço fica, sem ligação à pessoa. Os registos que a lei mandar guardar ficam só pelo prazo obrigatório.

#### 3.6.1 Edições Especiais

Uma Edição Especial é uma versão da Lumina feita para uma organização ou um local concreto (ADR-066). A primeira é a **Lumina AVA · Edição Especial**, da Associação Vida Autónoma.

| Quem | Artigos premium | Símbolo premium |
|---|---|---|
| Pessoa convidada para a edição | Todos gratuitos, incluindo os pagos | Sempre visível |
| Familiar num espaço pessoal da pessoa convidada | Só os que tiver pago ou desbloqueado por outra via | Sempre visível |

- **Gratuito, mas com selo:** o acesso é gratuito, e cada artigo pago continua a mostrar o símbolo de artigo premium. Assim percebe-se sempre que artigos são pagos fora da edição.
- **O benefício é da pessoa, e não do espaço:** quem foi convidado pode ter os seus espaços pessoais em casa, mas os familiares nesses espaços não herdam o acesso gratuito. Se quiserem artigos ou funcionalidades premium, têm de pagar.
- **O essencial não muda:** tarefas, compras, despesas e saldos continuam gratuitos para todos.

**Representação fiel ao local:** a equipa da Lumina visita o local, ou os locais, para fotografar os espaços e os objetos reais e reproduzi-los na app com o maior rigor e fidelidade possível. É trabalho de conteúdo e arte, separado do código:

1. Levantamento fotográfico dos espaços e dos objetos.
2. Peças ilustradas fiéis ao que foi fotografado.

**O que o D1 tem de distinguir** (secção 6.2):

- **Desbloqueio por Edição Especial:** é atribuído à pessoa convidada, mesmo nas peças de casa, que numa compra normal pertencem ao espaço.
- **Espaço pessoal partilhado com familiares:** cada familiar só usa artigos premium que tenha pago ou desbloqueado por outra via. As peças que já estavam na divisão seguem a regra da secção 3.6 e nunca são recusadas.

### 3.7 Compatibilidade com a 1.0

| Situação | Comportamento |
|---|---|
| App 1.0 abre um móvel da 2.0 | Não o desenha, mas guarda-o. A 2.0 volta a mostrá-lo |
| App 1.0 grava uma divisão com pedras brancas | O campo não vem no pedido, e a base de dados mantém-no |
| Espaço criado na 1.0 | Tudo continua gratuito e igual |
| A 2.0 ainda não conhece uma peça nova | Mostra «Atualiza a app para veres esta peça» |

**Teste obrigatório:** simular uma gravação da 1.0 sobre dados da 2.0 e provar que nada se perde.

### 3.8 Antes de vender a primeira peça

Estes pontos não são de programação e precisam de confirmação de um contabilista ou jurista:

- [ ] Atividade aberta nas Finanças e forma de faturar valores pequenos.
- [ ] IVA nas vendas em Portugal e a outros países da União Europeia.
- [ ] Texto sobre o direito de arrependimento em conteúdos digitais.
- [ ] Regras para compras por menores.
- [ ] Termos e política de privacidade com a Stripe e as compras.

A Stripe tem um serviço (Managed Payments, 3,5% por transação) pensado para tratar de parte dos impostos. Vale a pena comparar, depois de confirmar o que cobre e se acresce à comissão normal.

## 4. Casa viva

### 4.1 Planta simbólica

| Evolução | O que se vê | Porque ajuda |
|---|---|---|
| Luz do dia | Manhã, tarde e noite mudam de tom, só como decoração | A casa parece viva |
| Estado da divisão | Um ícone e um texto: «Em dia», «2 por fazer» | Percebes sem abrir nada |
| Marcas de cuidado | Um brilho discreto quando uma tarefa da divisão é confirmada | Liga o esforço à casa |
| Estações | Decoração opcional de cada época | Novidade sem trabalho |
| Vista ampliada | Tocar numa divisão aproxima-a | Mais fácil em ecrãs pequenos |

**O que não fazemos:** a casa nunca fica suja, partida ou triste como castigo.

### 4.2 Tato e som

| Momento | Tato (Android) | Som opcional |
|---|---|---|
| Colocar um objeto | Toque leve | «Toc» suave |
| Regar | Sem vibração | Gota de água |
| Concluir uma tarefa | Toque médio | Duas notas curtas |
| Objetivo do espaço cumprido | Dois toques | Melodia de 1 segundo |
| Erro | Sem vibração | Sem som |

- O tato não precisa de nada novo na app. O som precisa de uma biblioteca gratuita, a avaliar.
- Cada um tem o seu interruptor na Conta. O tato vem ligado e o som desligado.
- Quem reduziu as animações no sistema não vê movimentos decorativos.
- Todos os sons são originais ou de domínio público, com a origem registada.

### 4.3 Recompensas em conjunto

A recompensa é do **espaço**, e não de quem fez mais.

| Exemplo de objetivo | Conta | Recompensa |
|---|---|---|
| Semana leve | 10 tarefas confirmadas entre todos | Uma planta gratuita |
| Jardim feliz | Todas as plantas regadas durante 2 semanas | Um regador decorativo |
| Garagem em ordem | 5 tarefas da garagem | Um quadro de ferramentas |
| Despensa cheia | 15 artigos comprados da lista | Um cesto de fruta para a cozinha |

- O objetivo é escolhido pelo espaço, e não imposto.
- Não há prazos que façam perder progresso.
- A app mostra «fizemos juntos», sem comparar pessoas.
- As recompensas nunca são peças que também se vendam, para não parecer publicidade.

### 4.4 Plantas, animais e avatares

| Quem | 1.0 | 2.0 |
|---|---|---|
| 🌱 Plantas | Regar e podar | Mudar de vaso, adubar, flor de época, acabamentos |
| 🐕 Animais | Desenho no editor, por ligar | Nome, cama na planta, festas, brincar, passear |
| 🙂 Avatares | Editor, por ligar | Aparecem na divisão onde a pessoa tem tarefas, com gestos e roupa |

- **Animais:** servem também para tarefas reais, como «Passear o Bobi». Se ninguém lhes ligar, dormem. Nunca adoecem, fogem ou morrem.
- **Avatares:** mostram onde há tarefas atribuídas, e nunca onde a pessoa está.
- **Crianças:** o perfil sem conta tem nome, avatar e tarefas simples que um adulto confirma. Não tem email, compras nem acesso às despesas.

## 5. Luma

### 5.1 Distribuição mais justa (CPE)

CPE quer dizer **conceber, planear e executar**: pensar que é preciso, organizar e fazer. A Luma deve contar os três, para que o trabalho invisível também conte.

**Proposta de cálculo**, para aprovares antes de qualquer código (ADR-042):

| Papel | Peso | Exemplo numa tarefa de 10 pontos |
|---|---|---|
| Conceber | 20% | 2 |
| Planear | 20% | 2 |
| Executar | 60% | 6 |

1. Soma o que cada pessoa fez nos últimos 30 dias, com estes pesos.
2. Divide pela disponibilidade indicada por ela (tudo, metade ou pouco).
3. Tira quem está ausente nessas datas.
4. Sugere quem tem a carga mais baixa. Em caso de empate, segue a rotação.
5. Uma preferência («prefiro não») só desempata, e nunca isenta alguém para sempre.

**O que a pessoa lê:** «Sugeri o Rui porque nos últimos 30 dias teve menos carga e está disponível na terça.»

| Opção | A favor | Contra |
|---|---|---|
| **A. Pontos com pesos (recomendada)** | Dá valor ao trabalho invisível | Precisa de explicação simples |
| **B. Contar tarefas** | Muito fácil de perceber | Trata lavar a louça e pintar a sala por igual |

**Limites:** é uma sugestão, o admin aprova e pode trocar, e a carga de cada um só é vista pelo próprio e pelo admin. Com menos de 10 tarefas concluídas em 30 dias, a Luma usa só a rotação e diz porquê.

### 5.2 Manutenção preventiva

| Espaço | Exemplos de modelos, com intervalo editável |
|---|---|
| 🏠 Casa | Filtros do exaustor (3 meses), caldeira (12 meses), detetor de fumo (6 meses), calafetagem (12 meses) |
| 🚗 Garagem | Pressão dos pneus (1 mês), revisão (12 meses), portão (6 meses), bateria (6 meses) |
| 📦 Armazém | Extintores (12 meses), estantes (6 meses), validades (1 mês), pragas (3 meses) |

- Cada item guarda o que é, onde está, de quanto em quanto tempo e quando foi feito pela última vez.
- A Luma avisa com antecedência e propõe uma tarefa. **Só a cria depois de um admin aceitar.**
- Quando a tarefa é confirmada, o prazo seguinte calcula-se sozinho.
- A conta faz-se ao abrir a app, como já acontece com as plantas. Não precisa de um serviço sempre ligado.
- Os intervalos são sugestões gerais. O manual do equipamento e a lei vêm sempre primeiro.
- As notificações no telemóvel ficam para depois, na fase já prevista (ADR-036).

### 5.3 Compras sugeridas

| A Luma repara que | E sugere |
|---|---|
| Uma tarefa que se repete usou sempre o mesmo material | Juntar esse material quando a tarefa se aproxima |
| Um artigo é comprado mais ou menos de 3 em 3 semanas | «Costumam comprar detergente por esta altura» |
| Um artigo foi comprado e não tem despesa | «Queres registar a despesa?» |
| Há um item de manutenção a chegar | Juntar a peça necessária, como o filtro |

- Precisa de, pelo menos, 3 compras do mesmo artigo para sugerir.
- «Não sugerir mais» fica guardado para o espaço.
- Compara nomes sem maiúsculas nem acentos, sem tentar adivinhar mais.
- Quem não pode ver as despesas não recebe sugestões feitas a partir delas.

## 6. Plano de execução

### 6.1 Visão geral

```mermaid
flowchart LR
    C["C. Correções da 1.0"] --> F["F. Catálogo e extras"]
    F --> A["A. Avatares e animais"]
    F --> V["V. Casa viva"]
    C --> L["L. Luma"]
    F --> D["D. Desbloqueios"]
    D --> P["P. Pagamentos"]
    A --> R["R. Candidato 2.0"]
    V --> R
    L --> R
    P --> R
```

**Os pagamentos ficam para o fim de propósito.** Tudo o resto tem valor sem eles, e pode ser publicado antes se a parte legal demorar.

### 6.2 Ordem dos PRs

Os números das migrações são **previstos**. A 1.0 usa até à `0041`. Se uma correção ou a ligação dos avatares ainda entrar na 1.0, os seguintes avançam. Confirma sempre o último número antes de criar um ficheiro.

| PR | O que entrega | Migração | Tamanho | Impacto | Risco |
|---|---|---|---|---|---|
| **C1** | Notas de pontos privadas, despesas entre terceiros, limites de texto, grelha e convites | `0042` | Médio | Alto | Médio |
| **C2** | Pedidos sem repetição e proteção contra ecrãs desatualizados | `0043` | Médio | Alto | Médio |
| **C3** | Regras de acesso mais rápidas e índices | `0044` | Médio | Médio | Médio |
| **C4** | Tempo limite, listas longas, estados da planta e textos | Nenhuma | Médio | Alto | Baixo |
| **F1** | Catálogo em tabela, em vez de lista fixa | `0045` | Grande | Alto | **Alto** |
| **F2** | Extras opcionais, com as pedras brancas como primeiro caso | `0046` | Médio | Médio | Médio |
| **A1** | Avatares gravados e visíveis em toda a app | `0047` | Grande | Alto | Médio |
| **A2** | Animais do espaço e as suas interações | `0048` | Médio | Médio | Baixo |
| **V1** | Luz do dia, estados, tato e som | Nenhuma | Médio | Médio | Baixo |
| **V2** | Objetivos e recompensas do espaço | `0049` | Médio | Alto | Médio |
| **L1** | Manutenção preventiva | `0050` | Médio | Alto | Baixo |
| **L2** | Distribuição justa, com disponibilidade | `0051` | Grande | Alto | **Alto** |
| **L3** | Compras sugeridas | `0052` | Médio | Médio | Baixo |
| **D1** | Desbloqueios por espaço, por pessoa e por Edição Especial (secção 3.6.1), ainda sem venda | `0053` | Médio | Médio | Médio |
| **P1** | Encomendas e avisos de pagamento, em modo de teste | `0054` | Grande | Alto | **Alto** |
| **P2** | Loja visível, atrás de um interruptor | `0055` | Médio | Alto | Médio |
| **R1** | Candidato 2.0, com QA completo | Nenhuma | Médio | Alto | Médio |

**Podem avançar em paralelo**, por não tocarem nos mesmos ficheiros: L1 com F1, e V1 com L2. Uma migração de cada vez, e nunca duas ferramentas no mesmo ramo (ADR-037).

### 6.3 Critérios de aceitação

**Para todos os PRs:**

- [ ] Testes pgTAP e Flutter a 100%.
- [ ] Testes de uma correção falham antes e passam depois.
- [ ] Migração nova, funções com `search_path` fixo e sem acesso para `public` ou `anon`.
- [ ] Textos em português europeu, sem travessões.
- [ ] Contraste, teclado, leitor de ecrã, 320 px e letra a 200% verificados.
- [ ] Exportação de dados e apagar conta atualizados, se houver tabelas novas.
- [ ] App 1.0 continua a funcionar com a base de dados nova.

**Por PR:**

| PR | Está pronto quando |
|---|---|
| C1 | Um membro não lê notas de pontos de outro, e a regra das despesas é a que aprovaste |
| C2 | Repetir o mesmo pedido 5 vezes cria uma só despesa. Uma tarefa confirmada não volta atrás por um ecrã antigo |
| C3 | Listar 200 tarefas num espaço com 5000 fica abaixo de 10 ms, e as regras dão os mesmos resultados de antes |
| C4 | Sem rede, qualquer ecrã responde em 15 segundos com uma saída |
| F1 | As decorações existentes ficam iguais, e juntar um objeto já não altera a regra da tabela |
| F2 | As pedras põem-se e tiram-se, e uma gravação da app 1.0 não as apaga |
| A1 | O avatar é o mesmo em todos os ecrãs e aparelhos, e uma receita inválida é recusada |
| A2 | Todos podem brincar com o animal, e só admins o criam ou retiram |
| V1 | Com tudo desligado, nenhuma informação se perde |
| V2 | A recompensa é entregue uma só vez, mesmo com dois aparelhos ao mesmo tempo |
| L1 | Um item vencido gera uma sugestão e nunca uma tarefa sem aprovação |
| L2 | O mesmo histórico dá sempre a mesma sugestão, com motivo em português simples |
| L3 | Não sugere com menos de 3 compras, nem revela despesas a quem não as vê |
| D1 | Uma peça bloqueada é recusada pela base de dados, e não só escondida na app. Um familiar num espaço pessoal de uma pessoa convidada para uma Edição Especial não consegue gravar uma peça premium nova sem a ter desbloqueado. A peça premium mostra sempre o símbolo premium, mesmo quando está desbloqueada pela edição |
| P1 | Avisos repetidos, fora de ordem ou falsos não desbloqueiam nada a mais |
| P2 | Uma compra real de teste funciona na Web e no Android, e o interruptor esconde a loja sem nova versão |
| R1 | A lista de QA passa toda no computador e num Android real |

### 6.4 Riscos principais

| Risco | Probabilidade | Efeito | Como reduzir |
|---|---|---|---|
| A troca da lista fixa por uma tabela estraga decorações | Média | Alto | Preencher primeiro, comparar, e só depois retirar a regra antiga |
| App antiga apaga dados novos | Média | Alto | «Não veio» é «mantém», com teste automático |
| Desbloqueio sem pagamento | Baixa | Alto | Só o servidor desbloqueia, com aviso assinado |
| Pagamento sem desbloqueio | Média | Alto | Voltar a verificar a encomenda ao abrir a loja, e um ecrã de apoio |
| A Luma é vista como injusta | Média | Alto | Motivo visível, aprovação do admin e teste com a tua família |
| Impostos e faturação atrasam a loja | Alta | Médio | Pagamentos no fim, e a 2.0 pode sair sem loja |
| Imagens a mais tornam a app pesada | Média | Médio | Imagens já reduzidas e um limite de tamanho por coleção |
| Limites do plano gratuito | Baixa no início | Alto | Vigiar o espaço usado. O plano dá 500 MB e pausa ao fim de 1 semana sem uso |
| Regras do Android para APK | Alta em 2027 | Alto | Registo gratuito já, e a Web como alternativa |

### 6.5 Como voltar atrás

- As migrações só **acrescentam**. Nenhuma apaga colunas ou tabelas na 2.0.
- A loja e os objetivos ficam atrás de interruptores guardados na base de dados.
- Antes de cada migração em produção, há uma cópia de segurança e o OK do Filipe.
- Se uma versão da app falhar, volta-se à anterior sem mexer na base de dados.

### 6.6 Os primeiros 3 passos depois da 1.0

1. Responder às 6 decisões da secção 1.
2. Abrir o PR C1, com testes que mostram as falhas antes de as corrigir.
3. Preparar o F1 numa cópia local, com uma comparação das decorações antes e depois.

## 7. Fora da 2.0

- iOS.
- Notificações no telemóvel e atualização em tempo real, a decidir na fase própria (ADR-036).
- Assinatura por espaço (ADR-045), que continua a ser um princípio sem data.
- Troca ou venda de peças entre pessoas.
- Conversas dentro da app.
- IA paga.

## 8. Fontes

Consultadas a 28/12/2026. Preços e regras mudam, por isso confirma antes de construir a loja.

- [Stripe: preços em Portugal](https://stripe.com/en-pt/pricing)
- [Stripe: valor mínimo por moeda](https://docs.stripe.com/currencies)
- [Supabase: limites do plano gratuito](https://supabase.com/pricing)
- [Google Play: regras de pagamentos](https://support.google.com/googleplay/android-developer/answer/9858738)
- [Android: verificação de programadores](https://developer.android.com/developer-verification)
- [Android: distribuição limitada](https://developer.android.com/developer-verification/guides/limited-distribution)

**Nota:** a ADR-065 e a ADR-066 estão no registo de decisões, mas ainda não nos documentos deste repositório.
