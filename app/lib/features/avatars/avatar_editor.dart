import 'package:flutter/material.dart';

import 'avatar_editor_controller.dart';
import 'avatar_editor_panel.dart';
import 'avatar_editor_strings.dart';
import '../../core/theme/lumina_palette.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../domain/models/avatar_recipe.dart';
import '../../shared/avatars/avatar_view.dart';
import '../../shared/widgets/lumina_dialogs.dart';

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
  const _CategorySpec(this.id, this.icon);

  final String id;
  final IconData icon;
}

const _personCategories = [
  _CategorySpec('body', Icons.accessibility_new_rounded),
  _CategorySpec('face', Icons.face_rounded),
  _CategorySpec('skin', Icons.palette_rounded),
  _CategorySpec('hair', Icons.face_retouching_natural_rounded),
  _CategorySpec('beard', Icons.mood_rounded),
  _CategorySpec('clothes', Icons.checkroom_rounded),
  _CategorySpec('shoes', Icons.hiking_rounded),
  _CategorySpec('accessories', Icons.diamond_rounded),
  _CategorySpec('mobility', Icons.accessible_rounded),
];

const _animalCategories = [
  _CategorySpec('species', Icons.pets_rounded),
  _CategorySpec('shape', Icons.category_rounded),
  _CategorySpec('coat', Icons.texture_rounded),
  _CategorySpec('eyes', Icons.visibility_rounded),
  _CategorySpec('accessories', Icons.diamond_rounded),
];

String _categoryLabel(AvatarEditorStrings strings, String id) => switch (id) {
  'body' => strings.catBody,
  'face' => strings.catFace,
  'skin' => strings.catSkin,
  'hair' => strings.catHair,
  'beard' => strings.catBeard,
  'clothes' => strings.catClothes,
  'shoes' => strings.catShoes,
  'accessories' => strings.catAccessories,
  'mobility' => strings.catMobility,
  'species' => strings.catSpecies,
  'shape' => strings.catShape,
  'coat' => strings.catCoat,
  'eyes' => strings.catEyes,
  _ => id,
};

/// Editor de avatares. Só trata da receita: quem o abre é que a lê e a guarda.
class LuminaAvatarEditor extends StatefulWidget {
  const LuminaAvatarEditor({
    super.key,
    required this.initialRecipe,
    required this.onSave,
    this.onCancel,
    this.title,
    this.isNew = false,
  });

  final AvatarRecipe initialRecipe;
  final Future<void> Function(AvatarRecipe recipe) onSave;
  final VoidCallback? onCancel;
  final String? title;
  final bool isNew;

  @override
  State<LuminaAvatarEditor> createState() => LuminaAvatarEditorState();
}

class LuminaAvatarEditorState extends State<LuminaAvatarEditor> {
  late final AvatarEditorController _controller;
  late String _category;
  var _askingLeave = false;

  /// A pessoa já disse que quer sair sem guardar.
  var _leaving = false;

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
  void didUpdateWidget(LuminaAvatarEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialRecipe == oldWidget.initialRecipe) return;
    _controller.adoptInitial(widget.initialRecipe);
    final allowed = _categories.map((category) => category.id);
    if (!allowed.contains(_category)) {
      _category = widget.initialRecipe is AnimalAvatarRecipe
          ? 'species'
          : 'body';
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onController);
    _controller.dispose();
    super.dispose();
  }

  AvatarEditorStrings get _s => AvatarEditorStrings.of(context);

  String get _title =>
      widget.title ?? _s.titleFor(widget.initialRecipe, isNew: widget.isNew);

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
    if (await mayLeave() && mounted) widget.onCancel?.call();
  }

  /// Verdade se já se pode sair. Com alterações por guardar, pergunta antes.
  Future<bool> mayLeave() async {
    if (_leaving || !_controller.isDirty) return true;
    if (_askingLeave) return false;
    _askingLeave = true;
    _leaving = await confirmAction(
      context,
      title: _s.leaveTitle,
      body: _s.leaveBody,
      confirmLabel: _s.leave,
      cancelLabel: _s.keepEditing,
      confirmKey: const ValueKey('avatar-editor-leave'),
      cancelKey: const ValueKey('avatar-editor-keep-editing'),
      destructive: true,
    );
    _askingLeave = false;
    return _leaving;
  }

  Future<void> _save() => _controller.save(widget.onSave);

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _back();
      },
      child: Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = _useWide(constraints, scale);
              return Column(
                children: [
                  _header(context, title: wide || scale <= 1.5),
                  Expanded(
                    child: Center(
                      child: SizedBox(
                        width: LuminaTokens.contentMaxWidth,
                        height: double.infinity,
                        child: wide
                            ? _wide(context)
                            : _column(context, title: scale > 1.5),
                      ),
                    ),
                  ),
                  _actions(context),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _titleText(BuildContext context) =>
      LuminaFitText(_title, style: Theme.of(context).textTheme.titleLarge);

  /// Com letra muito grande o título desloca-se com o resto ([title] falso):
  /// preso em cima, um nome comprido quase não deixava ver o avatar.
  Widget _header(BuildContext context, {required bool title}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      child: Row(
        children: [
          IconButton(
            key: AvatarEditorKeys.back,
            tooltip: _s.back,
            onPressed: _back,
            icon: const Icon(Icons.arrow_back_rounded),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          ),
          if (title) Expanded(child: _titleText(context)),
        ],
      ),
    );
  }

  Widget _column(BuildContext context, {required bool title}) {
    return SingleChildScrollView(
      key: AvatarEditorKeys.layoutColumn,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title) ...[_titleText(context), const SizedBox(height: 12)],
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
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: AvatarEditorKeys.preview,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.palette.tint,
        borderRadius: BorderRadius.circular(LuminaRadius.lg),
        border: Border.all(color: scheme.outline, width: 1.5),
      ),
      child: LuminaLayeredAvatar(
        recipe: recipe,
        view: view,
        size: size.clamp(96, 360),
        semanticLabel: _s.previewLabel,
      ),
    );
  }

  Widget _viewSwitch() {
    final view = _controller.recipe.preferredView;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _viewButton(
          key: AvatarEditorKeys.viewPortrait,
          label: _s.portrait,
          icon: Icons.portrait_rounded,
          selected: view == AvatarView.retrato,
          onPressed: () => _controller.setView(AvatarView.retrato),
        ),
        _viewButton(
          key: AvatarEditorKeys.viewFull,
          label: _s.fullBody,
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
    return MergeSemantics(
      child: Semantics(
        selected: selected,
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
      ),
    );
  }

  Widget _undoButton() {
    final enabled = _controller.canUndo;
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        key: AvatarEditorKeys.undo,
        onPressed: enabled ? _controller.undo : null,
        icon: const Icon(Icons.undo_rounded),
        label: Text(enabled ? _s.undo : _s.nothingToUndo),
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
              _s.categoriesLabel,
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
    final label = _categoryLabel(_s, category.id);
    return MergeSemantics(
      child: Semantics(
        selected: selected,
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
          child: horizontal
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected ? Icons.check_rounded : category.icon,
                      size: 22,
                    ),
                    Text(
                      label,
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
                    Flexible(child: Text(label, softWrap: true)),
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
        Text(_s.optionsLabel, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        panel,
      ],
    );
  }

  Widget _actions(BuildContext context) {
    final phase = _controller.phase;
    final saving = phase == AvatarEditorSavePhase.saving;
    final canSave = _controller.isDirty && !saving;
    final saveLabel = saving ? _s.saving : _s.save;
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
                child: Text(_s.surprise, textAlign: TextAlign.center),
              );
              final save = FilledButton(
                key: AvatarEditorKeys.save,
                onPressed: canSave ? _save : null,
                child: Text(saveLabel, textAlign: TextAlign.center),
              );
              if (sideBySide) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Row(
                      children: [
                        Expanded(child: surprise),
                        const SizedBox(width: 8),
                        Expanded(child: save),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [surprise, const SizedBox(height: 8), save],
              );
            },
          ),
          if (!_controller.isDirty && phase == AvatarEditorSavePhase.idle)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_s.noChanges),
            ),
          if (phase == AvatarEditorSavePhase.success)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _StatusLine(icon: Icons.check_rounded, message: _s.saved),
            ),
          if (phase == AvatarEditorSavePhase.error) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _StatusLine(
                icon: Icons.error_outline_rounded,
                message: _s.saveFailed,
                error: true,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: AvatarEditorKeys.retry,
              onPressed: _save,
              child: Text(_s.retry),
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
