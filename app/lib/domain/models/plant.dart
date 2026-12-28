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

/// Dias sem água a partir dos quais a app avisa, antes de a planta murchar. É
/// só um aviso: a base de dados não o conhece.
const plantThirstNotice = Duration(days: 5);

/// Os três estados de uma planta, sempre com o mesmo nome em toda a app.
enum PlantMood { green, thirsty, wilted }

/// Como está uma planta: o tamanho, e se está verde, com sede ou murcha.
class PlantState {
  const PlantState({
    required this.size,
    this.wilted = false,
    this.thirsty = false,
    this.wateredAt,
  });

  /// Como está em [now] uma planta regada pela última vez em [wateredAt].
  PlantState.at(
    DateTime now, {
    required this.size,
    required DateTime this.wateredAt,
  }) : wilted = now.difference(wateredAt) >= plantThirst,
       thirsty = now.difference(wateredAt) >= plantThirstNotice;

  /// Acabada de colocar: jovem e regada.
  static const fresh = PlantState(size: PlantSize.small);

  /// No seu melhor, para o catálogo.
  static const best = PlantState(size: PlantSize.large);

  final PlantSize size;
  final bool wilted;

  /// Está quase a murchar. Desenha-se verde na mesma.
  final bool thirsty;

  /// A última rega, quando se conhece.
  final DateTime? wateredAt;

  PlantMood get mood => wilted
      ? PlantMood.wilted
      : thirsty
      ? PlantMood.thirsty
      : PlantMood.green;

  /// Uma planta jovem não tem o que podar.
  bool get canPrune => size != PlantSize.small;

  @override
  bool operator ==(Object other) =>
      other is PlantState &&
      other.size == size &&
      other.mood == mood &&
      other.wateredAt == wateredAt;

  @override
  int get hashCode => Object.hash(size, mood, wateredAt);
}
