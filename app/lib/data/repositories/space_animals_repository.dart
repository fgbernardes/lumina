import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../domain/models/avatar_recipe.dart';
import '../../domain/models/avatar_validation.dart';
import '../../domain/models/space_animal.dart';

/// Animais do espaço (0048). A base de dados só deixa os admins criar, mudar e
/// retirar; tudo o resto é de todos.
abstract class SpaceAnimalsRepository {
  Future<List<SpaceAnimal>> listForSpace(String spaceId);
  Future<void> add(
    String spaceId, {
    required String name,
    required String species,
    String? zoneId,
  });
  Future<void> rename(String id, String name);
  Future<void> saveRecipe(String id, AnimalAvatarRecipe recipe);
  Future<void> remove(String id);

  Future<void> interact(String id, AnimalAction action);

  /// Nulo tira-o da divisão.
  Future<void> move(String id, String? zoneId);
}

class SupabaseSpaceAnimalsRepository implements SpaceAnimalsRepository {
  SupabaseSpaceAnimalsRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<SpaceAnimal>> listForSpace(String spaceId) async {
    final rows = await _client
        .from('space_animals')
        .select(
          'id, species, name, zone_id, recipe, petted_at, played_at, fed_at',
        )
        .eq('space_id', spaceId)
        .order('created_at')
        .order('id');
    return [for (final row in rows) animalFromRow(row)];
  }

  @override
  Future<void> add(
    String spaceId, {
    required String name,
    required String species,
    String? zoneId,
  }) => _client.from('space_animals').insert({
    'space_id': spaceId,
    'species': species,
    'name': name.trim(),
    'zone_id': zoneId,
  });

  @override
  Future<void> rename(String id, String name) =>
      _update(id, {'name': name.trim()});

  @override
  Future<void> saveRecipe(String id, AnimalAvatarRecipe recipe) =>
      _update(id, {'recipe': recipe.toJson()});

  Future<void> _update(String id, Map<String, Object?> values) async =>
      ensureRowUpdated(
        await _client
            .from('space_animals')
            .update(values)
            .eq('id', id)
            .select('id'),
      );

  @override
  Future<void> remove(String id) async => ensureRowUpdated(
    await _client.from('space_animals').delete().eq('id', id).select('id'),
  );

  @override
  Future<void> interact(String id, AnimalAction action) => _client.rpc(
    'interact_with_animal',
    params: {'p_animal': id, 'p_action': action.name},
  );

  @override
  Future<void> move(String id, String? zoneId) =>
      _client.rpc('move_animal', params: {'p_animal': id, 'p_zone': zoneId});
}

SpaceAnimal animalFromRow(Map<String, dynamic> row) {
  DateTime? at(String column) =>
      DateTime.tryParse(row[column] as String? ?? '');
  return SpaceAnimal(
    id: row['id'] as String,
    species: row['species'] as String,
    name: row['name'] as String,
    zoneId: row['zone_id'] as String?,
    recipe: recipeOrNull<AnimalAvatarRecipe>(row['recipe']),
    attention: {
      AnimalAction.pet: ?at('petted_at'),
      AnimalAction.play: ?at('played_at'),
      AnimalAction.feed: ?at('fed_at'),
    },
  );
}

/// A receita guardada, ou nulo se não há nenhuma deste género.
T? recipeOrNull<T extends AvatarRecipe>(Object? json) {
  if (json is! Map) return null;
  final recipe = decodeAvatarRecipe(Map<String, Object?>.from(json)).recipe;
  return recipe is T ? recipe : null;
}
