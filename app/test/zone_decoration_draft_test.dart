import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/domain/models/decor_parts.dart';
import 'package:lumina/domain/models/zone_decoration.dart';
import 'package:lumina/features/floorplan/decoration/decoration_draft.dart';

DecorationDraft _draft({
  ZoneDecoration? saved,
  DecorRoom room = const DecorRoom(7, 5),
  int elsewhere = 0,
}) {
  var serial = 0;
  return DecorationDraft(
    saved: saved ?? ZoneDecoration.none,
    room: room,
    elsewhere: elsewhere,
    newId: () => 'novo${++serial}',
  );
}

List<DecorObject> _chairs(int count, DecorRoom room) => [
  for (var i = 0; i < count; i++)
    room.moveTo(
      DecorObject(id: 'c$i', catalogKey: 'chair', x: 0, y: 0),
      i % room.width,
      i ~/ room.width,
    ),
];

void main() {
  test('desfazer volta ao passo anterior e refazer repõe', () {
    final draft = _draft()
      ..setFloor(DecorFloor.stone)
      ..setWall(DecorWall.ink);
    expect(draft.hasChanges, isTrue);
    draft.undo();
    expect((draft.current.floor, draft.current.wall), (DecorFloor.stone, null));
    draft.undo();
    expect(draft.hasChanges, isFalse);
    expect(draft.canUndo, isFalse);
    draft
      ..redo()
      ..redo();
    expect(draft.current.wall, DecorWall.ink);
    expect(draft.canRedo, isFalse);
  });

  test('mudar a cor de uma parte é um passo e volta à cor de origem', () {
    final draft = _draft()
      ..choose(DecorItem.sofa)
      ..add();
    Map<DecorPart, DecorColor> paint() => draft.current.objects.single.paint;
    draft.setColor(DecorPart.fabric, DecorColor.lavender);
    draft.setColor(DecorPart.cushions, DecorColor.amber);
    expect(paint(), {
      DecorPart.fabric: DecorColor.lavender,
      DecorPart.cushions: DecorColor.amber,
    });
    // Continua selecionado, para se experimentar outra.
    expect(draft.selected, isNotNull);
    draft.undo();
    expect(paint(), {DecorPart.fabric: DecorColor.lavender});
    draft.redo();
    draft.setColor(DecorPart.cushions, null);
    expect(paint(), {DecorPart.fabric: DecorColor.lavender});
    // Mover e rodar não perdem a cor.
    draft
      ..nudge(1, 0)
      ..rotate();
    expect(paint(), {DecorPart.fabric: DecorColor.lavender});
  });

  test('as pedras brancas são um passo, só das plantas, e desfazem-se', () {
    final draft = _draft()
      ..choose(DecorItem.fern)
      ..add();
    bool pebbles() => draft.current.objects.single.pebbles;
    expect(pebbles(), isFalse, reason: 'por defeito não há pedras');
    draft.setPebbles(true);
    expect(pebbles(), isTrue);
    // Mudar o vaso, mover e rodar não as tiram.
    draft
      ..setColor(DecorPart.pot, DecorColor.lavender)
      ..nudge(1, 0)
      ..rotate();
    expect(pebbles(), isTrue);
    draft
      ..undo()
      ..undo()
      ..undo()
      ..undo();
    expect(pebbles(), isFalse);
    final sofa = _draft()
      ..choose(DecorItem.sofa)
      ..add()
      ..setPebbles(true);
    expect(sofa.current.objects.single.pebbles, isFalse);
  });

  test('a mesma cor outra vez não conta como passo', () {
    final draft = _draft()
      ..choose(DecorItem.chair)
      ..add()
      ..setColor(DecorPart.seat, null);
    draft.undo();
    expect(draft.current.objects, isEmpty);
  });

  test('uma ação nova depois de desfazer limpa o refazer', () {
    final draft = _draft()
      ..setFloor(DecorFloor.stone)
      ..undo()
      ..setFloor(DecorFloor.grass);
    expect(draft.canRedo, isFalse);
    draft.undo();
    expect(draft.hasChanges, isFalse);
  });

  test('escolher outra vez o mesmo chão não conta como passo', () {
    final draft = _draft()..setFloor(null);
    expect(draft.canUndo, isFalse);
  });

  test('os movimentos até «Concluir» contam um passo', () {
    final draft = _draft()
      ..choose(DecorItem.chair)
      ..add();
    final start = draft.selected!;
    draft
      ..toggleMoving()
      ..nudge(1, 0)
      ..nudge(1, 0)
      ..nudge(0, 1)
      ..select(null);
    expect(draft.current.objects.single, isNot(start));
    draft.undo();
    expect(draft.current.objects.single, start);
    draft.undo();
    expect(draft.current.objects, isEmpty);
  });

  test('desfazer a meio de mover volta ao início do movimento', () {
    final draft = _draft()
      ..choose(DecorItem.chair)
      ..add();
    final start = draft.selected!;
    draft
      ..toggleMoving()
      ..nudge(1, 0)
      ..nudge(1, 0);
    expect(draft.canUndo, isTrue);
    draft.undo();
    expect(draft.selected, start);
    expect(draft.moving, isFalse);
  });

  test('cada arrasto conta um passo e fica na última posição que serviu', () {
    final draft = _draft()
      ..choose(DecorItem.chair)
      ..add();
    final start = draft.selected!;
    draft
      ..dragTo(4, 2)
      ..dragTo(6, 2)
      ..dragTo(9, 2)
      ..endDrag();
    expect(draft.room.spotOf(draft.selected!).column, 6);
    expect(draft.notice, DecorNotice.outside);
    draft.undo();
    expect(draft.selected, start);
  });

  test('retirar avisa, tira a seleção e desfaz-se', () {
    final draft = _draft()
      ..choose(DecorItem.sofa)
      ..add()
      ..remove();
    expect(draft.current.objects, isEmpty);
    expect(draft.selected, isNull);
    expect(draft.notice, DecorNotice.removed);
    draft.undo();
    expect(draft.current.objects, hasLength(1));
  });

  test('um objeto que não cabe mostra-se mas não se adiciona', () {
    final draft = _draft(room: const DecorRoom(2, 2))..choose(DecorItem.car);
    expect(draft.ghost!.placing, DecorPlacing.tooBig);
    expect(draft.add(), isFalse);
    draft.choose(DecorItem.pallet);
    expect(draft.add(), isTrue);
    draft.choose(DecorItem.chair);
    expect(draft.ghost!.placing, DecorPlacing.noRoom);
    expect(draft.add(), isFalse);
  });

  test('os limites contam a prévia, e o do espaço vale primeiro', () {
    const room = DecorRoom(7, 5);
    final saved = ZoneDecoration(objects: _chairs(19, room));
    final draft = _draft(saved: saved)..choose(DecorItem.chair);
    expect(draft.limit, isNull);
    expect(draft.add(), isTrue);
    expect(draft.limit, DecorLimit.zone);
    draft.choose(DecorItem.chair);
    expect(draft.ghost, isNull);
    expect(draft.add(), isFalse);
    expect(_draft(saved: saved, elsewhere: 181).limit, DecorLimit.space);
    expect(
      (_draft(saved: saved, elsewhere: 180)
            ..choose(DecorItem.chair)
            ..add())
          .limit,
      DecorLimit.space,
    );
  });

  test('um objeto sobreposto pode sair aos poucos', () {
    const room = DecorRoom(7, 5);
    // Dois sofás no mesmo sítio, como depois de a divisão encolher.
    final draft = _draft(
      saved: ZoneDecoration(
        objects: const [
          DecorObject(id: 'a', catalogKey: 'sofa_2', x: 500, y: 500),
          DecorObject(id: 'b', catalogKey: 'sofa_2', x: 500, y: 500),
        ],
      ),
    );
    expect(draft.hasMisfits, isTrue);
    draft
      ..select('b')
      ..nudge(1, 0);
    expect(room.spotOf(draft.selected!).column, 3);
    draft
      ..nudge(-1, 0)
      ..nudge(0, 1);
    expect(draft.hasMisfits, isFalse);
    // Depois de sair já não pode voltar para cima do outro.
    draft.nudge(0, -1);
    expect(draft.notice, DecorNotice.overlap);
    expect(room.spotOf(draft.selected!).row, 3);
  });
}
