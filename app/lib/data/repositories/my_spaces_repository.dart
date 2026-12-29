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
    final trimmed = _validatedTrimmedName(name);
    final rows = await _client
        .from('spaces')
        .update({'name': trimmed})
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
}) {
  final trimmed = _validatedTrimmedName(name);
  return {'p_name': trimmed, 'p_kind': toDbEnum(kind)};
}

/// Valida o nome (1 a 80 pontos de código depois do trim) e devolve-o limpo.
String _validatedTrimmedName(String name) {
  final trimmed = name.trim();
  final length = trimmed.runes.length;
  if (length < 1 || length > 80) {
    throw ArgumentError('O nome do espaço tem de ter entre 1 e 80 caracteres.');
  }
  return trimmed;
}

/// Normaliza o nome para ordenação: trim, minúsculas e acentos portugueses
/// como a letra base (áàâãä→a, éèêë→e, íìîï→i, óòôõö→o, úùûü→u, ç→c, ñ→n).
String _normalizeForSort(String name) {
  var s = name.trim().toLowerCase();
  s = s
      .replaceAll('á', 'a')
      .replaceAll('à', 'a')
      .replaceAll('â', 'a')
      .replaceAll('ã', 'a')
      .replaceAll('ä', 'a')
      .replaceAll('é', 'e')
      .replaceAll('è', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('ë', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ì', 'i')
      .replaceAll('î', 'i')
      .replaceAll('ï', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ò', 'o')
      .replaceAll('ô', 'o')
      .replaceAll('õ', 'o')
      .replaceAll('ö', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ù', 'u')
      .replaceAll('û', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ç', 'c')
      .replaceAll('ñ', 'n');
  return s;
}

List<SpaceSummary> sortSpaces(List<SpaceSummary> list) => list
  ..sort((a, b) {
    final na = _normalizeForSort(a.name);
    final nb = _normalizeForSort(b.name);
    final cmp = na.compareTo(nb);
    if (cmp != 0) return cmp;

    final ta = a.name.trim().toLowerCase();
    final tb = b.name.trim().toLowerCase();
    final cmp2 = ta.compareTo(tb);
    if (cmp2 != 0) return cmp2;

    final cmp3 = a.name.compareTo(b.name);
    if (cmp3 != 0) return cmp3;

    return a.id.compareTo(b.id);
  });
