/// Um item de personalização: um móvel, um chão, uma cor ou uma peça de avatar.
///
/// Está preparado para um dia haver itens com um preço simbólico ou que se
/// desbloqueiam (ADR-065). Na 1.0 não há pagamentos: nenhum item tem preço nem
/// condição, e por isso estão todos disponíveis.
abstract interface class CustomizationItem {
  /// Preço em cêntimos. Nulo é grátis.
  int? get priceCents;

  /// O que é preciso para o desbloquear. Nulo é nada.
  String? get unlockKey;
}

extension CustomizationAccess on CustomizationItem {
  bool get isAvailable => priceCents == null && unlockKey == null;
}
