import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/current_space_store.dart';
import 'package:lumina/data/repositories/points_repository.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/dashboard.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/points_event.dart';
import 'package:lumina/features/points/points_screen.dart';

import 'fakes.dart';

Future<void> _pump(
  WidgetTester tester, {
  required FakePoints points,
  int? dashPoints,
}) async {
  final c = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(FakeAuth(signedIn: true)),
      currentSpaceStoreProvider.overrideWithValue(MemoryCurrentSpaceStore()),
      pointsRepositoryProvider.overrideWithValue(points),
      if (dashPoints != null)
        myDashboardProvider('s1').overrideWith(
          (_) async => MyDashboard(
            openTasks: 0,
            dueSoon: 0,
            overdue: 0,
            points: dashPoints,
            balanceCents: 0,
            myShoppingNeeded: 0,
          ),
        ),
    ],
  );
  addTearDown(c.dispose);
  await c.read(currentSpaceProvider.notifier).select('s1');
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: localized(child: const PointsScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('pointsEventFromRow e adjustPointsParams', () {
    final e = pointsEventFromRow({
      'id': 'p1',
      'space_id': 's1',
      'user_id': 'u1',
      'task_id': 't1',
      'reason': 'on_time_bonus',
      'points': 2,
      'note': null,
      'created_at': '2026-12-24T10:00:00Z',
    });
    expect(e.reason, PointsReason.onTimeBonus);
    expect(e.points, 2);
    expect(
      adjustPointsParams(
        spaceId: 's1',
        userId: 'u2',
        points: 15,
        note: '  Bónus natal  ',
      ),
      {
        'p_space': 's1',
        'p_user': 'u2',
        'p_points': 15,
        'p_note': 'Bónus natal',
      },
    );
  });

  testWidgets(
    'R-17: lista histórico com razões em pt-PT e total igual ao painel',
    (tester) async {
      final points = FakePoints([
        PointsEvent(
          id: 'e1',
          spaceId: 's1',
          userId: 'u1',
          reason: PointsReason.taskDone,
          points: 10,
          createdAt: DateTime(2026, 12, 20),
        ),
        PointsEvent(
          id: 'e2',
          spaceId: 's1',
          userId: 'u1',
          reason: PointsReason.onTimeBonus,
          points: 2,
          createdAt: DateTime(2026, 12, 20),
        ),
        PointsEvent(
          id: 'e3',
          spaceId: 's1',
          userId: 'u1',
          reason: PointsReason.taskReopened,
          points: -12,
          createdAt: DateTime(2026, 12, 21),
        ),
        PointsEvent(
          id: 'e4',
          spaceId: 's1',
          userId: 'u1',
          reason: PointsReason.manualAdjust,
          points: 15,
          note: 'Organizou a garagem',
          createdAt: DateTime(2026, 12, 22),
        ),
      ]);

      await _pump(tester, points: points, dashPoints: 15);

      expect(find.byKey(const Key('points-total')), findsOneWidget);
      expect(find.text('15'), findsOneWidget);
      expect(find.text('Tarefa feita'), findsOneWidget);
      expect(find.text('Bónus a tempo'), findsOneWidget);
      expect(find.text('Estorno'), findsOneWidget);
      expect(find.text('Ajuste'), findsOneWidget);
      expect(find.textContaining('Organizou a garagem'), findsOneWidget);
      expect(find.text('+15'), findsOneWidget);
      expect(find.text('-12'), findsOneWidget);
    },
  );

  testWidgets('R-17: estado vazio sem movimentos', (tester) async {
    await _pump(tester, points: FakePoints(), dashPoints: 0);
    expect(find.byKey(const Key('points-empty')), findsOneWidget);
    expect(
      find.text('Ainda não tens movimentos de pontos neste espaço.'),
      findsOneWidget,
    );
  });
}
