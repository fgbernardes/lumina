/// Porque é que a Luma sugere um artigo (0052).
enum SuggestionKind {
  /// Uma tarefa que se aproxima costuma usá-lo.
  task,

  /// Está na altura em que o costumam comprar.
  usual,

  /// Foi comprado há pouco e não tem despesa.
  expense,
}

class ShoppingSuggestion {
  const ShoppingSuggestion({
    required this.kind,
    required this.name,
    required this.quantity,
    required this.everyDays,
    required this.lastBoughtOn,
    this.unit,
    this.shoppingItemId,
  });

  final SuggestionKind kind;
  final String name;
  final num quantity;
  final String? unit;
  final int everyDays;
  final DateTime lastBoughtOn;

  /// Só numa sugestão de despesa: a compra que a originou.
  final String? shoppingItemId;
}
