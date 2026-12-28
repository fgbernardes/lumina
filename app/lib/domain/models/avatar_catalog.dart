import 'customization_item.dart';

/// Catálogo fechado dos avatares (contrato C1, 27/12/2026).
///
/// Cada peça traz o id, a camada, a quem se aplica e a chave de texto.
/// Nada aqui é recompensa: todas as peças estão disponíveis.
class AvatarPiece implements CustomizationItem {
  const AvatarPiece({
    required this.id,
    required this.layer,
    required this.appliesTo,
    required this.textKey,
    this.priceCents,
    this.unlockKey,
  });

  final String id;
  final String layer;

  /// `pessoa`, `cao`, `gato` ou `animal` (cão e gato).
  final String appliesTo;
  final String textKey;
  @override
  final int? priceCents;
  @override
  final String? unlockKey;
}

class AvatarCatalog {
  const AvatarCatalog._();

  static const schemaVersion = '0.1.0';
  static const catalogVersion = '0.1.0';

  static const person = 'pessoa';
  static const animal = 'animal';
  static const dog = 'cao';
  static const cat = 'gato';

  static const poseStanding = 'avatar-pose-01';
  static const poseSeated = 'avatar-pose-02';
  static const expressionPerson = 'avatar-expressao-01';
  static const expressionAnimal = 'animal-expressao-01';
  static const poseAnimal = 'animal-pose-01';

  static const wheelchairId = 'avatar-apoio-cadeira-01';
  static const defaultTopId = 'avatar-roupa-superior-02';
  static const defaultBottomId = 'avatar-roupa-inferior-01';
  static const defaultClothesColor = 'roupa-turquesa';
  static const defaultSkin = 'pele-media';
  static const defaultHairColor = 'cabelo-castanho';
  static const defaultIris = 'iris-castanha';
  static const defaultCoatColor = 'pelagem-castanho';
  static const coatWhite = 'pelagem-branco';
  static const maskBicolor = 'animal-manchas-01';
  static const maskTricolor = 'animal-manchas-02';
  static const collarId = 'animal-coleira-01';
  static const harnessId = 'animal-peitoral-01';
  static const medalId = 'animal-medalha-01';

  static const bodies = [
    AvatarPiece(
      id: 'avatar-corpo-01',
      layer: 'body',
      appliesTo: person,
      textKey: 'avatar.corpo.01',
    ),
    AvatarPiece(
      id: 'avatar-corpo-02',
      layer: 'body',
      appliesTo: person,
      textKey: 'avatar.corpo.02',
    ),
    AvatarPiece(
      id: 'avatar-corpo-03',
      layer: 'body',
      appliesTo: person,
      textKey: 'avatar.corpo.03',
    ),
  ];

  static const faces = [
    AvatarPiece(
      id: 'avatar-rosto-01',
      layer: 'face',
      appliesTo: person,
      textKey: 'avatar.rosto.01',
    ),
    AvatarPiece(
      id: 'avatar-rosto-02',
      layer: 'face',
      appliesTo: person,
      textKey: 'avatar.rosto.02',
    ),
    AvatarPiece(
      id: 'avatar-rosto-03',
      layer: 'face',
      appliesTo: person,
      textKey: 'avatar.rosto.03',
    ),
  ];

  static const skinMarks = [
    AvatarPiece(
      id: 'avatar-pele-marca-01',
      layer: 'skinMarks',
      appliesTo: person,
      textKey: 'avatar.pele.marca.01',
    ),
    AvatarPiece(
      id: 'avatar-pele-marca-02',
      layer: 'skinMarks',
      appliesTo: person,
      textKey: 'avatar.pele.marca.02',
    ),
  ];

  static const eyes = [
    AvatarPiece(
      id: 'avatar-olhos-01',
      layer: 'eyes',
      appliesTo: person,
      textKey: 'avatar.olhos.01',
    ),
    AvatarPiece(
      id: 'avatar-olhos-02',
      layer: 'eyes',
      appliesTo: person,
      textKey: 'avatar.olhos.02',
    ),
    AvatarPiece(
      id: 'avatar-olhos-03',
      layer: 'eyes',
      appliesTo: person,
      textKey: 'avatar.olhos.03',
    ),
  ];

  static const eyebrows = [
    AvatarPiece(
      id: 'avatar-sobrancelhas-01',
      layer: 'eyebrows',
      appliesTo: person,
      textKey: 'avatar.sobrancelhas.01',
    ),
    AvatarPiece(
      id: 'avatar-sobrancelhas-02',
      layer: 'eyebrows',
      appliesTo: person,
      textKey: 'avatar.sobrancelhas.02',
    ),
    AvatarPiece(
      id: 'avatar-sobrancelhas-03',
      layer: 'eyebrows',
      appliesTo: person,
      textKey: 'avatar.sobrancelhas.03',
    ),
  ];

  static const hairs = [
    AvatarPiece(
      id: 'avatar-cabelo-01',
      layer: 'hair',
      appliesTo: person,
      textKey: 'avatar.cabelo.01',
    ),
    AvatarPiece(
      id: 'avatar-cabelo-02',
      layer: 'hair',
      appliesTo: person,
      textKey: 'avatar.cabelo.02',
    ),
    AvatarPiece(
      id: 'avatar-cabelo-03',
      layer: 'hair',
      appliesTo: person,
      textKey: 'avatar.cabelo.03',
    ),
    AvatarPiece(
      id: 'avatar-cabelo-04',
      layer: 'hair',
      appliesTo: person,
      textKey: 'avatar.cabelo.04',
    ),
    AvatarPiece(
      id: 'avatar-cabelo-05',
      layer: 'hair',
      appliesTo: person,
      textKey: 'avatar.cabelo.05',
    ),
    AvatarPiece(
      id: 'avatar-cabelo-06',
      layer: 'hair',
      appliesTo: person,
      textKey: 'avatar.cabelo.06',
    ),
    AvatarPiece(
      id: 'avatar-cabelo-07',
      layer: 'hair',
      appliesTo: person,
      textKey: 'avatar.cabelo.07',
    ),
    AvatarPiece(
      id: 'avatar-cabelo-08',
      layer: 'hair',
      appliesTo: person,
      textKey: 'avatar.cabelo.08',
    ),
  ];

  static const beards = [
    AvatarPiece(
      id: 'avatar-barba-01',
      layer: 'beard',
      appliesTo: person,
      textKey: 'avatar.barba.01',
    ),
    AvatarPiece(
      id: 'avatar-barba-02',
      layer: 'beard',
      appliesTo: person,
      textKey: 'avatar.barba.02',
    ),
    AvatarPiece(
      id: 'avatar-barba-03',
      layer: 'beard',
      appliesTo: person,
      textKey: 'avatar.barba.03',
    ),
  ];

  static const glasses = [
    AvatarPiece(
      id: 'avatar-oculos-01',
      layer: 'glasses',
      appliesTo: person,
      textKey: 'avatar.oculos.01',
    ),
    AvatarPiece(
      id: 'avatar-oculos-02',
      layer: 'glasses',
      appliesTo: person,
      textKey: 'avatar.oculos.02',
    ),
  ];

  static const headwear = [
    AvatarPiece(
      id: 'avatar-cabeca-01',
      layer: 'headwear',
      appliesTo: person,
      textKey: 'avatar.cabeca.01',
    ),
    AvatarPiece(
      id: 'avatar-cabeca-02',
      layer: 'headwear',
      appliesTo: person,
      textKey: 'avatar.cabeca.02',
    ),
    AvatarPiece(
      id: 'avatar-cabeca-03',
      layer: 'headwear',
      appliesTo: person,
      textKey: 'avatar.cabeca.03',
    ),
  ];

  static const tops = [
    AvatarPiece(
      id: 'avatar-roupa-superior-01',
      layer: 'top',
      appliesTo: person,
      textKey: 'avatar.roupa.superior.01',
    ),
    AvatarPiece(
      id: 'avatar-roupa-superior-02',
      layer: 'top',
      appliesTo: person,
      textKey: 'avatar.roupa.superior.02',
    ),
    AvatarPiece(
      id: 'avatar-roupa-superior-03',
      layer: 'top',
      appliesTo: person,
      textKey: 'avatar.roupa.superior.03',
    ),
  ];

  static const bottoms = [
    AvatarPiece(
      id: 'avatar-roupa-inferior-01',
      layer: 'bottom',
      appliesTo: person,
      textKey: 'avatar.roupa.inferior.01',
    ),
    AvatarPiece(
      id: 'avatar-roupa-inferior-02',
      layer: 'bottom',
      appliesTo: person,
      textKey: 'avatar.roupa.inferior.02',
    ),
    AvatarPiece(
      id: 'avatar-roupa-inferior-03',
      layer: 'bottom',
      appliesTo: person,
      textKey: 'avatar.roupa.inferior.03',
    ),
  ];

  static const outfits = [
    AvatarPiece(
      id: 'avatar-conjunto-01',
      layer: 'outfit',
      appliesTo: person,
      textKey: 'avatar.conjunto.01',
    ),
    AvatarPiece(
      id: 'avatar-conjunto-02',
      layer: 'outfit',
      appliesTo: person,
      textKey: 'avatar.conjunto.02',
    ),
  ];

  static const outerwear = [
    AvatarPiece(
      id: 'avatar-casaco-01',
      layer: 'outerwear',
      appliesTo: person,
      textKey: 'avatar.casaco.01',
    ),
    AvatarPiece(
      id: 'avatar-casaco-02',
      layer: 'outerwear',
      appliesTo: person,
      textKey: 'avatar.casaco.02',
    ),
  ];

  static const shoes = [
    AvatarPiece(
      id: 'avatar-calcado-01',
      layer: 'shoes',
      appliesTo: person,
      textKey: 'avatar.calcado.01',
    ),
    AvatarPiece(
      id: 'avatar-calcado-02',
      layer: 'shoes',
      appliesTo: person,
      textKey: 'avatar.calcado.02',
    ),
    AvatarPiece(
      id: 'avatar-calcado-03',
      layer: 'shoes',
      appliesTo: person,
      textKey: 'avatar.calcado.03',
    ),
  ];

  static const accessories = [
    AvatarPiece(
      id: 'avatar-acessorio-01',
      layer: 'accessories',
      appliesTo: person,
      textKey: 'avatar.acessorio.01',
    ),
    AvatarPiece(
      id: 'avatar-acessorio-03',
      layer: 'accessories',
      appliesTo: person,
      textKey: 'avatar.acessorio.03',
    ),
    AvatarPiece(
      id: 'avatar-acessorio-04',
      layer: 'accessories',
      appliesTo: person,
      textKey: 'avatar.acessorio.04',
    ),
  ];

  static const supports = [
    AvatarPiece(
      id: 'avatar-apoio-cadeira-01',
      layer: 'supports',
      appliesTo: person,
      textKey: 'avatar.apoio.cadeira.01',
    ),
    AvatarPiece(
      id: 'avatar-apoio-bengala-01',
      layer: 'supports',
      appliesTo: person,
      textKey: 'avatar.apoio.bengala.01',
    ),
    AvatarPiece(
      id: 'avatar-apoio-auditivo-01',
      layer: 'supports',
      appliesTo: person,
      textKey: 'avatar.apoio.auditivo.01',
    ),
    AvatarPiece(
      id: 'avatar-apoio-auditivo-02',
      layer: 'supports',
      appliesTo: person,
      textKey: 'avatar.apoio.auditivo.02',
    ),
  ];

  static const expressions = [
    AvatarPiece(
      id: expressionPerson,
      layer: 'expression',
      appliesTo: person,
      textKey: 'avatar.expressao.01',
    ),
  ];

  static const poses = [
    AvatarPiece(
      id: poseStanding,
      layer: 'pose',
      appliesTo: person,
      textKey: 'avatar.pose.01',
    ),
    AvatarPiece(
      id: poseSeated,
      layer: 'pose',
      appliesTo: person,
      textKey: 'avatar.pose.02',
    ),
  ];

  static const dogBases = [
    AvatarPiece(
      id: 'animal-cao-base',
      layer: 'base',
      appliesTo: dog,
      textKey: 'animal.cao.base',
    ),
  ];

  static const catBases = [
    AvatarPiece(
      id: 'animal-gato-base',
      layer: 'base',
      appliesTo: cat,
      textKey: 'animal.gato.base',
    ),
  ];

  static const dogShapes = [
    AvatarPiece(
      id: 'animal-cao-forma-01',
      layer: 'shape',
      appliesTo: dog,
      textKey: 'animal.cao.forma.01',
    ),
    AvatarPiece(
      id: 'animal-cao-forma-02',
      layer: 'shape',
      appliesTo: dog,
      textKey: 'animal.cao.forma.02',
    ),
    AvatarPiece(
      id: 'animal-cao-forma-03',
      layer: 'shape',
      appliesTo: dog,
      textKey: 'animal.cao.forma.03',
    ),
  ];

  static const catShapes = [
    AvatarPiece(
      id: 'animal-gato-forma-01',
      layer: 'shape',
      appliesTo: cat,
      textKey: 'animal.gato.forma.01',
    ),
    AvatarPiece(
      id: 'animal-gato-forma-02',
      layer: 'shape',
      appliesTo: cat,
      textKey: 'animal.gato.forma.02',
    ),
  ];

  static const animalEyes = [
    AvatarPiece(
      id: 'animal-olhos-01',
      layer: 'eyes',
      appliesTo: animal,
      textKey: 'animal.olhos.01',
    ),
    AvatarPiece(
      id: 'animal-olhos-02',
      layer: 'eyes',
      appliesTo: animal,
      textKey: 'animal.olhos.02',
    ),
  ];

  static const collars = [
    AvatarPiece(
      id: collarId,
      layer: 'collar',
      appliesTo: animal,
      textKey: 'animal.coleira.01',
    ),
  ];

  static const harnesses = [
    AvatarPiece(
      id: harnessId,
      layer: 'harness',
      appliesTo: animal,
      textKey: 'animal.peitoral.01',
    ),
  ];

  static const medals = [
    AvatarPiece(
      id: medalId,
      layer: 'medal',
      appliesTo: animal,
      textKey: 'animal.medalha.01',
    ),
  ];

  static const animalExpressions = [
    AvatarPiece(
      id: expressionAnimal,
      layer: 'expression',
      appliesTo: animal,
      textKey: 'animal.expressao.01',
    ),
  ];

  static const animalPoses = [
    AvatarPiece(
      id: poseAnimal,
      layer: 'pose',
      appliesTo: animal,
      textKey: 'animal.pose.01',
    ),
  ];

  static const skinColors = [
    'pele-clara-neutra',
    'pele-clara-rosada',
    'pele-media-dourada',
    'pele-media',
    'pele-escura',
    'pele-escura-profunda',
  ];

  static const hairColors = [
    'cabelo-preto',
    'cabelo-castanho-escuro',
    'cabelo-castanho',
    'cabelo-ruivo',
    'cabelo-loiro',
    'cabelo-grisalho',
    'cabelo-branco',
    'cabelo-coral',
    'cabelo-rosa',
  ];

  static const irisColors = [
    'iris-castanha',
    'iris-verde',
    'iris-azul',
    'iris-mel',
  ];

  static const clothesColors = [
    'roupa-turquesa',
    'roupa-verde',
    'roupa-petroleo',
    'roupa-ambar',
    'roupa-lavanda',
    'roupa-coral',
    'roupa-creme',
    'roupa-azul',
  ];

  static const unicolorColors = [
    'pelagem-branco',
    'pelagem-cinzento',
    'pelagem-preto',
    'pelagem-amarelo',
    'pelagem-laranja',
    'pelagem-castanho',
    'pelagem-castanho-claro',
    'pelagem-castanho-escuro',
  ];

  static const bicolorSeconds = [
    'pelagem-preto',
    'pelagem-castanho',
    'pelagem-bege',
  ];

  static const ageBands = ['crianca', 'jovem', 'adulto', 'pessoa-mais-velha'];

  static List<AvatarPiece> shapesFor(String species) =>
      species == cat ? catShapes : dogShapes;

  static String baseFor(String species) =>
      species == cat ? catBases.first.id : dogBases.first.id;

  static List<String> idsOf(List<AvatarPiece> pieces) => [
    for (final piece in pieces) piece.id,
  ];

  static bool hasId(List<AvatarPiece> pieces, String? id) =>
      id != null && pieces.any((piece) => piece.id == id);

  static bool hasColor(List<String> colors, String? id) =>
      id != null && colors.contains(id);
}
