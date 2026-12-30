import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lumina/data/repositories/avatars_repository.dart';
import 'package:lumina/domain/models/avatar_defaults.dart';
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

  Future<void> signIn([String id = 'u1']) => client.auth.setInitialSession(
    jsonEncode({
      'access_token': 'a',
      'token_type': 'bearer',
      'refresh_token': 'r',
      'user': {
        'id': id,
        'aud': 'authenticated',
        'app_metadata': <String, Object?>{},
        'user_metadata': <String, Object?>{},
        'created_at': '2026-12-01T10:00:00Z',
      },
    }),
  );
}

Map<String, dynamic> _row(
  String id,
  String createdAt, {
  String type = 'pessoa',
  String? name,
  Object? recipeOverride,
}) {
  return {
    'id': id,
    'owner_id': 'u1',
    'name': name,
    'recipe':
        recipeOverride ??
        (type == 'pessoa'
            ? defaultPersonAvatar('u1').toJson()
            : defaultAnimalAvatar(id, species: 'gato').toJson()),
    'created_at': createdAt,
  };
}

void main() {
  late TestServer server;
  late SupabaseAvatarsRepository repo;

  setUp(() {
    server = TestServer();
    repo = SupabaseAvatarsRepository(server.client);
  });

  tearDown(() {
    server.client.dispose();
  });

  test(
    'listVisible lê 201 avatares por páginas e ordena por created_at',
    () async {
      final rows = List.generate(201, (i) {
        final id = 'a${i.toString().padLeft(3, '0')}';
        final created = DateTime.utc(
          2026,
          1,
          1,
        ).add(Duration(hours: 200 - i)).toIso8601String();
        return _row(id, created);
      });

      server.handler = (request) {
        final gt = request.url.queryParameters['id'];
        var start = 0;
        if (gt != null && gt.startsWith('gt.')) {
          final last = gt.substring(3);
          start = rows.indexWhere((r) => r['id'] == last) + 1;
        }
        final end = (start + 200).clamp(0, rows.length);
        return (200, rows.sublist(start, end));
      };

      final list = await repo.listVisible();
      expect(list, hasLength(201));
      // created_at mais antigo primeiro (id mais alto)
      expect(list.first.id, 'a200');
      expect(list.last.id, 'a000');
      for (var i = 0; i < list.length - 1; i++) {
        expect(list[i].id.compareTo(list[i + 1].id), greaterThan(0));
      }
    },
  );

  test(
    'listVisible continua mesmo quando o servidor devolve só 2 por página',
    () async {
      final rows = List.generate(
        5,
        (i) => _row('b00$i', '2026-01-0${i + 1}T00:00:00Z'),
      );
      server.handler = (request) {
        final gt = request.url.queryParameters['id'];
        var start = 0;
        if (gt != null && gt.startsWith('gt.')) {
          start = rows.indexWhere((r) => r['id'] == gt.substring(3)) + 1;
        }
        final end = (start + 2).clamp(0, rows.length);
        return (200, rows.sublist(start, end));
      };

      final list = await repo.listVisible();
      expect(list, hasLength(5));
      expect(list.map((a) => a.id).toList(), [
        'b000',
        'b001',
        'b002',
        'b003',
        'b004',
      ]);
    },
  );

  test(
    'listVisible propaga erro da segunda página e não devolve parcial',
    () async {
      var calls = 0;
      server.handler = (request) {
        calls++;
        if (calls == 1) {
          return (200, [_row('c000', '2026-01-01T00:00:00Z')]);
        }
        return (400, {'code': 'XX000', 'message': 'erro fictício'});
      };

      await expectLater(
        () async => repo.listVisible(),
        throwsA(isA<PostgrestException>()),
      );
      expect(calls, 2);
    },
  );

  test('listVisible lança FormatException se uma página repetir id', () async {
    server.handler = (request) => (
      200,
      [
        _row('d000', '2026-01-01T00:00:00Z'),
        _row('d000', '2026-01-02T00:00:00Z'),
      ],
    );

    await expectLater(
      () async => repo.listVisible(),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          'Os dados do avatar são inválidos.',
        ),
      ),
    );
  });

  test('listVisible ignora linha estragada e devolve as válidas', () async {
    server.handler = (request) => request.url.queryParameters['id'] != null
        ? (200, <Object?>[])
        : (
            200,
            [
              _row('e000', '2026-01-01T00:00:00Z'),
              _row(
                'e001',
                '2026-01-02T00:00:00Z',
                recipeOverride: {'type': 'invalido'},
              ),
              _row(
                'e002',
                '2026-01-03T00:00:00Z',
                type: 'animal',
                name: 'Miau',
              ),
            ],
          );

    final list = await repo.listVisible();
    expect(list, hasLength(2));
    expect(list.map((a) => a.id).toList(), ['e000', 'e002']);
  });

  test('listVisible lança se created_at não for data válida', () async {
    server.handler = (request) => (200, [_row('f000', 'não é data')]);

    await expectLater(
      () async => repo.listVisible(),
      throwsA(isA<FormatException>()),
    );
  });

  test('savePerson recupera com update após 23505 no insert', () async {
    await server.signIn();
    var phase = 0;
    server.handler = (request) {
      phase++;
      if (request.method == 'PATCH' && phase == 1) {
        return (200, <Object?>[]);
      }
      if (request.method == 'POST') {
        return (409, {'code': '23505', 'message': 'erro fictício'});
      }
      if (request.method == 'PATCH' && phase == 3) {
        return (
          200,
          [
            {'id': 'p1'},
          ],
        );
      }
      return (200, <Object?>[]);
    };

    await repo.savePerson(defaultPersonAvatar('u1'));
    expect(phase, 3);
  });

  test('savePerson não repete após falha de rede no insert', () async {
    await server.signIn();
    var updates = 0;
    server.handler = (request) {
      if (request.method == 'PATCH') {
        updates++;
        return (200, <Object?>[]);
      }
      if (request.method == 'POST') {
        throw http.ClientException('sem rede');
      }
      return (200, <Object?>[]);
    };

    await expectLater(
      () async => repo.savePerson(defaultPersonAvatar('u1')),
      throwsA(isA<http.ClientException>()),
    );
    expect(updates, 1);
  });

  test(
    'savePerson lança StateError se a sessão mudar durante o primeiro update',
    () async {
      await server.signIn('u1');
      server.handler = (request) async {
        if (request.method == 'PATCH') {
          await server.signIn('u2');
          return (200, <Object?>[]);
        }
        return (200, <Object?>[]);
      };

      await expectLater(
        () async => repo.savePerson(defaultPersonAvatar('u1')),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'A sessão mudou',
          ),
        ),
      );
      expect(server.asked.where((r) => r.method == 'POST'), isEmpty);
    },
  );

  test(
    'operações de animal filtram por owner_id e kind e falham sem sessão',
    () async {
      await expectLater(
        () async => repo.deleteAnimal('a1'),
        throwsA(
          isA<StateError>().having((e) => e.message, 'message', 'Sem sessão'),
        ),
      );
      expect(server.asked, isEmpty);

      await server.signIn();
      server.handler = (request) => (
        200,
        [
          {'id': 'a1'},
        ],
      );

      await repo.deleteAnimal('a1');
      final delete = server.asked.last;
      expect(delete.method, 'DELETE');
      expect(delete.url.queryParameters['owner_id'], 'eq.u1');
      expect(delete.url.queryParameters['kind'], 'eq.animal');

      server.asked.clear();
      await repo.saveAnimal('a1', defaultAnimalAvatar('a1', species: 'gato'));
      final patch = server.asked.last;
      expect(patch.method, 'PATCH');
      expect(patch.url.queryParameters['owner_id'], 'eq.u1');
      expect(patch.url.queryParameters['kind'], 'eq.animal');
    },
  );

  test(
    'addAnimal e renameAnimal aceitam 40 emojis e rejeitam 41 sem pedido',
    () async {
      await server.signIn();
      final ok = '😀' * 40;
      final tooLong = '😀' * 41;

      server.handler = (request) => request.method == 'PATCH'
          ? (
              200,
              [
                {'id': 'a2'},
              ],
            )
          : (200, {'id': 'a2'});
      final id = await repo.addAnimal(
        ok,
        defaultAnimalAvatar('x', species: 'gato'),
      );
      expect(id, 'a2');
      expect(server.asked, isNotEmpty);

      server.asked.clear();
      await expectLater(
        () async =>
            repo.addAnimal(tooLong, defaultAnimalAvatar('x', species: 'gato')),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);

      server.asked.clear();
      await repo.renameAnimal('a1', '  $ok  ');
      expect(server.asked, hasLength(1));
      final rename = server.asked.single;
      expect(rename.method, 'PATCH');
      expect(rename.url.queryParameters['owner_id'], 'eq.u1');
      expect(rename.url.queryParameters['kind'], 'eq.animal');
      expect(jsonDecode(rename.body), {'name': ok});

      server.asked.clear();
      await expectLater(
        () async => repo.renameAnimal('a1', tooLong),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);

      await expectLater(
        () async => repo.renameAnimal('a1', '   '),
        throwsA(isA<ArgumentError>()),
      );
    },
  );

  test(
    'casos válidos de savePerson e listVisible continuam a funcionar',
    () async {
      await server.signIn();
      server.handler = (request) {
        if (request.method == 'PATCH') {
          return (
            200,
            [
              {'id': 'p1'},
            ],
          );
        }
        return (200, <Object?>[]);
      };
      await repo.savePerson(defaultPersonAvatar('u1'));

      server.handler = (request) => (
        200,
        request.url.queryParameters['id'] != null
            ? <Object?>[]
            : [_row('g000', '2026-12-01T10:00:00Z')],
      );
      final list = await repo.listVisible();
      expect(list, hasLength(1));
      expect(list.first.isPerson, isTrue);
    },
  );

  test(
    'savePerson mantém o erro original se a recuperação não encontrar nada',
    () async {
      await server.signIn();
      server.handler = (request) {
        if (request.method == 'POST') {
          return (409, {'code': '23505', 'message': 'conflito fictício'});
        }
        return (200, <Object?>[]);
      };
      await expectLater(
        () async => repo.savePerson(defaultPersonAvatar('u1')),
        throwsA(
          isA<PostgrestException>()
              .having((e) => e.code, 'code', '23505')
              .having((e) => e.message, 'message', 'conflito fictício'),
        ),
      );
      expect(server.asked.map((r) => r.method), ['PATCH', 'POST', 'PATCH']);
    },
  );

  test('savePerson não recupera noutra conta depois de um conflito', () async {
    await server.signIn();
    server.handler = (request) async {
      if (request.method == 'POST') {
        await server.signIn('u2');
        return (409, {'code': '23505', 'message': 'conflito fictício'});
      }
      return (200, <Object?>[]);
    };
    await expectLater(
      () async => repo.savePerson(defaultPersonAvatar('u1')),
      throwsA(
        isA<StateError>().having((e) => e.message, 'message', 'A sessão mudou'),
      ),
    );
    expect(server.asked.map((r) => r.method), ['PATCH', 'POST']);
  });

  test(
    'savePerson não repete o insert depois de outro erro do servidor',
    () async {
      await server.signIn();
      server.handler = (request) {
        if (request.method == 'POST') {
          return (403, {'code': '42501', 'message': 'erro fictício'});
        }
        return (200, <Object?>[]);
      };
      await expectLater(
        () async => repo.savePerson(defaultPersonAvatar('u1')),
        throwsA(
          isA<PostgrestException>().having((e) => e.code, 'code', '42501'),
        ),
      );
      expect(server.asked.map((r) => r.method), ['PATCH', 'POST']);
    },
  );

  test(
    'listVisible continua depois de uma linha estragada e mantém peças novas',
    () async {
      final future = {
        ...defaultPersonAvatar('u1').toJson(),
        'schemaVersion': 999,
        'campoFuturo': true,
      };
      server.handler = (request) {
        switch (request.url.queryParameters['id']) {
          case null:
            return (
              200,
              [
                _row(
                  'a1',
                  '2026-01-01T00:00:00Z',
                  recipeOverride: {'type': 'invalido'},
                ),
              ],
            );
          case 'gt.a1':
            return (
              200,
              [
                _row('a2', '2026-01-01T00:00:00Z'),
                _row('a3', '2026-01-01T01:00:00+01:00', recipeOverride: future),
              ],
            );
          default:
            return (200, <Object?>[]);
        }
      };
      final list = await repo.listVisible();
      expect(list.map((a) => a.id), ['a2', 'a3']);
      expect(server.asked, hasLength(3));
      for (final request in server.asked) {
        final q = request.url.queryParameters;
        expect(q['limit'], '200');
        expect(q['order'], startsWith('id.asc'));
        expect(q['select'], 'id,owner_id,name,recipe,created_at');
      }
      expect(server.asked.last.url.queryParameters['id'], 'gt.a3');
    },
  );

  test(
    'listVisible pára quando páginas diferentes repetem o mesmo id',
    () async {
      var calls = 0;
      server.handler = (_) {
        calls++;
        if (calls > 5) return (400, {'code': 'XX000', 'message': 'ciclo'});
        return (200, [_row('a1', '2026-01-01T00:00:00Z')]);
      };
      await expectLater(
        () async => repo.listVisible(),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Os dados do avatar são inválidos.',
          ),
        ),
      );
      expect(calls, 2);
    },
  );

  test('operações de animal sem sessão não enviam pedidos', () async {
    for (final action in <Future<void> Function()>[
      () => repo.deleteAnimal('a1'),
      () => repo.saveAnimal('a1', defaultAnimalAvatar('a1', species: 'gato')),
      () => repo.renameAnimal('a1', 'Miau'),
    ]) {
      await expectLater(
        () async => action(),
        throwsA(
          isA<StateError>().having((e) => e.message, 'message', 'Sem sessão'),
        ),
      );
    }
    expect(server.asked, isEmpty);
  });
}
