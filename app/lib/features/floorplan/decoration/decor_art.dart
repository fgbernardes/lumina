import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/decor_parts.dart';
import '../../../domain/models/plant.dart';
import '../../../domain/models/zone_decoration.dart';
import '../../../shared/recolor/recolor_image.dart';
import 'decor_pebbles.dart';

/// As imagens ilustradas dos objetos, já com as cores escolhidas.
///
/// Encontra-as pelo nome, em `assets/decor/`: `sofa_2.png` e, para cada parte
/// que muda de cor, `sofa_2.mask.fabric.png`. Uma planta tem duas imagens,
/// `plant_fern.green.png` e `plant_fern.wilted.png`, cada uma com a máscara da
/// terra que se vê (`plant_fern.green.mask.soil.png`), onde assentam as pedras
/// brancas. Os nomes todos estão em
/// docs/IMAGENS_GEMINI.md.
///
/// Enquanto uma imagem não existir, ou não tiver a máscara de uma parte que foi
/// pintada, o objeto é o desenhado em código, que sabe mudar de cor.
class DecorArt extends ChangeNotifier {
  DecorArt();

  /// A que a app usa. Fica vazia até [load].
  static final instance = DecorArt();

  static const folder = 'assets/decor/';

  /// Combinações de imagem e cor que ficam em memória.
  static const _maxImages = 80;

  AssetBundle _bundle = rootBundle;
  Set<String> _files = const {};

  /// Por ordem de uso, a mais antiga primeiro. Nulo enquanto se prepara, ou se
  /// não se conseguiu ler.
  final _images = <String, ui.Image?>{};

  /// Número do pedido de [load] mais recente. Só esse pode publicar.
  int _loadRequest = 0;

  /// Geração publicada. Aumenta sempre que um [load] é publicado.
  int _generation = 0;

  /// Identificador da preparação mais recente de cada id.
  final _prepTokens = <String, Object>{};

  /// Vê que imagens vêm com a app.
  Future<void> load([AssetBundle? bundle]) async {
    final request = ++_loadRequest;
    final asked = bundle ?? rootBundle;
    final Set<String> files;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(asked);
      files = {
        for (final asset in manifest.listAssets())
          if (asset.startsWith(folder)) asset,
      };
    } catch (_) {
      // Só propaga o erro se for o pedido mais recente. Mantém o estado
      // anterior intacto.
      if (request == _loadRequest) rethrow;
      return;
    }
    // Só o pedido mais recente pode publicar o novo estado.
    if (request != _loadRequest) return;
    _bundle = asked;
    _files = files;
    // Limpa a memória sem eliminar as imagens já prontas (widgets podem
    // ainda estar a usá-las).
    _images.clear();
    _prepTokens.clear();
    _generation++;
    notifyListeners();
  }

  /// A imagem de [item] com as cores de [colors], ou nulo se tem de ser
  /// desenhado em código. Se ainda não está pronta, prepara-a e avisa.
  ui.Image? imageFor(
    DecorItem item, {
    Map<DecorPart, DecorColor> colors = const {},
    PlantState plant = PlantState.best,
    bool pebbles = false,
  }) {
    if (_files.isEmpty) return null;
    final name = item.isPlant
        ? '${item.key}.${plant.wilted ? 'wilted' : 'green'}'
        : item.key;
    final file = '$folder$name.png';
    final masks = {
      for (final MapEntry(:key, :value) in colors.entries)
        '$folder$name.mask.${key.name}.png': value.argb,
    };
    final soil = pebbles && item.isPlant ? '$folder$name.mask.soil.png' : null;
    if (!_files.containsAll([file, ...masks.keys, ?soil])) {
      return null;
    }
    final id = [
      file,
      for (final part in DecorPart.values)
        if (colors[part] case final color?) '${part.name}=${color.key}',
      if (soil != null) 'pebbles',
    ].join('|');
    if (_images.containsKey(id)) {
      // Volta para o fim da fila.
      return _images[id] = _images.remove(id);
    }
    // Nova preparação com token próprio.
    final token = Object();
    _prepTokens[id] = token;
    _images[id] = null;
    if (_images.length > _maxImages) {
      final oldest = _images.keys.first;
      _images.remove(oldest);
      _prepTokens.remove(oldest);
      // Não elimina a imagem se já estava pronta. Se estava a preparar,
      // o token antigo trata da eliminação quando chegar.
    }
    final generation = _generation;
    final bundle = _bundle;
    unawaited(_prepare(id, file, masks, soil, bundle, generation, token));
    return null;
  }

  Future<void> _prepare(
    String id,
    String file,
    Map<String, int> masks,
    String? soil,
    AssetBundle bundle,
    int generation,
    Object token,
  ) async {
    try {
      var image = await loadRecolored(bundle, file, parts: masks);
      if (soil != null) {
        image = await _withPebbles(image, soil, bundle);
      }
      // Só aceita o resultado se for a preparação e a geração atuais e se
      // o pedido ainda estiver em memória.
      if (_prepTokens[id] != token || generation != _generation) {
        image.dispose();
        return;
      }
      _images[id] = image;
      notifyListeners();
    } catch (_) {
      // Uma preparação antiga que falhe não altera a geração nova.
      // Se ainda for a atual, deixa nulo (desenho em código).
    }
  }

  /// A mesma imagem com pedras brancas, só onde a máscara mostra terra.
  Future<ui.Image> _withPebbles(
    ui.Image plant,
    String soil,
    AssetBundle bundle,
  ) async {
    ui.Image? mask;
    ui.PictureRecorder? recorder;
    ui.Picture? picture;
    try {
      mask = await loadRecolored(bundle, soil);
      final box = Offset.zero & Size(plant.width + 0.0, plant.height + 0.0);
      recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder)
        ..drawImage(plant, Offset.zero, ui.Paint())
        ..saveLayer(box, ui.Paint());
      paintPebbles(canvas, box, box.shortestSide / 17);
      canvas
        ..drawImageRect(
          mask,
          Offset.zero & Size(mask.width + 0.0, mask.height + 0.0),
          box,
          ui.Paint()
            ..blendMode = BlendMode.dstIn
            // O branco da máscara passa a opaco e o preto a transparente.
            ..colorFilter = const ColorFilter.matrix([
              ...[0, 0, 0, 0, 0],
              ...[0, 0, 0, 0, 0],
              ...[0, 0, 0, 0, 0],
              ...[1, 0, 0, 0, 0],
            ]),
        )
        ..restore();
      picture = recorder.endRecording();
      final done = await picture.toImage(plant.width, plant.height);
      return done;
    } finally {
      // Elimina sempre a planta, a máscara e a picture, mesmo se falhar.
      // Não elimina a imagem final que é devolvida.
      plant.dispose();
      mask?.dispose();
      if (picture == null && recorder != null) {
        picture = recorder.endRecording();
      }
      picture?.dispose();
    }
  }
}
