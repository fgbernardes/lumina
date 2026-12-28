import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/theme/lumina_widgets.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/features/expenses/expenses_screen.dart';
import 'package:lumina/features/shopping/shopping_screen.dart';
import 'package:lumina/features/tasks/tasks_screen.dart';

import 'fakes.dart';

class _SlowTaskStore extends FakeTasks {
  _SlowTaskStore(this.completer);
  final Completer<List<Task>> completer;

  @override
  Future<List<Task>> listForSpace(String spaceId, {int historyLimit = 200}) =>
      completer.future;
}

class _FlakyTaskStore extends FakeTasks {
  int attempts = 0;

  @override
  Future<List<Task>> listForSpace(
    String spaceId, {
    int historyLimit = 200,
  }) async {
    attempts += 1;
    if (attempts == 1) throw Exception('boom');
    return const <Task>[];
  }
}

class _SlowShoppingStore extends FakeShopping {
  _SlowShoppingStore(this.completer);
  final Completer<List<ShoppingItem>> completer;

  @override
  Future<List<ShoppingItem>> listForSpace(
    String spaceId, {
    int historyLimit = 200,
  }) => completer.future;
}

class _FlakyShoppingStore extends FakeShopping {
  int attempts = 0;

  @override
  Future<List<ShoppingItem>> listForSpace(
    String spaceId, {
    int historyLimit = 200,
  }) async {
    attempts += 1;
    if (attempts == 1) throw Exception('boom');
    return const <ShoppingItem>[];
  }
}

class _SlowExpenseStore extends FakeExpenseStore {
  _SlowExpenseStore(this.completer);
  final Completer<List<Expense>> completer;

  @override
  Future<List<Expense>> listForSpace(String spaceId, {int limit = 200}) =>
      completer.future;
}

class _FlakyExpenseStore extends FakeExpenseStore {
  int attempts = 0;

  @override
  Future<List<Expense>> listForSpace(String spaceId, {int limit = 200}) async {
    attempts += 1;
    if (attempts == 1) throw Exception('boom');
    return const <Expense>[];
  }
}

Future<void> _selectSpace(WidgetTester tester, Type screenType) async {
  final c = ProviderScope.containerOf(tester.element(find.byType(screenType)));
  await c.read(currentSpaceProvider.notifier).select('s1');
  await tester.pump();
}

void main() {
  group(
    'R-34: estados de carregamento, vazio e erro (tarefas, compras, despesas)',
    () {
      testWidgets('Tarefas: carregamento mostra esqueleto', (tester) async {
        final completer = Completer<List<Task>>();
        await tester.pumpWidget(
          scoped(
            localized(child: const TasksScreen()),
            auth: FakeAuth(signedIn: true),
            tasks: _SlowTaskStore(completer),
          ),
        );
        await _selectSpace(tester, TasksScreen);
        expect(find.byType(LuminaSkeletonList), findsOneWidget);
        completer.complete(const <Task>[]);
        await tester.pumpAndSettle();
      });

      testWidgets('Tarefas: estado vazio mostra texto útil e ação criar', (
        tester,
      ) async {
        await tester.pumpWidget(
          scoped(
            localized(child: const TasksScreen()),
            auth: FakeAuth(signedIn: true),
            tasks: FakeTasks(),
          ),
        );
        await _selectSpace(tester, TasksScreen);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tasks-empty')), findsOneWidget);
        expect(
          find.text('Ainda não há tarefas. Cria a primeira.'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('tasks-create')), findsOneWidget);
      });

      testWidgets(
        'Tarefas: erro mostra mensagem pt-PT e botão Tentar outra vez',
        (tester) async {
          final store = _FlakyTaskStore();
          await tester.pumpWidget(
            scoped(
              localized(child: const TasksScreen()),
              auth: FakeAuth(signedIn: true),
              tasks: store,
            ),
          );
          await _selectSpace(tester, TasksScreen);
          await tester.pumpAndSettle();
          expect(
            find.text('Não deu para carregar as tarefas.'),
            findsOneWidget,
          );
          await tester.tap(find.text('Tentar outra vez'));
          await tester.pumpAndSettle();
          expect(store.attempts, 2);
          expect(find.byKey(const Key('tasks-empty')), findsOneWidget);
        },
      );

      testWidgets('Compras: carregamento mostra esqueleto', (tester) async {
        final completer = Completer<List<ShoppingItem>>();
        await tester.pumpWidget(
          scoped(
            localized(child: const ShoppingScreen()),
            auth: FakeAuth(signedIn: true),
            shopping: _SlowShoppingStore(completer),
          ),
        );
        await _selectSpace(tester, ShoppingScreen);
        expect(find.byType(LuminaSkeletonList), findsOneWidget);
        completer.complete(const <ShoppingItem>[]);
        await tester.pumpAndSettle();
      });

      testWidgets('Compras: estado vazio mostra texto útil e ação criar', (
        tester,
      ) async {
        await tester.pumpWidget(
          scoped(
            localized(child: const ShoppingScreen()),
            auth: FakeAuth(signedIn: true),
            shopping: FakeShopping(),
          ),
        );
        await _selectSpace(tester, ShoppingScreen);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('shopping-empty')), findsOneWidget);
        expect(
          find.text(
            'Ainda não há nada para comprar. Adiciona o primeiro artigo.',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('shopping-create')), findsOneWidget);
      });

      testWidgets(
        'Compras: erro mostra mensagem pt-PT e botão Tentar outra vez',
        (tester) async {
          final store = _FlakyShoppingStore();
          await tester.pumpWidget(
            scoped(
              localized(child: const ShoppingScreen()),
              auth: FakeAuth(signedIn: true),
              shopping: store,
            ),
          );
          await _selectSpace(tester, ShoppingScreen);
          await tester.pumpAndSettle();
          expect(
            find.text('Não deu para carregar a lista de compras.'),
            findsOneWidget,
          );
          await tester.tap(find.text('Tentar outra vez'));
          await tester.pumpAndSettle();
          expect(store.attempts, 2);
          expect(find.byKey(const Key('shopping-empty')), findsOneWidget);
        },
      );

      testWidgets('Despesas: carregamento mostra esqueleto', (tester) async {
        final completer = Completer<List<Expense>>();
        await tester.pumpWidget(
          scoped(
            localized(child: const ExpensesScreen()),
            auth: FakeAuth(signedIn: true),
            expenses: _SlowExpenseStore(completer),
          ),
        );
        await _selectSpace(tester, ExpensesScreen);
        expect(find.byType(LuminaSkeletonList), findsOneWidget);
        completer.complete(const <Expense>[]);
        await tester.pumpAndSettle();
      });

      testWidgets('Despesas: estado vazio mostra texto útil e ação criar', (
        tester,
      ) async {
        await tester.pumpWidget(
          scoped(
            localized(child: const ExpensesScreen()),
            auth: FakeAuth(signedIn: true),
            expenses: FakeExpenseStore(),
          ),
        );
        await _selectSpace(tester, ExpensesScreen);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('expenses-empty')), findsOneWidget);
        expect(
          find.text('Ainda não há despesas neste espaço.'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('expenses-empty-create')), findsOneWidget);
      });

      testWidgets(
        'Despesas: erro mostra mensagem pt-PT e botão Tentar outra vez',
        (tester) async {
          final store = _FlakyExpenseStore();
          await tester.pumpWidget(
            scoped(
              localized(child: const ExpensesScreen()),
              auth: FakeAuth(signedIn: true),
              expenses: store,
            ),
          );
          await _selectSpace(tester, ExpensesScreen);
          await tester.pumpAndSettle();
          expect(
            find.text('Não deu para carregar as despesas.'),
            findsOneWidget,
          );
          await tester.tap(find.text('Tentar outra vez'));
          await tester.pumpAndSettle();
          expect(store.attempts, 2);
          expect(find.byKey(const Key('expenses-empty')), findsOneWidget);
        },
      );
    },
  );
}
