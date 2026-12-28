import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/space_goal.dart';

/// Objetivos em conjunto (0047). O progresso e a recompensa são do servidor.
abstract class GoalsRepository {
  Future<SpaceGoals> forSpace(String spaceId);

  /// Qualquer membro escolhe. Um objetivo em pausa continua de onde estava.
  Future<void> choose(String spaceId, String goalKey);

  /// Só admins.
  Future<void> pause(String spaceId, String goalKey);
}

class SupabaseGoalsRepository implements GoalsRepository {
  SupabaseGoalsRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<SpaceGoals> forSpace(String spaceId) async {
    // `Future.wait` e não `.wait`: assim o erro chega cá fora tal como veio.
    final [catalog, chosen, flags] = await Future.wait([
      _client
          .from('goal_catalog')
          .select('key, target, reward_key')
          .order('sort_order'),
      _client
          .from('space_goals')
          .select('goal_key, target, progress, paused_at, completed_at')
          .eq('space_id', spaceId),
      _client.from('feature_flags').select('enabled').eq('key', 'space_goals'),
    ]);
    return goalsFromRows(catalog: catalog, chosen: chosen, flags: flags);
  }

  @override
  Future<void> choose(String spaceId, String goalKey) => _client.rpc(
    'choose_space_goal',
    params: {'p_space': spaceId, 'p_goal': goalKey},
  );

  @override
  Future<void> pause(String spaceId, String goalKey) => _client.rpc(
    'pause_space_goal',
    params: {'p_space': spaceId, 'p_goal': goalKey},
  );
}

/// Junta o catálogo ao que o espaço escolheu. Sem interruptor, está desligado.
SpaceGoals goalsFromRows({
  required List<Map<String, dynamic>> catalog,
  required List<Map<String, dynamic>> chosen,
  required List<Map<String, dynamic>> flags,
}) {
  final byKey = {for (final row in chosen) row['goal_key'] as String: row};
  return SpaceGoals(
    enabled: flags.any((row) => row['enabled'] == true),
    goals: [
      for (final row in catalog)
        if (byKey[row['key']] case final mine)
          SpaceGoal(
            key: row['key'] as String,
            // O alvo é o de quando se escolheu, mesmo que o catálogo mude.
            target: ((mine ?? row)['target'] as num).toInt(),
            rewardKey: row['reward_key'] as String,
            progress: (mine?['progress'] as num?)?.toInt() ?? 0,
            started: mine != null,
            paused: mine?['paused_at'] != null,
            completed: mine?['completed_at'] != null,
          ),
    ],
  );
}
