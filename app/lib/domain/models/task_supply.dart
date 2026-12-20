/// Material de uma tarefa (tabela `task_supplies`, migração 0003).
class TaskSupply {
  const TaskSupply({
    required this.id,
    required this.taskId,
    required this.spaceId,
    required this.name,
    required this.isMissing,
    required this.createdAt,
    this.quantity = 1,
    this.unit,
  });

  final String id;
  final String taskId;
  final String spaceId;
  final String name;
  final bool isMissing;
  final DateTime createdAt;
  final num quantity;
  final String? unit;
}
