import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/features/avatar_editor/avatar_catalog.dart';
import 'package:lumina/features/avatar_editor/avatar_defaults.dart';
import 'package:lumina/features/avatar_editor/avatar_recipe.dart';
import 'package:lumina/features/avatar_editor/avatar_validation.dart';

void main() {
  test('a receita de pessoa faz a ida e volta do JSON', () {
    final recipe = _samplePerson();
    final json = recipe.toJson();
    final decoded = decodeAvatarRecipe(json);
    expect(decoded.warnings, isEmpty);
    expect(decoded.recipe, recipe);
    expect(AvatarRecipe.fromJson(json), recipe);
    expect(normalizeAvatarRecipe(recipe).recipe, same(recipe));
  });

  test('a receita de animal faz a ida e volta do JSON', () {
    final recipe = _sampleAnimal();
    final decoded = decodeAvatarRecipe(recipe.toJson());
    expect(decoded.warnings, isEmpty);
    expect(decoded.recipe, recipe);
  });

  test('o mesmo identificador dá sempre a mesma pessoa', () {
    expect(defaultPersonAvatar(' Ana '), defaultPersonAvatar('ana'));
    expect(defaultPersonAvatar(null), defaultPersonAvatar('  '));
    final person = defaultPersonAvatar('ana');
    expect(person.layers.beard, isNull);
    expect(person.layers.glasses, isNull);
    expect(person.layers.headwear, isNull);
    expect(person.layers.outerwear, isNull);
    expect(person.layers.outfit, isNull);
    expect(person.layers.skinMarks, isNull);
    expect(person.layers.top, isNotNull);
    expect(person.layers.bottom, isNotNull);
    expect(person.accessories, isEmpty);
    expect(person.supports, isEmpty);
  });

  test('trocar a camisola mantém cabelo, óculos, pele e acessórios', () {
    final person = _samplePerson()
        .withHair('avatar-cabelo-05')
        .withGlasses('avatar-oculos-01')
        .withAccessory('avatar-acessorio-01', selected: true);
    final changed = person.withTop('avatar-roupa-superior-03');
    expect(changed.layers.top, 'avatar-roupa-superior-03');
    expect(changed.layers.hair, person.layers.hair);
    expect(changed.layers.glasses, person.layers.glasses);
    expect(changed.colors.skin, person.colors.skin);
    expect(changed.accessories, person.accessories);
    expect(changed.layers.bottom, person.layers.bottom);
  });

  test('o conjunto substitui a roupa de cima e de baixo, e volta atrás', () {
    final person = _samplePerson();
    final outfit = person.withOutfit('avatar-conjunto-01');
    expect(outfit.layers.outfit, 'avatar-conjunto-01');
    expect(outfit.layers.top, isNull);
    expect(outfit.layers.bottom, isNull);
    expect(outfit.colors.outfit, isNotNull);
    expect(outfit.layers.hair, person.layers.hair);

    final separates = outfit.withTop('avatar-roupa-superior-01');
    expect(separates.layers.outfit, isNull);
    expect(separates.layers.top, 'avatar-roupa-superior-01');
    expect(separates.layers.bottom, isNotNull);
    expect(separates.layers.hair, person.layers.hair);
  });

  test('a cadeira de rodas obriga a pose sentada', () {
    final sitting = _samplePerson().withSupport(
      AvatarCatalog.wheelchairId,
      selected: true,
    );
    expect(sitting.supports, contains(AvatarCatalog.wheelchairId));
    expect(sitting.layers.pose, AvatarCatalog.poseSeated);
    expect(sitting.withPose(AvatarCatalog.poseStanding), sitting);

    final json = sitting.toJson();
    (json['layers'] as Map)['pose'] = AvatarCatalog.poseStanding;
    final decoded = decodeAvatarRecipe(json);
    expect(
      (decoded.recipe as PersonAvatarRecipe).layers.pose,
      AvatarCatalog.poseSeated,
    );
    expect(
      decoded.warnings.map((warning) => warning.code),
      contains('pose.wheelchair'),
    );
  });

  test('um id desconhecido usa a peça por defeito e avisa', () {
    final json = _samplePerson().toJson();
    (json['layers'] as Map)['hair'] = 'nao-existe';
    (json['layers'] as Map)['glasses'] = 'avatar-oculos-01';
    final decoded = decodeAvatarRecipe(json);
    final person = decoded.recipe as PersonAvatarRecipe;
    expect(person.layers.hair, AvatarCatalog.hairs.first.id);
    expect(person.colors.hair, 'cabelo-castanho');
    expect(person.layers.glasses, 'avatar-oculos-01');
    expect(person.colors.skin, 'pele-media-dourada');
    expect(person.colors.shoes, 'roupa-turquesa');
    expect(
      decoded.warnings.map((warning) => warning.code),
      contains('hair.unknown'),
    );

    final bald = decodeAvatarRecipe(_samplePerson().withHair(null).toJson());
    expect((bald.recipe as PersonAvatarRecipe).layers.hair, isNull);
    expect(bald.warnings, isEmpty);
  });

  test('a medalha só fica com coleira ou peitoral', () {
    final animal = _sampleAnimal();
    expect(animal.withMedal(AvatarCatalog.medalId), animal);

    final withCollar = animal.withCollar(AvatarCatalog.collarId);
    final withMedal = withCollar.withMedal(AvatarCatalog.medalId);
    expect(withMedal.layers.medal, AvatarCatalog.medalId);
    expect(withMedal.layers.collar, AvatarCatalog.collarId);

    final removed = withMedal.withCollar(null);
    expect(removed.layers.collar, isNull);
    expect(removed.layers.medal, isNull);

    final json = withMedal.toJson();
    (json['layers'] as Map)['collar'] = null;
    (json['layers'] as Map)['harness'] = null;
    final decoded = decodeAvatarRecipe(json);
    expect((decoded.recipe as AnimalAvatarRecipe).layers.medal, isNull);
    expect(
      decoded.warnings.map((warning) => warning.code),
      contains('medal.needsHolder'),
    );
  });

  test('trocar a pelagem mantém a forma e a coleira', () {
    final animal = _sampleAnimal()
        .withShape('animal-cao-forma-03')
        .withCollar(AvatarCatalog.collarId);
    final coated = animal.withCoat(AvatarCoat.unicolor('pelagem-preto'));
    expect(coated.coat.kind, 'unicolor');
    expect(coated.coat.colors, ['pelagem-preto']);
    expect(coated.coat.maskId, isNull);
    expect(coated.layers.shape, animal.layers.shape);
    expect(coated.layers.collar, animal.layers.collar);
  });

  test('pelagem bicolor e tricolor seguem as cores e a máscara', () {
    final bi = AvatarCoat.bicolor('pelagem-bege');
    expect(bi.colors, ['pelagem-branco', 'pelagem-bege']);
    expect(bi.maskId, AvatarCatalog.maskBicolor);

    final tri = AvatarCoat.tricolor('pelagem-bege', 'pelagem-preto');
    expect(tri.colors, ['pelagem-branco', 'pelagem-preto', 'pelagem-bege']);
    expect(tri.maskId, AvatarCatalog.maskTricolor);

    final json = _sampleAnimal().toJson();
    json['coat'] = {
      'kind': 'bicolor',
      'colors': ['pelagem-cinzento', 'pelagem-amarelo'],
      'maskId': null,
    };
    final decoded = decodeAvatarRecipe(json);
    final coat = (decoded.recipe as AnimalAvatarRecipe).coat;
    expect(coat.kind, 'bicolor');
    expect(coat.colors.first, 'pelagem-branco');
    expect(AvatarCatalog.bicolorSeconds, contains(coat.colors[1]));
    expect(coat.maskId, AvatarCatalog.maskBicolor);
    expect(decoded.warnings, isNotEmpty);
  });

  test('uma forma de outra espécie volta à forma dessa espécie', () {
    final json = _sampleAnimal().withSpecies(AvatarCatalog.cat).toJson();
    (json['layers'] as Map)['shape'] = 'animal-cao-forma-03';
    (json['layers'] as Map)['base'] = 'animal-cao-base';
    final decoded = decodeAvatarRecipe(json);
    final animal = decoded.recipe as AnimalAvatarRecipe;
    expect(animal.species, AvatarCatalog.cat);
    expect(animal.layers.base, 'animal-gato-base');
    expect(animal.layers.shape, startsWith('animal-gato-forma'));
    expect(animal.layers.collar, 'animal-coleira-01');
    expect(
      decoded.warnings.map((warning) => warning.code),
      contains('shape.species'),
    );
  });

  test('calçado, óculos, acessórios e coleira guardam a cor', () {
    final person = _samplePerson()
        .withGlasses('avatar-oculos-01')
        .withClothesColor('glasses', 'roupa-azul')
        .withHeadwear('avatar-cabeca-03')
        .withClothesColor('headwear', 'roupa-ambar')
        .withShoes('avatar-calcado-02')
        .withClothesColor('shoes', 'roupa-coral')
        .withAccessory('avatar-acessorio-01', selected: true)
        .withClothesColor('avatar-acessorio-01', 'roupa-lavanda');
    final again =
        decodeAvatarRecipe(person.toJson()).recipe as PersonAvatarRecipe;
    expect(again.colors.glasses, 'roupa-azul');
    expect(again.colors.headwear, 'roupa-ambar');
    expect(again.colors.shoes, 'roupa-coral');
    expect(
      again.colors.accessoryColors['avatar-acessorio-01'],
      'roupa-lavanda',
    );
    expect(again.withGlasses(null).colors.glasses, isNull);

    final animal = _sampleAnimal().withGearColor('collar', 'roupa-lavanda');
    final animalAgain =
        decodeAvatarRecipe(animal.toJson()).recipe as AnimalAvatarRecipe;
    expect(animalAgain.colors.collar, 'roupa-lavanda');
    expect(animalAgain.colors.medal, 'roupa-turquesa');
    expect(animalAgain.withHarness(null).colors.harness, isNull);
  });
}

PersonAvatarRecipe _samplePerson() {
  return PersonAvatarRecipe(
    ageBand: AvatarAgeBand.adulto,
    layers: const PersonLayers(
      body: 'avatar-corpo-01',
      face: 'avatar-rosto-01',
      skinMarks: null,
      eyes: 'avatar-olhos-01',
      eyebrows: 'avatar-sobrancelhas-01',
      hair: 'avatar-cabelo-01',
      beard: null,
      glasses: null,
      headwear: null,
      top: 'avatar-roupa-superior-02',
      bottom: 'avatar-roupa-inferior-01',
      outfit: null,
      outerwear: null,
      shoes: 'avatar-calcado-01',
      expression: 'avatar-expressao-01',
      pose: 'avatar-pose-01',
      animation: null,
    ),
    colors: const PersonColors(
      skin: 'pele-media-dourada',
      hair: 'cabelo-castanho',
      beard: null,
      eyes: 'iris-castanha',
      top: 'roupa-turquesa',
      bottom: 'roupa-petroleo',
      outfit: null,
      outerwear: null,
      shoes: 'roupa-turquesa',
    ),
  );
}

AnimalAvatarRecipe _sampleAnimal() {
  return AnimalAvatarRecipe(
    species: AvatarCatalog.dog,
    layers: const AnimalLayers(
      base: 'animal-cao-base',
      shape: 'animal-cao-forma-01',
      eyes: 'animal-olhos-01',
      collar: 'animal-coleira-01',
      harness: null,
      medal: 'animal-medalha-01',
      expression: 'animal-expressao-01',
      pose: 'animal-pose-01',
      animation: null,
    ),
    coat: AvatarCoat.bicolor('pelagem-preto'),
    colors: const AnimalColors(
      eyes: 'iris-castanha',
      collar: 'roupa-turquesa',
      medal: 'roupa-turquesa',
    ),
  );
}
