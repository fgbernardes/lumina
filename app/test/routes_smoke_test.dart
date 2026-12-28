import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space.dart';
import 'package:lumina/domain/models/space_member.dart';

import 'fakes.dart';

void main() {
  group('R-51: teste de fumo de todas as rotas de AppRoutes', () {
    testWidgets('abre todas as rotas públicas e autenticadas sem exceções', (
      tester,
    ) async {
      final members = [
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Filipe',
        ),
      ];
      final spaces = [
        const SpaceSummary(
          id: 's1',
          name: 'Casa Graça',
          kind: SpaceKind.house,
          role: SpaceRole.admin,
        ),
      ];

      // 1. Rota pública /auth (sem sessão)
      {
        final router = buildRouter(
          isLoggedIn: () => false,
          initial: AppRoutes.auth,
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          scoped(
            MaterialApp.router(
              locale: const Locale('pt', 'PT'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              theme: LuminaTheme.light(),
              routerConfig: router,
            ),
            auth: FakeAuth(signedIn: false),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // 2. Todas as rotas com sessão falsa autenticada
      final authedRoutes = [
        AppRoutes.start,
        AppRoutes.resetPassword,
        AppRoutes.spaces,
        '${AppRoutes.invite}/abcd1234efgh5678',
        AppRoutes.members,
        AppRoutes.floorplan,
        AppRoutes.tasks,
        AppRoutes.shopping,
        AppRoutes.expenses,
        AppRoutes.dashboard,
        AppRoutes.luma,
        AppRoutes.privacy,
        AppRoutes.points,
        AppRoutes.account,
        AppRoutes.avatars,
        AppRoutes.myAvatar,
        AppRoutes.animalAvatar('a1'),
        AppRoutes.spaceHome,
        AppRoutes.spaceGoals,
        AppRoutes.spaceAnimals,
        AppRoutes.spaceAnimalAvatar('a1'),
        AppRoutes.spaceChildren,
        AppRoutes.spaceChildAvatar('c1'),
        AppRoutes.editionInvite,
        AppRoutes.redeemCode,
      ];

      final router = buildRouter(
        isLoggedIn: () => true,
        initial: AppRoutes.dashboard,
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        KeyedSubtree(
          key: UniqueKey(),
          child: scoped(
            MaterialApp.router(
              locale: const Locale('pt', 'PT'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              theme: LuminaTheme.light(),
              routerConfig: router,
            ),
            auth: FakeAuth(signedIn: true),
            spaces: FakeSpaces(spaces),
            members: FakeSpaceMembers(members),
          ),
        ),
      );
      final c = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      await c.read(currentSpaceProvider.notifier).select('s1');
      await tester.pumpAndSettle();

      for (final route in authedRoutes) {
        router.go(route);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          tester.takeException(),
          isNull,
          reason: 'Exceção ao abrir a rota $route',
        );
      }
    });
  });
}
