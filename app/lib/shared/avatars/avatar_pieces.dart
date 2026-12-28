import '../../domain/models/avatar_catalog.dart';
import '../../domain/models/avatar_recipe.dart';
import 'avatar_palette.dart';

/// Uma peça ilustrada e as cores que leva, por parte.
class AvatarLayer {
  const AvatarLayer(this.piece, [this.colors = const {}]);

  /// Nome em `assets/avatars/pecas.json`.
  final String piece;

  /// Cor nova de cada parte, em ARGB.
  final Map<String, int> colors;

  /// A mesma peça com as mesmas cores é a mesma imagem.
  String get id => [
    piece,
    for (final MapEntry(:key, :value) in colors.entries) '$key=$value',
  ].join('|');
}

const _hijab = 'avatar-cabeca-01';
const _turban = 'avatar-cabeca-02';
const _dungarees = 'avatar-conjunto-01';
const _earrings = 'avatar-acessorio-01';
const _scarf = 'avatar-acessorio-03';
const _backpack = 'avatar-acessorio-04';

/// Verdade se há peças ilustradas para esta receita. Os animais, quem está
/// sentado e quem usa cadeira de rodas ainda só têm o desenho em código.
bool isIllustrated(AvatarRecipe recipe) =>
    recipe is PersonAvatarRecipe &&
    recipe.layers.pose != AvatarCatalog.poseSeated &&
    !recipe.supports.contains(AvatarCatalog.wheelchairId);

/// As peças de uma pessoa, de trás para a frente.
List<AvatarLayer> avatarLayers(PersonAvatarRecipe recipe) {
  final PersonAvatarRecipe(:layers, :colors, :accessories, :supports) = recipe;
  int clothes(String? id, [String fallback = 'roupa-petroleo']) =>
      AvatarPalette.clothesOf(id ?? fallback).toARGB32();
  int number(String id) => int.parse(id.split('-').last);

  final skin = AvatarPalette.skinOf(colors.skin).toARGB32();
  final hair = AvatarPalette.hairOf(colors.hair).toARGB32();
  final outfitColor = clothes(colors.outfit, 'roupa-turquesa');
  final bag = {'accessory': clothes(colors.accessoryColors[_backpack])};
  final covered = layers.headwear == _hijab || layers.headwear == _turban;

  return [
    if (accessories.contains(_backpack)) AvatarLayer('mochila-saco', bag),
    AvatarLayer('base', {'skin': skin}),
    AvatarLayer('olhos-${number(layers.eyes)}', {
      'eyes': AvatarPalette.irisOf(colors.eyes).toARGB32(),
      'skin': skin,
    }),
    AvatarLayer('sobrancelhas-${number(layers.eyebrows)}', {'hair': hair}),
    if (layers.beard case final id?)
      AvatarLayer('barba-${number(id)}', {
        'beard': AvatarPalette.hairOf(colors.beard ?? colors.hair).toARGB32(),
      }),
    if (layers.outfit case final id?) ...[
      // As jardineiras são umas calças com peitilho por cima de uma t-shirt
      // clara; o vestido é a saia e a t-shirt na mesma cor.
      AvatarLayer(id == _dungarees ? 'calcas' : 'saia', {
        'bottom': outfitColor,
      }),
      ..._shoes(layers.shoes, clothes(colors.shoes)),
      AvatarLayer('tshirt', {
        'top': id == _dungarees ? clothes('roupa-creme') : outfitColor,
      }),
      if (id == _dungarees) AvatarLayer('peitilho', {'outfit': outfitColor}),
    ] else ...[
      AvatarLayer(
        const [
          'calcas',
          'saia',
          'calcoes',
        ][number(layers.bottom ?? AvatarCatalog.defaultBottomId) - 1],
        {'bottom': clothes(colors.bottom)},
      ),
      ..._shoes(layers.shoes, clothes(colors.shoes)),
      AvatarLayer(
        const [
          'camisola',
          'tshirt',
          'camisa',
        ][number(layers.top ?? AvatarCatalog.defaultTopId) - 1],
        {'top': clothes(colors.top, 'roupa-turquesa')},
      ),
    ],
    if (layers.outerwear case final id?)
      AvatarLayer('casaco-${number(id)}', {
        'outerwear': clothes(colors.outerwear),
      }),
    if (accessories.contains(_backpack)) AvatarLayer('mochila-alcas', bag),
    if (accessories.contains(_scarf))
      AvatarLayer('cachecol', {
        'accessory': clothes(colors.accessoryColors[_scarf], 'roupa-verde'),
      }),
    if (layers.hair case final id? when !covered)
      AvatarLayer('cabelo-${number(id)}', {'hair': hair}),
    if (accessories.contains(_earrings))
      AvatarLayer('brincos', {
        'accessory': clothes(colors.accessoryColors[_earrings], 'roupa-ambar'),
      }),
    if (layers.headwear case final id?)
      AvatarLayer('cabeca-${number(id)}', {
        'headwear': clothes(colors.headwear, 'roupa-verde'),
      }),
    if (layers.glasses case final id?)
      AvatarLayer('oculos-${number(id)}', {'glasses': clothes(colors.glasses)}),
    // O lado é o da pessoa: a direita dela fica à esquerda de quem vê.
    if (layers.headwear != _hijab) ...[
      if (supports.contains('avatar-apoio-auditivo-01'))
        const AvatarLayer('aparelho-2'),
      if (supports.contains('avatar-apoio-auditivo-02'))
        const AvatarLayer('aparelho-1'),
    ],
    if (supports.contains('avatar-apoio-bengala-01'))
      const AvatarLayer('bengala'),
  ];
}

List<AvatarLayer> _shoes(String? id, int color) => [
  if (id != null)
    AvatarLayer('calcado-${id.split('-').last.substring(1)}', {'shoes': color}),
];
