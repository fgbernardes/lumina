import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/i18n/gen/app_localizations.dart';
import '../../../core/theme/lumina_palette.dart';
import '../../../core/theme/lumina_tokens.dart';
import '../../../domain/models/zone_decoration.dart';
import 'decor_art.dart';
import 'decor_objects.dart';
import 'decoration_draft.dart';

/// Por cima da divisão que se está a personalizar: a prévia do objeto
/// escolhido, o contorno do selecionado, e os toques e arrastos.
class DecorationStage extends StatefulWidget {
  const DecorationStage({
    super.key,
    required this.draft,
    required this.cell,
    required this.label,
    required this.focusNode,
  });

  final DecorationDraft draft;
  final double cell;

  /// O que o leitor de ecrã diz desta zona da planta.
  final String label;
  final FocusNode focusNode;

  @override
  State<DecorationStage> createState() => _DecorationStageState();
}

class _DecorationStageState extends State<DecorationStage> {
  /// Do canto do objeto ao dedo, em dp, enquanto se arrasta.
  Offset? _grip;

  DecorationDraft get _draft => widget.draft;

  Rect _rectOf(DecorObject object) =>
      decorSpotRect(_draft.room.spotOf(object), widget.cell);

  /// O objeto debaixo do dedo. Cada um tem uma área de toque de 48 dp, sem sair
  /// da divisão; onde duas se cruzam ganha o centro mais perto.
  DecorObject? _objectAt(Offset point) {
    final room = Rect.fromLTWH(
      0,
      0,
      _draft.room.width * widget.cell,
      _draft.room.height * widget.cell,
    );
    DecorObject? best;
    var bestDistance = double.infinity;
    for (final object in _draft.current.known) {
      final rect = _rectOf(object);
      final area = Rect.fromCenter(
        center: rect.center,
        width: math.max(rect.width, LuminaTokens.touchMin),
        height: math.max(rect.height, LuminaTokens.touchMin),
      ).intersect(room);
      if (!area.contains(point)) continue;
      final distance = (rect.center - point).distanceSquared;
      if (distance <= bestDistance) {
        best = object;
        bestDistance = distance;
      }
    }
    return best;
  }

  void _tap(TapUpDetails details) {
    widget.focusNode.requestFocus();
    _draft.select(_objectAt(details.localPosition)?.id);
  }

  void _dragStart(DragStartDetails details) {
    final object = _objectAt(details.localPosition);
    if (object == null) return;
    widget.focusNode.requestFocus();
    _draft.select(object.id);
    _grip = details.localPosition - _rectOf(object).topLeft;
  }

  void _dragUpdate(DragUpdateDetails details) {
    final grip = _grip;
    if (grip == null) return;
    final corner = details.localPosition - grip;
    _draft.dragTo(
      (corner.dx / widget.cell).round(),
      (corner.dy / widget.cell).round(),
    );
  }

  void _dragEnd() {
    if (_grip == null) return;
    _grip = null;
    _draft.endDrag();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    image: true,
    // Diz a posição nova cada vez que o objeto selecionado se move ou roda.
    liveRegion: _draft.selected != null,
    child: Focus(
      focusNode: widget.focusNode,
      child: RawGestureDetector(
        key: const Key('decor-stage'),
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: {
          TapGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                TapGestureRecognizer.new,
                (tap) => tap.onTapUp = _tap,
              ),
          _ObjectDragRecognizer:
              GestureRecognizerFactoryWithHandlers<_ObjectDragRecognizer>(
                () =>
                    _ObjectDragRecognizer((point) => _objectAt(point) != null),
                (drag) => drag
                  ..onStart = _dragStart
                  ..onUpdate = _dragUpdate
                  ..onEnd = ((_) => _dragEnd())
                  ..onCancel = _dragEnd,
              ),
        },
        child: ListenableBuilder(
          listenable: Listenable.merge([_draft, widget.focusNode]),
          builder: (context, _) {
            final onDark = context.darkGround(
              chosenFloor: _draft.current.floor != null,
            );
            final selected = _draft.selected;
            return CustomPaint(
              painter: _StagePainter(
                room: _draft.room,
                cell: widget.cell,
                onDark: onDark,
                ground: context.groundPalette(dark: onDark),
                ghost: _draft.ghost,
                selected: selected,
                selectedName: selected == null
                    ? null
                    : AppLocalizations.of(context)
                          .decorItemName(selected.catalogKey),
                nameStyle: Theme.of(context).textTheme.labelSmall!,
                nameScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.3),
                focused:
                    widget.focusNode.hasPrimaryFocus &&
                    FocusManager.instance.highlightMode ==
                        FocusHighlightMode.traditional,
              ),
              child: const SizedBox.expand(),
            );
          },
        ),
      ),
    ),
  );
}

/// Arrasto que só começa em cima de um objeto e ganha à lista que se desloca:
/// fora dos objetos, o dedo continua a deslocar o ecrã.
class _ObjectDragRecognizer extends PanGestureRecognizer {
  _ObjectDragRecognizer(this.startsAt) {
    dragStartBehavior = DragStartBehavior.down;
  }

  final bool Function(Offset local) startsAt;

  @override
  DeviceGestureSettings get gestureSettings =>
      // Metade da folga da lista: o arrasto decide-se primeiro.
      const DeviceGestureSettings(touchSlop: kTouchSlop / 4);

  @override
  bool isPointerAllowed(PointerEvent event) =>
      super.isPointerAllowed(event) && startsAt(event.localPosition);
}

class _StagePainter extends CustomPainter {
  _StagePainter({
    required this.room,
    required this.cell,
    required this.onDark,
    required this.ground,
    required this.ghost,
    required this.selected,
    required this.selectedName,
    required this.nameStyle,
    required this.nameScaler,
    required this.focused,
  }) : super(repaint: DecorArt.instance);

  final DecorRoom room;
  final double cell;
  final bool onDark;

  /// Cores do tema em uso para este chão: seleção, foco e avisos.
  final LuminaPalette ground;
  final ({DecorObject object, DecorPlacing placing})? ghost;
  final DecorObject? selected;
  final String? selectedName;
  final TextStyle nameStyle;
  final TextScaler nameScaler;
  final bool focused;

  @override
  void paint(Canvas canvas, Size size) {
    final whole = Offset.zero & size;
    if (ghost case final ghost?) _paintGhost(canvas, whole, ghost);
    if (selected case final selected?) _paintSelection(canvas, whole, selected);
    if (focused) {
      final ring = RRect.fromRectAndRadius(
        whole.deflate(LuminaTokens.focusWidth / 2),
        const Radius.circular(6),
      );
      // A risca por dentro garante os 3:1 do foco também sobre os chãos mais
      // cheios.
      canvas
        ..drawRRect(
          ring.deflate(1.5),
          _line(ground.focusHalo, LuminaTokens.focusWidth),
        )
        ..drawRRect(ring, _line(ground.focus, LuminaTokens.focusWidth));
    }
  }

  static Paint _line(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  void _paintGhost(
    Canvas canvas,
    Rect whole,
    ({DecorObject object, DecorPlacing placing}) ghost,
  ) {
    final rect = decorSpotRect(
      room.spotOf(ghost.object),
      cell,
    ).intersect(whole.deflate(2.5));
    canvas
      ..save()
      ..clipRect(whole)
      ..saveLayer(whole, Paint()..color = const Color(0xCC000000));
    paintDecorObject(
      canvas,
      ghost.object,
      room,
      cell,
      ink: decorInk(onDark: onDark),
    );
    canvas.restore();
    final ready = ghost.placing == DecorPlacing.ready;
    final color = ready ? ground.scheme.primary : ground.scheme.error;
    paintDashedOutline(canvas, rect, color, width: 2.5);
    if (!ready) paintDecorWarning(canvas, rect, color, ground.groundHalo);
    canvas.restore();
  }

  void _paintSelection(Canvas canvas, Rect whole, DecorObject object) {
    final rect = decorSpotRect(room.spotOf(object), cell).intersect(whole);
    final outline = RRect.fromRectAndRadius(
      rect.deflate(1.5),
      const Radius.circular(5),
    );
    // Uma risca clara à volta separa o contorno de um objeto da mesma cor.
    canvas
      ..drawRRect(outline, _line(ground.groundHalo, 6))
      ..drawRRect(outline, _line(ground.scheme.primary, 3));
    for (final corner in [
      outline.outerRect.topLeft,
      outline.outerRect.topRight,
      outline.outerRect.bottomLeft,
      outline.outerRect.bottomRight,
    ]) {
      canvas
        ..drawCircle(corner, 5, Paint()..color = ground.groundHalo)
        ..drawCircle(corner, 3.5, Paint()..color = ground.scheme.primary);
    }
    _paintName(canvas, whole, rect);
  }

  /// O nome por cima do objeto, só se couber inteiro na divisão.
  void _paintName(Canvas canvas, Rect whole, Rect rect) {
    final painter = TextPainter(
      text: TextSpan(
        text: selectedName,
        style: nameStyle.copyWith(
          color: ground.scheme.onInverseSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: nameScaler,
      maxLines: 1,
    )..layout();
    final tag = Size(painter.width + 12, painter.height + 4);
    final top = rect.top - tag.height - 6;
    if (top >= whole.top && tag.width <= whole.width) {
      final left = (rect.center.dx - tag.width / 2).clamp(
        whole.left,
        whole.right - tag.width,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Offset(left, top) & tag,
          const Radius.circular(6),
        ),
        Paint()..color = ground.scheme.inverseSurface,
      );
      painter.paint(canvas, Offset(left + 6, top + 2));
    }
    painter.dispose();
  }

  @override
  bool shouldRepaint(_StagePainter old) =>
      old.ghost != ghost ||
      old.selected != selected ||
      old.cell != cell ||
      old.onDark != onDark ||
      old.ground != ground ||
      old.focused != focused ||
      old.nameScaler != nameScaler ||
      old.selectedName != selectedName;
}
