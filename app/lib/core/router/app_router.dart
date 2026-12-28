import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/providers.dart';
import '../../data/repositories/space_invites_repository.dart';
import '../../features/account/account_screen.dart';
import '../../features/auth/auth_screen.dart';
import '../../features/auth/reset_password_screen.dart';
import '../../features/avatars/avatars_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/expenses/expenses_screen.dart';
import '../../features/floorplan/decoration/decoration_editor_screen.dart';
import '../../features/floorplan/floorplan_screen.dart';
import '../../features/luma/luma_screen.dart';
import '../../features/members/members_screen.dart';
import '../../features/points/points_screen.dart';
import '../../features/privacy/privacy_screen.dart';
import '../../features/shopping/shopping_screen.dart';
import '../../features/space_life/animals_screen.dart';
import '../../features/space_life/children_screen.dart';
import '../../features/space_life/edition_screens.dart';
import '../../features/space_life/goals_screen.dart';
import '../../features/space_life/space_avatar_screen.dart';
import '../../features/space_life/space_home_screen.dart';
import '../../features/spaces/invite_screen.dart';
import '../../features/spaces/spaces_screen.dart';
import '../../features/startup/startup_screen.dart';
import '../../features/tasks/tasks_screen.dart';
import '../config/auth_redirect.dart';
import '../theme/lumina_auth_theme.dart';
import 'exit_guard.dart';

class AppRoutes {
  const AppRoutes._();

  /// Endereço do site e regresso dos links de email: não tem ecrã próprio.
  static const root = '/';
  static const start = '/start';
  static const auth = '/auth';
  static const resetPassword = '/reset-password';
  static const spaces = '/spaces';
  static const members = '/members';
  static const invite = '/invite';
  static const floorplan = '/floorplan';

  /// Editor da decoração de uma divisão, por cima da planta.
  static String customizeZone(String zoneId) =>
      '$floorplan/personalizar/$zoneId';
  static const tasks = '/tasks';
  static const shopping = '/shopping';
  static const expenses = '/expenses';
  static const dashboard = '/dashboard';
  static const luma = '/luma';
  static const privacy = '/privacy';
  static const points = '/points';
  static const account = '/account';
  static const avatars = '$account/avatares';

  /// Editor do meu avatar.
  static const myAvatar = '$avatars/eu';

  /// Editor de um dos meus animais.
  static String animalAvatar(String id) => '$avatars/animal/$id';

  /// O que o espaço faz em conjunto e as configurações dele.
  static const spaceHome = '/espaco';
  static const spaceGoals = '$spaceHome/objetivos';
  static const spaceAnimals = '$spaceHome/animais';
  static const spaceChildren = '$spaceHome/criancas';
  static const editionInvite = '$spaceHome/convite-edicao';
  static String spaceAnimalAvatar(String id) => '$spaceAnimals/$id/avatar';
  static String spaceChildAvatar(String id) => '$spaceChildren/$id/avatar';

  /// Resgatar um código da Edição Especial.
  static const redeemCode = '$spaces/codigo';

  /// Rotas retiradas da 1.0 (ADR-032 e ADR-033): redirecionadas para o fluxo normal.
  static const removedV1 = {'/onboarding', '/admin-panel'};

  static const public = {auth};
}

/// Redirect puro (testável): sem sessão só se veem rotas públicas
/// (incluindo `/invite/:token`). Com sessão, `/auth` volta ao convite
/// se vier `?from=/invite/...`, senão vai para o arranque.
/// Rotas removidas da 1.0 (`/onboarding` e `/admin-panel`) redirecionam
/// para `/auth` (sem sessão) ou `/start` (com sessão).
/// O deep link `pt.indole.lumina://invite/<código>` reescreve-se
/// para `/invite/<código>`.
String? authRedirect({
  required bool loggedIn,
  required String location,
  Uri? uri,
  bool isPasswordRecovery = false,
}) {
  if (isPasswordRecovery && location != AppRoutes.resetPassword) {
    return AppRoutes.resetPassword;
  }
  final resolved = inviteRouteFromUri(uri ?? Uri(path: location));
  if (resolved != null) {
    final currentPath = (uri ?? Uri(path: location)).path;
    if (currentPath != resolved) return resolved;
    return null;
  }
  if (location == AppRoutes.root || AppRoutes.removedV1.contains(location)) {
    return loggedIn ? AppRoutes.start : AppRoutes.auth;
  }
  final isPublic = AppRoutes.public.contains(location);
  if (!loggedIn && !isPublic) return AppRoutes.auth;
  if (loggedIn && location == AppRoutes.auth) {
    return inviteRouteFromLocation(uri?.queryParameters['from']) ??
        AppRoutes.start;
  }
  return null;
}

GoRouter buildRouter({
  required bool Function() isLoggedIn,
  bool Function()? isPasswordRecovery,
  String? initial,
  Listenable? refreshListenable,
}) => GoRouter(
  initialLocation: initial ?? AppRoutes.start,
  refreshListenable: refreshListenable,
  // Um endereço que não existe volta ao arranque.
  onException: (_, _, router) => router.go(AppRoutes.start),
  redirect: (_, state) => authRedirect(
    loggedIn: isLoggedIn(),
    location: state.matchedLocation,
    uri: state.uri,
    isPasswordRecovery: isPasswordRecovery?.call() ?? false,
  ),
  routes: [
    GoRoute(path: AppRoutes.start, builder: (_, _) => const StartupScreen()),
    GoRoute(
      path: AppRoutes.auth,
      builder: (_, _) => const LuminaAuthTheme(child: AuthScreen()),
    ),
    GoRoute(
      path: AppRoutes.resetPassword,
      builder: (_, _) => const LuminaAuthTheme(child: ResetPasswordScreen()),
    ),
    GoRoute(
      path: AppRoutes.spaces,
      builder: (_, _) => const SpacesScreen(),
      routes: [
        GoRoute(path: 'codigo', builder: (_, _) => const RedeemCodeScreen()),
      ],
    ),
    GoRoute(
      path: AppRoutes.spaceHome,
      builder: (_, _) => const SpaceHomeScreen(),
      routes: [
        GoRoute(path: 'objetivos', builder: (_, _) => const GoalsScreen()),
        GoRoute(
          path: 'animais',
          builder: (_, _) => const SpaceAnimalsScreen(),
          routes: [
            GoRoute(
              path: ':id/avatar',
              builder: (_, state) => SpaceAvatarScreen(
                kind: SpaceAvatarKind.animal,
                id: state.pathParameters['id']!,
                listRoute: AppRoutes.spaceAnimals,
              ),
              onExit: (context, _) => askExitGuard(context),
            ),
          ],
        ),
        GoRoute(
          path: 'criancas',
          builder: (_, _) => const ChildrenScreen(),
          routes: [
            GoRoute(
              path: ':id/avatar',
              builder: (_, state) => SpaceAvatarScreen(
                kind: SpaceAvatarKind.child,
                id: state.pathParameters['id']!,
                listRoute: AppRoutes.spaceChildren,
              ),
              onExit: (context, _) => askExitGuard(context),
            ),
          ],
        ),
        GoRoute(
          path: 'convite-edicao',
          builder: (_, _) => const EditionInviteScreen(),
        ),
      ],
    ),
    GoRoute(
      path: '${AppRoutes.invite}/:token',
      builder: (_, state) =>
          InviteScreen(token: state.pathParameters['token'] ?? ''),
    ),
    GoRoute(path: AppRoutes.members, builder: (_, _) => const MembersScreen()),
    GoRoute(
      path: AppRoutes.floorplan,
      builder: (_, _) => const FloorplanScreen(),
      routes: [
        GoRoute(
          path: 'personalizar/:zoneId',
          builder: (_, state) =>
              DecorationEditorScreen(zoneId: state.pathParameters['zoneId']!),
          onExit: (context, _) => askExitGuard(context),
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.tasks,
      builder: (_, state) => TasksScreen(
        initialFilter: tasksFilterFromQuery(
          state.uri.queryParameters['filter'],
        ),
        initialMine: mineFromQuery(state.uri.queryParameters['mine']),
      ),
    ),
    GoRoute(
      path: AppRoutes.shopping,
      builder: (_, state) => ShoppingScreen(
        initialFilter: shoppingFilterFromQuery(
          state.uri.queryParameters['filter'],
        ),
        initialMine: mineFromQuery(state.uri.queryParameters['mine']),
      ),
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
    GoRoute(path: AppRoutes.points, builder: (_, _) => const PointsScreen()),
    GoRoute(
      path: AppRoutes.account,
      builder: (_, _) => const AccountScreen(),
      routes: [
        GoRoute(
          path: 'avatares',
          builder: (_, _) => const AvatarsScreen(),
          routes: [
            GoRoute(
              path: 'eu',
              builder: (_, _) => const AvatarEditorScreen(),
              onExit: (context, _) => askExitGuard(context),
            ),
            GoRoute(
              path: 'animal/:id',
              builder: (_, state) =>
                  AvatarEditorScreen(animalId: state.pathParameters['id']),
              onExit: (context, _) => askExitGuard(context),
            ),
          ],
        ),
      ],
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

/// Ligações com que o telemóvel abre a app. Vazio por omissão (Web e testes):
/// o `main` troca-o pelas ligações reais.
final deepLinksProvider = Provider<Stream<Uri>>((_) => const Stream.empty());

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  final refresh = StreamListenable(auth.authChanges());
  ref.onDispose(refresh.dispose);
  final router = buildRouter(
    isLoggedIn: () => auth.isSignedIn,
    isPasswordRecovery: () => auth.isPasswordRecovery,
    refreshListenable: refresh,
  );
  // O Supabase só trata das ligações de entrada (`login-callback`). As de
  // convite têm de ser levadas daqui ao ecrã do convite.
  final links = ref.watch(deepLinksProvider).listen((uri) {
    final invite = uri.scheme == kAppId ? inviteRouteFromUri(uri) : null;
    if (invite != null) router.go(invite);
  }, onError: (_) {});
  ref.onDispose(links.cancel);
  return router;
});
