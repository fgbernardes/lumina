import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/floorplan_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/floorplan.dart';

const _kitchen = Zone(
  id: 'z-k',
  floorplanId: 'fp1',
  spaceId: 's1',
  name: 'zone.kitchen',
  kind: ZoneKind.kitchen,
  x: 7,
  y: 0,
  width: 5,
  height: 5,
);

void main() {
  test('floorplanFromRow e zoneFromRow', () {
    final p = floorplanFromRow({
      'id': 'fp1',
      'space_id': 's1',
      'template_id': 't1',
      'grid_cols': 12,
      'grid_rows': 12,
    });
    expect(p.id, 'fp1');
    expect(p.templateId, 't1');
    expect(p.gridCols, 12);

    final z = zoneFromRow({
      'id': 'z1',
      'floorplan_id': 'fp1',
      'space_id': 's1',
      'name': 'zone.kitchen',
      'kind': 'kitchen',
      'x': 7,
      'y': 0,
      'width': 5,
      'height': 5,
      'color': '#AABBCC',
      'responsible_user_id': null,
      'sort_order': 1,
    });
    expect(z.kind, ZoneKind.kitchen);
    expect(z.x, 7);
    expect(z.width, 5);
    expect(z.color, '#AABBCC');
  });

  test('createZonePayload e createEmptyFloorplanPayload', () {
    expect(createEmptyFloorplanPayload('s1'), {'space_id': 's1'});
    expect(
      createZonePayload(
        floorplanId: 'fp1',
        spaceId: 's1',
        name: '  Sala  ',
        kind: ZoneKind.livingRoom,
        x: 0,
        y: 0,
        width: 7,
        height: 5,
        sortOrder: 2,
      ),
      {
        'floorplan_id': 'fp1',
        'space_id': 's1',
        'name': 'Sala',
        'kind': 'living_room',
        'x': 0,
        'y': 0,
        'width': 7,
        'height': 5,
        'sort_order': 2,
      },
    );
  });

  test('templateFromRow', () {
    final t = templateFromRow({
      'id': 't1',
      'space_id': null,
      'name_key': 'template.t2_apartment',
      'space_kind': 'house',
    });
    expect(t.spaceKind, SpaceKind.house);
    expect(t.spaceId, isNull);
  });

  test('isZoneNameValid', () {
    expect(isZoneNameValid('Sala'), isTrue);
    expect(isZoneNameValid('  '), isFalse);
    expect(isZoneNameValid('x' * 61), isFalse);
    expect(isZoneNameValid('x' * 60), isTrue);
  });

  test('zoneFitsGrid e zonesOverlap', () {
    expect(zoneFitsGrid(_kitchen, 12, 12), isTrue);
    expect(
      zoneFitsGrid(
        const Zone(
          id: 'a',
          floorplanId: 'fp1',
          spaceId: 's1',
          name: 'x',
          kind: ZoneKind.other,
          x: 10,
          y: 0,
          width: 4,
          height: 2,
        ),
        12,
        12,
      ),
      isFalse,
    );
    expect(
      zonesOverlap(
        _kitchen,
        const Zone(
          id: 'z-s',
          floorplanId: 'fp1',
          spaceId: 's1',
          name: 'zone.living_room',
          kind: ZoneKind.livingRoom,
          x: 0,
          y: 0,
          width: 7,
          height: 5,
        ),
      ),
      isFalse,
    );
    expect(
      zonesOverlap(
        _kitchen,
        const Zone(
          id: 'z-x',
          floorplanId: 'fp1',
          spaceId: 's1',
          name: 'x',
          kind: ZoneKind.other,
          x: 6,
          y: 0,
          width: 3,
          height: 3,
        ),
      ),
      isTrue,
    );
  });

  test('suggestZonePlacement encontra o primeiro sítio livre', () {
    final spot = suggestZonePlacement(
      existing: [_kitchen],
      cols: 12,
      rows: 12,
      width: 3,
      height: 3,
    );
    expect(spot, (x: 0, y: 0));
    final full = suggestZonePlacement(
      existing: [
        const Zone(
          id: 'all',
          floorplanId: 'fp1',
          spaceId: 's1',
          name: 'tudo',
          kind: ZoneKind.other,
          x: 0,
          y: 0,
          width: 12,
          height: 12,
        ),
      ],
      cols: 12,
      rows: 12,
    );
    expect(full, isNull);
  });

  test('zonePlacementIssue', () {
    expect(
      zonePlacementIssue(
        name: ' ',
        zone: _kitchen,
        cols: 12,
        rows: 12,
        others: const [],
      ),
      ZonePlacementIssue.name,
    );
    expect(
      zonePlacementIssue(
        name: 'Cozinha',
        zone: const Zone(
          id: 'z',
          floorplanId: 'fp1',
          spaceId: 's1',
          name: 'Cozinha',
          kind: ZoneKind.kitchen,
          x: 11,
          y: 0,
          width: 3,
          height: 3,
        ),
        cols: 12,
        rows: 12,
        others: const [],
      ),
      ZonePlacementIssue.bounds,
    );
    expect(
      zonePlacementIssue(
        name: 'X',
        zone: const Zone(
          id: 'new',
          floorplanId: 'fp1',
          spaceId: 's1',
          name: 'X',
          kind: ZoneKind.other,
          x: 7,
          y: 0,
          width: 2,
          height: 2,
        ),
        cols: 12,
        rows: 12,
        others: [_kitchen],
      ),
      ZonePlacementIssue.overlap,
    );
    expect(
      zonePlacementIssue(
        name: 'Cozinha',
        zone: _kitchen,
        cols: 12,
        rows: 12,
        others: [_kitchen],
      ),
      isNull,
    );
  });
}
