import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/enums.dart';
import '../../domain/models/task.dart';

/// Tarefas do espaço: tabela `tasks` (0003) mais as RPCs que já existiam.
abstract class TasksRepository {
  Future<List<Task>> listForSpace(String spaceId);
  Future<Task> create({required String spaceId, required String title});
  Future<void> markDone(String taskId);
  Future<void> verifyTask(String taskId);
  Future<void> setMyRanking(String spaceId, {required bool show});
}

class SupabaseTasksRepository implements TasksRepository {
  SupabaseTasksRepository(this._client);
  final SupabaseClient _client;

  static const _columns =
      'id, space_id, title, status, created_at, completed_at';

  @override
  Future<List<Task>> listForSpace(String spaceId) async {
    final rows = await _client
        .from('tasks')
        .select(_columns)
        .eq('space_id', spaceId);
    return sortTasks([for (final row in rows) taskFromRow(row)]);
  }

  @override
  Future<Task> create({required String spaceId, required String title}) async {
    final row = await _client
        .from('tasks')
        .insert(createTaskPayload(spaceId: spaceId, title: title))
        .select(_columns)
        .single();
    return taskFromRow(row);
  }

  @override
  Future<void> markDone(String taskId) =>
      _client.from('tasks').update(markDonePayload()).eq('id', taskId);

  @override
  Future<void> verifyTask(String taskId) =>
      _client.rpc('verify_task', params: verifyTaskParams(taskId));

  @override
  Future<void> setMyRanking(String spaceId, {required bool show}) => _client
      .rpc('set_my_ranking', params: setMyRankingParams(spaceId, show: show));
}

/// Título aceite pela check da tabela (1 a 120 depois do trim).
bool isTaskTitleValid(String raw) {
  final n = raw.trim().length;
  return n >= 1 && n <= 120;
}

Task taskFromRow(Map<String, dynamic> row) => Task(
  id: row['id'] as String,
  spaceId: row['space_id'] as String,
  title: row['title'] as String,
  status: fromDbEnum(TaskStatus.values, row['status'] as String),
  createdAt: DateTime.parse(row['created_at'] as String),
  completedAt: row['completed_at'] == null
      ? null
      : DateTime.parse(row['completed_at'] as String),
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
}) => {'space_id': spaceId, 'title': title.trim()};

Map<String, dynamic> markDonePayload() => {'status': 'done'};

Map<String, dynamic> verifyTaskParams(String taskId) => {'p_task': taskId};

Map<String, dynamic> setMyRankingParams(String spaceId, {required bool show}) =>
    {'p_space': spaceId, 'p_show': show};
