import 'zone_decoration.dart' show searchable;

/// A Edição Especial de um espaço (ADR-066).
class SpaceEdition {
  const SpaceEdition({this.name, this.codePrefix = 'AVA'});

  /// Nulo se o servidor não o disser: a app usa então o nome da Lumina AVA.
  final String? name;

  /// O começo dos códigos desta edição.
  final String codePrefix;
}

/// Máximo de caracteres do nome do convidado (alinhado com o servidor).
const int maxEditionInviteNameLength = 60;

/// Máximo de caracteres do email do convidado (alinhado com o servidor).
const int maxEditionInviteEmailLength = 254;

/// Comprimento em caracteres, sem os espaços das pontas.
int editionInviteNameRuneLength(String raw) => raw.trim().runes.length;

/// Verdadeiro se o nome, depois de trim, tem entre 1 e 60 caracteres.
bool isEditionInviteNameLengthValid(String raw) {
  final len = editionInviteNameRuneLength(raw);
  return len >= 1 && len <= maxEditionInviteNameLength;
}

/// Verdadeiro se o email, depois de trim, tem no máximo 254 caracteres
/// e passa no formato básico.
bool isEditionInviteEmailValid(String raw) {
  final trimmed = raw.trim();
  if (trimmed.runes.length > maxEditionInviteEmailLength) return false;
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed);
}

/// Remove marcas combinantes (U+0300 a U+036F) depois da normalização básica.
String _stripCombiningMarks(String text) =>
    text.replaceAll(RegExp(r'[\u0300-\u036F]'), '');

/// Como vai ficar o código, ou nulo se o nome ainda não tem nenhuma letra.
/// Segue as contas do servidor: só o primeiro nome, em minúsculas simples e com
/// 20 letras no máximo. Termina em reticências porque o número final é do servidor.
String? previewEditionCode(SpaceEdition edition, String name) {
  if (!RegExp(r'\p{L}', unicode: true).hasMatch(name)) return null;
  final normalized = _stripCombiningMarks(searchable(name.trim()));
  final first = normalized
      .split(RegExp(r'\s+'))
      .first
      .replaceAll(RegExp('[^a-z]'), '');
  final plain = first.isEmpty
      ? 'convite'
      : first.substring(0, first.length > 20 ? 20 : first.length);
  return '${edition.codePrefix}$plain…';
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
