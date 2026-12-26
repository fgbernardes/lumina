# Auditoria das funções SECURITY DEFINER e proteção de palavras-passe (Fase 2)

Data: 23/12/2026
Âmbito: schema `public` do Supabase Lumina dev (`oilmnibrvcvppqzpfnyl`, `eu-west-1`) cruzado com o ramo `feat/fix-g1-g2-g3` (migrações `0001` a `0022`) e endurecido na migração `0023_security_definer_hardening.sql`.

## 1. Resumo executivo

- **Total de funções `SECURITY DEFINER` em `public`:** 31.
  - **12 funções trigger/internas:** já tinham `search_path=public` e `EXECUTE` revogado a `public`, `anon` e `authenticated` (`cleanup_rules_on_leave`, `clear_zone_responsible`, `handle_new_space`, `handle_new_user`, `handle_user_deleted`, `reset_verification`, `shopping_bought`, `shopping_bought_sync`, `sync_supply_to_shopping`, `validate_task`, `validate_task_rule`, `validate_zone`).
  - **19 funções executáveis por `authenticated`:** todas já tinham `search_path=public` e `EXECUTE` revogado a `public` e `anon`. Nenhuma pode perder `SECURITY DEFINER` nem o privilégio `EXECUTE` para `authenticated` sem quebrar políticas RLS (onde Postgres verifica `EXECUTE` com o papel do utilizador) ou a app Flutter.
- **Resultado da auditoria às 19 funções (8 critérios da Decisão 18):**
  - **3 endurecidas** na migração `0023_security_definer_hardening.sql`: `create_expense`, `accept_invite` e `set_my_ranking`.
  - **16 mantidas** com justificação técnica documentada abaixo.
  - **0 revogadas** (todas são RPCs da API ou helpers diretos de políticas RLS).
- **Achados fechados em `0023`:**
  - **SD-1 (alta, `create_expense`):** faltava validar se `p_shopping_item` e `p_task` pertencem a `p_space`. Como a função corre como `SECURITY DEFINER`, um membro de um espaço podia associar UUIDs de tarefas ou itens de compras de outro espaço (quebra de isolamento e oráculo de existência de UUIDs via FK `23503`). Adicionada também validação de pesos `> 0` em modo `shares` antes do cálculo de `total_w`, evitando divisão por zero (`22012`).
  - **SD-2 (média, `accept_invite`):** faltava validar `auth.uid() is null` no início da função. Uma chamada com papel `authenticated` sem `sub` no JWT distinguia tokens válidos (erro `23502` em `space_members.user_id`) de tokens inválidos (`P0001`), funcionando como oráculo de tokens. Além disso, quando quem chamava já era membro do espaço, o `UPDATE` marcava `accepted_at = now()` e consumia um convite destinado a outra pessoa. Agora devolve `28000` sem sessão e só marca `accepted_at` quando insere de facto um novo membro.
  - **SD-3 (baixa, `set_my_ranking`):** faltava validação explícita de `auth.uid() is null` (`28000`) e de `p_show is null` (`22023`, em vez de erro cru `23502`).

## 2. Auditoria das 19 funções `SECURITY DEFINER` executáveis por `authenticated`

Critérios avaliados (Decisão 18): (1) necessidade de `SECURITY DEFINER`, (2) privilégios `public`/`anon`/`authenticated`, (3) validação de `auth.uid()`, (4) pertença e papel no espaço, (5) isolamento entre espaços, (6) risco de contornar RLS, (7) `search_path` fixo (`public`), (8) escalada de privilégios e testes autorizado vs não autorizado.

Nota sobre `search_path`: todas as funções mantêm `SET search_path = public`, verificado em regressão pelo teste `0009_security_definer_grants.test.sql` e reforçado em `0023_security_definer_hardening.test.sql`.

| # | Função e assinatura | Uso | Necessidade de `SECURITY DEFINER` | ACL antes / depois | Validação `auth.uid()` / espaço / RLS | Decisão |
|---|---|---|---|---|---|---|
| 1 | `accept_invite(p_token text) -> uuid` | App Flutter (`space_invites_repository.dart`, `spaces_repository.dart`) | Sim: quem aceita ainda não é membro, logo não lê `space_invites` nem insere em `space_members` via RLS. | `authenticated` only / igual | Passa a exigir `auth.uid() is not null` (`28000`) antes do `SELECT ... FOR UPDATE`; valida token pendente não expirado; só marca `accepted_at` se inseriu novo membro. | **Endurecida (0023)** |
| 2 | `adjust_points(p_space uuid, p_user uuid, p_points integer, p_note text) -> void` | RPC admin (pontos) | Sim: `points_events` não tem `INSERT` direto para `authenticated`. | `authenticated` only / igual | `is_admin(p_space)` (rejeita `auth.uid()` nulo e não-admins), valida `p_user` membro de `p_space`, intervalo `-10000..10000` (`<> 0`) e nota obrigatória. | **Mantida** |
| 3 | `apply_floorplan_template(p_space uuid, p_template uuid) -> uuid` | App Flutter (`floorplan_repository.dart`, `spaces_repository.dart`) | Sim: aplica upsert em `floorplans`, limpa e recria `zones` a partir de `floorplan_template_zones` de forma atómica. | `authenticated` only / igual | `is_admin(p_space)`, valida `p_template` global (`space_id is null`) ou do próprio `p_space`. Sem fuga entre espaços. | **Mantida** |
| 4 | `belongs_or_belonged(p_space uuid, p_user uuid) -> boolean` | Política RLS `settlements_insert` (`0015`) | Sim: um membro sem `can_see_expenses` precisa que a policy verifique se as partes já tiveram movimentos financeiros no espaço. Postgres exige `EXECUTE` para `authenticated`. | `authenticated` only / igual | Começa por `is_member(p_space)`: devolve sempre `false` a quem não pertence ao espaço ou sem sessão. | **Mantida** |
| 5 | `can_see(sid uuid, flag text) -> boolean` | App Flutter (`space_members_repository.dart`) e políticas RLS | Sim: evita recursão de RLS ao consultar `space_members` dentro de políticas. Postgres exige `EXECUTE` para `authenticated`. | `authenticated` only / igual | Filtra estritamente por `space_id = sid and user_id = auth.uid()`. Devolve `false` fora do espaço ou sem sessão. | **Mantida** |
| 6 | `create_expense(p_space uuid, p_title text, p_amount bigint, p_paid_by uuid, p_split split_method, p_participants jsonb, p_spent_at date, p_shopping_item uuid, p_task uuid) -> uuid` | App Flutter (`expenses_repository.dart`) | Sim: insere atomicamente em `expenses` e `expense_shares` (sem `INSERT` direto em `expense_shares` para proteger integridade do rateio). | `authenticated` only / igual | `is_member(p_space)`, participantes e `p_paid_by` membros de `p_space`, soma exata verificada com `is distinct from`; **em 0023** valida também `p_shopping_item` e `p_task` em `p_space` e pesos `> 0` em `shares`. | **Endurecida (0023)** |
| 7 | `create_space(p_name text, p_kind space_kind) -> uuid` | App Flutter (`my_spaces_repository.dart`) | Sim: evita falha de `INSERT ... RETURNING` na policy `spaces_select` (`is_member`) antes do trigger `AFTER INSERT` criar o membro owner. | `authenticated` only / igual | Valida `auth.uid() is not null` (`28000`) e nome entre 1 e 80 caracteres (`22023`). | **Mantida** |
| 8 | `delete_my_account() -> void` | RPC conta (R-01 f / R-25) | Sim: `authenticated` não tem permissão para apagar linhas de `auth.users`. | `authenticated` only / igual | Valida `auth.uid() is not null` (`28000`) e apaga exclusivamente `where id = v_uid`. | **Mantida** |
| 9 | `is_admin(sid uuid) -> boolean` | Políticas RLS e RPCs | Sim: helper de RLS sobre `space_members` (evita recursão infinita). Postgres exige `EXECUTE` para `authenticated`. | `authenticated` only / igual | Filtra por `space_id = sid and user_id = auth.uid() and role = 'admin'`. Só responde sobre o próprio utilizador. | **Mantida** |
| 10 | `is_member(sid uuid) -> boolean` | Políticas RLS e RPCs | Sim: helper de RLS sobre `space_members` (evita recursão infinita). Postgres exige `EXECUTE` para `authenticated`. | `authenticated` only / igual | Filtra por `space_id = sid and user_id = auth.uid()`. Só responde sobre o próprio utilizador. | **Mantida** |
| 11 | `luma_approve(p_proposal uuid) -> integer` | App Flutter (`luma_repository.dart`) | Sim: cria tarefas em lote, avança `task_rules.rotation_index` e marca `luma_proposals` como `approved` atomicamente (sem `UPDATE` direto em `luma_proposals`). | `authenticated` only / igual | `SELECT ... FOR UPDATE`, exige `found and is_admin(p.space_id)` e `status = 'pending'`. | **Mantida** |
| 12 | `luma_propose(p_space uuid, p_start date, p_end date) -> uuid` | App Flutter (`luma_repository.dart`) | Sim: serializa por espaço com `FOR UPDATE` e cria proposta e itens atomicamente (sem `INSERT` direto em `luma_proposals`/`luma_proposal_items`). | `authenticated` only / igual | Exige `is_admin(p_space)`, período 1 a 31 dias, sem proposta pendente nem sobreposição aprovada. | **Mantida** |
| 13 | `luma_reject(p_proposal uuid) -> void` | App Flutter (`luma_repository.dart`) | Sim: `luma_proposals` não permite `UPDATE` direto por `authenticated` para impedir alteração manual de estado. | `authenticated` only / igual | `UPDATE ... WHERE id = p_proposal and status = 'pending' and is_admin(space_id)`; falha se não afetar linha. | **Mantida** |
| 14 | `my_balance(p_space uuid) -> bigint` | App Flutter (`expenses_repository.dart`) e `my_dashboard` | Sim: permite a um membro sem `can_see_expenses` consultar apenas o seu próprio saldo sem aceder às despesas dos colegas. | `authenticated` only / igual | Devolve `null` se `not is_member(p_space)`; soma apenas movimentos de `auth.uid()` em `p_space`. | **Mantida** |
| 15 | `my_dashboard(p_space uuid) -> jsonb` | App Flutter (`dashboard_repository.dart`) | Sim: agrega contagens pessoais (incluindo `my_balance` e `points_events`) num único RPC consistente. | `authenticated` only / igual | Exige `is_member(p_space)`; todas as subconsultas filtram por `space_id = p_space` e `me = auth.uid()`. | **Mantida** |
| 16 | `my_profile() -> profiles` | RPC perfil (R-25) | Sim: `0016` revogou `SELECT` em `birth_date` e `gender` a `authenticated` para proteger privacidade entre colegas (A3). | `authenticated` only / igual | `SELECT * FROM profiles WHERE id = auth.uid()`. Devolve exclusivamente a linha do próprio utilizador. | **Mantida** |
| 17 | `set_my_ranking(p_space uuid, p_show boolean) -> void` | App Flutter (`tasks_repository.dart`) | Sim: `0016` revogou `UPDATE` em `space_members.show_in_ranking` a `authenticated` (incluindo admins) para ser escolha exclusiva do próprio. | `authenticated` only / igual | Passa a validar `auth.uid() is not null` (`28000`) e `p_show is not null` (`22023`); atualiza apenas `where space_id = p_space and user_id = v_uid`. | **Endurecida (0023)** |
| 18 | `space_dashboard(p_space uuid) -> jsonb` | App Flutter (`dashboard_repository.dart`) | Sim: calcula `points_total` (>= 3 membros, só opt-in desde `0022`) e `ranking` sem expor eventos individuais de `points_events` de terceiros. | `authenticated` only / igual | Exige `is_member(p_space)`; respeita `can_see(p_space, 'others_tasks')`, `can_see(p_space, 'expenses')` e `show_in_ranking`. | **Mantida** |
| 19 | `verify_task(p_task uuid) -> void` | App Flutter (`tasks_repository.dart`) | Sim: atualiza `tasks.verified_by`/`verified_at` (protegido por trigger) e insere em `points_events` atomicamente. | `authenticated` only / igual | `FOR UPDATE`, exige `is_member`, visibilidade da tarefa, `status = 'done'`, `verified_at is null`, `executed_by is not null` (`0022`) e `executed_by <> auth.uid()` (B1). | **Mantida** |

## 3. Confirmação das 12 funções trigger/internas `SECURITY DEFINER`

Todas as 12 funções abaixo foram verificadas no Lumina dev (`oilmnibrvcvppqzpfnyl`): têm `search_path=public` e `EXECUTE` revogado a `public`, `anon` e `authenticated`:

- `cleanup_rules_on_leave()`
- `clear_zone_responsible()`
- `handle_new_space()`
- `handle_new_user()`
- `handle_user_deleted()`
- `reset_verification()`
- `shopping_bought()`
- `shopping_bought_sync()`
- `sync_supply_to_shopping()`
- `validate_task()`
- `validate_task_rule()`
- `validate_zone()`

## 4. Proteção contra palavras-passe vazadas (`auth_leaked_password_protection` / R-54)

### 4.1 Estado real no Supabase e impacto do plano gratuito

O Security Advisor do Supabase Lumina dev devolve o aviso `auth_leaked_password_protection` (*Leaked Password Protection Disabled*), que usa a API HaveIBeenPwned.org (Pwned Passwords) para rejeitar palavras-passe conhecidas em fugas de dados.

Conforme a documentação oficial do Supabase (`https://supabase.com/docs/guides/auth/password-security`), **a proteção nativa contra palavras-passe vazadas só está disponível a partir do plano Pro** (*"Note: Leaked password protection is available on the Pro Plan and above"*).

Como o projeto segue orçamento zero (ADR-021 e ADR-024, plano Free tanto em Lumina dev como no futuro Lumina prod):
- **No plano Free:** este aviso do Advisor vai manter-se visível até existir upgrade para Pro. Não é possível ativar o interruptor nativo no plano gratuito.
- **Não existe `supabase/config.toml` no repositório** (nem faz sentido forçar configuração de Pro no CLI local).

### 4.2 O que ativar já manualmente no painel do Supabase (plano gratuito, sem custos)

Checklist para o Filipe validar no painel do Supabase em **Lumina dev** e, quando for criado, em **Lumina prod**:

1. Abrir **Authentication > Sign In / Providers > Email** (e **Authentication > Password Settings** se separado na versão atual do painel):
   - Ativar **Confirm email** (confirmação de email no registo, conforme R-54).
   - Definir **Minimum password length** para pelo menos **8** caracteres (recomendado: **10** ou **12**).
   - Ativar **Password requirements** com a opção mais forte disponível no plano Free (letras maiúsculas, minúsculas, dígitos e símbolos).
2. Quando/se algum projeto passar para **plano Pro**:
   - No mesmo ecrã (**Authentication > Sign In / Providers > Email / Password Settings**), ativar **Prevent use of leaked passwords (HaveIBeenPwned.org)**.
   - Voltar a correr **Database > Security Advisor** e confirmar que o aviso `auth_leaked_password_protection` desaparece.
3. **Alternativa gratuita futura na app (opcional, fora da Fase 2):** se quiseres bloquear palavras-passe vazadas mantendo o plano Free, a app Flutter pode consultar a API pública k-anonymity da HaveIBeenPwned (enviando apenas os primeiros 5 caracteres do hash SHA-1 da palavra-passe, nunca a palavra-passe) no registo e na alteração de palavra-passe.

## 5. Nota sobre itens fora do âmbito da Fase 2

Os achados **F2** (`spaces.created_by` editável por admin convidado via `UPDATE` direto na tabela `spaces`) e **F3** (teste adicional de cascata do `0019_delete_space`) pertencem ao endurecimento de tabelas/políticas RLS (`R-02`) e não às funções `SECURITY DEFINER`, pelo que ficam propositadamente fora da migração `0023` para manter este PR focado e limpo.

## Atualização a 24/12/2026 (R-56, migração `0030`)

- A migração `0030_transfer_ownership.sql` acrescenta `public.transfer_ownership(uuid, uuid)`, `SECURITY DEFINER` com `search_path = public`, `EXECUTE` revogado a `public` e `anon` e dado só a `authenticated`. Passam a ser 21 as funções `SECURITY DEFINER` de API/RLS executáveis por `authenticated` (eram 20 no topo da cadeia até à `0029`). O teste `0023_security_definer_hardening.test.sql` foi atualizado para 21; a migração `0023` ficou intacta.
- `SECURITY DEFINER` é necessário porque o `guard_owner` impede qualquer escrita direta de `relationship = 'owner'`. A função verifica a sessão e que quem chama é o owner atual antes de abrir a janela `lumina.owner_handover = 'on'`, que fecha logo a seguir às duas atualizações.

## Atualização a 26/12/2026 (até à migração `0036`)

- Lido numa base local com `0001` a `0036`: 35 funções `SECURITY DEFINER` em `public`, todas com `search_path = public` e nenhuma executável por `anon`. São 21 de API/RLS, executáveis por `authenticated`, e 14 de trigger/internas, que ninguém chama pela API.
- **Face à tabela da secção 2 (19 funções)** entraram duas: `export_my_data()` (`0027`), que devolve só os dados de quem chama, e `transfer_ownership(uuid, uuid)` (`0030`).
- **Face à lista da secção 3 (12 funções)** entraram duas: `expire_invites_on_admin_leave()` (`0025`) e `validate_floorplan()` (`0033`).
- Os textos das secções 1 a 3 ficam como registo de 23/12/2026. Várias destas funções foram redefinidas depois (por exemplo, `accept_invite` na `0033`): vale sempre a última definição nas migrações.
