import 'package:supabase_flutter/supabase_flutter.dart';

/// Operações de privacidade do próprio utilizador (R-49: exportar os meus dados).
abstract class PrivacyRepository {
  Future<Map<String, dynamic>> exportMyData();
}

class SupabasePrivacyRepository implements PrivacyRepository {
  SupabasePrivacyRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<Map<String, dynamic>> exportMyData() async {
    final data = await _client.rpc<Object?>('export_my_data');
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    throw StateError('Resposta inesperada de export_my_data');
  }
}
