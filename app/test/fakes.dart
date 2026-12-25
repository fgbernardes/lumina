import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/data/repositories/account_repository.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/data/repositories/current_space_store.dart';
import 'package:lumina/data/repositories/dashboard_repository.dart';
import 'package:lumina/data/repositories/expenses_repository.dart';
import 'package:lumina/data/repositories/my_spaces_repository.dart';
import 'package:lumina/data/repositories/points_repository.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/data/repositories/shopping_repository.dart';
import 'package:lumina/data/repositories/space_invites_repository.dart';
import 'package:lumina/data/repositories/space_members_repository.dart';
import 'package:lumina/data/repositories/tasks_repository.dart';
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
import 'package:lumina/data/repositories/luma_repository.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/domain/models/task_supply.dart';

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
    if (failWith != null) throw AuthError(failWith!);
    signedIn = true;
    _ctrl.add(null);
  }

  @override
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    calls.add('signUp:$email:$displayName');
    if (failWith != null) throw AuthError(failWith!);
    if (signUpOutcome == SignUpOutcome.signedIn) {
      signedIn = true;
      _ctrl.add(null);
    }
    return signUpOutcome;
  }

  @override
  Future<void> resetPassword({required String email}) async {
    calls.add('resetPassword:$email');
    if (failWith != null) throw AuthError(failWith!);
  }

  @override
  Future<void> updatePassword({required String password}) async {
    calls.add('updatePassword');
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
  int listCalls = 0;

  @override
  Future<List<SpaceSummary>> listMine() async {
    listCalls++;
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
    return sortSpaces([...spaces]);
  }

  @override
  Future<String> create({required String name, required SpaceKind kind}) async {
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
  final calls = <String>[];

  @override
  Future<List<Task>> listForSpace(String spaceId) async {
    calls.add('list:$spaceId');
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
    return sortTasks(tasks.where((t) => t.spaceId == spaceId).toList());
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
    final i = tasks.indexWhere((t) => t.id == taskId);
    if (i < 0) return;
    tasks[i] = tasks[i].copyWith(status: TaskStatus.inProgress);
  }

  @override
  Future<void> markDone(String taskId) async {
    calls.add('done:$taskId');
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
    if (verifyError != null) throw verifyError!;
    final i = tasks.indexWhere((t) => t.id == taskId);
    if (i < 0) return;
    tasks[i] = tasks[i].copyWith(verifiedAt: DateTime.utc(2026, 11, 7));
  }

  @override
  Future<void> deleteTask(String taskId) async {
    calls.add('delete:$taskId');
    if (deleteError != null) throw deleteError!;
    tasks.removeWhere((t) => t.id == taskId);
    supplies.removeWhere((s) => s.taskId == taskId);
  }

  @override
  Future<void> cancelTask(String taskId) async {
    calls.add('cancel:$taskId');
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
    if (setMissingError != null) throw setMissingError!;
    final i = supplies.indexWhere((s) => s.id == supplyId);
    if (i < 0) return;
    final old = supplies[i];
    supplies[i] = TaskSupply(
      id: old.id,
      taskId: old.taskId,
      spaceId: old.spaceId,
      name: old.name,
      isMissing: isMissing,
      createdAt: old.createdAt,
      quantity: old.quantity,
      unit: old.unit,
    );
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
  final calls = <String>[];

  @override
  Future<List<ShoppingItem>> listForSpace(String spaceId) async {
    calls.add('list:$spaceId');
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
    return sortShopping(items.where((i) => i.spaceId == spaceId).toList());
  }

  @override
  Future<ShoppingItem> create({
    required String spaceId,
    required String name,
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
    );
    items.add(item);
    return item;
  }

  @override
  Future<void> updateQuantity(String itemId, {required num quantity}) async {
    calls.add('qty:$itemId:$quantity');
    final i = items.indexWhere((x) => x.id == itemId);
    if (i < 0) return;
    final cur = items[i];
    items[i] = ShoppingItem(
      id: cur.id,
      spaceId: cur.spaceId,
      name: cur.name,
      status: cur.status,
      createdAt: cur.createdAt,
      quantity: quantity,
      unit: cur.unit,
      sourceTaskId: cur.sourceTaskId,
      sourceTaskTitle: cur.sourceTaskTitle,
      boughtAt: cur.boughtAt,
      addedBy: cur.addedBy,
    );
  }

  @override
  Future<void> cancelItem(String itemId) async {
    calls.add('cancel:$itemId');
    final i = items.indexWhere((x) => x.id == itemId);
    if (i < 0) return;
    final cur = items[i];
    items[i] = ShoppingItem(
      id: cur.id,
      spaceId: cur.spaceId,
      name: cur.name,
      status: ShoppingStatus.cancelled,
      createdAt: cur.createdAt,
      quantity: cur.quantity,
      unit: cur.unit,
      sourceTaskId: cur.sourceTaskId,
      sourceTaskTitle: cur.sourceTaskTitle,
      boughtAt: null,
      addedBy: cur.addedBy,
    );
  }

  @override
  Future<void> deleteItem(String itemId) async {
    calls.add('delete:$itemId');
    items.removeWhere((x) => x.id == itemId);
  }

  @override
  Future<void> markBought(String itemId) async {
    calls.add('bought:$itemId');
    if (buyError != null) throw buyError!;
    final i = items.indexWhere((it) => it.id == itemId);
    if (i < 0) return;
    final old = items[i];
    items[i] = ShoppingItem(
      id: old.id,
      spaceId: old.spaceId,
      name: old.name,
      status: ShoppingStatus.bought,
      createdAt: old.createdAt,
      quantity: old.quantity,
      unit: old.unit,
      sourceTaskId: old.sourceTaskId,
      sourceTaskTitle: old.sourceTaskTitle,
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
  Completer<void>? gate;
  final calls = <String>[];

  @override
  Future<List<Expense>> listForSpace(String spaceId) async {
    calls.add('list:$spaceId');
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
    return sortExpenses(items.where((e) => e.spaceId == spaceId).toList());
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
        spentAt:
            spentAt ??
            DateTime(
              DateTime.now().year,
              DateTime.now().month,
              DateTime.now().day,
            ),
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
    items.removeWhere((e) => e.id == expenseId);
    balance = 0;
  }

  @override
  Future<void> deleteSettlement(String settlementId) async {
    calls.add('deleteSettlement:$settlementId');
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
  Future<List<Settlement>> listSettlements(String spaceId) async {
    calls.add('settlements:$spaceId');
    if (gate != null) await gate!.future;
    if (settleListError != null) throw settleListError!;
    return sortSettlements(
      settlements.where((s) => s.spaceId == spaceId).toList(),
    );
  }

  @override
  Future<Settlement> createSettlement({
    required String spaceId,
    required String fromUser,
    required String toUser,
    required int amountCents,
  }) async {
    calls.add('settle:$fromUser:$toUser:$amountCents');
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
  final calls = <String>[];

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
          SpaceMember(
            userId: m.userId,
            role: m.role,
            displayName: m.displayName,
            canSeeExpenses: nextExp,
            canSeeOthersTasks: nextTasks,
          )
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
        if (m.userId == 'u1')
          SpaceMember(
            userId: m.userId,
            role: m.role,
            displayName: m.displayName,
            relationship: m.relationship,
            showInRanking: show,
            canSeeExpenses: m.canSeeExpenses,
            canSeeOthersTasks: m.canSeeOthersTasks,
          )
        else
          m,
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
    if (leaveError != null) throw leaveError!;
    members = members.where((m) => m.userId != 'u1').toList();
  }

  @override
  Future<void> setRole(String spaceId, String userId, SpaceRole role) async {
    roleCalls.add((spaceId: spaceId, userId: userId, role: role));
    if (roleError != null) throw roleError!;
    members = [
      for (final m in members)
        if (m.userId == userId)
          SpaceMember(
            userId: m.userId,
            role: role,
            displayName: m.displayName,
            relationship: m.relationship,
            showInRanking: m.showInRanking,
            canSeeExpenses: m.canSeeExpenses,
            canSeeOthersTasks: m.canSeeOthersTasks,
          )
        else
          m,
    ];
  }

  @override
  Future<void> removeMember(String spaceId, String userId) async {
    removeCalls.add((spaceId: spaceId, userId: userId));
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
    if (transferError != null) throw transferError!;
    SpaceMember copy(SpaceMember m, {SpaceRole? role, String? relationship}) =>
        SpaceMember(
          userId: m.userId,
          role: role ?? m.role,
          displayName: m.displayName,
          relationship: relationship ?? m.relationship,
          showInRanking: m.showInRanking,
          canSeeExpenses: m.canSeeExpenses,
          canSeeOthersTasks: m.canSeeOthersTasks,
        );
    members = [
      for (final m in members)
        if (m.userId == newOwnerUserId)
          copy(m, role: SpaceRole.admin, relationship: 'owner')
        else if (m.isOwner)
          copy(m, relationship: 'other')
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

  @override
  Future<String> accept(String token) async {
    final normalized = normalizeInviteToken(token);
    calls.add('accept:$normalized');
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

class FakeLumaStore implements LumaStore {
  FakeLumaStore({List<LumaProposal>? proposals, List<TaskRule>? rules})
    : proposals = [...?proposals],
      rules = [...?rules];

  List<LumaProposal> proposals;
  List<TaskRule> rules;
  Object? listError;
  Object? rulesListError;
  Object? proposeError;
  Object? approveError;
  Object? rejectError;
  Object? saveRuleError;
  Completer<void>? gate;
  final calls = <String>[];
  int _ids = 0;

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
        createdAt: DateTime.now(),
        items: items,
      ),
    ];
    return id;
  }

  @override
  Future<int> approve(String proposalId) async {
    calls.add('approve:$proposalId');
    if (approveError != null) throw approveError!;
    final current = proposals.where((p) => p.id == proposalId).firstOrNull;
    if (current == null || !current.isPending) {
      throw StateError('proposal');
    }
    proposals = [
      for (final p in proposals)
        if (p.id == proposalId)
          LumaProposal(
            id: p.id,
            spaceId: p.spaceId,
            periodStart: p.periodStart,
            periodEnd: p.periodEnd,
            status: ProposalStatus.approved,
            reviewedBy: 'u1',
            reviewedAt: DateTime.now(),
            createdAt: p.createdAt,
            items: p.items,
          )
        else
          p,
    ];
    return current.items.length;
  }

  @override
  Future<void> reject(String proposalId) async {
    calls.add('reject:$proposalId');
    if (rejectError != null) throw rejectError!;
    final current = proposals.where((p) => p.id == proposalId).firstOrNull;
    if (current == null || !current.isPending) {
      throw StateError('proposal');
    }
    proposals = [
      for (final p in proposals)
        if (p.id == proposalId)
          LumaProposal(
            id: p.id,
            spaceId: p.spaceId,
            periodStart: p.periodStart,
            periodEnd: p.periodEnd,
            status: ProposalStatus.rejected,
            reviewedBy: 'u1',
            reviewedAt: DateTime.now(),
            createdAt: p.createdAt,
            items: p.items,
          )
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
      createdAt: DateTime.now(),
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
    if (deleteRuleError != null) throw deleteRuleError!;
    rules = rules.where((r) => r.id != ruleId).toList();
  }
}

class FakePoints implements PointsRepository {
  FakePoints([List<PointsEvent>? initial]) : events = [...?initial];
  List<PointsEvent> events;
  Object? listError;
  Object? adjustError;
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
  final saveCalls = <String>[];

  @override
  Future<String> getMyDisplayName() async {
    if (loadError != null) throw loadError!;
    return displayName;
  }

  @override
  Future<void> updateDisplayName(String name) async {
    saveCalls.add(name.trim());
    if (saveError != null) throw saveError!;
    displayName = name.trim();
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
  LumaStore? luma,
  PointsRepository? points,
  AccountRepository? account,
  DateTime Function()? clock,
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
    lumaStoreProvider.overrideWithValue(luma ?? FakeLumaStore()),
    pointsRepositoryProvider.overrideWithValue(points ?? FakePoints()),
    accountRepositoryProvider.overrideWithValue(account ?? FakeAccount()),
    if (clock != null) clockProvider.overrideWithValue(clock),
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
