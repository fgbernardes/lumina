import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../domain/models/avatar_recipe.dart';
import '../../domain/models/avatar_validation.dart';
import '../../domain/models/saved_avatar.dart';

/// Avatares guardados (tabela `avatars`, 0041). A RLS deixa ver os meus e os de
/// quem partilha um espaço comigo, e mudar só os meus.
abstract class AvatarsRepository {
  Future<List<SavedAvatar>> listVisible();

  /// Guarda o meu avatar. Cada pessoa só tem um.
  Future<void> savePerson(PersonAvatarRecipe recipe);

  /// Junta um animal e devolve o seu id.
  Future<String> addAnimal(String name, AnimalAvatarRecipe recipe);
  Future<void> saveAnimal(String id, AnimalAvatarRecipe recipe);
  Future<void> renameAnimal(String id, String name);
  Future<void> deleteAnimal(String id);
}

class SupabaseAvatarsRepository implements AvatarsRepository {
  SupabaseAvatarsRepository(this._client);
  final SupabaseClient _client;

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Sem sessão');
    return id;
  }

  @override
  Future<List<SavedAvatar>> listVisible() async {
    final rows = await _client
        .from('avatars')
        .select('id, owner_id, name, recipe')
        .order('created_at')
        .order('id');
    return [for (final row in rows) avatarFromRow(row)];
  }

  @override
  Future<void> savePerson(PersonAvatarRecipe recipe) async {
    final rows = await _client
        .from('avatars')
        .update({'recipe': recipe.toJson()})
        .eq('owner_id', _uid)
        .eq('kind', AvatarKind.pessoa.wire)
        .select('id');
    if (rows.isNotEmpty) return;
    await _client.from('avatars').insert({
      'kind': AvatarKind.pessoa.wire,
      'recipe': recipe.toJson(),
    });
  }

  @override
  Future<String> addAnimal(String name, AnimalAvatarRecipe recipe) async {
    final row = await _client
        .from('avatars')
        .insert({
          'kind': AvatarKind.animal.wire,
          'name': name.trim(),
          'recipe': recipe.toJson(),
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  @override
  Future<void> saveAnimal(String id, AnimalAvatarRecipe recipe) =>
      _updateAnimal(id, {'recipe': recipe.toJson()});

  @override
  Future<void> renameAnimal(String id, String name) =>
      _updateAnimal(id, {'name': name.trim()});

  Future<void> _updateAnimal(String id, Map<String, Object?> values) async {
    final rows = await _client
        .from('avatars')
        .update(values)
        .eq('id', id)
        .select('id');
    ensureRowUpdated(rows);
  }

  @override
  Future<void> deleteAnimal(String id) async {
    final rows = await _client
        .from('avatars')
        .delete()
        .eq('id', id)
        .select('id');
    ensureRowUpdated(rows);
  }
}

/// Uma linha de `avatars`. Uma receita de uma versão mais recente da app abre
/// com o que esta conhece.
SavedAvatar avatarFromRow(Map<String, dynamic> row) => SavedAvatar(
  id: row['id'] as String,
  ownerId: row['owner_id'] as String,
  name: row['name'] as String?,
  recipe: decodeAvatarRecipe(Map<String, Object?>.from(row['recipe'] as Map))
      .recipe,
);
