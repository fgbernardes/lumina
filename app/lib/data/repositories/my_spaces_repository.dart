import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/enums.dart';
import '../../domain/models/space.dart';

/// Espaços do utilizador atual (tabelas `spaces` e `space_members` da 0001).
abstract class MySpacesRepository {
  Future<List<SpaceSummary>> listMine();

  /// Cria o espaço; o trigger `on_space_created` torna o criador admin.
  Future<String> create({required String name, required SpaceKind kind});
}

class SupabaseMySpacesRepository implements MySpacesRepository {
  SupabaseMySpacesRepository(this._client);
  final SupabaseClient _client;

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Sem sessão');
    return id;
  }

  @override
  Future<List<SpaceSummary>> listMine() async {
    final rows = await _client
        .from('space_members')
        .select('role, spaces(id, name, kind)')
        .eq('user_id', _uid);
    return sortSpaces(rows.map((r) => SpaceSummary.fromMemberRow(r)).toList());
  }

  @override
  Future<String> create({required String name, required SpaceKind kind}) async {
    // Id gerado aqui e insert sem RETURNING: a política spaces_select usa
    // is_member(), e o membro só existe depois do trigger AFTER INSERT,
    // por isso um insert().select() seria recusado pela RLS.
    final id = uuidV4();
    await _client.from('spaces').insert({
      'id': id,
      'name': name.trim(),
      'kind': toDbEnum(kind),
      'created_by': _uid,
    });
    return id;
  }
}

List<SpaceSummary> sortSpaces(List<SpaceSummary> list) =>
    list..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

String uuidV4([Random? random]) {
  final r = random ?? Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
