import 'zone_decoration.dart' show searchable;

/// A Edição Especial de um espaço (ADR-066).
class SpaceEdition {
  const SpaceEdition({this.name, this.codePrefix = 'AVA'});

  /// Nulo se o servidor não o disser: a app usa então o nome da Lumina AVA.
  final String? name;

  /// O começo dos códigos desta edição.
  final String codePrefix;
}

/// Como vai ficar o código, ou nulo se o nome ainda não tem nenhuma letra. Segue
/// as contas do servidor (0053): só o primeiro nome, em minúsculas simples e com
/// 20 letras no máximo. O número final é do servidor, para não haver dois iguais.
String? previewEditionCode(SpaceEdition edition, String name) {
  if (!RegExp(r'\p{L}', unicode: true).hasMatch(name)) return null;
  final first = searchable(name.trim())
      .split(RegExp(r'\s+'))
      .first
      .replaceAll(RegExp('[^a-z]'), '');
  final plain = first.isEmpty
      ? 'convite'
      : first.substring(0, first.length > 20 ? 20 : first.length);
  return '${edition.codePrefix}${plain}1';
}

/// O código tal como se envia: sem espaços e em maiúsculas, para se poder
/// escrever de qualquer maneira.
String normalizeEditionCode(String raw) =>
    raw.replaceAll(RegExp(r'\s'), '').toUpperCase();

/// Só apanha enganos a escrever. Quem decide é o servidor.
bool isEditionCodeValid(String raw) => RegExp(
  r'^[\p{L}\p{N}_-]{4,64}$',
  unicode: true,
).hasMatch(normalizeEditionCode(raw));
