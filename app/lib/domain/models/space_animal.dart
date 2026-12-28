import 'avatar_defaults.dart';
import 'avatar_recipe.dart';

/// Limites da migração 0048.
const kMaxSpaceAnimals = 10;

/// O que qualquer membro pode fazer com um animal. O nome é o da base de dados.
enum AnimalAction { pet, play, feed }

/// Durante quanto tempo se nota a última atenção. Depois, o animal dorme: nunca
/// adoece, foge nem fica triste.
const animalAttentionLasts = Duration(hours: 6);

/// Um cão ou um gato do espaço.
class SpaceAnimal {
  const SpaceAnimal({
    required this.id,
    required this.species,
    required this.name,
    this.zoneId,
    this.recipe,
    this.attention = const {},
  });

  final String id;

  /// `cao` ou `gato`. Não muda.
  final String species;
  final String name;

  /// Nulo se não está em nenhuma divisão.
  final String? zoneId;

  /// Nula enquanto ninguém o desenhar.
  final AnimalAvatarRecipe? recipe;

  /// Quando recebeu cada atenção pela última vez. Nunca se sabe de quem.
  final Map<AnimalAction, DateTime> attention;

  AnimalAvatarRecipe get look =>
      recipe ?? defaultAnimalAvatar(id, species: species);

  /// A última atenção, ou nulo se está a dormir a sesta.
  AnimalAction? moodAt(DateTime now) {
    AnimalAction? last;
    for (final MapEntry(:key, :value) in attention.entries) {
      if (now.difference(value) >= animalAttentionLasts) continue;
      if (last == null || value.isAfter(attention[last]!)) last = key;
    }
    return last;
  }
}
