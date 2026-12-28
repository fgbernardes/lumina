import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../domain/models/avatar_recipe.dart';
import 'avatar_art.dart';
import 'avatar_painter.dart';

/// O avatar de uma receita: com as peças ilustradas onde já as há, e com o
/// desenho em código no resto. O fundo é de quem o mostra.
class LuminaLayeredAvatar extends StatefulWidget {
  const LuminaLayeredAvatar({
    super.key,
    required this.recipe,
    this.view = AvatarView.retrato,
    this.size = 96,
    this.semanticLabel,
  });

  final AvatarRecipe recipe;
  final AvatarView view;
  final double size;

  /// Nulo quando o nome já está escrito ao lado.
  final String? semanticLabel;

  @override
  State<LuminaLayeredAvatar> createState() => _LuminaLayeredAvatarState();
}

class _LuminaLayeredAvatarState extends State<LuminaLayeredAvatar> {
  AvatarArt get _art => AvatarArt.instance;

  /// O que está à vista. Ao mudar uma cor fica até a nova estar pronta, para o
  /// avatar não piscar.
  ui.Image? _image;
  bool _imagePortrait = true;

  /// Verdade se o que há para mostrar é o desenho em código.
  bool _code = false;
  Object? _asked;

  bool get _portrait => widget.view == AvatarView.retrato;

  @override
  void initState() {
    super.initState();
    _art.addListener(_onArt);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prepare();
  }

  @override
  void didUpdateWidget(LuminaLayeredAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _prepare();
  }

  @override
  void dispose() {
    _art.removeListener(_onArt);
    super.dispose();
  }

  void _onArt() {
    _asked = null;
    if (mounted) setState(_prepare);
  }

  void _prepare() {
    final recipe = widget.recipe;
    if (recipe is! PersonAvatarRecipe || !_art.canDraw(recipe)) {
      _asked = null;
      _code = true;
      return;
    }
    final pixels = widget.size * MediaQuery.devicePixelRatioOf(context);
    final view = _portrait ? avatarPortraitBox : avatarBodyBox;
    final small = pixels <= view.height * 0.42;
    final asked = (recipe, _portrait, small);
    if (_asked == asked) return;
    _asked = asked;
    unawaited(_show(asked));
  }

  Future<void> _show((PersonAvatarRecipe, bool, bool) asked) async {
    final (recipe, portrait, small) = asked;
    final image = await _art.draw(recipe, portrait: portrait, small: small);
    if (!mounted || _asked != asked) return;
    setState(() {
      _image = image;
      _imagePortrait = portrait;
      _code = image == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    final drawing = _code
        ? CustomPaint(
            painter: AvatarPainter(recipe: widget.recipe, portrait: _portrait),
          )
        : image == null
        ? null
        : RawImage(
            image: image,
            fit: _imagePortrait ? BoxFit.cover : BoxFit.contain,
            filterQuality: FilterQuality.medium,
          );
    final label = widget.semanticLabel;
    return Semantics(
      image: label != null,
      label: label,
      excludeSemantics: true,
      child: SizedBox.square(dimension: widget.size, child: drawing),
    );
  }
}
