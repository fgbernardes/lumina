import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/paged_rows.dart';
import 'package:lumina/data/repositories/shopping_repository.dart';
import 'package:lumina/data/repositories/tasks_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String _id(int i) => i.toString().padLeft(4, '0');

/// Servidor local que responde como o PostgREST: 450 linhas pendentes, lidas
/// por páginas, e um histórico em que a primeira linha repete uma pendente.
Future<(SupabaseClient, List<Uri>)> _serve(
  Map<String, dynamic> Function(int i, {required bool pending}) row, {
  required bool Function(Uri uri) isPending,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final requests = <Uri>[];
  server.listen((request) async {
    final uri = request.uri;
    requests.add(uri);
    final limit = int.parse(uri.queryParameters['limit']!);
    final List<Map<String, dynamic>> rows;
    if (isPending(uri)) {
      final after = uri.queryParameters['id']?.replaceFirst('gt.', '') ?? '';
      rows = [
        for (var i = 0; i < 450; i++)
          if (_id(i).compareTo(after) > 0) row(i, pending: true),
      ].take(limit).toList();
    } else {
      rows = [row(0, pending: false), row(900, pending: false)];
    }
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(rows));
    await request.response.close();
  });
  final client = SupabaseClient(
    'http://${server.address.host}:${server.port}',
    'chave-de-teste',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  addTearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });
  return (client, requests);
}

void main() {
  group('H1: critério das listas', () {
    test('tarefas por fazer, em curso e por confirmar são obrigatórias', () {
      expect(isPendingTask(status: 'todo', verified: false), isTrue);
      expect(isPendingTask(status: 'in_progress', verified: false), isTrue);
      expect(isPendingTask(status: 'done', verified: false), isTrue);
      expect(isPendingTask(status: 'done', verified: true), isFalse);
      expect(isPendingTask(status: 'cancelled', verified: false), isFalse);
    });

    test('os filtros enviados ao servidor seguem o mesmo critério', () {
      expect(
        pendingTasksFilter,
        'status.in.(todo,in_progress),'
        'and(status.eq.done,verified_at.is.null)',
      );
    });

    test('compras: por comprar são obrigatórias, o resto é histórico', () {
      expect(pendingShoppingStatuses, ['needed']);
    });
  });

  test('mergeRowsById não repete linhas', () {
    final rows = mergeRowsById([
      [
        {'id': 'a'},
        {'id': 'b'},
      ],
      [
        {'id': 'b'},
        {'id': 'c'},
      ],
    ]);
    expect([for (final r in rows) r['id']], ['a', 'b', 'c']);
  });

  test('tarefas: traz as 450 pendentes e limita só o histórico', () async {
    final (client, requests) = await _serve(
      (i, {required pending}) => {
        'id': _id(i),
        'space_id': 's1',
        'title': 'Tarefa $i',
        'status': pending ? 'todo' : 'cancelled',
        'points': 0,
        'created_at': '2026-12-01T10:00:00Z',
      },
      isPending: (uri) => uri.queryParameters['or'] == '($pendingTasksFilter)',
    );
    final tasks = await SupabaseTasksRepository(client).listForSpace('s1');
    expect(tasks, hasLength(451));
    expect(tasks.map((t) => t.id).toSet(), hasLength(451));
    // 200 + 200 + 50, as confirmadas e as canceladas
    expect(requests, hasLength(5));
    for (final uri in requests) {
      expect(uri.queryParameters['space_id'], 'eq.s1');
    }
    // U-10: uma tarefa antiga acabada hoje conta como recente.
    final confirmed = requests.singleWhere(
      (uri) => uri.queryParameters['verified_at'] == 'not.is.null',
    );
    expect(confirmed.queryParameters['order'], startsWith('completed_at.desc'));
    expect(confirmed.queryParameters['limit'], '200');
  });

  test('compras: traz as 450 por comprar e limita só o histórico', () async {
    final (client, requests) = await _serve(
      (i, {required pending}) => {
        'id': _id(i),
        'space_id': 's1',
        'name': 'Item $i',
        'quantity': 1,
        'unit': null,
        'status': pending ? 'needed' : 'bought',
        'created_at': '2026-12-01T10:00:00Z',
      },
      isPending: (uri) => uri.queryParameters['status']!.contains('needed'),
    );
    final items = await SupabaseShoppingRepository(client).listForSpace('s1');
    expect(items, hasLength(451));
    expect(items.map((i) => i.id).toSet(), hasLength(451));
    expect(requests, hasLength(5));
    final bought = requests.singleWhere(
      (uri) => uri.queryParameters['status'] == 'eq.bought',
    );
    expect(bought.queryParameters['order'], startsWith('bought_at.desc'));
  });

  test('fetchRecent pede em blocos e para quando a lista acaba', () async {
    final asked = <(int, int)>[];
    Future<List<Map<String, dynamic>>> read(int limit, int total) =>
        fetchRecent(limit, (from, to) async {
          asked.add((from, to));
          return [
            for (var i = from; i <= to && i < total; i++) {'id': _id(i)},
          ];
        });
    expect(await read(1201, 5000), hasLength(1201));
    expect(asked, [(0, 499), (500, 999), (1000, 1200)]);
    asked.clear();
    expect(await read(1201, 620), hasLength(620));
    expect(asked, [(0, 499), (500, 999)]);
  });
}
