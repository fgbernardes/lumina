import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'recolor.dart';

/// Lê uma imagem ilustrada e pinta as partes escolhidas (ADR-062). Serve para
/// móveis e para peças de avatar: quem chama só diz a imagem e, para cada
/// máscara, a cor nova em ARGB.
///
/// Uma máscara é uma imagem a preto e branco com o mesmo enquadramento: branco é
/// a parte que muda. Pode ter outro tamanho, porque é ajustada ao da imagem.
/// Nenhuma sai com mais de [maxSide] pontos de lado, para não encher a memória
/// com o tamanho a que o Gemini as desenha.
Future<ui.Image> loadRecolored(
  AssetBundle bundle,
  String asset, {
  Map<String, int> parts = const {},
  int maxSide = 384,
}) async {
  final bytes = await bundle.load(asset);
  final buffer = await ui.ImmutableBuffer.fromUint8List(
    Uint8List.sublistView(bytes),
  );
  final info = await ui.ImageDescriptor.encoded(buffer);
  final longest = info.width > info.height ? info.width : info.height;
  final scale = longest > maxSide ? maxSide / longest : 1.0;
  final width = (info.width * scale).round().clamp(1, maxSide);
  final height = (info.height * scale).round().clamp(1, maxSide);
  info.dispose();
  buffer.dispose();

  final image = await _decode(bytes, width, height);
  if (parts.isEmpty) return image;
  final pixels = await _pixels(image);
  image.dispose();
  final layers = <RecolorLayer>[];
  for (final MapEntry(:key, :value) in parts.entries) {
    final mask = await _decode(await bundle.load(key), width, height);
    layers.add(RecolorLayer(mask: await _pixels(mask), to: value));
    mask.dispose();
  }
  // No Android as contas saem da linha do ecrã; na Web não há outra.
  final painted = await compute(_paint, (pixels, layers));
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    painted,
    width,
    height,
    ui.PixelFormat.rgba8888,
    done.complete,
  );
  return done.future;
}

Uint8List _paint((Uint8List, List<RecolorLayer>) job) {
  final out = recolorPixels(job.$1, job.$2);
  // O motor de desenho quer a cor já multiplicada pela transparência.
  for (var i = 0; i < out.length; i += 4) {
    final alpha = out[i + 3];
    if (alpha == 255) continue;
    for (var c = 0; c < 3; c++) {
      out[i + c] = (out[i + c] * alpha / 255).round();
    }
  }
  return out;
}

Future<ui.Image> _decode(ByteData bytes, int width, int height) async {
  final codec = await ui.instantiateImageCodec(
    Uint8List.sublistView(bytes),
    targetWidth: width,
    targetHeight: height,
  );
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

Future<Uint8List> _pixels(ui.Image image) async => Uint8List.sublistView(
  (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!,
);
