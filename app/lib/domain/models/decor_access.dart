import 'zone_decoration.dart';

/// O que o servidor diz das peças: quais são premium, que recompensas o espaço
/// já ganhou e o que a pessoa pode usar.
class DecorAccess {
  const DecorAccess({
    this.premium = const {},
    this.unlocked = const {},
    this.editionAccess = false,
    this.personUnlocked = const {},
  });

  /// Sem resposta do servidor não há símbolos nem recompensas.
  static const none = DecorAccess();

  /// Chaves dos artigos premium: objetos, chãos e paredes. Continuam aqui mesmo
  /// quando uma Edição Especial os oferece (ADR-066).
  final Set<String> premium;

  /// Peças que o espaço ganhou ou desbloqueou.
  final Set<String> unlocked;

  /// A pessoa aceitou um convite de uma Edição Especial ativa: usa todos os
  /// artigos premium, em qualquer espaço.
  final bool editionAccess;

  /// Peças do avatar que a pessoa desbloqueou. As da casa são do espaço.
  final Set<String> personUnlocked;

  /// Se a pessoa pode pôr esta peça da casa. É a conta do servidor, que recusa
  /// na mesma quem não puder.
  bool canUse(String key) =>
      !premium.contains(key) || editionAccess || unlocked.contains(key);

  /// O mesmo para uma peça premium do avatar.
  bool canWear(String key) => editionAccess || personUnlocked.contains(key);

  /// Uma recompensa só aparece no catálogo depois de ganha, também numa Edição
  /// Especial: ganha-se, não se oferece.
  bool offers(DecorItem item) => !item.isReward || unlocked.contains(item.key);
}
