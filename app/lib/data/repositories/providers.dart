import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../domain/models/space.dart';
import '../supabase_client.dart';
import 'auth_repository.dart';
import 'dashboard_repository.dart';
import 'expenses_repository.dart';
import 'luma_repository.dart';
import 'my_spaces_repository.dart';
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

/// Espaço escolhido (em memória nesta fase).
class CurrentSpaceNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String? id) => state = id;
}

final currentSpaceProvider = NotifierProvider<CurrentSpaceNotifier, String?>(
  CurrentSpaceNotifier.new,
);

final spacesRepositoryProvider = Provider(
  (ref) => SpacesRepository(ref.watch(rpcClientProvider)),
);
final tasksRepositoryProvider = Provider(
  (ref) => TasksRepository(ref.watch(rpcClientProvider)),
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
