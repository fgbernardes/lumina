import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/theme/lumina_palette.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/core/theme/lumina_widgets.dart';
import 'package:lumina/data/repositories/current_space_store.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/dashboard.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/features/dashboard/dashboard_screen.dart';
import 'package:lumina/features/shopping/shopping_screen.dart';
import 'package:lumina/features/tasks/tasks_screen.dart';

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
  final hi = math.max(l1, l2);
  final lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

class _FixedSpaceNotifier extends CurrentSpaceNotifier {
  _FixedSpaceNotifier(this._id);
  final String _id;
  @override
  String? build() => _id;
}

Widget _wrap({
  required Widget child,
  ThemeData? theme,
  double textScale = 1.0,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      authRepositoryProvider.overrideWithValue(FakeAuth(signedIn: true)),
      mySpacesRepositoryProvider.overrideWithValue(FakeSpaces([casa])),
      currentSpaceStoreProvider.overrideWithValue(MemoryCurrentSpaceStore()),
      currentSpaceProvider.overrideWith(() => _FixedSpaceNotifier(casa.id)),
      ...overrides,
    ],
    child: MaterialApp(
      locale: const Locale('pt', 'PT'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme ?? LuminaTheme.light(),
      builder: (context, widget) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: widget!,
      ),
      home: child,
    ),
  );
}

final _sampleMyDash = MyDashboard.fromJson(const {
  'open_tasks': 3,
  'due_soon': 1,
  'overdue': 0,
  'balance_cents': 1250,
  'points': 45,
  'my_shopping_needed': 2,
});

final _sampleSpaceDash = SpaceDashboard.fromJson(const {
  'zones': [
    {
      'zone_id': 'z1',
      'name': 'Cozinha',
      'todo': 1,
      'in_progress': 0,
      'done': 3,
      'cancelled': 0,
    },
  ],
  'shopping_needed': 2,
  'points_total': 120,
  'ranking': [
    {'user_id': 'u1', 'display_name': 'Rita', 'total': 55},
    {'user_id': 'u2', 'display_name': 'Tomás', 'total': 40},
  ],
  'balances': [
    {'user_id': 'u1', 'display_name': 'Rita', 'balance_cents': 1200},
  ],
});

final _sampleTasks = [
  Task(
    id: 't1',
    spaceId: casa.id,
    title: 'Aspirar a sala',
    status: TaskStatus.todo,
    points: 10,
    createdAt: DateTime(2026, 12, 20),
  ),
  Task(
    id: 't2',
    spaceId: casa.id,
    title: 'Lavar loiça',
    status: TaskStatus.done,
    points: 5,
    createdAt: DateTime(2026, 12, 19),
  ),
];

final _sampleShopping = [
  ShoppingItem(
    id: 'i1',
    spaceId: casa.id,
    name: 'Detergente ecológico',
    status: ShoppingStatus.needed,
    createdAt: DateTime(2026, 12, 20),
  ),
];

void main() {
  group('Lote 5 · ADR-047 a ADR-052', () {
    test('ADR-052: contraste das barras de progresso cumpre WCAG 2.2 AA', () {
      final lightTheme = LuminaTheme.light(LuminaColorTheme.verdeAgua);
      final darkTheme = LuminaTheme.dark(LuminaColorTheme.verdeAgua);

      final lightFill = lightTheme.progressIndicatorTheme.color!;
      final lightTrack = lightTheme.progressIndicatorTheme.linearTrackColor!;
      final darkFill = darkTheme.progressIndicatorTheme.color!;
      final darkTrack = darkTheme.progressIndicatorTheme.linearTrackColor!;

      expect(lightFill, const Color(0xFF00796B));
      expect(lightTrack, const Color(0xFFCBDAD7));
      expect(darkFill, const Color(0xFF00BFA6));
      expect(darkTrack, const Color(0xFF16272B));

      expect(_contrast(lightFill, lightTrack), greaterThanOrEqualTo(3.5));
      expect(_contrast(darkFill, darkTrack), greaterThanOrEqualTo(4.5));
    });

    testWidgets(
      'ADR-048/049/051: Tarefas usa botao integrado Criar tarefa (>= 48 dp), sem FAB e com Atualizar',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrap(
            child: const TasksScreen(),
            overrides: [
              tasksForSpaceProvider(casa.id)
                  .overrideWith((ref) async => _sampleTasks),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.text('Criar tarefa'), findsOneWidget);
        expect(find.byKey(const Key('tasks-refresh')), findsOneWidget);

        final createSize = tester.getSize(
          find.byKey(const Key('tasks-create')),
        );
        expect(createSize.height, greaterThanOrEqualTo(48));
        expect(createSize.width, greaterThanOrEqualTo(260));
      },
    );

    testWidgets(
      'ADR-047/048/049/051: Compras vazio mostra Estrela estatica, Adicionar artigo sem FAB e Atualizar',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrap(
            child: const ShoppingScreen(),
            overrides: [
              shoppingForSpaceProvider(casa.id)
                  .overrideWith((ref) async => const []),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.byType(LuminaMascot), findsOneWidget);
        expect(find.text('Adicionar artigo'), findsOneWidget);
        expect(find.text('Atualizar'), findsOneWidget);
        expect(find.byKey(const Key('shopping-refresh')), findsOneWidget);

        final btnSize = tester.getSize(
          find.byKey(const Key('shopping-create')),
        );
        expect(btnSize.height, greaterThanOrEqualTo(48));
      },
    );

    testWidgets(
      'ADR-048/050: Web 1280 px mostra 2 colunas em O nosso espaco, Divisoes e Classificacao sem atalhos redundantes',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrap(
            child: const DashboardScreen(),
            overrides: [
              myDashboardProvider(casa.id)
                  .overrideWith((ref) async => _sampleMyDash),
              spaceDashboardProvider(casa.id)
                  .overrideWith((ref) async => _sampleSpaceDash),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('O meu dia'), findsWidgets);
        expect(find.text('O nosso espaço'), findsOneWidget);
        expect(find.byKey(const Key('dash-two-columns')), findsOneWidget);
        expect(find.byKey(const Key('dash-expenses')), findsNothing);
        expect(find.byKey(const Key('dash-luma')), findsNothing);
        expect(find.byKey(const Key('dash-refresh')), findsOneWidget);

        await tester.tap(find.text('O nosso espaço'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('dash-two-columns')), findsOneWidget);
        expect(find.text('Divisões'), findsOneWidget);
        expect(find.text('Classificação'), findsOneWidget);
      },
    );

    testWidgets(
      'Acessibilidade: ampliacao de texto 1.3x e 1.5x sem overflow em 360 dp',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final scale in [1.3, 1.5]) {
          await tester.pumpWidget(
            _wrap(
              textScale: scale,
              child: const TasksScreen(),
              overrides: [
                tasksForSpaceProvider(casa.id)
                    .overrideWith((ref) async => _sampleTasks),
              ],
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            _wrap(
              textScale: scale,
              child: const ShoppingScreen(),
              overrides: [
                shoppingForSpaceProvider(casa.id)
                    .overrideWith((ref) async => _sampleShopping),
              ],
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            _wrap(
              textScale: scale,
              child: const DashboardScreen(),
              overrides: [
                myDashboardProvider(casa.id)
                    .overrideWith((ref) async => _sampleMyDash),
                spaceDashboardProvider(casa.id)
                    .overrideWith((ref) async => _sampleSpaceDash),
              ],
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
