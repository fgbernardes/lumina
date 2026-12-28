import 'zone_decoration.dart';

/// O que o catálogo do servidor diz de cada peça: quais são premium e que
/// recompensas o espaço já ganhou.
class DecorAccess {
  const DecorAccess({this.premium = const {}, this.unlocked = const {}});

  /// Sem resposta do servidor não há símbolos nem recompensas.
  static const none = DecorAccess();

  /// Chaves dos artigos premium: objetos, chãos e paredes. Continuam aqui mesmo
  /// quando uma Edição Especial os oferece (ADR-066).
  final Set<String> premium;

  /// Peças que o espaço ganhou.
  final Set<String> unlocked;

  /// Uma recompensa só aparece no catálogo depois de ganha.
  bool offers(DecorItem item) => !item.isReward || unlocked.contains(item.key);
}
