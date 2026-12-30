import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../domain/models/avatar_access.dart';
import '../../domain/models/avatar_catalog.dart';
import 'avatar_editor_cards.dart';
import 'avatar_editor_controller.dart';
import 'avatar_editor_strings.dart';
import 'avatar_premium_scope.dart';
import '../../shared/avatars/avatar_palette.dart';
import '../../domain/models/avatar_recipe.dart';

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
    final scope = AvatarPremiumScope.maybeOf(context);
    controller.access = scope?.access ?? const AvatarAccess();
    controller.initialSaved = scope?.initialSaved ?? true;
    final t = AppLocalizations.of(context);
    final choices = _AvatarEditorChoices(
      controller: controller,
      category: category,
      s: AvatarEditorStrings.of(context),
    );
    if (scope == null || !scope.access.incomplete) return choices;
    return Column(
      children: [
        Text(t.errorGeneric),
        TextButton(onPressed: scope.retry, child: Text(t.retry)),
        choices,
      ],
    );
  }
}

class _AvatarEditorChoices extends StatelessWidget {
  const _AvatarEditorChoices({
    required this.controller,
    required this.category,
    required this.s,
  });

  final AvatarEditorController controller;
  final String category;
  final AvatarEditorStrings s;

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
          title: s.silhouette,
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
          title: s.ageBand,
          children: [
            for (final band in AvatarAgeBand.values)
              _piece(
                id: band.wire,
                label: s.piece(band.wire),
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
          title: s.face,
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
          title: s.eyes,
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
          title: s.eyebrows,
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
          title: s.iris,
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
          title: s.skinTone,
          colors: AvatarCatalog.skinColors,
          selected: recipe.colors.skin,
          swatch: AvatarPalette.skinOf,
          onPick: (id) => _personEdit((p) => p.withSkin(id)),
        ),
        AvatarEditorSection(
          title: s.skinMarks,
          children: [
            _none(
              id: 'none-skin',
              label: s.noneF,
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
          title: s.hairStyle,
          children: [
            _none(
              id: 'none-hair',
              label: s.noHair,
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
          title: s.hairColor,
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
          title: s.beardStyle,
          children: [
            _none(
              id: 'none-beard',
              label: s.noneF,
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
            title: s.beardColor,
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
          title: s.top,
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
          title: s.bottom,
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
          title: s.outfit,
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
          title: s.outerwear,
          children: [
            _none(
              id: 'none-outerwear',
              label: s.noneM,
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
            title: s.topColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.top,
            swatch: AvatarPalette.clothesOf,
            prefix: 'top',
            onPick: (id) => _personEdit((p) => p.withClothesColor('top', id)),
          ),
        if (recipe.layers.bottom != null)
          _colorSection(
            title: s.bottomColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.bottom,
            swatch: AvatarPalette.clothesOf,
            prefix: 'bottom',
            onPick: (id) =>
                _personEdit((p) => p.withClothesColor('bottom', id)),
          ),
        if (recipe.layers.outfit != null)
          _colorSection(
            title: s.outfitColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.outfit,
            swatch: AvatarPalette.clothesOf,
            prefix: 'outfit',
            onPick: (id) =>
                _personEdit((p) => p.withClothesColor('outfit', id)),
          ),
        if (recipe.layers.outerwear != null)
          _colorSection(
            title: s.outerColor,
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
    final section = AvatarEditorSection(
      title: s.shoes,
      children: [
        _none(
          id: 'none-shoes',
          label: s.barefoot,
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
    if (recipe.layers.shoes == null) return section;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        section,
        _colorSection(
          title: s.shoesColor,
          colors: AvatarCatalog.clothesColors,
          selected: recipe.colors.shoes,
          swatch: AvatarPalette.clothesOf,
          prefix: 'shoes',
          onPick: (id) => _personEdit((p) => p.withClothesColor('shoes', id)),
        ),
      ],
    );
  }

  Widget _personAccessories(PersonAvatarRecipe recipe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarEditorSection(
          title: s.glasses,
          children: [
            _none(
              id: 'none-glasses',
              label: s.noneM,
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
        if (recipe.layers.glasses != null)
          _colorSection(
            title: s.glassesColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.glasses,
            swatch: AvatarPalette.clothesOf,
            prefix: 'glasses',
            onPick: (id) =>
                _personEdit((p) => p.withClothesColor('glasses', id)),
          ),
        AvatarEditorSection(
          title: s.headwear,
          children: [
            _none(
              id: 'none-headwear',
              label: s.noneF,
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
        if (recipe.layers.headwear != null)
          _colorSection(
            title: s.headwearColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.headwear,
            swatch: AvatarPalette.clothesOf,
            prefix: 'headwear',
            onPick: (id) =>
                _personEdit((p) => p.withClothesColor('headwear', id)),
          ),
        AvatarEditorSection(
          title: s.extras,
          children: [
            _none(
              id: 'none-extras',
              label: s.noneM,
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
        for (final id in recipe.accessories)
          _colorSection(
            title: s.pieceColor(s.piece(id)),
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.accessoryColors[id],
            swatch: AvatarPalette.clothesOf,
            prefix: 'extra-$id',
            onPick: (colorId) =>
                _personEdit((p) => p.withClothesColor(id, colorId)),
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
          title: s.pose,
          children: [
            _piece(
              id: AvatarCatalog.poseStanding,
              selected: recipe.layers.pose == AvatarCatalog.poseStanding,
              icon: Icons.boy_rounded,
              enabled: !chair,
              disabledReason: s.standingNeeds,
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
          title: s.supports,
          children: [
            _none(
              id: 'none-supports',
              label: s.noneM,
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
      title: s.species,
      children: [
        _piece(
          id: AvatarCatalog.dog,
          label: s.dog,
          selected: recipe.species == AvatarCatalog.dog,
          icon: Icons.pets_rounded,
          onPressed: () => _animalEdit((a) => a.withSpecies(AvatarCatalog.dog)),
        ),
        _piece(
          id: AvatarCatalog.cat,
          label: s.cat,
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
          '${s.baseCaption}: ${s.piece(base)}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        AvatarEditorSection(
          title: s.shape,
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
          title: s.coatKind,
          children: [
            _piece(
              id: 'coat-unicolor',
              values: AvatarAccess.values(
                recipe.withCoatKind('unicolor').coat.toJson(),
              ),
              label: s.coatUni,
              selected: recipe.coat.kind == 'unicolor',
              icon: Icons.circle_rounded,
              onPressed: () => _animalEdit((a) => a.withCoatKind('unicolor')),
            ),
            _piece(
              id: 'coat-bicolor',
              values: AvatarAccess.values(
                recipe.withCoatKind('bicolor').coat.toJson(),
              ),
              label: s.coatBi,
              selected: recipe.coat.kind == 'bicolor',
              icon: Icons.contrast_rounded,
              onPressed: () => _animalEdit((a) => a.withCoatKind('bicolor')),
            ),
            _piece(
              id: 'coat-tricolor',
              values: AvatarAccess.values(
                recipe.withCoatKind('tricolor').coat.toJson(),
              ),
              label: s.coatTri,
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
        title: s.coatColor,
        children: [
          for (final id in AvatarCatalog.bicolorSeconds)
            _piece(
              id: 'bicolor-$id',
              values: [id],
              label: s.coatPair(id),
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
        title: s.coatColor,
        children: [
          for (final pair in pairs)
            _piece(
              id: 'tricolor-${pair.$1}-${pair.$2}',
              values: [pair.$1, pair.$2],
              label: s.coatTrio(pair.$1, pair.$2),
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
      title: s.coatColor,
      children: [
        for (final id in AvatarCatalog.unicolorColors)
          _piece(
            id: id,
            label: s.piece(id),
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
          title: s.eyes,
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
          title: s.iris,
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
          title: s.collar,
          children: [
            _none(
              id: 'none-collar',
              label: s.noneF,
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
        if (recipe.layers.collar != null)
          _colorSection(
            title: s.collarColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.collar,
            swatch: AvatarPalette.clothesOf,
            prefix: 'collar',
            onPick: (id) => _animalEdit((a) => a.withGearColor('collar', id)),
          ),
        AvatarEditorSection(
          title: s.harness,
          children: [
            _none(
              id: 'none-harness',
              label: s.noneM,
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
        if (recipe.layers.harness != null)
          _colorSection(
            title: s.harnessColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.harness,
            swatch: AvatarPalette.clothesOf,
            prefix: 'harness',
            onPick: (id) => _animalEdit((a) => a.withGearColor('harness', id)),
          ),
        AvatarEditorSection(
          title: s.medal,
          children: [
            _none(
              id: 'none-medal',
              label: s.noneF,
              selected: recipe.layers.medal == null,
              onPressed: () => _animalEdit((a) => a.withMedal(null)),
            ),
            for (final piece in AvatarCatalog.medals)
              _piece(
                id: piece.id,
                selected: recipe.layers.medal == piece.id,
                icon: Icons.military_tech_rounded,
                enabled: canMedal,
                disabledReason: s.medalNeeds,
                onPressed: () => _animalEdit((a) => a.withMedal(piece.id)),
              ),
          ],
        ),
        if (recipe.layers.medal != null)
          _colorSection(
            title: s.medalColor,
            colors: AvatarCatalog.clothesColors,
            selected: recipe.colors.medal,
            swatch: AvatarPalette.clothesOf,
            prefix: 'medal',
            onPick: (id) => _animalEdit((a) => a.withGearColor('medal', id)),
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
            values: [id],
            label: s.piece(id),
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
    Iterable<String>? values,
    String? label,
    IconData icon = Icons.interests_rounded,
    Color? color,
    bool enabled = true,
    String? disabledReason,
  }) {
    final keys = values ?? [id];
    final locked =
        keys.any(controller.isLocked) || controller.choiceAddsLocked(onPressed);
    return AvatarChoiceCard(
      premium: keys.any(controller.access.prices.containsKey),
      key: ValueKey('avatar-editor-option-$id'),
      label: label ?? s.piece(id),
      selected: selected,
      onPressed: onPressed,
      icon: icon,
      color: color,
      enabled: enabled && !locked,
      disabledReason: locked ? s.t.decorPremiumLocked : disabledReason,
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
      values: const [],
      label: label,
      selected: selected,
      icon: Icons.block_rounded,
      onPressed: onPressed,
    );
  }
}
