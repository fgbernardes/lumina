import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../supabase_client.dart';
import 'dashboard_repository.dart';
import 'expenses_repository.dart';
import 'luma_repository.dart';
import 'spaces_repository.dart';
import 'tasks_repository.dart';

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
