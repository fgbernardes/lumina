import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/data/repositories/space_members_repository.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:lumina/domain/models/space_member.dart';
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
  AuthRepository? auth,
  SpaceMembersRepository? members,
}) async {
  await tester.pumpWidget(
    scoped(
      localized(child: const ShoppingScreen()),
      shopping: shopping,
      auth: auth,
      members: members,
    ),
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

  testWidgets(
    'R-10: quantidade/unidade no subtítulo, editar quantidade, cancelar e apagar',
    (tester) async {
      final shopping = FakeShopping([
        ShoppingItem(
          id: 'i1',
          spaceId: 's1',
          name: 'Leite',
          status: ShoppingStatus.needed,
          createdAt: DateTime.utc(2026, 11, 1),
          quantity: 2,
          unit: 'L',
          addedBy: 'u1',
        ),
      ]);
      await _pump(tester, shopping, auth: FakeAuth(signedIn: true));
      await tester.pumpAndSettle();

      // Decisão 22: subtítulo mostra 2 L
      expect(find.text('2 L'), findsOneWidget);

      // Editar quantidade: 1000 falha na validação, 4 grava
      await tester.tap(find.byKey(const Key('shopping-menu-i1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shopping-edit-qty-i1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('shopping-qty-input')),
        '1000',
      );
      await tester.tap(find.byKey(const Key('shopping-qty-save')));
      await tester.pumpAndSettle();
      expect(
        find.text('A quantidade tem de estar entre 1 e 999.'),
        findsOneWidget,
      );
      expect(shopping.items.single.quantity, 2);

      await tester.enterText(find.byKey(const Key('shopping-qty-input')), '4');
      await tester.tap(find.byKey(const Key('shopping-qty-save')));
      await tester.pumpAndSettle();
      expect(shopping.calls, contains('qty:i1:4'));
      expect(find.text('4 L'), findsOneWidget);

      // Cancelar vai para Canceladas
      await tester.tap(find.byKey(const Key('shopping-menu-i1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shopping-cancel-i1')));
      await tester.pumpAndSettle();
      expect(shopping.calls, contains('cancel:i1'));
      expect(
        find.byKey(const Key('shopping-section-cancelled')),
        findsOneWidget,
      );

      // Apagar com confirmação remove da lista
      await tester.tap(find.byKey(const Key('shopping-menu-i1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shopping-delete-i1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shopping-delete-confirm')));
      await tester.pumpAndSettle();
      expect(shopping.calls, contains('delete:i1'));
      expect(shopping.items, isEmpty);

      // Outro membro comum não vê menu de gestão
      await tester.pumpWidget(const SizedBox.shrink());
      final other = FakeShopping([
        ShoppingItem(
          id: 'i2',
          spaceId: 's1',
          name: 'Café',
          status: ShoppingStatus.needed,
          createdAt: DateTime.utc(2026, 11, 1),
          addedBy: 'u2',
        ),
      ]);
      await _pump(
        tester,
        other,
        auth: FakeAuth(signedIn: true),
        members: FakeSpaceMembers([
          const SpaceMember(
            userId: 'u1',
            role: SpaceRole.member,
            displayName: 'Ana',
          ),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shopping-menu-i2')), findsNothing);
    },
  );

  testWidgets(
    'R-27: criar despesa a partir de item comprado pré-preenche título e liga shoppingItemId',
    (tester) async {
      final expenses = FakeExpenseStore();
      final members = FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Ana',
        ),
      ]);
      final shopping = FakeShopping([
        ShoppingItem(
          id: 'sh-bought',
          spaceId: 's1',
          name: 'Detergente',
          status: ShoppingStatus.bought,
          createdAt: DateTime(2026, 12, 20),
          boughtAt: DateTime(2026, 12, 21),
        ),
      ]);
      await tester.pumpWidget(
        scoped(
          localized(child: const ShoppingScreen()),
          auth: FakeAuth(signedIn: true),
          shopping: shopping,
          expenses: expenses,
          members: members,
        ),
      );
      final ctx = tester.element(find.byType(ShoppingScreen));
      await ProviderScope.containerOf(ctx)
          .read(currentSpaceProvider.notifier)
          .select('s1');
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('shopping-create-expense-sh-bought')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Detergente'), findsWidgets);
      await tester.enterText(find.byKey(const Key('expenses-amount')), '4,50');
      await tester.tap(find.byKey(const Key('expenses-create-submit')));
      await tester.pumpAndSettle();

      expect(expenses.items.length, 1);
      expect(expenses.items.single.title, 'Detergente');
      expect(expenses.items.single.shoppingItemId, 'sh-bought');
    },
  );

  testWidgets(
    'R-28: filtro inicial (por comprar) oculta comprados e permite limpar filtro',
    (tester) async {
      final shopping = FakeShopping([
        ShoppingItem(
          id: 'i-need',
          spaceId: 's1',
          name: 'Pão',
          status: ShoppingStatus.needed,
          createdAt: DateTime(2026, 12, 20),
        ),
        ShoppingItem(
          id: 'i-bought',
          spaceId: 's1',
          name: 'Café',
          status: ShoppingStatus.bought,
          createdAt: DateTime(2026, 12, 20),
          boughtAt: DateTime(2026, 12, 21),
        ),
      ]);
      await tester.pumpWidget(
        scoped(
          localized(
            child: const ShoppingScreen(initialFilter: ShoppingFilter.needed),
          ),
          auth: FakeAuth(signedIn: true),
          shopping: shopping,
        ),
      );
      final ctx = tester.element(find.byType(ShoppingScreen));
      await ProviderScope.containerOf(ctx)
          .read(currentSpaceProvider.notifier)
          .select('s1');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('shopping-active-filter')), findsOneWidget);
      expect(find.text('Pão'), findsOneWidget);
      expect(find.text('Café'), findsNothing);

      await tester.tap(find.byKey(const Key('shopping-clear-filter')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('shopping-active-filter')), findsNothing);
      expect(find.text('Café'), findsOneWidget);
    },
  );
}
