import 'enums.dart';

/// Tarefa visível na lista (migração 0003). Sem zona, prazo, pontos nem CPE.
class Task {
  const Task({
    required this.id,
    required this.spaceId,
    required this.title,
    required this.status,
    required this.createdAt,
    this.completedAt,
  });

  final String id;
  final String spaceId;
  final String title;
  final TaskStatus status;
  final DateTime createdAt;
  final DateTime? completedAt;
}
