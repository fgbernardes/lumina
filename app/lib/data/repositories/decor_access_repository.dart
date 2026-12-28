import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/decor_access.dart';

/// Artigos premium (0046) e recompensas ganhas pelo espaço (0047).
abstract class DecorAccessRepository {
  Future<DecorAccess> forSpace(String spaceId);
}

class SupabaseDecorAccessRepository implements DecorAccessRepository {
  SupabaseDecorAccessRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<DecorAccess> forSpace(String spaceId) async {
    final [premium, unlocked] = await Future.wait([
      _client.from('decor_catalog').select('key').eq('is_premium', true),
      _client.from('space_unlocks').select('item_key').eq('space_id', spaceId),
    ]);
    return DecorAccess(
      premium: {for (final row in premium) row['key'] as String},
      unlocked: {for (final row in unlocked) row['item_key'] as String},
    );
  }
}
