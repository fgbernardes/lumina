import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/expenses_repository.dart';
import 'package:lumina/data/repositories/tasks_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_server.dart';

void main() {
  const expense = 'create_expense_once';
  const settlement = 'create_settlement_once';
  final server = FakeServer({});
  final store = SupabaseExpenseStore(server.client);
  Future<void> login(String id) async {
    await server.client.auth.setInitialSession(
      '{"access_token":"a","token_type":"bearer","refresh_token":"r",'
      '"user":{"id":"$id","aud":"authenticated","app_metadata":{},'
      '"user_metadata":{},"created_at":"2026-12-01T10:00:00Z"}}',
    );
  }

  setUp(() async {
    server.asked.clear();
    server.refusals.clear();
    server.replies.clear();
    await login('u1');
  });
  tearDownAll(server.client.dispose);

  final people = [const ExpenseParticipant('u1')];
  Future<String> create([String? task]) => store.createExpense(
    spaceId: 's',
    title: 'Luz',
    amountCents: 500,
    paidBy: 'u1',
    split: SplitMethod.equal,
    participants: people,
    taskId: task,
  );
  String id(String name) =>
      (server.bodyOf(name) as Map)['p_request_id'] as String;

  test('cinco envios, repetição por conta e nova despesa', () async {
    server.replies[expense] = TimeoutException(null);
    final calls = List.generate(5, (_) => create());
    people.add(const ExpenseParticipant('u2'));
    await expectLater(Future.wait(calls), throwsA(isA<TimeoutException>()));
    people.removeLast();
    expect(server.names, [expense]);
    expect((server.body as Map)['p_participants'], hasLength(1));
    final first = id(expense);
    expect(
      first,
      matches(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ),
    );
    server.replies[expense] = 'e';
    await create('t');
    expect(id(expense), isNot(first));
    await login('u2');
    await create();
    expect(id(expense), isNot(first));
    await login('u1');
    await create();
    expect(id(expense), first);
    await create();
    expect(id(expense), isNot(first));
  });

  test('acerto mantém o pedido até à leitura', () async {
    Future<void> pay() async {
      final result = await store.createSettlement(
        spaceId: 's',
        fromUser: 'a',
        toUser: 'b',
        amountCents: 500,
      );
      expect(result.id, 'x');
    }

    server.replies[settlement] = TimeoutException(null);
    await expectLater(
      Future.wait(List.generate(5, (_) => pay())),
      throwsA(isA<TimeoutException>()),
    );
    expect(server.names, [settlement]);
    final first = id(settlement);
    server.replies[settlement] = 'x';
    server.refusals['settlements'] = 'PGRST202';
    await expectLater(pay(), throwsA(isA<PostgrestException>()));
    expect(id(settlement), first);
    expect(server.names, [settlement, settlement, 'settlements']);
    server.refusals.clear();
    server.replies['settlements'] = {
      'id': 'x',
      'space_id': 's',
      'from_user': 'a',
      'to_user': 'b',
      'amount_cents': 500,
      'settled_at': '2026-12-01T10:00:00Z',
    };
    await pay();
    expect(id(settlement), first);
    expect(server.url.queryParameters['id'], 'eq.x');
    await pay();
    expect(id(settlement), isNot(first));
  });

  test('só PGRST202 permite a operação antiga', () async {
    final tasks = SupabaseTasksRepository(server.client);
    server.refusals[expense] = server.refusals['set_task_status'] = '42501';
    await expectLater(create(), throwsA(isA<PostgrestException>()));
    await expectLater(tasks.reopen('t'), throwsA(isA<PostgrestException>()));
    expect(server.names, [expense, 'set_task_status']);
    server.refusals.clear();
    server.replies['create_expense'] = 'e';
    server.replies['tasks'] = [
      {'id': 't'},
    ];
    await create();
    await tasks.reopen('t');
    expect(server.names.skip(2), [
      expense,
      'create_expense',
      'set_task_status',
      'tasks',
    ]);
  });

  for (final isSettlement in [false, true]) {
    test(
      isSettlement
          ? 'acerto conserva o pedido após erro 504'
          : 'despesa conserva o pedido após erro 504',
      () async {
        final name = isSettlement ? settlement : expense;
        Future<void> send() async {
          if (isSettlement) {
            await store.createSettlement(
              spaceId: 's',
              fromUser: 'a',
              toUser: 'b',
              amountCents: 500,
            );
          } else {
            await create();
          }
        }

        server.refusals[name] = '504';
        await expectLater(send(), throwsA(isA<PostgrestException>()));
        final first = id(name);
        expect(server.names, [name]);
        server.refusals.clear();
        server.replies[name] = 'x';
        server.replies['settlements'] = {
          'id': 'x',
          'space_id': 's',
          'from_user': 'a',
          'to_user': 'b',
          'amount_cents': 500,
          'settled_at': '2026-12-01T10:00:00Z',
        };
        await send();
        expect(id(name), first);
        await send();
        expect(id(name), isNot(first));
      },
    );
  }
}
