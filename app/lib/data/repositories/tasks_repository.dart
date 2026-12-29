import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/task.dart';
import '../../domain/models/task_supply.dart';
import 'paged_rows.dart';

/// Tarefas do espaço: tabela `tasks` (0003) mais as RPCs que já existiam.
abstract class TasksRepository {
  /// Traz todas as que faltam fechar e, das confirmadas e das canceladas, as
  /// [historyLimit] mais recentes de cada.
  Future<List<Task>> listForSpace(
    String spaceId, {
    int historyLimit = SupabaseTasksRepository.defaultListLimit,
  });
  Future<Task> create({
    required String spaceId,
    required String title,
    String? zoneId,
    DateTime? dueAt,
    String? assigneeId,
    int? points,
  });
  Future<void> updateDetails(
    String taskId, {
    String? zoneId,
    DateTime? dueAt,
    String? assigneeId,
    int? points,
    bool updateZone = true,
    bool updateDue = true,
    bool updateAssignee = false,
    bool updatePoints = false,
  });
  Future<void> startTask(String taskId);
  Future<void> markDone(String taskId);
  Future<void> reopen(String taskId);
  Future<void> cancelTask(String taskId);
  Future<void> deleteTask(String taskId);
  Future<void> verifyTask(String taskId);
  Future<void> setMyRanking(String spaceId, {required bool show});
  Future<List<TaskSupply>> listSupplies(String taskId);
  Future<TaskSupply> addSupply({
    required String taskId,
    required String spaceId,
    required String name,
    bool isMissing = true,
  });
  Future<void> setSupplyMissing(String supplyId, {required bool isMissing});
}

/// Tarefas que nunca podem faltar na lista: por fazer, em curso e concluídas
/// à espera de confirmação.
bool isPendingTask({required String status, required bool verified}) =>
    switch (status) {
      'todo' || 'in_progress' => true,
      'done' => !verified,
      _ => false,
    };

/// O critério de [isPendingTask] na sintaxe do PostgREST.
const pendingTasksFilter =
    'status.in.(todo,in_progress),and(status.eq.done,verified_at.is.null)';

enum TaskAction { start, complete, reopen, cancel, verify }

abstract interface class VersionedTasks {
  Future<void> apply(String id, TaskAction action, String? version);
}

class SupabaseTasksRepository implements TasksRepository, VersionedTasks {
  SupabaseTasksRepository(this._client);
  final SupabaseClient _client;

  /// Tamanho de cada página das pendentes e medida do histórico (R-44).
  static const int defaultListLimit = 200;

  static const _columns =
      'id, space_id, title, status, points, created_at, completed_at, '
      'zone_id, due_at, executed_by, verified_at, created_by, assignee_id, '
      'conceived_by, planned_by, rule_id, updated_at';

  @override
  Future<List<Task>> listForSpace(
    String spaceId, {
    int historyLimit = defaultListLimit,
  }) async {
    final results = await Future.wait([
      // Pendentes: todas, em páginas, porque o servidor também limita as linhas.
      fetchAllById(defaultListLimit, (afterId) {
        var query = _client
            .from('tasks')
            .select(_columns)
            .eq('space_id', spaceId)
            .or(pendingTasksFilter);
        if (afterId != null) query = query.gt('id', afterId);
        return query.order('id', ascending: true).limit(defaultListLimit);
      }),
      // Confirmadas: pela data em que se fizeram. Pela de criação, uma tarefa
      // antiga acabada hoje ficava de fora.
      fetchRecent(
        historyLimit,
        (from, to) => _client
            .from('tasks')
            .select(_columns)
            .eq('space_id', spaceId)
            .eq('status', 'done')
            .not('verified_at', 'is', null)
            .order('completed_at', ascending: false)
            .order('id', ascending: true)
            .range(from, to),
      ),
      fetchRecent(
        historyLimit,
        (from, to) => _client
            .from('tasks')
            .select(_columns)
            .eq('space_id', spaceId)
            .eq('status', 'cancelled')
            .order('created_at', ascending: false)
            .order('id', ascending: true)
            .range(from, to),
      ),
    ]);
    return sortTasks([
      for (final row in mergeRowsById(results)) taskFromRow(row),
    ]);
  }

  @override
  Future<Task> create({
    required String spaceId,
    required String title,
    String? zoneId,
    DateTime? dueAt,
    String? assigneeId,
    int? points,
  }) async {
    final row = await _client
        .from('tasks')
        .insert(
          createTaskPayload(
            spaceId: spaceId,
            title: title,
            zoneId: zoneId,
            dueAt: dueAt,
            assigneeId: assigneeId,
            points: points,
          ),
        )
        .select(_columns)
        .single();
    return taskFromRow(row);
  }

  @override
  Future<void> updateDetails(
    String taskId, {
    String? zoneId,
    DateTime? dueAt,
    String? assigneeId,
    int? points,
    bool updateZone = true,
    bool updateDue = true,
    bool updateAssignee = false,
    bool updatePoints = false,
  }) async {
    final payload = updateTaskDetailsPayload(
      zoneId: zoneId,
      dueAt: dueAt,
      assigneeId: assigneeId,
      points: points,
      updateZone: updateZone,
      updateDue: updateDue,
      updateAssignee: updateAssignee,
      updatePoints: updatePoints,
    );
    if (payload.isEmpty) return;
    final rows = await _client
        .from('tasks')
        .update(payload)
        .eq('id', taskId)
        .select('id');
    ensureRowUpdated(rows);
  }

  @override
  Future<void> startTask(String taskId) =>
      apply(taskId, TaskAction.start, null);

  @override
  Future<void> markDone(String taskId) =>
      apply(taskId, TaskAction.complete, null);

  @override
  Future<void> reopen(String taskId) => apply(taskId, TaskAction.reopen, null);

  @override
  Future<void> cancelTask(String taskId) =>
      apply(taskId, TaskAction.cancel, null);

  @override
  Future<void> verifyTask(String taskId) =>
      apply(taskId, TaskAction.verify, null);

  @override
  Future<void> apply(String id, TaskAction action, String? version) async {
    final payload = switch (action) {
      TaskAction.start => startTaskPayload(),
      TaskAction.complete => markDonePayload(),
      TaskAction.reopen => reopenPayload(),
      TaskAction.cancel => cancelTaskPayload(),
      TaskAction.verify => null,
    };
    try {
      await _client.rpc(
        payload == null ? 'verify_task_if_current' : 'set_task_status',
        params: {
          'p_task': id,
          'p_expected_updated_at': version,
          if (payload != null) 'p_status': payload['status'],
        },
      );
    } on PostgrestException catch (e) {
      if (e.code == 'PT409') throw const TaskConflict();
      if (e.code != 'PGRST202') rethrow;
      if (payload == null) {
        // A função antiga não permite conferir a versão de forma atómica.
        if (version != null) rethrow;
        await _client.rpc('verify_task', params: verifyTaskParams(id));
        return;
      }
      var query = _client.from('tasks').update(payload).eq('id', id);
      if (version != null) query = query.eq('updated_at', version);
      final rows = await query.select('id');
      if (rows.isEmpty && version != null) throw const TaskConflict();
      ensureRowUpdated(rows);
    }
  }

  @override
  Future<void> deleteTask(String taskId) async {
    final rows = await _client
        .from('tasks')
        .delete()
        .eq('id', taskId)
        .select('id');
    ensureRowUpdated(rows);
  }

  @override
  Future<void> setMyRanking(String spaceId, {required bool show}) => _client
      .rpc('set_my_ranking', params: setMyRankingParams(spaceId, show: show));

  static const _supplyColumns =
      'id, task_id, space_id, name, quantity, unit, is_missing, created_at';

  @override
  Future<List<TaskSupply>> listSupplies(String taskId) async {
    final rows = await _client
        .from('task_supplies')
        .select(_supplyColumns)
        .eq('task_id', taskId)
        .order('created_at');
    return [for (final row in rows) supplyFromRow(row)];
  }

  @override
  Future<TaskSupply> addSupply({
    required String taskId,
    required String spaceId,
    required String name,
    bool isMissing = true,
  }) async {
    final row = await _client
        .from('task_supplies')
        .insert(
          createSupplyPayload(
            taskId: taskId,
            spaceId: spaceId,
            name: name,
            isMissing: isMissing,
          ),
        )
        .select(_supplyColumns)
        .single();
    return supplyFromRow(row);
  }

  @override
  Future<void> setSupplyMissing(
    String supplyId, {
    required bool isMissing,
  }) async {
    final rows = await _client
        .from('task_supplies')
        .update(setSupplyMissingPayload(isMissing: isMissing))
        .eq('id', supplyId)
        .select('id');
    ensureRowUpdated(rows);
  }
}

/// Título aceite pela check da tabela (1 a 120 depois do trim).
bool isTaskTitleValid(String raw) {
  final n = raw.trim().length;
  return n >= 1 && n <= 120;
}

/// Pontos de uma tarefa definidos pelo admin (inteiro entre 0 e 100, R-07).
int? parseTaskPoints(String raw) {
  final s = raw.trim();
  if (s.isEmpty || !RegExp(r'^\d+$').hasMatch(s)) return null;
  final n = int.tryParse(s);
  if (n == null || n < 0 || n > 100) return null;
  return n;
}

Task taskFromRow(Map<String, dynamic> row) => Task(
  id: row['id'] as String,
  spaceId: row['space_id'] as String,
  title: row['title'] as String,
  status: fromDbEnum(TaskStatus.values, row['status'] as String),
  updatedAt: row['updated_at'] as String?,
  createdAt: DateTime.parse(row['created_at'] as String),
  completedAt: row['completed_at'] == null
      ? null
      : DateTime.parse(row['completed_at'] as String),
  zoneId: row['zone_id'] as String?,
  dueAt: row['due_at'] == null
      ? null
      : DateTime.parse(row['due_at'] as String).toLocal(),
  points: (row['points'] as num?)?.toInt() ?? 10,
  executedBy: row['executed_by'] as String?,
  verifiedAt: row['verified_at'] == null
      ? null
      : DateTime.parse(row['verified_at'] as String).toLocal(),
  createdBy: row['created_by'] as String?,
  assigneeId: row['assignee_id'] as String?,
  conceivedBy: row['conceived_by'] as String?,
  plannedBy: row['planned_by'] as String?,
  ruleId: row['rule_id'] as String?,
);

/// Por fazer (todo, depois in_progress, `created_at` asc), feitas
/// (`completed_at` desc, senão `created_at`), e canceladas no fim
/// (`created_at` desc). A UI é que decide que secções mostrar.
List<Task> sortTasks(List<Task> tasks) {
  final sorted = [...tasks];
  sorted.sort((a, b) {
    final rank = _rank(a.status).compareTo(_rank(b.status));
    if (rank != 0) return rank;
    if (a.status == TaskStatus.done) {
      final ad = a.completedAt ?? a.createdAt;
      final bd = b.completedAt ?? b.createdAt;
      return bd.compareTo(ad);
    }
    if (a.status == TaskStatus.cancelled) {
      return b.createdAt.compareTo(a.createdAt);
    }
    return a.createdAt.compareTo(b.createdAt);
  });
  return sorted;
}

int _rank(TaskStatus status) => switch (status) {
  TaskStatus.todo => 0,
  TaskStatus.inProgress => 1,
  TaskStatus.done => 2,
  TaskStatus.cancelled => 3,
};

/// Insert directo. Não manda `status` (o default da tabela é `todo`).
Map<String, dynamic> createTaskPayload({
  required String spaceId,
  required String title,
  String? zoneId,
  DateTime? dueAt,
  String? assigneeId,
  int? points,
}) => {
  'space_id': spaceId,
  'title': title.trim(),
  'zone_id': ?zoneId,
  'due_at': ?dueAt?.toUtc().toIso8601String(),
  'assignee_id': ?assigneeId,
  'points': ?points,
};

Map<String, dynamic> updateTaskDetailsPayload({
  String? zoneId,
  DateTime? dueAt,
  String? assigneeId,
  int? points,
  bool updateZone = true,
  bool updateDue = true,
  bool updateAssignee = false,
  bool updatePoints = false,
}) => {
  if (updateZone) 'zone_id': zoneId,
  if (updateDue) 'due_at': dueAt?.toUtc().toIso8601String(),
  if (updateAssignee) 'assignee_id': assigneeId,
  if (updatePoints && points != null) 'points': points,
};

Map<String, dynamic> startTaskPayload() => {'status': 'in_progress'};

Map<String, dynamic> markDonePayload() => {'status': 'done'};

/// Volta a `todo`. O trigger `reset_verification` estorna os pontos se
/// a tarefa já estava confirmada e limpa `verified_at`; desde a 0014 o
/// `validate_task` limpa sempre `executed_by` ao sair de `done`, por isso
/// quem voltar a concluir fica como executor.
Map<String, dynamic> reopenPayload() => {'status': 'todo'};

Map<String, dynamic> cancelTaskPayload() => {'status': 'cancelled'};

Map<String, dynamic> verifyTaskParams(String taskId) => {'p_task': taskId};

Map<String, dynamic> setMyRankingParams(String spaceId, {required bool show}) =>
    {'p_space': spaceId, 'p_show': show};

/// Nome aceite pela check da tabela (1 a 80 depois do trim).
bool isSupplyNameValid(String raw) {
  final n = raw.trim().length;
  return n >= 1 && n <= 80;
}

num supplyQuantityFrom(Object? value) {
  if (value is num) return value;
  return num.parse(value! as String);
}

TaskSupply supplyFromRow(Map<String, dynamic> row) => TaskSupply(
  id: row['id'] as String,
  taskId: row['task_id'] as String,
  spaceId: row['space_id'] as String,
  name: row['name'] as String,
  isMissing: row['is_missing'] as bool,
  createdAt: DateTime.parse(row['created_at'] as String),
  quantity: supplyQuantityFrom(row['quantity']),
  unit: row['unit'] as String?,
);

Map<String, dynamic> createSupplyPayload({
  required String taskId,
  required String spaceId,
  required String name,
  bool isMissing = true,
}) => {
  'task_id': taskId,
  'space_id': spaceId,
  'name': name.trim(),
  'is_missing': isMissing,
};

Map<String, dynamic> setSupplyMissingPayload({required bool isMissing}) => {
  'is_missing': isMissing,
};
