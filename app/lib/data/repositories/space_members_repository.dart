import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/space_member.dart';

/// Membros do espaço, para o rateio das despesas e o ecrã de membros.
abstract class SpaceMembersRepository {
  Future<List<SpaceMember>> listForSpace(String spaceId);
  Future<void> setVisibility(
    String spaceId,
    String userId, {
    bool? canSeeExpenses,
    bool? canSeeOthersTasks,
  });
  Future<void> setMyRanking(String spaceId, {required bool show});
  Future<void> leaveSpace(String spaceId);
  Future<void> setRole(String spaceId, String userId, SpaceRole role);
  Future<void> removeMember(String spaceId, String userId);

  /// R-56: o owner atual passa a posse do espaço a outro membro atual.
  Future<void> transferOwnership({
    required String spaceId,
    required String newOwnerUserId,
  });
}

class SupabaseSpaceMembersRepository implements SpaceMembersRepository {
  SupabaseSpaceMembersRepository(this._client);
  final SupabaseClient _client;

  /// Limite de segurança por consulta para evitar listas sem teto (R-44).
  static const int defaultListLimit = 100;

  @override
  Future<List<SpaceMember>> listForSpace(String spaceId) async {
    final rows = await _client
        .from('space_members')
        .select(
          'user_id, role, relationship, show_in_ranking, can_see_expenses, can_see_others_tasks',
        )
        .eq('space_id', spaceId)
        .order('role')
        .limit(defaultListLimit);
    final ids = [for (final row in rows) row['user_id'] as String];
    final names = <String, String>{};
    if (ids.isNotEmpty) {
      final profiles = await _client
          .from('profiles')
          .select('id, display_name')
          .inFilter('id', ids);
      for (final p in profiles) {
        names[p['id'] as String] = p['display_name'] as String;
      }
    }
    return sortMembers([
      for (final row in rows)
        spaceMemberFromRow(
          row,
          displayName: names[row['user_id'] as String] ?? '',
        ),
    ]);
  }

  @override
  Future<void> setVisibility(
    String spaceId,
    String userId, {
    bool? canSeeExpenses,
    bool? canSeeOthersTasks,
  }) async {
    final payload = setVisibilityPayload(
      canSeeExpenses: canSeeExpenses,
      canSeeOthersTasks: canSeeOthersTasks,
    );
    if (payload.isEmpty) return;
    final rows = await _client
        .from('space_members')
        .update(payload)
        .eq('space_id', spaceId)
        .eq('user_id', userId)
        .select('user_id');
    ensureRowUpdated(rows);
  }

  @override
  Future<void> setMyRanking(String spaceId, {required bool show}) async {
    await _client.rpc(
      'set_my_ranking',
      params: setMyRankingParams(spaceId: spaceId, show: show),
    );
  }

  @override
  Future<void> leaveSpace(String spaceId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sem sessão');
    final rows = await _client
        .from('space_members')
        .delete()
        .eq('space_id', spaceId)
        .eq('user_id', uid)
        .select('user_id');
    ensureRowUpdated(rows);
  }

  @override
  Future<void> setRole(String spaceId, String userId, SpaceRole role) async {
    final rows = await _client
        .from('space_members')
        .update({'role': toDbEnum(role)})
        .eq('space_id', spaceId)
        .eq('user_id', userId)
        .select('user_id');
    ensureRowUpdated(rows);
  }

  @override
  Future<void> removeMember(String spaceId, String userId) async {
    final rows = await _client
        .from('space_members')
        .delete()
        .eq('space_id', spaceId)
        .eq('user_id', userId)
        .select('user_id');
    ensureRowUpdated(rows);
  }

  @override
  Future<void> transferOwnership({
    required String spaceId,
    required String newOwnerUserId,
  }) async {
    await _client.rpc(
      'transfer_ownership',
      params: transferOwnershipParams(
        spaceId: spaceId,
        newOwnerUserId: newOwnerUserId,
      ),
    );
  }
}

/// Por nome de apresentação, estável.
List<SpaceMember> sortMembers(List<SpaceMember> items) {
  items.sort(
    (a, b) =>
        a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
  );
  return items;
}

String memberDisplayName(SpaceMember m, String fallback) {
  final n = m.displayName.trim();
  return n.isEmpty ? fallback : n;
}

bool _flag(Object? value) => value != false;

SpaceMember spaceMemberFromRow(
  Map<String, dynamic> row, {
  required String displayName,
}) => SpaceMember(
  userId: row['user_id'] as String,
  role: fromDbEnum(SpaceRole.values, row['role'] as String),
  displayName: displayName,
  relationship: (row['relationship'] as String?) ?? 'resident',
  showInRanking: row['show_in_ranking'] == true,
  canSeeExpenses: _flag(row['can_see_expenses']),
  canSeeOthersTasks: _flag(row['can_see_others_tasks']),
);

Map<String, dynamic> setMyRankingParams({
  required String spaceId,
  required bool show,
}) => {'p_space': spaceId, 'p_show': show};

Map<String, dynamic> transferOwnershipParams({
  required String spaceId,
  required String newOwnerUserId,
}) => {'p_space': spaceId, 'p_new_owner': newOwnerUserId};

Map<String, dynamic> setVisibilityPayload({
  bool? canSeeExpenses,
  bool? canSeeOthersTasks,
}) => {
  'can_see_expenses': ?canSeeExpenses,
  'can_see_others_tasks': ?canSeeOthersTasks,
};
