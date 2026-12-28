import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:lumina/core/feedback/lumina_feedback.dart';
import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/account_repository.dart';
import 'package:lumina/core/errors/friendly_error.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/data/repositories/avatars_repository.dart';
import 'package:lumina/domain/models/avatar_recipe.dart';
import 'package:lumina/domain/models/saved_avatar.dart';
import 'package:lumina/data/repositories/current_space_store.dart';
import 'package:lumina/data/repositories/dashboard_repository.dart';
import 'package:lumina/data/repositories/expenses_repository.dart';
import 'package:lumina/data/repositories/my_spaces_repository.dart';
import 'package:lumina/data/repositories/points_repository.dart';
import 'package:lumina/data/repositories/privacy_repository.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/data/repositories/shopping_repository.dart';
import 'package:lumina/data/repositories/shopping_suggestions_repository.dart';
import 'package:lumina/data/repositories/space_invites_repository.dart';
import 'package:lumina/data/repositories/space_members_repository.dart';
import 'package:lumina/data/repositories/tasks_repository.dart';
import 'package:lumina/data/repositories/zone_decoration_repository.dart';
import 'package:lumina/data/supabase_client.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:lumina/domain/models/settlement.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:lumina/domain/models/space.dart';
import 'package:lumina/domain/models/space_invite.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/floorplan.dart';
import 'package:lumina/domain/models/luma.dart';
import 'package:lumina/domain/models/points_event.dart';
import 'package:lumina/data/repositories/floorplan_repository.dart';
import 'package:lumina/data/repositories/fairness_repository.dart';
import 'package:lumina/data/repositories/luma_repository.dart';
import 'package:lumina/data/repositories/maintenance_repository.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/domain/models/task_supply.dart';
import 'package:lumina/domain/models/plant.dart';
import 'package:lumina/domain/models/zone_decoration.dart';
import 'package:lumina/data/repositories/children_repository.dart';
import 'package:lumina/data/repositories/decor_access_repository.dart';
import 'package:lumina/data/repositories/editions_repository.dart';
import 'package:lumina/data/repositories/goals_repository.dart';
import 'package:lumina/data/repositories/space_animals_repository.dart';

import 'luma_care_fakes.dart';
import 'space_life_fakes.dart';

class FakeAuth implements AuthRepository {
  FakeAuth({
    this.signedIn = false,
    this.passwordRecovery = false,
    this.email = 'ana@exemplo.pt',
  });
  bool signedIn;

  /// Conta com sessão iniciada; muda-se para simular outra conta.
  String uid = 'u1';
  bool passwordRecovery;
  String? email;
  AuthFailure? failWith;
  SignUpOutcome signUpOutcome = SignUpOutcome.signedIn;
  final calls = <String>[];

  /// Enquanto existir, entrar, registar e pedir o email ficam em curso.
  Completer<void>? writeGate;
  final _ctrl = StreamController<void>.broadcast();

  @override
  bool get isSignedIn => signedIn;
  @override
  bool get isPasswordRecovery => passwordRecovery;
  @override
  String? get userId => signedIn ? uid : null;
  @override
  String? get userEmail => signedIn ? email : null;
  @override
  Stream<void> authChanges() => _ctrl.stream;

  Set<SocialProvider> socialProviders = const {};
  AuthFailure? callbackFailure;

  @override
  Future<Set<SocialProvider>> enabledSocialProviders() async => socialProviders;

  @override
  Future<void> signInWithProvider(
    SocialProvider provider, {
    String? from,
  }) async {
    calls.add('signInWithProvider:${provider.name}:$from');
    if (writeGate != null) await writeGate!.future;
    if (failWith != null) throw AuthError(failWith!);
  }

  @override
  AuthFailure? takeCallbackFailure() {
    final failure = callbackFailure;
    callbackFailure = null;
    return failure;
  }

  /// Regresso de uma conta externa com erro, com a app aberta.
  void failCallback(AuthFailure failure) {
    callbackFailure = failure;
    _ctrl.add(null);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('signIn:$email');
    if (writeGate != null) await writeGate!.future;
    if (failWith != null) throw AuthError(failWith!);
    signedIn = true;
    _ctrl.add(null);
  }

  @override
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String displayName,
    String? from,
  }) async {
    calls.add('signUp:$email:$displayName${from == null ? '' : ':$from'}');
    if (writeGate != null) await writeGate!.future;
    if (failWith != null) throw AuthError(failWith!);
    if (signUpOutcome == SignUpOutcome.signedIn) {
      signedIn = true;
      _ctrl.add(null);
    }
    return signUpOutcome;
  }

  Object? resendError;
  Completer<void>? resendGate;

  @override
  Future<void> resendConfirmation({required String email, String? from}) async {
    calls.add('resend:$email${from == null ? '' : ':$from'}');
    if (resendGate != null) await resendGate!.future;
    if (resendError != null) throw resendError!;
  }

  @override
  Future<void> resetPassword({required String email}) async {
    calls.add('resetPassword:$email');
    if (writeGate != null) await writeGate!.future;
    if (failWith != null) throw AuthError(failWith!);
  }

  @override
  Future<void> updatePassword({required String password}) async {
    calls.add('updatePassword');
    if (writeGate != null) await writeGate!.future;
    if (failWith != null) throw AuthError(failWith!);
    passwordRecovery = false;
    _ctrl.add(null);
  }

  /// A sessão passa para outra conta sem passar por sair (ex.: link do email).
  void switchTo(String id) {
    uid = id;
    _ctrl.add(null);
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    if (writeGate != null) await writeGate!.future;
    signedIn = false;
    _ctrl.add(null);
  }
}

class FakeSpaces implements MySpacesRepository {
  FakeSpaces([List<SpaceSummary>? initial]) : spaces = initial ?? [];
  List<SpaceSummary> spaces;
  Object? listError;
  Object? createError;
  Object? updateError;
  Completer<void>? gate;

  /// Enquanto existir, criar, mudar o nome e eliminar ficam em curso.
  Completer<void>? writeGate;
  int listCalls = 0;
  final createCalls = <String>[];

  @override
  Future<List<SpaceSummary>> listMine() async {
    listCalls++;
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
    return sortSpaces([...spaces]);
  }

  @override
  Future<String> create({required String name, required SpaceKind kind}) async {
    createCalls.add(name);
    if (writeGate != null) await writeGate!.future;
    if (createError != null) throw createError!;
    final id = 's${spaces.length + 1}';
    spaces.add(
      SpaceSummary(id: id, name: name, kind: kind, role: SpaceRole.admin),
    );
    return id;
  }

  Object? deleteError;
  final renameCalls = <({String spaceId, String name})>[];
  final deleteCalls = <String>[];

  @override
  Future<void> rename({required String spaceId, required String name}) async {
    renameCalls.add((spaceId: spaceId, name: name.trim()));
    if (writeGate != null) await writeGate!.future;
    if (updateError != null) throw updateError!;
    spaces = [
      for (final s in spaces)
        if (s.id == spaceId)
          SpaceSummary(
            id: s.id,
            name: name.trim(),
            kind: s.kind,
            role: s.role,
            relationship: s.relationship,
          )
        else
          s,
    ];
  }

  @override
  Future<void> delete({required String spaceId}) async {
    deleteCalls.add(spaceId);
    if (writeGate != null) await writeGate!.future;
    if (deleteError != null) throw deleteError!;
    spaces = spaces.where((s) => s.id != spaceId).toList();
  }
}

const casa = SpaceSummary(
  id: 's1',
  name: 'Casa da Graça',
  kind: SpaceKind.house,
  role: SpaceRole.admin,
);
const garagem = SpaceSummary(
  id: 's2',
  name: 'Arrumos',
  kind: SpaceKind.garage,
  role: SpaceRole.member,
);

/// Cópias que mantêm todos os campos. Reconstruir o modelo à mão em cada
/// fake perdia em silêncio o que lá não se repetia (GD-08).
extension TaskSupplyCopy on TaskSupply {
  TaskSupply copyWith({required bool isMissing}) => TaskSupply(
    id: id,
    taskId: taskId,
    spaceId: spaceId,
    name: name,
    isMissing: isMissing,
    createdAt: createdAt,
    quantity: quantity,
    unit: unit,
  );
}

extension ShoppingItemCopy on ShoppingItem {
  ShoppingItem copyWith({
    ShoppingStatus? status,
    num? quantity,
    DateTime? boughtAt,
    bool clearBought = false,
  }) => ShoppingItem(
    id: id,
    spaceId: spaceId,
    name: name,
    status: status ?? this.status,
    createdAt: createdAt,
    quantity: quantity ?? this.quantity,
    unit: unit,
    sourceTaskId: sourceTaskId,
    sourceTaskTitle: sourceTaskTitle,
    boughtAt: clearBought ? null : (boughtAt ?? this.boughtAt),
    addedBy: addedBy,
  );
}

extension SpaceMemberCopy on SpaceMember {
  SpaceMember copyWith({
    SpaceRole? role,
    String? relationship,
    bool? showInRanking,
    bool? canSeeExpenses,
    bool? canSeeOthersTasks,
  }) => SpaceMember(
    userId: userId,
    role: role ?? this.role,
    displayName: displayName,
    relationship: relationship ?? this.relationship,
    showInRanking: showInRanking ?? this.showInRanking,
    canSeeExpenses: canSeeExpenses ?? this.canSeeExpenses,
    canSeeOthersTasks: canSeeOthersTasks ?? this.canSeeOthersTasks,
  );
}

extension LumaProposalCopy on LumaProposal {
  LumaProposal reviewed(ProposalStatus status, {required DateTime at}) =>
      LumaProposal(
        id: id,
        spaceId: spaceId,
        periodStart: periodStart,
        periodEnd: periodEnd,
        status: status,
        reviewedBy: 'u1',
        reviewedAt: at,
        createdAt: createdAt,
        items: items,
      );
}

/// O que o servidor devolve: as por fechar todas e, das confirmadas e das
/// canceladas, só as [limit] mais recentes de cada.
List<Task> recentTasks(List<Task> tasks, int limit) {
  var confirmed = 0;
  var cancelled = 0;
  return [
    for (final task in sortTasks(tasks))
      if (switch (task.status) {
        TaskStatus.done when task.isVerified => ++confirmed <= limit,
        TaskStatus.cancelled => ++cancelled <= limit,
        _ => true,
      })
        task,
  ];
}

/// O mesmo para as compras: comprados e cancelados com limite.
List<ShoppingItem> recentShopping(List<ShoppingItem> items, int limit) {
  final seen = <ShoppingStatus, int>{};
  return [
    for (final item in sortShopping(items))
      if (item.status == ShoppingStatus.needed ||
          (seen[item.status] = (seen[item.status] ?? 0) + 1) <= limit)
        item,
  ];
}

class FakeTasks implements TasksRepository {
  Object? updateError;
  Object? deleteError;
  FakeTasks([List<Task>? initial]) : tasks = [...?initial];
  List<Task> tasks;
  Object? listError;
  Object? createError;
  Object? completeError;
  Object? verifyError;
  Object? reopenError;
  Completer<void>? gate;

  /// Enquanto existir, as ações sobre tarefas e materiais ficam em curso.
  Completer<void>? writeGate;
  final calls = <String>[];

  Future<void> _write() async {
    if (writeGate != null) await writeGate!.future;
  }

  @override
  Future<List<Task>> listForSpace(
    String spaceId, {
    int historyLimit = 200,
  }) async {
    calls.add('list:$spaceId');
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
    return recentTasks(
      tasks.where((t) => t.spaceId == spaceId).toList(),
      historyLimit,
    );
  }

  @override
  Future<Task> create({
    required String spaceId,
    required String title,
    String? zoneId,
    DateTime? dueAt,
    String? assigneeId,
    int? points,
  }) async {
    calls.add('create:$spaceId:${title.trim()}');
    if (zoneId != null) calls.add('create-zone:$zoneId');
    if (dueAt != null) calls.add('create-due');
    if (assigneeId != null) calls.add('create-assignee:$assigneeId');
    if (points != null) calls.add('create-points:$points');
    await _write();
    if (createError != null) throw createError!;
    final task = Task(
      id: 't${tasks.length + 1}',
      spaceId: spaceId,
      title: title.trim(),
      status: TaskStatus.todo,
      createdAt: DateTime.utc(2026, 11, 6, tasks.length),
      zoneId: zoneId,
      dueAt: dueAt,
      assigneeId: assigneeId,
      points: points ?? 0,
    );
    tasks.add(task);
    return task;
  }

  @override
  Future<void> updateDetails(
    String taskId, {
    String? zoneId,
    DateTime? dueAt,
    String? assigneeId,
    int? points,
    bool updateZone = true,
    bool updateDue = true,
    bool updateAssignee = false,
    bool updatePoints = false,
  }) async {
    if (updateError != null) throw updateError!;
    final i = tasks.indexWhere((t) => t.id == taskId);
    final nextZone = updateZone ? zoneId : (i >= 0 ? tasks[i].zoneId : null);
    final nextDue = updateDue ? dueAt : (i >= 0 ? tasks[i].dueAt : null);
    final nextAssignee = updateAssignee
        ? assigneeId
        : (i >= 0 ? tasks[i].assigneeId : null);
    final nextPoints = updatePoints && points != null
        ? points
        : (i >= 0 ? tasks[i].points : 10);
    calls.add(
      'update:$taskId:${nextZone ?? ''}:${nextDue == null ? '' : nextDue.toIso8601String()}',
    );
    if (updateAssignee) {
      calls.add('update-assignee:$taskId:${assigneeId ?? ''}');
    }
    if (updatePoints && points != null) {
      calls.add('update-points:$taskId:$points');
    }
    await _write();
    if (i < 0) return;
    tasks[i] = tasks[i].copyWith(
      zoneId: nextZone,
      dueAt: nextDue,
      assigneeId: nextAssignee,
      points: nextPoints,
      clearZone: updateZone && zoneId == null,
      clearDue: updateDue && dueAt == null,
      clearAssignee: updateAssignee && assigneeId == null,
    );
  }

  @override
  Future<void> startTask(String taskId) async {
    calls.add('start:$taskId');
    await _write();
    final i = tasks.indexWhere((t) => t.id == taskId);
    if (i < 0) return;
    tasks[i] = tasks[i].copyWith(status: TaskStatus.inProgress);
  }

  @override
  Future<void> markDone(String taskId) async {
    calls.add('done:$taskId');
    await _write();
    if (completeError != null) throw completeError!;
    final i = tasks.indexWhere((t) => t.id == taskId);
    if (i < 0) return;
    final old = tasks[i];
    tasks[i] = old.copyWith(
      status: TaskStatus.done,
      completedAt: DateTime.utc(2026, 11, 6, 12),
    );
  }

  @override
  Future<void> verifyTask(String taskId) async {
    calls.add('verify:$taskId');
    await _write();
    if (verifyError != null) throw verifyError!;
    final i = tasks.indexWhere((t) => t.id == taskId);
    if (i < 0) return;
    tasks[i] = tasks[i].copyWith(verifiedAt: DateTime.utc(2026, 11, 7));
  }

  @override
  Future<void> deleteTask(String taskId) async {
    calls.add('delete:$taskId');
    await _write();
    if (deleteError != null) throw deleteError!;
    tasks.removeWhere((t) => t.id == taskId);
    supplies.removeWhere((s) => s.taskId == taskId);
  }

  @override
  Future<void> cancelTask(String taskId) async {
    calls.add('cancel:$taskId');
    await _write();
    final i = tasks.indexWhere((t) => t.id == taskId);
    if (i < 0) return;
    tasks[i] = tasks[i].copyWith(
      status: TaskStatus.cancelled,
      clearCompleted: true,
      clearExecuted: true,
      clearVerified: true,
    );
  }

  @override
  Future<void> reopen(String taskId) async {
    calls.add('reopen:$taskId');
    await _write();
    if (reopenError != null) throw reopenError!;
    final i = tasks.indexWhere((t) => t.id == taskId);
    if (i < 0) return;
    tasks[i] = tasks[i].copyWith(
      status: TaskStatus.todo,
      clearCompleted: true,
      clearVerified: true,
      clearExecuted: true,
    );
  }

  @override
  Future<void> setMyRanking(String spaceId, {required bool show}) async {
    calls.add('rank:$spaceId:$show');
  }

  final supplies = <TaskSupply>[];
  Object? suppliesError;
  Object? addSupplyError;
  Object? setMissingError;

  @override
  Future<List<TaskSupply>> listSupplies(String taskId) async {
    calls.add('supplies:$taskId');
    if (suppliesError != null) throw suppliesError!;
    return [
      for (final s in supplies)
        if (s.taskId == taskId) s,
    ];
  }

  @override
  Future<TaskSupply> addSupply({
    required String taskId,
    required String spaceId,
    required String name,
    bool isMissing = true,
  }) async {
    calls.add('addSupply:$taskId:${name.trim()}:$isMissing');
    await _write();
    if (addSupplyError != null) throw addSupplyError!;
    final supply = TaskSupply(
      id: 'm${supplies.length + 1}',
      taskId: taskId,
      spaceId: spaceId,
      name: name.trim(),
      isMissing: isMissing,
      createdAt: DateTime.utc(2026, 11, 29, supplies.length),
    );
    supplies.add(supply);
    return supply;
  }

  @override
  Future<void> setSupplyMissing(
    String supplyId, {
    required bool isMissing,
  }) async {
    calls.add('setMissing:$supplyId:$isMissing');
    await _write();
    if (setMissingError != null) throw setMissingError!;
    final i = supplies.indexWhere((s) => s.id == supplyId);
    if (i < 0) return;
    supplies[i] = supplies[i].copyWith(isMissing: isMissing);
  }
}

class FakeShopping implements ShoppingRepository {
  FakeShopping([List<ShoppingItem>? initial]) : items = [...?initial];
  List<ShoppingItem> items;
  Object? listError;
  Object? createError;
  Object? buyError;
  Completer<void>? gate;
  Completer<void>? createGate;

  /// Enquanto existir, comprar, editar, cancelar e apagar ficam em curso.
  Completer<void>? writeGate;
  final calls = <String>[];

  Future<void> _write() async {
    if (writeGate != null) await writeGate!.future;
  }

  @override
  Future<List<ShoppingItem>> listForSpace(
    String spaceId, {
    int historyLimit = 200,
  }) async {
    calls.add('list:$spaceId');
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
    return recentShopping(
      items.where((i) => i.spaceId == spaceId).toList(),
      historyLimit,
    );
  }

  @override
  Future<ShoppingItem> create({
    required String spaceId,
    required String name,
    num quantity = 1,
    String? unit,
  }) async {
    calls.add('create:$spaceId:${name.trim()}');
    if (createGate != null) await createGate!.future;
    if (createError != null) throw createError!;
    final item = ShoppingItem(
      id: 'i${items.length + 1}',
      spaceId: spaceId,
      name: name.trim(),
      status: ShoppingStatus.needed,
      createdAt: DateTime.utc(2026, 11, 29, items.length),
      quantity: quantity,
      unit: unit,
    );
    items.add(item);
    return item;
  }

  @override
  Future<void> updateQuantity(String itemId, {required num quantity}) async {
    calls.add('qty:$itemId:$quantity');
    await _write();
    final i = items.indexWhere((x) => x.id == itemId);
    if (i < 0) return;
    items[i] = items[i].copyWith(quantity: quantity);
  }

  @override
  Future<void> cancelItem(String itemId) async {
    calls.add('cancel:$itemId');
    await _write();
    final i = items.indexWhere((x) => x.id == itemId);
    if (i < 0) return;
    items[i] = items[i].copyWith(
      status: ShoppingStatus.cancelled,
      clearBought: true,
    );
  }

  @override
  Future<void> deleteItem(String itemId) async {
    calls.add('delete:$itemId');
    await _write();
    items.removeWhere((x) => x.id == itemId);
  }

  @override
  Future<void> markBought(String itemId) async {
    calls.add('bought:$itemId');
    await _write();
    if (buyError != null) throw buyError!;
    final i = items.indexWhere((it) => it.id == itemId);
    if (i < 0) return;
    items[i] = items[i].copyWith(
      status: ShoppingStatus.bought,
      boughtAt: DateTime.utc(2026, 11, 29, 12),
    );
  }
}

class FakeExpenseStore implements ExpenseStore {
  FakeExpenseStore({
    List<Expense>? items,
    List<Settlement>? settlements,
    List<SettlementPerson>? settlementPeople,
    this.balance = 0,
  }) : items = [...?items],
       settlements = [...?settlements],
       settlementPeople = [...?settlementPeople];
  List<Expense> items;
  List<Settlement> settlements;
  List<SettlementPerson> settlementPeople;
  int balance;
  String currentUserId = 'u1';
  Object? listError;
  Object? createError;
  Object? balanceError;
  Object? settleListError;
  Object? settlePeopleError;
  Object? settleCreateError;
  Object? deleteError;
  Completer<void>? gate;

  /// Enquanto existir, criar, acertar e eliminar ficam em curso.
  Completer<void>? writeGate;
  final calls = <String>[];

  Future<void> _write() async {
    if (writeGate != null) await writeGate!.future;
  }

  @override
  Future<List<Expense>> listForSpace(String spaceId, {int limit = 200}) async {
    calls.add('list:$spaceId');
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
    return sortExpenses(items.where((e) => e.spaceId == spaceId).toList())
        .take(limit)
        .toList();
  }

  @override
  Future<String> createExpense({
    required String spaceId,
    required String title,
    required int amountCents,
    required String paidBy,
    required SplitMethod split,
    required List<ExpenseParticipant> participants,
    DateTime? spentAt,
    String? shoppingItemId,
    String? taskId,
  }) async {
    calls.add('create:${title.trim()}:$amountCents:${split.name}');
    await _write();
    if (createError != null) throw createError!;
    final id = 'e${items.length + 1}';
    items.add(
      Expense(
        id: id,
        spaceId: spaceId,
        title: title.trim(),
        amountCents: amountCents,
        currency: 'EUR',
        paidBy: paidBy,
        split: split,
        spentAt: spentAt ?? DateTime(2026, 11, 29),
        createdBy: paidBy,
        createdAt: DateTime.utc(2026, 11, 29, items.length),
        shoppingItemId: shoppingItemId,
        taskId: taskId,
      ),
    );
    return id;
  }

  @override
  Future<void> deleteExpense(String expenseId) async {
    calls.add('deleteExpense:$expenseId');
    await _write();
    if (deleteError != null) throw deleteError!;
    items.removeWhere((e) => e.id == expenseId);
    balance = 0;
  }

  @override
  Future<void> deleteSettlement(String settlementId) async {
    calls.add('deleteSettlement:$settlementId');
    await _write();
    if (deleteError != null) throw deleteError!;
    settlements.removeWhere((s) => s.id == settlementId);
    balance = 0;
  }

  @override
  Future<int> myBalance(String spaceId) async {
    calls.add('balance:$spaceId');
    if (gate != null) await gate!.future;
    if (balanceError != null) throw balanceError!;
    return balance;
  }

  @override
  Future<List<SettlementPerson>> listSettlementPeople(String spaceId) async {
    calls.add('settlementPeople:$spaceId');
    if (gate != null) await gate!.future;
    if (settlePeopleError != null) throw settlePeopleError!;
    return List<SettlementPerson>.from(settlementPeople);
  }

  @override
  Future<List<Settlement>> listSettlements(
    String spaceId, {
    int limit = 200,
  }) async {
    calls.add('settlements:$spaceId');
    if (gate != null) await gate!.future;
    if (settleListError != null) throw settleListError!;
    return sortSettlements(
      settlements.where((s) => s.spaceId == spaceId).toList(),
    ).take(limit).toList();
  }

  @override
  Future<Settlement> createSettlement({
    required String spaceId,
    required String fromUser,
    required String toUser,
    required int amountCents,
  }) async {
    calls.add('settle:$fromUser:$toUser:$amountCents');
    await _write();
    if (settleCreateError != null) throw settleCreateError!;
    final s = Settlement(
      id: 'st${settlements.length + 1}',
      spaceId: spaceId,
      fromUser: fromUser,
      toUser: toUser,
      amountCents: amountCents,
      settledAt: DateTime(2026, 11, 29, 15),
      createdBy: currentUserId,
    );
    settlements.add(s);
    if (fromUser == currentUserId) balance += amountCents;
    if (toUser == currentUserId) balance -= amountCents;
    return s;
  }
}

class FakeSpaceMembers implements SpaceMembersRepository {
  FakeSpaceMembers([List<SpaceMember>? initial]) : members = [...?initial];
  List<SpaceMember> members;
  Object? listError;
  Completer<void>? gate;

  /// Enquanto existir, as mudanças aos membros ficam em curso.
  Completer<void>? writeGate;
  final calls = <String>[];

  Future<void> _write() async {
    if (writeGate != null) await writeGate!.future;
  }

  Object? visibilityError;

  @override
  Future<List<SpaceMember>> listForSpace(String spaceId) async {
    calls.add('list:$spaceId');
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
    return sortMembers([...members]);
  }

  @override
  Future<void> setVisibility(
    String spaceId,
    String userId, {
    bool? canSeeExpenses,
    bool? canSeeOthersTasks,
  }) async {
    final current = members.where((m) => m.userId == userId).firstOrNull;
    final nextExp = canSeeExpenses ?? current?.canSeeExpenses ?? true;
    final nextTasks = canSeeOthersTasks ?? current?.canSeeOthersTasks ?? true;
    calls.add('vis:$spaceId:$userId:$nextExp:$nextTasks');
    if (visibilityError != null) throw visibilityError!;
    members = [
      for (final m in members)
        if (m.userId == userId)
          m.copyWith(canSeeExpenses: nextExp, canSeeOthersTasks: nextTasks)
        else
          m,
    ];
  }

  Object? rankingError;
  final rankingCalls = <({String spaceId, bool show})>[];

  @override
  Future<void> setMyRanking(String spaceId, {required bool show}) async {
    rankingCalls.add((spaceId: spaceId, show: show));
    if (rankingError != null) throw rankingError!;
    members = [
      for (final m in members)
        if (m.userId == 'u1') m.copyWith(showInRanking: show) else m,
    ];
  }

  Object? leaveError;
  Object? roleError;
  Object? removeError;
  final leaveCalls = <String>[];
  final roleCalls = <({String spaceId, String userId, SpaceRole role})>[];
  final removeCalls = <({String spaceId, String userId})>[];

  @override
  Future<void> leaveSpace(String spaceId) async {
    leaveCalls.add(spaceId);
    await _write();
    if (leaveError != null) throw leaveError!;
    members = members.where((m) => m.userId != 'u1').toList();
  }

  @override
  Future<void> setRole(String spaceId, String userId, SpaceRole role) async {
    roleCalls.add((spaceId: spaceId, userId: userId, role: role));
    await _write();
    if (roleError != null) throw roleError!;
    members = [
      for (final m in members)
        if (m.userId == userId) m.copyWith(role: role) else m,
    ];
  }

  @override
  Future<void> removeMember(String spaceId, String userId) async {
    removeCalls.add((spaceId: spaceId, userId: userId));
    await _write();
    if (removeError != null) throw removeError!;
    members = members.where((m) => m.userId != userId).toList();
  }

  Object? transferError;
  final transferCalls = <({String spaceId, String newOwnerUserId})>[];

  @override
  Future<void> transferOwnership({
    required String spaceId,
    required String newOwnerUserId,
  }) async {
    transferCalls.add((spaceId: spaceId, newOwnerUserId: newOwnerUserId));
    await _write();
    if (transferError != null) throw transferError!;
    members = [
      for (final m in members)
        if (m.userId == newOwnerUserId)
          m.copyWith(role: SpaceRole.admin, relationship: 'owner')
        else if (m.isOwner)
          m.copyWith(relationship: 'other')
        else
          m,
    ];
  }
}

class FakeSpaceInvites implements SpaceInvitesRepository {
  FakeSpaceInvites({List<SpaceInvite>? pending, this.acceptResult = 's-inv'})
    : pending = [...?pending];
  List<SpaceInvite> pending;
  String acceptResult;
  Object? listError;
  Object? createError;
  Object? revokeError;
  Object? acceptError;
  Completer<void>? createGate;

  /// Enquanto existir, anular e aceitar convites ficam em curso.
  Completer<void>? writeGate;
  final calls = <String>[];
  final revokedTokens = <String>{};
  int _seq = 0;

  @override
  Future<List<SpaceInvite>> listPending(String spaceId) async {
    if (listError != null) throw listError!;
    return sortInvites([
      for (final i in pending)
        if (i.spaceId == spaceId && i.isPending) i,
    ]);
  }

  @override
  Future<SpaceInvite> create({
    required String spaceId,
    SpaceRole role = SpaceRole.member,
  }) async {
    calls.add('create:$spaceId');
    if (createGate != null) await createGate!.future;
    if (createError != null) throw createError!;
    _seq++;
    final invite = SpaceInvite(
      id: 'inv$_seq',
      spaceId: spaceId,
      token: 'tok-$_seq',
      role: role,
      invitedBy: 'u1',
      expiresAt: DateTime(2027, 1, 1),
    );
    pending.add(invite);
    return invite;
  }

  @override
  Future<void> revoke({
    required String spaceId,
    required String inviteId,
  }) async {
    calls.add('revoke:$spaceId:$inviteId');
    if (writeGate != null) await writeGate!.future;
    if (revokeError != null) throw revokeError!;
    for (final i in pending) {
      if (i.id == inviteId && i.spaceId == spaceId) {
        revokedTokens.add(i.token);
      }
    }
    pending = pending
        .where((i) => !(i.id == inviteId && i.spaceId == spaceId))
        .toList();
  }

  /// O que o servidor diz de um convite, antes de o aceitar.
  String? invitedTo;
  Object? spaceNameError;

  @override
  Future<String?> spaceName(String token) async {
    if (spaceNameError != null) throw spaceNameError!;
    return invitedTo;
  }

  @override
  Future<String> accept(String token) async {
    final normalized = normalizeInviteToken(token);
    calls.add('accept:$normalized');
    if (writeGate != null) await writeGate!.future;
    if (acceptError != null) throw acceptError!;
    if (revokedTokens.contains(normalized)) {
      throw StateError('Convite inválido');
    }
    return acceptResult;
  }
}

Widget localized({required Widget child}) => MaterialApp(
  locale: const Locale('pt', 'PT'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: child,
);

const t2Template = FloorplanTemplate(
  id: 'a0000000-0000-0000-0000-000000000001',
  nameKey: 'template.t2_apartment',
  spaceKind: SpaceKind.house,
);

const kitchenZone = Zone(
  id: 'z-k',
  floorplanId: 'fp1',
  spaceId: 's1',
  name: 'zone.kitchen',
  kind: ZoneKind.kitchen,
  x: 7,
  y: 0,
  width: 5,
  height: 5,
  sortOrder: 1,
);

const livingZone = Zone(
  id: 'z-s',
  floorplanId: 'fp1',
  spaceId: 's1',
  name: 'zone.living_room',
  kind: ZoneKind.livingRoom,
  x: 0,
  y: 0,
  width: 7,
  height: 5,
  sortOrder: 0,
);

const emptyPlan = Floorplan(id: 'fp1', spaceId: 's1');

/// Decoração em memória. Cada gravação fica em [saved], por ordem.
class FakeZoneDecorations implements ZoneDecorationRepository {
  FakeZoneDecorations([Map<String, ZoneDecoration>? byZone])
    : byZone = {...?byZone};

  final Map<String, ZoneDecoration> byZone;
  final saved = <(String, ZoneDecoration)>[];
  int reads = 0;
  Object? listError;
  Object? saveError;
  Completer<void>? gate;

  @override
  Future<Map<String, ZoneDecoration>> listForSpace(String spaceId) async {
    reads++;
    if (listError != null) throw listError!;
    return {...byZone};
  }

  @override
  Future<String> save(String zoneId, ZoneDecoration decoration) async {
    saved.add((zoneId, decoration));
    if (gate != null) await gate!.future;
    if (saveError != null) throw saveError!;
    if (byZone[zoneId]?.version != decoration.version) {
      throw const PostgrestException(message: 'conflito', code: 'PT409');
    }
    final version = 'v${saved.length}';
    byZone[zoneId] = ZoneDecoration(
      floorKey: decoration.floorKey,
      wallColorKey: decoration.wallColorKey,
      objects: decoration.objects,
      version: version,
    );
    return version;
  }

  /// Cuidados pedidos, por ordem.
  final cared = <(String, PlantAction)>[];
  Object? careError;

  @override
  Future<void> care(String objectId, PlantAction action) async {
    cared.add((objectId, action));
    if (gate != null) await gate!.future;
    if (careError != null) throw careError!;
    byZone.updateAll((_, zone) => careForPlant(zone, objectId, action));
  }
}

/// O que a 0040 faz a uma planta, sem o crescimento, que precisa de dias.
ZoneDecoration careForPlant(
  ZoneDecoration zone,
  String objectId,
  PlantAction action,
) => ZoneDecoration(
  floorKey: zone.floorKey,
  wallColorKey: zone.wallColorKey,
  version: zone.version,
  objects: [
    for (final o in zone.objects)
      if (o.id != objectId)
        o
      else
        DecorObject(
          id: o.id,
          catalogKey: o.catalogKey,
          x: o.x,
          y: o.y,
          rotation: o.rotation,
          colors: o.colors,
          pebbles: o.pebbles,
          plant: switch ((o.plant ?? PlantState.fresh, action)) {
            (final plant, PlantAction.water) => PlantState(size: plant.size),
            (PlantState(size: PlantSize.small), PlantAction.prune) =>
              throw const PostgrestException(message: 'jovem', code: '23514'),
            (final plant, PlantAction.prune) => PlantState(
              size: PlantSize.values[plant.size.index - 1],
              wilted: plant.wilted,
            ),
          },
        ),
  ],
);

/// Avatares em memória, com as regras da 0041 para quem os muda.
class FakeAvatars implements AvatarsRepository {
  FakeAvatars([List<SavedAvatar>? avatars, this.userId = _me])
    : avatars = avatars ?? [];

  static String _me() => 'u1';

  final List<SavedAvatar> avatars;

  /// Quem tem sessão.
  final String Function() userId;
  Object? listError;
  Object? saveError;
  int _ids = 0;

  void _change(String id, SavedAvatar Function(SavedAvatar old) change) {
    if (saveError != null) throw saveError!;
    final i = avatars.indexWhere((a) => a.id == id && a.ownerId == userId());
    if (i < 0) throw const NoRowUpdatedException();
    avatars[i] = change(avatars[i]);
  }

  SavedAvatar _with(SavedAvatar old, {String? name, AvatarRecipe? recipe}) =>
      SavedAvatar(
        id: old.id,
        ownerId: old.ownerId,
        name: name ?? old.name,
        recipe: recipe ?? old.recipe,
      );

  @override
  Future<List<SavedAvatar>> listVisible() async {
    if (listError != null) throw listError!;
    return [...avatars];
  }

  @override
  Future<void> savePerson(PersonAvatarRecipe recipe) async {
    if (saveError != null) throw saveError!;
    avatars
      ..removeWhere((a) => a.isPerson && a.ownerId == userId())
      ..add(
        SavedAvatar(
          id: 'avatar-${userId()}',
          ownerId: userId(),
          recipe: recipe,
        ),
      );
  }

  @override
  Future<String> addAnimal(String name, AnimalAvatarRecipe recipe) async {
    if (saveError != null) throw saveError!;
    final id = 'animal-${++_ids}';
    avatars.add(
      SavedAvatar(id: id, ownerId: userId(), name: name, recipe: recipe),
    );
    return id;
  }

  @override
  Future<void> saveAnimal(String id, AnimalAvatarRecipe recipe) async =>
      _change(id, (old) => _with(old, recipe: recipe));

  @override
  Future<void> renameAnimal(String id, String name) async =>
      _change(id, (old) => _with(old, name: name));

  @override
  Future<void> deleteAnimal(String id) async {
    _change(id, (old) => old);
    avatars.removeWhere((a) => a.id == id);
  }
}

class FakeFloorplan implements FloorplanRepository {
  FakeFloorplan({
    this.plan,
    List<Zone>? zones,
    List<FloorplanTemplate>? templates,
  }) : zones = [...?zones],
       templates = [
         ...(templates ?? const [t2Template]),
       ];
  Floorplan? plan;
  List<Zone> zones;
  List<FloorplanTemplate> templates;
  Object? error;
  Completer<void>? gate;
  final calls = <String>[];

  Future<void> _wait() async {
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
  }

  @override
  Future<Floorplan?> getForSpace(String spaceId) async {
    calls.add('get:$spaceId');
    await _wait();
    if (plan == null || plan!.spaceId != spaceId) return null;
    return plan;
  }

  @override
  Future<List<Zone>> listZones(String spaceId) async {
    calls.add('zones:$spaceId');
    await _wait();
    return sortZones([
      for (final z in zones)
        if (z.spaceId == spaceId) z,
    ]);
  }

  @override
  Future<List<FloorplanTemplate>> listTemplates() async {
    calls.add('templates');
    await _wait();
    return [...templates];
  }

  @override
  Future<String> applyTemplate(String spaceId, String templateId) async {
    calls.add('apply:$spaceId:$templateId');
    await _wait();
    plan = Floorplan(
      id: plan?.id ?? 'fp1',
      spaceId: spaceId,
      templateId: templateId,
    );
    zones = [
      Zone(
        id: 'z-s',
        floorplanId: plan!.id,
        spaceId: spaceId,
        name: 'zone.living_room',
        kind: ZoneKind.livingRoom,
        x: 0,
        y: 0,
        width: 7,
        height: 5,
        sortOrder: 0,
      ),
      Zone(
        id: 'z-k',
        floorplanId: plan!.id,
        spaceId: spaceId,
        name: 'zone.kitchen',
        kind: ZoneKind.kitchen,
        x: 7,
        y: 0,
        width: 5,
        height: 5,
        sortOrder: 1,
      ),
    ];
    return plan!.id;
  }

  @override
  Future<Floorplan> createEmpty(String spaceId) async {
    calls.add('blank:$spaceId');
    await _wait();
    plan = Floorplan(id: 'fp1', spaceId: spaceId);
    zones = [];
    return plan!;
  }

  @override
  Future<Zone> createZone({
    required String floorplanId,
    required String spaceId,
    required String name,
    required ZoneKind kind,
    required int x,
    required int y,
    required int width,
    required int height,
    int sortOrder = 0,
  }) async {
    calls.add('create:$name');
    await _wait();
    final zone = Zone(
      id: 'z${zones.length + 1}',
      floorplanId: floorplanId,
      spaceId: spaceId,
      name: name.trim(),
      kind: kind,
      x: x,
      y: y,
      width: width,
      height: height,
      sortOrder: sortOrder,
    );
    zones = [...zones, zone];
    return zone;
  }

  @override
  Future<Zone> updateZone(Zone zone) async {
    calls.add('update:${zone.id}');
    await _wait();
    zones = [
      for (final z in zones)
        if (z.id == zone.id) zone else z,
    ];
    return zone;
  }

  @override
  Future<void> deleteZone(String id) async {
    calls.add('delete:$id');
    await _wait();
    zones = [
      for (final z in zones)
        if (z.id != id) z,
    ];
  }
}

/// A mesma proposta, com outra pessoa numa das tarefas (0051).
LumaProposal withAssignee(LumaProposal p, String itemId, String userId) =>
    LumaProposal(
      id: p.id,
      spaceId: p.spaceId,
      periodStart: p.periodStart,
      periodEnd: p.periodEnd,
      status: p.status,
      createdAt: p.createdAt,
      items: [
        for (final item in p.items)
          if (item.id == itemId)
            LumaProposalItem(
              id: item.id,
              proposalId: item.proposalId,
              ruleId: item.ruleId,
              ruleTitle: item.ruleTitle,
              assigneeId: userId,
              dueAt: item.dueAt,
              reason: 'Escolha de um admin.',
            )
          else
            item,
      ],
    );

class FakeLumaStore implements LumaStore {
  FakeLumaStore({List<LumaProposal>? proposals, List<TaskRule>? rules})
    : proposals = [...?proposals],
      rules = [...?rules];

  /// Hora fixa, para nenhum teste depender do dia em que corre.
  DateTime now = DateTime(2026, 12, 1, 10);
  List<LumaProposal> proposals;
  List<TaskRule> rules;
  Object? listError;
  Object? rulesListError;
  Object? proposeError;
  Object? approveError;
  Object? reassignError;
  Object? rejectError;
  Object? saveRuleError;
  Completer<void>? gate;

  /// Enquanto existir, propor, rever e gravar regras ficam em curso.
  Completer<void>? writeGate;
  final calls = <String>[];
  int _ids = 0;

  Future<void> _write() async {
    if (writeGate != null) await writeGate!.future;
  }

  String _next(String prefix) {
    _ids += 1;
    return '$prefix-$_ids';
  }

  @override
  Future<List<LumaProposal>> listProposals(String spaceId) async {
    calls.add('list:$spaceId');
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
    return sortProposals([
      for (final p in proposals)
        if (p.spaceId == spaceId) p,
    ]);
  }

  @override
  Future<String> propose({
    required String spaceId,
    required DateTime start,
    required DateTime end,
  }) async {
    calls.add('propose:$spaceId:${formatIsoDate(start)}:${formatIsoDate(end)}');
    await _write();
    if (proposeError != null) throw proposeError!;
    if (!isProposalPeriodValid(start, end)) {
      throw StateError('period');
    }
    final id = _next('p');
    final startDay = DateTime(start.year, start.month, start.day);
    final items = <LumaProposalItem>[
      for (final rule in rules)
        if (rule.spaceId == spaceId && rule.active)
          LumaProposalItem(
            id: _next('i'),
            proposalId: id,
            ruleId: rule.id,
            ruleTitle: rule.title,
            assigneeId: rule.mode == AssignmentMode.fixed
                ? (rule.fixedUserId ?? 'u1')
                : (rule.membersInOrder.isNotEmpty
                      ? rule.membersInOrder.first.userId
                      : 'u1'),
            dueAt: DateTime(startDay.year, startDay.month, startDay.day, 20),
            reason: rule.mode == AssignmentMode.fixed ? 'fixa' : 'rotação',
          ),
    ];
    proposals = [
      ...proposals,
      LumaProposal(
        id: id,
        spaceId: spaceId,
        periodStart: startDay,
        periodEnd: DateTime(end.year, end.month, end.day),
        status: ProposalStatus.pending,
        createdAt: now,
        items: items,
      ),
    ];
    return id;
  }

  @override
  Future<void> reassign(String itemId, String userId) async {
    calls.add('reassign:$itemId:$userId');
    await _write();
    if (reassignError != null) throw reassignError!;
    proposals = [for (final p in proposals) withAssignee(p, itemId, userId)];
  }

  @override
  Future<int> approve(String proposalId) async {
    calls.add('approve:$proposalId');
    await _write();
    if (approveError != null) throw approveError!;
    final current = proposals.where((p) => p.id == proposalId).firstOrNull;
    if (current == null || !current.isPending) {
      throw StateError('proposal');
    }
    proposals = [
      for (final p in proposals)
        if (p.id == proposalId)
          p.reviewed(ProposalStatus.approved, at: now)
        else
          p,
    ];
    return current.items.length;
  }

  @override
  Future<void> reject(String proposalId) async {
    calls.add('reject:$proposalId');
    await _write();
    if (rejectError != null) throw rejectError!;
    final current = proposals.where((p) => p.id == proposalId).firstOrNull;
    if (current == null || !current.isPending) {
      throw StateError('proposal');
    }
    proposals = [
      for (final p in proposals)
        if (p.id == proposalId)
          p.reviewed(ProposalStatus.rejected, at: now)
        else
          p,
    ];
  }

  @override
  Future<List<TaskRule>> listRules(String spaceId) async {
    calls.add('rules:$spaceId');
    if (gate != null) await gate!.future;
    if (rulesListError != null) throw rulesListError!;
    return sortRules([
      for (final r in rules)
        if (r.spaceId == spaceId) r,
    ]);
  }

  @override
  Future<TaskRule> createRule({
    required String spaceId,
    required String title,
    required int points,
    required Recurrence recurrence,
    required AssignmentMode mode,
    int? weekday,
    String? zoneId,
    String? fixedUserId,
    List<String> rotationUserIds = const [],
    bool active = true,
  }) async {
    calls.add('create-rule:${title.trim()}');
    await _write();
    if (saveRuleError != null) throw saveRuleError!;
    final issue = taskRuleIssue(
      title: title,
      points: points,
      recurrence: recurrence,
      mode: mode,
      weekday: weekday,
      fixedUserId: fixedUserId,
      rotationUserIds: rotationUserIds,
      active: active,
    );
    if (issue != null) throw StateError(issue);
    final rule = TaskRule(
      id: _next('r'),
      spaceId: spaceId,
      zoneId: zoneId,
      title: title.trim(),
      points: points,
      recurrence: recurrence,
      weekday: recurrence == Recurrence.weekly ? weekday : null,
      mode: mode,
      fixedUserId: mode == AssignmentMode.fixed ? fixedUserId : null,
      rotationIndex: 0,
      active: active,
      conceivedBy: 'u1',
      createdAt: now,
      members: [
        for (var i = 0; i < rotationUserIds.length; i++)
          TaskRuleMember(userId: rotationUserIds[i], position: i),
      ],
    );
    rules = [...rules, rule];
    return rule;
  }

  @override
  Future<TaskRule> updateRule({
    required String ruleId,
    required String title,
    required int points,
    required Recurrence recurrence,
    required AssignmentMode mode,
    int? weekday,
    String? zoneId,
    String? fixedUserId,
    List<String> rotationUserIds = const [],
    required bool active,
  }) async {
    calls.add('update-rule:$ruleId');
    await _write();
    if (saveRuleError != null) throw saveRuleError!;
    final issue = taskRuleIssue(
      title: title,
      points: points,
      recurrence: recurrence,
      mode: mode,
      weekday: weekday,
      fixedUserId: fixedUserId,
      rotationUserIds: rotationUserIds,
      active: active,
    );
    if (issue != null) throw StateError(issue);
    TaskRule? updated;
    rules = [
      for (final r in rules)
        if (r.id == ruleId)
          updated = TaskRule(
            id: r.id,
            spaceId: r.spaceId,
            zoneId: zoneId,
            title: title.trim(),
            points: points,
            recurrence: recurrence,
            weekday: recurrence == Recurrence.weekly ? weekday : null,
            mode: mode,
            fixedUserId: mode == AssignmentMode.fixed ? fixedUserId : null,
            rotationIndex: r.rotationIndex,
            active: active,
            conceivedBy: r.conceivedBy,
            createdAt: r.createdAt,
            members: [
              for (var i = 0; i < rotationUserIds.length; i++)
                TaskRuleMember(userId: rotationUserIds[i], position: i),
            ],
          )
        else
          r,
    ];
    if (updated == null) throw StateError('rule');
    return updated;
  }

  Object? deleteRuleError;

  @override
  Future<void> deleteRule(String ruleId) async {
    calls.add('deleteRule:$ruleId');
    await _write();
    if (deleteRuleError != null) throw deleteRuleError!;
    rules = rules.where((r) => r.id != ruleId).toList();
  }
}

class FakePoints implements PointsRepository {
  FakePoints([List<PointsEvent>? initial]) : events = [...?initial];
  List<PointsEvent> events;
  Object? listError;
  Object? adjustError;

  /// Enquanto existir, o acerto de pontos fica em curso.
  Completer<void>? writeGate;
  final adjustCalls =
      <({String spaceId, String userId, int points, String note})>[];

  @override
  Future<List<PointsEvent>> listMine(String spaceId, {int limit = 50}) async {
    if (listError != null) throw listError!;
    return [
      for (final e in events)
        if (e.spaceId == spaceId) e,
    ].take(limit).toList();
  }

  @override
  Future<void> adjust({
    required String spaceId,
    required String userId,
    required int points,
    required String note,
  }) async {
    adjustCalls.add((
      spaceId: spaceId,
      userId: userId,
      points: points,
      note: note,
    ));
    if (writeGate != null) await writeGate!.future;
    if (adjustError != null) throw adjustError!;
    events.insert(
      0,
      PointsEvent(
        id: 'adj-${events.length + 1}',
        spaceId: spaceId,
        userId: userId,
        reason: PointsReason.manualAdjust,
        points: points,
        note: note.trim(),
        createdAt: DateTime(2026, 12, 24),
      ),
    );
  }
}

class FakeAccount implements AccountRepository {
  FakeAccount({this.displayName = 'Ana Silva'});
  String displayName;
  Object? loadError;
  Object? saveError;
  Completer<void>? saveGate;
  final saveCalls = <String>[];

  @override
  Future<String> getMyDisplayName() async {
    if (loadError != null) throw loadError!;
    return displayName;
  }

  @override
  Future<void> updateDisplayName(String name) async {
    saveCalls.add(name.trim());
    if (saveGate != null) await saveGate!.future;
    if (saveError != null) throw saveError!;
    displayName = name.trim();
  }

  Object? deleteError;
  Completer<void>? deleteGate;
  int deleteCalls = 0;

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
    if (deleteGate != null) await deleteGate!.future;
    if (deleteError != null) throw deleteError!;
  }
}

class FakePrivacy implements PrivacyRepository {
  Object? error;
  Completer<void>? gate;
  int calls = 0;
  Map<String, dynamic> data = {
    'user_id': 'u1',
    'profile': {'display_name': 'Ana Silva', 'locale': 'pt-PT'},
  };

  @override
  Future<Map<String, dynamic>> exportMyData() async {
    calls++;
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    return data;
  }
}

Widget scoped(
  Widget child, {
  AuthRepository? auth,
  MySpacesRepository? spaces,
  CurrentSpaceStore? store,
  RpcClient? rpc,
  TasksRepository? tasks,
  ShoppingRepository? shopping,
  ExpenseStore? expenses,
  SpaceMembersRepository? members,
  SpaceInvitesRepository? invites,
  FloorplanRepository? floorplan,
  ZoneDecorationRepository? decorations,
  AvatarsRepository? avatars,
  LumaStore? luma,
  PointsRepository? points,
  AccountRepository? account,
  PrivacyRepository? privacy,
  GoalsRepository? goals,
  SpaceAnimalsRepository? spaceAnimals,
  ChildrenRepository? children,
  EditionsRepository? editions,
  DecorAccessRepository? decorAccess,
  MaintenanceRepository? maintenance,
  FairnessRepository? fairness,
  ShoppingSuggestionsRepository? suggestions,
  DateTime Function()? clock,
  Stream<Uri>? deepLinks,
  LuminaCuePlayer? haptics,
}) => ProviderScope(
  overrides: [
    dashboardRepositoryProvider.overrideWithValue(
      DashboardRepository(rpc ?? FakeDashRpc()),
    ),
    currentSpaceStoreProvider.overrideWithValue(
      store ?? MemoryCurrentSpaceStore(),
    ),
    authRepositoryProvider.overrideWithValue(auth ?? FakeAuth()),
    mySpacesRepositoryProvider.overrideWithValue(spaces ?? FakeSpaces()),
    tasksRepositoryProvider.overrideWithValue(tasks ?? FakeTasks()),
    shoppingRepositoryProvider.overrideWithValue(shopping ?? FakeShopping()),
    expenseStoreProvider.overrideWithValue(expenses ?? FakeExpenseStore()),
    spaceMembersRepositoryProvider.overrideWithValue(
      members ?? FakeSpaceMembers(),
    ),
    spaceInvitesRepositoryProvider.overrideWithValue(
      invites ?? FakeSpaceInvites(),
    ),
    floorplanRepositoryProvider.overrideWithValue(floorplan ?? FakeFloorplan()),
    zoneDecorationRepositoryProvider.overrideWithValue(
      decorations ?? FakeZoneDecorations(),
    ),
    avatarsRepositoryProvider.overrideWithValue(avatars ?? FakeAvatars()),
    lumaStoreProvider.overrideWithValue(luma ?? FakeLumaStore()),
    pointsRepositoryProvider.overrideWithValue(points ?? FakePoints()),
    accountRepositoryProvider.overrideWithValue(account ?? FakeAccount()),
    privacyRepositoryProvider.overrideWithValue(privacy ?? FakePrivacy()),
    goalsRepositoryProvider.overrideWithValue(goals ?? FakeGoals()),
    spaceAnimalsRepositoryProvider.overrideWithValue(
      spaceAnimals ?? FakeSpaceAnimals(),
    ),
    childrenRepositoryProvider.overrideWithValue(children ?? FakeChildren()),
    editionsRepositoryProvider.overrideWithValue(editions ?? FakeEditions()),
    decorAccessRepositoryProvider.overrideWithValue(
      decorAccess ?? FakeDecorAccess(),
    ),
    maintenanceRepositoryProvider.overrideWithValue(
      maintenance ?? FakeMaintenance(),
    ),
    fairnessRepositoryProvider.overrideWithValue(fairness ?? FakeFairness()),
    shoppingSuggestionsRepositoryProvider.overrideWithValue(
      suggestions ?? FakeSuggestions(),
    ),
    if (clock != null) clockProvider.overrideWithValue(clock),
    if (haptics != null) hapticPlayerProvider.overrideWithValue(haptics),
    if (deepLinks != null) deepLinksProvider.overrideWithValue(deepLinks),
  ],
  child: child,
);

/// RPC falsa por função: devolve [responses], lança [errors] ou espera [gate].
class FakeDashRpc implements RpcClient {
  final responses = <String, dynamic>{};
  final errors = <String, Object>{};
  Completer<void>? gate;
  final calls = <String>[];

  @override
  Future<dynamic> rpc(String fn, {Map<String, dynamic>? params}) async {
    calls.add('$fn:${params?['p_space']}');
    if (gate != null) await gate!.future;
    final e = errors[fn];
    if (e != null) throw e;
    return responses[fn];
  }
}
