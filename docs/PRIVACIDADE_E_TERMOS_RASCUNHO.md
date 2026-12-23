# Política de Privacidade e Termos de Utilização da Lumina (Rascunho)

> **Estado:** Rascunho técnico de trabalho para o item **R-55** (ADR-028), preparado em português europeu para revisão, validação jurídica e aprovação final do **Filipe Bernardes** antes da publicação da versão 1.0.

## 1. Responsável pelo tratamento e contacto
- **Aplicação:** Lumina (gestão de espaços partilhados, versão 1.0, Android e Web).
- **Marca / Projeto:** Estúdio Índole (Filipe Bernardes, Lisboa, Portugal).
- **Contacto para privacidade e exercício de direitos:** *[confirmar endereço oficial, por exemplo privacidade@indole.pt, antes do lançamento]*.

## 2. Dados pessoais tratados
A Lumina trata apenas os dados estritamente necessários para funcionar:
1. **Dados de conta e autenticação:** endereço de email, identificador interno de utilizador, estado de verificação de email e nome de apresentação escolhido pela pessoa.
2. **Dados dos espaços partilhados:** espaços criados ou aceites por convite, papel no espaço (administrador ou membro), divisões da planta, tarefas, lista de compras, despesas, rateios, acertos, pontos e preferências de visibilidade (incluindo participação opcional no ranking).
3. **Preferências locais no dispositivo:** último espaço selecionado e preferências de interface, guardadas localmente no dispositivo.

A Lumina **não** recolhe dados de localização GPS, contactos do telemóvel, perfis publicitários nem utiliza cookies de rastreamento de terceiros.

## 3. Finalidades e base legal (RGPD)
- **Execução do serviço (art. 6.º, n.º 1, alínea b) do RGPD):** autenticar a conta, gerir espaços partilhados, convites, tarefas, compras, despesas, acertos e propostas da assistente Luma.
- **Consentimento (art. 6.º, n.º 1, alínea a) do RGPD):** participação opcional no ranking de pontos do espaço (desligável a qualquer momento nas definições de privacidade).
- **Interesse legítimo na segurança do serviço (art. 6.º, n.º 1, alínea f) do RGPD):** prevenção de abuso, validação de permissões por Row Level Security (RLS) e integridade de registos partilhados.

## 4. Onde os dados são guardados e subcontratantes
- A base de dados e a autenticação correm em **Supabase** na região da **União Europeia (`eu-west-1`, Irlanda)**.
- Na versão 1.0, a aplicação **não** utiliza canais em tempo real (Supabase Realtime) nem notificações push (ADR-036). As atualizações acontecem quando abres o ecrã, puxas para atualizar ou carregas em «Atualizar».
- As fontes tipográficas (Nunito e Inter) e os recursos visuais são embutidos localmente na aplicação, sem chamadas externas a CDNs de terceiros em tempo de execução.

## 5. Prazos de conservação e eliminação de conta
- **Enquanto a conta estiver ativa:** os dados permanecem disponíveis nos espaços em que participas.
- **Ao apagar a conta na aplicação:**
  - Os dados pessoais da conta, perfil, convites pendentes, atribuições de tarefas e registos individuais de pontos são apagados.
  - Para não distorcer as contas partilhadas com as restantes pessoas do espaço, as despesas e os acertos já registados mantêm-se no histórico do espaço, mas a referência à tua conta é anonimizada e passa a aparecer como **«membro removido»** (conforme decisão aprovada no projeto e implementada nas migrações `0020` e `0022`).
  - Se fores o único membro de um espaço, esse espaço e respetivos dados são eliminados.
- **Prazo máximo de retenção de cópias técnicas de segurança:** *[confirmar janela de backups do plano Supabase em uso antes do lançamento]*.

## 6. Direitos da pessoa titular dos dados
Nos termos do RGPD, tens direito a:
- **Acesso** aos dados pessoais que a Lumina guarda sobre ti.
- **Retificação** dos dados incorretos ou desatualizados (nome de apresentação e preferências diretamente na aplicação).
- **Apagamento** da conta e dos dados pessoais diretamente na aplicação ou através do contacto de privacidade.
- **Limitação e oposição** ao tratamento, quando aplicável, e **retirada de consentimento** no caso de funcionalidades opcionais como o ranking.
- **Portabilidade** dos dados em formato estruturado, mediante pedido.
- **Reclamação** junto da Comissão Nacional de Proteção de Dados (CNPD, www.cnpd.pt).

## 7. Termos essenciais de utilização (versão 1.0)
1. **Natureza da aplicação:** a Lumina é uma ferramenta de organização doméstica e de espaços partilhados. Os registos de despesas e acertos servem apenas de controlo interno entre membros; **a Lumina não processa pagamentos nem transfere dinheiro**.
2. **Responsabilidade pelos conteúdos:** cada pessoa é responsável pelas informações que introduz nos espaços e por convidar apenas pessoas de confiança.
3. **Disponibilidade:** a versão 1.0 é disponibilizada numa base de melhor esforço, sem garantia de disponibilidade ininterrupta, recomendando-se que não seja usada como arquivo fiscal ou contabilístico oficial.
4. **Uso aceitável:** não é permitido tentar contornar restrições de acesso, aceder a espaços de terceiros sem convite válido ou perturbar o funcionamento do serviço.
5. **Alterações:** qualquer alteração relevante a esta política ou aos termos será comunicada na aplicação com indicação da data de revisão.
