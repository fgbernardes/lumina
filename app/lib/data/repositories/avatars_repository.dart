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
    final allRows = <Map<String, dynamic>>[];
    final seenIds = <String>{};
    String? lastId;

    while (true) {
      var query = _client
          .from('avatars')
          .select('id, owner_id, name, recipe, created_at');
      if (lastId != null) {
        query = query.gt('id', lastId);
      }
      final page = await query.order('id', ascending: true).limit(200);
      if (page.isEmpty) break;

      for (final row in page) {
        final id = row['id'];
        if (id is! String || seenIds.contains(id)) {
          throw FormatException('Os dados do avatar são inválidos.');
        }
        seenIds.add(id);
        allRows.add(Map<String, dynamic>.from(row));
        lastId = id;
      }
    }

    final withDates = <({SavedAvatar avatar, DateTime createdAt})>[];
    for (final row in allRows) {
      final createdAtRaw = row['created_at'];
      if (createdAtRaw is! String) {
        throw FormatException('Os dados do avatar são inválidos.');
      }
      final DateTime createdAt;
      try {
        createdAt = DateTime.parse(createdAtRaw);
      } on FormatException {
        throw FormatException('Os dados do avatar são inválidos.');
      }

      try {
        final avatar = avatarFromRow(row);
        withDates.add((avatar: avatar, createdAt: createdAt));
      } on FormatException {
        // linha ilegível: salta só esta
      }
    }

    withDates.sort((a, b) {
      final cmp = a.createdAt.compareTo(b.createdAt);
      if (cmp != 0) return cmp;
      return a.avatar.id.compareTo(b.avatar.id);
    });
    return withDates.map((e) => e.avatar).toList();
  }

  @override
  Future<void> savePerson(PersonAvatarRecipe recipe) async {
    final initialUid = _uid;
    final recipeJson = recipe.toJson();

    final rows = await _client
        .from('avatars')
        .update({'recipe': recipeJson})
        .eq('owner_id', initialUid)
        .eq('kind', AvatarKind.pessoa.wire)
        .select('id');
    if (rows.isNotEmpty) return;

    if (_client.auth.currentUser?.id != initialUid) {
      throw StateError('A sessão mudou');
    }

    try {
      await _client.from('avatars').insert({
        'kind': AvatarKind.pessoa.wire,
        'recipe': recipeJson,
      });
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;

      if (_client.auth.currentUser?.id != initialUid) {
        throw StateError('A sessão mudou');
      }

      final recovery = await _client
          .from('avatars')
          .update({'recipe': recipeJson})
          .eq('owner_id', initialUid)
          .eq('kind', AvatarKind.pessoa.wire)
          .select('id');
      if (recovery.isEmpty) rethrow;
    }
  }

  @override
  Future<String> addAnimal(String name, AnimalAvatarRecipe recipe) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.runes.length > kMaxAnimalNameLength) {
      return Future.error(ArgumentError('O nome do animal é inválido.'));
    }
    final row = await _client
        .from('avatars')
        .insert({
          'kind': AvatarKind.animal.wire,
          'name': trimmed,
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
  Future<void> renameAnimal(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.runes.length > kMaxAnimalNameLength) {
      throw ArgumentError('O nome do animal é inválido.');
    }
    await _updateAnimal(id, {'name': trimmed});
  }

  Future<void> _updateAnimal(String id, Map<String, Object?> values) async {
    final uid = _uid;
    final rows = await _client
        .from('avatars')
        .update(values)
        .eq('id', id)
        .eq('owner_id', uid)
        .eq('kind', AvatarKind.animal.wire)
        .select('id');
    ensureRowUpdated(rows);
  }

  @override
  Future<void> deleteAnimal(String id) async {
    final uid = _uid;
    final rows = await _client
        .from('avatars')
        .delete()
        .eq('id', id)
        .eq('owner_id', uid)
        .eq('kind', AvatarKind.animal.wire)
        .select('id');
    ensureRowUpdated(rows);
  }
}

/// Uma linha de `avatars`. Uma receita de uma versão mais recente da app abre
/// com o que esta conhece.
SavedAvatar avatarFromRow(Map<String, dynamic> row) {
  final id = row['id'];
  final ownerId = row['owner_id'];
  final name = row['name'];
  final recipeRaw = row['recipe'];

  if (id is! String ||
      ownerId is! String ||
      (name != null && name is! String) ||
      recipeRaw is! Map) {
    throw FormatException('Os dados do avatar são inválidos.');
  }

  final recipeMap = <String, Object?>{};
  for (final entry in recipeRaw.entries) {
    if (entry.key is! String) {
      throw FormatException('Os dados do avatar são inválidos.');
    }
    recipeMap[entry.key as String] = entry.value;
  }

  final type = recipeMap['type'];
  if (type != 'pessoa' && type != 'animal') {
    throw FormatException('Os dados do avatar são inválidos.');
  }

  return SavedAvatar(
    id: id,
    ownerId: ownerId,
    name: name as String?,
    recipe: decodeAvatarRecipe(recipeMap).recipe,
  );
}
