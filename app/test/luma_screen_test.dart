import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/luma.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/features/luma/luma_screen.dart';

import 'fakes.dart';

final _members = [
  const SpaceMember(userId: 'u1', role: SpaceRole.admin, displayName: 'Filipe'),
  const SpaceMember(userId: 'u2', role: SpaceRole.member, displayName: 'Ana'),
];

final _pending = LumaProposal(
  id: 'p1',
  spaceId: 's1',
  periodStart: DateTime(2026, 11, 30),
  periodEnd: DateTime(2026, 12, 6),
  status: ProposalStatus.pending,
  createdAt: DateTime(2026, 11, 29, 10),
  items: [
    LumaProposalItem(
      id: 'i1',
      proposalId: 'p1',
      ruleId: 'r1',
      ruleTitle: 'Regar',
      assigneeId: 'u2',
      dueAt: DateTime(2026, 11, 30, 20),
      reason: 'rotação',
    ),
  ],
);

final _weeklyRule = TaskRule(
  id: 'r1',
  spaceId: 's1',
  title: 'Regar',
  points: 10,
  recurrence: Recurrence.weekly,
  weekday: 1,
  mode: AssignmentMode.rotation,
  rotationIndex: 0,
  active: true,
  createdAt: DateTime(2026, 11, 1),
  members: const [
    TaskRuleMember(userId: 'u1', position: 0),
    TaskRuleMember(userId: 'u2', position: 1),
  ],
);

Future<void> _pump(
  WidgetTester tester, {
  FakeLumaStore? luma,
  FakeSpaceMembers? members,
  bool signedIn = true,
  SpaceRole myRole = SpaceRole.admin,
  String? space = 's1',
  DateTime Function()? clock,
}) async {
  var list = members ?? FakeSpaceMembers(_members);
  if (myRole != SpaceRole.admin && members == null) {
    list = FakeSpaceMembers([
      const SpaceMember(
        userId: 'u1',
        role: SpaceRole.member,
        displayName: 'Filipe',
      ),
      const SpaceMember(
        userId: 'u2',
        role: SpaceRole.admin,
        displayName: 'Ana',
      ),
    ]);
  }
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    scoped(
      localized(child: const LumaScreen()),
      auth: FakeAuth(signedIn: signedIn),
      members: list,
      luma: luma ?? FakeLumaStore(),
      clock: clock,
    ),
  );
  if (space != null) {
    final c = ProviderScope.containerOf(
      tester.element(find.byType(LumaScreen)),
    );
    await c.read(currentSpaceProvider.notifier).select(space);
  }
  await tester.pump();
  await tester.pump();
}

void main() {
  group('navegação', () {
    for (final role in [SpaceRole.member, SpaceRole.admin]) {
      for (final (width, navKey) in [
        (800.0, 'lumina-nav-rail'),
        (400.0, 'lumina-nav-bar'),
      ]) {
        testWidgets('${role.name} vê $navKey e consegue sair', (tester) async {
          tester.view.physicalSize = Size(width, 1200);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          final router = GoRouter(
            initialLocation: AppRoutes.luma,
            routes: [
              GoRoute(
                path: AppRoutes.luma,
                builder: (_, _) => const LumaScreen(),
              ),
              GoRoute(
                path: AppRoutes.tasks,
                builder: (_, _) => const Text('ecrã de tarefas'),
              ),
            ],
          );
          addTearDown(router.dispose);
          await tester.pumpWidget(
            scoped(
              MaterialApp.router(
                locale: const Locale('pt', 'PT'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                routerConfig: router,
              ),
              auth: FakeAuth(signedIn: true),
              members: FakeSpaceMembers([
                SpaceMember(userId: 'u1', role: role, displayName: 'Filipe'),
              ]),
              luma: FakeLumaStore(),
            ),
          );
          final c = ProviderScope.containerOf(
            tester.element(find.byType(LumaScreen)),
          );
          await c.read(currentSpaceProvider.notifier).select('s1');
          await tester.pumpAndSettle();

          expect(find.byKey(Key(navKey)), findsOneWidget);
          final member = role == SpaceRole.member;
          expect(
            find.byKey(const Key('luma-admin-only')),
            member ? findsOneWidget : findsNothing,
          );
          expect(
            find.byKey(const Key('luma-add-rule')),
            member ? findsNothing : findsOneWidget,
          );
          expect(find.byType(TabBar), member ? findsNothing : findsOneWidget);

          await tester.tap(
            find.descendant(
              of: find.byKey(Key(navKey)),
              matching: find.byIcon(Icons.task_alt_outlined),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('ecrã de tarefas'), findsOneWidget);
        });
      }
    }

    testWidgets('sem espaço, a carregar e em erro também há navegação', (
      tester,
    ) async {
      final nav = find.byKey(const Key('lumina-nav-rail'));
      await _pump(tester, space: null);
      expect(nav, findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      final members = FakeSpaceMembers(_members)..gate = Completer<void>();
      await _pump(tester, members: members);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(nav, findsOneWidget);
      members.gate!.complete();

      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        members: FakeSpaceMembers(_members)..listError = Exception('rede'),
      );
      expect(find.text('Tentar outra vez'), findsOneWidget);
      expect(nav, findsOneWidget);
    });
  });

  testWidgets('sem espaço pede para escolher um', (tester) async {
    await _pump(tester, space: null);
    expect(find.text('Ainda não escolheste um espaço.'), findsOneWidget);
    expect(find.byKey(const Key('luma-propose')), findsNothing);
  });

  testWidgets('membro comum não pede nem revê propostas', (tester) async {
    await _pump(
      tester,
      myRole: SpaceRole.member,
      luma: FakeLumaStore(proposals: [_pending]),
    );
    await tester.pump();
    expect(find.byKey(const Key('luma-admin-only')), findsOneWidget);
    expect(find.byKey(const Key('luma-propose')), findsNothing);
    expect(find.byKey(const Key('luma-proposal-p1')), findsNothing);
  });

  testWidgets('admin vê a lista vazia e pede uma proposta', (tester) async {
    final luma = FakeLumaStore();
    // Semana da mudança para a hora de inverno em Lisboa (25/10/2026).
    final now = DateTime(2026, 10, 22, 12);
    await _pump(tester, luma: luma, clock: () => now);
    await tester.pump();
    expect(find.byKey(const Key('luma-empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('luma-propose')));
    await tester.pump();
    await tester.pump();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(start.year, start.month, start.day + 6);
    expect(
      luma.calls,
      contains('propose:s1:${formatIsoDate(start)}:${formatIsoDate(end)}'),
    );
    expect(find.byKey(const Key('luma-empty')), findsNothing);
    expect(
      find.byKey(Key('luma-proposal-${luma.proposals.single.id}')),
      findsOneWidget,
    );
  });

  testWidgets('lista itens e permite aprovar', (tester) async {
    final luma = FakeLumaStore(proposals: [_pending]);
    await _pump(tester, luma: luma);
    await tester.pump();
    expect(find.byKey(const Key('luma-proposal-p1')), findsOneWidget);
    expect(find.byKey(const Key('luma-item-i1')), findsOneWidget);
    expect(find.textContaining('Regar'), findsOneWidget);
    expect(find.textContaining('Ana'), findsOneWidget);
    expect(find.text('Pendente'), findsOneWidget);
    await tester.tap(find.byKey(const Key('luma-approve-p1')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('luma-approve-ok-p1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('luma-approve-ok-p1')));
    await tester.pump();
    await tester.pump();
    expect(luma.calls, contains('approve:p1'));
    expect(find.text('Aprovada'), findsOneWidget);
    expect(
      find.text('A proposta foi aprovada. Foi criada 1 tarefa.'),
      findsOneWidget,
    );
  });

  testWidgets('S8: com uma proposta pendente o Propor fica desligado', (
    tester,
  ) async {
    final luma = FakeLumaStore(proposals: [_pending]);
    await _pump(tester, luma: luma);
    await tester.pump();
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('luma-propose')),
    );
    expect(button.onPressed, isNull);
    expect(find.byKey(const Key('luma-pending-hint')), findsOneWidget);
    expect(
      find.text(
        'Já tens uma proposta pendente. Aprova-a ou rejeita-a antes de pedires outra.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('luma-propose')));
    await tester.pump();
    expect(luma.calls.where((c) => c.startsWith('propose:')), isEmpty);
  });

  testWidgets('rejeita uma proposta pendente', (tester) async {
    final luma = FakeLumaStore(proposals: [_pending]);
    await _pump(tester, luma: luma);
    await tester.pump();
    await tester.tap(find.byKey(const Key('luma-reject-p1')));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const Key('luma-reject-ok-p1')));
    await tester.pump();
    await tester.pump();
    expect(luma.calls, contains('reject:p1'));
    expect(find.text('Rejeitada'), findsOneWidget);
    expect(find.text('A proposta foi rejeitada.'), findsOneWidget);
  });

  testWidgets('erro ao carregar e tentar outra vez', (tester) async {
    final luma = FakeLumaStore(proposals: [_pending]);
    luma.listError = StateError('net');
    await _pump(tester, luma: luma);
    await tester.pump();
    expect(find.text('Não deu para carregar as propostas.'), findsOneWidget);
    luma.listError = null;
    await tester.tap(find.text('Tentar outra vez'));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('luma-proposal-p1')), findsOneWidget);
  });

  testWidgets('lista regras e cria uma com rotação', (tester) async {
    final luma = FakeLumaStore(rules: [_weeklyRule]);
    await _pump(tester, luma: luma);
    await tester.pump();
    await tester.tap(find.text('Regras'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('luma-rule-r1')), findsOneWidget);
    expect(find.text('Regar'), findsOneWidget);
    await tester.tap(find.byKey(const Key('luma-add-rule')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('luma-rule-title')), 'Loiça');
    await tester.tap(find.byKey(const Key('luma-rule-save')));
    await tester.pump();
    expect(find.byKey(const Key('luma-rule-issue')), findsOneWidget);
    await tester.tap(find.byKey(const Key('luma-rule-rot-u1')));
    await tester.tap(find.byKey(const Key('luma-rule-rot-u2')));
    await tester.tap(find.byKey(const Key('luma-rule-save')));
    await tester.pumpAndSettle();
    expect(luma.calls, contains('create-rule:Loiça'));
    expect(find.byKey(Key('luma-rule-${luma.rules.last.id}')), findsOneWidget);
    expect(find.text('Loiça'), findsOneWidget);
  });

  testWidgets('edita uma regra existente', (tester) async {
    final luma = FakeLumaStore(rules: [_weeklyRule]);
    await _pump(tester, luma: luma);
    await tester.pump();
    await tester.tap(find.text('Regras'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('luma-rule-r1')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('luma-rule-title')),
      'Regar plantas',
    );
    await tester.tap(find.byKey(const Key('luma-rule-save')));
    await tester.pumpAndSettle();
    expect(luma.calls, contains('update-rule:r1'));
    expect(find.text('Regar plantas'), findsOneWidget);
  });

  testWidgets(
    'R-29: apagar regra com confirmação, pré-visualização da próxima proposta e 3 passos no vazio',
    (tester) async {
      final luma = FakeLumaStore(
        rules: [
          TaskRule(
            id: 'r1',
            spaceId: 's1',
            title: 'Regar plantas',
            points: 10,
            recurrence: Recurrence.daily,
            mode: AssignmentMode.fixed,
            fixedUserId: 'u1',
            rotationIndex: 0,
            active: true,
            createdAt: DateTime(2026, 12, 1),
          ),
        ],
      );
      await _pump(tester, luma: luma);
      await tester.tap(find.text('Regras'));
      await tester.pumpAndSettle();

      // Pré-visualização de 7 dias
      expect(find.byKey(const Key('luma-next-preview')), findsOneWidget);
      await tester.tap(find.byKey(const Key('luma-next-preview')));
      await tester.pumpAndSettle();
      expect(find.text('Regar plantas'), findsWidgets);

      // Apagar regra com confirmação
      await tester.ensureVisible(find.byKey(const Key('luma-rule-menu-r1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('luma-rule-menu-r1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('luma-rule-delete-r1')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('As tarefas já criadas ficam na lista'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('luma-rule-delete-confirm')));
      await tester.pumpAndSettle();

      expect(luma.calls, contains('deleteRule:r1'));
      expect(find.byKey(const Key('luma-rules-empty')), findsOneWidget);
      expect(find.textContaining('1. Cria uma regra'), findsOneWidget);
    },
  );

  // Só apanha o erro num fuso com hora de verão: o CI corre em Europe/Lisbon.
  testWidgets('o período proposto tem 7 dias na semana da mudança da hora', (
    tester,
  ) async {
    await _pump(tester, clock: () => DateTime(2026, 10, 20, 9));
    await tester.pumpAndSettle();
    Finder day(String key, String text) =>
        find.descendant(of: find.byKey(Key(key)), matching: find.text(text));
    expect(day('luma-start', '20/10/2026'), findsOneWidget);
    expect(day('luma-end', '26/10/2026'), findsOneWidget);
  });

  testWidgets('W6: aprovar proposta da Luma invalida os dois painéis', (
    tester,
  ) async {
    final luma = FakeLumaStore(proposals: [_pending]);
    final rpc = FakeDashRpc()
      ..responses['my_dashboard'] = {
        'open_tasks': 0,
        'overdue': 0,
        'my_shopping_needed': 0,
        'points_month': 0,
        'balance_cents': 0,
      }
      ..responses['space_dashboard'] = {
        'open_tasks': 0,
        'overdue': 0,
        'shopping_needed': 0,
        'by_zone': <dynamic>[],
        'points_total': 0,
        'ranking': <dynamic>[],
        'balances': <dynamic>[],
      };
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      scoped(
        localized(child: const LumaScreen()),
        auth: FakeAuth(signedIn: true),
        members: FakeSpaceMembers(_members),
        luma: luma,
        rpc: rpc,
      ),
    );
    final c = ProviderScope.containerOf(
      tester.element(find.byType(LumaScreen)),
    );
    await c.read(currentSpaceProvider.notifier).select('s1');
    final mySub = c.listen(myDashboardProvider('s1'), (_, _) {});
    final spaceSub = c.listen(spaceDashboardProvider('s1'), (_, _) {});
    addTearDown(mySub.close);
    addTearDown(spaceSub.close);
    await c.read(myDashboardProvider('s1').future);
    await c.read(spaceDashboardProvider('s1').future);
    await tester.pumpAndSettle();

    int count(String fn) => rpc.calls.where((x) => x == '$fn:s1').length;
    expect(count('my_dashboard'), 1);
    expect(count('space_dashboard'), 1);

    await tester.tap(find.byKey(const Key('luma-approve-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('luma-approve-ok-p1')));
    await tester.pumpAndSettle();
    expect(count('my_dashboard'), 2);
    expect(count('space_dashboard'), 2);
  });

  testWidgets(
    'W12: onRefresh com erro em propostas não deixa exceção por tratar',
    (tester) async {
      final luma = FakeLumaStore(proposals: [_pending]);
      await _pump(tester, luma: luma);
      await tester.pumpAndSettle();
      luma.listError = Exception('SocketException: sem rede');
      final indicator = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator),
      );
      await indicator.onRefresh();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsOneWidget);
    },
  );
}
