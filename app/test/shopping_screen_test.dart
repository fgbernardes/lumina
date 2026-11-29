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
      quantity: status == ShoppingStatus.needed && id == 'q' ? 2 : 1,
      unit: id == 'q' ? 'un' : null,
      status: status,
      createdAt: DateTime.utc(2026, 11, 29),
      boughtAt: status == ShoppingStatus.bought
          ? DateTime.utc(2026, 11, 29, 12)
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
    expect(find.byKey(const Key('shopping-create')), findsNothing);
  });

  testWidgets('lista vazia', (tester) async {
    await _pump(tester, FakeShopping());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shopping-empty')), findsOneWidget);
  });

  testWidgets('secções e quantidade', (tester) async {
    await _pump(
      tester,
      FakeShopping([
        _item('q', 'Lâmpadas', ShoppingStatus.needed),
        _item('b', 'Leite', ShoppingStatus.bought),
        _item('c', 'Pão', ShoppingStatus.cancelled),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shopping-section-needed')), findsOneWidget);
    expect(find.byKey(const Key('shopping-section-bought')), findsOneWidget);
    expect(find.byKey(const Key('shopping-section-cancelled')), findsOneWidget);
    expect(find.text('2 un'), findsOneWidget);
  });

  testWidgets('cria um item', (tester) async {
    final shopping = FakeShopping();
    await _pump(tester, shopping);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shopping-create')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('shopping-name')),
      'Detergente',
    );
    await tester.tap(find.byKey(const Key('shopping-create-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Detergente'), findsOneWidget);
    expect(shopping.calls.any((c) => c.startsWith('create:s1:')), isTrue);
  });

  testWidgets('marca como comprada', (tester) async {
    final shopping = FakeShopping([_item('n1', 'Café', ShoppingStatus.needed)]);
    await _pump(tester, shopping);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shopping-check-n1')));
    await tester.pumpAndSettle();
    expect(shopping.calls, contains('bought:n1'));
    expect(find.byKey(const Key('shopping-section-bought')), findsOneWidget);
  });
}
