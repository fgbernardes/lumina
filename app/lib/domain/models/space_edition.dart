import 'zone_decoration.dart' show searchable;

/// A Edição Especial de um espaço (ADR-066).
class SpaceEdition {
  const SpaceEdition({this.name, this.codePrefix = 'AVA'});

  /// Nulo se o servidor não o disser: a app usa então o nome da Lumina AVA.
  final String? name;

  /// O começo dos códigos desta edição.
  final String codePrefix;
}

/// Como vai ficar o código `AVA[nome][número]`, ou nulo se o nome ainda não tem
/// nenhuma letra. O número final é do servidor, para não haver dois iguais.
String? previewEditionCode(SpaceEdition edition, String name) {
  final plain = searchable(name)
      .replaceAll(RegExp('[^a-z0-9]'), '')
      .toUpperCase();
  return plain.isEmpty ? null : '${edition.codePrefix}${plain}1';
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
