import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../../features/auth/auth_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/spaces/spaces_screen.dart';
import '../../features/members/members_screen.dart';
import '../../features/floorplan/floorplan_screen.dart';
import '../../features/tasks/tasks_screen.dart';
import '../../features/shopping/shopping_screen.dart';
import '../../features/expenses/expenses_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/luma/luma_screen.dart';
import '../../features/admin_panel/admin_panel_screen.dart';

class AppRoutes {
  const AppRoutes._();
  static const auth = '/auth';
  static const onboarding = '/onboarding';
  static const spaces = '/spaces';
  static const members = '/members';
  static const floorplan = '/floorplan';
  static const tasks = '/tasks';
  static const shopping = '/shopping';
  static const expenses = '/expenses';
  static const dashboard = '/dashboard';
  static const luma = '/luma';
  static const adminPanel = '/admin-panel';

  static const public = {auth, onboarding};
}

/// Redirect puro (testável): sem sessão só se veem rotas públicas;
/// com sessão, /auth manda para o painel.
String? authRedirect({required bool loggedIn, required String location}) {
  final isPublic = AppRoutes.public.contains(location);
  if (!loggedIn && !isPublic) return AppRoutes.auth;
  if (loggedIn && location == AppRoutes.auth) return AppRoutes.dashboard;
  return null;
}

GoRouter buildRouter({
  required bool Function() isLoggedIn,
  String? initial,
}) => GoRouter(
  initialLocation: initial ?? AppRoutes.dashboard,
  redirect: (_, state) =>
      authRedirect(loggedIn: isLoggedIn(), location: state.matchedLocation),
  routes: [
    GoRoute(path: AppRoutes.auth, builder: (_, _) => const AuthScreen()),
    GoRoute(
      path: AppRoutes.onboarding,
      builder: (_, _) => const OnboardingScreen(),
    ),
    GoRoute(path: AppRoutes.spaces, builder: (_, _) => const SpacesScreen()),
    GoRoute(path: AppRoutes.members, builder: (_, _) => const MembersScreen()),
    GoRoute(
      path: AppRoutes.floorplan,
      builder: (_, _) => const FloorplanScreen(),
    ),
    GoRoute(path: AppRoutes.tasks, builder: (_, _) => const TasksScreen()),
    GoRoute(
      path: AppRoutes.shopping,
      builder: (_, _) => const ShoppingScreen(),
    ),
    GoRoute(
      path: AppRoutes.expenses,
      builder: (_, _) => const ExpensesScreen(),
    ),
    GoRoute(
      path: AppRoutes.dashboard,
      builder: (_, _) => const DashboardScreen(),
    ),
    GoRoute(path: AppRoutes.luma, builder: (_, _) => const LumaScreen()),
    GoRoute(
      path: AppRoutes.adminPanel,
      builder: (_, _) => const AdminPanelScreen(),
    ),
  ],
);

final routerProvider = Provider<GoRouter>(
  (ref) => buildRouter(
    isLoggedIn: () =>
        Env.isConfigured &&
        Supabase.instance.client.auth.currentSession != null,
  ),
);
