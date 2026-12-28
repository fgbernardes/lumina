import 'avatar_catalog.dart';
import 'avatar_recipe.dart';

/// Aviso de leitura. A frase para a pessoa está no ARB, pelo código.
class AvatarWarning {
  const AvatarWarning(this.code, {this.detail});

  final String code;
  final String? detail;

  @override
  String toString() => detail == null ? code : '$code: $detail';
}

class AvatarJsonResult {
  const AvatarJsonResult(this.recipe, this.warnings);

  final AvatarRecipe recipe;
  final List<AvatarWarning> warnings;
}

/// Lê o JSON. Um id desconhecido não rebenta: usa a peça por defeito e avisa.
AvatarJsonResult decodeAvatarRecipe(Map<String, Object?> json) {
  final warnings = <AvatarWarning>[];
  final type = json['type'];
  if (type != AvatarKind.pessoa.wire && type != AvatarKind.animal.wire) {
    warnings.add(const AvatarWarning('type.unknown'));
  }
  if (json['schemaVersion'] != AvatarCatalog.schemaVersion) {
    warnings.add(const AvatarWarning('schema.version'));
  }
  if (type == AvatarKind.animal.wire) {
    return AvatarJsonResult(_decodeAnimal(json, warnings), warnings);
  }
  return AvatarJsonResult(_decodePerson(json, warnings), warnings);
}

/// Confirma as regras da receita. Se já estiver válida, devolve a mesma.
AvatarJsonResult normalizeAvatarRecipe(AvatarRecipe recipe) {
  final decoded = decodeAvatarRecipe(recipe.toJson());
  if (decoded.warnings.isEmpty && decoded.recipe == recipe) {
    return AvatarJsonResult(recipe, const []);
  }
  return decoded;
}

PersonAvatarRecipe _decodePerson(
  Map<String, Object?> json,
  List<AvatarWarning> warnings,
) {
  final layers = _map(json['layers']);
  final colors = _map(json['colors']);
  final age =
      AvatarAgeBand.tryParse(_string(json['ageBand'])) ?? AvatarAgeBand.adulto;
  if (_string(json['ageBand']) != age.wire) {
    warnings.add(const AvatarWarning('ageBand.unknown'));
  }

  final outfit = _optional(
    layers['outfit'],
    AvatarCatalog.outfits,
    'outfit',
    warnings,
  );
  var top = _optional(layers['top'], AvatarCatalog.tops, 'top', warnings);
  var bottom = _optional(
    layers['bottom'],
    AvatarCatalog.bottoms,
    'bottom',
    warnings,
  );
  var topColor = _color(
    colors['top'],
    AvatarCatalog.clothesColors,
    'colors.top',
    warnings,
  );
  var bottomColor = _color(
    colors['bottom'],
    AvatarCatalog.clothesColors,
    'colors.bottom',
    warnings,
  );
  var outfitColor = _color(
    colors['outfit'],
    AvatarCatalog.clothesColors,
    'colors.outfit',
    warnings,
  );

  if (outfit != null && (top != null || bottom != null)) {
    warnings.add(const AvatarWarning('clothes.conflict'));
    top = null;
    bottom = null;
    topColor = null;
    bottomColor = null;
  } else if (outfit == null && (top == null || bottom == null)) {
    warnings.add(const AvatarWarning('clothes.incomplete'));
    top ??= AvatarCatalog.defaultTopId;
    bottom ??= AvatarCatalog.defaultBottomId;
    topColor ??= AvatarCatalog.defaultClothesColor;
    bottomColor ??= AvatarCatalog.defaultClothesColor;
  }

  if (outfit != null) {
    outfitColor ??= AvatarCatalog.defaultClothesColor;
    topColor = null;
    bottomColor = null;
  } else {
    outfitColor = null;
    topColor ??= AvatarCatalog.defaultClothesColor;
    bottomColor ??= AvatarCatalog.defaultClothesColor;
  }

  final supports = _idList(
    json['supports'],
    AvatarCatalog.idsOf(AvatarCatalog.supports),
    'supports',
    warnings,
  );
  var pose = _required(
    layers['pose'],
    AvatarCatalog.poses,
    AvatarCatalog.poseStanding,
    'pose',
    warnings,
  );
  if (supports.contains(AvatarCatalog.wheelchairId) &&
      pose != AvatarCatalog.poseSeated) {
    warnings.add(const AvatarWarning('pose.wheelchair'));
    pose = AvatarCatalog.poseSeated;
  }

  final outerwear = _optional(
    layers['outerwear'],
    AvatarCatalog.outerwear,
    'outerwear',
    warnings,
  );
  final hair = _knownHair(layers['hair'], warnings);
  final beard = _optional(
    layers['beard'],
    AvatarCatalog.beards,
    'beard',
    warnings,
  );

  if (layers['animation'] != null) {
    warnings.add(const AvatarWarning('animation.ignored'));
  }

  final glasses = _optional(
    layers['glasses'],
    AvatarCatalog.glasses,
    'glasses',
    warnings,
  );
  final headwear = _optional(
    layers['headwear'],
    AvatarCatalog.headwear,
    'headwear',
    warnings,
  );
  final shoes = _optional(
    layers['shoes'],
    AvatarCatalog.shoes,
    'shoes',
    warnings,
  );
  final accessories = _idList(
    json['accessories'],
    AvatarCatalog.idsOf(AvatarCatalog.accessories),
    'accessories',
    warnings,
  );
  var hairColor = _color(
    colors['hair'],
    AvatarCatalog.hairColors,
    'colors.hair',
    warnings,
  );
  if (hair != null) {
    hairColor ??= AvatarCatalog.defaultHairColor;
  }

  return PersonAvatarRecipe(
    preferredView: _view(json['preferredView'], warnings),
    ageBand: age,
    layers: PersonLayers(
      body: _required(
        layers['body'],
        AvatarCatalog.bodies,
        AvatarCatalog.bodies.first.id,
        'body',
        warnings,
      ),
      face: _required(
        layers['face'],
        AvatarCatalog.faces,
        AvatarCatalog.faces.first.id,
        'face',
        warnings,
      ),
      skinMarks: _optional(
        layers['skinMarks'],
        AvatarCatalog.skinMarks,
        'skinMarks',
        warnings,
      ),
      eyes: _required(
        layers['eyes'],
        AvatarCatalog.eyes,
        AvatarCatalog.eyes.first.id,
        'eyes',
        warnings,
      ),
      eyebrows: _required(
        layers['eyebrows'],
        AvatarCatalog.eyebrows,
        AvatarCatalog.eyebrows.first.id,
        'eyebrows',
        warnings,
      ),
      hair: hair,
      beard: beard,
      glasses: glasses,
      headwear: headwear,
      top: top,
      bottom: bottom,
      outfit: outfit,
      outerwear: outerwear,
      shoes: shoes,
      expression: _required(
        layers['expression'],
        AvatarCatalog.expressions,
        AvatarCatalog.expressionPerson,
        'expression',
        warnings,
      ),
      pose: pose,
      animation: null,
    ),
    colors: PersonColors(
      skin:
          _color(
            colors['skin'],
            AvatarCatalog.skinColors,
            'colors.skin',
            warnings,
          ) ??
          AvatarCatalog.defaultSkin,
      hair: hairColor,
      beard: beard == null
          ? null
          : (_color(
                  colors['beard'],
                  AvatarCatalog.hairColors,
                  'colors.beard',
                  warnings,
                ) ??
                AvatarCatalog.defaultHairColor),
      eyes:
          _color(
            colors['eyes'],
            AvatarCatalog.irisColors,
            'colors.eyes',
            warnings,
          ) ??
          AvatarCatalog.defaultIris,
      top: topColor,
      bottom: bottomColor,
      outfit: outfitColor,
      outerwear: outerwear == null
          ? null
          : (_color(
                  colors['outerwear'],
                  AvatarCatalog.clothesColors,
                  'colors.outerwear',
                  warnings,
                ) ??
                AvatarCatalog.defaultClothesColor),
      shoes: _wearColor(
        colors['shoes'],
        shoes != null,
        'colors.shoes',
        warnings,
      ),
      glasses: _wearColor(
        colors['glasses'],
        glasses != null,
        'colors.glasses',
        warnings,
      ),
      headwear: _wearColor(
        colors['headwear'],
        headwear != null,
        'colors.headwear',
        warnings,
      ),
      accessoryColors: _accessoryColors(
        colors['accessories'],
        accessories,
        warnings,
      ),
    ),
    accessories: accessories,
    supports: supports,
  );
}

AnimalAvatarRecipe _decodeAnimal(
  Map<String, Object?> json,
  List<AvatarWarning> warnings,
) {
  final species = json['species'] == AvatarCatalog.cat
      ? AvatarCatalog.cat
      : AvatarCatalog.dog;
  if (json['species'] != species) {
    warnings.add(const AvatarWarning('species.unknown'));
  }
  final layers = _map(json['layers']);
  final shapes = AvatarCatalog.shapesFor(species);
  final shapeRaw = _string(layers['shape']);
  final shape = AvatarCatalog.hasId(shapes, shapeRaw)
      ? shapeRaw!
      : shapes.first.id;
  if (shapeRaw != shape) {
    warnings.add(AvatarWarning('shape.species', detail: shapes.first.id));
  }
  final base = AvatarCatalog.baseFor(species);
  if (_string(layers['base']) != base) {
    warnings.add(const AvatarWarning('base.species'));
  }

  var collar = _optional(
    layers['collar'],
    AvatarCatalog.collars,
    'collar',
    warnings,
  );
  var harness = _optional(
    layers['harness'],
    AvatarCatalog.harnesses,
    'harness',
    warnings,
  );
  var medal = _optional(
    layers['medal'],
    AvatarCatalog.medals,
    'medal',
    warnings,
  );
  if (medal != null && collar == null && harness == null) {
    warnings.add(const AvatarWarning('medal.needsHolder'));
    medal = null;
  }

  if (layers['animation'] != null) {
    warnings.add(const AvatarWarning('animation.ignored'));
  }

  final coat = _decodeCoat(_map(json['coat']), warnings);
  final colors = _map(json['colors']);

  return AnimalAvatarRecipe(
    preferredView: _view(json['preferredView'], warnings),
    species: species,
    layers: AnimalLayers(
      base: base,
      shape: shape,
      eyes: _required(
        layers['eyes'],
        AvatarCatalog.animalEyes,
        AvatarCatalog.animalEyes.first.id,
        'eyes',
        warnings,
      ),
      collar: collar,
      harness: harness,
      medal: medal,
      expression: _required(
        layers['expression'],
        AvatarCatalog.animalExpressions,
        AvatarCatalog.expressionAnimal,
        'expression',
        warnings,
      ),
      pose: _required(
        layers['pose'],
        AvatarCatalog.animalPoses,
        AvatarCatalog.poseAnimal,
        'pose',
        warnings,
      ),
      animation: null,
    ),
    coat: coat,
    colors: AnimalColors(
      eyes:
          _color(
            colors['eyes'],
            AvatarCatalog.irisColors,
            'colors.eyes',
            warnings,
          ) ??
          AvatarCatalog.defaultIris,
      collar: _wearColor(
        colors['collar'],
        collar != null,
        'colors.collar',
        warnings,
      ),
      harness: _wearColor(
        colors['harness'],
        harness != null,
        'colors.harness',
        warnings,
      ),
      medal: _wearColor(
        colors['medal'],
        medal != null,
        'colors.medal',
        warnings,
      ),
    ),
    accessories: _idList(
      json['accessories'],
      const [],
      'accessories',
      warnings,
    ),
  );
}

AvatarCoat _decodeCoat(
  Map<String, Object?> json,
  List<AvatarWarning> warnings,
) {
  final kind = _string(json['kind']);
  final rawColors = _stringList(json['colors']);
  if (kind == 'bicolor') {
    final second = rawColors.cast<String?>().firstWhere(
      (color) => AvatarCatalog.bicolorSeconds.contains(color),
      orElse: () => null,
    );
    final coat = AvatarCoat.bicolor(second ?? 'pelagem-preto');
    final maskOk = json['maskId'] == AvatarCatalog.maskBicolor;
    if (second == null ||
        rawColors.length != 2 ||
        rawColors.first != AvatarCatalog.coatWhite ||
        !maskOk) {
      warnings.add(const AvatarWarning('coat.bicolor'));
    }
    return coat;
  }
  if (kind == 'tricolor') {
    final picked = [
      for (final id in AvatarCatalog.bicolorSeconds)
        if (rawColors.contains(id)) id,
    ];
    final first = picked.isNotEmpty ? picked[0] : 'pelagem-preto';
    final second = picked.length > 1
        ? picked[1]
        : (first == 'pelagem-preto' ? 'pelagem-castanho' : 'pelagem-preto');
    final coat = AvatarCoat.tricolor(first, second);
    final same =
        rawColors.length == 3 &&
        rawColors.first == AvatarCatalog.coatWhite &&
        json['maskId'] == AvatarCatalog.maskTricolor &&
        picked.length == 2;
    if (!same) {
      warnings.add(const AvatarWarning('coat.tricolor'));
    }
    return coat;
  }
  final color = rawColors.cast<String?>().firstWhere(
    (item) => AvatarCatalog.unicolorColors.contains(item),
    orElse: () => null,
  );
  if (kind != 'unicolor' ||
      color == null ||
      rawColors.length != 1 ||
      json['maskId'] != null) {
    warnings.add(const AvatarWarning('coat.unicolor'));
  }
  return AvatarCoat.unicolor(color ?? AvatarCatalog.defaultCoatColor);
}

AvatarView _view(Object? raw, List<AvatarWarning> warnings) {
  final value = _string(raw);
  if (value == AvatarView.retrato.wire) return AvatarView.retrato;
  if (value == AvatarView.corpoInteiro.wire) return AvatarView.corpoInteiro;
  warnings.add(const AvatarWarning('view.unknown'));
  return AvatarView.retrato;
}

String _required(
  Object? raw,
  List<AvatarPiece> allowed,
  String fallback,
  String layer,
  List<AvatarWarning> warnings,
) {
  final value = _string(raw);
  if (AvatarCatalog.hasId(allowed, value)) return value!;
  warnings.add(AvatarWarning(layer));
  return fallback;
}

String? _optional(
  Object? raw,
  List<AvatarPiece> allowed,
  String layer,
  List<AvatarWarning> warnings,
) {
  if (raw == null) return null;
  final value = _string(raw);
  if (value == null) return null;
  if (AvatarCatalog.hasId(allowed, value)) return value;
  warnings.add(AvatarWarning(layer));
  return null;
}

String? _knownHair(Object? raw, List<AvatarWarning> warnings) {
  if (raw == null) return null;
  final value = _string(raw);
  if (value != null && AvatarCatalog.hasId(AvatarCatalog.hairs, value)) {
    return value;
  }
  warnings.add(const AvatarWarning('hair.unknown'));
  return AvatarCatalog.hairs.first.id;
}

String? _wearColor(
  Object? raw,
  bool present,
  String layer,
  List<AvatarWarning> warnings,
) {
  if (!present) return null;
  return _color(raw, AvatarCatalog.clothesColors, layer, warnings) ??
      AvatarCatalog.defaultClothesColor;
}

Map<String, String> _accessoryColors(
  Object? raw,
  List<String> accessories,
  List<AvatarWarning> warnings,
) {
  final incoming = <String, String>{};
  if (raw is Map) {
    for (final entry in raw.entries) {
      final id = entry.key.toString();
      final value = _string(entry.value);
      if (value != null && AvatarCatalog.clothesColors.contains(value)) {
        incoming[id] = value;
      } else if (accessories.contains(id)) {
        warnings.add(const AvatarWarning('colors.accessories'));
      }
    }
  } else if (raw != null) {
    warnings.add(const AvatarWarning('colors.accessories'));
  }
  return {
    for (final id in accessories)
      id: incoming[id] ?? AvatarCatalog.defaultClothesColor,
  };
}

String? _color(
  Object? raw,
  List<String> allowed,
  String layer,
  List<AvatarWarning> warnings,
) {
  if (raw == null) return null;
  final value = _string(raw);
  if (value != null && allowed.contains(value)) return value;
  warnings.add(AvatarWarning(layer));
  return null;
}

List<String> _idList(
  Object? raw,
  List<String> allowed,
  String layer,
  List<AvatarWarning> warnings,
) {
  final next = <String>[];
  for (final item in _stringList(raw)) {
    if (!allowed.contains(item)) {
      warnings.add(AvatarWarning(layer));
      continue;
    }
    if (next.contains(item)) continue;
    next.add(item);
  }
  return next;
}

Map<String, Object?> _map(Object? value) {
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return const {};
}

String? _string(Object? value) => value is String ? value : null;

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is String) item,
  ];
}
