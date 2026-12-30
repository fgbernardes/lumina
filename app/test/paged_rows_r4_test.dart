import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/paged_rows.dart';

void main() {
  group('fetchAllById', () {
    test('lança ArgumentError se pageSize for 0', () {
      expect(
        fetchAllById(0, (afterId) async => []),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('lança ArgumentError se pageSize for negativo', () {
      expect(
        fetchAllById(-1, (afterId) async => []),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('lança FormatException com ids inválidos e não continua', () async {
      var calls = 0;
      final result = fetchAllById(2, (afterId) async {
        calls++;
        if (calls > 10) throw StateError('demasiadas chamadas');
        return [
          {'id': ''},
          {'id': 'b'},
        ];
      });
      await expectLater(
        result,
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'A resposta da lista tem identificadores inválidos ou repetidos.',
          ),
        ),
      );
      expect(calls, 1);
    });

    test(
      'lança FormatException com ids repetidos e não entra em ciclo',
      () async {
        var calls = 0;
        final result = fetchAllById(2, (afterId) async {
          calls++;
          if (calls > 10) throw StateError('demasiadas chamadas');
          return [
            {'id': 'a'},
            {'id': 'a'},
          ];
        });
        await expectLater(
          result,
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              'A resposta da lista tem identificadores inválidos ou repetidos.',
            ),
          ),
        );
        expect(calls, 1);
      },
    );

    test(
      'lança FormatException se página repetir id de página anterior',
      () async {
        var calls = 0;
        final result = fetchAllById(2, (afterId) async {
          calls++;
          if (calls > 10) throw StateError('demasiadas chamadas');
          if (calls == 1) {
            return [
              {'id': 'a'},
              {'id': 'b'},
            ];
          }
          return [
            {'id': 'b'},
            {'id': 'c'},
          ];
        });
        await expectLater(result, throwsA(isA<FormatException>()));
        expect(calls, 2);
      },
    );

    test('lê várias páginas válidas e a última incompleta', () async {
      final pages = [
        [
          {'id': 'a', 'v': 1},
          {'id': 'b', 'v': 2},
        ],
        [
          {'id': 'c', 'v': 3},
        ],
      ];
      var index = 0;
      final result = await fetchAllById(2, (afterId) async {
        if (index >= pages.length) return [];
        return pages[index++];
      });
      expect(result, [
        {'id': 'a', 'v': 1},
        {'id': 'b', 'v': 2},
        {'id': 'c', 'v': 3},
      ]);
    });

    test('termina com última página vazia depois de uma cheia', () async {
      var calls = 0;
      final result = await fetchAllById(2, (afterId) async {
        calls++;
        if (calls == 1) {
          return [
            {'id': 'a'},
            {'id': 'b'},
          ];
        }
        return [];
      });
      expect(result, [
        {'id': 'a'},
        {'id': 'b'},
      ]);
      expect(calls, 2);
    });
  });

  group('fetchRecent', () {
    test('devolve lista vazia se limit for 0 sem pedidos', () async {
      var calls = 0;
      final result = await fetchRecent(0, (from, to) async {
        calls++;
        return [];
      });
      expect(result, isEmpty);
      expect(calls, 0);
    });

    test('devolve lista vazia se limit for negativo sem pedidos', () async {
      var calls = 0;
      final result = await fetchRecent(-5, (from, to) async {
        calls++;
        return [];
      });
      expect(result, isEmpty);
      expect(calls, 0);
    });

    test('corta página maior e termina a leitura', () async {
      var calls = 0;
      final result = await fetchRecent(10, (from, to) async {
        calls++;
        return List.generate(20, (i) => {'id': 'id$i', 'v': i});
      });
      expect(result.length, 10);
      expect(result.first['id'], 'id0');
      expect(result.last['id'], 'id9');
      expect(calls, 1);
    });

    test('lê blocos acima de 500 linhas', () async {
      var calls = 0;
      final result = await fetchRecent(600, (from, to) async {
        calls++;
        final count = to - from + 1;
        return List.generate(
          count,
          (i) => {'id': 'id${from + i}', 'from': from},
        );
      });
      expect(result.length, 600);
      expect(calls, 2);
      expect(result.first['id'], 'id0');
      expect(result[499]['id'], 'id499');
      expect(result[500]['id'], 'id500');
      expect(result.last['id'], 'id599');
    });

    test(
      'para numa página menor e junta os blocos com mergeRowsById',
      () async {
        final asked = <(int, int)>[];
        final first = List<Map<String, dynamic>>.generate(
          500,
          (i) => {'id': 'id$i', 'v': 1},
        );
        final updated = <String, dynamic>{'id': 'id0', 'v': 99};
        final result = await fetchRecent(1500, (from, to) async {
          asked.add((from, to));
          if (from == 0) return first;
          if (from == 500) {
            return [
              updated,
              {'id': 'c', 'v': 3},
            ];
          }
          throw StateError('não devia pedir outra página');
        });
        expect(asked, [(0, 499), (500, 999)]);
        expect(result, hasLength(501));
        expect(identical(result.first, updated), isTrue);
        expect(result[1], first[1]);
        expect(result.last, {'id': 'c', 'v': 3});
      },
    );

    test('corta o primeiro bloco maior e não pede os seguintes', () async {
      final asked = <(int, int)>[];
      final input = List<Map<String, dynamic>>.generate(
        502,
        (i) => {'id': 'id$i'},
      );
      final result = await fetchRecent(1200, (from, to) async {
        asked.add((from, to));
        return input;
      });
      expect(asked, [(0, 499)]);
      expect(result, hasLength(500));
      expect(identical(result.first, input.first), isTrue);
      expect(identical(result.last, input[499]), isTrue);
    });

    test(
      'corta depois de um bloco válido e ignora repetidos no excesso',
      () async {
        final asked = <(int, int)>[];
        final latest = <String, dynamic>{'id': 'id0', 'v': 2};
        final result = await fetchRecent(502, (from, to) async {
          asked.add((from, to));
          if (from == 0) {
            return List.generate(500, (i) => {'id': 'id$i', 'v': 1});
          }
          return [
            latest,
            {'id': 'extra'},
            {'id': 'id0', 'v': 3},
            {'id': 'fora'},
          ];
        });
        expect(asked, [(0, 499), (500, 501)]);
        expect(result, hasLength(501));
        expect(identical(result.first, latest), isTrue);
        expect(result.last['id'], 'extra');
      },
    );
  });

  group('fetchAllById nas páginas finais', () {
    test(
      'recusa identificadores inválidos e repetidos na última página',
      () async {
        final finalPages = <List<Map<String, dynamic>>>[
          [{}],
          [
            {'id': null},
          ],
          [
            {'id': 3},
          ],
          [
            {'id': true},
          ],
          [
            {'id': ''},
          ],
          [
            {'id': 'a'},
          ],
        ];
        for (final last in finalPages) {
          var calls = 0;
          await expectLater(
            fetchAllById(2, (_) async {
              calls++;
              if (calls == 1) {
                return [
                  {'id': 'a'},
                  {'id': 'b'},
                ];
              }
              return last;
            }),
            throwsA(
              isA<FormatException>()
                  .having(
                    (e) => e.message,
                    'mensagem',
                    'A resposta da lista tem identificadores inválidos ou repetidos.',
                  )
                  .having((e) => e.source, 'dados recebidos', isNull),
            ),
          );
          expect(calls, 2);
        }
      },
    );

    test('não faz pedidos com tamanho de página inválido', () async {
      for (final size in [0, -1]) {
        var calls = 0;
        await expectLater(
          fetchAllById(size, (_) async {
            calls++;
            return [];
          }),
          throwsArgumentError,
        );
        expect(calls, 0);
      }
    });

    test('avança pelo último identificador sem exigir ordem', () async {
      final cursors = <String?>[];
      final row = <String, dynamic>{'id': 'z'};
      final result = await fetchAllById(2, (after) async {
        cursors.add(after);
        if (after == null) {
          return [
            row,
            {'id': 'a'},
          ];
        }
        return [];
      });
      expect(cursors, [null, 'a']);
      expect(identical(result.first, row), isTrue);
    });
  });
}
