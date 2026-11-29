import 'enums.dart';

/// Tarefa visível na lista (migração 0003), com zona e prazo opcionais.
class Task {
  const Task({
    required this.id,
    required this.spaceId,
    required this.title,
    required this.status,
    required this.createdAt,
    this.completedAt,
    this.zoneId,
    this.dueAt,
  });

  final String id;
  final String spaceId;
  final String title;
  final TaskStatus status;
  final DateTime createdAt;
  final DateTime? completedAt;
  final String? zoneId;
  final DateTime? dueAt;

  bool get isOpen =>
      status == TaskStatus.todo || status == TaskStatus.inProgress;

  Task copyWith({
    TaskStatus? status,
    DateTime? completedAt,
    String? zoneId,
    DateTime? dueAt,
    bool clearZone = false,
    bool clearDue = false,
  }) => Task(
    id: id,
    spaceId: spaceId,
    title: title,
    status: status ?? this.status,
    createdAt: createdAt,
    completedAt: completedAt ?? this.completedAt,
    zoneId: clearZone ? null : (zoneId ?? this.zoneId),
    dueAt: clearDue ? null : (dueAt ?? this.dueAt),
  );
}

/// Prazo atrasado: dia do prazo anterior a hoje, e a tarefa ainda está aberta.
bool isTaskOverdue(Task task, DateTime now) {
  if (task.dueAt == null || !task.isOpen) return false;
  final due = DateTime(task.dueAt!.year, task.dueAt!.month, task.dueAt!.day);
  final today = DateTime(now.year, now.month, now.day);
  return due.isBefore(today);
}

/// Data do prazo à hora 20:00 local, alinhada com a Luma.
DateTime taskDueOn(DateTime day) => DateTime(day.year, day.month, day.day, 20);
