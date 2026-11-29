import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/enums.dart';
import '../../domain/models/space_member.dart';

/// Membros do espaço, para o rateio das despesas (e, mais tarde, F1-D).
abstract class SpaceMembersRepository {
  Future<List<SpaceMember>> listForSpace(String spaceId);
}

class SupabaseSpaceMembersRepository implements SpaceMembersRepository {
  SupabaseSpaceMembersRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<SpaceMember>> listForSpace(String spaceId) async {
    final rows = await _client
        .from('space_members')
        .select('user_id, role')
        .eq('space_id', spaceId);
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
        SpaceMember(
          userId: row['user_id'] as String,
          role: fromDbEnum(SpaceRole.values, row['role'] as String),
          displayName: names[row['user_id'] as String] ?? '',
        ),
    ]);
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
