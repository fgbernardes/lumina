import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../domain/models/avatar_recipe.dart';
import '../../domain/models/child_profile.dart';
import 'space_animals_repository.dart' show recipeOrNull;

/// Perfis de crianças sem conta (0049). A base de dados só os mostra aos admins
/// do espaço.
abstract class ChildrenRepository {
  Future<List<ChildProfile>> listForSpace(String spaceId);
  Future<void> add(String spaceId, String name);
  Future<void> rename(String id, String name);
  Future<void> saveRecipe(String id, PersonAvatarRecipe recipe);

  /// Apaga também as tarefas.
  Future<void> remove(String id);

  Future<void> addTask(String childId, String title);
  Future<void> setTaskStatus(String taskId, ChildTaskStatus status);
  Future<void> removeTask(String taskId);
}

class SupabaseChildrenRepository implements ChildrenRepository {
  SupabaseChildrenRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<ChildProfile>> listForSpace(String spaceId) async {
    final rows = await _client
        .from('child_profiles')
        .select('id, name, recipe, child_tasks(id, title, status, created_at)')
        .eq('space_id', spaceId)
        .order('created_at')
        .order('id')
        .order('created_at', referencedTable: 'child_tasks', ascending: true)
        .order('id', referencedTable: 'child_tasks', ascending: true);
    return [for (final row in rows) childFromRow(row)];
  }

  @override
  Future<void> add(String spaceId, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.runes.length > kMaxProfileNameLength) {
      throw ArgumentError('O nome da criança não é válido.');
    }
    await _client.from('child_profiles').insert({
      'space_id': spaceId,
      'name': trimmed,
    });
  }

  @override
  Future<void> rename(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.runes.length > kMaxProfileNameLength) {
      throw ArgumentError('O nome da criança não é válido.');
    }
    await _update('child_profiles', id, {'name': trimmed});
  }

  @override
  Future<void> saveRecipe(String id, PersonAvatarRecipe recipe) =>
      _update('child_profiles', id, {'recipe': recipe.toJson()});

  @override
  Future<void> remove(String id) => _delete('child_profiles', id);

  @override
  Future<void> addTask(String childId, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty || trimmed.runes.length > kMaxChildTaskLength) {
      throw ArgumentError('O título da tarefa não é válido.');
    }
    await _client.from('child_tasks').insert({
      'child_id': childId,
      'title': trimmed,
    });
  }

  @override
  Future<void> setTaskStatus(String taskId, ChildTaskStatus status) =>
      _update('child_tasks', taskId, {'status': status.name});

  @override
  Future<void> removeTask(String taskId) => _delete('child_tasks', taskId);

  Future<void> _update(
    String table,
    String id,
    Map<String, Object?> values,
  ) async => ensureRowUpdated(
    await _client.from(table).update(values).eq('id', id).select('id'),
  );

  Future<void> _delete(String table, String id) async => ensureRowUpdated(
    await _client.from(table).delete().eq('id', id).select('id'),
  );
}

ChildProfile childFromRow(Map<String, dynamic> row) {
  PersonAvatarRecipe? recipe;
  final raw = row['recipe'];
  if (raw is Map &&
      raw.keys.every((key) => key is String) &&
      raw['type'] == 'pessoa') {
    recipe = recipeOrNull<PersonAvatarRecipe>(raw);
  }

  final rawTasks = row['child_tasks'];
  if (rawTasks != null && rawTasks is! List) {
    throw const FormatException('Os dados da criança são inválidos.');
  }
  final tasks = <ChildTask>[];
  if (rawTasks is List) {
    for (final item in rawTasks) {
      if (item is! Map ||
          !item.keys.every((key) => key is String) ||
          item['id'] is! String ||
          item['title'] is! String) {
        throw const FormatException('Os dados da criança são inválidos.');
      }
      final status =
          ChildTaskStatus.values.asNameMap()[item['status']] ??
          ChildTaskStatus.todo;
      tasks.add(
        ChildTask(
          id: item['id'] as String,
          title: item['title'] as String,
          status: status,
        ),
      );
    }
  }

  return ChildProfile(
    id: row['id'] as String,
    name: row['name'] as String,
    recipe: recipe,
    tasks: tasks,
  );
}
