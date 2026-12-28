# Política de Privacidade e Termos de Utilização da Lumina (v0.2 Rascunho)

- **Versão:** v0.2 (Rascunho de trabalho interno, NÃO publicado)
- **Data de entrada em vigor:** [pendente até à publicação oficial]
- **Estado:** Rascunho sujeito a revisão jurídica e aprovação explícita do Filipe antes da publicação.
- **Referências técnicas verificadas:** migrações `0001` a `0023` (em especial `0016`, `0018`, `0019`, `0020`, `0022` e `0023`), ADR-030, ADR-031, ADR-046 e ADR-051.

> **25/12/2026:** o Filipe aprovou uma versão curta da política de privacidade, que é a que vale: `app/web/privacidade.html` (`https://lumina.indole.pt/privacidade`). Este documento fica como inventário técnico. Os termos de utilização (secção 9) continuam por aprovar.

---

## 1. Responsável pelo tratamento
- **Entidade / Responsável:** Filipe Bernardes (projeto Lumina, marca Estúdio Índole), Lisboa, Portugal.
- **Contacto oficial de privacidade:** [pendente de definição oficial pelo Filipe antes da publicação; nenhum endereço definitivo assumido neste rascunho].
- **Finalidade principal:** Gestão colaborativa de espaços partilhados (casas, garagens, armazéns e contextos semelhantes), incluindo planta simbólica, tarefas, compras, despesas com rateio, acertos de contas e sugestões de organização da assistente Luma.

## 2. Inventário de dados pessoais e técnicos tratados
Na versão 1.0, a Lumina trata apenas os dados necessários para autenticar a conta e operar os espaços partilhados em que participas:
1. **Dados de conta e perfil:** endereço de email, identificador único de utilizador (UUID), nome de apresentação (`display_name`) e preferências de visibilidade no espaço. Se entrares com o Google, a Lumina recebe também o teu nome, o endereço da tua fotografia de perfil e o identificador da tua conta Google; não recebe a tua palavra-passe nem acede a outros dados dessa conta.
   - **Avatares (opcionais):** se criares um avatar teu ou dos teus animais, a Lumina guarda as peças, as cores e o nome que deste a cada animal. Quem partilha um espaço contigo consegue vê-los. Podes criar o avatar sem corresponder à tua aparência, e tudo desaparece com a tua conta.
2. **Dados dos espaços e organização:** espaços criados ou integrados, relação no espaço (`owner`, `admin` ou `member`), registo de quem convidou (`added_by`), convites e respetivos tokens, divisões da planta simbólica (`zones`).
3. **Dados operacionais:** tarefas (título, descrição, estado, divisão, datas, criador, responsável atribuído, executor, verificação), lista de compras (artigos, estado, ligação a tarefas), despesas (título, valor, pagador, método de rateio, participantes, data), acertos de contas (`settlements`), regras e propostas da assistente Luma.
4. **Dados de pontos e classificação:** registos de pontos atribuídos por tarefas concluídas/verificadas (`points_events`) e preferência individual de participação na classificação (`show_in_ranking`).
5. **Dados técnicos e locais:** token de sessão de autenticação, identificador do último espaço selecionado (guardado localmente no dispositivo via `SharedPreferences`), tema claro/escuro e logs técnicos estritamente necessários à operação da infraestrutura (Supabase Auth e PostgREST).

A Lumina **não** integra publicidade, rastreadores comportamentais de terceiros nem CDNs externas para fontes (as fontes Nunito e Inter são servidas localmente na aplicação).

## 3. Destinatários e visibilidade entre membros
O acesso aos dados dentro de cada espaço é imposto diretamente na base de dados por políticas de Row Level Security (RLS) e funções `SECURITY DEFINER`:
- **Isolamento entre espaços:** apenas membros ativos de um espaço conseguem consultar os respetivos dados.
- **Membros vs administradores:** administradores podem gerir convites, divisões, permissões de visibilidade e regras da Luma.
- **Visibilidade de tarefas e despesas (ADR-031):** cada membro pode ter permissões configuradas (`can_see_others_tasks`, `can_see_expenses`). Quem não tem permissão para ver todas as despesas do espaço consulta apenas o seu próprio saldo (`my_balance`), ficando escondidos os saldos agregados dos restantes membros (`balances: null`).
- **Classificação opcional:** ver secção 5 abaixo.

## 4. Subcontratantes e transferências internacionais
- **Base de dados e autenticação:** Supabase, com projeto de desenvolvimento confirmado na região UE `eu-west-1` (Irlanda). O projeto de produção (R-53) será igualmente configurado na União Europeia, sujeito a confirmação técnica antes do lançamento.
- **Eventuais transferências internacionais:** embora os dados principais residam na UE, operações de suporte técnico, telemetria de infraestrutura ou subcontratantes da Supabase podem envolver acesso fora do Espaço Económico Europeu, enquadrado nas garantias contratuais aplicáveis (Cláusulas Contratuais-Tipo / DPA da Supabase).
- **Alojamento Web (PWA):** [pendente de confirmação do alojamento final para `lumina.indole.pt` antes da publicação].

## 5. Pontos vs participação voluntária na classificação
A Lumina distingue claramente dois conceitos:
1. **Atribuição de pontos:** é uma regra funcional do espaço associada à conclusão e verificação de tarefas (quando o espaço usa pontos). Os teus pontos individuais são visíveis no teu painel pessoal («O meu dia»).
2. **Participação na classificação («Classificação»):** é totalmente voluntária (`show_in_ranking`, desativável ou ativável a qualquer momento via `set_my_ranking`). Apenas membros que aderiram voluntariamente aparecem na classificação do espaço e contam para o indicador agregado `points_total` (que, adicionalmente, só é exibido quando o espaço tem pelo menos 3 membros, nos termos da migração `0022`).

## 6. Comportamento técnico real da eliminação de conta
Verificado diretamente nas migrações `0020_delete_account.sql` e `0022_delete_account_points_verify.sql` (`delete_my_account()` e trigger `handle_user_deleted()`):
1. **Dados removidos de imediato na base de dados ativa:** o registo em `auth.users`, o perfil, os teus eventos de pontos (`points_events`) e as tuas associações em `space_members` são eliminados em cascata.
2. **Tarefas e regras da Luma:** antes da cascata, o sistema limpa as referências `assignee_id` e `executed_by` nas tarefas em que constavas (numa única instrução atómica, migração `0022`) e desativa regras fixas da Luma atribuídas exclusivamente a ti.
3. **Transferência de posse de espaços:** se fores `owner` de um espaço com outros membros, a posse e o papel de administrador passam automaticamente ao primeiro membro atual que adicionaste (`added_by`, por ordem de entrada) ou, na sua ausência, ao membro atual mais antigo. Se fores o único membro do espaço, o espaço e os respetivos dados são apagados com a tua conta.
4. **Histórico contabilístico partilhado (despesas e acertos):** para que os saldos dos restantes membros do espaço continuem a fechar a zero, os registos de despesas e acertos mantêm-se no espaço, mas deixam de apresentar o teu nome de perfil, sendo exibidos como «Membro removido».
5. **Formulação honesta sobre dissociação vs anonimização:** este documento **não** afirma «anonimização irreversível» porque (a) os outros membros de um espaço pequeno podem recordar pelo contexto histórico a quem corresponde uma despesa antiga marcada como «Membro removido» e (b) podem subsistir cópias técnicas temporárias em backups geridos pela infraestrutura até ao respetivo ciclo de expiração.

## 7. Prazos de conservação e backups
- **Dados da conta ativa:** conservados enquanto mantiveres a conta aberta ou até solicitares a sua eliminação.
- **Exportação de dados:** já disponível na área «Os teus dados» através da RPC `export_my_data` (exporta em JSON apenas os dados do próprio utilizador e permite copiar o conteúdo; as tarefas e as compras são só as dos espaços de que ainda és membro). Para apagar a conta há a opção «Eliminar conta» em «A minha conta» (R-25, RPC `delete_my_account`).
- **Backups e logs de infraestrutura:** [pendente de confirmação no painel do projeto Supabase antes do lançamento; não é assumido nenhum prazo arbitrário como 7 dias para o plano gratuito].

## 8. Atualização de dados na aplicação (sem tempo real na 1.0)
Na versão 1.0, a Lumina não mantém ligações permanentes em tempo real (Realtime) nem envia notificações push em segundo plano (ADR-030). Os dados são atualizados quando abres um ecrã, quando puxas a lista para baixo (pull-to-refresh) ou quando tocas no botão explícito **«Atualizar»** disponível na barra superior dos ecrãs principais (ADR-051).

## 9. Resumo dos Termos de Utilização (versão 1.0)
1. **Uso previsto:** a Lumina é uma ferramenta de organização pessoal e doméstica/partilhada. Não substitui aconselhamento contabilístico, fiscal ou jurídico.
2. **Responsabilidade pelos conteúdos:** cada utilizador é responsável pela veracidade das tarefas, despesas e valores que regista e pelos convites que envia.
3. **Conduta e segurança:** é proibido tentar aceder a espaços de terceiros, explorar vulnerabilidades ou automatizar pedidos abusivos contra o serviço.
4. **Disponibilidade:** durante a fase beta/1.0, o serviço é prestado numa base de melhor esforço, sem garantia de disponibilidade ininterrupta.
5. **Direitos RGPD:** tens direito de acesso, retificação, apagamento, limitação e portabilidade dos teus dados, bem como de apresentar reclamação junto da CNPD (Comissão Nacional de Proteção de Dados).

## 10. Itens pendentes antes da publicação final
- [x] Endereço oficial de email de privacidade: lumina@indole.pt (Filipe, 25/12/2026).
- [ ] Confirmar no painel Supabase do projeto de produção (R-53) a política real de retenção de backups e logs.
- [ ] Confirmar o alojamento definitivo da versão Web (`lumina.indole.pt`).
- [x] Política de privacidade aprovada pelo Filipe a 25/12/2026 (sem revisão jurídica).
- [ ] Aprovação dos termos de utilização pelo Filipe.
