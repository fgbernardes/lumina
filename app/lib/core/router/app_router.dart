import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/providers.dart';
import '../../data/repositories/space_invites_repository.dart';
import '../../features/auth/auth_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/spaces/spaces_screen.dart';
import '../../features/startup/startup_screen.dart';
import '../../features/members/members_screen.dart';
import '../../features/spaces/invite_screen.dart';
import '../../features/floorplan/floorplan_screen.dart';
import '../../features/tasks/tasks_screen.dart';
import '../../features/shopping/shopping_screen.dart';
import '../../features/expenses/expenses_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/luma/luma_screen.dart';
import '../../features/privacy/privacy_screen.dart';
import '../../features/admin_panel/admin_panel_screen.dart';

class AppRoutes {
  const AppRoutes._();
  static const start = '/start';
  static const auth = '/auth';
  static const onboarding = '/onboarding';
  static const spaces = '/spaces';
  static const members = '/members';
  static const invite = '/invite';
  static const floorplan = '/floorplan';
  static const tasks = '/tasks';
  static const shopping = '/shopping';
  static const expenses = '/expenses';
  static const dashboard = '/dashboard';
  static const luma = '/luma';
  static const privacy = '/privacy';
  static const adminPanel = '/admin-panel';

  static const public = {auth, onboarding};
}

/// Redirect puro (testável): sem sessão só se veem rotas públicas
/// (incluindo `/invite/:token`). Com sessão, `/auth` volta ao convite
/// se vier `?from=/invite/...`, senão vai para o arranque.
/// O deep link `com.culturagratis.lumina://invite/<código>` reescreve-se
/// para `/invite/<código>`.
String? authRedirect({
  required bool loggedIn,
  required String location,
  Uri? uri,
}) {
  final resolved = inviteRouteFromUri(uri ?? Uri(path: location));
  if (resolved != null) {
    final currentPath = (uri ?? Uri(path: location)).path;
    if (currentPath != resolved) return resolved;
    return null;
  }
  final isPublic = AppRoutes.public.contains(location);
  if (!loggedIn && !isPublic) return AppRoutes.auth;
  if (loggedIn && location == AppRoutes.auth) {
    final from = uri?.queryParameters['from'];
    if (from != null && isInviteLocation(from)) return from;
    return AppRoutes.start;
  }
  return null;
}

GoRouter buildRouter({
  required bool Function() isLoggedIn,
  String? initial,
  Listenable? refreshListenable,
}) => GoRouter(
  initialLocation: initial ?? AppRoutes.start,
  refreshListenable: refreshListenable,
  redirect: (_, state) => authRedirect(
    loggedIn: isLoggedIn(),
    location: state.matchedLocation,
    uri: state.uri,
  ),
  routes: [
    GoRoute(path: AppRoutes.start, builder: (_, _) => const StartupScreen()),
    GoRoute(path: AppRoutes.auth, builder: (_, _) => const AuthScreen()),
    GoRoute(
      path: AppRoutes.onboarding,
      builder: (_, _) => const OnboardingScreen(),
    ),
    GoRoute(path: AppRoutes.spaces, builder: (_, _) => const SpacesScreen()),
    GoRoute(
      path: '${AppRoutes.invite}/:token',
      builder: (_, state) =>
          InviteScreen(token: state.pathParameters['token'] ?? ''),
    ),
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
    GoRoute(path: AppRoutes.privacy, builder: (_, _) => const PrivacyScreen()),
    GoRoute(
      path: AppRoutes.adminPanel,
      builder: (_, _) => const AdminPanelScreen(),
    ),
  ],
);

/// Notifica o router sempre que a sessão muda (login, logout, refresh).
class StreamListenable extends ChangeNotifier {
  StreamListenable(Stream<void> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }
  late final StreamSubscription<void> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  final refresh = StreamListenable(auth.authChanges());
  ref.onDispose(refresh.dispose);
  return buildRouter(
    isLoggedIn: () => auth.isSignedIn,
    refreshListenable: refresh,
  );
});
