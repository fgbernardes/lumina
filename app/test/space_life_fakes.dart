/// Repositórios de faz de conta dos objetivos, animais, crianças e edições. À
/// partida, o espaço está vazio e não é de nenhuma edição.
library;

import 'dart:async';

import 'package:lumina/core/errors/friendly_error.dart';
import 'package:lumina/data/repositories/children_repository.dart';
import 'package:lumina/data/repositories/decor_access_repository.dart';
import 'package:lumina/data/repositories/editions_repository.dart';
import 'package:lumina/data/repositories/goals_repository.dart';
import 'package:lumina/data/repositories/space_animals_repository.dart';
import 'package:lumina/domain/models/avatar_recipe.dart';
import 'package:lumina/domain/models/child_profile.dart';
import 'package:lumina/domain/models/decor_access.dart';
import 'package:lumina/domain/models/space_animal.dart';
import 'package:lumina/domain/models/space_edition.dart';
import 'package:lumina/domain/models/space_goal.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// O que o PostgREST responde quando a função ainda não existe.
const missingFunction = PostgrestException(
  message: 'Could not find the function in the schema cache',
  code: 'PGRST202',
);

/// O mesmo para uma tabela.
const missingTable = PostgrestException(
  message: 'Could not find the table in the schema cache',
  code: 'PGRST205',
);

/// Os quatro objetivos da migração 0047, por escolher.
const freshGoals = [
  SpaceGoal(key: 'light_week', target: 10, rewardKey: 'plant_daisy'),
  SpaceGoal(key: 'happy_garden', target: 2, rewardKey: 'watering_can'),
  SpaceGoal(key: 'tidy_garage', target: 5, rewardKey: 'tool_board'),
  SpaceGoal(key: 'full_pantry', target: 15, rewardKey: 'fruit_basket'),
];

/// Leituras e escritas que se podem fazer falhar ou esperar.
mixin Fails {
  Object? listError;
  Object? writeError;
  Completer<void>? gate;

  Future<void> reading() async {
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
  }

  void writing() {
    if (writeError != null) throw writeError!;
  }
}

class FakeGoals with Fails implements GoalsRepository {
  FakeGoals({this.enabled = true, List<SpaceGoal>? goals})
    : goals = [...goals ?? freshGoals];

  bool enabled;
  final List<SpaceGoal> goals;

  void _set(String key, {required bool paused}) {
    writing();
    final i = goals.indexWhere((g) => g.key == key);
    final old = goals[i];
    goals[i] = SpaceGoal(
      key: key,
      target: old.target,
      rewardKey: old.rewardKey,
      progress: old.progress,
      started: true,
      paused: paused,
    );
  }

  @override
  Future<SpaceGoals> forSpace(String spaceId) async {
    await reading();
    return SpaceGoals(enabled: enabled, goals: [...goals]);
  }

  @override
  Future<void> choose(String spaceId, String goalKey) async =>
      _set(goalKey, paused: false);

  @override
  Future<void> pause(String spaceId, String goalKey) async =>
      _set(goalKey, paused: true);
}

class FakeSpaceAnimals with Fails implements SpaceAnimalsRepository {
  FakeSpaceAnimals([List<SpaceAnimal>? animals, DateTime Function()? now])
    : animals = [...?animals],
      now = now ?? DateTime.now;

  final List<SpaceAnimal> animals;
  final DateTime Function() now;
  int _ids = 0;

  void _change(
    String id, {
    String? name,
    AnimalAvatarRecipe? recipe,
    ({String? id})? zone,
    AnimalAction? action,
  }) {
    writing();
    final i = animals.indexWhere((a) => a.id == id);
    if (i < 0) throw const NoRowUpdatedException();
    final old = animals[i];
    animals[i] = SpaceAnimal(
      id: id,
      species: old.species,
      name: name ?? old.name,
      zoneId: zone == null ? old.zoneId : zone.id,
      recipe: recipe ?? old.recipe,
      attention: {...old.attention, ?action: now()},
    );
  }

  @override
  Future<List<SpaceAnimal>> listForSpace(String spaceId) async {
    await reading();
    return [...animals];
  }

  @override
  Future<void> add(
    String spaceId, {
    required String name,
    required String species,
    String? zoneId,
  }) async {
    writing();
    animals.add(
      SpaceAnimal(
        id: 'novo-${++_ids}',
        species: species,
        name: name,
        zoneId: zoneId,
      ),
    );
  }

  @override
  Future<void> rename(String id, String name) async => _change(id, name: name);

  @override
  Future<void> saveRecipe(String id, AnimalAvatarRecipe recipe) async =>
      _change(id, recipe: recipe);

  @override
  Future<void> remove(String id) async {
    _change(id);
    animals.removeWhere((a) => a.id == id);
  }

  @override
  Future<void> interact(String id, AnimalAction action) async =>
      _change(id, action: action);

  @override
  Future<void> move(String id, String? zoneId) async =>
      _change(id, zone: (id: zoneId));
}

class FakeChildren with Fails implements ChildrenRepository {
  FakeChildren([List<ChildProfile>? children]) : children = [...?children];

  final List<ChildProfile> children;
  int reads = 0;
  int _ids = 0;

  void _change(
    String id, {
    String? name,
    PersonAvatarRecipe? recipe,
    List<ChildTask>? tasks,
  }) {
    writing();
    final i = children.indexWhere((c) => c.id == id);
    if (i < 0) throw const NoRowUpdatedException();
    final old = children[i];
    children[i] = ChildProfile(
      id: id,
      name: name ?? old.name,
      recipe: recipe ?? old.recipe,
      tasks: tasks ?? old.tasks,
    );
  }

  @override
  Future<List<ChildProfile>> listForSpace(String spaceId) async {
    reads++;
    await reading();
    return [...children];
  }

  @override
  Future<void> add(String spaceId, String name) async {
    writing();
    children.add(ChildProfile(id: 'nova-${++_ids}', name: name));
  }

  @override
  Future<void> rename(String id, String name) async => _change(id, name: name);

  @override
  Future<void> saveRecipe(String id, PersonAvatarRecipe recipe) async =>
      _change(id, recipe: recipe);

  @override
  Future<void> remove(String id) async {
    _change(id);
    children.removeWhere((c) => c.id == id);
  }

  @override
  Future<void> addTask(String childId, String title) async => _change(
    childId,
    tasks: [
      ...children.firstWhere((c) => c.id == childId).tasks,
      ChildTask(id: 'tarefa-${++_ids}', title: title),
    ],
  );

  @override
  Future<void> setTaskStatus(String taskId, ChildTaskStatus status) async {
    final child = _childOf(taskId);
    final task = child.tasks.firstWhere((t) => t.id == taskId);
    // As regras da base de dados (stamp_child_task).
    if (task.status == ChildTaskStatus.confirmed &&
        status == ChildTaskStatus.done) {
      throw const PostgrestException(message: 'conflito', code: 'PT409');
    }
    if (task.status == ChildTaskStatus.todo &&
        status == ChildTaskStatus.confirmed) {
      throw const PostgrestException(message: 'por fazer', code: '22023');
    }
    _change(
      child.id,
      tasks: [
        for (final t in child.tasks)
          t.id == taskId
              ? ChildTask(id: t.id, title: t.title, status: status)
              : t,
      ],
    );
  }

  @override
  Future<void> removeTask(String taskId) async {
    final child = _childOf(taskId);
    _change(
      child.id,
      tasks: [
        for (final t in child.tasks)
          if (t.id != taskId) t,
      ],
    );
  }

  ChildProfile _childOf(String taskId) =>
      children.firstWhere((c) => c.tasks.any((t) => t.id == taskId));
}

class FakeEditions with Fails implements EditionsRepository {
  FakeEditions({this.edition});

  SpaceEdition? edition;
  String code = 'AVAmaria7';
  final invited = <(String, String)>[];
  final redeemed = <String>[];

  @override
  Future<SpaceEdition?> forSpace(String spaceId) async {
    await reading();
    return edition;
  }

  @override
  Future<String> invite(
    String spaceId, {
    required String name,
    required String email,
  }) async {
    writing();
    invited.add((name, email));
    return code;
  }

  @override
  Future<String> redeem(String code) async {
    writing();
    redeemed.add(code);
    return 'lumina_ava';
  }
}

class FakeDecorAccess with Fails implements DecorAccessRepository {
  FakeDecorAccess([this.access = DecorAccess.none]);

  DecorAccess access;

  @override
  Future<DecorAccess> forSpace(String spaceId) async {
    await reading();
    return access;
  }
}
