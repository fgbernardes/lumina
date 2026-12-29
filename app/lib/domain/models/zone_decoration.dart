// Os campos de venda dos catálogos existem, mas na 1.0 ninguém os preenche
// (ADR-065).
// ignore_for_file: unused_element_parameter

import 'customization_item.dart';
import 'decor_parts.dart';
import 'enums.dart';
import 'plant.dart';

/// Categorias do catálogo de objetos, pela ordem em que aparecem.
enum DecorCategory {
  living,
  kitchen,
  bedroom,
  bathroom,
  laundry,
  office,
  decor,
  plants,
  garage,
  warehouse,
}

abstract interface class DecorPiece {
  String get key;
  DecorCategory get category;
  int get width;
  int get height;
  bool get isRug;
  bool get isReward;
}

/// Catálogo fechado de objetos. As chaves são as da base de dados (0040) e o
/// tamanho é em células da planta, na rotação 0.
enum DecorItem implements CustomizationItem, DecorPiece {
  sofa('sofa_2', DecorCategory.living, 3, 1),
  armchair('armchair', DecorCategory.living, 1, 1),
  coffeeTable('coffee_table', DecorCategory.living, 2, 1),
  tvStand('tv_stand', DecorCategory.living, 2, 1),
  bookshelf('bookshelf', DecorCategory.living, 2, 1),
  rugRound('rug_round', DecorCategory.living, 2, 2),
  diningTable('dining_table', DecorCategory.living, 2, 2),
  chair('chair', DecorCategory.living, 1, 1),
  stove('stove', DecorCategory.kitchen, 1, 1),
  counter('counter', DecorCategory.kitchen, 2, 1),
  sinkKitchen('sink_kitchen', DecorCategory.kitchen, 1, 1),
  fridge('fridge', DecorCategory.kitchen, 1, 1),
  dishwasher('dishwasher', DecorCategory.kitchen, 1, 1),
  bedDouble('bed_double', DecorCategory.bedroom, 2, 3),
  bedSingle('bed_single', DecorCategory.bedroom, 1, 2),
  nightstand('nightstand', DecorCategory.bedroom, 1, 1),
  wardrobe('wardrobe', DecorCategory.bedroom, 2, 1),
  bathtub('bathtub', DecorCategory.bathroom, 2, 1),
  shower('shower', DecorCategory.bathroom, 1, 1),
  toilet('toilet', DecorCategory.bathroom, 1, 1),
  basin('basin', DecorCategory.bathroom, 1, 1),
  washer('washer', DecorCategory.laundry, 1, 1),
  laundryBasket('laundry_basket', DecorCategory.laundry, 1, 1),
  desk('desk', DecorCategory.office, 2, 1),
  officeChair('office_chair', DecorCategory.office, 1, 1),
  filingCabinet('filing_cabinet', DecorCategory.office, 1, 1),
  floorLamp('floor_lamp', DecorCategory.decor, 1, 1),
  coatRack('coat_rack', DecorCategory.decor, 1, 1),
  plantPot('plant_pot', DecorCategory.plants, 1, 1),
  planter('planter', DecorCategory.plants, 2, 1),
  monstera('plant_monstera', DecorCategory.plants, 1, 1),
  ficus('plant_ficus', DecorCategory.plants, 1, 1),
  snake('plant_snake', DecorCategory.plants, 1, 1),
  fern('plant_fern', DecorCategory.plants, 1, 1),
  palm('plant_palm', DecorCategory.plants, 1, 1),
  cactus('plant_cactus', DecorCategory.plants, 1, 1),
  succulent('plant_succulent', DecorCategory.plants, 1, 1),
  aloe('plant_aloe', DecorCategory.plants, 1, 1),
  peaceLily('plant_peace_lily', DecorCategory.plants, 1, 1),
  orchid('plant_orchid', DecorCategory.plants, 1, 1),
  lavender('plant_lavender', DecorCategory.plants, 1, 1),
  basil('plant_basil', DecorCategory.plants, 1, 1),
  olive('plant_olive', DecorCategory.plants, 1, 1),
  lemon('plant_lemon', DecorCategory.plants, 1, 1),
  car('car', DecorCategory.garage, 2, 3),
  workbench('workbench', DecorCategory.garage, 2, 1),
  toolbox('toolbox', DecorCategory.garage, 1, 1),
  bicycle('bicycle', DecorCategory.garage, 1, 2),
  metalShelf('metal_shelf', DecorCategory.warehouse, 2, 1),
  metalCabinet('metal_cabinet', DecorCategory.warehouse, 2, 1),
  pallet('pallet', DecorCategory.warehouse, 2, 2),
  handTruck('hand_truck', DecorCategory.warehouse, 1, 2),
  // Recompensas dos objetivos em conjunto (0047).
  daisy('plant_daisy', DecorCategory.plants, 1, 1),
  wateringCan('watering_can', DecorCategory.decor, 1, 1),
  toolBoard('tool_board', DecorCategory.garage, 2, 1),
  fruitBasket('fruit_basket', DecorCategory.kitchen, 1, 1);

  const DecorItem(
    this.key,
    this.category,
    this.width,
    this.height, {
    this.priceCents,
    this.unlockKey,
  });

  @override
  final String key;
  @override
  final DecorCategory category;
  @override
  final int width;
  @override
  final int height;
  @override
  final int? priceCents;
  @override
  final String? unlockKey;

  /// Os tapetes ficam no chão, por baixo dos outros objetos.
  @override
  bool get isRug => this == rugRound;

  /// Só se ganha com um objetivo em conjunto. Nunca se vende.
  @override
  bool get isReward => switch (this) {
    daisy || wateringCan || toolBoard || fruitBasket => true,
    _ => false,
  };

  /// As plantas regam-se, podam-se e crescem (ADR-063).
  bool get isPlant => category == DecorCategory.plants;

  /// As partes que podem mudar de cor (ADR-062). O que não está aqui fica como
  /// é: a folhagem das plantas, os vidros, os metais, os livros.
  List<DecorPart> get parts => switch (this) {
    _ when isPlant => const [DecorPart.pot],
    sofa || armchair => const [DecorPart.fabric, DecorPart.cushions],
    bedDouble || bedSingle => const [
      DecorPart.fabric,
      DecorPart.cushions,
      DecorPart.headboard,
      DecorPart.wood,
    ],
    diningTable || chair => const [DecorPart.wood, DecorPart.seat],
    officeChair => const [DecorPart.seat],
    rugRound => const [DecorPart.fabric, DecorPart.accent],
    floorLamp => const [DecorPart.fabric],
    coatRack => const [DecorPart.wood, DecorPart.fabric],
    coffeeTable ||
    tvStand ||
    bookshelf ||
    nightstand ||
    laundryBasket ||
    desk ||
    workbench ||
    toolBoard ||
    fruitBasket ||
    pallet => const [DecorPart.wood],
    _ => const [DecorPart.body],
  };

  /// Nulo para uma chave que esta versão da app ainda não conhece.
  static DecorItem? fromKey(String key) =>
      values.where((i) => i.key == key).firstOrNull;
}

/// Chãos à escolha. Nulo é o chão de sempre, pelo tipo da divisão.
enum DecorFloor implements CustomizationItem {
  woodLight('floor_wood_light'),
  woodHoney('floor_wood_honey'),
  tileMint('floor_tile_mint'),
  tileCream('floor_tile_cream'),
  concrete('floor_concrete'),
  stone('floor_stone'),
  grass('floor_grass'),
  carpetLavender('floor_carpet_lavender');

  const DecorFloor(this.key, {this.priceCents, this.unlockKey});
  final String key;
  @override
  final int? priceCents;
  @override
  final String? unlockKey;

  static DecorFloor? fromKey(String? key) =>
      values.where((f) => f.key == key).firstOrNull;
}

/// Cores de parede à escolha. Nulo é a cor de sempre.
enum DecorWall implements CustomizationItem {
  ink('wall_ink'),
  greenNight('wall_green_night'),
  tealNight('wall_teal_night'),
  slate('wall_slate'),
  lavenderNight('wall_lavender_night'),
  amberNight('wall_amber_night');

  const DecorWall(this.key, {this.priceCents, this.unlockKey});
  final String key;
  @override
  final int? priceCents;
  @override
  final String? unlockKey;

  static DecorWall? fromKey(String? key) =>
      values.where((w) => w.key == key).firstOrNull;
}

/// Categoria que vem logo a seguir a «Tudo», pelo tipo da divisão.
DecorCategory? suggestedCategory(ZoneKind kind, SpaceKind? space) =>
    switch (kind) {
      ZoneKind.livingRoom => DecorCategory.living,
      ZoneKind.kitchen => DecorCategory.kitchen,
      ZoneKind.bedroom => DecorCategory.bedroom,
      ZoneKind.bathroom => DecorCategory.bathroom,
      ZoneKind.laundry => DecorCategory.laundry,
      ZoneKind.balcony || ZoneKind.outdoor => DecorCategory.plants,
      ZoneKind.hallway => DecorCategory.decor,
      ZoneKind.garageBay => DecorCategory.garage,
      ZoneKind.storageArea => DecorCategory.warehouse,
      ZoneKind.workspace => switch (space) {
        SpaceKind.garage => DecorCategory.garage,
        SpaceKind.warehouse || SpaceKind.storage => DecorCategory.warehouse,
        _ => DecorCategory.office,
      },
      ZoneKind.other => null,
    };

/// Limites da base de dados (0039). Os tapetes contam.
const maxObjectsPerZone = 20;
const maxObjectsPerSpace = 200;

/// Objeto colocado numa divisão. [x] e [y] são o centro, em milésimos da
/// largura e da altura da divisão, e por isso não mudam ao rodar.
class DecorObject {
  const DecorObject({
    required this.id,
    required this.catalogKey,
    required this.x,
    required this.y,
    this.rotation = 0,
    this.colors = const {},
    this.pebbles = false,
    this.plant,
    this.metadata,
  });

  final String id;

  /// Guarda-se tal como veio: um objeto que esta versão não conhece não se
  /// desenha, mas também não se perde ao guardar.
  final String catalogKey;
  final int x;
  final int y;
  final int rotation;

  /// Cor escolhida para cada parte, pelas chaves da base de dados. Uma parte que
  /// falta tem a cor de origem.
  final Map<String, String> colors;

  /// Pedras brancas por cima da terra de uma planta (ADR-065). Desligadas de
  /// origem.
  final bool pebbles;

  /// Como está a planta. Nulo nos outros objetos e numa planta por guardar.
  final PlantState? plant;

  final DecorPiece? metadata;
  DecorPiece? get piece => item ?? metadata;

  DecorItem? get item => DecorItem.fromKey(catalogKey);

  /// As cores que esta versão da app sabe pintar.
  Map<DecorPart, DecorColor> get paint => {
    for (final part in item?.parts ?? const <DecorPart>[])
      part: ?DecorColor.fromKey(colors[part.name]),
  };

  /// O objeto com [part] de outra cor, ou com a cor de origem se for nula.
  DecorObject withColor(DecorPart part, DecorColor? color) => copyWith(
    colors: {
      for (final MapEntry(:key, :value) in colors.entries)
        if (key != part.name) key: value,
      part.name: ?color?.key,
    },
  );

  DecorObject copyWith({
    int? x,
    int? y,
    int? rotation,
    Map<String, String>? colors,
    bool? pebbles,
  }) => DecorObject(
    id: id,
    catalogKey: catalogKey,
    x: x ?? this.x,
    y: y ?? this.y,
    rotation: rotation ?? this.rotation,
    colors: colors ?? this.colors,
    pebbles: pebbles ?? this.pebbles,
    plant: plant,
    metadata: metadata,
  );

  @override
  bool operator ==(Object other) =>
      other is DecorObject &&
      other.id == id &&
      other.catalogKey == catalogKey &&
      other.x == x &&
      other.y == y &&
      other.rotation == rotation &&
      other.plant == plant &&
      other.pebbles == pebbles &&
      other.colors.length == colors.length &&
      colors.entries.every((c) => other.colors[c.key] == c.value);

  @override
  int get hashCode => Object.hash(
    id,
    catalogKey,
    x,
    y,
    rotation,
    plant,
    pebbles,
    Object.hashAllUnordered(colors.values),
  );
}

/// Decoração de uma divisão: o chão, a cor das paredes e os objetos, por ordem
/// de desenho (tapetes primeiro).
class ZoneDecoration {
  ZoneDecoration({
    this.floorKey,
    this.wallColorKey,
    List<DecorObject> objects = const [],
    this.version,
  }) : objects = List.unmodifiable([
         ...objects.where((o) => o.item?.isRug ?? false),
         ...objects.where((o) => !(o.item?.isRug ?? false)),
       ]);

  /// O aspeto de sempre, sem nada guardado.
  static final none = ZoneDecoration();

  final String? floorKey;
  final String? wallColorKey;
  final List<DecorObject> objects;

  /// Marca de tempo da última gravação, tal como veio da base de dados. Não se
  /// converte em data: na Web perdia os microssegundos e dava falsos conflitos.
  final String? version;

  DecorFloor? get floor => DecorFloor.fromKey(floorKey);
  DecorWall? get wall => DecorWall.fromKey(wallColorKey);

  /// Só os objetos do enum local.
  List<DecorObject> get known => [
    for (final o in objects)
      if (o.item != null) o,
  ];

  List<DecorObject> get drawable =>
      objects.where((o) => o.piece != null).toList();

  /// Só as plantas.
  List<DecorObject> get plants => [
    for (final o in objects)
      if (o.item?.isPlant ?? false) o,
  ];

  /// Quantas plantas estão murchas.
  int get wiltedPlants => plants.where((o) => o.plant?.wilted ?? false).length;

  ZoneDecoration withFloor(DecorFloor? floor) => ZoneDecoration(
    floorKey: floor?.key,
    wallColorKey: wallColorKey,
    objects: objects,
    version: version,
  );

  ZoneDecoration withWall(DecorWall? wall) => ZoneDecoration(
    floorKey: floorKey,
    wallColorKey: wall?.key,
    objects: objects,
    version: version,
  );

  ZoneDecoration withObjects(List<DecorObject> objects) => ZoneDecoration(
    floorKey: floorKey,
    wallColorKey: wallColorKey,
    objects: objects,
    version: version,
  );

  /// Verdade se as duas se veem da mesma maneira, seja qual for a versão.
  bool looksLike(ZoneDecoration other) {
    if (floorKey != other.floorKey ||
        wallColorKey != other.wallColorKey ||
        objects.length != other.objects.length) {
      return false;
    }
    for (var i = 0; i < objects.length; i++) {
      if (objects[i] != other.objects[i]) return false;
    }
    return true;
  }
}

/// Células que um objeto ocupa dentro da divisão.
class DecorSpot {
  const DecorSpot(this.column, this.row, this.width, this.height);

  final int column;
  final int row;
  final int width;
  final int height;

  /// Tocar só na aresta não é sobreposição.
  bool overlaps(DecorSpot other) =>
      column < other.column + other.width &&
      other.column < column + width &&
      row < other.row + other.height &&
      other.row < row + height;

  @override
  bool operator ==(Object other) =>
      other is DecorSpot &&
      other.column == column &&
      other.row == row &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(column, row, width, height);

  @override
  String toString() => 'DecorSpot($column, $row, ${width}x$height)';
}

/// Porque é que um objeto não pode ficar onde está.
enum DecorIssue { outside, overlap }

/// Contas de colocação numa divisão de [width] por [height] células.
class DecorRoom {
  const DecorRoom(this.width, this.height);

  final int width;
  final int height;

  /// Meia célula, mais o erro de guardar o centro em milésimos (até 0,024
  /// células na maior grelha).
  static const _half = 0.53;

  static ({int width, int height}) _span(DecorPiece item, int rotation) =>
      rotation % 180 == 0
      ? (width: item.width, height: item.height)
      : (width: item.height, height: item.width);

  bool _spanFits(DecorPiece item, int rotation) {
    final span = _span(item, rotation);
    return span.width <= width && span.height <= height;
  }

  /// Verdade se o objeto cabe na divisão vazia, direito ou rodado.
  bool canHold(DecorPiece item) => _spanFits(item, 0) || _spanFits(item, 90);

  /// Primeira célula de um lado, a partir do centro guardado. A meio caminho
  /// de duas fica na primeira, e nunca sai da divisão se lá couber.
  static int _snap(int thousandths, int span, int room) {
    final first = (thousandths / 1000 * room - span / 2 - _half).ceil();
    return span > room ? first : first.clamp(0, room - span);
  }

  DecorSpot spotOf(DecorObject object) {
    final span = _span(object.piece!, object.rotation);
    return DecorSpot(
      _snap(object.x, span.width, width),
      _snap(object.y, span.height, height),
      span.width,
      span.height,
    );
  }

  /// O objeto com a célula de cima à esquerda em [column] e [row].
  DecorObject moveTo(DecorObject object, int column, int row) {
    final span = _span(object.piece!, object.rotation);
    return object.copyWith(
      x: ((column + span.width / 2) / width * 1000).round().clamp(0, 1000),
      y: ((row + span.height / 2) / height * 1000).round().clamp(0, 1000),
    );
  }

  /// O que impede o objeto de ficar em [column] e [row], ou nulo se pode.
  DecorIssue? issueAt(
    DecorObject object,
    int column,
    int row,
    Iterable<DecorObject> others,
  ) {
    final item = object.piece!;
    final span = _span(item, object.rotation);
    if (column < 0 ||
        row < 0 ||
        column + span.width > width ||
        row + span.height > height) {
      return DecorIssue.outside;
    }
    final spot = DecorSpot(column, row, span.width, span.height);
    for (final other in others) {
      final otherItem = other.piece;
      if (otherItem == null ||
          other.id == object.id ||
          otherItem.isRug != item.isRug) {
        continue;
      }
      if (spot.overlaps(spotOf(other))) return DecorIssue.overlap;
    }
    return null;
  }

  /// O que há de errado com um objeto já colocado, por exemplo depois de a
  /// divisão ficar mais pequena.
  DecorIssue? issueOf(DecorObject object, Iterable<DecorObject> others) {
    final spot = spotOf(object);
    return issueAt(object, spot.column, spot.row, others);
  }

  /// O objeto rodado 90 graus à volta do centro, ou nulo se não há espaço.
  DecorObject? rotate(DecorObject object, Iterable<DecorObject> others) {
    final turned = object.copyWith(rotation: (object.rotation + 90) % 360);
    final span = _span(turned.piece!, turned.rotation);
    bool inside(int centre, int span, int room) {
      final first = centre / 1000 * room - span / 2;
      return first >= -_half && first + span <= room + _half;
    }

    if (!_spanFits(turned.piece!, turned.rotation) ||
        !inside(turned.x, span.width, width) ||
        !inside(turned.y, span.height, height) ||
        issueOf(turned, others) != null) {
      return null;
    }
    return turned;
  }

  /// O objeto no primeiro lugar livre, do centro da divisão para fora. Se não
  /// couber direito, tenta rodado. Nulo se não há lugar.
  DecorObject? firstFree(DecorObject object, Iterable<DecorObject> others) {
    for (final rotation in const [0, 90]) {
      final candidate = object.copyWith(rotation: rotation);
      final span = _span(candidate.piece!, rotation);
      final spots =
          [
            for (var row = 0; row <= height - span.height; row++)
              for (var column = 0; column <= width - span.width; column++)
                (column, row),
          ]..sort((a, b) {
            int far((int, int) s) {
              final dx = 2 * s.$1 + span.width - width;
              final dy = 2 * s.$2 + span.height - height;
              return dx * dx + dy * dy;
            }

            final byDistance = far(a).compareTo(far(b));
            if (byDistance != 0) return byDistance;
            final byRow = a.$2.compareTo(b.$2);
            return byRow != 0 ? byRow : a.$1.compareTo(b.$1);
          });
      for (final (column, row) in spots) {
        if (issueAt(candidate, column, row, others) == null) {
          return moveTo(candidate, column, row);
        }
      }
    }
    return null;
  }
}

/// Texto sem maiúsculas nem acentos, para «frigorifico» encontrar
/// «Frigorífico».
String searchable(String text) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final plain = StringBuffer();
  for (final char in text.toLowerCase().trim().split('')) {
    final i = from.indexOf(char);
    plain.write(i < 0 ? char : to[i]);
  }
  return plain.toString();
}
