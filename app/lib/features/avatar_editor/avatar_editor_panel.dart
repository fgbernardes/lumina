import 'package:flutter/material.dart';

import 'avatar_catalog.dart';
import 'avatar_editor_cards.dart';
import 'avatar_editor_controller.dart';
import 'avatar_editor_strings.dart';
import 'avatar_palette.dart';
import 'avatar_recipe.dart';

/// Escolhas da categoria aberta.
class AvatarEditorPanel extends StatelessWidget {
  const AvatarEditorPanel({
    super.key,
    required this.controller,
    required this.category,
  });

  final AvatarEditorController controller;
  final String category;

  @override
  Widget build(BuildContext context) {
    final recipe = controller.recipe;
    if (recipe is PersonAvatarRecipe) {
      return _person(context, recipe);
    }
    return _animal(context, recipe as AnimalAvatarRecipe);
  }

  void _personEdit(PersonAvatarRecipe Function(PersonAvatarRecipe) change) {
    controller.updatePerson(change);
  }

  void _animalEdit(AnimalAvatarRecipe Function(AnimalAvatarRecipe) change) {
    controller.updateAnimal(change);
  }

  Widget _person(BuildContext context, PersonAvatarRecipe recipe) {
    return switch (category) {
      'face' => _face(recipe),
      'skin' => _skin(recipe),
      'hair' => _hair(recipe),
      'beard' => _beard(recipe),
      'clothes' => _clothes(recipe),
      'shoes' => _shoes(recipe),
      'accessories' => _personAccessories(recipe),
      'mobility' => _mobility(recipe),
      _ => _body(recipe),
    };
  }

  Widget _body(PersonAvatarRecipe recipe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarEditorSection(
          title: AvatarEditorStrings.silhouette,
          children: [
            for (final piece in AvatarCatalog.bodies)
              _piece(
                id: piece.id,
                selected: recipe.layers.body == piece.id,
                icon: Icons.accessibility_new_rounded,
                onPressed: () => _personEdit((p) => p.withBody(piece.id)),
              ),
          ],
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.ageBand,
          children: [
            for (final band in AvatarAgeBand.values)
              _piece(
                id: band.wire,
                label: AvatarEditorStrings.piece(band.wire),
                selected: recipe.ageBand == band,
                icon: Icons.cake_outlined,
                onPressed: () => _personEdit((p) => p.withAgeBand(band)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _face(PersonAvatarRecipe recipe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarEditorSection(
          title: AvatarEditorStrings.face,
          children: [
            for (final piece in AvatarCatalog.faces)
              _piece(
                id: piece.id,
                selected: recipe.layers.face == piece.id,
                icon: Icons.face_rounded,
                onPressed: () => _personEdit((p) => p.withFace(piece.id)),
              ),
          ],
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.eyes,
          children: [
            for (final piece in AvatarCatalog.eyes)
              _piece(
                id: piece.id,
                selected: recipe.layers.eyes == piece.id,
                icon: Icons.visibility_rounded,
                onPressed: () => _personEdit((p) => p.withEyes(piece.id)),
              ),
          ],
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.eyebrows,
          children: [
            for (final piece in AvatarCatalog.eyebrows)
              _piece(
                id: piece.id,
                selected: recipe.layers.eyebrows == piece.id,
                icon: Icons.architecture_rounded,
                onPressed: () => _personEdit((p) => p.withEyebrows(piece.id)),
              ),
          ],
        ),
        _colorSection(
          title: AvatarEditorStrings.iris,
          colors: AvatarCatalog.irisColors,
          selected: recipe.colors.eyes,
          swatch: AvatarPalette.irisOf,
          onPick: (id) => _personEdit((p) => p.withIris(id)),
        ),
      ],
    );
  }

  Widget _skin(PersonAvatarRecipe recipe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _colorSection(
          title: AvatarEditorStrings.skinTone,
          colors: AvatarCatalog.skinColors,
          selected: recipe.colors.skin,
          swatch: AvatarPalette.skinOf,
          onPick: (id) => _personEdit((p) => p.withSkin(id)),
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.skinMarks,
          children: [
            _none(
              id: 'none-skin',
              label: AvatarEditorStrings.noneF,
              selected: recipe.layers.skinMarks == null,
              onPressed: () => _personEdit((p) => p.withSkinMarks(null)),
            ),
            for (final piece in AvatarCatalog.skinMarks)
              _piece(
                id: piece.id,
                selected: recipe.layers.skinMarks == piece.id,
                icon: Icons.blur_on_rounded,
                onPressed: () => _personEdit((p) => p.withSkinMarks(piece.id)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _hair(PersonAvatarRecipe recipe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarEditorSection(
          title: AvatarEditorStrings.hairStyle,
          children: [
            _none(
              id: 'none-hair',
              label: AvatarEditorStrings.noHair,
              selected: recipe.layers.hair == null,
              onPressed: () => _personEdit((p) => p.withHair(null)),
            ),
            for (final piece in AvatarCatalog.hairs)
              _piece(
                id: piece.id,
                selected: recipe.layers.hair == piece.id,
                icon: Icons.face_retouching_natural_rounded,
                onPressed: () => _personEdit((p) => p.withHair(piece.id)),
              ),
          ],
        ),
        _colorSection(
          title: AvatarEditorStrings.hairColor,
          colors: AvatarCatalog.hairColors,
          selected: recipe.colors.hair,
          swatch: AvatarPalette.hairOf,
          onPick: (id) => _personEdit((p) => p.withHairColor(id)),
        ),
      ],
    );
  }

  Widget _beard(PersonAvatarRecipe recipe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarEditorSection(
          title: AvatarEditorStrings.beardStyle,
          children: [
            _none(
              id: 'none-beard',
              label: AvatarEditorStrings.noneF,
              selected: recipe.layers.beard == null,
              onPressed: () => _personEdit((p) => p.withBeard(null)),
            ),
            for (final piece in AvatarCatalog.beards)
              _piece(
                id: piece.id,
                selected: recipe.layers.beard == piece.id,
                icon: Icons.mood_rounded,
                onPressed: () => _personEdit((p) => p.withBeard(piece.id)),
              ),
          ],
        ),
        if (recipe.layers.beard != null)
          _colorSection(
            title: AvatarEditorStrings.beardColor,
            colors: AvatarCatalog.hairColors,
            selected: recipe.colors.beard,
            swatch: AvatarPalette.hairOf,
            onPick: (id) => _personEdit((p) => p.withBeardColor(id)),
          ),
      ],
    );
  }

  Widget _clothes(PersonAvatarRecipe recipe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarEditorSection(
          title: AvatarEditorStrings.top,
          children: [
            for (final piece in AvatarCatalog.tops)
              _piece(
                id: piece.id,
                selected: recipe.layers.top == piece.id,
                icon: Icons.checkroom_rounded,
                onPressed: () => _personEdit((p) => p.withTop(piece.id)),
              ),
          ],
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.bottom,
          children: [
            for (final piece in AvatarCatalog.bottoms)
              _piece(
                id: piece.id,
                selected: recipe.layers.bottom == piece.id,
                icon: Icons.checkroom_outlined,
                onPressed: () => _personEdit((p) => p.withBottom(piece.id)),
              ),
          ],
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.outfit,
          children: [
            for (final piece in AvatarCatalog.outfits)
              _piece(
                id: piece.id,
                selected: recipe.layers.outfit == piece.id,
                icon: Icons.dry_cleaning_rounded,
                onPressed: () => _personEdit((p) => p.withOutfit(piece.id)),
              ),
          ],
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.outerwear,
          children: [
            _none(
              id: 'none-outerwear',
              label: AvatarEditorStrings.noneM,
              selected: recipe.layers.outerwear == null,
              onPressed: () => _personEdit((p) => p.withOuterwear(null)),
            ),
            for (final piece in AvatarCatalog.outerwear)
              _piece(
                id: piece.id,
                selected: recipe.layers.outerwear == piece.id,
                icon: Icons.layers_rounded,
                onPressed: () => _personEdit((p) => p.withOuterwear(piece.id)),
              ),
          ],
        ),
        if (recipe.layers.top != null)
          _colorSection(
            title: AvatarEditorStrings.topColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.top,
            swatch: AvatarPalette.clothesOf,
            prefix: 'top',
            onPick: (id) => _personEdit((p) => p.withClothesColor('top', id)),
          ),
        if (recipe.layers.bottom != null)
          _colorSection(
            title: AvatarEditorStrings.bottomColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.bottom,
            swatch: AvatarPalette.clothesOf,
            prefix: 'bottom',
            onPick: (id) =>
                _personEdit((p) => p.withClothesColor('bottom', id)),
          ),
        if (recipe.layers.outfit != null)
          _colorSection(
            title: AvatarEditorStrings.outfitColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.outfit,
            swatch: AvatarPalette.clothesOf,
            prefix: 'outfit',
            onPick: (id) =>
                _personEdit((p) => p.withClothesColor('outfit', id)),
          ),
        if (recipe.layers.outerwear != null)
          _colorSection(
            title: AvatarEditorStrings.outerColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.outerwear,
            swatch: AvatarPalette.clothesOf,
            prefix: 'outer',
            onPick: (id) =>
                _personEdit((p) => p.withClothesColor('outerwear', id)),
          ),
      ],
    );
  }

  Widget _shoes(PersonAvatarRecipe recipe) {
    return AvatarEditorSection(
      title: AvatarEditorStrings.shoes,
      children: [
        _none(
          id: 'none-shoes',
          label: AvatarEditorStrings.barefoot,
          selected: recipe.layers.shoes == null,
          onPressed: () => _personEdit((p) => p.withShoes(null)),
        ),
        for (final piece in AvatarCatalog.shoes)
          _piece(
            id: piece.id,
            selected: recipe.layers.shoes == piece.id,
            icon: Icons.hiking_rounded,
            onPressed: () => _personEdit((p) => p.withShoes(piece.id)),
          ),
      ],
    );
  }

  Widget _personAccessories(PersonAvatarRecipe recipe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarEditorSection(
          title: AvatarEditorStrings.glasses,
          children: [
            _none(
              id: 'none-glasses',
              label: AvatarEditorStrings.noneM,
              selected: recipe.layers.glasses == null,
              onPressed: () => _personEdit((p) => p.withGlasses(null)),
            ),
            for (final piece in AvatarCatalog.glasses)
              _piece(
                id: piece.id,
                selected: recipe.layers.glasses == piece.id,
                icon: Icons.visibility_rounded,
                onPressed: () => _personEdit((p) => p.withGlasses(piece.id)),
              ),
          ],
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.headwear,
          children: [
            _none(
              id: 'none-headwear',
              label: AvatarEditorStrings.noneF,
              selected: recipe.layers.headwear == null,
              onPressed: () => _personEdit((p) => p.withHeadwear(null)),
            ),
            for (final piece in AvatarCatalog.headwear)
              _piece(
                id: piece.id,
                selected: recipe.layers.headwear == piece.id,
                icon: Icons.face_6_rounded,
                onPressed: () => _personEdit((p) => p.withHeadwear(piece.id)),
              ),
          ],
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.extras,
          children: [
            _none(
              id: 'none-extras',
              label: AvatarEditorStrings.noneM,
              selected: recipe.accessories.isEmpty,
              onPressed: () => _personEdit((p) => p.withoutAccessories()),
            ),
            for (final piece in AvatarCatalog.accessories)
              _piece(
                id: piece.id,
                selected: recipe.accessories.contains(piece.id),
                icon: Icons.diamond_rounded,
                onPressed: () => _personEdit(
                  (p) => p.withAccessory(
                    piece.id,
                    selected: !p.accessories.contains(piece.id),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _mobility(PersonAvatarRecipe recipe) {
    final chair = recipe.supports.contains(AvatarCatalog.wheelchairId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarEditorSection(
          title: AvatarEditorStrings.pose,
          children: [
            _piece(
              id: AvatarCatalog.poseStanding,
              selected: recipe.layers.pose == AvatarCatalog.poseStanding,
              icon: Icons.boy_rounded,
              enabled: !chair,
              disabledReason: AvatarEditorStrings.standingNeeds,
              onPressed: () =>
                  _personEdit((p) => p.withPose(AvatarCatalog.poseStanding)),
            ),
            _piece(
              id: AvatarCatalog.poseSeated,
              selected: recipe.layers.pose == AvatarCatalog.poseSeated,
              icon: Icons.event_seat_rounded,
              onPressed: () =>
                  _personEdit((p) => p.withPose(AvatarCatalog.poseSeated)),
            ),
          ],
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.supports,
          children: [
            _none(
              id: 'none-supports',
              label: AvatarEditorStrings.noneM,
              selected: recipe.supports.isEmpty,
              onPressed: () => _personEdit((p) => p.withoutSupports()),
            ),
            for (final piece in AvatarCatalog.supports)
              _piece(
                id: piece.id,
                selected: recipe.supports.contains(piece.id),
                icon: Icons.accessible_rounded,
                onPressed: () => _personEdit(
                  (p) => p.withSupport(
                    piece.id,
                    selected: !p.supports.contains(piece.id),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _animal(BuildContext context, AnimalAvatarRecipe recipe) {
    return switch (category) {
      'shape' => _shape(recipe),
      'coat' => _coat(recipe),
      'eyes' => _animalEyes(recipe),
      'accessories' => _animalAccessories(recipe),
      _ => _species(recipe),
    };
  }

  Widget _species(AnimalAvatarRecipe recipe) {
    return AvatarEditorSection(
      title: AvatarEditorStrings.species,
      children: [
        _piece(
          id: AvatarCatalog.dog,
          label: AvatarEditorStrings.dog,
          selected: recipe.species == AvatarCatalog.dog,
          icon: Icons.pets_rounded,
          onPressed: () => _animalEdit((a) => a.withSpecies(AvatarCatalog.dog)),
        ),
        _piece(
          id: AvatarCatalog.cat,
          label: AvatarEditorStrings.cat,
          selected: recipe.species == AvatarCatalog.cat,
          icon: Icons.pets_rounded,
          onPressed: () => _animalEdit((a) => a.withSpecies(AvatarCatalog.cat)),
        ),
      ],
    );
  }

  Widget _shape(AnimalAvatarRecipe recipe) {
    final base = AvatarCatalog.baseFor(recipe.species);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${AvatarEditorStrings.baseCaption}: ${AvatarEditorStrings.piece(base)}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        AvatarEditorSection(
          title: AvatarEditorStrings.shape,
          children: [
            for (final piece in AvatarCatalog.shapesFor(recipe.species))
              _piece(
                id: piece.id,
                selected: recipe.layers.shape == piece.id,
                icon: Icons.pets_rounded,
                onPressed: () => _animalEdit((a) => a.withShape(piece.id)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _coat(AnimalAvatarRecipe recipe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarEditorSection(
          title: AvatarEditorStrings.coatKind,
          children: [
            _piece(
              id: 'coat-unicolor',
              label: AvatarEditorStrings.coatUni,
              selected: recipe.coat.kind == 'unicolor',
              icon: Icons.circle_rounded,
              onPressed: () => _animalEdit((a) => a.withCoatKind('unicolor')),
            ),
            _piece(
              id: 'coat-bicolor',
              label: AvatarEditorStrings.coatBi,
              selected: recipe.coat.kind == 'bicolor',
              icon: Icons.contrast_rounded,
              onPressed: () => _animalEdit((a) => a.withCoatKind('bicolor')),
            ),
            _piece(
              id: 'coat-tricolor',
              label: AvatarEditorStrings.coatTri,
              selected: recipe.coat.kind == 'tricolor',
              icon: Icons.palette_rounded,
              onPressed: () => _animalEdit((a) => a.withCoatKind('tricolor')),
            ),
          ],
        ),
        _coatColors(recipe),
      ],
    );
  }

  Widget _coatColors(AnimalAvatarRecipe recipe) {
    if (recipe.coat.kind == 'bicolor') {
      final second = recipe.coat.colors.length > 1
          ? recipe.coat.colors[1]
          : null;
      return AvatarEditorSection(
        title: AvatarEditorStrings.coatColor,
        children: [
          for (final id in AvatarCatalog.bicolorSeconds)
            _piece(
              id: 'bicolor-$id',
              label: AvatarEditorStrings.coatPair(id),
              selected: second == id,
              color: AvatarPalette.coatOf(id),
              onPressed: () =>
                  _animalEdit((a) => a.withCoat(AvatarCoat.bicolor(id))),
            ),
        ],
      );
    }
    if (recipe.coat.kind == 'tricolor') {
      const pairs = [
        ('pelagem-preto', 'pelagem-castanho'),
        ('pelagem-preto', 'pelagem-bege'),
        ('pelagem-castanho', 'pelagem-bege'),
      ];
      return AvatarEditorSection(
        title: AvatarEditorStrings.coatColor,
        children: [
          for (final pair in pairs)
            _piece(
              id: 'tricolor-${pair.$1}-${pair.$2}',
              label: AvatarEditorStrings.coatTrio(pair.$1, pair.$2),
              selected:
                  recipe.coat.colors.contains(pair.$1) &&
                  recipe.coat.colors.contains(pair.$2),
              color: AvatarPalette.coatOf(pair.$1),
              onPressed: () => _animalEdit(
                (a) => a.withCoat(AvatarCoat.tricolor(pair.$1, pair.$2)),
              ),
            ),
        ],
      );
    }
    return AvatarEditorSection(
      title: AvatarEditorStrings.coatColor,
      children: [
        for (final id in AvatarCatalog.unicolorColors)
          _piece(
            id: id,
            label: AvatarEditorStrings.piece(id),
            selected:
                recipe.coat.colors.length == 1 &&
                recipe.coat.colors.first == id,
            color: AvatarPalette.coatOf(id),
            onPressed: () =>
                _animalEdit((a) => a.withCoat(AvatarCoat.unicolor(id))),
          ),
      ],
    );
  }

  Widget _animalEyes(AnimalAvatarRecipe recipe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarEditorSection(
          title: AvatarEditorStrings.eyes,
          children: [
            for (final piece in AvatarCatalog.animalEyes)
              _piece(
                id: piece.id,
                selected: recipe.layers.eyes == piece.id,
                icon: Icons.visibility_rounded,
                onPressed: () => _animalEdit((a) => a.withEyes(piece.id)),
              ),
          ],
        ),
        _colorSection(
          title: AvatarEditorStrings.iris,
          colors: AvatarCatalog.irisColors,
          selected: recipe.colors.eyes,
          swatch: AvatarPalette.irisOf,
          prefix: 'animal-eye',
          onPick: (id) => _animalEdit((a) => a.withEyeColor(id)),
        ),
      ],
    );
  }

  Widget _animalAccessories(AnimalAvatarRecipe recipe) {
    final canMedal =
        recipe.layers.collar != null || recipe.layers.harness != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarEditorSection(
          title: AvatarEditorStrings.collar,
          children: [
            _none(
              id: 'none-collar',
              label: AvatarEditorStrings.noneF,
              selected: recipe.layers.collar == null,
              onPressed: () => _animalEdit((a) => a.withCollar(null)),
            ),
            for (final piece in AvatarCatalog.collars)
              _piece(
                id: piece.id,
                selected: recipe.layers.collar == piece.id,
                icon: Icons.radio_button_unchecked_rounded,
                onPressed: () => _animalEdit((a) => a.withCollar(piece.id)),
              ),
          ],
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.harness,
          children: [
            _none(
              id: 'none-harness',
              label: AvatarEditorStrings.noneM,
              selected: recipe.layers.harness == null,
              onPressed: () => _animalEdit((a) => a.withHarness(null)),
            ),
            for (final piece in AvatarCatalog.harnesses)
              _piece(
                id: piece.id,
                selected: recipe.layers.harness == piece.id,
                icon: Icons.checkroom_rounded,
                onPressed: () => _animalEdit((a) => a.withHarness(piece.id)),
              ),
          ],
        ),
        AvatarEditorSection(
          title: AvatarEditorStrings.medal,
          children: [
            _none(
              id: 'none-medal',
              label: AvatarEditorStrings.noneF,
              selected: recipe.layers.medal == null,
              onPressed: () => _animalEdit((a) => a.withMedal(null)),
            ),
            for (final piece in AvatarCatalog.medals)
              _piece(
                id: piece.id,
                selected: recipe.layers.medal == piece.id,
                icon: Icons.military_tech_rounded,
                enabled: canMedal,
                disabledReason: AvatarEditorStrings.medalNeeds,
                onPressed: () => _animalEdit((a) => a.withMedal(piece.id)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _colorSection({
    required String title,
    required List<String> colors,
    required String? selected,
    required Color Function(String? id) swatch,
    required ValueChanged<String> onPick,
    String prefix = 'color',
  }) {
    return AvatarEditorSection(
      title: title,
      children: [
        for (final id in colors)
          _piece(
            id: '$prefix-$id',
            label: AvatarEditorStrings.piece(id),
            selected: selected == id,
            color: swatch(id),
            onPressed: () => onPick(id),
          ),
      ],
    );
  }

  Widget _piece({
    required String id,
    required bool selected,
    required VoidCallback onPressed,
    String? label,
    IconData icon = Icons.interests_rounded,
    Color? color,
    bool enabled = true,
    String? disabledReason,
  }) {
    return AvatarChoiceCard(
      key: ValueKey('avatar-editor-option-$id'),
      label: label ?? AvatarEditorStrings.piece(id),
      selected: selected,
      onPressed: onPressed,
      icon: icon,
      color: color,
      enabled: enabled,
      disabledReason: disabledReason,
    );
  }

  Widget _none({
    required String id,
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    return _piece(
      id: id,
      label: label,
      selected: selected,
      icon: Icons.block_rounded,
      onPressed: onPressed,
    );
  }
}
