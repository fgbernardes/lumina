import 'package:flutter_test/flutter_test.dart';

import 'e2e_support.dart';

typedef _Go = Future<void> Function(WidgetTester tester, _World w);

/// Casa com um pouco de tudo, para cada ação ter com que trabalhar.
class _World {
  _World() {
    casa = server.openHouse('Casa', ana, [rui]);
  }
  final server = HouseServer();
  late final ana = server.register('Ana');
  late final rui = server.register('Rui');
  late final String casa;

  Future<void> open(WidgetTester tester, {Person? as}) async {
    final person = as ?? ana;
    final device = HouseDevice(server, signedInAs: person);
    await device.store.write(person.id, casa);
    await pickUp(tester, device);
  }
}

Future<void> _newTask(WidgetTester tester, {String? assignee}) async {
  await goTo(tester, 'Tarefas');
  await tapKey(tester, 'tasks-create');
  await write(tester, 'task-title', 'Aspirar');
  if (assignee != null) await choose(tester, 'task-assignee', assignee);
}

Future<void> _newExpense(WidgetTester tester) async {
  await goTo(tester, 'Despesas');
  await tapKey(tester, 'expenses-create');
  await write(tester, 'expenses-title', 'Renda');
  await write(tester, 'expenses-amount', '50');
}

Future<void> _proposal(WidgetTester tester, _World w) async {
  await goTo(tester, 'Luma');
  await tester.tap(find.text('Regras'));
  await tester.pumpAndSettle();
  await tapKey(tester, 'luma-add-rule');
  await write(tester, 'luma-rule-title', 'Lixo');
  await choose(tester, 'luma-rule-recurrence', 'Todos os dias');
  await tapKey(tester, 'luma-rule-rot-${w.rui.id}');
  await tapKey(tester, 'luma-rule-save');
  await tester.tap(find.text('Propostas'));
  await tester.pumpAndSettle();
}

/// Cada ação crítica: como lá chegar, o botão final e o pedido que envia.
final Map<String, (_Go, String Function(_World), String)> _critical = {
  'criar tarefa': (
    (t, w) => _newTask(t),
    (_) => 'task-create-submit',
    'create_task',
  ),
  'criar compra': (
    (t, w) async {
      await goTo(t, 'Compras');
      await tapKey(t, 'shopping-create');
      await write(t, 'shopping-name', 'Pão');
    },
    (_) => 'shopping-create-submit',
    'create_item',
  ),
  'criar despesa': (
    (t, w) => _newExpense(t),
    (_) => 'expenses-create-submit',
    'create_expense',
  ),
  'registar acerto': (
    (t, w) async {
      await _newExpense(t);
      await tapKey(t, 'expenses-create-submit');
      await tapKey(t, 'expenses-settle');
      await choose(t, 'expenses-settle-from', 'Rui');
      await choose(t, 'expenses-settle-to', 'Ana (tu)');
      await write(t, 'expenses-settle-amount', '25');
    },
    (_) => 'expenses-settle-submit',
    'create_settlement',
  ),
  'pedir proposta': (
    (t, w) => _proposal(t, w),
    (_) => 'luma-propose',
    'luma_propose',
  ),
  'aprovar proposta': (
    (t, w) async {
      await _proposal(t, w);
      await tapKey(t, 'luma-propose');
      await tapKey(t, 'luma-approve-${w.server.lastProposal.id}');
    },
    (w) => 'luma-approve-ok-${w.server.lastProposal.id}',
    'luma_approve',
  ),
  'rejeitar proposta': (
    (t, w) async {
      await _proposal(t, w);
      await tapKey(t, 'luma-propose');
      await tapKey(t, 'luma-reject-${w.server.lastProposal.id}');
    },
    (w) => 'luma-reject-ok-${w.server.lastProposal.id}',
    'luma_reject',
  ),
  'confirmar tarefa': (
    (t, w) async {
      await _newTask(t, assignee: 'Rui');
      await tapKey(t, 'task-create-submit');
      final id = w.server.task('Aspirar').id;
      await w.open(t, as: w.rui);
      await goTo(t, 'Tarefas');
      await tapKey(t, 'task-check-$id');
      await w.open(t);
      await goTo(t, 'Tarefas');
      await tapKey(t, 'task-tile-$id');
    },
    (_) => 'task-verify',
    'verify_task',
  ),
  'criar convite': (
    (t, w) async {
      await openFromHome(t, 'Membros');
      await tapKey(t, 'members-invite');
    },
    (_) => 'members-invite-create-confirm',
    'create_invite',
  ),
  'passar a posse': (
    (t, w) async {
      await openFromHome(t, 'Membros');
      await tapKey(t, 'members-actions-${w.rui.id}');
      await tapKey(t, 'members-transfer-${w.rui.id}');
    },
    (_) => 'members-transfer-confirm',
    'transfer_ownership',
  ),
  'guardar nome': (
    (t, w) async {
      await openFromHome(t, 'A minha conta');
      await write(t, 'account-name', 'Ana Maria');
      await t.pump();
    },
    (_) => 'account-save',
    'update_profile',
  ),
  'eliminar conta': (
    (t, w) async {
      await openFromHome(t, 'A minha conta');
      await tapKey(t, 'account-delete');
    },
    (_) => 'account-delete-confirm',
    'delete_my_account',
  ),
  'criar espaço': (
    (t, w) async {
      await t.tap(find.bySemanticsLabel(RegExp('^Espaço atual')));
      await t.pumpAndSettle();
      await tapKey(t, 'space-create');
      await write(t, 'space-name', 'Praia');
    },
    (_) => 'space-create-submit',
    'create_space',
  ),
};

void main() {
  group('duplo clique', () {
    for (final MapEntry(key: name, value: (go, button, write))
        in _critical.entries) {
      testWidgets('$name só segue uma vez', (tester) async {
        final w = _World();
        await w.open(tester);
        await go(tester, w);
        expect(await tapTwice(tester, w.server, button(w)), [write]);
      });
    }
  });

  group('sem ligação', () {
    for (final label in ['Tarefas', 'Compras', 'Despesas', 'Luma']) {
      testWidgets('$label avisa e recupera com «Tentar outra vez»', (
        tester,
      ) async {
        final w = _World();
        await w.open(tester);
        w.server.offline = true;
        await goTo(tester, label);
        final retry = find.text('Tentar outra vez');
        expect(retry, findsWidgets);
        w.server.offline = false;
        for (var i = 0; i < 4 && retry.evaluate().isNotEmpty; i++) {
          await tester.ensureVisible(retry.first);
          await tester.tap(retry.first);
          await tester.pumpAndSettle();
        }
        expect(retry, findsNothing);
      });
    }

    for (final label in ['Membros', 'Planta']) {
      testWidgets('$label avisa e recupera com «Tentar outra vez»', (
        tester,
      ) async {
        final w = _World();
        await w.open(tester);
        await goTo(tester, 'Início');
        w.server.offline = true;
        await openFromHome(tester, label);
        final retry = find.text('Tentar outra vez');
        expect(retry, findsWidgets);
        w.server.offline = false;
        for (var i = 0; i < 4 && retry.evaluate().isNotEmpty; i++) {
          await tester.ensureVisible(retry.last);
          await tester.tap(retry.last);
          await tester.pumpAndSettle();
        }
        expect(retry, findsNothing);
      });
    }

    testWidgets('o que se escreveu não se perde e segue à segunda', (
      tester,
    ) async {
      final w = _World();
      await w.open(tester);
      await _newExpense(tester);
      w.server.offline = true;
      await tapKey(tester, 'expenses-create-submit');
      expect(find.textContaining('Sem ligação à internet'), findsOneWidget);
      expect(find.text('Renda'), findsOneWidget);
      w.server.offline = false;
      await tapKey(tester, 'expenses-create-submit');
      expect(w.server.expense('Renda').amountCents, 5000);
    });

    testWidgets('sem resposta avisa que pode ter ficado guardado', (
      tester,
    ) async {
      final w = _World();
      await w.open(tester);
      await _newExpense(tester);
      w.server.lostReply = true;
      await tapKey(tester, 'expenses-create-submit');
      expect(find.textContaining('pode ter ficado guardado'), findsOneWidget);
      w.server.lostReply = false;
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      // Já lá está, sem ter de atualizar o ecrã.
      expect(find.text('Renda'), findsOneWidget);
    });
  });
}
