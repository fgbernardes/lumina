import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/zone_decoration_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/zone_decoration.dart';

DecorObject _object(
  DecorItem item, {
  String id = 'o1',
  int x = 500,
  int y = 500,
  int rotation = 0,
}) => DecorObject(id: id, catalogKey: item.key, x: x, y: y, rotation: rotation);

/// Chaves de uma restrição `check (<coluna> in (...))` da migração 0039.
Set<String> _sqlKeys(String column) {
  final sql = File('../backend/supabase/migrations/0039_zone_decoration.sql')
      .readAsStringSync();
  final list = RegExp('check \\($column in \\(([^)]*)\\)\\)').firstMatch(sql)!;
  return {for (final m in RegExp(r"'(\w+)'").allMatches(list[1]!)) m[1]!};
}

void main() {
  group('catálogo', () {
    test('as listas da app e da base de dados são iguais', () {
      expect(DecorItem.values, hasLength(38));
      expect({
        for (final i in DecorItem.values) i.key,
      }, _sqlKeys('catalog_key'));
      expect({for (final f in DecorFloor.values) f.key}, _sqlKeys('floor_key'));
      expect({
        for (final w in DecorWall.values) w.key,
      }, _sqlKeys('wall_color_key'));
    });

    test('todos os objetos cabem na divisão mais pequena dos modelos', () {
      for (final item in DecorItem.values) {
        expect(const DecorRoom(3, 2).canHold(item), isTrue, reason: item.key);
      }
    });

    test('uma chave desconhecida usa o aspeto por defeito', () {
      final decoration = ZoneDecoration(
        floorKey: 'floor_do_futuro',
        wallColorKey: 'wall_do_futuro',
        objects: const [DecorObject(id: 'o1', catalogKey: 'robot', x: 1, y: 2)],
      );
      expect(decoration.floor, isNull);
      expect(decoration.wall, isNull);
      expect(decoration.known, isEmpty);
      // Mas não se perde ao guardar.
      final params = saveDecorationParams('z1', decoration);
      expect(params['p_floor_key'], 'floor_do_futuro');
      expect((params['p_objects'] as List).single['catalog_key'], 'robot');
    });

    test('a categoria sugerida segue o tipo da divisão e do espaço', () {
      expect(
        suggestedCategory(ZoneKind.kitchen, SpaceKind.house),
        DecorCategory.kitchen,
      );
      expect(
        suggestedCategory(ZoneKind.workspace, SpaceKind.house),
        DecorCategory.office,
      );
      expect(
        suggestedCategory(ZoneKind.workspace, SpaceKind.garage),
        DecorCategory.garage,
      );
      expect(
        suggestedCategory(ZoneKind.workspace, SpaceKind.warehouse),
        DecorCategory.warehouse,
      );
      expect(suggestedCategory(ZoneKind.other, null), isNull);
    });
  });

  group('centro e encaixe', () {
    test('o exemplo do pedido: sofá ao meio de uma divisão de 7 por 5', () {
      const room = DecorRoom(7, 5);
      final sofa = _object(DecorItem.sofa);
      expect(room.spotOf(sofa), const DecorSpot(2, 2, 3, 1));
      final moved = room.moveTo(sofa, 2, 2);
      expect((moved.x, moved.y), (500, 500));
    });

    test('guardar e voltar a ler dá sempre as mesmas células', () {
      for (final size in [1, 2, 3, 5, 7, 12, 31, 48]) {
        final room = DecorRoom(size, size);
        for (final item in DecorItem.values) {
          for (final rotation in const [0, 90, 180, 270]) {
            final object = _object(item, rotation: rotation);
            final span = room.spotOf(object);
            for (var c = 0; c + span.width <= size; c++) {
              for (var r = 0; r + span.height <= size; r++) {
                final spot = room.spotOf(room.moveTo(object, c, r));
                expect((spot.column, spot.row), (c, r));
              }
            }
          }
        }
      }
    });

    test('ao ler, arredonda ao ponto válido mais próximo', () {
      const room = DecorRoom(5, 5);
      // Um valor escrito à mão, fora da grelha e encostado ao canto.
      expect(
        room.spotOf(_object(DecorItem.sofa, x: 1000, y: 0)),
        const DecorSpot(2, 0, 3, 1),
      );
      expect(
        room.spotOf(_object(DecorItem.chair, x: 512, y: 488)),
        const DecorSpot(2, 2, 1, 1),
      );
    });
  });

  group('rodar', () {
    test('mantém o centro do objeto e volta ao mesmo sítio', () {
      const room = DecorRoom(7, 5);
      for (final item in DecorItem.values) {
        final start = room.firstFree(_object(item), const [])!;
        var object = start;
        for (var i = 1; i <= 4; i++) {
          object = room.rotate(object, const [])!;
          expect((object.x, object.y), (start.x, start.y), reason: item.key);
          expect(object.rotation, i * 90 % 360);
        }
        expect(room.spotOf(object), room.spotOf(start), reason: item.key);
      }
    });

    test('sem espaço à volta do centro não roda', () {
      const room = DecorRoom(7, 5);
      final sofa = room.moveTo(_object(DecorItem.sofa), 0, 0);
      expect(room.rotate(sofa, const []), isNull);
      // Num corredor de duas linhas também não.
      const hallway = DecorRoom(12, 2);
      expect(hallway.rotate(hallway.moveTo(sofa, 4, 0), const []), isNull);
    });

    test('não roda para cima de outro objeto', () {
      const room = DecorRoom(7, 5);
      final sofa = room.moveTo(_object(DecorItem.sofa), 2, 2);
      final chair = room.moveTo(_object(DecorItem.chair, id: 'o2'), 3, 1);
      expect(room.rotate(sofa, [sofa, chair]), isNull);
    });
  });

  group('sobreposição', () {
    const room = DecorRoom(7, 5);

    test('dois objetos não ficam um por cima do outro', () {
      final a = room.moveTo(_object(DecorItem.sofa), 0, 0);
      final b = _object(DecorItem.armchair, id: 'o2');
      expect(room.issueAt(b, 2, 0, [a]), DecorIssue.overlap);
      expect(room.issueAt(b, 3, 0, [a]), isNull, reason: 'tocar na aresta');
      expect(room.issueAt(b, 7, 0, [a]), DecorIssue.outside);
      expect(room.issueAt(b, 0, -1, [a]), DecorIssue.outside);
    });

    test('o tapete fica por baixo de objetos, mas não de outro tapete', () {
      final rug = room.moveTo(_object(DecorItem.rugRound), 2, 2);
      final sofa = _object(DecorItem.sofa, id: 'o2');
      final otherRug = _object(DecorItem.rugRound, id: 'o3');
      expect(room.issueAt(sofa, 2, 2, [rug]), isNull);
      expect(room.issueAt(otherRug, 3, 3, [rug]), DecorIssue.overlap);
    });

    test('os tapetes vêm primeiro e o resto pela ordem de colocação', () {
      final decoration = ZoneDecoration(
        objects: [
          _object(DecorItem.chair, id: 'a'),
          _object(DecorItem.rugRound, id: 'b'),
          _object(DecorItem.desk, id: 'c'),
          _object(DecorItem.rugRound, id: 'd'),
        ],
      );
      expect(decoration.objects.map((o) => o.id), ['b', 'd', 'a', 'c']);
    });
  });

  group('primeiro lugar livre', () {
    test('começa no centro e vai para fora', () {
      const room = DecorRoom(5, 5);
      final placed = <DecorObject>[];
      for (var i = 0; i < 25; i++) {
        final next = room.firstFree(
          _object(DecorItem.chair, id: 'o$i'),
          placed,
        )!;
        placed.add(next);
      }
      expect(room.spotOf(placed.first), const DecorSpot(2, 2, 1, 1));
      expect({for (final o in placed) room.spotOf(o)}, hasLength(25));
      expect(
        room.firstFree(_object(DecorItem.chair, id: 'cheio'), placed),
        isNull,
      );
    });

    test('roda quando só cabe assim', () {
      const room = DecorRoom(3, 2);
      final bed = room.firstFree(_object(DecorItem.bedDouble), const [])!;
      expect(bed.rotation, 90);
      expect(room.spotOf(bed), const DecorSpot(0, 0, 3, 2));
      expect(const DecorRoom(2, 2).canHold(DecorItem.bedDouble), isFalse);
      expect(
        const DecorRoom(2, 2).firstFree(_object(DecorItem.bedDouble), const []),
        isNull,
      );
    });
  });

  test('uma divisão reduzida mostra o que deixou de caber', () {
    final car = const DecorRoom(6, 8).moveTo(_object(DecorItem.car), 0, 0);
    final chair = const DecorRoom(
      6,
      8,
    ).moveTo(_object(DecorItem.chair, id: 'o2'), 2, 0);
    const small = DecorRoom(2, 2);
    expect(small.issueOf(car, [car, chair]), DecorIssue.outside);
    const narrow = DecorRoom(2, 8);
    expect(narrow.issueOf(chair, [car, chair]), DecorIssue.overlap);
  });

  test('a procura ignora maiúsculas e acentos', () {
    expect(searchable(' Frigorífico'), 'frigorifico');
    expect(searchable('Armário METÁLICO'), 'armario metalico');
  });

  group('repositório', () {
    test('lê estilo, objetos por ordem e a versão mais recente', () {
      final all = decorationsFromRows([
        {
          'id': 'z1',
          'zone_styles': {
            'floor_key': 'floor_grass',
            'wall_color_key': null,
            'updated_at': '2026-12-27T10:00:00.12345+00:00',
          },
          'zone_objects': [
            {
              'id': 'o2',
              'catalog_key': 'chair',
              'x': 100,
              'y': 200,
              'rotation': 90,
              'sort_order': 1,
              'updated_at': '2026-12-27T10:00:00.123456+00:00',
            },
            {
              'id': 'o1',
              'catalog_key': 'sofa_2',
              'x': 500,
              'y': 500,
              'rotation': 0,
              'sort_order': 0,
              'updated_at': '2026-12-27T10:00:00+00:00',
            },
          ],
        },
        {'id': 'z2', 'zone_styles': null, 'zone_objects': <dynamic>[]},
        {
          'id': 'z3',
          'zone_styles': [
            {
              'floor_key': null,
              'wall_color_key': 'wall_ink',
              'updated_at': '2026-12-27T10:00:00+00:00',
            },
          ],
          'zone_objects': <dynamic>[],
        },
      ]);
      expect(all.keys, ['z1', 'z3']);
      expect(all['z1']!.floor, DecorFloor.grass);
      expect(all['z1']!.objects.map((o) => o.id), ['o1', 'o2']);
      expect(all['z1']!.objects.last.rotation, 90);
      // Tal como veio, sem perder os microssegundos.
      expect(all['z1']!.version, '2026-12-27T10:00:00.123456+00:00');
      expect(all['z3']!.wall, DecorWall.ink);
    });

    test('envia a lista completa, com a ordem e a versão lida', () {
      expect(
        saveDecorationParams(
          'z1',
          ZoneDecoration(
            floorKey: 'floor_stone',
            objects: [
              _object(DecorItem.chair, id: 'a', x: 100, y: 900, rotation: 270),
              _object(DecorItem.rugRound, id: 'b'),
            ],
            version: 'v7',
          ),
        ),
        {
          'p_zone': 'z1',
          'p_floor_key': 'floor_stone',
          'p_wall_color_key': null,
          'p_objects': [
            {
              'id': 'b',
              'catalog_key': 'rug_round',
              'x': 500,
              'y': 500,
              'rotation': 0,
              'sort_order': 0,
            },
            {
              'id': 'a',
              'catalog_key': 'chair',
              'x': 100,
              'y': 900,
              'rotation': 270,
              'sort_order': 1,
            },
          ],
          'p_expected_updated_at': 'v7',
        },
      );
    });

    test('os ids novos são UUID v4 e não se repetem', () {
      final random = Random(1);
      final ids = {for (var i = 0; i < 200; i++) newDecorObjectId(random)};
      expect(ids, hasLength(200));
      expect(
        ids,
        everyElement(
          matches(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
    });
  });
}
