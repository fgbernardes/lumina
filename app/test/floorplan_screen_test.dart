import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/features/floorplan/floorplan_screen.dart';

import 'fakes.dart';

final _members = [
  const SpaceMember(userId: 'u1', role: SpaceRole.admin, displayName: 'Filipe'),
  const SpaceMember(userId: 'u2', role: SpaceRole.member, displayName: 'Ana'),
];

Future<void> _pump(
  WidgetTester tester, {
  FakeFloorplan? floorplan,
  FakeSpaceMembers? members,
  bool signedIn = true,
  SpaceRole myRole = SpaceRole.admin,
  String? space = 's1',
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
      localized(child: const FloorplanScreen()),
      auth: FakeAuth(signedIn: signedIn),
      members: list,
      floorplan: floorplan ?? FakeFloorplan(),
    ),
  );
  if (space != null) {
    final c = ProviderScope.containerOf(
      tester.element(find.byType(FloorplanScreen)),
    );
    await c.read(currentSpaceProvider.notifier).select(space);
  }
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('sem espaço pede para escolher um', (tester) async {
    await _pump(tester, space: null);
    expect(find.text('Ainda não escolheste um espaço.'), findsOneWidget);
    expect(find.byKey(const Key('floorplan-templates')), findsNothing);
  });

  testWidgets(
    'sem planta, o admin pode aplicar um modelo ou começar em branco',
    (tester) async {
      final fp = FakeFloorplan();
      await _pump(tester, floorplan: fp);
      expect(find.byKey(const Key('floorplan-empty')), findsOneWidget);
      expect(find.byKey(const Key('floorplan-apply')), findsOneWidget);
      expect(find.byKey(const Key('floorplan-blank')), findsOneWidget);
      await tester.tap(find.byKey(const Key('floorplan-blank')));
      await tester.pump();
      await tester.pump();
      expect(fp.calls, contains('blank:s1'));
      expect(find.byKey(const Key('floorplan-grid')), findsOneWidget);
      expect(find.byKey(const Key('floorplan-empty')), findsNothing);
    },
  );

  testWidgets('membro comum não vê acções de edição na planta vazia', (
    tester,
  ) async {
    await _pump(tester, myRole: SpaceRole.member);
    expect(find.byKey(const Key('floorplan-empty')), findsOneWidget);
    expect(find.byKey(const Key('floorplan-apply')), findsNothing);
    expect(find.byKey(const Key('floorplan-blank')), findsNothing);
    expect(find.byKey(const Key('floorplan-add')), findsNothing);
  });

  testWidgets('mostra as zonas na grelha e na lista', (tester) async {
    await _pump(
      tester,
      floorplan: FakeFloorplan(
        plan: emptyPlan,
        zones: [livingZone, kitchenZone],
      ),
    );
    expect(find.byKey(const Key('floorplan-grid')), findsOneWidget);
    expect(find.byKey(const Key('floorplan-zone-z-s')), findsOneWidget);
    expect(find.byKey(const Key('floorplan-item-z-k')), findsOneWidget);
    expect(find.text('Sala'), findsWidgets);
    expect(find.text('Cozinha'), findsWidgets);
  });

  testWidgets('admin aplica um modelo e vê as zonas', (tester) async {
    final fp = FakeFloorplan();
    await _pump(tester, floorplan: fp);
    await tester.tap(find.byKey(const Key('floorplan-apply')));
    await tester.pump();
    await tester.pump();
    expect(find.text('Escolher um modelo'), findsOneWidget);
    await tester.tap(
      find.byKey(Key('floorplan-template-${t2Template.id}')),
    );
    await tester.pump();
    await tester.pump();
    expect(fp.calls, contains('apply:s1:${t2Template.id}'));
    expect(find.byKey(const Key('floorplan-item-z-s')), findsOneWidget);
    expect(find.text('Sala'), findsWidgets);
  });

  testWidgets('admin cria uma zona', (tester) async {
    final fp = FakeFloorplan(plan: emptyPlan, zones: [livingZone, kitchenZone]);
    await _pump(tester, floorplan: fp);
    await tester.tap(find.byKey(const Key('floorplan-add')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('floorplan-zone-name')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('floorplan-zone-name')),
      'Hall',
    );
    await tester.tap(find.byKey(const Key('floorplan-zone-save')));
    await tester.pump();
    await tester.pump();
    expect(fp.calls, contains('create:Hall'));
    expect(find.byKey(const Key('floorplan-item-z3')), findsOneWidget);
    expect(find.text('Hall'), findsWidgets);
  });

  testWidgets('admin ajusta uma zona existente', (tester) async {
    final fp = FakeFloorplan(plan: emptyPlan, zones: [livingZone, kitchenZone]);
    await _pump(tester, floorplan: fp);
    await tester.tap(find.byKey(const Key('floorplan-item-z-s')));
    await tester.pump();
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('floorplan-zone-name')),
      'Sala de estar',
    );
    await tester.tap(find.byKey(const Key('floorplan-zone-save')));
    await tester.pump();
    await tester.pump();
    expect(fp.calls, contains('update:z-s'));
    expect(find.text('Sala de estar'), findsWidgets);
  });

  testWidgets('zona com nome vazio não é guardada', (tester) async {
    final fp = FakeFloorplan(plan: emptyPlan, zones: [livingZone, kitchenZone]);
    await _pump(tester, floorplan: fp);
    await tester.tap(find.byKey(const Key('floorplan-add')));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const Key('floorplan-zone-save')));
    await tester.pump();
    expect(find.byKey(const Key('floorplan-zone-error')), findsOneWidget);
    expect(fp.calls.where((c) => c.startsWith('create:')), isEmpty);
  });

  testWidgets('membro comum não edita uma zona', (tester) async {
    await _pump(
      tester,
      myRole: SpaceRole.member,
      floorplan: FakeFloorplan(
        plan: emptyPlan,
        zones: [livingZone, kitchenZone],
      ),
    );
    expect(find.byKey(const Key('floorplan-add')), findsNothing);
    await tester.tap(find.byKey(const Key('floorplan-item-z-s')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('floorplan-zone-save')), findsNothing);
    expect(find.byKey(const Key('floorplan-zone-delete')), findsNothing);
  });
}
