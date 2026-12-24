import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/space.dart';

/// Espaços do utilizador atual (tabelas spaces e space_members da 0001).
abstract class MySpacesRepository {
  Future<List<SpaceSummary>> listMine();

  /// Cria o espaço pela RPC create_space (0008); o criador fica admin/owner.
  Future<String> create({required String name, required SpaceKind kind});

  /// Renomeia o espaço (1..80 caracteres).
  Future<void> rename({required String spaceId, required String name});

  /// Apaga o espaço (só o owner, decisão S3 / 0019).
  Future<void> delete({required String spaceId});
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
        .select('role, relationship, spaces(id, name, kind)')
        .eq('user_id', _uid);
    return sortSpaces(rows.map((r) => SpaceSummary.fromMemberRow(r)).toList());
  }

  @override
  Future<String> create({required String name, required SpaceKind kind}) async {
    final id = await _client.rpc(
      'create_space',
      params: createSpaceParams(name: name, kind: kind),
    );
    return id as String;
  }

  @override
  Future<void> rename({required String spaceId, required String name}) async {
    final rows = await _client
        .from('spaces')
        .update({'name': name.trim()})
        .eq('id', spaceId)
        .select('id');
    ensureRowUpdated(rows);
  }

  @override
  Future<void> delete({required String spaceId}) async {
    final rows = await _client
        .from('spaces')
        .delete()
        .eq('id', spaceId)
        .select('id');
    ensureRowUpdated(rows);
  }
}

/// Parâmetros da RPC create_space (testável sem rede).
Map<String, dynamic> createSpaceParams({
  required String name,
  required SpaceKind kind,
}) => {'p_name': name.trim(), 'p_kind': toDbEnum(kind)};

List<SpaceSummary> sortSpaces(List<SpaceSummary> list) =>
    list..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
