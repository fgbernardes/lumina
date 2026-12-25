import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/errors/friendly_error.dart';
import 'package:lumina/data/repositories/expenses_repository.dart';
import 'package:lumina/data/repositories/floorplan_repository.dart';
import 'package:lumina/data/repositories/luma_repository.dart';
import 'package:lumina/data/repositories/space_invites_repository.dart';
import 'package:lumina/data/supabase_client.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _NullRpc implements RpcClient {
  @override
  Future<dynamic> rpc(String fn, {Map<String, dynamic>? params}) async => null;
}

void main() {
  group('GB-01: linhas de quem apagou a conta continuam a abrir', () {
    test('despesa sem autor', () {
      final expense = expenseFromRow({
        'id': 'e1',
        'space_id': 's1',
        'title': 'Luz',
        'amount_cents': 100,
        'currency': 'EUR',
        'paid_by': 'u1',
        'split': 'equal',
        'spent_at': '2026-12-01',
        'created_by': null,
        'created_at': '2026-12-01T10:00:00Z',
      });
      expect(expense.createdBy, isNull);
      expect(
        canDeleteExpense(expense: expense, userId: 'u1', isAdmin: false),
        isFalse,
      );
    });

    test('acerto sem autor', () {
      final settlement = settlementFromRow({
        'id': 'a1',
        'space_id': 's1',
        'from_user': 'u1',
        'to_user': 'u2',
        'amount_cents': 100,
        'settled_at': '2026-12-01T10:00:00Z',
        'created_by': null,
      });
      expect(settlement.createdBy, isNull);
    });

    test('item de proposta sem responsável', () {
      final item = proposalItemFromRow({
        'id': 'i1',
        'proposal_id': 'p1',
        'rule_id': 'r1',
        'assignee_id': null,
        'due_at': '2026-12-01T20:00:00Z',
        'reason': null,
      });
      expect(item.assigneeId, isNull);
    });

    test('convite sem quem convidou', () {
      final invite = inviteFromRow({
        'id': 'c1',
        'space_id': 's1',
        'email': null,
        'token': 't',
        'role': 'member',
        'invited_by': null,
        'expires_at': '2026-12-01T10:00:00Z',
        'accepted_at': null,
      });
      expect(invite.invitedBy, isNull);
    });
  });

  test('GB-07: sem saldo, myBalance dá erro de permissão', () {
    expect(
      ExpensesRepository(_NullRpc()).myBalance('s1'),
      throwsA(isA<PostgrestException>().having((e) => e.code, 'code', '42501')),
    );
  });

  test('GB-09: o título vai sem espaços nas pontas', () {
    final params = createExpenseParams(
      spaceId: 's1',
      title: ' Luz ',
      amountCents: 100,
      paidBy: 'u1',
      split: SplitMethod.equal,
      participants: const [ExpenseParticipant('u1')],
    );
    expect(params['p_title'], 'Luz');
  });

  test('GB-08: apagar uma zona que a RLS bloqueia dá erro', () async {
    // Servidor local que responde como o PostgREST quando não apaga nada.
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) {
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(<Object>[]))
        ..close();
    });
    final client = SupabaseClient('http://127.0.0.1:${server.port}', 'teste');
    addTearDown(client.dispose);
    await expectLater(
      SupabaseFloorplanRepository(client, _NullRpc()).deleteZone('z1'),
      throwsA(isA<NoRowUpdatedException>()),
    );
  });
}
