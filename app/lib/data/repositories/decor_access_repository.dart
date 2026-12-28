import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../domain/models/decor_access.dart';

/// Artigos premium (0046), recompensas ganhas pelo espaço (0047) e o que a
/// própria pessoa pode usar (0053).
abstract class DecorAccessRepository {
  Future<DecorAccess> forSpace(String spaceId);
}

class SupabaseDecorAccessRepository implements DecorAccessRepository {
  SupabaseDecorAccessRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<DecorAccess> forSpace(String spaceId) async {
    // `Future.wait` e não `.wait`: assim o erro chega cá fora tal como veio.
    final [premium, unlocked, edition, mine] = await Future.wait<Object>([
      _keys(
        'key',
        _client.from('decor_catalog').select('key').eq('is_premium', true),
      ),
      _keys(
        'item_key',
        _client
            .from('space_unlocks')
            .select('item_key')
            .eq('space_id', spaceId),
      ),
      _ifThere(
        () async => await _client.rpc('has_edition_access') == true,
        orElse: false,
      ),
      _ifThere(
        // As regras do servidor já só mostram as da própria pessoa.
        () => _keys(
          'item_key',
          _client.from('person_unlocks').select('item_key'),
        ),
        orElse: const <String>{},
      ),
    ]);
    return DecorAccess(
      premium: premium as Set<String>,
      unlocked: unlocked as Set<String>,
      editionAccess: edition as bool,
      personUnlocked: mine as Set<String>,
    );
  }

  static Future<Set<String>> _keys(
    String column,
    Future<List<Map<String, dynamic>>> rows,
  ) async => {for (final row in await rows) row[column] as String};

  /// A 0053 pode ainda não estar no servidor. O catálogo funciona sem ela.
  static Future<T> _ifThere<T>(
    Future<T> Function() ask, {
    required T orElse,
  }) async {
    try {
      return await ask();
    } catch (e) {
      if (isFeatureMissing(e)) return orElse;
      rethrow;
    }
  }
}
