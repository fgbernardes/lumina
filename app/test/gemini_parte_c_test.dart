import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lumina/core/config/auth_redirect.dart';
import 'package:lumina/core/errors/friendly_error.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/data/repositories/space_invites_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/luma.dart';
import 'package:lumina/domain/models/points_event.dart';
import 'package:lumina/domain/models/space_invite.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/features/account/account_screen.dart';
import 'package:lumina/features/expenses/expenses_screen.dart';
import 'package:lumina/features/floorplan/floorplan_screen.dart';
import 'package:lumina/features/luma/luma_rule_form.dart';
import 'package:lumina/features/luma/luma_screen.dart';
import 'package:lumina/features/members/members_screen.dart';
import 'package:lumina/features/points/points_screen.dart';
import 'package:lumina/features/tasks/task_placement.dart';
import 'package:lumina/features/tasks/tasks_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show
        AuthException,
        AuthRetryableFetchException,
        PostgrestException,
        SupabaseClient;

import 'fakes.dart';

/// Achados da Parte C da revisão do Gemini (25/12/2026).
const _admin = SpaceMember(
  userId: 'u1',
  role: SpaceRole.admin,
  displayName: 'Filipe',
);
const _ana = SpaceMember(
  userId: 'u2',
  role: SpaceRole.admin,
  displayName: 'Ana',
);

Widget _router(FakeAuth auth, {String? initial, Listenable? refresh}) =>
    MaterialApp.router(
      locale: const Locale('pt', 'PT'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: buildRouter(
        isLoggedIn: () => auth.isSignedIn,
        initial: initial,
        refreshListenable: refresh,
      ),
    );

/// Abre [screen] já com o espaço s1 escolhido e devolve o contentor.
Future<ProviderContainer> _open(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  final c = ProviderScope.containerOf(
    tester.element(find.byType(Scaffold).first),
    listen: false,
  );
  await c.read(currentSpaceProvider.notifier).select('s1');
  await tester.pumpAndSettle();
  return c;
}

class _SlowTasks extends FakeTasks {
  _SlowTasks(super.initial);
  final done = Completer<void>();

  @override
  Future<void> markDone(String taskId) async {
    await done.future;
    await super.markDone(taskId);
  }
}

class _SlowAuth extends FakeAuth {
  final gate = Completer<void>();

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('signIn:$email');
    await gate.future;
  }
}

class _FailingSignOut extends FakeAuth {
  _FailingSignOut() : super(signedIn: true);

  @override
  Future<void> signOut() async =>
      throw AuthRetryableFetchException(message: 'Failed to fetch');
}

void main() {
  final t = AppLocalizationsPtPt();

  group('GC-01 endereço raiz', () {
    test('com sessão, / vai para o arranque', () {
      expect(authRedirect(loggedIn: true, location: '/'), '/start');
      expect(authRedirect(loggedIn: false, location: '/'), '/auth');
    });

    test('?from= só aceita convites com código', () {
      for (final from in ['/invite', '/invite/', '/tasks']) {
        expect(
          authRedirect(
            loggedIn: true,
            location: '/auth',
            uri: Uri.parse('/auth?from=${Uri.encodeComponent(from)}'),
          ),
          '/start',
          reason: from,
        );
      }
    });

    testWidgets('abrir o site em / já funcionava', (tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = '/';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      final auth = FakeAuth(signedIn: true);
      await tester.pumpWidget(scoped(_router(auth), auth: auth));
      await tester.pumpAndSettle();
      expect(find.text('Page Not Found'), findsNothing);
    });

    testWidgets(
      'com sessão, um link de email já usado não dá página em falta',
      (tester) async {
        tester.platformDispatcher.defaultRouteNameTestValue =
            '/?error=access_denied&error_code=otp_expired';
        addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
        final auth = FakeAuth(signedIn: true);
        await tester.pumpWidget(scoped(_router(auth), auth: auth));
        await tester.pumpAndSettle();
        expect(find.text('Page Not Found'), findsNothing);
        expect(find.text('Espaços'), findsOneWidget);
      },
    );

    testWidgets('um endereço que não existe volta ao arranque', (tester) async {
      final auth = FakeAuth(signedIn: true);
      await tester.pumpWidget(
        scoped(_router(auth, initial: '/nao-existe'), auth: auth),
      );
      await tester.pumpAndSettle();
      expect(find.text('Page Not Found'), findsNothing);
      expect(find.text('Espaços'), findsOneWidget);
    });
  });

  group('GC-02 contas externas', () {
    test('um erro anterior ao repositório chega na mesma', () async {
      final client = SupabaseClient('http://localhost', 'chave-de-teste');
      addTearDown(client.dispose);
      // ignore: invalid_use_of_internal_member
      client.auth.notifyException(
        const AuthException('cancelado', code: 'access_denied'),
      );
      await Future<void>.delayed(Duration.zero);
      final repo = SupabaseAuthRepository(client);
      addTearDown(repo.dispose);
      await Future<void>.delayed(Duration.zero);
      expect(repo.takeCallbackFailure(), AuthFailure.socialCancelled);
    });

    test('sem rede no arranque, volta a perguntar pelas contas', () async {
      var calls = 0;
      final client = SupabaseClient('http://localhost', 'chave-de-teste');
      addTearDown(client.dispose);
      final repo = SupabaseAuthRepository(
        client,
        httpClient: MockClient((_) async {
          calls++;
          if (calls == 1) throw http.ClientException('Failed to fetch');
          return http.Response('{"external":{"google":true}}', 200);
        }),
      );
      final c = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(() {
        c.dispose();
        repo.dispose();
      });
      c.listen(socialProvidersProvider, (_, _) {});
      // O future só acaba quando a nova tentativa responde: não há espera fixa.
      expect(await c.read(socialProvidersProvider.future), {
        SocialProvider.google,
      });
      expect(calls, 2);
    });
  });

  testWidgets('GC-02 o registo leva o convite no email de confirmação', (
    tester,
  ) async {
    final auth = FakeAuth()..signUpOutcome = SignUpOutcome.confirmEmail;
    await tester.pumpWidget(
      scoped(_router(auth, initial: '/auth?from=%2Finvite%2Fabc'), auth: auth),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Criar conta').first);
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Ana');
    await tester.enterText(fields.at(1), 'ana@exemplo.pt');
    await tester.enterText(fields.at(2), 'segredo1');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(auth.calls, ['signUp:ana@exemplo.pt:Ana:/invite/abc']);
    expect(
      authReturnTo(
        from: '/invite/abc',
        isWeb: true,
        webOrigin: 'https://app.exemplo.pt',
      ),
      'https://app.exemplo.pt/auth?from=%2Finvite%2Fabc',
    );
  });

  group('GC-03 sair do ecrã a meio de uma gravação', () {
    testWidgets('a lista de tarefas atualiza-se na mesma', (tester) async {
      final tasks = _SlowTasks([
        Task(
          id: 't1',
          spaceId: 's1',
          title: 'Regar',
          status: TaskStatus.todo,
          createdAt: DateTime.utc(2026, 11, 6),
          assigneeId: 'u1',
        ),
      ]);
      final show = ValueNotifier(true);
      final c = await _open(
        tester,
        scoped(
          localized(
            child: ValueListenableBuilder(
              valueListenable: show,
              builder: (_, v, _) => v ? const TasksScreen() : const Scaffold(),
            ),
          ),
          auth: FakeAuth(signedIn: true),
          tasks: tasks,
          members: FakeSpaceMembers([_admin]),
        ),
      );
      // Outro ecrã (o painel por baixo) continua a usar a mesma lista.
      final sub = c.listen(tasksForSpaceProvider('s1'), (_, _) {});
      addTearDown(sub.close);
      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();
      show.value = false;
      await tester.pump();
      tasks.done.complete();
      await tester.pumpAndSettle();
      expect(
        c.read(tasksForSpaceProvider('s1')).value!.single.status,
        TaskStatus.done,
      );
    });
  });

  group('GC-04 convites expirados', () {
    test('a lista pede só os que ainda valem', () async {
      late Uri asked;
      final client = SupabaseClient(
        'http://localhost',
        'chave-de-teste',
        httpClient: MockClient((r) async {
          asked = r.url;
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
            request: r,
          );
        }),
      );
      addTearDown(client.dispose);
      await SupabaseSpaceInvitesRepository(client).listPending('s1');
      expect(asked.queryParameters['expires_at'], startsWith('gt.'));
    });

    testWidgets('despromover um admin relê os convites', (tester) async {
      final invites = _CountingInvites();
      await _open(
        tester,
        scoped(
          localized(child: const MembersScreen()),
          auth: FakeAuth(signedIn: true),
          members: FakeSpaceMembers([_admin, _ana]),
          invites: invites,
        ),
      );
      final before = invites.lists;
      await tester.tap(find.byKey(const Key('members-actions-u2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.membersDemote).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-role-confirm')));
      await tester.pumpAndSettle();
      expect(invites.lists, greaterThan(before));
    });
  });

  group('GC-05 zona ou pessoa que já não existe', () {
    testWidgets('tarefa com zona apagada', (tester) async {
      await tester.pumpWidget(
        scoped(
          localized(
            child: Scaffold(
              body: TaskPlacementFields(
                zones: const [kitchenZone],
                zoneId: 'z-apagada',
                dueAt: null,
                onZoneId: (_) {},
                onDueAt: (_) {},
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('regra com zona, responsável e rotação antigos', (
      tester,
    ) async {
      final luma = FakeLumaStore();
      Future<void> open(AssignmentMode mode) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          scoped(
            localized(
              child: Scaffold(
                body: LumaRuleFormDialog(
                  spaceId: 's1',
                  members: const [_admin],
                  rule: TaskRule(
                    id: 'r1',
                    spaceId: 's1',
                    title: 'Regar',
                    points: 10,
                    recurrence: Recurrence.weekly,
                    weekday: 1,
                    mode: mode,
                    rotationIndex: 0,
                    active: true,
                    createdAt: DateTime(2026, 11, 1),
                    zoneId: 'z-apagada',
                    fixedUserId: 'ex-membro',
                    members: const [
                      TaskRuleMember(userId: 'u1', position: 0),
                      TaskRuleMember(userId: 'ex-membro', position: 1),
                    ],
                  ),
                ),
              ),
            ),
            auth: FakeAuth(signedIn: true),
            floorplan: FakeFloorplan(
              plan: emptyPlan,
              zones: const [kitchenZone],
            ),
            luma: luma,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$mode');
      }

      await open(AssignmentMode.fixed);
      await open(AssignmentMode.rotation);
    });
  });

  testWidgets('GC-06 aberto por endereço, há botão para voltar ao painel', (
    tester,
  ) async {
    for (final route in [
      AppRoutes.members,
      AppRoutes.floorplan,
      AppRoutes.points,
      AppRoutes.account,
      AppRoutes.privacy,
    ]) {
      final auth = FakeAuth(signedIn: true);
      await tester.pumpWidget(const SizedBox());
      await _open(tester, scoped(_router(auth, initial: route), auth: auth));
      expect(find.byType(BackButtonIcon), findsOneWidget, reason: route);
      await tester.tap(find.byType(BackButtonIcon));
      await tester.pumpAndSettle();
      expect(find.text('Painel'), findsAtLeastNWidgets(1), reason: route);
    }
  });

  group('GC-07 dados antigos no mesmo ecrã', () {
    testWidgets('o convite reage ao fim da sessão', (tester) async {
      final auth = FakeAuth(signedIn: true);
      await tester.pumpWidget(
        scoped(_router(auth, initial: '/invite/tok'), auth: auth),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('invite-accept')), findsOneWidget);
      await auth.signOut();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('invite-login')), findsOneWidget);
    });

    testWidgets('aprovar uma proposta relê as regras e as tarefas', (
      tester,
    ) async {
      final luma = _CountingLuma(
        proposals: [
          LumaProposal(
            id: 'p1',
            spaceId: 's1',
            periodStart: DateTime(2026, 11, 30),
            periodEnd: DateTime(2026, 12, 6),
            status: ProposalStatus.pending,
            createdAt: DateTime(2026, 11, 29),
            items: const [],
          ),
        ],
      );
      final tasks = FakeTasks();
      final c = await _open(
        tester,
        scoped(
          localized(child: const LumaScreen()),
          auth: FakeAuth(signedIn: true),
          members: FakeSpaceMembers([_admin]),
          luma: luma,
          tasks: tasks,
        ),
      );
      final subs = [
        c.listen(lumaRulesForSpaceProvider('s1'), (_, _) {}),
        c.listen(tasksForSpaceProvider('s1'), (_, _) {}),
      ];
      addTearDown(() {
        for (final s in subs) {
          s.close();
        }
      });
      await tester.pumpAndSettle();
      final rules = luma.ruleLists;
      final lists = tasks.calls.length;
      await tester.tap(find.byKey(const Key('luma-approve-p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('luma-approve-ok-p1')));
      await tester.pumpAndSettle();
      expect(luma.ruleLists, greaterThan(rules));
      expect(tasks.calls.length, greaterThan(lists));
    });

    testWidgets('Atualizar nas despesas relê também saldo e acertos', (
      tester,
    ) async {
      final store = FakeExpenseStore();
      await _open(
        tester,
        scoped(
          localized(child: const ExpensesScreen()),
          auth: FakeAuth(signedIn: true),
          expenses: store,
          members: FakeSpaceMembers([_admin]),
        ),
      );
      store.calls.clear();
      await tester.tap(find.byKey(const Key('expenses-refresh')));
      await tester.pumpAndSettle();
      expect(
        store.calls,
        containsAll(['list:s1', 'balance:s1', 'settlements:s1']),
      );
    });
  });

  group('GC-08 toques duplos e erros', () {
    testWidgets('Enter duas vezes entra uma só vez', (tester) async {
      final auth = _SlowAuth();
      await tester.pumpWidget(
        scoped(_router(auth, initial: '/auth'), auth: auth),
      );
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'ana@exemplo.pt');
      await tester.enterText(fields.last, 'segredo1');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.showKeyboard(fields.last);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(auth.calls, ['signIn:ana@exemplo.pt']);
      auth.gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('nova zona sem rede mostra o erro', (tester) async {
      final plan = FakeFloorplan(plan: emptyPlan, zones: const [kitchenZone]);
      final c = await _open(
        tester,
        scoped(
          localized(child: const FloorplanScreen()),
          auth: FakeAuth(signedIn: true),
          members: FakeSpaceMembers([_admin]),
          floorplan: plan,
        ),
      );
      plan.error = http.ClientException('Failed to fetch');
      c.invalidate(zonesForSpaceProvider('s1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('floorplan-add')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('sair sem rede explica o que se passou', (tester) async {
      await _open(
        tester,
        scoped(
          localized(child: const AccountScreen()),
          auth: _FailingSignOut(),
        ),
      );
      await tester.tap(find.byKey(const Key('account-sign-out')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(t.errorNetwork), findsOneWidget);
    });

    test('sem rede não se diz que a sessão expirou', () {
      expect(
        friendlyErrorMessage(
          t,
          AuthRetryableFetchException(message: 'Failed to fetch'),
        ),
        t.errorNetwork,
      );
      expect(
        friendlyErrorMessage(
          t,
          const PostgrestException(message: 'Sessão necessária', code: '28000'),
        ),
        t.errorSessionExpired,
      );
    });
  });

  testWidgets('GC-09 o total de pontos não é a soma parcial da lista', (
    tester,
  ) async {
    final events = [
      for (var i = 0; i < 51; i++)
        PointsEvent(
          id: 'p$i',
          spaceId: 's1',
          userId: 'u1',
          reason: PointsReason.taskDone,
          points: 10,
          createdAt: DateTime.utc(2026, 12, 1, 0, i),
        ),
    ];
    await _open(
      tester,
      scoped(
        localized(child: const PointsScreen()),
        auth: FakeAuth(signedIn: true),
        points: FakePoints(events),
        rpc: FakeDashRpc()..errors['my_dashboard'] = StateError('sem rede'),
      ),
    );
    expect(find.text('500'), findsNothing);
    expect(find.text('510'), findsNothing);
  });
}

class _CountingInvites extends FakeSpaceInvites {
  int lists = 0;

  @override
  Future<List<SpaceInvite>> listPending(String spaceId) async {
    lists++;
    return const [];
  }
}

class _CountingLuma extends FakeLumaStore {
  _CountingLuma({super.proposals});
  int ruleLists = 0;

  @override
  Future<List<TaskRule>> listRules(String spaceId) {
    ruleLists++;
    return super.listRules(spaceId);
  }
}
