import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lumina/core/errors/friendly_error.dart';
import 'package:lumina/data/repositories/shopping_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TestServer {
  final asked = <http.Request>[];
  FutureOr<(int, Object?)> Function(http.Request request) handler = (_) =>
      (200, <Object?>[]);

  late final client = SupabaseClient(
    'http://localhost',
    'chave',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient((request) async {
      asked.add(request);
      final (status, body) = await handler(request);
      return http.Response(
        body == null ? '' : jsonEncode(body),
        status,
        headers: const {'content-type': 'application/json; charset=utf-8'},
        request: request,
      );
    }),
  );
}

Map<String, dynamic> _item({
  String id = 'i1',
  String status = 'needed',
  num quantity = 1,
  String name = 'Leite',
}) => {
  'id': id,
  'space_id': 's1',
  'name': name,
  'quantity': quantity,
  'status': status,
  'created_at': '2026-12-01T10:00:00Z',
  'unit': null,
  'source_task_id': null,
  'bought_at': null,
  'added_by': null,
  'tasks': null,
};

void main() {
  late TestServer server;
  late SupabaseShoppingRepository repo;

  setUp(() {
    server = TestServer();
    repo = SupabaseShoppingRepository(server.client);
  });

  tearDown(() {
    server.client.dispose();
  });

  group('markBought filtra por needed e trata conflitos', () {
    test('envia status=eq.needed e só um PATCH em sucesso', () async {
      server.handler = (_) => (
        200,
        [
          {'id': 'i1'},
        ],
      );
      await repo.markBought('i1');
      expect(server.asked, hasLength(1));
      final req = server.asked.single;
      expect(req.method, 'PATCH');
      expect(req.url.queryParameters['id'], 'eq.i1');
      expect(req.url.queryParameters['status'], 'eq.needed');
    });

    test('idempotente quando já está bought', () async {
      var calls = 0;
      server.handler = (req) {
        calls++;
        if (req.method == 'PATCH') return (200, <Object?>[]);
        return (
          200,
          [
            {'id': 'i1', 'status': 'bought'},
          ],
        );
      };
      await repo.markBought('i1');
      expect(calls, 2);
    });

    test('lança ShoppingItemChangedException se já cancelado', () async {
      server.handler = (req) {
        if (req.method == 'PATCH') return (200, <Object?>[]);
        return (
          200,
          [
            {'id': 'i1', 'status': 'cancelled'},
          ],
        );
      };
      await expectLater(
        () => repo.markBought('i1'),
        throwsA(
          predicate(
            (e) => e.runtimeType.toString() == 'ShoppingItemChangedException',
          ),
        ),
      );
    });

    test('lança NoRowUpdatedException se desapareceu', () async {
      server.handler = (req) {
        if (req.method == 'PATCH') return (200, <Object?>[]);
        return (200, <Object?>[]);
      };
      await expectLater(
        () => repo.markBought('i1'),
        throwsA(isA<NoRowUpdatedException>()),
      );
    });

    test('propaga falha de rede sem repetir', () async {
      server.handler = (_) => throw http.ClientException('sem rede');
      await expectLater(
        () => repo.markBought('i1'),
        throwsA(isA<http.ClientException>()),
      );
      expect(server.asked, hasLength(1));
    });
  });

  group('cancelItem filtra por needed e trata conflitos', () {
    test('envia status=eq.needed', () async {
      server.handler = (_) => (
        200,
        [
          {'id': 'i1'},
        ],
      );
      await repo.cancelItem('i1');
      expect(server.asked.single.url.queryParameters['status'], 'eq.needed');
    });

    test('idempotente quando já está cancelled', () async {
      server.handler = (req) {
        if (req.method == 'PATCH') return (200, <Object?>[]);
        return (
          200,
          [
            {'id': 'i1', 'status': 'cancelled'},
          ],
        );
      };
      await repo.cancelItem('i1');
    });

    test('lança ShoppingItemChangedException se já bought', () async {
      server.handler = (req) {
        if (req.method == 'PATCH') return (200, <Object?>[]);
        return (
          200,
          [
            {'id': 'i1', 'status': 'bought'},
          ],
        );
      };
      await expectLater(
        () => repo.cancelItem('i1'),
        throwsA(
          predicate(
            (e) => e.runtimeType.toString() == 'ShoppingItemChangedException',
          ),
        ),
      );
    });
  });

  group('updateQuantity filtra por needed', () {
    test('envia status=eq.needed em quantidade válida', () async {
      server.handler = (_) => (
        200,
        [
          {'id': 'i1'},
        ],
      );
      await repo.updateQuantity('i1', quantity: 2.5);
      expect(server.asked.single.url.queryParameters['status'], 'eq.needed');
    });

    test('lança ShoppingItemChangedException se já não needed', () async {
      server.handler = (req) {
        if (req.method == 'PATCH') return (200, <Object?>[]);
        return (
          200,
          [
            {'id': 'i1', 'status': 'bought'},
          ],
        );
      };
      await expectLater(
        () => repo.updateQuantity('i1', quantity: 2),
        throwsA(
          predicate(
            (e) => e.runtimeType.toString() == 'ShoppingItemChangedException',
          ),
        ),
      );
    });

    test('rejeita quantidade inválida sem pedido', () async {
      await expectLater(
        () => repo.updateQuantity('i1', quantity: 1.234),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);
    });
  });

  group('create valida antes de enviar', () {
    test('rejeita nome inválido sem pedido', () async {
      await expectLater(
        () => repo.create(spaceId: 's1', name: '   '),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);
    });

    test('rejeita 81 emojis', () async {
      final name = '😀' * 81;
      await expectLater(
        () => repo.create(spaceId: 's1', name: name),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);
    });

    test('aceita 80 emojis', () async {
      final name = '😀' * 80;
      server.handler = (_) => (200, _item(name: name));
      final item = await repo.create(spaceId: 's1', name: name);
      expect(item.name, name);
      expect(server.asked, hasLength(1));
    });

    test('rejeita quantidades inválidas sem pedido', () async {
      for (final q in [0, -1, 1000, 1.234, double.nan, double.infinity]) {
        server.asked.clear();
        await expectLater(
          () => repo.create(spaceId: 's1', name: 'Leite', quantity: q),
          throwsA(isA<ArgumentError>()),
        );
        expect(server.asked, isEmpty);
      }
    });

    test('aceita quantidades válidas', () async {
      for (final q in [1, 1.25, 2.5, 999]) {
        server.asked.clear();
        server.handler = (_) => (200, _item(quantity: q));
        final item = await repo.create(
          spaceId: 's1',
          name: 'Leite',
          quantity: q,
        );
        expect(item.quantity, q);
        expect(server.asked, hasLength(1));
      }
    });

    test('rejeita unidade com mais de 20 pontos de código', () async {
      final unit = '😀' * 21;
      await expectLater(
        () => repo.create(spaceId: 's1', name: 'Leite', unit: unit),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);
    });

    test('omite unit vazio ou só espaços', () async {
      server.handler = (_) => (200, _item());
      await repo.create(spaceId: 's1', name: 'Leite', unit: '   ');
      final body = jsonDecode(server.asked.single.body) as Map;
      expect(body.containsKey('unit'), isFalse);
    });
  });

  group('shoppingQuantityFrom robusto', () {
    test('aceita num e string numérica', () {
      expect(shoppingQuantityFrom(2.5), 2.5);
      expect(shoppingQuantityFrom('3'), 3);
    });

    test('lança FormatException em valores inválidos', () {
      for (final v in [null, 'abc', true, double.nan, double.infinity, 0, -1]) {
        expect(() => shoppingQuantityFrom(v), throwsA(isA<FormatException>()));
      }
    });
  });

  group('sortShopping desempata por id', () {
    test('ids ascendentes quando estado e data iguais', () {
      final a = ShoppingItem(
        id: 'b',
        spaceId: 's',
        name: 'A',
        status: ShoppingStatus.needed,
        createdAt: DateTime.utc(2026, 12, 1),
        quantity: 1,
      );
      final b = ShoppingItem(
        id: 'a',
        spaceId: 's',
        name: 'B',
        status: ShoppingStatus.needed,
        createdAt: DateTime.utc(2026, 12, 1),
        quantity: 1,
      );
      final sorted = sortShopping([a, b]);
      expect(sorted.map((i) => i.id).toList(), ['a', 'b']);
    });
  });

  group('isShoppingNameValid conta runes', () {
    test('80 emojis válido, 81 inválido', () {
      expect(isShoppingNameValid('😀' * 80), isTrue);
      expect(isShoppingNameValid('😀' * 81), isFalse);
    });
  });
}
