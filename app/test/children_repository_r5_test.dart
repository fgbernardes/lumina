import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lumina/data/repositories/children_repository.dart';
import 'package:lumina/domain/models/avatar_defaults.dart';
import 'package:lumina/domain/models/avatar_recipe.dart';
import 'package:lumina/domain/models/child_profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Um servidor que responde [replies] por tabela ou função e anota os pedidos.
class FakeServer {
  FakeServer(this.replies);

  /// Sem o nome, o servidor não conhece essa tabela ou função.
  final Map<String, Object?> replies;

  /// Código de erro com que recusa os pedidos a um nome.
  final refusals = <String, String>{};
  final asked = <http.Request>[];

  static String _name(http.Request request) => request.url.pathSegments.last;

  late final client = SupabaseClient(
    'http://localhost',
    'chave',
    httpClient: MockClient((request) async {
      asked.add(request);
      final name = _name(request);
      http.Response reply(int status, Object? body) => http.Response(
        jsonEncode(body),
        status,
        headers: const {'content-type': 'application/json; charset=utf-8'},
        request: request,
      );
      if (refusals[name] case final code?) {
        return reply(400, {'code': code, 'message': 'recusado'});
      }
      if (!replies.containsKey(name)) {
        return reply(404, {
          'code': request.url.path.contains('/rpc/') ? 'PGRST202' : 'PGRST205',
          'message': 'schema cache',
        });
      }
      return reply(200, replies[name]);
    }),
  );

  Object? get body => jsonDecode(asked.last.body);
  Uri get url => asked.last.url;

  List<String> get names => [for (final request in asked) _name(request)];
  Object? bodyOf(String name) =>
      jsonDecode(asked.lastWhere((r) => _name(r) == name).body);
  Uri urlOf(String name) => asked.lastWhere((r) => _name(r) == name).url;
}

void main() {
  group('validação de nomes e títulos', () {
    test('add rejeita nome vazio sem pedir ao servidor', () async {
      final server = FakeServer({'child_profiles': []});
      final repo = SupabaseChildrenRepository(server.client);
      await expectLater(
        () => repo.add('s1', ''),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);
      server.client.dispose();
    });

    test('add rejeita só espaços sem pedir ao servidor', () async {
      final server = FakeServer({'child_profiles': []});
      final repo = SupabaseChildrenRepository(server.client);
      await expectLater(
        () => repo.add('s1', '   '),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);
      server.client.dispose();
    });

    test('add rejeita nome acima do limite sem pedir ao servidor', () async {
      final server = FakeServer({'child_profiles': []});
      final repo = SupabaseChildrenRepository(server.client);
      final tooLong = 'a' * (kMaxProfileNameLength + 1);
      await expectLater(
        () => repo.add('s1', tooLong),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);
      server.client.dispose();
    });

    test('add rejeita 41 emojis sem pedir ao servidor', () async {
      final server = FakeServer({'child_profiles': []});
      final repo = SupabaseChildrenRepository(server.client);
      final tooLong = '😀' * (kMaxProfileNameLength + 1);
      await expectLater(
        () => repo.add('s1', tooLong),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);
      server.client.dispose();
    });

    test('add aceita nome no limite com acentos e emojis e apara', () async {
      final server = FakeServer({
        'child_profiles': [
          {'id': 'c1'},
        ],
      });
      final repo = SupabaseChildrenRepository(server.client);
      final exact = 'á' * 20 + '😀' * 20;
      await repo.add('s1', '  $exact  ');
      expect(server.asked, isNotEmpty);
      expect(server.body, {'space_id': 's1', 'name': exact});
      server.client.dispose();
    });

    test('rename rejeita nome inválido sem pedir ao servidor', () async {
      final server = FakeServer({'child_profiles': []});
      final repo = SupabaseChildrenRepository(server.client);
      await expectLater(
        () => repo.rename('c1', ''),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);
      server.client.dispose();
    });

    test('rename aceita nome válido aparado', () async {
      final server = FakeServer({
        'child_profiles': [
          {'id': 'c1'},
        ],
      });
      final repo = SupabaseChildrenRepository(server.client);
      await repo.rename('c1', '  Ana  ');
      expect(server.asked, isNotEmpty);
      expect(server.body, {'name': 'Ana'});
      server.client.dispose();
    });

    test('addTask rejeita título vazio sem pedir ao servidor', () async {
      final server = FakeServer({'child_tasks': []});
      final repo = SupabaseChildrenRepository(server.client);
      await expectLater(
        () => repo.addTask('c1', ''),
        throwsA(isA<ArgumentError>()),
      );
      expect(server.asked, isEmpty);
      server.client.dispose();
    });

    test(
      'addTask rejeita título acima do limite sem pedir ao servidor',
      () async {
        final server = FakeServer({'child_tasks': []});
        final repo = SupabaseChildrenRepository(server.client);
        final tooLong = 't' * (kMaxChildTaskLength + 1);
        await expectLater(
          () => repo.addTask('c1', tooLong),
          throwsA(isA<ArgumentError>()),
        );
        expect(server.asked, isEmpty);
        server.client.dispose();
      },
    );

    test('addTask aceita título no limite e apara', () async {
      final server = FakeServer({
        'child_tasks': [
          {'id': 't1'},
        ],
      });
      final repo = SupabaseChildrenRepository(server.client);
      final exact = 'é' * 60 + '🎯' * 60;
      await repo.addTask('c1', ' $exact ');
      expect(server.asked, isNotEmpty);
      expect(server.body, {'child_id': 'c1', 'title': exact});
      server.client.dispose();
    });
  });

  group('avatar da criança', () {
    test('receita sem type usa avatar de criança por defeito', () {
      final row = {
        'id': 'c1',
        'name': 'Ana',
        'recipe': {
          'colors': {'hair': 'cabelo-castanho'},
        },
        'child_tasks': <dynamic>[],
      };
      final child = childFromRow(row);
      expect(child.recipe, isNull);
      expect(child.look.ageBand, AvatarAgeBand.crianca);
    });

    test('receita de animal usa avatar de criança por defeito', () {
      final row = {
        'id': 'c1',
        'name': 'Ana',
        'recipe': {'type': 'animal'},
        'child_tasks': <dynamic>[],
      };
      final child = childFromRow(row);
      expect(child.recipe, isNull);
      expect(child.look.ageBand, AvatarAgeBand.crianca);
    });

    test('receita com chave não String usa avatar por defeito', () {
      final row = {
        'id': 'c1',
        'name': 'Ana',
        'recipe': {'type': 'pessoa', 1: 'bad'},
        'child_tasks': <dynamic>[],
      };
      final child = childFromRow(row);
      expect(child.recipe, isNull);
    });

    test('receita válida de pessoa é mantida', () {
      final recipeJson = defaultPersonAvatar('c1').toJson();
      final row = {
        'id': 'c1',
        'name': 'Ana',
        'recipe': recipeJson,
        'child_tasks': <dynamic>[],
      };
      final child = childFromRow(row);
      expect(child.recipe, isNotNull);
      expect(child.recipe!.toJson()['type'], 'pessoa');
    });
  });

  group('tarefas mal formadas', () {
    test('child_tasks ausente resulta em lista vazia', () {
      final row = {'id': 'c1', 'name': 'Ana', 'recipe': null};
      final child = childFromRow(row);
      expect(child.tasks, isEmpty);
    });

    test('child_tasks null resulta em lista vazia', () {
      final row = {
        'id': 'c1',
        'name': 'Ana',
        'recipe': null,
        'child_tasks': null,
      };
      final child = childFromRow(row);
      expect(child.tasks, isEmpty);
    });

    test('child_tasks que não é lista lança FormatException', () {
      final row = {
        'id': 'c1',
        'name': 'Ana',
        'recipe': null,
        'child_tasks': {'not': 'list'},
      };
      expect(
        () => childFromRow(row),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Os dados da criança são inválidos.',
          ),
        ),
      );
    });

    test('tarefa que não é mapa lança FormatException', () {
      final row = {
        'id': 'c1',
        'name': 'Ana',
        'recipe': null,
        'child_tasks': ['not a map'],
      };
      expect(
        () => childFromRow(row),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Os dados da criança são inválidos.',
          ),
        ),
      );
    });

    test('tarefa com chave não String lança FormatException', () {
      final row = {
        'id': 'c1',
        'name': 'Ana',
        'recipe': null,
        'child_tasks': [
          {1: 'bad', 'id': 't1', 'title': 'limpar'},
        ],
      };
      expect(
        () => childFromRow(row),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Os dados da criança são inválidos.',
          ),
        ),
      );
    });

    test('tarefa com id não String lança FormatException', () {
      final row = {
        'id': 'c1',
        'name': 'Ana',
        'recipe': null,
        'child_tasks': [
          {'id': 123, 'title': 'limpar'},
        ],
      };
      expect(
        () => childFromRow(row),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Os dados da criança são inválidos.',
          ),
        ),
      );
    });

    test('tarefas válidas mantêm ordem e estados desconhecidos como todo', () {
      final row = {
        'id': 'c1',
        'name': 'Ana',
        'recipe': null,
        'child_tasks': [
          {'id': 't2', 'title': 'segunda', 'status': 'unknown'},
          {'id': 't1', 'title': 'primeira', 'status': 'done'},
        ],
      };
      final child = childFromRow(row);
      expect(child.tasks.length, 2);
      expect(child.tasks[0].id, 't2');
      expect(child.tasks[0].title, 'segunda');
      expect(child.tasks[0].status, ChildTaskStatus.todo);
      expect(child.tasks[1].id, 't1');
      expect(child.tasks[1].status, ChildTaskStatus.done);
    });
  });

  group('ordem das tarefas', () {
    test('listForSpace pede ordenação por created_at e depois id', () async {
      final server = FakeServer({'child_profiles': []});
      final repo = SupabaseChildrenRepository(server.client);
      await repo.listForSpace('s1');
      final order = server.url.queryParameters['child_tasks.order'];
      expect(order, isNotNull);
      expect(order, contains('created_at.asc'));
      expect(order, contains('id.asc'));
      expect(
        order!.indexOf('created_at.asc') < order.indexOf('id.asc'),
        isTrue,
      );
      server.client.dispose();
    });
  });
  group('outros dados dos perfis de crianças', () {
    test('todos os envios inválidos falham sem revelar os dados', () async {
      final server = FakeServer({'child_profiles': [], 'child_tasks': []});
      addTearDown(server.client.dispose);
      final repo = SupabaseChildrenRepository(server.client);
      final longName = 'NomeFicticio' * 5;
      final longTitle = 'TituloFicticio' * 12;
      final calls = <(Future<void> Function(), String)>[
        (() => repo.add('s1', longName), longName),
        (() => repo.rename('c1', '  '), '  '),
        (() => repo.rename('c1', longName), longName),
        (() => repo.addTask('c1', ' \n '), ' \n '),
        (() => repo.addTask('c1', longTitle), longTitle),
      ];
      for (final (call, value) in calls) {
        try {
          await call();
          fail('Devia ter recusado o texto.');
        } on ArgumentError catch (e) {
          expect(e.invalidValue, isNull);
          if (value.trim().isNotEmpty) {
            expect(e.toString(), isNot(contains(value)));
          }
        }
        expect(server.asked, isEmpty);
      }
    });

    test('receitas mais recentes de pessoa são mantidas', () {
      final json = {
        ...defaultPersonAvatar('c1').toJson(),
        'version': 999,
        'futureField': true,
      };
      final expected = childFromRow({
        'id': 'c1',
        'name': 'Ana',
        'recipe': defaultPersonAvatar('c1').toJson(),
      });
      final child = childFromRow({'id': 'c1', 'name': 'Ana', 'recipe': json});
      expect(child.recipe, isNotNull);
      expect(child.recipe!.toJson(), expected.recipe!.toJson());
      for (final raw in [
        null,
        'pessoa',
        [],
        {'type': 'desconhecido'},
      ]) {
        final c = childFromRow({'id': 'c1', 'name': 'Ana', 'recipe': raw});
        expect(c.recipe, isNull);
        expect(c.look.ageBand, AvatarAgeBand.crianca);
      }
    });

    test('título que não é texto lança erro sem revelar os dados', () {
      expect(
        () => childFromRow({
          'id': 'c1',
          'name': 'Ana',
          'child_tasks': [
            {'id': 't1', 'title': 4321},
          ],
        }),
        throwsA(
          isA<FormatException>()
              .having(
                (e) => e.message,
                'mensagem',
                'Os dados da criança são inválidos.',
              )
              .having(
                (e) => e.toString().contains('4321'),
                'revela dados',
                isFalse,
              ),
        ),
      );
    });
  });
}
