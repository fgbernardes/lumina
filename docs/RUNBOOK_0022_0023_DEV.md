# Runbook de Aplicação das Migrações 0022 e 0023 em Lumina Dev

- **Estado:** Concluído. A `0022` e a `0023` estão aplicadas no Lumina dev desde 24/12/2026. Este documento fica só como histórico.
- **Atualização de 25/12/2026:** o Lumina dev (`oilmnibrvcvppqzpfnyl`) está pausado (`INACTIVE`) desde 25/12/2026. O projeto ativo da Lumina passou a ser o Lumina prod (`eyksbutypmiavtmfodsf`), com as migrações `0001` a `0034_expense_rounding_rule_members`. A `0035_social_login_profile_name.sql` está no `main` e ainda por aplicar no Lumina prod, à espera do OK do Filipe.
- **Projeto alvo:** Lumina dev (`oilmnibrvcvppqzpfnyl`, região `eu-west-1`, Irlanda, UE).
- **Projetos proibidos:** NUNCA tocar em «Cultura Grátis Lisboa» nem em «CGL Ensaio SQL».
- **Data de preparação:** 23/12/2026 (Lote 5, após merge do PR #17 em `main` no commit `f820cfb`).

## 1. Estado atual verificado (só leitura)
Via `list_migrations` em `oilmnibrvcvppqzpfnyl`:
- Total atual em `supabase_migrations.schema_migrations`: **22 registos** (`0001` a `0021` + entrada histórica `20261103120312 | tasks_shopping_fix`).
- Última migração aplicada em dev: `20261223091411 | 0021_task_points_guards`.
- Migrações presentes em `main` (`f820cfb`) e **pendentes de aplicação em dev**:
  1. `backend/supabase/migrations/0022_delete_account_points_verify.sql` (G1, G2, G3; integrada no PR #13).
  2. `backend/supabase/migrations/0023_security_definer_hardening.sql` (SD-1, SD-2, SD-3; integrada no PR #17).

## 2. Pré-verificações obrigatórias antes de aplicar
1. Confirmar que o `project_id` selecionado é exatamente `oilmnibrvcvppqzpfnyl`.
2. Confirmar que não existe nenhuma outra operação de migração em curso.
3. Verificar o estado atual da tabela `supabase_migrations.schema_migrations` (deve terminar em `0021_task_points_guards`).
4. Confirmar que os testes `pgTAP` passam localmente e no CI sobre `0001`..`0023` (já verificado verde 4/4 no PR #17).

## 3. Ordem exata de aplicação (após OK explícito do Filipe)
1. **Aplicar `0022_delete_account_points_verify`:**
   - Atualiza `public.handle_user_deleted()` (solta `assignee_id` e `executed_by` na mesma instrução antes da cascata de `space_members`; desativa regras fixas da Luma do utilizador; transfere posse ou apaga espaço vazio).
   - Atualiza `public.validate_task()` (só valida pertença de `assignee_id`/`executed_by` quando a coluna é inserida ou alterada).
   - Atualiza `public.space_dashboard(uuid)` (`points_total` passa a somar apenas membros atuais com `show_in_ranking = true`, mantendo `null` com menos de 3 membros).
   - Atualiza `public.verify_task(uuid)` (erro de negócio `22023` claro se `executed_by is null`).
2. **Aplicar `0023_security_definer_hardening`:**
   - Endurece `public.create_expense` (SD-1: valida pertença de `p_shopping_item` e `p_task` a `p_space` e pesos > 0 em modo `shares`).
   - Endurece `public.accept_invite` (SD-2: valida `auth.uid()` logo no início com `28000` e não consome convite se o utilizador já for membro).
   - Endurece `public.set_my_ranking` (SD-3: valida `auth.uid()` com `28000` e `p_show is not null` com `22023`).

## 4. Verificação pós-aplicação (critérios de aceitação)
1. `list_migrations` em `oilmnibrvcvppqzpfnyl` deve mostrar `0022_delete_account_points_verify` e `0023_security_definer_hardening` como os dois últimos registos.
2. Confirmar que todas as 19 funções `SECURITY DEFINER` executáveis por `authenticated` mantêm `search_path = public` e zero permissões `EXECUTE` para `public` e `anon`.
3. Confirmar nos advisories de segurança do Supabase que não surgiram novos alertas críticos ou altos (o único aviso conhecido no plano Free permanece `auth_leaked_password_protection`).

## 5. Contingência e rollback
- Ambas as migrações são puramente `CREATE OR REPLACE FUNCTION` e `REVOKE/GRANT` sem alterações destrutivas de esquema nem perda de dados.
- Em caso de regressão funcional numa função, o rollback consiste em reaplicar a definição anterior da função a partir de `0020_delete_account.sql` / `0021_task_points_guards.sql` numa nova migração corretiva (nunca editar histórico já aplicado).
