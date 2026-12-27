import 'package:flutter/material.dart';

import 'avatar_editor_controller.dart';
import 'avatar_editor_panel.dart';
import 'avatar_editor_preview.dart';
import 'avatar_editor_strings.dart';
import 'avatar_recipe.dart';

/// Chaves estáveis para testes e para o leitor de ecrã encontrar os comandos.
class AvatarEditorKeys {
  const AvatarEditorKeys._();

  static const layoutColumn = ValueKey('avatar-editor-layout-column');
  static const layoutWide = ValueKey('avatar-editor-layout-wide');
  static const preview = ValueKey('avatar-editor-preview');
  static const options = ValueKey('avatar-editor-options');
  static const categories = ValueKey('avatar-editor-categories');
  static const save = ValueKey('avatar-editor-save');
  static const surprise = ValueKey('avatar-editor-surprise');
  static const undo = ValueKey('avatar-editor-undo');
  static const back = ValueKey('avatar-editor-back');
  static const retry = ValueKey('avatar-editor-retry');
  static const status = ValueKey('avatar-editor-save-status');
  static const viewPortrait = ValueKey('avatar-editor-view-retrato');
  static const viewFull = ValueKey('avatar-editor-view-corpo');

  static ValueKey<String> category(String id) =>
      ValueKey('avatar-editor-category-$id');

  static ValueKey<String> option(String id) =>
      ValueKey('avatar-editor-option-$id');
}

class _CategorySpec {
  const _CategorySpec(this.id, this.label, this.icon);

  final String id;
  final String label;
  final IconData icon;
}

const _personCategories = [
  _CategorySpec(
    'body',
    AvatarEditorStrings.catBody,
    Icons.accessibility_new_rounded,
  ),
  _CategorySpec('face', AvatarEditorStrings.catFace, Icons.face_rounded),
  _CategorySpec('skin', AvatarEditorStrings.catSkin, Icons.palette_rounded),
  _CategorySpec(
    'hair',
    AvatarEditorStrings.catHair,
    Icons.face_retouching_natural_rounded,
  ),
  _CategorySpec('beard', AvatarEditorStrings.catBeard, Icons.mood_rounded),
  _CategorySpec(
    'clothes',
    AvatarEditorStrings.catClothes,
    Icons.checkroom_rounded,
  ),
  _CategorySpec('shoes', AvatarEditorStrings.catShoes, Icons.hiking_rounded),
  _CategorySpec(
    'accessories',
    AvatarEditorStrings.catAccessories,
    Icons.diamond_rounded,
  ),
  _CategorySpec(
    'mobility',
    AvatarEditorStrings.catMobility,
    Icons.accessible_rounded,
  ),
];

const _animalCategories = [
  _CategorySpec('species', AvatarEditorStrings.catSpecies, Icons.pets_rounded),
  _CategorySpec('shape', AvatarEditorStrings.catShape, Icons.category_rounded),
  _CategorySpec('coat', AvatarEditorStrings.catCoat, Icons.texture_rounded),
  _CategorySpec('eyes', AvatarEditorStrings.catEyes, Icons.visibility_rounded),
  _CategorySpec(
    'accessories',
    AvatarEditorStrings.catAccessories,
    Icons.diamond_rounded,
  ),
];

/// Editor autónomo de avatares. Não está ligado a rotas nem a providers.
class LuminaAvatarEditor extends StatefulWidget {
  const LuminaAvatarEditor({
    super.key,
    required this.initialRecipe,
    required this.onSave,
    this.onCancel,
    this.previewBuilder,
    this.title,
    this.isNew = false,
  });

  final AvatarRecipe initialRecipe;
  final Future<void> Function(AvatarRecipe recipe) onSave;
  final VoidCallback? onCancel;
  final AvatarPreviewBuilder? previewBuilder;
  final String? title;
  final bool isNew;

  @override
  State<LuminaAvatarEditor> createState() => _LuminaAvatarEditorState();
}

class _LuminaAvatarEditorState extends State<LuminaAvatarEditor> {
  late final AvatarEditorController _controller;
  late String _category;
  var _askingLeave = false;

  @override
  void initState() {
    super.initState();
    _controller = AvatarEditorController(
      initial: widget.initialRecipe,
      isNew: widget.isNew,
    );
    _category = widget.initialRecipe is AnimalAvatarRecipe ? 'species' : 'body';
    _controller.addListener(_onController);
  }

  void _onController() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onController);
    _controller.dispose();
    super.dispose();
  }

  String get _title =>
      widget.title ??
      AvatarEditorStrings.titleFor(widget.initialRecipe, isNew: widget.isNew);

  List<_CategorySpec> get _categories =>
      widget.initialRecipe is AnimalAvatarRecipe
      ? _animalCategories
      : _personCategories;

  bool _useWide(BoxConstraints constraints, double scale) {
    if (scale >= 1.5 || constraints.maxWidth < 1000) return false;
    final optionsWidth = constraints.maxWidth - 32 - 16 - 240 - 280;
    return optionsWidth >= 260;
  }

  Future<void> _back() async {
    if (_askingLeave) return;
    if (!_controller.isDirty) {
      widget.onCancel?.call();
      return;
    }
    _askingLeave = true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final scheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: const Text(AvatarEditorStrings.leaveTitle),
          content: const Text(AvatarEditorStrings.leaveBody),
          actions: [
            TextButton(
              key: const ValueKey('avatar-editor-keep-editing'),
              autofocus: true,
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(AvatarEditorStrings.keepEditing),
            ),
            FilledButton(
              key: const ValueKey('avatar-editor-leave'),
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
                minimumSize: const Size(48, 48),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(AvatarEditorStrings.leave),
            ),
          ],
        );
      },
    );
    _askingLeave = false;
    if (leave == true && mounted) widget.onCancel?.call();
  }

  Future<void> _save() => _controller.save(widget.onSave);

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = _useWide(constraints, scale);
            return Column(
              children: [
                _header(context),
                Expanded(child: wide ? _wide(context) : _column(context)),
                _actions(context),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      child: Row(
        children: [
          IconButton(
            key: AvatarEditorKeys.back,
            tooltip: AvatarEditorStrings.back,
            onPressed: _back,
            icon: const Icon(Icons.arrow_back_rounded),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          ),
          Expanded(
            child: Text(
              _title,
              style: Theme.of(context).textTheme.titleLarge,
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _column(BuildContext context) {
    return SingleChildScrollView(
      key: AvatarEditorKeys.layoutColumn,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: _preview(context, 200)),
          const SizedBox(height: 12),
          _viewSwitch(),
          const SizedBox(height: 8),
          _undoButton(),
          const SizedBox(height: 12),
          _categoryStrip(horizontal: true),
          const SizedBox(height: 12),
          _options(),
        ],
      ),
    );
  }

  Widget _wide(BuildContext context) {
    return Padding(
      key: AvatarEditorKeys.layoutWide,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 240, child: _categoryStrip(horizontal: false)),
          const SizedBox(width: 8),
          SizedBox(
            width: 280,
            child: ListView(
              children: [
                Center(child: _preview(context, 240)),
                const SizedBox(height: 12),
                _viewSwitch(),
                const SizedBox(height: 8),
                _undoButton(),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: _options(scroll: true)),
        ],
      ),
    );
  }

  Widget _preview(BuildContext context, double fallback) {
    final recipe = _controller.recipe;
    final view = recipe.preferredView;
    final width = MediaQuery.sizeOf(context).width;
    final size = width < 360 ? width - 48 : fallback;
    final child = widget.previewBuilder != null
        ? widget.previewBuilder!(context, recipe, view, size.clamp(96, 360))
        : AvatarEditorProvisionalPreview(
            recipe: recipe,
            view: view,
            size: size.clamp(96, 360),
          );
    return KeyedSubtree(key: AvatarEditorKeys.preview, child: child);
  }

  Widget _viewSwitch() {
    final view = _controller.recipe.preferredView;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _viewButton(
          key: AvatarEditorKeys.viewPortrait,
          label: AvatarEditorStrings.portrait,
          icon: Icons.portrait_rounded,
          selected: view == AvatarView.retrato,
          onPressed: () => _controller.setView(AvatarView.retrato),
        ),
        _viewButton(
          key: AvatarEditorKeys.viewFull,
          label: AvatarEditorStrings.fullBody,
          icon: Icons.accessibility_new_rounded,
          selected: view == AvatarView.corpoInteiro,
          onPressed: () => _controller.setView(AvatarView.corpoInteiro),
        ),
      ],
    );
  }

  Widget _viewButton({
    required Key key,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: OutlinedButton.icon(
        key: key,
        onPressed: onPressed,
        icon: Icon(selected ? Icons.check_rounded : icon),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: selected ? scheme.primaryContainer : null,
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outline,
            width: selected ? 3 : 1.5,
          ),
        ),
      ),
    );
  }

  Widget _undoButton() {
    final enabled = _controller.canUndo;
    final label = enabled
        ? AvatarEditorStrings.undo
        : AvatarEditorStrings.nothingToUndo;
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: OutlinedButton.icon(
          key: AvatarEditorKeys.undo,
          onPressed: enabled ? _controller.undo : null,
          icon: const Icon(Icons.undo_rounded),
          label: Text(enabled ? AvatarEditorStrings.undo : label),
        ),
      ),
    );
  }

  Widget _categoryStrip({required bool horizontal}) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final buttons = [
      for (final category in _categories)
        _categoryButton(category, horizontal: horizontal),
    ];
    if (!horizontal) {
      return ListView(
        key: AvatarEditorKeys.categories,
        children: [
          Semantics(
            header: true,
            child: Text(
              AvatarEditorStrings.categoriesLabel,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          const SizedBox(height: 8),
          ...buttons,
        ],
      );
    }
    return SizedBox(
      key: AvatarEditorKeys.categories,
      height: 64 * scale + 16,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var index = 0; index < buttons.length; index++) ...[
              buttons[index],
              if (index != buttons.length - 1) const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );
  }

  Widget _categoryButton(_CategorySpec category, {required bool horizontal}) {
    final selected = _category == category.id;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: category.label,
      child: OutlinedButton(
        key: AvatarEditorKeys.category(category.id),
        onPressed: () => setState(() => _category = category.id),
        style: OutlinedButton.styleFrom(
          minimumSize: Size(horizontal ? 96 : 48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          backgroundColor: selected ? scheme.primaryContainer : null,
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outline,
            width: selected ? 3 : 1.5,
          ),
        ),
        child: ExcludeSemantics(
          child: horizontal
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected ? Icons.check_rounded : category.icon,
                      size: 22,
                    ),
                    Text(
                      category.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ],
                )
              : Row(
                  children: [
                    Icon(selected ? Icons.check_rounded : category.icon),
                    const SizedBox(width: 8),
                    Flexible(child: Text(category.label, softWrap: true)),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _options({bool scroll = false}) {
    final panel = AvatarEditorPanel(
      controller: _controller,
      category: _category,
    );
    if (!scroll) {
      return KeyedSubtree(key: AvatarEditorKeys.options, child: panel);
    }
    return ListView(
      key: AvatarEditorKeys.options,
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        Text(
          AvatarEditorStrings.optionsLabel,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        panel,
      ],
    );
  }

  Widget _actions(BuildContext context) {
    final phase = _controller.phase;
    final saving = phase == AvatarEditorSavePhase.saving;
    final canSave = _controller.isDirty && !saving;
    final saveLabel = saving
        ? AvatarEditorStrings.saving
        : AvatarEditorStrings.save;
    final saveSemantics = !canSave && !saving
        ? AvatarEditorStrings.noChanges
        : saveLabel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(1);
              final sideBySide = constraints.maxWidth >= 520 * scale;
              final surprise = OutlinedButton(
                key: AvatarEditorKeys.surprise,
                onPressed: saving ? null : _controller.surprise,
                child: const Text(
                  AvatarEditorStrings.surprise,
                  textAlign: TextAlign.center,
                ),
              );
              final save = Semantics(
                button: true,
                enabled: canSave,
                label: saveSemantics,
                child: FilledButton(
                  key: AvatarEditorKeys.save,
                  onPressed: canSave ? _save : null,
                  child: Text(saveLabel, textAlign: TextAlign.center),
                ),
              );
              if (sideBySide) {
                return Row(
                  children: [
                    Expanded(child: surprise),
                    const SizedBox(width: 8),
                    Expanded(child: save),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [surprise, const SizedBox(height: 8), save],
              );
            },
          ),
          if (!_controller.isDirty && phase == AvatarEditorSavePhase.idle)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(AvatarEditorStrings.noChanges),
            ),
          if (phase == AvatarEditorSavePhase.success)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: _StatusLine(
                icon: Icons.check_rounded,
                message: AvatarEditorStrings.saved,
              ),
            ),
          if (phase == AvatarEditorSavePhase.error) ...[
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: _StatusLine(
                icon: Icons.error_outline_rounded,
                message: AvatarEditorStrings.saveFailed,
                error: true,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: AvatarEditorKeys.retry,
              onPressed: _save,
              child: const Text(AvatarEditorStrings.retry),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.icon,
    required this.message,
    this.error = false,
  });

  final IconData icon;
  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    return Semantics(
      key: AvatarEditorKeys.status,
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Icon(icon, color: color)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
