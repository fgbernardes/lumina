import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/dashboard_repository.dart';
import 'package:lumina/data/repositories/expenses_repository.dart';
import 'package:lumina/data/repositories/luma_repository.dart';
import 'package:lumina/data/repositories/spaces_repository.dart';
import 'package:lumina/data/repositories/tasks_repository.dart';
import 'package:lumina/data/supabase_client.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/expense.dart';

class FakeRpc implements RpcClient {
  FakeRpc(this.response);
  final dynamic response;
  String? fn;
  Map<String, dynamic>? params;

  @override
  Future<dynamic> rpc(String fn, {Map<String, dynamic>? params}) async {
    this.fn = fn;
    this.params = params;
    return response;
  }
}

void main() {
  test('accept_invite e apply_floorplan_template', () async {
    final rpc = FakeRpc('space-1');
    final repo = SpacesRepository(rpc);
    expect(await repo.acceptInvite('tok'), 'space-1');
    expect(rpc.fn, 'accept_invite');
    expect(rpc.params, {'p_token': 'tok'});
    await repo.applyFloorplanTemplate('s', 't');
    expect(rpc.fn, 'apply_floorplan_template');
    expect(rpc.params, {'p_space': 's', 'p_template': 't'});
  });

  test('verify_task e set_my_ranking', () {
    expect(verifyTaskParams('t1'), {'p_task': 't1'});
    expect(setMyRankingParams('s', show: false), {
      'p_space': 's',
      'p_show': false,
    });
  });

  test('create_expense mapeia split, participantes e data', () async {
    final rpc = FakeRpc('exp-1');
    final id = await ExpensesRepository(rpc).createExpense(
      spaceId: 's',
      title: 'Luz',
      amountCents: 4500,
      paidBy: 'u1',
      split: SplitMethod.shares,
      participants: const [
        ExpenseParticipant('u1', weight: 2),
        ExpenseParticipant('u2', weight: 1),
      ],
      spentAt: DateTime(2026, 11, 3),
    );
    expect(id, 'exp-1');
    expect(rpc.fn, 'create_expense_once');
    expect(rpc.params!['p_split'], 'shares');
    expect(rpc.params!['p_amount'], 4500);
    expect(rpc.params!['p_spent_at'], '2026-11-03');
    expect(rpc.params!['p_participants'], [
      {'user_id': 'u1', 'weight': 2},
      {'user_id': 'u2', 'weight': 1},
    ]);
  });

  test('my_balance converte para int', () async {
    expect(await ExpensesRepository(FakeRpc(-1250)).myBalance('s'), -1250);
  });

  test(
    'create_expense mapeia participantes exactos com amount_cents',
    () async {
      final rpc = FakeRpc('exp-2');
      await ExpensesRepository(rpc).createExpense(
        spaceId: 's',
        title: 'Gás',
        amountCents: 3000,
        paidBy: 'u1',
        split: SplitMethod.exact,
        participants: const [
          ExpenseParticipant('u1', amountCents: 2000),
          ExpenseParticipant('u2', amountCents: 1000),
        ],
      );
      expect(rpc.params!['p_split'], 'exact');
      expect(rpc.params!['p_participants'], [
        {'user_id': 'u1', 'amount_cents': 2000},
        {'user_id': 'u2', 'amount_cents': 1000},
      ]);
    },
  );

  test('rateio exato: cada participante leva sempre amount_cents (0013)', () {
    // A 0013 recusa rateio exato com algum participante sem valor.
    final params = createExpenseParams(
      spaceId: 's',
      title: 'Luz',
      amountCents: 1000,
      paidBy: 'u1',
      split: SplitMethod.exact,
      participants: const [
        ExpenseParticipant('u1', amountCents: 0),
        ExpenseParticipant('u2', amountCents: 1000),
      ],
    );
    final parts = params['p_participants'] as List;
    expect(parts.every((p) => (p as Map).containsKey('amount_cents')), isTrue);
    expect(parts.first, {'user_id': 'u1', 'amount_cents': 0});
  });

  test('a app não faz update direto de despesas (0013 fecha o valor)', () {
    // Na 0013 o authenticated só tem update de title e spent_at em expenses.
    // Se um dia a app editar despesas, só pode mandar essas colunas.
    final src = File('lib/data/repositories/expenses_repository.dart')
        .readAsStringSync();
    expect(src.contains('.update('), isFalse);
    expect(src.contains('.upsert('), isFalse);
  });

  test('luma propose/approve/reject', () async {
    final rpc = FakeRpc('p1');
    final repo = LumaRepository(rpc);
    await repo.propose('s', DateTime(2026, 11, 2), DateTime(2026, 11, 8));
    expect(rpc.params, {
      'p_space': 's',
      'p_start': '2026-11-02',
      'p_end': '2026-11-08',
    });
    expect(await LumaRepository(FakeRpc(5)).approve('p1'), 5);
    await repo.reject('p1');
    expect(rpc.fn, 'luma_reject');
    expect(rpc.params, {'p_proposal': 'p1'});
  });

  test('my_dashboard mapeia jsonb', () async {
    final d = await DashboardRepository(
      FakeRpc({
        'open_tasks': 3,
        'due_soon': 1,
        'overdue': 0,
        'balance_cents': -500,
        'points': 12,
        'my_shopping_needed': 2,
      }),
    ).my('s');
    expect(d.openTasks, 3);
    expect(d.balanceCents, -500);
    expect(d.myShoppingNeeded, 2);
  });

  test('space_dashboard mapeia zonas, ranking e balances null', () async {
    final d = await DashboardRepository(
      FakeRpc({
        'zones': [
          {
            'zone_id': 'z1',
            'name': 'Cozinha',
            'todo': 2,
            'in_progress': 1,
            'done': 4,
            'cancelled': 0,
          },
          {
            'zone_id': null,
            'name': null,
            'todo': 1,
            'in_progress': 0,
            'done': 0,
            'cancelled': 0,
          },
        ],
        'shopping_needed': 3,
        'points_total': 40,
        'ranking': [
          {'user_id': 'u1', 'display_name': 'Ana', 'total': 25},
          {'user_id': 'u2', 'display_name': '  ', 'total': 3},
          {'user_id': 'u3', 'total': 1},
        ],
        'balances': null,
      }),
    ).space('s');
    expect(d.zones.first.name, 'Cozinha');
    expect(d.zones.first.inProgress, 1);
    expect(d.zones.last.zoneId, isNull);
    expect(d.ranking.first.value, 25);
    expect(d.ranking.first.displayName, 'Ana');
    expect(d.ranking[1].displayName, isNull, reason: 'vazio vira null');
    expect(d.ranking[2].displayName, isNull, reason: 'sem campo vira null');
    expect(d.balances, isNull);
  });

  test('enums em snake_case', () {
    expect(toDbEnum(TaskStatus.inProgress), 'in_progress');
    expect(toDbEnum(SpaceKind.sharedOffice), 'shared_office');
    expect(fromDbEnum(TaskStatus.values, 'in_progress'), TaskStatus.inProgress);
  });
}
