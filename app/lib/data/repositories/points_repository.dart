import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/enums.dart';
import '../../domain/models/points_event.dart';
import 'paged_rows.dart';

/// Limite de ajuste manual de pontos alinhado com a migração 0021 (M2).
const int kMaxPointsAdjust = 10000;

/// Histórico de pontos do próprio e ajuste manual por admin.
abstract class PointsRepository {
  /// Quantos eventos traz a lista, dos mais recentes para os mais antigos.
  static const int defaultListLimit = 50;

  Future<List<PointsEvent>> listMine(
    String spaceId, {
    int limit = defaultListLimit,
  });
  Future<void> adjust({
    required String spaceId,
    required String userId,
    required int points,
    required String note,
  });
}

class SupabasePointsRepository implements PointsRepository {
  SupabasePointsRepository(this._client);
  final SupabaseClient _client;

  static const _columns =
      'id, space_id, user_id, task_id, reason, points, note, created_at';

  @override
  Future<List<PointsEvent>> listMine(
    String spaceId, {
    int limit = PointsRepository.defaultListLimit,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sem sessão');
    final rows = await fetchRecent(
      limit,
      (from, to) => _client
          .from('points_events')
          .select(_columns)
          .eq('space_id', spaceId)
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .order('id', ascending: true)
          .range(from, to),
    );
    return [for (final row in rows) pointsEventFromRow(row)];
  }

  @override
  Future<void> adjust({
    required String spaceId,
    required String userId,
    required int points,
    required String note,
  }) async {
    await _client.rpc(
      'adjust_points',
      params: adjustPointsParams(
        spaceId: spaceId,
        userId: userId,
        points: points,
        note: note,
      ),
    );
  }
}

PointsEvent pointsEventFromRow(Map<String, dynamic> row) => PointsEvent(
  id: row['id'] as String,
  spaceId: row['space_id'] as String,
  userId: row['user_id'] as String,
  taskId: row['task_id'] as String?,
  reason: fromDbEnum(PointsReason.values, row['reason'] as String),
  points: (row['points'] as num).toInt(),
  note: row['note'] as String?,
  createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
);

Map<String, dynamic> adjustPointsParams({
  required String spaceId,
  required String userId,
  required int points,
  required String note,
}) => {
  'p_space': spaceId,
  'p_user': userId,
  'p_points': points,
  'p_note': note.trim(),
};
