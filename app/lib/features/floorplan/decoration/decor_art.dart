import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/decor_parts.dart';
import '../../../domain/models/plant.dart';
import '../../../domain/models/zone_decoration.dart';
import '../../../shared/recolor/recolor_image.dart';

/// As imagens ilustradas dos objetos, já com as cores escolhidas.
///
/// Encontra-as pelo nome, em `assets/decor/`: `sofa_2.png` e, para cada parte
/// que muda de cor, `sofa_2.mask.fabric.png`. Uma planta tem duas imagens,
/// `plant_fern.green.png` e `plant_fern.wilted.png`. Os nomes todos estão em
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

  /// Vê que imagens vêm com a app.
  Future<void> load([AssetBundle? bundle]) async {
    _bundle = bundle ?? rootBundle;
    final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
    _files = {
      for (final asset in manifest.listAssets())
        if (asset.startsWith(folder)) asset,
    };
    _images.clear();
    notifyListeners();
  }

  /// A imagem de [item] com as cores de [colors], ou nulo se tem de ser
  /// desenhado em código. Se ainda não está pronta, prepara-a e avisa.
  ui.Image? imageFor(
    DecorItem item, {
    Map<DecorPart, DecorColor> colors = const {},
    PlantState plant = PlantState.best,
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
    if (!_files.contains(file) || !masks.keys.every(_files.contains)) {
      return null;
    }
    final id = [
      file,
      for (final part in DecorPart.values)
        if (colors[part] case final color?) '${part.name}=${color.key}',
    ].join('|');
    if (_images.containsKey(id)) {
      // Volta para o fim da fila.
      return _images[id] = _images.remove(id);
    }
    _images[id] = null;
    if (_images.length > _maxImages) _images.remove(_images.keys.first);
    unawaited(_prepare(id, file, masks));
    return null;
  }

  Future<void> _prepare(String id, String file, Map<String, int> masks) async {
    try {
      final image = await loadRecolored(_bundle, file, parts: masks);
      if (!_images.containsKey(id)) return;
      _images[id] = image;
      notifyListeners();
    } catch (_) {
      // Um ficheiro estragado fica nulo: vê-se o desenho em código.
    }
  }
}
