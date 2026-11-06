# Lista de tarefas — criar e concluir

Data: 2026-11-06. Branch: `feat/tasks-list`.

Âmbito fechado: lista do espaço atual, criar só com título, `todo` → `done`.
Fora: verificação, pontos, reabrir, cancelar, `in_progress` na UI, CPE, zona,
prazo, materiais, realtime, detalhe.

Não há `create_task` nem `complete_task` nas migrações 0001–0010. Mutações
directas na tabela `tasks` (RLS + trigger `validate_task`). Sem migração nova
e sem alterações aos testes pgTAP.

Decisões por omissão da spec (questões em aberto, sem resposta):

- `in_progress` entra em "Por fazer", a seguir a `todo`.
- `cancelled` fica escondida. Só `sortTasks` a filtra.
- Checkbox das feitas é só leitura.
- Criar é um FAB.

O painel tem um atalho para `/tasks` porque a app não tem menu e, sem isto,
a rota não se alcançava a partir do ecrã de entrada.
