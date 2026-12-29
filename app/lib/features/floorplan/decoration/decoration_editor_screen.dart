import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../../core/feedback/lumina_feedback.dart';
import '../../../core/i18n/formatters.dart';
import '../../../core/i18n/gen/app_localizations.dart';
import '../../../core/router/app_router.dart';
import '../../../core/router/exit_guard.dart';
import '../../../core/theme/lumina_tokens.dart';
import '../../../core/theme/lumina_widgets.dart';
import '../../../data/repositories/providers.dart';
import '../../../data/repositories/dynamic_decor_catalog_repository.dart';
import '../../../data/repositories/zone_decoration_repository.dart';
import '../../../domain/models/decor_access.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/floorplan.dart';
import '../../../domain/models/zone_decoration.dart';
import '../../../shared/widgets/lumina_dialogs.dart';
import '../../../shared/widgets/lumina_page_list.dart';
import '../../../shared/widgets/lumina_shell.dart';
import '../floorplan_grid.dart';
import 'decoration_draft.dart';
import 'decoration_panel.dart';
import 'decoration_stage.dart';

/// Personalizar uma divisão: chão, paredes e objetos, com prévia.
class DecorationEditorScreen extends ConsumerWidget {
  const DecorationEditorScreen({super.key, required this.zoneId});

  final String zoneId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    if (spaceId == null) {
      return _message(context, t, t.dashNoSpace, Icons.home_outlined);
    }
    final plan = ref.watch(floorplanForSpaceProvider(spaceId));
    final zones = ref.watch(zonesForSpaceProvider(spaceId));
    final decorations = ref.watch(zoneDecorationsForSpaceProvider(spaceId));
    final members = ref.watch(spaceMembersForSpaceProvider(spaceId));
    final all = [plan, zones, decorations, members];
    if (all.any((a) => a.hasError && !a.hasValue)) {
      return _frame(
        t,
        LuminaLoadError(
          message: t.floorplanLoadError,
          error: all.firstWhere((a) => a.hasError && !a.hasValue).error,
          onRetry: () {
            ref.invalidate(floorplanForSpaceProvider(spaceId));
            ref.invalidate(zonesForSpaceProvider(spaceId));
            ref.invalidate(zoneDecorationsForSpaceProvider(spaceId));
            ref.invalidate(spaceMembersForSpaceProvider(spaceId));
          },
        ),
      );
    }
    if (all.any((a) => !a.hasValue)) return _frame(t, const LuminaLoading());
    final zone = zones.requireValue.where((z) => z.id == zoneId).firstOrNull;
    if (plan.value == null || zone == null) {
      return _message(context, t, t.decorZoneMissing, Icons.grid_view_outlined);
    }
    final myId = ref.watch(currentUserIdProvider);
    final isAdmin = members.requireValue.any(
      (m) => m.userId == myId && m.role == SpaceRole.admin,
    );
    if (!isAdmin) {
      return _message(context, t, t.decorAdminOnly, Icons.lock_outline_rounded);
    }
    return _DecorationEditor(
      spaceId: spaceId,
      plan: plan.requireValue!,
      zones: zones.requireValue,
      zone: zone,
      decorations: decorations.requireValue,
    );
  }

  Widget _frame(AppLocalizations t, Widget body) => Scaffold(
    appBar: AppBar(title: LuminaFitText(t.decorCustomize)),
    body: body,
  );

  Widget _message(
    BuildContext context,
    AppLocalizations t,
    String title,
    IconData icon,
  ) => _frame(
    t,
    LuminaPageList(
      children: [
        LuminaEmptyState(
          icon: icon,
          title: title,
          actionLabel: t.decorBackToPlan,
          onAction: () => GoRouter.of(context).go(AppRoutes.floorplan),
        ),
      ],
    ),
  );
}

enum _Problem { failed, conflict, locked }

class _DecorationEditor extends ConsumerStatefulWidget {
  const _DecorationEditor({
    required this.spaceId,
    required this.plan,
    required this.zones,
    required this.zone,
    required this.decorations,
  });

  final String spaceId;
  final Floorplan plan;
  final List<Zone> zones;
  final Zone zone;
  final Map<String, ZoneDecoration> decorations;

  @override
  ConsumerState<_DecorationEditor> createState() => _DecorationEditorState();
}

class _DecorationEditorState extends ConsumerState<_DecorationEditor>
    with SingleTickerProviderStateMixin {
  late DecorationDraft _draft = _newDraft(widget.decorations);
  late final ExitGuard _guard;
  late final TabController _tabs = TabController(
    length: 3,
    vsync: this,
    // Sem animações neste ecrã.
    animationDuration: Duration.zero,
  );
  final _stage = FocusNode();
  final _search = DecorSearch();
  _Problem? _problem;
  bool _saving = false;

  /// Já pode sair sem perguntar: guardou ou perdeu a permissão.
  bool _finished = false;

  DecorationDraft _newDraft(Map<String, ZoneDecoration> decorations) =>
      DecorationDraft(
        saved: decorations[widget.zone.id] ?? ZoneDecoration.none,
        room: DecorRoom(widget.zone.width, widget.zone.height),
        elsewhere: [
          for (final MapEntry(:key, :value) in decorations.entries)
            if (key != widget.zone.id) value.objects.length,
        ].fold(0, (sum, count) => sum + count),
      )..addListener(_onDraft);

  @override
  void initState() {
    super.initState();
    _guard = ref.read(exitGuardProvider)..ask = _mayLeave;
    _tabs.addListener(_onTab);
  }

  @override
  void dispose() {
    _guard.ask = null;
    _draft.dispose();
    _tabs.dispose();
    _stage.dispose();
    _search.text.dispose();
    super.dispose();
  }

  void _onDraft() {
    // Ao selecionar, a barra do objeto tem de estar à vista.
    if (_draft.selected != null && _tabs.index != 0) _tabs.index = 0;
    setState(() {});
  }

  void _onTab() {
    // Ao ver chãos ou paredes, a prévia do catálogo sai da planta.
    if (_tabs.index != 0 &&
        (_draft.choice != null || _draft.selected != null)) {
      _draft.select(null);
    }
    setState(() {});
  }

  Future<bool> _mayLeave() async {
    if (_finished || ref.read(currentUserIdProvider) == null) return true;
    if (_saving) return false;
    if (!_draft.hasChanges) return true;
    final t = AppLocalizations.of(context);
    return confirmAction(
      context,
      title: t.decorLeaveTitle,
      body: t.decorUnsaved,
      confirmLabel: t.decorLeave,
      cancelLabel: t.decorKeepEditing,
      confirmKey: const Key('decor-leave'),
      cancelKey: const Key('decor-keep-editing'),
      destructive: true,
    );
  }

  Future<void> _save() async {
    if (_saving || !_draft.hasChanges) return;
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final spaceId = widget.spaceId;
    _draft.select(null);
    setState(() {
      _saving = true;
      _problem = null;
    });
    try {
      await container
          .read(zoneDecorationRepositoryProvider)
          .save(widget.zone.id, _draft.current);
    } catch (e) {
      if (isDecorationForbidden(e)) {
        await _finish(container, t.decorForbidden);
        // Só depois de sair: o editor fecha-se sozinho a quem não é admin.
        container
          ..invalidate(spaceMembersForSpaceProvider(spaceId))
          ..invalidate(mySpacesProvider);
      } else if (mounted) {
        setState(() {
          _saving = false;
          _problem = isDecorationConflict(e)
              ? _Problem.conflict
              : _refusedPremium(e)
              ? _Problem.locked
              : _Problem.failed;
        });
      }
      return;
    }
    await _finish(container, t.decorSaved);
  }

  /// Volta à planta, já com o que está guardado.
  Future<void> _finish(ProviderContainer container, String message) async {
    final decorations = zoneDecorationsForSpaceProvider(widget.spaceId);
    container.invalidate(decorations);
    try {
      await container.read(decorations.future);
    } catch (_) {
      // A planta mostra que a leitura falhou e deixa tentar outra vez.
    }
    if (!mounted) return;
    _finished = true;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    GoRouter.of(context).go(AppRoutes.floorplan);
  }

  Future<void> _reload() async {
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final ok = await confirmAction(
      context,
      title: t.decorReloadTitle,
      body: t.decorUnsaved,
      confirmLabel: t.decorReload,
      cancelLabel: t.decorKeepEditing,
      confirmKey: const Key('decor-reload-confirm'),
      cancelKey: const Key('decor-keep-editing'),
      destructive: true,
    );
    if (!ok || !mounted || _saving) return;
    setState(() => _saving = true);
    final decorations = zoneDecorationsForSpaceProvider(widget.spaceId);
    container.invalidate(decorations);
    try {
      final fresh = await container.read(decorations.future);
      if (!mounted) return;
      _draft.dispose();
      setState(() {
        _draft = _newDraft(fresh);
        _problem = null;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.decorLoadError)));
    }
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent || _draft.selected == null || _saving) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp:
        _draft.nudge(0, -1);
      case LogicalKeyboardKey.arrowDown:
        _draft.nudge(0, 1);
      case LogicalKeyboardKey.arrowLeft:
        _draft.nudge(-1, 0);
      case LogicalKeyboardKey.arrowRight:
        _draft.nudge(1, 0);
      case LogicalKeyboardKey.keyR
          when !HardwareKeyboard.instance.isControlPressed &&
              !HardwareKeyboard.instance.isMetaPressed:
        _draft.rotate();
      case LogicalKeyboardKey.escape:
        _draft.select(null);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _add() {
    final choice = _draft.choice;
    if (choice == null ||
        (choice.isReward && !_access.unlocked.contains(choice.key))) {
      return;
    }
    if (!_access.canUse(choice.key)) {
      final t = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.decorPremiumLocked)));
      return;
    }
    // O foco passa para a planta, para as setas moverem logo o objeto.
    if (!_draft.add()) return;
    _stage.requestFocus();
    ref.read(feedbackProvider).play(LuminaCue.place);
  }

  Future<void> _openList() => openDialog<void>(
    context,
    builder: (dialogContext) {
      final t = AppLocalizations.of(dialogContext);
      return LuminaFormDialog(
        title: t.decorListTitle,
        icon: Icons.chair_outlined,
        children: [
          DecorObjectList(
            premium: _premium,
            draft: _draft,
            onPick: () => closeDialog(dialogContext),
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    _access = _readAccess();
    final width = MediaQuery.sizeOf(context).width;
    // Enquanto grava não se mexe em nada.
    final body = AbsorbPointer(
      absorbing: _saving,
      child: LayoutBuilder(
        builder: (context, box) => width >= LuminaTokens.railBreakpoint
            ? _wide(t, box)
            : _narrow(t, box),
      ),
    );
    if (width >= LuminaTokens.compactBreakpoint) {
      return LuminaScaffold(
        title: t.decorCustomize,
        currentRoute: AppRoutes.floorplan,
        showSpaceChip: false,
        actions: _actions(t),
        body: body,
      );
    }
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        // Duas linhas curtas: ao lado ficam três botões de 48 dp.
        title: _titleInBar(t)
            ? Text(
                t.decorCustomize.replaceAll(' ', '\n'),
                semanticsLabel: t.decorCustomize,
                style: Theme.of(context).textTheme.titleSmall,
              )
            : null,
        actions: _actions(t),
      ),
      body: SafeArea(top: false, child: body),
    );
  }

  /// O título cabe ao lado dos botões? Se não, vai para o topo da página, em
  /// vez de encolher até não se ler.
  bool _titleInBar(AppLocalizations t) {
    final theme = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    double widest(String text, TextStyle? style) => text
        .split(' ')
        .map((word) => luminaTextWidth(context, word, style, scaler))
        .reduce(math.max);
    final save = widest(t.decorSave, theme.labelLarge) + 2 * 14 + 2 * 8;
    final left =
        MediaQuery.sizeOf(context).width - 3 * LuminaTokens.touchMin - 8 - save;
    return scaler.scale(1) <= 1.3 &&
        widest(t.decorCustomize, theme.titleSmall) <= left;
  }

  List<Widget> _actions(AppLocalizations t) => [
    IconButton(
      key: const Key('decor-undo'),
      tooltip: t.decorUndo,
      icon: const Icon(Icons.undo_rounded),
      onPressed: _draft.canUndo && !_saving ? _draft.undo : null,
    ),
    IconButton(
      key: const Key('decor-redo'),
      tooltip: t.decorRedo,
      icon: const Icon(Icons.redo_rounded),
      onPressed: _draft.canRedo && !_saving ? _draft.redo : null,
    ),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: LuminaSpacing.sm),
      child: MediaQuery.withClampedTextScaling(
        // Como a AppBar faz ao título: a barra não cresce com a letra.
        maxScaleFactor: 1.34,
        child: FilledButton(
          key: const Key('decor-save'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14),
          ),
          onPressed: _draft.hasChanges && !_saving ? _save : null,
          child: LuminaBusyLabel(
            busy: _saving,
            busyLabel: t.decorSaving,
            child: Text(t.decorSave),
          ),
        ),
      ),
    ),
  ];

  // Disposição

  /// Computador: planta, barra do objeto e lista à esquerda, painel à direita.
  Widget _wide(AppLocalizations t, BoxConstraints box) {
    final side = math.max(
      LuminaSpacing.lg,
      (box.maxWidth - LuminaTokens.contentMaxWidth) / 2,
    );
    const panel = 360.0;
    final left = box.maxWidth - 2 * side - panel - LuminaSpacing.lg;
    // A barra do objeto fica à vista por baixo da planta.
    final tall = math.max(320.0, box.maxHeight - 250);
    final cols = widget.plan.gridCols;
    final rows = widget.plan.gridRows;
    final planWidth = [640.0, left, tall * cols / rows].reduce(math.min);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: left,
            child: SingleChildScrollView(
              key: const Key('decor-left'),
              padding: const EdgeInsets.symmetric(vertical: LuminaSpacing.md),
              child: Center(
                child: SizedBox(
                  width: math.max(planWidth, math.min(left, 420)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: LuminaSpacing.sm,
                    children: [
                      _heading(t, withList: false),
                      _keys([
                        _plan(planWidth),
                        ..._status(t),
                        if (_draft.selected != null)
                          DecorObjectBar(draft: _draft),
                      ]),
                      const SizedBox(height: LuminaSpacing.sm),
                      Semantics(
                        header: true,
                        child: Text(
                          t.decorListTitle,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      DecorObjectList(draft: _draft, premium: _premium),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: LuminaSpacing.lg),
          SizedBox(
            width: panel,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: LuminaSpacing.md),
              child: FocusTraversalGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _tabBar(t, panel),
                    Expanded(
                      child: SingleChildScrollView(
                        key: const Key('decor-panel'),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: _panel(wide: true),
                      ),
                    ),
                    if (_tabs.index == 0) _addButton(t),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Telemóvel: a planta em cima e o painel por baixo. Se o painel ficasse
  /// baixo demais, desloca-se tudo junto.
  Widget _narrow(AppLocalizations t, BoxConstraints box) {
    const margin = LuminaSpacing.md;
    final planWidth = math.min(box.maxWidth - 2 * margin, 520.0);
    final planHeight = planWidth * widget.plan.gridRows / widget.plan.gridCols;
    final big = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    // Com letra maior a barra do objeto passa a duas filas.
    final needed = DecorObjectBar.fitsOneRow(context, box.maxWidth - 2 * margin)
        ? 370
        : 430;
    final pinned = !big && box.maxHeight - planHeight >= needed;
    final plan = [
      if (box.maxWidth < LuminaTokens.compactBreakpoint && !_titleInBar(t))
        Semantics(
          header: true,
          child: Text(
            t.decorCustomize,
            key: const Key('decor-page-title'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      _heading(t, withList: true),
      _keys([_plan(planWidth), ..._status(t)]),
    ];
    final controls = [
      _tabBar(t, box.maxWidth - 2 * margin),
      if (_draft.selected != null) ...[
        const SizedBox(height: LuminaSpacing.sm),
        _keys([DecorObjectBar(draft: _draft)]),
      ],
    ];
    final panel = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: _panel(wide: false),
    );
    const sides = EdgeInsets.symmetric(horizontal: margin);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pinned)
          Padding(
            padding: sides,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [...plan, ...controls],
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            key: const Key('decor-panel'),
            padding: sides,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!pinned) ...[...plan, ...controls],
                panel,
              ],
            ),
          ),
        ),
        if (_tabs.index == 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(margin, 8, margin, 8),
            child: _addButton(t),
          ),
      ],
    );
  }

  /// Onde as setas, o R e o Escape mexem no objeto selecionado.
  Widget _keys(List<Widget> children) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _onKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: LuminaSpacing.sm,
      children: children,
    ),
  );

  // Peças

  Widget _heading(AppLocalizations t, {required bool withList}) {
    final theme = Theme.of(context);
    final text = t.decorEditing(zoneLabel(t, widget.zone.name));
    final style = theme.textTheme.titleSmall;
    final title = Semantics(
      header: true,
      child: Text(text, key: const Key('decor-heading'), style: style),
    );
    final count = t.decorCount(
      _draft.current.objects.length,
      maxObjectsPerZone,
    );
    final counter = withList
        ? TextButton.icon(
            key: const Key('decor-open-list'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: theme.textTheme.labelMedium,
            ),
            onPressed: _openList,
            icon: const Icon(Icons.list_rounded, size: 20),
            label: Text(count),
          )
        : Text(count, style: theme.textTheme.labelLarge);
    // Lado a lado se o nome couber em duas linhas; senão, um por baixo do outro.
    final scaler = MediaQuery.textScalerOf(context);
    final short =
        scaler.scale(1) <= 1.3 &&
        luminaTextWidth(context, text, style, scaler) < 260;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: LuminaTokens.touchMin),
      child: short
          ? Row(
              children: [
                Expanded(child: title),
                const SizedBox(width: LuminaSpacing.sm),
                counter,
              ],
            )
          : LuminaSplitRow(start: title, end: counter),
    );
  }

  Widget _plan(double width) {
    final t = AppLocalizations.of(context);
    return FloorplanGrid(
      plan: widget.plan,
      zones: widget.zones,
      maxWidth: width,
      decorations: {...widget.decorations, widget.zone.id: _draft.current},
      editing: FloorplanEditing(
        zone: widget.zone,
        showFurniture: _draft.ghost == null,
        builder: (context, cell) => DecorationStage(
          draft: _draft,
          cell: cell,
          label: switch (_draft.selected) {
            null => t.decorEditing(zoneLabel(t, widget.zone.name)),
            final object => describeDecorObject(t, _draft.room, object),
          },
          focusNode: _stage,
        ),
      ),
    );
  }

  /// O que se passa agora: a resposta à última ação ou o que falta resolver,
  /// e o lembrete de que ainda não está guardado.
  List<Widget> _status(AppLocalizations t) {
    final (text, error) = _message(t);
    return [
      if (_problem case final problem?)
        _StatusLine(
          text: switch (problem) {
            _Problem.failed => t.decorSaveError,
            _Problem.conflict => t.decorConflict,
            _Problem.locked => t.decorPremiumLocked,
          },
          icon: Icons.error_outline,
          error: true,
          action: switch (problem) {
            _Problem.failed => ('decor-retry', t.decorRetry, _save),
            _Problem.conflict => ('decor-reload', t.decorReload, _reload),
            _Problem.locked => ('decor-retry', t.decorRetry, _save),
          },
        ),
      if (text != null)
        _StatusLine(
          key: ValueKey((text, _draft.noticeCount)),
          text: text,
          icon: error ? Icons.error_outline : Icons.info_outline_rounded,
          error: error,
        ),
      if (_draft.hasChanges && _problem == null)
        _StatusLine(
          key: const Key('decor-preview'),
          text: t.decorPreview,
          icon: Icons.visibility_outlined,
        ),
    ];
  }

  (String?, bool) _message(AppLocalizations t) {
    final notice = _draft.notice;
    if (notice != null) {
      return (
        switch (notice) {
          DecorNotice.outside => t.decorOutside,
          DecorNotice.overlap => t.decorOverlap,
          DecorNotice.noRotation => t.decorNoRotation,
          DecorNotice.removed => t.decorRemoved,
        },
        notice.isError,
      );
    }
    switch (_draft.ghost?.placing) {
      case DecorPlacing.tooBig:
        return (t.decorTooBig, true);
      case DecorPlacing.noRoom:
        return (t.decorNoRoom, true);
      case DecorPlacing.ready || null:
        break;
    }
    if (_draft.hasMisfits) return (t.decorMisfits, true);
    if (_tabs.index == 0) {
      switch (_draft.limit) {
        case DecorLimit.space:
          return (t.decorSpaceFull(maxObjectsPerSpace), false);
        case DecorLimit.zone:
          return (t.decorZoneFull(maxObjectsPerZone), false);
        case null:
          break;
      }
    }
    return (null, false);
  }

  Widget _tabBar(AppLocalizations t, double width) => LuminaTabBar(
    key: const Key('decor-tabs'),
    controller: _tabs,
    width: width,
    labels: [t.decorTabObjects, t.decorTabFloor, t.decorTabWalls],
  );

  Widget _panel({required bool wide}) => switch (_tabs.index) {
    1 => DecorFloorChoices(
      draft: _draft,
      kind: widget.zone.kind,
      premium: _premium,
    ),
    2 => DecorWallChoices(draft: _draft, premium: _premium),
    _ => DecorCatalog(
      extra: _catalog.values,
      access: _access,
      premium: _premium,
      draft: _draft,
      search: _search,
      suggested: suggestedCategory(widget.zone.kind, _spaceKind),
      wrapCategories: wide,
      showCategories: wide || _draft.selected == null,
    ),
  };

  Catalog get _catalog => ref.watch(dynamicCatalogProvider).value ?? const {};

  late DecorAccess _access;

  DecorAccess _readAccess() {
    final access =
        ref.watch(decorAccessForSpaceProvider(widget.spaceId)).value ??
        DecorAccess.none;
    return DecorAccess(
      premium: {
        ...access.premium,
        for (final piece in _catalog.values)
          if (piece.premium) piece.key,
      },
      unlocked: access.unlocked,
      editionAccess: access.editionAccess,
      personUnlocked: access.personUnlocked,
    );
  }

  DecorPremium get _premium => DecorPremium(
    keys: _access.premium,
    // Quem oferece os artigos é o convite da pessoa e não o espaço: valem em
    // qualquer casa, e quem vive na de uma edição sem convite não os tem.
    editionName: _access.editionAccess
        ? ref.watch(editionForSpaceProvider(widget.spaceId)).value?.name ??
              AppLocalizations.of(context).editionShortName
        : null,
  );

  /// Verdade se o servidor recusou uma peça premium por desbloquear (0053).
  bool _refusedPremium(Object error) {
    if (error is! PostgrestException || error.code != '23514') return false;
    final draft = _draft.current;
    return [
      ?draft.floorKey,
      ?draft.wallColorKey,
      for (final object in draft.objects) ...[
        object.catalogKey,
        if (object.pebbles) 'pebbles_white',
      ],
    ].any((key) => !_access.canUse(key));
  }

  SpaceKind? get _spaceKind => ref
      .watch(mySpacesProvider)
      .value
      ?.where((s) => s.id == widget.spaceId)
      .firstOrNull
      ?.kind;

  Widget _addButton(AppLocalizations t) => FilledButton.icon(
    key: const Key('decor-add'),
    onPressed: _draft.ghost?.placing == DecorPlacing.ready ? _add : null,
    icon: const Icon(Icons.add_rounded),
    label: Text(t.decorAdd),
  );
}

/// Uma linha por baixo da planta, lida em voz alta assim que aparece.
class _StatusLine extends StatelessWidget {
  const _StatusLine({
    super.key,
    required this.text,
    required this.icon,
    this.error = false,
    this.action,
  });

  final String text;
  final IconData icon;
  final bool error;
  final (String key, String label, VoidCallback onTap)? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = error ? scheme.error : scheme.onSurfaceVariant;
    final line = Row(
      spacing: LuminaSpacing.sm,
      children: [
        Icon(icon, size: 20, color: color),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: error ? color : scheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    return Semantics(
      liveRegion: true,
      container: true,
      child: switch (action) {
        null => line,
        (final key, final label, final onTap) => LuminaSplitRow(
          start: line,
          end: FilledButton(
            key: Key(key),
            onPressed: onTap,
            child: Text(label),
          ),
        ),
      },
    );
  }
}
