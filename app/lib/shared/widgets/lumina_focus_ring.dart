import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/theme/lumina_tokens.dart';

/// Contorno do foco por teclado, igual em toda a app (WCAG 2.2: 2.4.7 e
/// 1.4.11). É desenhado por cima de tudo, à volta do comando com foco, por isso
/// também se vê em diálogos, menus e listas.
///
/// Segue o [FocusManager]: com o dedo o Flutter passa para
/// [FocusHighlightMode.touch] e o contorno desaparece. Os campos de texto e as
/// listas pendentes já mostram o foco no próprio contorno e ficam de fora.
///
/// Também traz para o ecrã o comando que recebe o foco (2.4.11): quando a
/// tecla Tab recomeça num comando que ficou para cima, o Flutter não desloca a
/// lista e o foco ficava fora da vista.
class LuminaFocusRing extends StatefulWidget {
  const LuminaFocusRing({super.key, required this.child});

  final Widget child;

  @override
  State<LuminaFocusRing> createState() => _LuminaFocusRingState();
}

/// Onde está o comando com foco e que forma tem.
typedef FocusRingTarget = ({Rect rect, ShapeBorder? shape});

class _LuminaFocusRingState extends State<LuminaFocusRing> {
  final _target = ValueNotifier<FocusRingTarget?>(null);
  bool _measuring = false;

  /// Último comando que se trouxe para o ecrã. Só acontece quando o foco muda,
  /// para não prender quem depois desloca a lista com o rato.
  FocusNode? _revealed;

  @override
  void initState() {
    super.initState();
    FocusManager.instance
      ..addListener(_follow)
      ..addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance
      ..removeListener(_follow)
      ..removeHighlightModeListener(_onHighlightMode);
    _target.dispose();
    super.dispose();
  }

  void _onHighlightMode(FocusHighlightMode mode) => _follow();

  void _follow() {
    _measureAfterFrame();
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// Mede depois da frame, com as posições já certas. Enquanto houver foco
  /// repete em cada frame (para acompanhar deslocamentos e animações), mas
  /// nunca pede frames por si.
  void _measureAfterFrame() {
    if (_measuring) return;
    _measuring = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _measuring = false;
      if (!mounted) return;
      final context = _focusedContext();
      if (context != null) _reveal(context);
      _target.value = context == null ? null : _targetOf(context);
      if (context != null) _measureAfterFrame();
    });
  }

  void _reveal(BuildContext context) {
    final node = FocusManager.instance.primaryFocus;
    if (identical(node, _revealed)) return;
    _revealed = node;
    if (Scrollable.maybeOf(context) == null) return;
    // Primeiro o fim e depois o princípio: se não couber todo, fica à vista
    // onde o comando começa.
    for (final edge in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      Scrollable.ensureVisible(context, alignmentPolicy: edge);
    }
  }

  static BuildContext? _focusedContext() {
    final manager = FocusManager.instance;
    if (manager.highlightMode != FocusHighlightMode.traditional) return null;
    final node = manager.primaryFocus;
    if (node == null || node is FocusScopeNode) return null;
    final context = node.context;
    return context != null && context.mounted ? context : null;
  }

  static FocusRingTarget? _targetOf(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    if (_showsOwnFocus(context)) return null;
    final rect = _visibleRect(box);
    // Um comando com foco que a lista guardou fora do ecrã não tem posição.
    if (!rect.isFinite || rect.isEmpty) return null;
    return (rect: rect, shape: _shapeOf(context, box.size));
  }

  /// Campos de texto (o contorno está por cima do cursor) e listas pendentes
  /// (o contorno está por baixo do comando).
  static bool _showsOwnFocus(BuildContext context) {
    if (context.findAncestorWidgetOfExactType<InputDecorator>()?.isFocused ??
        false) {
      return true;
    }
    Element? element = context as Element;
    for (var depth = 0; depth < 12 && element != null; depth++) {
      final widget = element.widget;
      if (widget is InputDecorator) return widget.isFocused;
      Element? only;
      var children = 0;
      element.visitChildren((child) {
        only = child;
        children++;
      });
      element = children == 1 ? only : null;
    }
    return false;
  }

  /// Parte do comando que se vê, em coordenadas do ecrã.
  static Rect _visibleRect(RenderBox box) {
    var rect = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    RenderObject child = box;
    for (var parent = box.parent; parent != null; parent = parent.parent) {
      final clip = parent.describeApproximatePaintClip(child);
      if (clip != null) {
        rect = rect.intersect(
          MatrixUtils.transformRect(parent.getTransformTo(null), clip),
        );
      }
      child = parent;
    }
    return rect;
  }

  /// Forma do botão ou do cartão, para o contorno acompanhar os cantos.
  static ShapeBorder? _shapeOf(BuildContext context, Size size) {
    ShapeBorder? shape;
    var steps = 0;
    context.visitAncestorElements((ancestor) {
      final widget = ancestor.widget;
      if (widget is InkResponse) {
        final box = ancestor.findRenderObject();
        if (box is RenderBox && box.hasSize && box.size == size) {
          final radius = widget.borderRadius;
          shape =
              widget.customBorder ??
              (radius == null
                  ? null
                  : RoundedRectangleBorder(borderRadius: radius));
        }
        return false;
      }
      return ++steps < 12;
    });
    return shape;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: FocusRingPainter(
                  target: _target,
                  color: isDark
                      ? LuminaTokens.focoEscuro
                      : LuminaTokens.focoClaro,
                  halo: isDark ? LuminaTokens.onAccent : Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Traço da cor de foco com um halo contrastante dos dois lados: vê-se sobre
/// qualquer fundo, incluindo os botões cheios e as fichas coloridas.
class FocusRingPainter extends CustomPainter {
  FocusRingPainter({
    required this.target,
    required this.color,
    required this.halo,
  }) : super(repaint: target);

  final ValueListenable<FocusRingTarget?> target;
  final Color color;
  final Color halo;

  static const double _haloWidth = 1.5;
  static const double _stroke = LuminaTokens.focusWidth;

  /// Distância entre o comando e o meio do traço.
  static const double _grow = _haloWidth + _stroke / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final value = target.value;
    if (value == null) return;
    // Encostado à margem do ecrã, o traço fica do lado de dentro.
    final rect = value.rect
        .inflate(_grow)
        .intersect((Offset.zero & size).deflate(_haloWidth + _stroke / 2));
    if (rect.width <= 0 || rect.height <= 0) return;
    final path = _path(rect, value.shape);
    final paint = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawPath(
        path,
        paint
          ..strokeWidth = _stroke + 2 * _haloWidth
          ..color = halo,
      )
      ..drawPath(
        path,
        paint
          ..strokeWidth = _stroke
          ..color = color,
      );
  }

  static Path _path(Rect rect, ShapeBorder? shape) {
    if (shape is RoundedRectangleBorder) {
      final radius = shape.borderRadius.resolve(TextDirection.ltr);
      return Path()
        ..addRRect((radius + BorderRadius.circular(_grow)).toRRect(rect));
    }
    if (shape != null) return shape.getOuterPath(rect);
    final radius = math.min(LuminaRadius.sm + _grow, rect.shortestSide / 2);
    return Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
  }

  @override
  bool shouldRepaint(FocusRingPainter oldDelegate) =>
      oldDelegate.target != target ||
      oldDelegate.color != color ||
      oldDelegate.halo != halo;
}
