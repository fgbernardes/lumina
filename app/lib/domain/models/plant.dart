/// Tamanho de uma planta (ADR-063). O nome é a chave guardada (0040).
enum PlantSize {
  /// Pequena: ainda jovem.
  small,
  medium,
  large;

  static PlantSize fromKey(String? key) =>
      values.where((s) => s.name == key).firstOrNull ?? small;
}

/// O que se faz a uma planta. O nome é a chave guardada.
enum PlantAction { water, prune }

/// Tempo sem água ao fim do qual uma planta murcha, igual ao da 0040.
const plantThirst = Duration(days: 7);

/// Como está uma planta: o tamanho, e se está murcha ou verde e esplendorosa.
class PlantState {
  const PlantState({required this.size, this.wilted = false});

  /// Como está em [now] uma planta regada pela última vez em [wateredAt].
  PlantState.at(DateTime now, {required this.size, required DateTime wateredAt})
    : wilted = now.difference(wateredAt) >= plantThirst;

  /// Acabada de colocar: jovem e regada.
  static const fresh = PlantState(size: PlantSize.small);

  /// No seu melhor, para o catálogo.
  static const best = PlantState(size: PlantSize.large);

  final PlantSize size;
  final bool wilted;

  /// Uma planta jovem não tem o que podar.
  bool get canPrune => size != PlantSize.small;

  @override
  bool operator ==(Object other) =>
      other is PlantState && other.size == size && other.wilted == wilted;

  @override
  int get hashCode => Object.hash(size, wilted);
}
