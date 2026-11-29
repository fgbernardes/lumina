import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../domain/models/dashboard.dart';
import '../../domain/models/space.dart';
import '../../domain/models/shopping_item.dart';
import '../../domain/models/task.dart';
import '../../domain/models/task_supply.dart';
import '../supabase_client.dart';
import 'auth_repository.dart';
import 'current_space_store.dart';
import 'dashboard_repository.dart';
import 'expenses_repository.dart';
import 'luma_repository.dart';
import 'my_spaces_repository.dart';
import 'shopping_repository.dart';
import 'spaces_repository.dart';
import 'tasks_repository.dart';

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
    if (saved == null) return state;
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
final lumaRepositoryProvider = Provider(
  (ref) => LumaRepository(ref.watch(rpcClientProvider)),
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
