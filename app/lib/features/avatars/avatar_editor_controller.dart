import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../domain/models/avatar_catalog.dart';
import '../../domain/models/avatar_recipe.dart';

enum AvatarEditorSavePhase { idle, saving, success, error }

/// Rascunho, histórico de desfazer e «Surpreende-me».
class AvatarEditorController extends ChangeNotifier {
  AvatarEditorController({
    required AvatarRecipe initial,
    this.isNew = false,
    Random? random,
  }) : _recipe = initial,
       _baseline = initial,
       _random = random ?? Random();

  final bool isNew;
  final Random _random;
  final List<AvatarRecipe> _past = [];

  AvatarRecipe _recipe;
  AvatarRecipe _baseline;
  bool _saved = false;
  bool _saving = false;
  bool _disposed = false;
  AvatarEditorSavePhase phase = AvatarEditorSavePhase.idle;

  AvatarRecipe get recipe => _recipe;
  bool get canUndo => _past.isNotEmpty;
  bool get isSaving => _saving;
  bool get isDirty => _recipe != _baseline || (isNew && !_saved);

  /// Substitui a receita inicial quando o widget recebe outra.
  void adoptInitial(AvatarRecipe next) {
    _recipe = next;
    _baseline = next;
    _past.clear();
    _saved = false;
    if (phase != AvatarEditorSavePhase.saving) {
      phase = AvatarEditorSavePhase.idle;
    }
  }

  void undo() {
    if (_past.isEmpty) return;
    _recipe = _past.removeLast();
    _resetPhase();
    notifyListeners();
  }

  void setView(AvatarView view) => _commit(_recipe.withView(view));

  void updatePerson(
    PersonAvatarRecipe Function(PersonAvatarRecipe current) change,
  ) {
    final current = _recipe;
    if (current is! PersonAvatarRecipe) return;
    _commit(change(current));
  }

  void updateAnimal(
    AnimalAvatarRecipe Function(AnimalAvatarRecipe current) change,
  ) {
    final current = _recipe;
    if (current is! AnimalAvatarRecipe) return;
    _commit(change(current));
  }

  /// Uma prévia nova. Mantém identidade, pele, apoios, espécie, forma e pelagem.
  void surprise() {
    final next = switch (_recipe) {
      PersonAvatarRecipe person => _surprisePerson(person),
      AnimalAvatarRecipe animal => _surpriseAnimal(animal),
    };
    _commit(next);
  }

  Future<void> save(Future<void> Function(AvatarRecipe recipe) onSave) async {
    if (_saving || !isDirty) return;
    _saving = true;
    phase = AvatarEditorSavePhase.saving;
    notifyListeners();
    try {
      await onSave(_recipe);
      if (_disposed) return;
      _baseline = _recipe;
      _saved = true;
      phase = AvatarEditorSavePhase.success;
    } catch (_) {
      if (_disposed) return;
      phase = AvatarEditorSavePhase.error;
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _commit(AvatarRecipe next) {
    if (next == _recipe) return;
    _past.add(_recipe);
    _recipe = next;
    _resetPhase();
    notifyListeners();
  }

  void _resetPhase() {
    if (phase != AvatarEditorSavePhase.saving) {
      phase = AvatarEditorSavePhase.idle;
    }
  }

  PersonAvatarRecipe _surprisePerson(PersonAvatarRecipe person) {
    for (var attempt = 0; attempt < 12; attempt++) {
      final hair = _nullable(_random, AvatarCatalog.idsOf(AvatarCatalog.hairs));
      final glasses = _nullable(
        _random,
        AvatarCatalog.idsOf(AvatarCatalog.glasses),
      );
      final shoes = _nullable(
        _random,
        AvatarCatalog.idsOf(AvatarCatalog.shoes),
      );
      final useOutfit = _random.nextBool();
      final top = useOutfit
          ? null
          : _one(_random, AvatarCatalog.idsOf(AvatarCatalog.tops));
      final bottom = useOutfit
          ? null
          : _one(_random, AvatarCatalog.idsOf(AvatarCatalog.bottoms));
      final outfit = useOutfit
          ? _one(_random, AvatarCatalog.idsOf(AvatarCatalog.outfits))
          : null;
      final next = person.copyWith(
        layers: person.layers.copyWith(
          hair: hair,
          glasses: glasses,
          shoes: shoes,
          top: top,
          bottom: bottom,
          outfit: outfit,
        ),
        colors: person.colors.copyWith(
          hair: hair == null
              ? person.colors.hair
              : _one(_random, AvatarCatalog.hairColors),
          top: useOutfit ? null : _one(_random, AvatarCatalog.clothesColors),
          bottom: useOutfit ? null : _one(_random, AvatarCatalog.clothesColors),
          outfit: useOutfit ? _one(_random, AvatarCatalog.clothesColors) : null,
        ),
        accessories: _subset(
          _random,
          AvatarCatalog.idsOf(AvatarCatalog.accessories),
        ),
      );
      if (next != person) return next;
    }
    return person;
  }

  AnimalAvatarRecipe _surpriseAnimal(AnimalAvatarRecipe animal) {
    for (var attempt = 0; attempt < 8; attempt++) {
      final collar = _random.nextBool() ? AvatarCatalog.collarId : null;
      final harness = _random.nextBool() ? AvatarCatalog.harnessId : null;
      final medal = (collar != null || harness != null) && _random.nextBool()
          ? AvatarCatalog.medalId
          : null;
      final next = animal.copyWith(
        layers: animal.layers.copyWith(
          collar: collar,
          harness: harness,
          medal: medal,
        ),
      );
      if (next != animal) return next;
    }
    return animal;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

String _one(Random random, List<String> ids) => ids[random.nextInt(ids.length)];

String? _nullable(Random random, List<String> ids) {
  final index = random.nextInt(ids.length + 1);
  if (index == ids.length) return null;
  return ids[index];
}

List<String> _subset(Random random, List<String> ids) => [
  for (final id in ids)
    if (random.nextBool()) id,
];
