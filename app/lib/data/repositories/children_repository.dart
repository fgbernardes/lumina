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
        .order('created_at', referencedTable: 'child_tasks', ascending: true);
    return [for (final row in rows) childFromRow(row)];
  }

  @override
  Future<void> add(String spaceId, String name) => _client
      .from('child_profiles')
      .insert({'space_id': spaceId, 'name': name.trim()});

  @override
  Future<void> rename(String id, String name) =>
      _update('child_profiles', id, {'name': name.trim()});

  @override
  Future<void> saveRecipe(String id, PersonAvatarRecipe recipe) =>
      _update('child_profiles', id, {'recipe': recipe.toJson()});

  @override
  Future<void> remove(String id) => _delete('child_profiles', id);

  @override
  Future<void> addTask(String childId, String title) => _client
      .from('child_tasks')
      .insert({'child_id': childId, 'title': title.trim()});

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

ChildProfile childFromRow(Map<String, dynamic> row) => ChildProfile(
  id: row['id'] as String,
  name: row['name'] as String,
  recipe: recipeOrNull<PersonAvatarRecipe>(row['recipe']),
  tasks: [
    for (final task in (row['child_tasks'] as List<dynamic>? ?? const []))
      ChildTask(
        id: (task as Map)['id'] as String,
        title: task['title'] as String,
        status:
            ChildTaskStatus.values.asNameMap()[task['status']] ??
            ChildTaskStatus.todo,
      ),
  ],
);
