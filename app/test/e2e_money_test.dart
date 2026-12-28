import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/formatters.dart';

import 'e2e_support.dart';

void main() {
  late HouseServer server;
  late Person ana, rui, eva;
  late String casa;

  /// Casa de três, com a app da [person] já aberta em Despesas.
  Future<void> openExpenses(
    WidgetTester tester,
    Person person, {
    Size size = commonPhone,
    ThemeMode mode = ThemeMode.light,
  }) async {
    final device = HouseDevice(server, signedInAs: person);
    await device.store.write(person.id, casa);
    await pickUp(tester, device, size: size, mode: mode);
    await goTo(tester, 'Despesas');
  }

  Future<void> startExpense(
    WidgetTester tester,
    String title,
    String amount,
  ) async {
    await tapKey(tester, 'expenses-create');
    await write(tester, 'expenses-title', title);
    await write(tester, 'expenses-amount', amount);
  }

  int total() => balancesSum(server, casa, [ana, rui, eva]);

  setUp(() {
    server = HouseServer();
    ana = server.register('Ana');
    rui = server.register('Rui');
    eva = server.register('Eva');
    casa = server.openHouse('Casa', ana, [rui, eva]);
  });

  testWidgets('rateio igual, por pesos e exato, com acerto até zero', (
    tester,
  ) async {
    await openExpenses(tester, ana);

    // 100 € por três: um cêntimo a mais para alguém, nunca perdido.
    await startExpense(tester, 'Supermercado', '100');
    await tapKey(tester, 'expenses-create-submit');
    final parts = server.shares('Supermercado').values.toList()..sort();
    expect(parts, [3333, 3333, 3334]);
    expect(total(), 0);

    await startExpense(tester, 'Internet', '40');
    await choose(tester, 'expenses-split', 'Pesos');
    await write(tester, 'expenses-weight-${ana.id}', '2');
    await tapKey(tester, 'expenses-create-submit');
    expect(server.shares('Internet'), {
      ana.id: 2000,
      rui.id: 1000,
      eva.id: 1000,
    });

    await startExpense(tester, 'Jantar', '30');
    await choose(tester, 'expenses-split', 'Valores exatos');
    await write(tester, 'expenses-exact-${ana.id}', '10');
    await write(tester, 'expenses-exact-${rui.id}', '10');
    await write(tester, 'expenses-exact-${eva.id}', '9');
    await tapKey(tester, 'expenses-create-submit');
    expect(find.text('As partes têm de somar o total.'), findsOneWidget);
    expect(server.writes.where((w) => w == 'create_expense'), hasLength(2));
    await write(tester, 'expenses-exact-${eva.id}', '10');
    await tapKey(tester, 'expenses-create-submit');
    expect(total(), 0);

    // O Rui paga o que deve e fica a zeros.
    final debt = -server.balance(casa, rui.id);
    expect(debt, greaterThan(0));
    await openExpenses(tester, rui, mode: ThemeMode.dark);
    expect(find.text('Deves ${formatEuros(debt)}'), findsOneWidget);
    await openExpenses(tester, ana);
    await tapKey(tester, 'expenses-settle');
    await choose(tester, 'expenses-settle-from', 'Rui');
    await choose(tester, 'expenses-settle-to', 'Ana (tu)');
    await write(
      tester,
      'expenses-settle-amount',
      '${debt ~/ 100},${(debt % 100).toString().padLeft(2, '0')}',
    );
    await tapKey(tester, 'expenses-settle-submit');
    expect(server.balance(casa, rui.id), 0);
    expect(total(), 0);

    // Apagar o acerto repõe a dívida.
    final settlement = server.allSettlements.single.id;
    await tapKey(tester, 'settlements-menu-$settlement');
    await tapKey(tester, 'settlements-delete-$settlement');
    await tapKey(tester, 'settlements-delete-confirm');
    expect(server.balance(casa, rui.id), -debt);
  });

  testWidgets('o limite de 1 000 000,00 € aceita-se e mais um cêntimo não', (
    tester,
  ) async {
    await openExpenses(tester, ana, size: narrowPhone, mode: ThemeMode.dark);
    await startExpense(tester, 'Casa nova', '1000000,01');
    await tapKey(tester, 'expenses-create-submit');
    expect(find.textContaining('Escreve um valor em euros'), findsOneWidget);
    expect(server.writes, isEmpty);
    await write(tester, 'expenses-amount', '1000000');
    await tapKey(tester, 'expenses-create-submit');
    expect(server.expense('Casa nova').amountCents, 100000000);
    expect(total(), 0);

    // Apagar pede confirmação e devolve o saldo a zero.
    final id = server.expense('Casa nova').id;
    await tapKey(tester, 'expenses-menu-$id');
    await tapKey(tester, 'expenses-delete-$id');
    expect(server.writes, ['create_expense']);
    await tapKey(tester, 'expenses-delete-confirm');
    expect(server.balance(casa, ana.id), 0);
  });

  testWidgets('conta: mudar o nome, eliminar e o que fica para os outros', (
    tester,
  ) async {
    await openExpenses(tester, ana);
    await startExpense(tester, 'Renda', '90');
    await tapKey(tester, 'expenses-create-submit');
    await openFromHome(tester, 'A minha conta');
    await write(tester, 'account-name', 'Ana Maria');
    await tapKey(tester, 'account-save');
    await expectMessage(tester, 'Nome atualizado.');

    await tapKey(tester, 'account-delete');
    await tapKey(tester, 'account-delete-confirm');
    expect(server.hasPerson('ana@exemplo.pt'), isFalse);
    expect(find.byKey(const Key('auth-email')), findsOneWidget);
    await write(tester, 'auth-email', 'ana@exemplo.pt');
    await write(tester, 'auth-password', 'segredo1');
    await tapKey(tester, 'auth-submit');
    expect(find.text('Email ou palavra-passe errados.'), findsOneWidget);

    // A casa continua, com novo dono e as contas intactas.
    expect(server.roleIn(casa, rui)?.$2, 'owner');
    await openExpenses(tester, rui);
    expect(find.text('Renda'), findsOneWidget);
    expect(find.textContaining('Membro removido'), findsWidgets);

    // Quando sai a última pessoa, a casa desaparece.
    for (final last in [rui, eva]) {
      await openExpenses(tester, last);
      await openFromHome(tester, 'A minha conta');
      await tapKey(tester, 'account-delete');
      await tapKey(tester, 'account-delete-confirm');
    }
    expect(server.spaceNames, isEmpty);
  });
}
