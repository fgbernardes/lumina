import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:lumina/features/shopping/shopping_screen.dart';

import 'fakes.dart';

ShoppingItem _item(String id, String name, ShoppingStatus status) =>
    ShoppingItem(
      id: id,
      spaceId: 's1',
      name: name,
      status: status,
      createdAt: DateTime.utc(2026, 11, 1),
      boughtAt: status == ShoppingStatus.bought
          ? DateTime.utc(2026, 11, 2)
          : null,
    );

Future<void> _pump(
  WidgetTester tester,
  FakeShopping shopping, {
  String? space = 's1',
}) async {
  await tester.pumpWidget(
    scoped(localized(child: const ShoppingScreen()), shopping: shopping),
  );
  if (space != null) {
    final c = ProviderScope.containerOf(
      tester.element(find.byType(ShoppingScreen)),
    );
    await c.read(currentSpaceProvider.notifier).select(space);
  }
  await tester.pump();
}

void main() {
  testWidgets('sem espaço pede para escolher um', (tester) async {
    await _pump(tester, FakeShopping(), space: null);
    expect(find.text('Ainda não escolheste um espaço.'), findsOneWidget);
    expect(find.text('Escolher espaço'), findsOneWidget);
    expect(find.byKey(const Key('shopping-create')), findsNothing);
  });

  testWidgets('lista vazia', (tester) async {
    await _pump(tester, FakeShopping());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shopping-empty')), findsOneWidget);
    expect(
      find.text('Ainda não há nada para comprar. Adiciona o primeiro artigo.'),
      findsOneWidget,
    );
  });

  testWidgets('separa por comprar e comprados', (tester) async {
    await _pump(
      tester,
      FakeShopping([
        _item('i1', 'Leite', ShoppingStatus.needed),
        _item('i2', 'Pão', ShoppingStatus.bought),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shopping-section-needed')), findsOneWidget);
    expect(find.byKey(const Key('shopping-section-bought')), findsOneWidget);
    expect(find.text('Por comprar'), findsOneWidget);
    expect(find.text('Comprados'), findsOneWidget);
    expect(find.text('Leite'), findsOneWidget);
    expect(find.text('Pão'), findsOneWidget);
    expect(find.byKey(const Key('shopping-check-i1')), findsOneWidget);
    expect(find.byKey(const Key('shopping-check-i2')), findsOneWidget);
  });

  testWidgets('criar com nome válido mostra o item', (tester) async {
    final shopping = FakeShopping();
    await _pump(tester, shopping);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shopping-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shopping-create-submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('O nome tem de ter entre 1 e 80 caracteres.'),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const Key('shopping-name')), '  Leite  ');
    await tester.tap(find.byKey(const Key('shopping-create-submit')));
    await tester.pumpAndSettle();
    expect(shopping.calls, contains('create:s1:Leite'));
    expect(find.text('Leite'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('tocar fora durante a gravação não fecha a janela', (
    tester,
  ) async {
    final gate = Completer<void>();
    final shopping = FakeShopping()..createGate = gate;
    await _pump(tester, shopping);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shopping-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('shopping-name')), 'Leite');
    await tester.tap(find.byKey(const Key('shopping-create-submit')));
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tapAt(const Offset(8, 8));
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Leite'), findsOneWidget);
  });

  testWidgets('concluir chama markBought com o id', (tester) async {
    final shopping = FakeShopping([
      _item('i1', 'Leite', ShoppingStatus.needed),
    ]);
    await _pump(tester, shopping);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shopping-check-i1')));
    await tester.pumpAndSettle();
    expect(shopping.calls, contains('bought:i1'));
    expect(find.byKey(const Key('shopping-section-bought')), findsOneWidget);
  });

  testWidgets('erro de carga com Tentar outra vez', (tester) async {
    final shopping = FakeShopping([_item('i1', 'Leite', ShoppingStatus.needed)])
      ..listError = Exception('rede');
    await _pump(tester, shopping);
    await tester.pumpAndSettle();
    expect(
      find.text('Não deu para carregar a lista de compras.'),
      findsOneWidget,
    );
    shopping.listError = null;
    await tester.tap(find.text('Tentar outra vez'));
    await tester.pumpAndSettle();
    expect(find.text('Leite'), findsOneWidget);
  });

  testWidgets(
    'mostra Cancelados e cabeçalhos vazios de Por comprar/Comprados',
    (tester) async {
      await _pump(
        tester,
        FakeShopping([_item('c1', 'Item morto', ShoppingStatus.cancelled)]),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shopping-empty')), findsNothing);
      expect(find.byKey(const Key('shopping-section-needed')), findsOneWidget);
      expect(find.byKey(const Key('shopping-section-bought')), findsOneWidget);
      expect(
        find.byKey(const Key('shopping-section-cancelled')),
        findsOneWidget,
      );
      expect(find.text('Cancelados'), findsOneWidget);
      expect(find.text('Item morto'), findsOneWidget);
      expect(find.byKey(const Key('shopping-check-c1')), findsNothing);
    },
  );

  testWidgets('mostra a tarefa de origem no item de compras', (tester) async {
    await _pump(
      tester,
      FakeShopping([
        ShoppingItem(
          id: 'i1',
          spaceId: 's1',
          name: 'Detergente',
          status: ShoppingStatus.needed,
          createdAt: DateTime.utc(2026, 11, 1),
          sourceTaskId: 't1',
          sourceTaskTitle: 'Lavar a loiça',
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Detergente'), findsOneWidget);
    expect(find.text('Da tarefa: Lavar a loiça'), findsOneWidget);
  });
}
