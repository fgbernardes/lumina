import 'enums.dart';

/// Tarefa visível na lista (migração 0003), com zona, prazo e confirmação.
class Task {
  const Task({
    required this.id,
    required this.spaceId,
    required this.title,
    required this.status,
    required this.createdAt,
    this.updatedAt,
    this.completedAt,
    this.zoneId,
    this.dueAt,
    this.points = 10,
    this.executedBy,
    this.verifiedAt,
    this.createdBy,
    this.assigneeId,
    this.conceivedBy,
    this.plannedBy,
    this.ruleId,
  });

  final String id;
  final String spaceId;
  final String title;
  final TaskStatus status;
  final DateTime createdAt;
  // Mantém os microssegundos também na Web.
  final String? updatedAt;
  final DateTime? completedAt;
  final String? zoneId;
  final DateTime? dueAt;
  final int points;
  final String? executedBy;
  final DateTime? verifiedAt;
  final String? createdBy;
  final String? assigneeId;
  final String? conceivedBy;
  final String? plannedBy;
  final String? ruleId;

  bool get isOpen =>
      status == TaskStatus.todo || status == TaskStatus.inProgress;

  bool get isVerified => verifiedAt != null;

  Task copyWith({
    TaskStatus? status,
    DateTime? completedAt,
    String? zoneId,
    DateTime? dueAt,
    bool clearZone = false,
    bool clearDue = false,
    bool clearCompleted = false,
    int? points,
    String? executedBy,
    bool clearExecuted = false,
    DateTime? verifiedAt,
    bool clearVerified = false,
    String? createdBy,
    String? assigneeId,
    bool clearAssignee = false,
    String? conceivedBy,
    String? plannedBy,
    String? ruleId,
  }) => Task(
    id: id,
    spaceId: spaceId,
    title: title,
    status: status ?? this.status,
    createdAt: createdAt,
    updatedAt: updatedAt,
    completedAt: clearCompleted ? null : (completedAt ?? this.completedAt),
    zoneId: clearZone ? null : (zoneId ?? this.zoneId),
    dueAt: clearDue ? null : (dueAt ?? this.dueAt),
    points: points ?? this.points,
    executedBy: clearExecuted ? null : (executedBy ?? this.executedBy),
    verifiedAt: clearVerified ? null : (verifiedAt ?? this.verifiedAt),
    createdBy: createdBy ?? this.createdBy,
    assigneeId: clearAssignee ? null : (assigneeId ?? this.assigneeId),
    conceivedBy: conceivedBy ?? this.conceivedBy,
    plannedBy: plannedBy ?? this.plannedBy,
    ruleId: ruleId ?? this.ruleId,
  );
}

/// Prazo atrasado: hora do prazo anterior ao instante atual, e tarefa aberta (R-03 / S13).
bool isTaskOverdue(Task task, DateTime now) {
  if (task.dueAt == null || !task.isOpen) return false;
  return task.dueAt!.isBefore(now);
}

/// Data do prazo à hora 20:00 local, alinhada com a Luma.
DateTime taskDueOn(DateTime day) => DateTime(day.year, day.month, day.day, 20);

/// Confirmar dá pontos. Ninguém confirma a própria tarefa, nem mesmo um admin (B1 / decisão 28).
/// Sem `executed_by` a RPC não consegue atribuir os pontos.
bool canVerifyTask({
  required Task task,
  required String? userId,
  required bool isAdmin,
}) {
  if (task.status != TaskStatus.done || task.isVerified) return false;
  if (task.executedBy == null || userId == null) return false;
  if (task.executedBy == userId) return false;
  return true;
}

/// Editar tarefa aberta (zona, prazo, materiais, estado, cancelar): admin, quem criou ou responsável (M5).
bool canEditTask({
  required Task task,
  required String? userId,
  required bool isAdmin,
}) {
  if (!task.isOpen) return false;
  if (isAdmin) return true;
  if (userId == null) return false;
  return userId == task.createdBy || userId == task.assigneeId;
}

/// Concluir tarefa aberta (W3 / decisão 32 / W9): admin pode sempre;
/// com responsável, só o responsável; sem responsável, quem a criou.
bool canCompleteTask({
  required Task task,
  required String? userId,
  required bool isAdmin,
}) {
  if (!task.isOpen) return false;
  if (isAdmin) return true;
  if (userId == null) return false;
  if (task.assigneeId != null) return userId == task.assigneeId;
  return userId == task.createdBy;
}

/// Reabrir tarefa concluída ou cancelada (R-04). Se já está confirmada, só o admin (W3).
bool canReopenTask({
  required Task task,
  required String? userId,
  required bool isAdmin,
}) {
  if (task.status != TaskStatus.done && task.status != TaskStatus.cancelled) {
    return false;
  }
  if (task.status == TaskStatus.done && task.isVerified) {
    return isAdmin;
  }
  if (isAdmin) return true;
  if (userId == null) return false;
  return userId == task.createdBy || userId == task.assigneeId;
}

/// Apagar tarefa: só admin ou quem a criou (R-09). Depois de confirmada, só o admin (GA-04).
bool canDeleteTask({
  required Task task,
  required String? userId,
  required bool isAdmin,
}) {
  if (isAdmin) return true;
  if (userId == null || task.isVerified) return false;
  return userId == task.createdBy;
}
