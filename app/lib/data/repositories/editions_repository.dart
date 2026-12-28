import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/space_edition.dart';

/// Edições Especiais e os seus convites (ADR-066).
///
/// A base de dados disto ainda não existe em `main`: as migrações `0050` em
/// diante estão a ser feitas à parte. Os nomes abaixo são o que a app espera e
/// vivem só neste ficheiro. Se lá ficarem outros, muda-se aqui. Até existirem,
/// o servidor responde que não conhece a função e os ecrãs dizem que ainda não
/// está disponível (`isFeatureMissing`).
class EditionRpc {
  const EditionRpc._();

  /// `(p_space uuid)`: `{name, code_prefix}`, ou nada se não é de uma edição.
  static const forSpace = 'space_edition';

  /// `(p_space uuid, p_name text, p_email text)`: o código, só para admins de
  /// um espaço da edição.
  static const invite = 'create_edition_invite';

  /// `(p_code text)`: o id do espaço a que a pessoa passa a ter acesso, ou nada.
  static const redeem = 'redeem_edition_code';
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

  /// Devolve o espaço onde se entrou, se o código der para um.
  Future<String?> redeem(String code);
}

class SupabaseEditionsRepository implements EditionsRepository {
  SupabaseEditionsRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<SpaceEdition?> forSpace(String spaceId) async => editionFromReply(
    await _client.rpc(EditionRpc.forSpace, params: {'p_space': spaceId}),
  );

  @override
  Future<String> invite(
    String spaceId, {
    required String name,
    required String email,
  }) async {
    final reply = await _client.rpc(
      EditionRpc.invite,
      params: {
        'p_space': spaceId,
        'p_name': name.trim(),
        'p_email': email.trim().toLowerCase(),
      },
    );
    final code = textFromReply(reply, 'code');
    if (code == null) throw const FormatException('Resposta sem código');
    return code;
  }

  @override
  Future<String?> redeem(String code) async => textFromReply(
    await _client.rpc(
      EditionRpc.redeem,
      params: {'p_code': normalizeEditionCode(code)},
    ),
    'space_id',
  );
}

/// Uma função pode devolver uma linha, uma lista de linhas ou só o valor.
Object? _single(Object? reply) =>
    reply is List ? (reply.isEmpty ? null : reply.first) : reply;

String? textFromReply(Object? reply, String field) {
  final one = _single(reply);
  final value = one is Map ? one[field] : one;
  return value is String && value.trim().isNotEmpty ? value.trim() : null;
}

SpaceEdition? editionFromReply(Object? reply) {
  final one = _single(reply);
  // Uma linha só de nulos é como o servidor diz que não há nenhuma.
  if (one is! Map || one.values.every((value) => value == null)) return null;
  final prefix = one['code_prefix'];
  return SpaceEdition(
    name: textFromReply(one, 'name'),
    codePrefix: prefix is String && prefix.isNotEmpty ? prefix : 'AVA',
  );
}
