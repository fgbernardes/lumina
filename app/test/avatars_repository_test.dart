import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/avatars_repository.dart';
import 'package:lumina/domain/models/avatar_defaults.dart';
import 'package:lumina/domain/models/avatar_recipe.dart';

void main() {
  test('lê uma pessoa e um animal', () {
    final person = defaultPersonAvatar('u1');
    final read = avatarFromRow({
      'id': 'a',
      'owner_id': 'u1',
      'name': null,
      'recipe': person.toJson(),
    });
    expect((read.id, read.ownerId, read.name), ('a', 'u1', null));
    expect(read.isPerson, isTrue);
    expect(read.recipe, person);

    final cat = defaultAnimalAvatar('Tareco', species: 'gato');
    final pet = avatarFromRow({
      'id': 'b',
      'owner_id': 'u1',
      'name': 'Tareco',
      'recipe': cat.toJson(),
    });
    expect((pet.name, pet.isPerson), ('Tareco', false));
    expect(pet.recipe, cat);
  });

  test('uma receita com peças que não conhece abre na mesma', () {
    final json = defaultPersonAvatar('u1').toJson();
    final read = avatarFromRow({
      'id': 'a',
      'owner_id': 'u1',
      'name': null,
      'recipe': {
        ...json,
        'layers': {
          ...json['layers']! as Map<String, Object?>,
          'hair': 'avatar-cabelo-99',
        },
      },
    });
    expect((read.recipe as PersonAvatarRecipe).layers.top, isNotNull);
  });
}
