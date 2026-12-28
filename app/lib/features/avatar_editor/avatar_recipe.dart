import 'package:flutter/foundation.dart';

import 'avatar_catalog.dart';
import 'avatar_validation.dart';

const _keep = Object();

/// Tipo de avatar. O valor JSON é [wire].
enum AvatarKind {
  pessoa('pessoa'),
  animal('animal');

  const AvatarKind(this.wire);
  final String wire;

  static AvatarKind fromWire(String? value) =>
      value == AvatarKind.animal.wire ? AvatarKind.animal : AvatarKind.pessoa;
}

/// Vista preferida. Mudar a vista não muda a aparência.
enum AvatarView {
  retrato('retrato'),
  corpoInteiro('corpo-inteiro');

  const AvatarView(this.wire);
  final String wire;

  static AvatarView fromWire(String? value) =>
      value == AvatarView.corpoInteiro.wire
      ? AvatarView.corpoInteiro
      : AvatarView.retrato;
}

/// Faixa visual, sem idade real nem data de nascimento.
enum AvatarAgeBand {
  crianca('crianca'),
  jovem('jovem'),
  adulto('adulto'),
  pessoaMaisVelha('pessoa-mais-velha');

  const AvatarAgeBand(this.wire);
  final String wire;

  static AvatarAgeBand? tryParse(String? value) {
    for (final band in AvatarAgeBand.values) {
      if (band.wire == value) return band;
    }
    return null;
  }
}

/// Receita imutável. A igualdade é por valor.
sealed class AvatarRecipe {
  const AvatarRecipe({
    required this.schemaVersion,
    required this.catalogVersion,
    required this.type,
    required this.preferredView,
  });

  final String schemaVersion;
  final String catalogVersion;
  final AvatarKind type;
  final AvatarView preferredView;

  Map<String, Object?> toJson();

  AvatarRecipe withView(AvatarView view);

  /// Lê o JSON e corrige peças desconhecidas. Os avisos ficam em
  /// [decodeAvatarRecipe].
  factory AvatarRecipe.fromJson(Map<String, Object?> json) =>
      decodeAvatarRecipe(json).recipe;
}

class PersonLayers {
  const PersonLayers({
    required this.body,
    required this.face,
    required this.skinMarks,
    required this.eyes,
    required this.eyebrows,
    required this.hair,
    required this.beard,
    required this.glasses,
    required this.headwear,
    required this.top,
    required this.bottom,
    required this.outfit,
    required this.outerwear,
    required this.shoes,
    required this.expression,
    required this.pose,
    required this.animation,
  });

  final String body;
  final String face;
  final String? skinMarks;
  final String eyes;
  final String eyebrows;
  final String? hair;
  final String? beard;
  final String? glasses;
  final String? headwear;
  final String? top;
  final String? bottom;
  final String? outfit;
  final String? outerwear;
  final String? shoes;
  final String expression;
  final String pose;
  final String? animation;

  PersonLayers copyWith({
    String? body,
    String? face,
    Object? skinMarks = _keep,
    String? eyes,
    String? eyebrows,
    Object? hair = _keep,
    Object? beard = _keep,
    Object? glasses = _keep,
    Object? headwear = _keep,
    Object? top = _keep,
    Object? bottom = _keep,
    Object? outfit = _keep,
    Object? outerwear = _keep,
    Object? shoes = _keep,
    String? expression,
    String? pose,
    Object? animation = _keep,
  }) {
    return PersonLayers(
      body: body ?? this.body,
      face: face ?? this.face,
      skinMarks: identical(skinMarks, _keep)
          ? this.skinMarks
          : skinMarks as String?,
      eyes: eyes ?? this.eyes,
      eyebrows: eyebrows ?? this.eyebrows,
      hair: identical(hair, _keep) ? this.hair : hair as String?,
      beard: identical(beard, _keep) ? this.beard : beard as String?,
      glasses: identical(glasses, _keep) ? this.glasses : glasses as String?,
      headwear: identical(headwear, _keep)
          ? this.headwear
          : headwear as String?,
      top: identical(top, _keep) ? this.top : top as String?,
      bottom: identical(bottom, _keep) ? this.bottom : bottom as String?,
      outfit: identical(outfit, _keep) ? this.outfit : outfit as String?,
      outerwear: identical(outerwear, _keep)
          ? this.outerwear
          : outerwear as String?,
      shoes: identical(shoes, _keep) ? this.shoes : shoes as String?,
      expression: expression ?? this.expression,
      pose: pose ?? this.pose,
      animation: identical(animation, _keep)
          ? this.animation
          : animation as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'body': body,
    'face': face,
    'skinMarks': skinMarks,
    'eyes': eyes,
    'eyebrows': eyebrows,
    'hair': hair,
    'beard': beard,
    'glasses': glasses,
    'headwear': headwear,
    'top': top,
    'bottom': bottom,
    'outfit': outfit,
    'outerwear': outerwear,
    'shoes': shoes,
    'expression': expression,
    'pose': pose,
    'animation': animation,
  };

  @override
  bool operator ==(Object other) =>
      other is PersonLayers &&
      body == other.body &&
      face == other.face &&
      skinMarks == other.skinMarks &&
      eyes == other.eyes &&
      eyebrows == other.eyebrows &&
      hair == other.hair &&
      beard == other.beard &&
      glasses == other.glasses &&
      headwear == other.headwear &&
      top == other.top &&
      bottom == other.bottom &&
      outfit == other.outfit &&
      outerwear == other.outerwear &&
      shoes == other.shoes &&
      expression == other.expression &&
      pose == other.pose &&
      animation == other.animation;

  @override
  int get hashCode => Object.hash(
    body,
    face,
    skinMarks,
    eyes,
    eyebrows,
    hair,
    beard,
    glasses,
    headwear,
    top,
    bottom,
    outfit,
    outerwear,
    shoes,
    expression,
    pose,
    animation,
  );
}

class PersonColors {
  const PersonColors({
    required this.skin,
    required this.hair,
    required this.beard,
    required this.eyes,
    required this.top,
    required this.bottom,
    required this.outfit,
    required this.outerwear,
    this.shoes,
    this.glasses,
    this.headwear,
    this.accessoryColors = const {},
  });

  final String skin;
  final String? hair;
  final String? beard;
  final String eyes;
  final String? top;
  final String? bottom;
  final String? outfit;
  final String? outerwear;
  final String? shoes;
  final String? glasses;
  final String? headwear;
  final Map<String, String> accessoryColors;

  PersonColors copyWith({
    String? skin,
    Object? hair = _keep,
    Object? beard = _keep,
    String? eyes,
    Object? top = _keep,
    Object? bottom = _keep,
    Object? outfit = _keep,
    Object? outerwear = _keep,
    Object? shoes = _keep,
    Object? glasses = _keep,
    Object? headwear = _keep,
    Map<String, String>? accessoryColors,
  }) {
    return PersonColors(
      skin: skin ?? this.skin,
      hair: identical(hair, _keep) ? this.hair : hair as String?,
      beard: identical(beard, _keep) ? this.beard : beard as String?,
      eyes: eyes ?? this.eyes,
      top: identical(top, _keep) ? this.top : top as String?,
      bottom: identical(bottom, _keep) ? this.bottom : bottom as String?,
      outfit: identical(outfit, _keep) ? this.outfit : outfit as String?,
      outerwear: identical(outerwear, _keep)
          ? this.outerwear
          : outerwear as String?,
      shoes: identical(shoes, _keep) ? this.shoes : shoes as String?,
      glasses: identical(glasses, _keep) ? this.glasses : glasses as String?,
      headwear: identical(headwear, _keep)
          ? this.headwear
          : headwear as String?,
      accessoryColors: accessoryColors ?? this.accessoryColors,
    );
  }

  Map<String, Object?> toJson() => {
    'skin': skin,
    'hair': hair,
    'beard': beard,
    'eyes': eyes,
    'top': top,
    'bottom': bottom,
    'outfit': outfit,
    'outerwear': outerwear,
    'shoes': shoes,
    'glasses': glasses,
    'headwear': headwear,
    'accessories': accessoryColors,
  };

  @override
  bool operator ==(Object other) =>
      other is PersonColors &&
      skin == other.skin &&
      hair == other.hair &&
      beard == other.beard &&
      eyes == other.eyes &&
      top == other.top &&
      bottom == other.bottom &&
      outfit == other.outfit &&
      outerwear == other.outerwear &&
      shoes == other.shoes &&
      glasses == other.glasses &&
      headwear == other.headwear &&
      mapEquals(accessoryColors, other.accessoryColors);

  @override
  int get hashCode => Object.hash(
    skin,
    hair,
    beard,
    eyes,
    top,
    bottom,
    outfit,
    outerwear,
    shoes,
    glasses,
    headwear,
    Object.hashAll(
      accessoryColors.keys.map((id) => Object.hash(id, accessoryColors[id])),
    ),
  );
}

class PersonAvatarRecipe extends AvatarRecipe {
  PersonAvatarRecipe({
    super.schemaVersion = AvatarCatalog.schemaVersion,
    super.catalogVersion = AvatarCatalog.catalogVersion,
    super.preferredView = AvatarView.retrato,
    required this.ageBand,
    required this.layers,
    required this.colors,
    List<String> accessories = const [],
    List<String> supports = const [],
  }) : accessories = List.unmodifiable(accessories),
       supports = List.unmodifiable(supports),
       super(type: AvatarKind.pessoa);

  final AvatarAgeBand ageBand;
  final PersonLayers layers;
  final PersonColors colors;
  final List<String> accessories;
  final List<String> supports;

  PersonAvatarRecipe copyWith({
    String? schemaVersion,
    String? catalogVersion,
    AvatarView? preferredView,
    AvatarAgeBand? ageBand,
    PersonLayers? layers,
    PersonColors? colors,
    List<String>? accessories,
    List<String>? supports,
  }) {
    return PersonAvatarRecipe(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      catalogVersion: catalogVersion ?? this.catalogVersion,
      preferredView: preferredView ?? this.preferredView,
      ageBand: ageBand ?? this.ageBand,
      layers: layers ?? this.layers,
      colors: colors ?? this.colors,
      accessories: accessories ?? this.accessories,
      supports: supports ?? this.supports,
    );
  }

  @override
  PersonAvatarRecipe withView(AvatarView view) => copyWith(preferredView: view);

  PersonAvatarRecipe withAgeBand(AvatarAgeBand band) => copyWith(ageBand: band);

  PersonAvatarRecipe withBody(String id) => _keepPiece(AvatarCatalog.bodies, id)
      ? copyWith(layers: layers.copyWith(body: id))
      : this;

  PersonAvatarRecipe withFace(String id) => _keepPiece(AvatarCatalog.faces, id)
      ? copyWith(layers: layers.copyWith(face: id))
      : this;

  PersonAvatarRecipe withEyes(String id) => _keepPiece(AvatarCatalog.eyes, id)
      ? copyWith(layers: layers.copyWith(eyes: id))
      : this;

  PersonAvatarRecipe withEyebrows(String id) =>
      _keepPiece(AvatarCatalog.eyebrows, id)
      ? copyWith(layers: layers.copyWith(eyebrows: id))
      : this;

  PersonAvatarRecipe withSkin(String id) =>
      AvatarCatalog.skinColors.contains(id)
      ? copyWith(colors: colors.copyWith(skin: id))
      : this;

  PersonAvatarRecipe withIris(String id) =>
      AvatarCatalog.irisColors.contains(id)
      ? copyWith(colors: colors.copyWith(eyes: id))
      : this;

  PersonAvatarRecipe withSkinMarks(String? id) {
    if (id != null && !AvatarCatalog.hasId(AvatarCatalog.skinMarks, id)) {
      return this;
    }
    return copyWith(layers: layers.copyWith(skinMarks: id));
  }

  /// Troca o penteado e mantém a cor, a pele, a roupa e o resto.
  PersonAvatarRecipe withHair(String? id) {
    if (id != null && !AvatarCatalog.hasId(AvatarCatalog.hairs, id)) {
      return this;
    }
    final color = id == null
        ? colors.hair
        : (colors.hair ?? AvatarCatalog.defaultHairColor);
    return copyWith(
      layers: layers.copyWith(hair: id),
      colors: colors.copyWith(hair: color),
    );
  }

  PersonAvatarRecipe withHairColor(String id) {
    if (!AvatarCatalog.hairColors.contains(id)) return this;
    return copyWith(colors: colors.copyWith(hair: id));
  }

  PersonAvatarRecipe withBeard(String? id) {
    if (id != null && !AvatarCatalog.hasId(AvatarCatalog.beards, id)) {
      return this;
    }
    final color = id == null
        ? null
        : (colors.beard ?? colors.hair ?? AvatarCatalog.defaultHairColor);
    return copyWith(
      layers: layers.copyWith(beard: id),
      colors: colors.copyWith(beard: color),
    );
  }

  PersonAvatarRecipe withBeardColor(String id) {
    if (layers.beard == null || !AvatarCatalog.hairColors.contains(id)) {
      return this;
    }
    return copyWith(colors: colors.copyWith(beard: id));
  }

  PersonAvatarRecipe withGlasses(String? id) {
    if (id != null && !AvatarCatalog.hasId(AvatarCatalog.glasses, id)) {
      return this;
    }
    return copyWith(
      layers: layers.copyWith(glasses: id),
      colors: colors.copyWith(
        glasses: id == null
            ? null
            : (colors.glasses ?? AvatarCatalog.defaultClothesColor),
      ),
    );
  }

  PersonAvatarRecipe withHeadwear(String? id) {
    if (id != null && !AvatarCatalog.hasId(AvatarCatalog.headwear, id)) {
      return this;
    }
    return copyWith(
      layers: layers.copyWith(headwear: id),
      colors: colors.copyWith(
        headwear: id == null
            ? null
            : (colors.headwear ?? AvatarCatalog.defaultClothesColor),
      ),
    );
  }

  /// Parte de cima. Se havia conjunto, passa a cima e baixo.
  PersonAvatarRecipe withTop(String id) {
    if (!AvatarCatalog.hasId(AvatarCatalog.tops, id)) return this;
    final bottom = layers.bottom ?? AvatarCatalog.defaultBottomId;
    return copyWith(
      layers: layers.copyWith(top: id, bottom: bottom, outfit: null),
      colors: colors.copyWith(
        top: colors.top ?? AvatarCatalog.defaultClothesColor,
        bottom: colors.bottom ?? AvatarCatalog.defaultClothesColor,
        outfit: null,
      ),
    );
  }

  PersonAvatarRecipe withBottom(String id) {
    if (!AvatarCatalog.hasId(AvatarCatalog.bottoms, id)) return this;
    final top = layers.top ?? AvatarCatalog.defaultTopId;
    return copyWith(
      layers: layers.copyWith(top: top, bottom: id, outfit: null),
      colors: colors.copyWith(
        top: colors.top ?? AvatarCatalog.defaultClothesColor,
        bottom: colors.bottom ?? AvatarCatalog.defaultClothesColor,
        outfit: null,
      ),
    );
  }

  /// Conjunto no lugar da parte de cima e da parte de baixo.
  PersonAvatarRecipe withOutfit(String id) {
    if (!AvatarCatalog.hasId(AvatarCatalog.outfits, id)) return this;
    return copyWith(
      layers: layers.copyWith(outfit: id, top: null, bottom: null),
      colors: colors.copyWith(
        outfit:
            colors.outfit ?? colors.top ?? AvatarCatalog.defaultClothesColor,
        top: null,
        bottom: null,
      ),
    );
  }

  PersonAvatarRecipe withOuterwear(String? id) {
    if (id != null && !AvatarCatalog.hasId(AvatarCatalog.outerwear, id)) {
      return this;
    }
    return copyWith(
      layers: layers.copyWith(outerwear: id),
      colors: colors.copyWith(
        outerwear: id == null
            ? null
            : (colors.outerwear ?? AvatarCatalog.defaultClothesColor),
      ),
    );
  }

  PersonAvatarRecipe withClothesColor(String slot, String colorId) {
    if (!AvatarCatalog.clothesColors.contains(colorId)) return this;
    switch (slot) {
      case 'top':
        if (layers.top == null) return this;
        return copyWith(colors: colors.copyWith(top: colorId));
      case 'bottom':
        if (layers.bottom == null) return this;
        return copyWith(colors: colors.copyWith(bottom: colorId));
      case 'outfit':
        if (layers.outfit == null) return this;
        return copyWith(colors: colors.copyWith(outfit: colorId));
      case 'outerwear':
        if (layers.outerwear == null) return this;
        return copyWith(colors: colors.copyWith(outerwear: colorId));
      case 'shoes':
        if (layers.shoes == null) return this;
        return copyWith(colors: colors.copyWith(shoes: colorId));
      case 'glasses':
        if (layers.glasses == null) return this;
        return copyWith(colors: colors.copyWith(glasses: colorId));
      case 'headwear':
        if (layers.headwear == null) return this;
        return copyWith(colors: colors.copyWith(headwear: colorId));
      default:
        if (!accessories.contains(slot)) return this;
        if (!AvatarCatalog.hasId(AvatarCatalog.accessories, slot)) return this;
        return copyWith(
          colors: colors.copyWith(
            accessoryColors: {...colors.accessoryColors, slot: colorId},
          ),
        );
    }
  }

  PersonAvatarRecipe withShoes(String? id) {
    if (id != null && !AvatarCatalog.hasId(AvatarCatalog.shoes, id)) {
      return this;
    }
    return copyWith(
      layers: layers.copyWith(shoes: id),
      colors: colors.copyWith(
        shoes: id == null
            ? null
            : (colors.shoes ?? AvatarCatalog.defaultClothesColor),
      ),
    );
  }

  PersonAvatarRecipe withAccessory(String id, {required bool selected}) {
    if (!AvatarCatalog.hasId(AvatarCatalog.accessories, id)) return this;
    final next = [...accessories];
    final colorsForPieces = Map<String, String>.of(colors.accessoryColors);
    if (selected) {
      if (!next.contains(id)) next.add(id);
      colorsForPieces.putIfAbsent(id, () => AvatarCatalog.defaultClothesColor);
    } else {
      next.remove(id);
      colorsForPieces.remove(id);
    }
    return copyWith(
      accessories: next,
      colors: colors.copyWith(accessoryColors: colorsForPieces),
    );
  }

  PersonAvatarRecipe withoutAccessories() => copyWith(
    accessories: const [],
    colors: colors.copyWith(accessoryColors: const {}),
  );

  /// Liga ou desliga um apoio. A cadeira de rodas obriga a pose sentada.
  PersonAvatarRecipe withSupport(String id, {required bool selected}) {
    if (!AvatarCatalog.hasId(AvatarCatalog.supports, id)) return this;
    final next = [...supports];
    if (selected) {
      if (!next.contains(id)) next.add(id);
    } else {
      next.remove(id);
    }
    final pose = next.contains(AvatarCatalog.wheelchairId)
        ? AvatarCatalog.poseSeated
        : layers.pose;
    return copyWith(
      supports: next,
      layers: layers.copyWith(pose: pose),
    );
  }

  PersonAvatarRecipe withoutSupports() => copyWith(
    supports: const [],
    layers: layers.copyWith(pose: layers.pose),
  );

  /// Em pé não entra enquanto a cadeira estiver posta.
  PersonAvatarRecipe withPose(String id) {
    if (!AvatarCatalog.hasId(AvatarCatalog.poses, id)) return this;
    if (id == AvatarCatalog.poseStanding &&
        supports.contains(AvatarCatalog.wheelchairId)) {
      return this;
    }
    return copyWith(layers: layers.copyWith(pose: id));
  }

  bool _keepPiece(List<AvatarPiece> pieces, String id) =>
      AvatarCatalog.hasId(pieces, id);

  @override
  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'catalogVersion': catalogVersion,
    'type': type.wire,
    'ageBand': ageBand.wire,
    'preferredView': preferredView.wire,
    'layers': layers.toJson(),
    'colors': colors.toJson(),
    'accessories': accessories,
    'supports': supports,
  };

  @override
  bool operator ==(Object other) =>
      other is PersonAvatarRecipe &&
      schemaVersion == other.schemaVersion &&
      catalogVersion == other.catalogVersion &&
      preferredView == other.preferredView &&
      ageBand == other.ageBand &&
      layers == other.layers &&
      colors == other.colors &&
      listEquals(accessories, other.accessories) &&
      listEquals(supports, other.supports);

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    catalogVersion,
    preferredView,
    ageBand,
    layers,
    colors,
    Object.hashAll(accessories),
    Object.hashAll(supports),
  );
}

class AvatarCoat {
  AvatarCoat({
    required this.kind,
    required List<String> colors,
    required this.maskId,
  }) : colors = List.unmodifiable(colors);

  final String kind;
  final List<String> colors;
  final String? maskId;

  factory AvatarCoat.unicolor(String color) =>
      AvatarCoat(kind: 'unicolor', colors: [color], maskId: null);

  factory AvatarCoat.bicolor(String second) => AvatarCoat(
    kind: 'bicolor',
    colors: [AvatarCatalog.coatWhite, second],
    maskId: AvatarCatalog.maskBicolor,
  );

  factory AvatarCoat.tricolor(String first, String second) => AvatarCoat(
    kind: 'tricolor',
    colors: [
      AvatarCatalog.coatWhite,
      for (final id in AvatarCatalog.bicolorSeconds)
        if (id == first || id == second) id,
    ],
    maskId: AvatarCatalog.maskTricolor,
  );

  Map<String, Object?> toJson() => {
    'kind': kind,
    'colors': colors,
    'maskId': maskId,
  };

  @override
  bool operator ==(Object other) =>
      other is AvatarCoat &&
      kind == other.kind &&
      maskId == other.maskId &&
      listEquals(colors, other.colors);

  @override
  int get hashCode => Object.hash(kind, maskId, Object.hashAll(colors));
}

class AnimalLayers {
  const AnimalLayers({
    required this.base,
    required this.shape,
    required this.eyes,
    required this.collar,
    required this.harness,
    required this.medal,
    required this.expression,
    required this.pose,
    required this.animation,
  });

  final String base;
  final String shape;
  final String eyes;
  final String? collar;
  final String? harness;
  final String? medal;
  final String expression;
  final String pose;
  final String? animation;

  AnimalLayers copyWith({
    String? base,
    String? shape,
    String? eyes,
    Object? collar = _keep,
    Object? harness = _keep,
    Object? medal = _keep,
    String? expression,
    String? pose,
    Object? animation = _keep,
  }) {
    return AnimalLayers(
      base: base ?? this.base,
      shape: shape ?? this.shape,
      eyes: eyes ?? this.eyes,
      collar: identical(collar, _keep) ? this.collar : collar as String?,
      harness: identical(harness, _keep) ? this.harness : harness as String?,
      medal: identical(medal, _keep) ? this.medal : medal as String?,
      expression: expression ?? this.expression,
      pose: pose ?? this.pose,
      animation: identical(animation, _keep)
          ? this.animation
          : animation as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'base': base,
    'shape': shape,
    'eyes': eyes,
    'collar': collar,
    'harness': harness,
    'medal': medal,
    'expression': expression,
    'pose': pose,
    'animation': animation,
  };

  @override
  bool operator ==(Object other) =>
      other is AnimalLayers &&
      base == other.base &&
      shape == other.shape &&
      eyes == other.eyes &&
      collar == other.collar &&
      harness == other.harness &&
      medal == other.medal &&
      expression == other.expression &&
      pose == other.pose &&
      animation == other.animation;

  @override
  int get hashCode => Object.hash(
    base,
    shape,
    eyes,
    collar,
    harness,
    medal,
    expression,
    pose,
    animation,
  );
}

class AnimalColors {
  const AnimalColors({
    required this.eyes,
    this.collar,
    this.harness,
    this.medal,
  });

  final String eyes;
  final String? collar;
  final String? harness;
  final String? medal;

  AnimalColors copyWith({
    String? eyes,
    Object? collar = _keep,
    Object? harness = _keep,
    Object? medal = _keep,
  }) {
    return AnimalColors(
      eyes: eyes ?? this.eyes,
      collar: identical(collar, _keep) ? this.collar : collar as String?,
      harness: identical(harness, _keep) ? this.harness : harness as String?,
      medal: identical(medal, _keep) ? this.medal : medal as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'eyes': eyes,
    'collar': collar,
    'harness': harness,
    'medal': medal,
  };

  @override
  bool operator ==(Object other) =>
      other is AnimalColors &&
      eyes == other.eyes &&
      collar == other.collar &&
      harness == other.harness &&
      medal == other.medal;

  @override
  int get hashCode => Object.hash(eyes, collar, harness, medal);
}

class AnimalAvatarRecipe extends AvatarRecipe {
  AnimalAvatarRecipe({
    super.schemaVersion = AvatarCatalog.schemaVersion,
    super.catalogVersion = AvatarCatalog.catalogVersion,
    super.preferredView = AvatarView.retrato,
    required this.species,
    required this.layers,
    required this.coat,
    required this.colors,
    List<String> accessories = const [],
  }) : accessories = List.unmodifiable(accessories),
       super(type: AvatarKind.animal);

  final String species;
  final AnimalLayers layers;
  final AvatarCoat coat;
  final AnimalColors colors;
  final List<String> accessories;

  AnimalAvatarRecipe copyWith({
    String? schemaVersion,
    String? catalogVersion,
    AvatarView? preferredView,
    String? species,
    AnimalLayers? layers,
    AvatarCoat? coat,
    AnimalColors? colors,
    List<String>? accessories,
  }) {
    return AnimalAvatarRecipe(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      catalogVersion: catalogVersion ?? this.catalogVersion,
      preferredView: preferredView ?? this.preferredView,
      species: species ?? this.species,
      layers: layers ?? this.layers,
      coat: coat ?? this.coat,
      colors: colors ?? this.colors,
      accessories: accessories ?? this.accessories,
    );
  }

  @override
  AnimalAvatarRecipe withView(AvatarView view) => copyWith(preferredView: view);

  /// Troca a espécie, a base e a forma. Mantém pelagem, olhos e coleira.
  AnimalAvatarRecipe withSpecies(String nextSpecies) {
    final species = nextSpecies == AvatarCatalog.cat
        ? AvatarCatalog.cat
        : AvatarCatalog.dog;
    if (species == this.species) return this;
    return copyWith(
      species: species,
      layers: layers.copyWith(
        base: AvatarCatalog.baseFor(species),
        shape: AvatarCatalog.shapesFor(species).first.id,
      ),
    );
  }

  AnimalAvatarRecipe withShape(String id) {
    if (!AvatarCatalog.hasId(AvatarCatalog.shapesFor(species), id)) return this;
    return copyWith(layers: layers.copyWith(shape: id));
  }

  AnimalAvatarRecipe withEyes(String id) {
    if (!AvatarCatalog.hasId(AvatarCatalog.animalEyes, id)) return this;
    return copyWith(layers: layers.copyWith(eyes: id));
  }

  AnimalAvatarRecipe withEyeColor(String id) {
    if (!AvatarCatalog.irisColors.contains(id)) return this;
    return copyWith(colors: colors.copyWith(eyes: id));
  }

  AnimalAvatarRecipe withCoat(AvatarCoat coat) => copyWith(coat: coat);

  AnimalAvatarRecipe withCoatKind(String kind) {
    if (coat.kind == kind) return this;
    return copyWith(coat: _coatForKind(kind, coat.colors));
  }

  AnimalAvatarRecipe withCollar(String? id) {
    if (id != null && !AvatarCatalog.hasId(AvatarCatalog.collars, id)) {
      return this;
    }
    final medal = id == null && layers.harness == null ? null : layers.medal;
    return copyWith(
      layers: layers.copyWith(collar: id, medal: medal),
      colors: colors.copyWith(
        collar: id == null
            ? null
            : (colors.collar ?? AvatarCatalog.defaultClothesColor),
        medal: medal == null
            ? null
            : (colors.medal ?? AvatarCatalog.defaultClothesColor),
      ),
    );
  }

  AnimalAvatarRecipe withHarness(String? id) {
    if (id != null && !AvatarCatalog.hasId(AvatarCatalog.harnesses, id)) {
      return this;
    }
    final medal = id == null && layers.collar == null ? null : layers.medal;
    return copyWith(
      layers: layers.copyWith(harness: id, medal: medal),
      colors: colors.copyWith(
        harness: id == null
            ? null
            : (colors.harness ?? AvatarCatalog.defaultClothesColor),
        medal: medal == null
            ? null
            : (colors.medal ?? AvatarCatalog.defaultClothesColor),
      ),
    );
  }

  /// A medalha só fica com coleira ou peitoral.
  AnimalAvatarRecipe withMedal(String? id) {
    if (id != null && !AvatarCatalog.hasId(AvatarCatalog.medals, id)) {
      return this;
    }
    if (id != null && layers.collar == null && layers.harness == null) {
      return this;
    }
    return copyWith(
      layers: layers.copyWith(medal: id),
      colors: colors.copyWith(
        medal: id == null
            ? null
            : (colors.medal ?? AvatarCatalog.defaultClothesColor),
      ),
    );
  }

  AnimalAvatarRecipe withGearColor(String slot, String colorId) {
    if (!AvatarCatalog.clothesColors.contains(colorId)) return this;
    switch (slot) {
      case 'collar':
        if (layers.collar == null) return this;
        return copyWith(colors: colors.copyWith(collar: colorId));
      case 'harness':
        if (layers.harness == null) return this;
        return copyWith(colors: colors.copyWith(harness: colorId));
      case 'medal':
        if (layers.medal == null) return this;
        return copyWith(colors: colors.copyWith(medal: colorId));
      default:
        return this;
    }
  }

  @override
  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'catalogVersion': catalogVersion,
    'type': type.wire,
    'species': species,
    'preferredView': preferredView.wire,
    'layers': layers.toJson(),
    'coat': coat.toJson(),
    'colors': colors.toJson(),
    'accessories': accessories,
  };

  @override
  bool operator ==(Object other) =>
      other is AnimalAvatarRecipe &&
      schemaVersion == other.schemaVersion &&
      catalogVersion == other.catalogVersion &&
      preferredView == other.preferredView &&
      species == other.species &&
      layers == other.layers &&
      coat == other.coat &&
      colors == other.colors &&
      listEquals(accessories, other.accessories);

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    catalogVersion,
    preferredView,
    species,
    layers,
    coat,
    colors,
    Object.hashAll(accessories),
  );
}

AvatarCoat _coatForKind(String kind, List<String> previous) {
  if (kind == 'bicolor') {
    final second = previous.cast<String?>().firstWhere(
      (color) => AvatarCatalog.bicolorSeconds.contains(color),
      orElse: () => 'pelagem-preto',
    );
    return AvatarCoat.bicolor(second ?? 'pelagem-preto');
  }
  if (kind == 'tricolor') {
    final have = [
      for (final id in AvatarCatalog.bicolorSeconds)
        if (previous.contains(id)) id,
    ];
    final first = have.isNotEmpty ? have.first : 'pelagem-preto';
    final second = have.length > 1
        ? have[1]
        : (first == 'pelagem-preto' ? 'pelagem-castanho' : 'pelagem-preto');
    return AvatarCoat.tricolor(first, second);
  }
  final kept = previous.cast<String?>().firstWhere(
    (color) => AvatarCatalog.unicolorColors.contains(color),
    orElse: () => AvatarCatalog.defaultCoatColor,
  );
  return AvatarCoat.unicolor(kept ?? AvatarCatalog.defaultCoatColor);
}
