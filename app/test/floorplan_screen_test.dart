import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/zone_decoration.dart';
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
  FakeTasks? tasks,
  FakeZoneDecorations? decorations,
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
      decorations: decorations,
      floorplan: floorplan ?? FakeFloorplan(),
      tasks: tasks,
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
    await tester.tap(find.byKey(Key('floorplan-template-${t2Template.id}')));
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

  Future<void> applyT2(WidgetTester tester) async {
    await tester.tap(find.byKey(Key('floorplan-template-${t2Template.id}')));
    await tester.pump();
    await tester.pump();
  }

  group('S17: aplicar modelo quando já há planta', () {
    testWidgets('com zonas, pede confirmação e cancelar não aplica nada', (
      tester,
    ) async {
      final fp = FakeFloorplan(
        plan: emptyPlan,
        zones: [livingZone, kitchenZone],
      );
      await _pump(tester, floorplan: fp);
      await tester.tap(find.byKey(const Key('floorplan-templates')));
      await tester.pump();
      await tester.pump();
      await applyT2(tester);
      expect(find.byKey(const Key('floorplan-apply-confirm')), findsOneWidget);
      expect(
        find.textContaining('tarefas e as regras da Luma'),
        findsOneWidget,
      );
      expect(fp.calls.where((c) => c.startsWith('apply:')), isEmpty);
      await tester.tap(find.byKey(const Key('floorplan-apply-cancel')));
      await tester.pump();
      await tester.pump();
      expect(fp.calls.where((c) => c.startsWith('apply:')), isEmpty);
      expect(find.byKey(const Key('floorplan-apply-confirm')), findsNothing);
    });

    testWidgets('com zonas, confirmar aplica o modelo uma vez', (tester) async {
      final fp = FakeFloorplan(
        plan: emptyPlan,
        zones: [livingZone, kitchenZone],
      );
      await _pump(tester, floorplan: fp);
      await tester.tap(find.byKey(const Key('floorplan-templates')));
      await tester.pump();
      await tester.pump();
      await applyT2(tester);
      await tester.tap(find.byKey(const Key('floorplan-apply-confirm-ok')));
      await tester.pump();
      await tester.pump();
      expect(fp.calls.where((c) => c.startsWith('apply:')).length, 1);
    });

    testWidgets('sem planta, aplica sem pedir confirmação', (tester) async {
      final fp = FakeFloorplan();
      await _pump(tester, floorplan: fp);
      await tester.tap(find.byKey(const Key('floorplan-apply')));
      await tester.pump();
      await tester.pump();
      await applyT2(tester);
      expect(find.byKey(const Key('floorplan-apply-confirm')), findsNothing);
      expect(fp.calls, contains('apply:s1:${t2Template.id}'));
    });

    testWidgets('depois de aplicar, recarrega a lista de tarefas', (
      tester,
    ) async {
      final fp = FakeFloorplan(
        plan: emptyPlan,
        zones: [livingZone, kitchenZone],
      );
      final tasks = FakeTasks();
      await _pump(tester, floorplan: fp, tasks: tasks);
      final before = tasks.calls.where((c) => c == 'list:s1').length;
      expect(before, greaterThan(0));
      await tester.tap(find.byKey(const Key('floorplan-templates')));
      await tester.pump();
      await tester.pump();
      await applyT2(tester);
      await tester.tap(find.byKey(const Key('floorplan-apply-confirm-ok')));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      final after = tasks.calls.where((c) => c == 'list:s1').length;
      expect(after, greaterThan(before));
    });
  });

  group('S18: toques duplos', () {
    testWidgets('dois toques em «Começar em branco» criam a planta uma vez', (
      tester,
    ) async {
      final fp = FakeFloorplan();
      await _pump(tester, floorplan: fp);
      // Segura a operação a meio para os dois toques acontecerem em curso.
      fp.gate = Completer<void>();
      await tester.tap(find.byKey(const Key('floorplan-blank')));
      await tester.tap(
        find.byKey(const Key('floorplan-blank')),
        warnIfMissed: false,
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      fp.gate!.complete();
      await tester.pump();
      expect(fp.calls.where((c) => c == 'blank:s1').length, 1);
    });

    testWidgets('dois toques em «Adicionar divisão» sem planta criam uma vez', (
      tester,
    ) async {
      final fp = FakeFloorplan();
      await _pump(tester, floorplan: fp);
      fp.gate = Completer<void>();
      await tester.tap(find.byKey(const Key('floorplan-add')));
      await tester.tap(
        find.byKey(const Key('floorplan-add')),
        warnIfMissed: false,
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      await tester.pump();
      fp.gate!.complete();
      await tester.pump();
      expect(fp.calls.where((c) => c == 'blank:s1').length, 1);
      expect(find.byKey(const Key('floorplan-zone-name')), findsOneWidget);
    });

    testWidgets('dois toques em «Adicionar divisão» abrem um só diálogo', (
      tester,
    ) async {
      final fp = FakeFloorplan(
        plan: emptyPlan,
        zones: [livingZone, kitchenZone],
      );
      await _pump(tester, floorplan: fp);
      await tester.tap(find.byKey(const Key('floorplan-add')));
      await tester.tap(
        find.byKey(const Key('floorplan-add')),
        warnIfMissed: false,
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('floorplan-zone-name')), findsOneWidget);
    });

    testWidgets('dois toques num modelo aplicam o modelo uma vez', (
      tester,
    ) async {
      final fp = FakeFloorplan();
      await _pump(tester, floorplan: fp);
      await tester.tap(find.byKey(const Key('floorplan-apply')));
      await tester.pump();
      await tester.pump();
      final tile = find.byKey(Key('floorplan-template-${t2Template.id}'));
      await tester.tap(tile);
      await tester.tap(tile, warnIfMissed: false);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(fp.calls.where((c) => c.startsWith('apply:')).length, 1);
    });

    testWidgets('dois toques em «Aplicar um modelo» abrem um só diálogo', (
      tester,
    ) async {
      final fp = FakeFloorplan();
      await _pump(tester, floorplan: fp);
      fp.gate = Completer<void>();
      await tester.tap(find.byKey(const Key('floorplan-apply')));
      await tester.tap(
        find.byKey(const Key('floorplan-apply')),
        warnIfMissed: false,
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      fp.gate!.complete();
      await tester.pump();
      expect(find.text('Escolher um modelo'), findsOneWidget);
      expect(fp.calls.where((c) => c == 'templates').length, 1);
    });
  });

  group('S20: editar zona com chave de modelo', () {
    String nameFieldText(WidgetTester tester) => tester
        .widget<TextField>(find.byKey(const Key('floorplan-zone-name')))
        .controller!
        .text;

    testWidgets('mostra o rótulo traduzido em vez da chave', (tester) async {
      final fp = FakeFloorplan(
        plan: emptyPlan,
        zones: [livingZone, kitchenZone],
      );
      await _pump(tester, floorplan: fp);
      await tester.tap(find.byKey(const Key('floorplan-item-z-k')));
      await tester.pump();
      await tester.pump();
      expect(nameFieldText(tester), 'Cozinha');
      expect(find.text('zone.kitchen'), findsNothing);
    });

    testWidgets('sem alterar o nome, guarda a chave original', (tester) async {
      final fp = FakeFloorplan(
        plan: emptyPlan,
        zones: [livingZone, kitchenZone],
      );
      await _pump(tester, floorplan: fp);
      await tester.tap(find.byKey(const Key('floorplan-item-z-k')));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byKey(const Key('floorplan-zone-save')));
      await tester.pump();
      await tester.pump();
      expect(fp.calls, contains('update:z-k'));
      expect(fp.zones.firstWhere((z) => z.id == 'z-k').name, 'zone.kitchen');
      expect(find.text('Cozinha'), findsWidgets);
    });

    testWidgets('ao alterar o nome, guarda o texto novo', (tester) async {
      final fp = FakeFloorplan(
        plan: emptyPlan,
        zones: [livingZone, kitchenZone],
      );
      await _pump(tester, floorplan: fp);
      await tester.tap(find.byKey(const Key('floorplan-item-z-k')));
      await tester.pump();
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('floorplan-zone-name')),
        'Cozinha de fora',
      );
      await tester.tap(find.byKey(const Key('floorplan-zone-save')));
      await tester.pump();
      await tester.pump();
      expect(fp.zones.firstWhere((z) => z.id == 'z-k').name, 'Cozinha de fora');
      expect(find.text('Cozinha de fora'), findsWidgets);
    });
  });

  group('K3 e W12', () {
    testWidgets('Apagar uma zona pede confirmação', (tester) async {
      final fp = FakeFloorplan(
        plan: emptyPlan,
        zones: [livingZone, kitchenZone],
      );
      final tasks = FakeTasks();
      final luma = FakeLumaStore();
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
          localized(child: const FloorplanScreen()),
          auth: FakeAuth(signedIn: true),
          members: FakeSpaceMembers(_members),
          floorplan: fp,
          tasks: tasks,
          luma: luma,
          rpc: rpc,
        ),
      );
      final c = ProviderScope.containerOf(
        tester.element(find.byType(FloorplanScreen)),
      );
      await c.read(currentSpaceProvider.notifier).select('s1');
      await c.read(tasksForSpaceProvider('s1').future);
      await c.read(lumaRulesForSpaceProvider('s1').future);
      await c.read(lumaProposalsForSpaceProvider('s1').future);
      await c.read(myDashboardProvider('s1').future);
      await c.read(spaceDashboardProvider('s1').future);
      final mySub = c.listen(myDashboardProvider('s1'), (_, _) {});
      final spaceSub = c.listen(spaceDashboardProvider('s1'), (_, _) {});
      final rulesSub = c.listen(lumaRulesForSpaceProvider('s1'), (_, _) {});
      addTearDown(mySub.close);
      addTearDown(spaceSub.close);
      addTearDown(rulesSub.close);
      await tester.pumpAndSettle();
      final dashBefore = rpc.calls.length;
      final tasksBefore = tasks.calls.length;

      await tester.tap(find.byKey(const Key('floorplan-item-z-k')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('floorplan-zone-delete')));
      await tester.pumpAndSettle();
      expect(find.text('Apagar esta divisão?'), findsOneWidget);
      expect(find.textContaining('ficam sem divisão'), findsOneWidget);
      expect(find.textContaining('regras da Luma'), findsOneWidget);
      expect(fp.calls, isNot(contains('delete:z-k')));

      await tester.tap(find.byKey(const Key('floorplan-zone-delete-confirm')));
      await tester.pumpAndSettle();
      expect(fp.calls, contains('delete:z-k'));
      expect(tasks.calls.length, greaterThan(tasksBefore));
      expect(rpc.calls.length, greaterThanOrEqualTo(dashBefore + 2));
    });

    testWidgets('Cancelar não apaga a zona', (tester) async {
      final fp = FakeFloorplan(
        plan: emptyPlan,
        zones: [livingZone, kitchenZone],
      );
      await _pump(tester, floorplan: fp);
      await tester.tap(find.byKey(const Key('floorplan-item-z-k')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('floorplan-zone-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar').last);
      await tester.pumpAndSettle();
      expect(fp.calls, isNot(contains('delete:z-k')));
      expect(fp.zones.any((z) => z.id == 'z-k'), isTrue);
    });

    testWidgets(
      'Com decoração, diz que também se perde, e tocar fora cancela',
      (tester) async {
        final fp = FakeFloorplan(
          plan: emptyPlan,
          zones: [livingZone, kitchenZone],
        );
        await _pump(
          tester,
          floorplan: fp,
          decorations: FakeZoneDecorations({
            'z-k': ZoneDecoration(floorKey: 'floor_tile_mint'),
          }),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('floorplan-item-z-k')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('floorplan-zone-delete')));
        await tester.pumpAndSettle();
        expect(find.textContaining('também são apagados'), findsOneWidget);
        expect(find.textContaining('não pode ser anulada'), findsOneWidget);

        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('floorplan-zone-delete-confirm')),
          findsNothing,
        );
        expect(fp.calls, isNot(contains('delete:z-k')));
      },
    );

    testWidgets('W12: onRefresh com erro não deixa exceção por tratar', (
      tester,
    ) async {
      final fp = FakeFloorplan(plan: emptyPlan, zones: [livingZone]);
      await _pump(tester, floorplan: fp);
      fp.error = Exception('SocketException: sem rede');
      final indicator = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator),
      );
      await indicator.onRefresh();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });
}
