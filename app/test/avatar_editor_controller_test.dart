import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/features/avatar_editor/avatar_catalog.dart';
import 'package:lumina/features/avatar_editor/avatar_defaults.dart';
import 'package:lumina/features/avatar_editor/avatar_editor_controller.dart';
import 'package:lumina/features/avatar_editor/avatar_recipe.dart';

void main() {
  test('Surpreende-me mantém identidade, pele, apoios e vista', () {
    final initial = defaultPersonAvatar('mira')
        .withAgeBand(AvatarAgeBand.crianca)
        .withSkin('pele-escura')
        .withSkinMarks('avatar-pele-marca-01')
        .withSupport(AvatarCatalog.wheelchairId, selected: true)
        .withBeard('avatar-barba-01')
        .withHeadwear('avatar-cabeca-01');
    final controller = AvatarEditorController(
      initial: initial,
      random: Random(7),
    );

    controller.surprise();
    final next = controller.recipe as PersonAvatarRecipe;

    expect(next.type, initial.type);
    expect(next.ageBand, initial.ageBand);
    expect(next.colors.skin, initial.colors.skin);
    expect(next.layers.skinMarks, initial.layers.skinMarks);
    expect(next.supports, initial.supports);
    expect(next.layers.pose, AvatarCatalog.poseSeated);
    expect(next.layers.body, initial.layers.body);
    expect(next.layers.face, initial.layers.face);
    expect(next.layers.eyes, initial.layers.eyes);
    expect(next.layers.eyebrows, initial.layers.eyebrows);
    expect(next.colors.eyes, initial.colors.eyes);
    expect(next.layers.beard, initial.layers.beard);
    expect(next.colors.beard, initial.colors.beard);
    expect(next.layers.headwear, initial.layers.headwear);
    expect(next.layers.outerwear, initial.layers.outerwear);
    expect(next.preferredView, initial.preferredView);
    expect(controller.canUndo, isTrue);

    controller.undo();
    expect(controller.recipe, initial);
    expect(controller.canUndo, isFalse);
  });

  test('Surpreende-me num animal mantém espécie, forma e pelagem', () {
    final initial = defaultAnimalAvatar(
      'luna',
      species: AvatarCatalog.cat,
    ).withShape('animal-gato-forma-02').withEyeColor('iris-verde');
    final controller = AvatarEditorController(
      initial: initial,
      random: Random(3),
    );

    controller.surprise();
    final next = controller.recipe as AnimalAvatarRecipe;
    expect(next.species, initial.species);
    expect(next.layers.base, initial.layers.base);
    expect(next.layers.shape, initial.layers.shape);
    expect(next.coat, initial.coat);
    expect(next.colors.eyes, initial.colors.eyes);
    expect(next.layers.eyes, initial.layers.eyes);

    controller.undo();
    expect(controller.recipe, initial);
  });

  test('Desfazer repõe vários passos, com cores e apoios', () {
    final initial = defaultPersonAvatar('nuno');
    final controller = AvatarEditorController(initial: initial);
    final originalColor = initial.colors.hair;
    final nextColor = originalColor == 'cabelo-preto'
        ? 'cabelo-branco'
        : 'cabelo-preto';

    controller.updatePerson((person) => person.withHair('avatar-cabelo-06'));
    controller.updatePerson((person) => person.withHairColor(nextColor));
    controller.updatePerson(
      (person) => person.withSupport('avatar-apoio-bengala-01', selected: true),
    );
    controller.setView(AvatarView.corpoInteiro);

    expect(
      (controller.recipe as PersonAvatarRecipe).preferredView,
      AvatarView.corpoInteiro,
    );

    controller.undo();
    var current = controller.recipe as PersonAvatarRecipe;
    expect(current.preferredView, AvatarView.retrato);
    expect(current.layers.hair, 'avatar-cabelo-06');
    expect(current.colors.hair, nextColor);
    expect(current.supports, ['avatar-apoio-bengala-01']);

    controller.undo();
    current = controller.recipe as PersonAvatarRecipe;
    expect(current.layers.hair, 'avatar-cabelo-06');
    expect(current.colors.hair, nextColor);
    expect(current.supports, isEmpty);

    controller.undo();
    current = controller.recipe as PersonAvatarRecipe;
    expect(current.layers.hair, 'avatar-cabelo-06');
    expect(current.colors.hair, originalColor);

    controller.undo();
    expect(controller.recipe, initial);
    expect(controller.canUndo, isFalse);

    controller.undo();
    expect(controller.recipe, initial);
  });

  test('guardar sucesso, falha e uma segunda chamada enquanto grava', () async {
    final controller = AvatarEditorController(
      initial: defaultPersonAvatar('eva'),
      isNew: true,
    );
    var calls = 0;
    var release = false;

    final first = controller.save((recipe) async {
      calls += 1;
      while (!release) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    });
    final second = controller.save((recipe) async {
      calls += 1;
    });
    expect(controller.phase, AvatarEditorSavePhase.saving);
    release = true;
    await first;
    await second;
    expect(calls, 1);
    expect(controller.phase, AvatarEditorSavePhase.success);
    expect(controller.isDirty, isFalse);

    controller.updatePerson((person) => person.withShoes('avatar-calcado-02'));
    expect(controller.isDirty, isTrue);
    await controller.save((recipe) async {
      throw StateError('falhou');
    });
    expect(controller.phase, AvatarEditorSavePhase.error);
    expect(
      (controller.recipe as PersonAvatarRecipe).layers.shoes,
      'avatar-calcado-02',
    );
    expect(controller.isDirty, isTrue);
  });
}
