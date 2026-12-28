import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/zone_decoration.dart';

import 'package:lumina/features/avatars/avatar_editor.dart';
import 'package:lumina/shared/avatars/avatar_view.dart';

import 'e2e_support.dart';

/// Casa com a Ana (dona) e o Rui (membro), cada um com a app já na casa.
class _Home {
  _Home() {
    casa = server.openHouse('Casa', ana, [rui]);
  }
  final server = HouseServer();
  late final ana = server.register('Ana');
  late final rui = server.register('Rui');
  late final String casa;
  late final anaDevice = HouseDevice(server, signedInAs: ana);
  late final ruiDevice = HouseDevice(server, signedInAs: rui);

  Future<void> settleIn() async {
    await anaDevice.store.write(ana.id, casa);
    await ruiDevice.store.write(rui.id, casa);
  }
}

void main() {
  testWidgets('divisões: modelo, divisão nova, sobreposição, tarefa e apagar', (
    tester,
  ) async {
    final home = _Home();
    final server = home.server;
    await home.settleIn();
    await pickUp(tester, home.anaDevice);
    await openFromHome(tester, 'Planta');
    await tapKey(tester, 'floorplan-apply');
    await tapKey(
      tester,
      'floorplan-template-a0000000-0000-0000-0000-000000000001',
    );
    expect(server.allZones, hasLength(7));

    // A planta está cheia: uma divisão nova sem lugar livre é recusada.
    await tapKey(tester, 'floorplan-add');
    await write(tester, 'floorplan-zone-name', 'Despensa');
    await tapKey(tester, 'floorplan-zone-save');
    expect(server.allZones, hasLength(7));
    expect(find.byKey(const Key('floorplan-zone-error')), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    // Apaga a lavandaria e a divisão nova já cabe no lugar dela.
    final laundry = server.zone('zone.laundry').id;
    await tapKey(tester, 'floorplan-item-$laundry');
    await tapKey(tester, 'floorplan-zone-delete');
    expect(
      find.text(
        'As tarefas e as regras da Luma ligadas a esta divisão ficam sem '
        'divisão. Esta ação não pode ser anulada.',
      ),
      findsOneWidget,
    );
    await tapKey(tester, 'floorplan-zone-delete-confirm');
    expect(server.allZones, hasLength(6));
    await tapKey(tester, 'floorplan-add');
    await write(tester, 'floorplan-zone-name', 'Despensa');
    for (final (field, value) in const [
      ('x', '9'),
      ('y', '10'),
      ('width', '3'),
      ('height', '2'),
    ]) {
      await write(tester, 'floorplan-zone-$field', value);
    }
    await tapKey(tester, 'floorplan-zone-save');
    expect(server.zone('Despensa').y, 10);

    // Uma tarefa nessa divisão conta no painel e fica sem divisão se ela desaparece.
    await goBack(tester);
    await goTo(tester, 'Tarefas');
    await tapKey(tester, 'tasks-create');
    await write(tester, 'task-title', 'Arrumar prateleiras');
    await choose(tester, 'task-zone', 'Despensa');
    await tapKey(tester, 'task-create-submit');
    final zone = server.zone('Despensa').id;
    expect(server.task('Arrumar prateleiras').zoneId, zone);
    await openFromHome(tester, 'Planta');
    expect(
      find.descendant(
        of: await reveal(tester, 'floorplan-item-$zone'),
        matching: find.textContaining('1 tarefa por fazer'),
      ),
      findsOneWidget,
    );
    await tapKey(tester, 'floorplan-item-$zone');
    await tapKey(tester, 'floorplan-zone-delete');
    await tapKey(tester, 'floorplan-zone-delete-confirm');
    expect(server.task('Arrumar prateleiras').zoneId, isNull);
  });

  testWidgets('decoração: a Ana decora, o Rui vê e o modelo novo limpa', (
    tester,
  ) async {
    final home = _Home();
    final server = home.server;
    await home.settleIn();
    await pickUp(tester, home.anaDevice);
    await openFromHome(tester, 'Planta');
    await tapKey(tester, 'floorplan-apply');
    const template = 'floorplan-template-a0000000-0000-0000-0000-000000000001';
    await tapKey(tester, template);
    final kitchen = server.zone('zone.kitchen').id;

    // A Ana põe um fogão e guarda. Volta à planta sem mais perguntas.
    await tapKey(tester, 'floorplan-item-$kitchen');
    await tapKey(tester, 'floorplan-zone-customize');
    await tapKey(tester, 'decor-item-stove');
    await tapKey(tester, 'decor-add');
    await tapKey(tester, 'decor-item-plant_fern');
    await tapKey(tester, 'decor-add');
    await tapKey(tester, 'decor-color');
    await tapKey(tester, 'decor-paint-pot-color_lavender');
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();
    expect(server.decorationOf('zone.kitchen'), isNull);
    await tapKey(tester, 'decor-save');
    await expectMessage(tester, 'Divisão guardada.');
    final saved = server.decorationOf('zone.kitchen')!.objects;
    expect([for (final o in saved) o.item], [DecorItem.stove, DecorItem.fern]);
    expect(saved.last.colors, {'pot': 'color_lavender'});
    expect(find.textContaining('2 objetos'), findsOneWidget);

    // O Rui vê o mesmo, sem o botão de personalizar, e rega a planta.
    await pickUp(tester, home.ruiDevice);
    await openFromHome(tester, 'Planta');
    expect(find.textContaining('2 objetos'), findsOneWidget);
    await tapKey(tester, 'floorplan-item-$kitchen');
    expect(find.text('Personalizar divisão'), findsNothing);
    await tapKey(tester, 'plant-water-${saved.last.id}');
    expect(find.text('Regaste: Feto.'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();

    // Trocar de modelo avisa e apaga a decoração.
    await pickUp(tester, home.anaDevice);
    await openFromHome(tester, 'Planta');
    await tapKey(tester, 'floorplan-templates');
    await tapKey(tester, template);
    expect(
      find.textContaining('A decoração das divisões atuais também é apagada.'),
      findsOneWidget,
    );
    await tapKey(tester, 'floorplan-apply-confirm-ok');
    expect(server.decorationOf('zone.kitchen'), isNull);
    expect(find.textContaining('2 objetos'), findsNothing);
  });

  testWidgets('tarefa com material em falta, compra, confirmação e pontos', (
    tester,
  ) async {
    final home = _Home();
    final server = home.server;
    await home.settleIn();

    // A Ana distribui a tarefa.
    await pickUp(
      tester,
      home.anaDevice,
      size: narrowPhone,
      mode: ThemeMode.dark,
    );
    await goTo(tester, 'Tarefas');
    await tapKey(tester, 'tasks-create');
    await write(tester, 'task-title', 'Lavar a loiça');
    await pickToday(tester, 'task-due');
    await choose(tester, 'task-assignee', 'Rui');
    await write(tester, 'task-points-input', '50');
    await tapKey(tester, 'task-create-submit');
    final id = server.task('Lavar a loiça').id;
    expect(server.task('Lavar a loiça').assigneeId, home.rui.id);

    // O Rui vê-a, regista o que falta e não a consegue confirmar sozinho.
    await pickUp(
      tester,
      home.ruiDevice,
      size: narrowPhone,
      mode: ThemeMode.dark,
    );
    await tapKey(tester, 'my-open');
    await tapKey(tester, 'task-tile-$id');
    await tapKey(tester, 'supply-create');
    await write(tester, 'supply-name', 'Detergente');
    await tapKey(tester, 'supply-create-submit');
    expect(server.item('Detergente').sourceTaskId, id);

    // A Ana compra: o material deixa de faltar.
    await pickUp(tester, home.anaDevice);
    await goTo(tester, 'Compras');
    expect(find.text('Da tarefa: Lavar a loiça'), findsOneWidget);
    await tapKey(tester, 'shopping-check-${server.item('Detergente').id}');
    expect(server.item('Detergente').status, ShoppingStatus.bought);
    expect(server.supply('Detergente').isMissing, isFalse);

    await pickUp(tester, home.ruiDevice);
    await goTo(tester, 'Tarefas');
    await tapKey(tester, 'task-check-$id');
    expect(server.task('Lavar a loiça').status, TaskStatus.done);
    await tapKey(tester, 'task-tile-$id');
    expect(find.byKey(const Key('task-verify')), findsNothing);
    expect(server.pointsOf(home.rui), isEmpty);

    // A Ana confirma: 50 pontos e 10 de bónus por acabar a tempo.
    await pickUp(tester, home.anaDevice);
    await goTo(tester, 'Tarefas');
    await tapKey(tester, 'task-tile-$id');
    await tapKey(tester, 'task-verify');
    expect([for (final e in server.pointsOf(home.rui)) e.points], [50, 10]);

    await pickUp(tester, home.ruiDevice);
    await tapKey(tester, 'my-points');
    expect(
      find.descendant(
        of: find.byKey(const Key('points-total')),
        matching: find.textContaining('60'),
      ),
      findsOneWidget,
    );

    // Reabrir estorna os pontos.
    await pickUp(tester, home.anaDevice);
    await goTo(tester, 'Tarefas');
    await tapKey(tester, 'task-tile-$id');
    await tapKey(tester, 'task-reopen');
    expect(server.pointsOf(home.rui).last.points, -60);
    expect(server.task('Lavar a loiça').status, TaskStatus.todo);
  });

  testWidgets('fora de prazo não há bónus e quem não é admin cria a 0 pontos', (
    tester,
  ) async {
    final home = _Home();
    final server = home.server;
    await home.settleIn();
    await pickUp(tester, home.ruiDevice);
    await goTo(tester, 'Tarefas');
    await tapKey(tester, 'tasks-create');
    expect(find.byKey(const Key('task-points-input')), findsNothing);
    expect(find.byKey(const Key('task-assignee')), findsNothing);
    await write(tester, 'task-title', 'Regar as plantas');
    await pickToday(tester, 'task-due');
    await tapKey(tester, 'task-create-submit');
    expect(server.task('Regar as plantas').points, 0);

    await pickUp(tester, home.anaDevice);
    await goTo(tester, 'Tarefas');
    final id = server.task('Regar as plantas').id;
    await tapKey(tester, 'task-tile-$id');
    await write(tester, 'task-points-input', '20');
    await tapKey(tester, 'task-points-save');
    await choose(tester, 'task-assignee', 'Rui');

    server.now = server.now.add(const Duration(days: 2));
    await pickUp(tester, home.ruiDevice);
    expect(find.byKey(const Key('my-overdue')), findsOneWidget);
    await goTo(tester, 'Tarefas');
    await tapKey(tester, 'task-check-$id');
    await pickUp(tester, home.anaDevice);
    await goTo(tester, 'Tarefas');
    await tapKey(tester, 'task-tile-$id');
    await tapKey(tester, 'task-verify');
    expect([for (final e in server.pointsOf(home.rui)) e.points], [20]);
  });

  testWidgets('Luma: regra em rotação, rejeitar, aprovar e não repetir', (
    tester,
  ) async {
    final home = _Home();
    final server = home.server;
    await home.settleIn();
    await pickUp(tester, home.anaDevice, mode: ThemeMode.dark);
    await goTo(tester, 'Luma');
    await tester.tap(find.text('Regras'));
    await tester.pumpAndSettle();
    await tapKey(tester, 'luma-add-rule');
    await write(tester, 'luma-rule-title', 'Levar o lixo');
    await write(tester, 'luma-rule-points', '5');
    await choose(tester, 'luma-rule-recurrence', 'Todos os dias');
    await choose(tester, 'luma-rule-mode', 'Rotação');
    await tapKey(tester, 'luma-rule-rot-${home.ana.id}');
    await tapKey(tester, 'luma-rule-rot-${home.rui.id}');
    await tapKey(tester, 'luma-rule-save');
    expect(server.rule('Levar o lixo').members, hasLength(2));

    await tester.tap(find.text('Propostas'));
    await tester.pumpAndSettle();
    await tapKey(tester, 'luma-propose');
    expect(server.lastProposal.items, isNotEmpty);
    await tapKey(tester, 'luma-reject-${server.lastProposal.id}');
    await tapKey(tester, 'luma-reject-ok-${server.lastProposal.id}');
    await expectMessage(tester, 'A proposta foi rejeitada.');
    expect(server.allTasks, isEmpty);

    await tapKey(tester, 'luma-propose');
    final proposal = server.lastProposal;
    await tapKey(tester, 'luma-approve-${proposal.id}');
    await tapKey(tester, 'luma-approve-ok-${proposal.id}');
    expect(server.allTasks, hasLength(proposal.items.length));
    expect(
      {for (final t in server.allTasks) t.assigneeId},
      {home.ana.id, home.rui.id},
    );

    // O mesmo período outra vez: o servidor recusa e a app explica.
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await tapKey(tester, 'luma-propose');
    expect(
      find.text('Este registo já existe ou entra em conflito com outro.'),
      findsOneWidget,
    );
    expect(server.allProposals, hasLength(2));

    // O Rui recebe a sua parte, mas não gere propostas.
    await pickUp(tester, home.ruiDevice);
    expect(find.byKey(const Key('my-open')), findsOneWidget);
    await goTo(tester, 'Luma');
    expect(find.byKey(const Key('luma-admin-only')), findsOneWidget);
  });

  testWidgets('avatares: a Ana cria o seu e o Rui vê-o nos Membros', (
    tester,
  ) async {
    final home = _Home();
    await home.settleIn();
    await pickUp(tester, home.anaDevice);
    await openFromHome(tester, 'A minha conta');
    await tapKey(tester, 'account-avatars');
    await tapKey(tester, 'avatars-mine');
    await tester.tap(find.byKey(AvatarEditorKeys.surprise));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(AvatarEditorKeys.save));
    await tester.pumpAndSettle();
    final saved = home.server.allAvatars.single;
    expect(saved.ownerId, home.ana.id);

    await pickUp(tester, home.ruiDevice);
    await openFromHome(tester, 'Membros');
    expect(
      tester
          .widget<LuminaLayeredAvatar>(find.byType(LuminaLayeredAvatar).first)
          .recipe,
      saved.recipe,
    );
  });
}
