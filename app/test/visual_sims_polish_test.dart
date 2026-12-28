import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/theme/lumina_palette.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/core/theme/lumina_tokens.dart';
import 'package:lumina/core/theme/lumina_widgets.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:lumina/domain/models/floorplan.dart';
import 'package:lumina/domain/models/space_invite.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/features/auth/auth_screen.dart';
import 'package:lumina/features/dashboard/dashboard_screen.dart';
import 'package:lumina/features/expenses/expenses_screen.dart';
import 'package:lumina/features/luma/luma_screen.dart';
import 'package:lumina/features/floorplan/floorplan_screen.dart';
import 'package:lumina/features/members/members_screen.dart';
import 'package:lumina/features/privacy/privacy_screen.dart';
import 'package:lumina/shared/widgets/lumina_illustrations.dart';

import 'fakes.dart';

double _channel(int c) {
  final v = c / 255.0;
  return v <= 0.03928
      ? v / 12.92
      : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
}

double _luminance(Color c) {
  final r = (c.r * 255.0).round();
  final g = (c.g * 255.0).round();
  final b = (c.b * 255.0).round();
  return 0.2126 * _channel(r) + 0.7152 * _channel(g) + 0.0722 * _channel(b);
}

double _contrast(Color a, Color b) {
  final l1 = _luminance(a);
  final l2 = _luminance(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

void main() {
  group('Paleta oficial e contraste WCAG 2.2 AA (claro e escuro)', () {
    test(
      'tema claro usa Verde profundo nos sublinhados e indicadores ativos',
      () {
        final light = LuminaTheme.light(LuminaColorTheme.verdeAgua);
        expect(light.tabBarTheme.indicatorColor, LuminaTokens.verdeProfundo);
        expect(light.navigationBarTheme.backgroundColor, LuminaTokens.marfim);
        expect(
          light.navigationBarTheme.indicatorColor,
          LuminaTokens.verdeProfundo,
        );
        expect(
          _contrast(LuminaTokens.verdeProfundo, LuminaTokens.marfim),
          greaterThanOrEqualTo(4.5),
        );
        // Verde Lumina sobre Marfim falha WCAG AA e nunca deve ser indicador ativo claro
        expect(
          _contrast(LuminaTokens.turquesa, LuminaTokens.marfim),
          lessThan(3.0),
        );
      },
    );

    test('tema escuro uniformizado em Azul petroleo, Marfim, Verde Lumina e Lavanda', () {
      final dark = LuminaTheme.dark(LuminaColorTheme.verdeAgua);
      expect(dark.scaffoldBackgroundColor, LuminaTokens.azulPetroleo);
      expect(dark.colorScheme.onSurface, LuminaTokens.marfim);
      expect(dark.tabBarTheme.indicatorColor, LuminaTokens.turquesa);
      expect(LuminaTokens.focoEscuro, LuminaTokens.lavanda);

      // Botoes primarios escuros: Verde profundo com texto e contorno Marfim
      final btnBg = dark.filledButtonTheme.style?.backgroundColor?.resolve({});
      final btnFg = dark.filledButtonTheme.style?.foregroundColor?.resolve({});
      final btnSide = dark.filledButtonTheme.style?.side?.resolve({});
      expect(btnBg, LuminaTokens.verdeProfundo);
      expect(btnFg, LuminaTokens.marfim);
      expect(btnSide?.color, LuminaTokens.marfim);

      final pairs = <(String, Color, Color)>[
        (
          'Marfim sobre Azul petroleo',
          LuminaTokens.marfim,
          LuminaTokens.azulPetroleo,
        ),
        (
          'Verde Lumina sobre Azul petroleo',
          LuminaTokens.turquesa,
          LuminaTokens.azulPetroleo,
        ),
        (
          'Azul petroleo sobre Lavanda (Em curso)',
          LuminaTokens.azulPetroleo,
          LuminaTokens.lavanda,
        ),
        (
          'Azul petroleo sobre Ambar (Pontos)',
          LuminaTokens.azulPetroleo,
          LuminaTokens.ambar,
        ),
        (
          'Marfim sobre Verde profundo (Botao escuro)',
          LuminaTokens.marfim,
          LuminaTokens.verdeProfundo,
        ),
        (
          'Lavanda foco sobre superficie escura',
          LuminaTokens.lavanda,
          LuminaTokens.escuroSuperficie,
        ),
      ];
      for (final (label, fg, bg) in pairs) {
        final ratio = _contrast(fg, bg);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$label teve contraste ${ratio.toStringAsFixed(2)}:1',
        );
      }
    });

    test('pictogramas diferenciam casa e garagem', () {
      expect(
        spaceKindIcon(SpaceKind.house),
        isNot(equals(spaceKindIcon(SpaceKind.garage))),
      );
      expect(
        spaceKindIcon(SpaceKind.garage),
        isNot(equals(spaceKindIcon(SpaceKind.warehouse))),
      );
    });
  });

  group('Ajustes visuais Rondas 1 a 3', () {
    testWidgets('Despesas nao duplica o simbolo de euro no montante', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final expense = Expense(
        id: 'e1',
        spaceId: 's1',
        title: 'Supermercado',
        amountCents: 4500,
        currency: 'EUR',
        paidBy: 'u1',
        split: SplitMethod.equal,
        spentAt: DateTime(2026, 12, 26),
        createdBy: 'u1',
        createdAt: DateTime.utc(2026, 12, 26),
      );

      await tester.pumpWidget(
        scoped(
          localized(child: const ExpensesScreen()),
          auth: FakeAuth(signedIn: true),
          expenses: FakeExpenseStore(items: [expense]),
        ),
      );
      final c = ProviderScope.containerOf(
        tester.element(find.byType(ExpensesScreen)),
      );
      await c.read(currentSpaceProvider.notifier).select('s1');
      await tester.pumpAndSettle();

      final amountBadge = find.byKey(const Key('expenses-amount-e1'));
      expect(amountBadge, findsOneWidget);
      expect(
        find.descendant(of: amountBadge, matching: find.byIcon(Icons.euro)),
        findsNothing,
      );
      final textWidget = tester.widget<Text>(
        find.descendant(of: amountBadge, matching: find.byType(Text)),
      );
      expect(textWidget.data, contains('€'));
      expect('€'.allMatches(textWidget.data ?? '').length, 1);
      expect(find.text('Supermercado'), findsOneWidget);
    });

    testWidgets(
      'Membros apresenta cartoes individuais com avatar circular em Lavanda',
      (tester) async {
        const members = [
          SpaceMember(
            userId: 'u1',
            role: SpaceRole.admin,
            relationship: 'owner',
            canSeeExpenses: true,
            canSeeOthersTasks: true,
            showInRanking: true,
            displayName: 'Filipe Bernardes',
          ),
          SpaceMember(
            userId: 'u2',
            role: SpaceRole.member,
            canSeeExpenses: true,
            canSeeOthersTasks: false,
            showInRanking: true,
            displayName: 'Ana Silva',
          ),
        ];

        await tester.pumpWidget(
          scoped(
            localized(child: const MembersScreen()),
            auth: FakeAuth(signedIn: true),
            members: FakeSpaceMembers(members),
          ),
        );
        final c = ProviderScope.containerOf(
          tester.element(find.byType(MembersScreen)),
        );
        await c.read(currentSpaceProvider.notifier).select('s1');
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('members-card-u1')), findsOneWidget);
        expect(find.byKey(const Key('members-card-u2')), findsOneWidget);
        expect(find.byType(LuminaMemberAvatar), findsNWidgets(2));
        expect(
          LuminaAvatarPalette.forKey('u1').bg,
          isNot(LuminaAvatarPalette.forKey('u2').bg),
        );
        expect(find.text('Pontos'), findsNWidgets(2));
      },
    );

    testWidgets(
      'Planta usa quatro cantos de selecao e visto apenas em Em dia',
      (tester) async {
        final plan = Floorplan(
          id: 'fp1',
          spaceId: 's1',
          gridCols: 6,
          gridRows: 4,
        );
        final zones = [
          Zone(
            id: 'z-coz',
            floorplanId: 'fp1',
            spaceId: 's1',
            name: 'Cozinha',
            kind: ZoneKind.kitchen,
            x: 0,
            y: 0,
            width: 3,
            height: 2,
            sortOrder: 0,
          ),
          Zone(
            id: 'z-sala',
            floorplanId: 'fp1',
            spaceId: 's1',
            name: 'Sala',
            kind: ZoneKind.livingRoom,
            x: 3,
            y: 0,
            width: 3,
            height: 2,
            sortOrder: 1,
          ),
        ];
        final openTaskInKitchen = Task(
          id: 't1',
          spaceId: 's1',
          zoneId: 'z-coz',
          title: 'Limpar fogao',
          status: TaskStatus.todo,
          points: 10,
          createdAt: DateTime.utc(2026, 12, 26),
        );

        await tester.pumpWidget(
          scoped(
            localized(child: const FloorplanScreen()),
            auth: FakeAuth(signedIn: true),
            floorplan: FakeFloorplan(plan: plan, zones: zones),
            tasks: FakeTasks([openTaskInKitchen]),
          ),
        );
        final c = ProviderScope.containerOf(
          tester.element(find.byType(FloorplanScreen)),
        );
        await c.read(currentSpaceProvider.notifier).select('s1');
        await tester.pumpAndSettle();

        // Selecao usa 4 cantos (corner brackets), nao visto
        expect(
          find.byKey(const Key('floorplan-selection-brackets')),
          findsOneWidget,
        );
        // Cozinha tem tarefa aberta (nao tem visto Em dia), Sala esta Em dia (tem visto)
        expect(find.byKey(const Key('floorplan-zone-ok-z-coz')), findsNothing);
        expect(
          find.byKey(const Key('floorplan-zone-ok-z-sala')),
          findsOneWidget,
        );
        // Moveis desenhados na planta e nas miniaturas
        expect(find.byType(LuminaZoneFurniture), findsWidgets);
      },
    );

    testWidgets('Entrada mostra ilustracao de acolhimento da Luma', (
      tester,
    ) async {
      await tester.pumpWidget(
        scoped(
          localized(child: const AuthScreen(isConfiguredOverride: false)),
          auth: FakeAuth(signedIn: false),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('auth-luma-welcome-illustration')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('auth-config-banner')), findsOneWidget);
    });

    testWidgets('Privacidade estrutura os 4 assuntos com subtitulos', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(child: localized(child: const PrivacyScreen())),
      );
      await tester.pumpAndSettle();
      expect(find.text('Onde ficam os teus dados'), findsOneWidget);
      expect(find.text('Isolamento por espaço'), findsOneWidget);
      expect(find.text('Cifra e acesso técnico'), findsOneWidget);
      expect(find.text('Exportação e controlo'), findsOneWidget);
    });

    testWidgets(
      'Despesas nao usa FloatingActionButton e integra criar no cartao de topo',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          scoped(
            localized(child: const ExpensesScreen()),
            auth: FakeAuth(signedIn: true),
            expenses: FakeExpenseStore(),
          ),
        );
        final c = ProviderScope.containerOf(
          tester.element(find.byType(ExpensesScreen)),
        );
        await c.read(currentSpaceProvider.notifier).select('s1');
        await tester.pumpAndSettle();

        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.byKey(const Key('expenses-create')), findsOneWidget);
      },
    );

    testWidgets(
      'Planta omite repeticao do tipo quando coincide com o nome e mostra legenda',
      (tester) async {
        final plan = Floorplan(
          id: 'fp1',
          spaceId: 's1',
          gridCols: 6,
          gridRows: 4,
        );
        final zones = [
          Zone(
            id: 'z-coz',
            floorplanId: 'fp1',
            spaceId: 's1',
            name: 'Cozinha',
            kind: ZoneKind.kitchen,
            x: 0,
            y: 0,
            width: 3,
            height: 2,
            sortOrder: 0,
          ),
          Zone(
            id: 'z-q1',
            floorplanId: 'fp1',
            spaceId: 's1',
            name: 'Quarto 1',
            kind: ZoneKind.bedroom,
            x: 3,
            y: 0,
            width: 3,
            height: 2,
            sortOrder: 1,
          ),
        ];
        final openTask = Task(
          id: 't1',
          spaceId: 's1',
          zoneId: 'z-coz',
          title: 'Limpar fogao',
          status: TaskStatus.todo,
          points: 10,
          createdAt: DateTime.utc(2026, 12, 26),
        );

        await tester.pumpWidget(
          scoped(
            localized(child: const FloorplanScreen()),
            auth: FakeAuth(signedIn: true),
            floorplan: FakeFloorplan(plan: plan, zones: zones),
            tasks: FakeTasks([openTask]),
          ),
        );
        final c = ProviderScope.containerOf(
          tester.element(find.byType(FloorplanScreen)),
        );
        await c.read(currentSpaceProvider.notifier).select('s1');
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('floorplan-legend')), findsOneWidget);
        expect(find.text('1 tarefa por fazer'), findsOneWidget);
        expect(find.text('Cozinha · 1 tarefa por fazer'), findsNothing);
        expect(find.text('Quarto · Em dia'), findsOneWidget);
      },
    );

    testWidgets(
      'Entrada mantem Politica de privacidade visivel mesmo com aviso de servico',
      (tester) async {
        tester.view.physicalSize = const Size(360, 880);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          scoped(
            localized(child: const AuthScreen(isConfiguredOverride: false)),
            auth: FakeAuth(signedIn: false),
          ),
        );
        await tester.pumpAndSettle();

        final link = find.byKey(const Key('privacy-policy-link'));
        expect(link, findsOneWidget);
        expect(tester.getBottomRight(link).dy, lessThanOrEqualTo(880));
      },
    );

    testWidgets(
      'O meu dia usa Verde profundo no sublinhado claro e grelha compacta 2x2',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          scoped(
            localized(
              child: Theme(
                data: LuminaTheme.light(LuminaColorTheme.verdeAgua),
                child: const DashboardScreen(),
              ),
            ),
            auth: FakeAuth(signedIn: true),
            rpc: FakeDashRpc()
              ..responses['my_dashboard'] = const {
                'open_tasks': 3,
                'due_soon': 1,
                'overdue': 0,
                'my_shopping_needed': 2,
                'balance_cents': 1250,
                'points': 55,
              },
          ),
        );
        final c = ProviderScope.containerOf(
          tester.element(find.byType(DashboardScreen)),
        );
        await c.read(currentSpaceProvider.notifier).select('s1');
        await tester.pumpAndSettle();

        final accent = tester.widget<Container>(
          find.byKey(const Key('dash-my-day-accent')),
        );
        final dec = accent.decoration! as BoxDecoration;
        expect(dec.color, LuminaTokens.verdeProfundo);
        expect(find.byKey(const Key('dash-my-grid-row-1')), findsOneWidget);
        expect(find.byKey(const Key('dash-my-grid-row-2')), findsOneWidget);
        expect(find.byKey(const Key('dash-my-grid-row-3')), findsOneWidget);
        expect(find.byType(LuminaPointsBadge), findsOneWidget);
      },
    );

    testWidgets(
      'Membros envolve convites pendentes em cartao com titulo e etiqueta Codigo',
      (tester) async {
        const members = [
          SpaceMember(
            userId: 'u1',
            role: SpaceRole.admin,
            relationship: 'owner',
            canSeeExpenses: true,
            canSeeOthersTasks: true,
            showInRanking: true,
            displayName: 'Filipe Bernardes',
          ),
        ];
        final invite = SpaceInvite(
          id: 'inv-1',
          spaceId: 's1',
          token: 'demo-token-123',
          role: SpaceRole.member,
          invitedBy: 'u1',
          expiresAt: DateTime.utc(2027, 1, 5),
        );

        await tester.pumpWidget(
          scoped(
            localized(child: const MembersScreen()),
            auth: FakeAuth(signedIn: true),
            members: FakeSpaceMembers(members),
            invites: FakeSpaceInvites(pending: [invite]),
          ),
        );
        final c = ProviderScope.containerOf(
          tester.element(find.byType(MembersScreen)),
        );
        await c.read(currentSpaceProvider.notifier).select('s1');
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('members-invite-inv-1')), findsOneWidget);
        expect(find.text('Convite de membro'), findsOneWidget);
        expect(find.textContaining('Código'), findsOneWidget);
      },
    );

    testWidgets('Luma coloca Inicio e Fim lado a lado em duas colunas', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const members = [
        SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          relationship: 'owner',
          canSeeExpenses: true,
          canSeeOthersTasks: true,
          showInRanking: true,
          displayName: 'Filipe Bernardes',
        ),
      ];

      await tester.pumpWidget(
        scoped(
          localized(child: const LumaScreen()),
          auth: FakeAuth(signedIn: true),
          members: FakeSpaceMembers(members),
        ),
      );
      final c = ProviderScope.containerOf(
        tester.element(find.byType(LumaScreen)),
      );
      await c.read(currentSpaceProvider.notifier).select('s1');
      await tester.pumpAndSettle();

      final startRect = tester.getRect(find.byKey(const Key('luma-start')));
      final endRect = tester.getRect(find.byKey(const Key('luma-end')));
      expect((startRect.top - endRect.top).abs(), lessThan(4));
      expect(endRect.left, greaterThan(startRect.left));
    });
  });
}
