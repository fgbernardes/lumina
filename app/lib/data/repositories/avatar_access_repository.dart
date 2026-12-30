import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/network/deadline.dart';
import '../../domain/models/avatar_access.dart';
import '../supabase_client.dart';
import 'providers.dart';

final avatarAccessProvider = FutureProvider.autoDispose<AvatarAccess>((ref) {
  final id = ref.watch(currentUserIdProvider);
  if (id == null) return const AvatarAccess();
  return AvatarAccessRepository(ref.watch(supabaseClientProvider)).load(id);
}, retry: (_, _) => null);

class AvatarAccessRepository {
  AvatarAccessRepository(this.client);
  final SupabaseClient client;

  Future<AvatarAccess> load(String userId) async {
    var incomplete = false;
    Future<T> read<T>(Future<T> request, T fallback) async {
      try {
        return await request.timeout(networkDeadline);
      } catch (error) {
        if (!isFeatureMissing(error)) incomplete = true;
        return fallback;
      }
    }

    final (items, mine, edition) = await (
      read(
        client.from('avatar_premium_items').select('key,price_cents'),
        const <Map<String, dynamic>>[],
      ),
      read(
        client.from('person_unlocks').select('item_key').eq('user_id', userId),
        const <Map<String, dynamic>>[],
      ),
      read(client.rpc<bool>('has_edition_access'), false),
    ).wait;
    return AvatarAccess(
      prices: {
        for (final row in items)
          row['key'] as String: row['price_cents'] as int?,
      },
      unlocked: {for (final row in mine) row['item_key'] as String},
      edition: edition,
      incomplete: incomplete,
    );
  }
}
