import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lumina/data/repositories/space_members_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('permissões com valores inesperados', () {
    test('true e false são aceites', () {
      final row = {
        'user_id': 'u1',
        'role': 'member',
        'can_see_expenses': true,
        'can_see_others_tasks': false,
      };
      final m = spaceMemberFromRow(row, displayName: 'Ana');
      expect(m.canSeeExpenses, isTrue);
      expect(m.canSeeOthersTasks, isFalse);
    });

    test('ausente e null ficam true', () {
      final rowAusente = {'user_id': 'u1', 'role': 'member'};
      final mAusente = spaceMemberFromRow(rowAusente, displayName: 'Ana');
      expect(mAusente.canSeeExpenses, isTrue);
      expect(mAusente.canSeeOthersTasks, isTrue);

      final rowNull = {
        'user_id': 'u1',
        'role': 'member',
        'can_see_expenses': null,
        'can_see_others_tasks': null,
      };
      final mNull = spaceMemberFromRow(rowNull, displayName: 'Ana');
      expect(mNull.canSeeExpenses, isTrue);
      expect(mNull.canSeeOthersTasks, isTrue);
    });

    test('valores inesperados ficam false', () {
      final valores = ['false', 0, 1, [], {}, 'true', false];
      for (final v in valores) {
        final row = {
          'user_id': 'u1',
          'role': 'member',
          'can_see_expenses': v,
          'can_see_others_tasks': v,
        };
        final m = spaceMemberFromRow(row, displayName: 'Ana');
        expect(m.canSeeExpenses, isFalse, reason: 'valor $v');
        expect(m.canSeeOthersTasks, isFalse, reason: 'valor $v');
      }
    });

    test('true e false continuam a funcionar separados', () {
      final row = {
        'user_id': 'u1',
        'role': 'admin',
        'can_see_expenses': false,
        'can_see_others_tasks': true,
      };
      final m = spaceMemberFromRow(row, displayName: 'Zé');
      expect(m.canSeeExpenses, isFalse);
      expect(m.canSeeOthersTasks, isTrue);
    });
  });

  group('ordem alfabética portuguesa', () {
    test('acentos e maiúsculas são ignorados', () {
      final items = [
        _m('1', 'Zé'),
        _m('2', 'Ágata'),
        _m('3', 'Érica'),
        _m('4', 'Óscar'),
        _m('5', 'ana'),
        _m('6', '  Bruno  '),
      ];
      final sorted = sortMembers(items);
      expect(sorted.map((m) => m.userId).toList(), [
        '2',
        '5',
        '6',
        '3',
        '4',
        '1',
      ]);
    });

    test('acentos combinados são removidos na comparação', () {
      final items = [_m('1', 'A\u0301gata'), _m('2', 'Ze'), _m('3', 'Agata')];
      final sorted = sortMembers(items);
      expect(sorted.map((m) => m.userId).toList(), ['1', '3', '2']);
    });

    test('nomes vazios e só espaços ficam no fim', () {
      final items = [
        _m('1', ''),
        _m('2', 'Ana'),
        _m('3', '   '),
        _m('4', 'Zé'),
      ];
      final sorted = sortMembers(items);
      expect(sorted.map((m) => m.userId).toList(), ['2', '4', '1', '3']);
    });

    test('nomes originais não são alterados', () {
      final original = 'Ágata';
      final items = [_m('1', original)];
      sortMembers(items);
      expect(items.first.displayName, original);
    });
  });

  group('desempate estável', () {
    test('empates mantêm a ordem original', () {
      final items = [
        for (var i = 0; i < 120; i++)
          _m('u$i', ['Ana', 'ána', 'ANA', ' a\u0301na '][i % 4]),
      ];
      final originalIds = items.map((m) => m.userId).toList();
      final sorted = sortMembers(items);
      expect(sorted.map((m) => m.userId).toList(), originalIds);
    });

    test('nomes vazios empates mantêm ordem original', () {
      final items = [_m('1', ''), _m('2', '   '), _m('3', '')];
      final sorted = sortMembers(items);
      expect(sorted.map((m) => m.userId).toList(), ['1', '2', '3']);
    });

    test('devolve a mesma instância da lista', () {
      final items = [_m('1', 'B'), _m('2', 'A')];
      final result = sortMembers(items);
      expect(identical(result, items), isTrue);
    });
  });

  group('consulta determinística', () {
    test('listForSpace ordena por role e depois por user_id', () async {
      final fake = FakeServer({
        'space_members': [
          {
            'user_id': 'b',
            'role': 'member',
            'relationship': 'resident',
            'show_in_ranking': false,
            'can_see_expenses': true,
            'can_see_others_tasks': true,
          },
          {
            'user_id': 'a',
            'role': 'admin',
            'relationship': 'resident',
            'show_in_ranking': false,
            'can_see_expenses': true,
            'can_see_others_tasks': true,
          },
        ],
        'profiles': [
          {'id': 'a', 'display_name': 'Ana'},
          {'id': 'b', 'display_name': 'Bruno'},
        ],
      });
      addTearDown(fake.client.dispose);
      final repo = SupabaseSpaceMembersRepository(fake.client);
      final result = await repo.listForSpace('space1');
      final query = fake.urlOf('space_members').queryParameters;
      expect(query['order'], 'role.desc.nullslast,user_id.asc.nullslast');
      expect(query['limit'], '100');
      expect(result.map((m) => m.userId), ['a', 'b']);
    });
  });

  group('outros casos de leitura e ordenação', () {
    test('cada permissão lê o seu próprio valor', () {
      final ausente = Object();
      for (final v in <Object?>[
        ausente,
        null,
        true,
        false,
        'false',
        0,
        [],
        {},
      ]) {
        for (final field in ['can_see_expenses', 'can_see_others_tasks']) {
          final other = field == 'can_see_expenses'
              ? 'can_see_others_tasks'
              : 'can_see_expenses';
          final row = <String, dynamic>{
            'user_id': 'u1',
            'role': 'member',
            other: false,
          };
          if (!identical(v, ausente)) row[field] = v;
          final m = spaceMemberFromRow(row, displayName: 'Ana');
          final expected = identical(v, ausente) || v == null || v == true;
          expect(
            field == 'can_see_expenses'
                ? m.canSeeExpenses
                : m.canSeeOthersTasks,
            expected,
          );
          expect(
            other == 'can_see_expenses'
                ? m.canSeeExpenses
                : m.canSeeOthersTasks,
            isFalse,
          );
        }
      }
    });

    test('todos os acentos empatam com a letra simples', () {
      const accented = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
      const plain = 'aaaaaeeeeiiiiooooouuuucn';
      for (var i = 0; i < accented.length; i++) {
        for (final c in [accented[i], accented[i].toUpperCase()]) {
          final first = _m('first', ' $c ');
          final second = _m('second', plain[i]);
          final later = _m('later', '${plain[i]}z');
          final items = [later, first, second];
          sortMembers(items);
          expect(items, [first, second, later], reason: c);
          expect(first.displayName, ' $c ');
        }
      }
    });

    test('lista de tamanho fixo continua a ser ordenada', () {
      final original = [_m('3', 'Zé'), _m('1', 'Ágata'), _m('2', 'Bruno')];
      final items = List<SpaceMember>.generate(
        3,
        (i) => original[i],
        growable: false,
      );
      expect(identical(sortMembers(items), items), isTrue);
      expect(items.map((m) => m.userId), ['1', '2', '3']);
    });
  });
}

SpaceMember _m(String id, String name) =>
    SpaceMember(userId: id, role: SpaceRole.member, displayName: name);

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
