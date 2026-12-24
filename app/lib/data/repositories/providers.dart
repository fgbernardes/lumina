import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../domain/models/dashboard.dart';
import '../../domain/models/space.dart';
import '../../domain/models/shopping_item.dart';
import '../../domain/models/task.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/floorplan.dart';
import '../../domain/models/luma.dart';
import '../../domain/models/points_event.dart';
import '../../domain/models/settlement.dart';
import '../../domain/models/space_invite.dart';
import '../../domain/models/space_member.dart';
import '../../domain/models/task_supply.dart';
import '../supabase_client.dart';
import 'account_repository.dart';
import 'auth_repository.dart';
import 'current_space_store.dart';
import 'dashboard_repository.dart';
import 'expenses_repository.dart';
import 'floorplan_repository.dart';
import 'space_invites_repository.dart';
import 'space_members_repository.dart';
import 'luma_repository.dart';
import 'my_spaces_repository.dart';
import 'points_repository.dart';
import 'privacy_repository.dart';
import 'shopping_repository.dart';
import 'spaces_repository.dart';
import 'tasks_repository.dart';

/// Relógio injetável para prazos, filtros e testes sem depender da hora real (R-03).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => Env.isConfigured
      ? SupabaseAuthRepository(ref.watch(supabaseClientProvider))
      : UnconfiguredAuthRepository(),
);
final mySpacesRepositoryProvider = Provider<MySpacesRepository>(
  (ref) => SupabaseMySpacesRepository(ref.watch(supabaseClientProvider)),
);

/// Lista de espaços do utilizador; invalida-se depois de criar um.
final mySpacesProvider = FutureProvider<List<SpaceSummary>>(
  (ref) => ref.watch(mySpacesRepositoryProvider).listMine(),
);

final currentSpaceStoreProvider = Provider<CurrentSpaceStore>(
  (ref) => PrefsCurrentSpaceStore(),
);

/// Espaço escolhido, persistido por utilizador em [CurrentSpaceStore].
class CurrentSpaceNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  String? get _uid => ref.read(authRepositoryProvider).userId;
  CurrentSpaceStore get _store => ref.read(currentSpaceStoreProvider);

  /// Escolhe (ou limpa, com null) o espaço e grava-o para o utilizador atual.
  Future<void> select(String? id) async {
    state = id;
    final uid = _uid;
    if (uid == null) return;
    if (id == null) {
      await _store.clear(uid);
    } else {
      await _store.write(uid, id);
    }
  }

  /// Repõe o espaço gravado só se o utilizador ainda for membro;
  /// caso contrário apaga-o. Devolve o espaço reposto (ou null).
  Future<String?> restore() async {
    final uid = _uid;
    if (uid == null) {
      state = null;
      return null;
    }
    final saved = await _store.read(uid);
    if (saved == null) {
      state = null;
      return null;
    }
    final mine = await ref.read(mySpacesRepositoryProvider).listMine();
    if (mine.any((s) => s.id == saved)) {
      state = saved;
      return saved;
    }
    await _store.clear(uid);
    state = null;
    return null;
  }
}

final currentSpaceProvider = NotifierProvider<CurrentSpaceNotifier, String?>(
  CurrentSpaceNotifier.new,
);

/// Sair: limpa o espaço escolhido (memória e disco) antes de fechar a sessão.
Future<void> signOutAndClear(WidgetRef ref) async {
  await ref.read(currentSpaceProvider.notifier).select(null);
  await ref.read(authRepositoryProvider).signOut();
}

final spacesRepositoryProvider = Provider(
  (ref) => SpacesRepository(ref.watch(rpcClientProvider)),
);
final tasksRepositoryProvider = Provider<TasksRepository>(
  (ref) => SupabaseTasksRepository(ref.watch(supabaseClientProvider)),
);
final shoppingRepositoryProvider = Provider<ShoppingRepository>(
  (ref) => SupabaseShoppingRepository(ref.watch(supabaseClientProvider)),
);
final expensesRepositoryProvider = Provider(
  (ref) => ExpensesRepository(ref.watch(rpcClientProvider)),
);
final expenseStoreProvider = Provider<ExpenseStore>(
  (ref) => SupabaseExpenseStore(ref.watch(supabaseClientProvider)),
);
final spaceMembersRepositoryProvider = Provider<SpaceMembersRepository>(
  (ref) => SupabaseSpaceMembersRepository(ref.watch(supabaseClientProvider)),
);
final spaceInvitesRepositoryProvider = Provider<SpaceInvitesRepository>(
  (ref) => SupabaseSpaceInvitesRepository(ref.watch(supabaseClientProvider)),
);
final privacyRepositoryProvider = Provider<PrivacyRepository>(
  (ref) => SupabasePrivacyRepository(ref.watch(supabaseClientProvider)),
);
final lumaRepositoryProvider = Provider(
  (ref) => LumaRepository(ref.watch(rpcClientProvider)),
);
final lumaStoreProvider = Provider<LumaStore>(
  (ref) => SupabaseLumaStore(
    ref.watch(supabaseClientProvider),
    ref.watch(lumaRepositoryProvider),
  ),
);
final dashboardRepositoryProvider = Provider(
  (ref) => DashboardRepository(ref.watch(rpcClientProvider)),
);

/// Painel pessoal (`my_dashboard`). Sem retry automático: o ecrã tem
/// "Tentar outra vez" e puxar para atualizar.
final myDashboardProvider = FutureProvider.autoDispose
    .family<MyDashboard, String>(
      (ref, spaceId) => ref.watch(dashboardRepositoryProvider).my(spaceId),
      retry: (_, _) => null,
    );

/// Painel do espaço. Os nomes do ranking e dos saldos vêm na própria RPC
/// (`display_name`, migração 0010).
final spaceDashboardProvider = FutureProvider.autoDispose
    .family<SpaceDashboard, String>(
      (ref, spaceId) => ref.watch(dashboardRepositoryProvider).space(spaceId),
      retry: (_, _) => null,
    );

/// Lista de tarefas do espaço. Sem retry automático: o ecrã tem
/// "Tentar outra vez" e puxar para atualizar.
final tasksForSpaceProvider = FutureProvider.autoDispose
    .family<List<Task>, String>(
      (ref, spaceId) =>
          ref.watch(tasksRepositoryProvider).listForSpace(spaceId),
      retry: (_, _) => null,
    );

/// Lista de compras do espaço. Sem retry automático: o ecrã tem
/// "Tentar outra vez" e puxar para atualizar.
final shoppingForSpaceProvider = FutureProvider.autoDispose
    .family<List<ShoppingItem>, String>(
      (ref, spaceId) =>
          ref.watch(shoppingRepositoryProvider).listForSpace(spaceId),
      retry: (_, _) => null,
    );

/// Materiais de uma tarefa. Sem retry automático.
final suppliesForTaskProvider = FutureProvider.autoDispose
    .family<List<TaskSupply>, String>(
      (ref, taskId) => ref.watch(tasksRepositoryProvider).listSupplies(taskId),
      retry: (_, _) => null,
    );

/// Lista de despesas do espaço. Sem retry automático.
final expensesForSpaceProvider = FutureProvider.autoDispose
    .family<List<Expense>, String>(
      (ref, spaceId) => ref.watch(expenseStoreProvider).listForSpace(spaceId),
      retry: (_, _) => null,
    );

/// Saldo do utilizador atual neste espaço (`my_balance`).
final myBalanceProvider = FutureProvider.autoDispose.family<int, String>(
  (ref, spaceId) => ref.watch(expenseStoreProvider).myBalance(spaceId),
  retry: (_, _) => null,
);

/// Membros do espaço, para quem pagou e os participantes.
final spaceMembersForSpaceProvider = FutureProvider.autoDispose
    .family<List<SpaceMember>, String>(
      (ref, spaceId) =>
          ref.watch(spaceMembersRepositoryProvider).listForSpace(spaceId),
      retry: (_, _) => null,
    );

/// Acertos do espaço. Sem retry automático.
final settlementsForSpaceProvider = FutureProvider.autoDispose
    .family<List<Settlement>, String>(
      (ref, spaceId) =>
          ref.watch(expenseStoreProvider).listSettlements(spaceId),
      retry: (_, _) => null,
    );

/// Convites por aceitar do espaço. Só os admins os vêem (RLS).
final pendingInvitesForSpaceProvider = FutureProvider.autoDispose
    .family<List<SpaceInvite>, String>(
      (ref, spaceId) =>
          ref.watch(spaceInvitesRepositoryProvider).listPending(spaceId),
      retry: (_, _) => null,
    );

final floorplanRepositoryProvider = Provider<FloorplanRepository>(
  (ref) => SupabaseFloorplanRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(rpcClientProvider),
  ),
);

/// Planta do espaço, ou null se ainda não existir. Sem retry automático.
final floorplanForSpaceProvider = FutureProvider.autoDispose
    .family<Floorplan?, String>(
      (ref, spaceId) =>
          ref.watch(floorplanRepositoryProvider).getForSpace(spaceId),
      retry: (_, _) => null,
    );

/// Zonas da planta do espaço. Sem retry automático.
final zonesForSpaceProvider = FutureProvider.autoDispose
    .family<List<Zone>, String>(
      (ref, spaceId) =>
          ref.watch(floorplanRepositoryProvider).listZones(spaceId),
      retry: (_, _) => null,
    );

/// Modelos de planta visíveis (globais e do espaço, via RLS).
final floorplanTemplatesProvider =
    FutureProvider.autoDispose<List<FloorplanTemplate>>(
      (ref) => ref.watch(floorplanRepositoryProvider).listTemplates(),
      retry: (_, _) => null,
    );

/// Propostas da Luma no espaço. Só os admins as vêem (RLS).
final lumaProposalsForSpaceProvider = FutureProvider.autoDispose
    .family<List<LumaProposal>, String>(
      (ref, spaceId) => ref.watch(lumaStoreProvider).listProposals(spaceId),
      retry: (_, _) => null,
    );

/// Regras de tarefas do espaço. Sem retry automático.
final lumaRulesForSpaceProvider = FutureProvider.autoDispose
    .family<List<TaskRule>, String>(
      (ref, spaceId) => ref.watch(lumaStoreProvider).listRules(spaceId),
      retry: (_, _) => null,
    );

final pointsRepositoryProvider = Provider<PointsRepository>(
  (ref) => SupabasePointsRepository(ref.watch(supabaseClientProvider)),
);

/// Histórico de pontos do próprio no espaço atual. Sem retry automático.
final myPointsEventsProvider = FutureProvider.autoDispose
    .family<List<PointsEvent>, String>(
      (ref, spaceId) => ref.watch(pointsRepositoryProvider).listMine(spaceId),
      retry: (_, _) => null,
    );

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => SupabaseAccountRepository(ref.watch(supabaseClientProvider)),
);

/// Nome de apresentação do utilizador atual. Sem retry automático.
final myDisplayNameProvider = FutureProvider.autoDispose<String>(
  (ref) => ref.watch(accountRepositoryProvider).getMyDisplayName(),
  retry: (_, _) => null,
);
