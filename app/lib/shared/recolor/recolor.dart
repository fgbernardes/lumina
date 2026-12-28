import 'dart:math' as math;
import 'dart:typed_data';

/// Mudança de cor por partes (ADR-062), para móveis e avatares.
///
/// Multiplicar a imagem por uma cor escurece tudo e suja as cores claras. Aqui
/// cada ponto separa-se em luz e cor (OKLab): a luz do desenho fica, medida em
/// relação à cor de origem da parte, e só a cor é que muda. Uma dobra mais
/// escura do que o tecido continua mais escura do que o tecido novo, na mesma
/// proporção, e um brilho continua a ser um brilho.
///
/// Este ficheiro não depende do Flutter: são contas sobre cores ARGB e pontos
/// RGBA.

/// Uma cor em OKLab: [l] é a luz, de 0 a 1; [a] e [b] são a cor.
class Lab {
  const Lab(this.l, this.a, this.b);

  factory Lab.fromArgb(int argb) =>
      _toLab(argb >> 16 & 0xff, argb >> 8 & 0xff, argb & 0xff);

  final double l;
  final double a;
  final double b;

  /// Quanto a cor se afasta do cinzento.
  double get chroma => math.sqrt(a * a + b * b);
}

/// Cor de cada canal sem a curva do ecrã.
final _linear = Float64List.fromList([
  for (var i = 0; i < 256; i++)
    i / 255 <= 0.04045
        ? i / 255 / 12.92
        : math.pow((i / 255 + 0.055) / 1.055, 2.4).toDouble(),
]);

Lab _toLab(int red, int green, int blue) {
  final r = _linear[red], g = _linear[green], b = _linear[blue];
  final l = _cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  final m = _cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  final s = _cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return Lab(
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  );
}

double _cbrt(double x) => math.pow(x, 1 / 3).toDouble();

int _channel(double linear) {
  final x = linear.clamp(0.0, 1.0);
  final curved = x <= 0.0031308
      ? x * 12.92
      : 1.055 * math.pow(x, 1 / 2.4) - 0.055;
  return (curved * 255).round();
}

/// 0xRRGGBB de uma cor em OKLab.
int _toRgb(double lightness, double a, double b) {
  final l = lightness + 0.3963377774 * a + 0.2158037573 * b;
  final m = lightness - 0.1055613458 * a - 0.0638541728 * b;
  final s = lightness - 0.0894841775 * a - 1.2914855480 * b;
  final l3 = l * l * l, m3 = m * m * m, s3 = s * s * s;
  return _channel(4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3) <<
          16 |
      _channel(-1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3) <<
          8 |
      _channel(-0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3);
}

/// Troca a cor [from] pela cor [to] e mantém a luz e a sombra do desenho.
class Recolor {
  Recolor(this.from, this.to) : _fromChroma = from.chroma;

  /// De uma cor lisa para outra, em ARGB.
  factory Recolor.argb({required int from, required int to}) =>
      Recolor(Lab.fromArgb(from), Lab.fromArgb(to));

  /// Cor de origem da parte, sem luz nem sombra.
  final Lab from;
  final Lab to;
  final double _fromChroma;

  /// A cor nova de um ponto. A transparência de [argb] mantém-se.
  int apply(int argb) =>
      argb & 0xff000000 |
      _rgb(argb >> 16 & 0xff, argb >> 8 & 0xff, argb & 0xff);

  int _rgb(int red, int green, int blue) {
    final p = _toLab(red, green, blue);
    final double light;
    final double depth;
    if (p.l <= from.l) {
      // Sombra: a mesma fração da luz da parte.
      final ratio = from.l == 0 ? 1.0 : p.l / from.l;
      light = to.l * ratio;
      depth = 1 - ratio;
    } else {
      // Brilho: o mesmo passo em direção ao branco. Numa cor nova mais clara
      // há menos espaço, e por isso encolhe; numa mais escura só o brilho mais
      // forte chega ao branco, para o tecido não parecer plástico.
      final step = p.l - from.l;
      depth = step / (1 - from.l);
      light = to.l >= from.l
          ? to.l + (1 - to.l) * depth
          : to.l + step + (from.l - to.l) * depth * depth * depth;
    }
    // Um brilho branco tem pouca cor e assim fica. Numa parte sem cor (loiça
    // branca) não há com que comparar: conta só a luz.
    final plain = 1 - depth * depth * depth;
    final own = _fromChroma == 0
        ? plain
        : (p.chroma / _fromChroma).clamp(0.0, 1.15);
    final trust = ((_fromChroma - 0.02) / 0.03).clamp(0.0, 1.0);
    final strength = plain + (own - plain) * trust;
    return _toRgb(light, to.a * strength, to.b * strength);
  }
}

/// Uma parte de uma imagem e a cor que vai ter.
class RecolorLayer {
  const RecolorLayer({required this.mask, required this.to, this.from});

  /// Pontos RGBA do mesmo tamanho da imagem: branco é a parte, preto não é, e
  /// os cinzentos são a orla. Nulo é a imagem toda.
  final Uint8List? mask;

  /// Cor nova, em ARGB.
  final int to;

  /// Cor de origem, em ARGB, quando já se sabe. Serve para duas imagens da mesma
  /// parte (a cabeça e as pálpebras) saírem no mesmo tom.
  final int? from;
}

/// Quanto um ponto pertence à parte, de 0 a 1. Corta o ruído de uma máscara
/// que passou por JPEG.
double _weight(Uint8List? mask, int i) {
  if (mask == null) return 1;
  final light =
      (0.299 * mask[i] + 0.587 * mask[i + 1] + 0.114 * mask[i + 2]) *
      mask[i + 3] /
      (255 * 255);
  return ((light - 0.08) / 0.84).clamp(0.0, 1.0);
}

/// Cor de origem da parte: a do tom mais comum, o do meio, para os contornos e
/// as sombras não a escurecerem. Nulo se a máscara estiver vazia.
Lab? partColor(Uint8List rgba, Uint8List? mask) {
  const tones = 64;
  final count = Int32List(tones);
  final sumL = Float64List(tones);
  final sumA = Float64List(tones);
  final sumB = Float64List(tones);
  var total = 0;
  for (var i = 0; i < rgba.length; i += 4) {
    // Só o miolo da parte: a orla mistura-se com o que está ao lado.
    if (rgba[i + 3] < 230 || _weight(mask, i) < 0.9) continue;
    final p = _toLab(rgba[i], rgba[i + 1], rgba[i + 2]);
    final tone = (p.l * tones).floor().clamp(0, tones - 1);
    total++;
    count[tone]++;
    sumL[tone] += p.l;
    sumA[tone] += p.a;
    sumB[tone] += p.b;
  }
  if (total == 0) return null;
  var middle = 0;
  for (var seen = count[0]; seen * 2 < total; seen += count[middle]) {
    middle++;
  }
  // Os tons ao lado também contam, para não depender de onde calha a divisão.
  var near = 0, l = 0.0, a = 0.0, b = 0.0;
  for (
    var tone = math.max(0, middle - 2);
    tone <= math.min(tones - 1, middle + 2);
    tone++
  ) {
    near += count[tone];
    l += sumL[tone];
    a += sumA[tone];
    b += sumB[tone];
  }
  return Lab(l / near, a / near, b / near);
}

/// Pinta as partes de [layers] numa imagem de pontos RGBA (sem a cor
/// multiplicada pela transparência). O que fica fora das máscaras não muda nem
/// um ponto. Devolve uma cópia.
Uint8List recolorPixels(Uint8List rgba, List<RecolorLayer> layers) {
  final out = Uint8List.fromList(rgba);
  for (final layer in layers) {
    if (layer.mask case final mask? when mask.length != rgba.length) {
      throw ArgumentError.value(mask.length, 'mask');
    }
    final from = switch (layer.from) {
      final known? => Lab.fromArgb(known),
      null => partColor(rgba, layer.mask),
    };
    if (from == null) continue;
    final recolor = Recolor(from, Lab.fromArgb(layer.to));
    // As imagens têm muitos pontos iguais seguidos.
    var last = -1, lastRgb = 0;
    for (var i = 0; i < rgba.length; i += 4) {
      if (rgba[i + 3] == 0) continue;
      final weight = _weight(layer.mask, i);
      if (weight == 0) continue;
      final key = rgba[i] << 16 | rgba[i + 1] << 8 | rgba[i + 2];
      if (key != last) {
        last = key;
        lastRgb = recolor._rgb(rgba[i], rgba[i + 1], rgba[i + 2]);
      }
      for (var c = 0; c < 3; c++) {
        final target = lastRgb >> (16 - 8 * c) & 0xff;
        out[i + c] = (out[i + c] + (target - out[i + c]) * weight).round();
      }
    }
  }
  return out;
}
