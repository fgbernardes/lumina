import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/expenses_repository.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/data/repositories/shopping_repository.dart';
import 'package:lumina/data/repositories/space_members_repository.dart';
import 'package:lumina/data/repositories/tasks_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:lumina/domain/models/points_event.dart';
import 'package:lumina/shared/widgets/lumina_item_card.dart';
import 'package:lumina/features/expenses/expenses_screen.dart';
import 'package:lumina/features/points/points_screen.dart';

import 'fakes.dart';

void main() {
  group('R-44: desempenho das listas e limites de consulta', () {
    test('repositórios definem limites de consulta documentados', () {
      expect(SupabaseTasksRepository.defaultListLimit, 200);
      expect(SupabaseShoppingRepository.defaultListLimit, 200);
      expect(SupabaseExpenseStore.defaultListLimit, 200);
      expect(SupabaseSpaceMembersRepository.defaultListLimit, 100);
    });

    testWidgets(
      'Despesas usa SliverList.builder (construção preguiçosa para listas grandes)',
      (tester) async {
        final many = [
          for (var i = 0; i < 150; i++)
            Expense(
              id: 'e$i',
              spaceId: 's1',
              title: 'Despesa $i',
              amountCents: 1000,
              currency: 'EUR',
              paidBy: 'u1',
              split: SplitMethod.equal,
              spentAt: DateTime(2026, 12, 1),
              createdBy: 'u1',
              createdAt: DateTime.utc(2026, 12, 1),
            ),
        ];
        await tester.pumpWidget(
          scoped(
            localized(child: const ExpensesScreen()),
            auth: FakeAuth(signedIn: true),
            expenses: FakeExpenseStore(items: many),
          ),
        );
        final c = ProviderScope.containerOf(
          tester.element(find.byType(ExpensesScreen)),
        );
        await c.read(currentSpaceProvider.notifier).select('s1');
        await tester.pumpAndSettle();

        expect(find.byType(SliverList), findsOneWidget);
        final builtTiles = find.byType(LuminaItemCard).evaluate().length;
        expect(builtTiles, greaterThan(0));
        expect(builtTiles, lessThan(30));
      },
    );

    testWidgets(
      'Pontos usa ListView.builder (construção preguiçosa para listas grandes)',
      (tester) async {
        final many = [
          for (var i = 0; i < 120; i++)
            PointsEvent(
              id: 'p$i',
              spaceId: 's1',
              userId: 'u1',
              points: 5,
              reason: PointsReason.taskDone,
              createdAt: DateTime.utc(2026, 12, 1),
            ),
        ];
        await tester.pumpWidget(
          scoped(
            localized(child: const PointsScreen()),
            auth: FakeAuth(signedIn: true),
            points: FakePoints(many),
          ),
        );
        final c = ProviderScope.containerOf(
          tester.element(find.byType(PointsScreen)),
        );
        await c.read(currentSpaceProvider.notifier).select('s1');
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('points-event-p0')), findsOneWidget);
        expect(find.byKey(const Key('points-event-p119')), findsNothing);
      },
    );
  });
}
