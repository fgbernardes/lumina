import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';

/// Comprimento máximo de profiles.display_name (S9 / migração 0029).
const int kMaxDisplayNameLength = 60;

/// Dados de conta do utilizador atual (tabela profiles, política profiles_update).
abstract class AccountRepository {
  Future<String> getMyDisplayName();
  Future<void> updateDisplayName(String displayName);

  /// Elimina a conta de quem tem sessão (RPC `delete_my_account`, 0020).
  /// Não termina a sessão neste dispositivo: isso fica para quem chama.
  Future<void> deleteAccount();
}

class SupabaseAccountRepository implements AccountRepository {
  SupabaseAccountRepository(this._client);
  final SupabaseClient _client;

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Sem sessão');
    return id;
  }

  @override
  Future<String> getMyDisplayName() async {
    final row = await _client
        .from('profiles')
        .select('display_name')
        .eq('id', _uid)
        .single();
    return (row['display_name'] as String?) ?? '';
  }

  @override
  Future<void> updateDisplayName(String displayName) async {
    final rows = await _client
        .from('profiles')
        .update({'display_name': displayName.trim()})
        .eq('id', _uid)
        .select('id');
    ensureRowUpdated(rows);
  }

  @override
  Future<void> deleteAccount() => _client.rpc<void>('delete_my_account');
}
