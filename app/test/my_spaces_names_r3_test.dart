import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lumina/data/repositories/my_spaces_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

SpaceSummary _space(String id, String name) => SpaceSummary(
  id: id,
  name: name,
  kind: SpaceKind.house,
  role: SpaceRole.admin,
);

const _message = 'O nome do espaço tem de ter entre 1 e 80 caracteres.';

final _invalidName = isA<ArgumentError>().having(
  (e) => e.message,
  'message',
  _message,
);

void main() {
  group('sortSpaces', () {
    test(
      'coloca nomes com acentos portugueses na posição alfabética correta',
      () {
        final list = [
          _space('1', 'Zona'),
          _space('2', 'Águas'),
          _space('3', 'Óbidos'),
          _space('4', 'Casa'),
        ];
        sortSpaces(list);
        expect(list.map((s) => s.name).toList(), [
          'Águas',
          'Casa',
          'Óbidos',
          'Zona',
        ]);
      },
    );

    test('trata todos os acentos como a letra base', () {
      const groups = {
        'a': 'áàâãäÁÀÂÃÄ',
        'e': 'éèêëÉÈÊË',
        'i': 'íìîïÍÌÎÏ',
        'o': 'óòôõöÓÒÔÕÖ',
        'u': 'úùûüÚÙÛÜ',
        'c': 'çÇ',
        'n': 'ñÑ',
      };
      for (final entry in groups.entries) {
        final code = entry.key.codeUnitAt(0);
        final before = '${String.fromCharCode(code - 1)}z';
        final after = '${String.fromCharCode(code + 1)}a';
        for (final accented in entry.value.split('')) {
          final list = [
            _space('3', after),
            _space('2', '${accented}m'),
            _space('1', before),
          ];
          sortSpaces(list);
          expect(list.map((s) => s.id).toList(), [
            '1',
            '2',
            '3',
          ], reason: accented);
        }
      }
    });

    test('ignora espaços nas pontas só para a ordenação', () {
      final list = [
        _space('1', '  Zona  '),
        _space('2', 'Armazém'),
        _space('3', ' Oficina '),
      ];
      sortSpaces(list);
      expect(list.map((s) => s.name).toList(), [
        'Armazém',
        ' Oficina ',
        '  Zona  ',
      ]);
    });

    test('desempata nomes normalizados iguais pelo nome limpo, depois original e id', () {
      final input = [
        _space('d', 'casa'),
        _space('e', 'cása'),
        _space('b', 'casa'),
        _space('a', 'Casa'),
        _space('c', ' Casa '),
        _space('f', 'CASA'),
      ];
      // Primeiro pelo nome limpo em minúsculas (casa antes de cása),
      // depois pelo nome original e, por fim, pelo id.
      const expected = ['c', 'f', 'a', 'b', 'd', 'e'];
      final first = sortSpaces([...input]);
      final second = sortSpaces(input.reversed.toList());
      expect(first.map((s) => s.id).toList(), expected);
      expect(second.map((s) => s.id).toList(), expected);
      expect(first.first.name, ' Casa ');
    });

    test('devolve a mesma lista recebida, já ordenada', () {
      final list = [_space('1', 'B'), _space('2', 'A')];
      final result = sortSpaces(list);
      expect(identical(result, list), isTrue);
      expect(result.map((s) => s.id).toList(), ['2', '1']);
    });
  });

  group('createSpaceParams', () {
    test('rejeita nome vazio ou só espaços', () {
      for (final name in ['', '   ', '\n\t']) {
        expect(
          () => createSpaceParams(name: name, kind: SpaceKind.house),
          throwsA(_invalidName),
        );
      }
    });

    test('rejeita nome com mais de 80 pontos de código', () {
      for (final name in ['a' * 81, '🏠' * 81]) {
        expect(
          () => createSpaceParams(name: name, kind: SpaceKind.house),
          throwsA(_invalidName),
        );
      }
    });

    test('erro não inclui o nome original', () {
      final name = 'SegredoFicticio' * 6;
      try {
        createSpaceParams(name: name, kind: SpaceKind.house);
        fail('Era esperado um erro');
      } on ArgumentError catch (e) {
        expect(e.toString(), isNot(contains('SegredoFicticio')));
      }
    });

    test('aceita nome válido e faz trim', () {
      final params = createSpaceParams(
        name: '  Casa da Água  ',
        kind: SpaceKind.house,
      );
      expect(params['p_name'], 'Casa da Água');
      expect(params['p_kind'], toDbEnum(SpaceKind.house));

      for (final name in ['A', 'a' * 80, 'é' * 80, '🏠' * 80]) {
        expect(
          createSpaceParams(name: '  $name  ', kind: SpaceKind.house)['p_name'],
          name,
        );
      }
    });
  });

  group('SupabaseMySpacesRepository', () {
    late List<http.Request> requests;
    late SupabaseClient client;
    late SupabaseMySpacesRepository repository;

    setUp(() {
      requests = [];
      client = SupabaseClient(
        'http://localhost',
        'chave-ficticia',
        httpClient: MockClient((request) async {
          requests.add(request);
          final isCreate = request.url.path.endsWith('/rpc/create_space');
          return http.Response(
            jsonEncode(
              isCreate
                  ? 'espaco-1'
                  : [
                      {'id': 'espaco-1'},
                    ],
            ),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
            request: request,
          );
        }),
      );
      repository = SupabaseMySpacesRepository(client);
    });

    tearDown(() async {
      await client.dispose();
    });

    test(
      'criar e renomear rejeitam nomes inválidos antes de contactar o servidor',
      () async {
        for (final name in ['', '   ', 'a' * 81, '🏠' * 81]) {
          await expectLater(
            repository.create(name: name, kind: SpaceKind.house),
            throwsA(_invalidName),
          );
          await expectLater(
            repository.rename(spaceId: 'espaco-1', name: name),
            throwsA(_invalidName),
          );
        }
        expect(requests, isEmpty);
      },
    );

    test(
      'criar e renomear enviam nomes válidos sem espaços nas pontas',
      () async {
        expect(
          await repository.create(name: '  Casa  ', kind: SpaceKind.house),
          'espaco-1',
        );
        await repository.rename(spaceId: 'espaco-1', name: '  ${'🏠' * 80} ');
        expect(requests.length, 2);
        expect(
          (jsonDecode(requests[0].body) as Map<String, dynamic>)['p_name'],
          'Casa',
        );
        expect(requests[1].method, 'PATCH');
        expect(jsonDecode(requests[1].body), {'name': '🏠' * 80});
      },
    );
  });
}
