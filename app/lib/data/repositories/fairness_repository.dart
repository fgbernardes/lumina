import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/i18n/formatters.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/fairness.dart';

/// Disponibilidade e carga de cada pessoa (0051).
abstract class FairnessRepository {
  Future<Fairness> forSpace(String spaceId);

  /// Só a própria. O servidor não deixa escrever a de outra pessoa.
  Future<void> saveAvailability(String spaceId, Availability availability);
}

class SupabaseFairnessRepository implements FairnessRepository {
  SupabaseFairnessRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<Fairness> forSpace(String spaceId) async {
    final me = _client.auth.currentUser?.id;
    final [mine, loads] = await Future.wait<Object?>([
      if (me == null)
        Future.value(const <Object?>[])
      else
        _client
            .from('member_availability')
            .select('level, away_from, away_until')
            .eq('space_id', spaceId)
            // Um admin lê a de toda a gente: aqui só interessa a própria.
            .eq('user_id', me)
            // Sem `maybeSingle`, que esconde o código de uma tabela em falta.
            .limit(1),
      _client.rpc('luma_workload', params: {'p_space': spaceId}),
    ]);
    return Fairness(
      availability: availabilityFromRow(
        (mine! as List).firstOrNull as Map<String, dynamic>?,
      ),
      workloads: [
        for (final row in loads! as List)
          workloadFromRow(row as Map<String, dynamic>),
      ],
    );
  }

  @override
  Future<void> saveAvailability(String spaceId, Availability availability) =>
      // Sem `user_id`: vem da sessão e a coluna não se escreve.
      _client.from('member_availability').upsert({
        'space_id': spaceId,
        'level': toDbEnum(availability.level),
        'away_from': _day(availability.awayFrom),
        'away_until': _day(availability.awayUntil),
      }, onConflict: 'space_id,user_id');

  static String? _day(DateTime? day) => day == null ? null : formatIsoDate(day);
}

/// Sem linha, a pessoa tem todo o tempo.
Availability availabilityFromRow(Map<String, dynamic>? row) => row == null
    ? const Availability()
    : Availability(
        level: fromDbEnum(AvailabilityLevel.values, row['level'] as String),
        awayFrom: _date(row['away_from']),
        awayUntil: _date(row['away_until']),
      );

DateTime? _date(Object? raw) =>
    raw == null ? null : parseIsoDate(raw as String);

Workload workloadFromRow(Map<String, dynamic> row) => Workload(
  userId: row['user_id'] as String,
  conceived: (row['conceived'] as num).toInt(),
  planned: (row['planned'] as num).toInt(),
  executed: (row['executed'] as num).toInt(),
  total: (row['total'] as num).toDouble(),
  level: fromDbEnum(AvailabilityLevel.values, row['level'] as String),
);
