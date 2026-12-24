import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/floorplan.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/features/floorplan/floorplan_screen.dart';

import 'fakes.dart';

void main() {
  final admin = [
    const SpaceMember(
      userId: 'u1',
      role: SpaceRole.admin,
      displayName: 'Filipe',
    ),
  ];
  const plan = Floorplan(id: 'fp1', spaceId: 's1', gridCols: 6, gridRows: 4);
  const zones = [
    Zone(
      id: 'z1',
      floorplanId: 'fp1',
      spaceId: 's1',
      name: 'zone.kitchen',
      kind: ZoneKind.kitchen,
      x: 0,
      y: 0,
      width: 3,
      height: 2,
    ),
    Zone(
      id: 'z2',
      floorplanId: 'fp1',
      spaceId: 's1',
      name: 'zone.living_room',
      kind: ZoneKind.livingRoom,
      x: 3,
      y: 0,
      width: 3,
      height: 2,
    ),
  ];
  final tasks = [
    Task(
      id: 't1',
      spaceId: 's1',
      zoneId: 'z1',
      title: 'Lavar loiça',
      status: TaskStatus.todo,
      createdBy: 'u1',
      createdAt: DateTime.utc(2026, 12, 20),
    ),
  ];

  group('R-42: acessibilidade da planta simbólica', () {
    testWidgets(
      'alternância para lista acessível expõe divisões, estados e ações',
      (tester) async {
        await tester.pumpWidget(
          scoped(
            localized(child: const FloorplanScreen()),
            auth: FakeAuth(signedIn: true),
            members: FakeSpaceMembers(admin),
            floorplan: FakeFloorplan(plan: plan, zones: zones),
            tasks: FakeTasks(tasks),
          ),
        );
        final c = ProviderScope.containerOf(
          tester.element(find.byType(FloorplanScreen)),
        );
        await c.read(currentSpaceProvider.notifier).select('s1');
        await tester.pumpAndSettle();

        // Vista padrão mostra a grelha e a lista
        expect(find.byKey(const Key('floorplan-grid')), findsOneWidget);
        expect(find.byKey(const Key('floorplan-item-z1')), findsOneWidget);

        // Alternar para modo só lista acessível
        await tester.tap(find.byKey(const Key('floorplan-view-toggle')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('floorplan-grid')), findsNothing);
        expect(
          find.byKey(const Key('floorplan-accessible-list')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('floorplan-item-z1')), findsOneWidget);
        expect(find.byKey(const Key('floorplan-item-z2')), findsOneWidget);
        expect(find.textContaining('1 tarefa por fazer'), findsOneWidget);
        expect(find.textContaining('Em dia'), findsOneWidget);

        // Voltar para a vista visual
        await tester.tap(find.byKey(const Key('floorplan-view-toggle')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('floorplan-grid')), findsOneWidget);
      },
    );

    testWidgets(
      'divisões têm Semantics com nome e estado, sem overflow a 360dp 1.5x',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final handle = tester.ensureSemantics();
        try {
          for (final theme in [LuminaTheme.light(), LuminaTheme.dark()]) {
            await tester.pumpWidget(
              KeyedSubtree(
                key: UniqueKey(),
                child: scoped(
                  MediaQuery(
                    data: const MediaQueryData(
                      size: Size(360, 780),
                      textScaler: TextScaler.linear(1.5),
                    ),
                    child: localized(
                      child: Theme(data: theme, child: const FloorplanScreen()),
                    ),
                  ),
                  auth: FakeAuth(signedIn: true),
                  members: FakeSpaceMembers(admin),
                  floorplan: FakeFloorplan(plan: plan, zones: zones),
                  tasks: FakeTasks(tasks),
                ),
              ),
            );
            final c = ProviderScope.containerOf(
              tester.element(find.byType(FloorplanScreen)),
            );
            await c.read(currentSpaceProvider.notifier).select('s1');
            await tester.pumpAndSettle();

            final semantics = tester.getSemantics(
              find.byKey(const Key('floorplan-zone-z1')),
            );
            expect(semantics.label, contains('Cozinha'));
            expect(semantics.label, contains('1 tarefa por fazer'));
            await expectLater(tester, meetsGuideline(textContrastGuideline));
          }
        } finally {
          handle.dispose();
        }
      },
    );
  });
}
