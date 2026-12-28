import 'avatar_recipe.dart';

/// Quantos animais cada pessoa pode ter (migração 0041).
const kMaxAnimalAvatars = 10;

/// Comprimento máximo do nome de um animal (migração 0041).
const kMaxAnimalNameLength = 40;

/// Um avatar guardado: o de uma pessoa ou o de um dos seus animais.
class SavedAvatar {
  const SavedAvatar({
    required this.id,
    required this.ownerId,
    required this.recipe,
    this.name,
  });

  final String id;
  final String ownerId;
  final AvatarRecipe recipe;

  /// Só os animais têm nome aqui. O da pessoa é o da conta.
  final String? name;

  bool get isPerson => recipe is PersonAvatarRecipe;
}
