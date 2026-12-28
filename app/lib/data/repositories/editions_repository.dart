import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/space_edition.dart';

/// Funções da migração 0053 que as Edições Especiais usam (ADR-066).
///
/// Num servidor sem a 0053, os pedidos falham como `isFeatureMissing` e os
/// ecrãs dizem que esta parte ainda não está disponível.
class EditionRpc {
  const EditionRpc._();

  /// `(p_space uuid, p_name text, p_email text)`: o código, só para admins de
  /// um espaço da edição.
  static const invite = 'create_edition_invite';

  /// `(p_code text)`: a chave da edição a que a pessoa passa a ter acesso. Não
  /// a torna membro de nenhum espaço.
  static const redeem = 'accept_edition_invite';
}

abstract class EditionsRepository {
  /// Nulo se o espaço não é de nenhuma edição.
  Future<SpaceEdition?> forSpace(String spaceId);

  /// Devolve o código gerado.
  Future<String> invite(
    String spaceId, {
    required String name,
    required String email,
  });

  /// Devolve a chave da edição, como `lumina_ava`.
  Future<String> redeem(String code);
}

class SupabaseEditionsRepository implements EditionsRepository {
  SupabaseEditionsRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<SpaceEdition?> forSpace(String spaceId) async {
    // Sem `maybeSingle`: esconde o código do erro, e um servidor sem a tabela
    // deixava de se reconhecer.
    final rows = await _client
        .from('edition_spaces')
        .select('special_editions!inner(name, invite_prefix, active)')
        .eq('space_id', spaceId)
        .eq('special_editions.active', true)
        .limit(1);
    return editionFromRow(rows.firstOrNull);
  }

  @override
  Future<String> invite(
    String spaceId, {
    required String name,
    required String email,
  }) async => _text(
    await _client.rpc(
      EditionRpc.invite,
      params: {
        'p_space': spaceId,
        'p_name': name.trim(),
        'p_email': email.trim().toLowerCase(),
      },
    ),
  );

  @override
  Future<String> redeem(String code) async => _text(
    await _client.rpc(
      EditionRpc.redeem,
      params: {'p_code': normalizeEditionCode(code)},
    ),
  );
}

/// As duas funções devolvem sempre um texto. Sem ele, não correu bem.
String _text(Object? reply) => reply is String && reply.trim().isNotEmpty
    ? reply.trim()
    : throw const FormatException('Resposta vazia');

/// Uma linha de `edition_spaces` com a edição lá dentro.
SpaceEdition? editionFromRow(Map<String, dynamic>? row) {
  final edition = row?['special_editions'];
  if (edition is! Map) return null;
  return SpaceEdition(
    name: edition['name'] as String?,
    codePrefix: edition['invite_prefix'] as String? ?? 'AVA',
  );
}
