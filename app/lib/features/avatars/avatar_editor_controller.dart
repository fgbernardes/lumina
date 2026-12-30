import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../domain/models/avatar_access.dart';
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
  AvatarAccess access = const AvatarAccess();
  // Um animal ou uma criança pode ter apenas o desenho automático.
  bool initialSaved = true;

  bool isLocked(String key) =>
      access.isLocked(key) &&
      ((!_saved && (isNew || !initialSaved)) ||
          !AvatarAccess.values(_baseline.toJson()).contains(key));

  bool _allowed(AvatarRecipe recipe) =>
      access.prices.isEmpty ||
      !AvatarAccess.values(recipe.toJson()).any(isLocked);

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
    final submitted = _recipe;
    if (!_allowed(submitted)) {
      phase = AvatarEditorSavePhase.error;
      notifyListeners();
      return;
    }
    _saving = true;
    phase = AvatarEditorSavePhase.saving;
    notifyListeners();
    try {
      await onSave(submitted);
      if (_disposed) return;
      _baseline = submitted;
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

  bool _previewing = false;
  AvatarRecipe? _previewRecipe;

  /// Verifica se uma escolha acrescenta uma peça bloqueada, mesmo quando
  /// essa peça é uma cor ou outra parte que a receita define automaticamente.
  bool choiceAddsLocked(VoidCallback choose) {
    if (access.prices.isEmpty) return false;
    _previewing = true;
    _previewRecipe = _recipe;
    try {
      choose();
      final before = AvatarAccess.values(_recipe.toJson()).toSet();
      return AvatarAccess.values((_previewRecipe ?? _recipe).toJson())
          .any((value) => !before.contains(value) && isLocked(value));
    } finally {
      _previewing = false;
      _previewRecipe = null;
    }
  }

  void _commit(AvatarRecipe next) {
    if (_previewing) {
      _previewRecipe = next;
      return;
    }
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

  List<String> _available(List<String> ids) => access.prices.isEmpty
      ? ids
      : [
          for (final id in ids)
            if (!isLocked(id)) id,
        ];

  String? _oneAvailable(List<String> ids) {
    final available = _available(ids);
    return available.isEmpty ? null : _one(_random, available);
  }

  PersonAvatarRecipe _surprisePerson(PersonAvatarRecipe person) {
    for (var attempt = 0; attempt < 12; attempt++) {
      final hair = _nullable(
        _random,
        _available(AvatarCatalog.idsOf(AvatarCatalog.hairs)),
      );
      final glasses = _nullable(
        _random,
        _available(AvatarCatalog.idsOf(AvatarCatalog.glasses)),
      );
      final shoes = _nullable(
        _random,
        _available(AvatarCatalog.idsOf(AvatarCatalog.shoes)),
      );
      var useOutfit = _random.nextBool();
      if (access.prices.isNotEmpty) {
        final colors = _available(AvatarCatalog.clothesColors).isNotEmpty;
        final separates =
            colors &&
            _available(AvatarCatalog.idsOf(AvatarCatalog.tops)).isNotEmpty &&
            _available(AvatarCatalog.idsOf(AvatarCatalog.bottoms)).isNotEmpty;
        final outfits =
            colors &&
            _available(AvatarCatalog.idsOf(AvatarCatalog.outfits)).isNotEmpty;
        if (useOutfit && !outfits && separates) useOutfit = false;
        if (!useOutfit && !separates && outfits) useOutfit = true;
      }
      final top = useOutfit
          ? null
          : _oneAvailable(AvatarCatalog.idsOf(AvatarCatalog.tops));
      final bottom = useOutfit
          ? null
          : _oneAvailable(AvatarCatalog.idsOf(AvatarCatalog.bottoms));
      final outfit = useOutfit
          ? _oneAvailable(AvatarCatalog.idsOf(AvatarCatalog.outfits))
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
              : _oneAvailable(AvatarCatalog.hairColors),
          top: useOutfit ? null : _oneAvailable(AvatarCatalog.clothesColors),
          bottom: useOutfit ? null : _oneAvailable(AvatarCatalog.clothesColors),
          outfit: useOutfit ? _oneAvailable(AvatarCatalog.clothesColors) : null,
        ),
        accessories: _subset(
          _random,
          _available(AvatarCatalog.idsOf(AvatarCatalog.accessories)),
        ),
      );
      if (next != person && _allowed(next)) return next;
    }
    return person;
  }

  AnimalAvatarRecipe _surpriseAnimal(AnimalAvatarRecipe animal) {
    for (var attempt = 0; attempt < 8; attempt++) {
      final collar = _random.nextBool() && !isLocked(AvatarCatalog.collarId)
          ? AvatarCatalog.collarId
          : null;
      final harness = _random.nextBool() && !isLocked(AvatarCatalog.harnessId)
          ? AvatarCatalog.harnessId
          : null;
      final medal =
          (collar != null || harness != null) &&
              _random.nextBool() &&
              !isLocked(AvatarCatalog.medalId)
          ? AvatarCatalog.medalId
          : null;
      final next = animal.copyWith(
        layers: animal.layers.copyWith(
          collar: collar,
          harness: harness,
          medal: medal,
        ),
      );
      if (next != animal && _allowed(next)) return next;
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
