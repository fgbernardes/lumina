import 'package:flutter/foundation.dart';

import '../../../data/repositories/zone_decoration_repository.dart';
import '../../../domain/models/decor_parts.dart';
import '../../../domain/models/zone_decoration.dart';

/// Resposta à última ação, para mostrar por baixo da planta.
enum DecorNotice {
  outside,
  overlap,
  noRotation,
  removed;

  bool get isError => this != removed;
}

/// Como está a prévia do objeto escolhido no catálogo.
enum DecorPlacing { ready, tooBig, noRoom }

/// Limite de objetos já atingido. Se forem os dois, conta o do espaço.
enum DecorLimit { zone, space }

/// O que se está a fazer a uma divisão, ainda por guardar: a decoração, o
/// objeto selecionado, a escolha do catálogo e os passos para desfazer.
class DecorationDraft extends ChangeNotifier {
  DecorationDraft({
    required ZoneDecoration saved,
    required this.room,
    this.elsewhere = 0,
    this.newId = newDecorObjectId,
  }) : _saved = saved,
       _current = saved;

  final DecorRoom room;

  /// Objetos nas outras divisões do espaço.
  final int elsewhere;
  final String Function() newId;

  final ZoneDecoration _saved;
  ZoneDecoration _current;
  final _undo = <ZoneDecoration>[];
  final _redo = <ZoneDecoration>[];

  /// Decoração antes dos movimentos em curso, que contam um só passo.
  ZoneDecoration? _beforeMove;
  bool _moving = false;
  String? _selectedId;
  DecorPiece? _choice;
  DecorNotice? _notice;
  int _noticeCount = 0;

  ZoneDecoration get current => _current;
  bool get hasChanges => !_current.looksLike(_saved);
  bool get canUndo => _undo.isNotEmpty || _movedSoFar;
  bool get canRedo => _redo.isNotEmpty;

  /// Verdadeiro depois de tocar em «Mover», até «Concluir».
  bool get moving => _moving;
  DecorNotice? get notice => _notice;

  /// Muda a cada aviso, para um aviso repetido voltar a ser lido.
  int get noticeCount => _noticeCount;

  DecorObject? get selected => _current.objects
      .where((o) => o.id == _selectedId && o.piece != null)
      .firstOrNull;

  bool get _movedSoFar =>
      _beforeMove != null && !_beforeMove!.looksLike(_current);

  /// Objetos que deixaram de caber ou que ficaram por cima de outros.
  bool get hasMisfits =>
      _current.drawable.any((o) => room.issueOf(o, _current.objects) != null);

  bool isMisfit(DecorObject object) =>
      room.issueOf(object, _current.objects) != null;

  DecorLimit? get limit {
    final here = _current.objects.length;
    if (elsewhere + here >= maxObjectsPerSpace) return DecorLimit.space;
    return here >= maxObjectsPerZone ? DecorLimit.zone : null;
  }

  /// Objeto escolhido no catálogo e onde ficaria. Um que não cabe aparece ao
  /// meio da divisão, com aviso.
  DecorPiece? get choice => _choice;

  ({DecorObject object, DecorPlacing placing})? get ghost {
    final item = _choice;
    if (item == null || limit != null) return null;
    final centred = DecorObject(
      id: '',
      catalogKey: item.key,
      metadata: item is DecorItem ? null : item,
      x: 500,
      y: 500,
    );
    if (!room.canHold(item)) {
      return (object: centred, placing: DecorPlacing.tooBig);
    }
    final free = room.firstFree(centred, _current.objects);
    return free == null
        ? (object: centred, placing: DecorPlacing.noRoom)
        : (object: free, placing: DecorPlacing.ready);
  }

  void choose(DecorPiece? item) {
    _settleMove();
    _choice = item;
    _selectedId = null;
    _tell(null);
  }

  /// Coloca o objeto escolhido e seleciona-o. Falso se não pode.
  bool add() {
    final preview = ghost;
    if (preview == null || preview.placing != DecorPlacing.ready) return false;
    final placed = preview.object;
    final id = newId();
    _change(
      _current.withObjects([
        ..._current.objects,
        DecorObject(
          id: id,
          catalogKey: placed.catalogKey,
          metadata: placed.metadata,
          x: placed.x,
          y: placed.y,
          rotation: placed.rotation,
        ),
      ]),
    );
    _choice = null;
    _selectedId = id;
    _tell(null);
    return true;
  }

  void select(String? id) {
    if (id == _selectedId && _choice == null) return;
    _settleMove();
    _choice = null;
    _selectedId = id;
    _tell(null);
  }

  void setFloor(DecorFloor? floor) {
    if (floor?.key == _current.floorKey) return;
    _change(_current.withFloor(floor));
    _tell(null);
  }

  void setWall(DecorWall? wall) {
    if (wall?.key == _current.wallColorKey) return;
    _change(_current.withWall(wall));
    _tell(null);
  }

  /// Pinta uma parte do objeto selecionado. Nulo volta à cor de origem.
  void setColor(DecorPart part, DecorColor? color) {
    final object = selected;
    if (object == null || object.paint[part] == color) return;
    _change(_withObject(object.withColor(part, color)));
    _tell(null);
  }

  /// Põe ou tira as pedras brancas da planta selecionada (ADR-065).
  void setPebbles(bool pebbles) {
    final object = selected;
    if (object == null ||
        object.item?.isPlant != true ||
        object.pebbles == pebbles) {
      return;
    }
    _change(_withObject(object.copyWith(pebbles: pebbles)));
    _tell(null);
  }

  /// A decoração com [object] no lugar do que tem o mesmo id.
  ZoneDecoration _withObject(DecorObject object) => _current.withObjects([
    for (final o in _current.objects) o.id == object.id ? object : o,
  ]);

  void toggleMoving() {
    if (selected == null) return;
    if (_moving) {
      _settleMove();
    } else {
      _startMove();
    }
    _tell(null);
  }

  /// Uma célula para o lado. Se não couber, fica onde está e diz porquê.
  void nudge(int columns, int rows) {
    final object = selected;
    if (object == null) return;
    if (!_moving) _startMove();
    final spot = room.spotOf(object);
    final column = spot.column + columns;
    final row = spot.row + rows;
    final issue = room.issueAt(object, column, row, _current.objects);
    // Um objeto que já estava por cima de outro pode sair aos poucos.
    final escaping = issue == DecorIssue.overlap && isMisfit(object);
    if (issue == null || escaping) {
      _replace(room.moveTo(object, column, row));
      _tell(null);
    } else {
      _tell(_noticeFor(issue));
    }
  }

  /// Leva o objeto selecionado para a célula onde o dedo está. Fica na última
  /// posição que serviu.
  void dragTo(int column, int row) {
    final object = selected;
    if (object == null) return;
    _beforeMove ??= _current;
    final spot = room.spotOf(object);
    if (spot.column == column && spot.row == row) return;
    final issue = room.issueAt(object, column, row, _current.objects);
    if (issue == null) {
      _replace(room.moveTo(object, column, row));
      _tell(null);
    } else if (_notice != _noticeFor(issue)) {
      _tell(_noticeFor(issue));
    }
  }

  /// O dedo levantou. Fora do modo de mover, cada arrasto é um passo.
  void endDrag() {
    if (_moving) return;
    _settleMove();
    notifyListeners();
  }

  void rotate() {
    final object = selected;
    if (object == null) return;
    final turned = room.rotate(object, _current.objects);
    if (turned == null) {
      _tell(DecorNotice.noRotation);
      return;
    }
    final wasMoving = _moving;
    _settleMove();
    _undo.add(_current);
    _replace(turned);
    if (wasMoving) _startMove();
    _tell(null);
  }

  void remove() {
    final object = selected;
    if (object == null) return;
    _change(
      _current.withObjects([
        for (final o in _current.objects)
          if (o.id != object.id) o,
      ]),
    );
    _selectedId = null;
    _tell(DecorNotice.removed);
  }

  void undo() {
    _settleMove();
    if (_undo.isEmpty) return;
    _redo.add(_current);
    _current = _undo.removeLast();
    _tell(null);
  }

  void redo() {
    _settleMove();
    if (_redo.isEmpty) return;
    _undo.add(_current);
    _current = _redo.removeLast();
    _tell(null);
  }

  void _startMove() {
    _moving = true;
    _beforeMove ??= _current;
  }

  /// Fecha os movimentos em curso num só passo.
  void _settleMove() {
    if (_movedSoFar) _undo.add(_beforeMove!);
    _beforeMove = null;
    _moving = false;
  }

  void _change(ZoneDecoration next) {
    _settleMove();
    _undo.add(_current);
    _redo.clear();
    _current = next;
  }

  void _replace(DecorObject object) {
    _redo.clear();
    _current = _withObject(object);
  }

  static DecorNotice _noticeFor(DecorIssue issue) => switch (issue) {
    DecorIssue.outside => DecorNotice.outside,
    DecorIssue.overlap => DecorNotice.overlap,
  };

  void _tell(DecorNotice? notice) {
    _notice = notice;
    if (notice != null) _noticeCount++;
    notifyListeners();
  }
}
