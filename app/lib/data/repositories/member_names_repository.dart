import 'package:supabase_flutter/supabase_flutter.dart';

/// Nomes a mostrar dos membros (tabela `profiles` da 0001; a RLS deixa ler
/// o próprio e quem partilha espaço contigo).
abstract class MemberNamesRepository {
  Future<Map<String, String>> displayNames(List<String> userIds);
}

class SupabaseMemberNamesRepository implements MemberNamesRepository {
  SupabaseMemberNamesRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<Map<String, String>> displayNames(List<String> userIds) async {
    if (userIds.isEmpty) return const {};
    final rows = await _client
        .from('profiles')
        .select('id, display_name')
        .inFilter('id', userIds);
    return namesFromRows(rows);
  }
}

/// Converte as linhas de `profiles` num mapa id → nome (testável sem rede).
Map<String, String> namesFromRows(List<Map<String, dynamic>> rows) => {
  for (final r in rows) r['id'] as String: r['display_name'] as String,
};
