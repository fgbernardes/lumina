import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/core/theme/lumina_widgets.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/dashboard.dart';
import 'package:lumina/features/dashboard/dashboard_screen.dart';
import 'package:lumina/shared/widgets/lumina_shell.dart';

import 'fakes.dart';

void main() {
  group('Componentes do design system Lumina', () {
    testWidgets('LuminaLogo renderiza variantes com etiqueta semântica', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: LuminaTheme.light(),
          home: const Scaffold(
            body: Column(
              children: [
                LuminaLogo(variant: LuminaLogoVariant.symbol, height: 28),
                LuminaLogo(variant: LuminaLogoVariant.horizontal, height: 32),
                LuminaLogo(variant: LuminaLogoVariant.full, height: 48),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(LuminaLogo), findsNWidgets(3));
      expect(find.bySemanticsLabel('Lumina'), findsNWidgets(3));
    });

    testWidgets('LuminaStatusBadge mostra sempre ícone e texto (WCAG 2.2 AA)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: LuminaTheme.light(),
          home: const Scaffold(
            body: Column(
              children: [
                LuminaStatusBadge(
                  label: 'Concluída',
                  icon: Icons.check_circle_outline,
                  tone: LuminaBadgeTone.success,
                ),
                LuminaStatusBadge(
                  label: 'Em atraso',
                  icon: Icons.warning_amber_rounded,
                  tone: LuminaBadgeTone.error,
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Concluída'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      expect(find.text('Em atraso'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    });

    testWidgets('LuminaEmptyState apresenta título, subtítulo e ações', (
      tester,
    ) async {
      var primaryTapped = false;
      var secondaryTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: LuminaTheme.light(),
          home: Scaffold(
            body: LuminaEmptyState(
              showLogo: true,
              title: 'Ainda não tens espaços',
              subtitle: 'Cria o primeiro ou aceita um convite.',
              actionLabel: 'Criar espaço',
              onAction: () => primaryTapped = true,
              secondaryActionLabel: 'Aceitar convite',
              onSecondaryAction: () => secondaryTapped = true,
            ),
          ),
        ),
      );
      expect(find.text('Ainda não tens espaços'), findsOneWidget);
      expect(
        find.text('Cria o primeiro ou aceita um convite.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Criar espaço'));
      await tester.tap(find.text('Aceitar convite'));
      expect(primaryTapped, isTrue);
      expect(secondaryTapped, isTrue);
    });

    testWidgets('LuminaProgressBar e LuminaLumaBanner renderizam limpos', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: LuminaTheme.light(),
          home: const Scaffold(
            body: Column(
              children: [
                LuminaProgressBar(
                  completed: 1,
                  total: 3,
                  label: '1 de 3 tarefas concluídas',
                ),
                LuminaLumaBanner(message: 'Começa pela lista de compras.'),
              ],
            ),
          ),
        ),
      );
      expect(find.text('1 de 3 tarefas concluídas'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('Luma'), findsOneWidget);
      expect(find.text('Começa pela lista de compras.'), findsOneWidget);
    });
  });

  group('Shell responsiva LuminaScaffold', () {
    testWidgets('mostra NavigationBar em ecrã estreito (mobile)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(FakeAuth(signedIn: true)),
            mySpacesRepositoryProvider.overrideWithValue(FakeSpaces([casa])),
          ],
          child: localized(
            child: const LuminaScaffold(
              title: 'Tarefas',
              currentRoute: AppRoutes.tasks,
              body: Center(child: Text('Conteúdo')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lumina-nav-bar')), findsOneWidget);
      expect(find.byKey(const Key('lumina-nav-rail')), findsNothing);
    });

    testWidgets('mostra NavigationRail em ecrã largo (Web desktop)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(FakeAuth(signedIn: true)),
            mySpacesRepositoryProvider.overrideWithValue(FakeSpaces([casa])),
          ],
          child: localized(
            child: const LuminaScaffold(
              title: 'Tarefas',
              currentRoute: AppRoutes.tasks,
              body: Center(child: Text('Conteúdo')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lumina-nav-rail')), findsOneWidget);
      expect(find.byKey(const Key('lumina-nav-bar')), findsNothing);
    });
  });

  group('ADR-031 visibilidade de saldos na UI', () {
    testWidgets('esconde saldos do espaço quando balances é null', (
      tester,
    ) async {
      final dash = SpaceDashboard.fromJson(const {
        'zones': <Map<String, dynamic>>[],
        'shopping_needed': 0,
        'points_total': null,
        'ranking': <Map<String, dynamic>>[],
        'balances': null,
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(FakeAuth(signedIn: true)),
            spaceDashboardProvider('s1').overrideWith((_) async => dash),
          ],
          child: localized(
            child: const Scaffold(body: SpaceDashboardPanel(spaceId: 's1')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('balances')), findsNothing);
    });

    testWidgets('mostra saldos do espaço com badge quando balances existe', (
      tester,
    ) async {
      final dash = SpaceDashboard.fromJson(const {
        'zones': <Map<String, dynamic>>[],
        'shopping_needed': 1,
        'points_total': 30,
        'ranking': <Map<String, dynamic>>[],
        'balances': [
          {'user_id': 'u1', 'display_name': 'Rita', 'cents': 300},
          {'user_id': 'u2', 'display_name': 'Tomás', 'cents': -300},
        ],
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(FakeAuth(signedIn: true)),
            spaceDashboardProvider('s1').overrideWith((_) async => dash),
          ],
          child: localized(
            child: const Scaffold(body: SpaceDashboardPanel(spaceId: 's1')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('balances')), findsOneWidget);
      expect(find.byKey(const Key('balance-u1')), findsOneWidget);
      expect(find.byKey(const Key('balance-u2')), findsOneWidget);
    });
  });
}
