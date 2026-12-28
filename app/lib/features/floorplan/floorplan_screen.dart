import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../data/repositories/floorplan_repository.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/floorplan.dart';
import '../../domain/models/space_member.dart';
import '../../domain/models/task.dart';
import '../../domain/models/zone_decoration.dart';
import '../../core/theme/lumina_palette.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_back_button.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../../shared/widgets/lumina_page_list.dart';
import 'decoration/plant_care.dart';
import 'daylight.dart';
import 'floorplan_grid.dart';
import 'zone_status.dart';

/// Trava partilhada pelas ações da planta (S18): enquanto uma ação está em
/// curso, as outras chamadas são ignoradas, mesmo antes de o ecrã redesenhar.
class _ActionLock extends ChangeNotifier {
  bool _busy = false;
  bool get busy => _busy;

  /// Devolve true se conseguiu começar; false se já havia uma ação em curso.
  bool tryStart() {
    if (_busy) return false;
    _busy = true;
    notifyListeners();
    return true;
  }

  void finish() {
    if (!_busy) return;
    _busy = false;
    // O ecrã pode ter saído a meio da ação.
    if (!_disposed) notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Planta simbólica do espaço: grelha de zonas, modelos e edição mínima.
class FloorplanScreen extends ConsumerStatefulWidget {
  const FloorplanScreen({super.key});

  @override
  ConsumerState<FloorplanScreen> createState() => _FloorplanScreenState();
}

class _FloorplanScreenState extends ConsumerState<FloorplanScreen> {
  bool _listOnly = false;
  final _lock = _ActionLock();

  @override
  void initState() {
    super.initState();
    _lock.addListener(_onLock);
  }

  void _onLock() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _lock.removeListener(_onLock);
    _lock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    void toSpaces() => GoRouter.maybeOf(context)?.go(AppRoutes.spaces);
    if (spaceId == null) {
      return Scaffold(
        appBar: AppBar(
          leading: const LuminaBackButton(),
          title: LuminaFitText(t.navFloorplan, oneLine: true),
        ),
        body: LuminaEmptyState(
          showLogo: true,
          title: t.dashNoSpace,
          actionLabel: t.dashChooseSpace,
          onAction: toSpaces,
        ),
      );
    }
    final members = ref.watch(spaceMembersForSpaceProvider(spaceId));
    final myId = ref.watch(authRepositoryProvider).userId;
    final isAdmin = (members.value ?? const <SpaceMember>[]).any(
      (m) => m.userId == myId && m.role == SpaceRole.admin,
    );
    return Scaffold(
      appBar: AppBar(
        leading: const LuminaBackButton(),
        title: LuminaFitText(t.navFloorplan, oneLine: true),
        actions: [
          IconButton(
            key: const Key('floorplan-view-toggle'),
            tooltip: _listOnly ? t.floorplanViewGrid : t.floorplanViewList,
            icon: Icon(
              _listOnly ? Icons.grid_view_outlined : Icons.view_list_outlined,
            ),
            onPressed: () => setState(() => _listOnly = !_listOnly),
          ),
          if (isAdmin) ...[
            IconButton(
              key: const Key('floorplan-templates'),
              tooltip: t.floorplanApply,
              icon: const Icon(Icons.dashboard_customize),
              onPressed: _lock.busy
                  ? null
                  : () => _pickTemplate(context, ref, spaceId, _lock),
            ),
            IconButton(
              key: const Key('floorplan-add'),
              tooltip: t.floorplanAdd,
              icon: const Icon(Icons.add),
              onPressed: _lock.busy
                  ? null
                  : () => _addZone(context, ref, spaceId, _lock),
            ),
          ],
        ],
      ),
      body: _FloorplanBody(
        spaceId: spaceId,
        isAdmin: isAdmin,
        listOnly: _listOnly,
        lock: _lock,
      ),
    );
  }
}

class _FloorplanBody extends ConsumerStatefulWidget {
  const _FloorplanBody({
    required this.spaceId,
    required this.isAdmin,
    required this.listOnly,
    required this.lock,
  });
  final String spaceId;
  final bool isAdmin;
  final bool listOnly;
  final _ActionLock lock;

  @override
  ConsumerState<_FloorplanBody> createState() => _FloorplanBodyState();
}

class _FloorplanBodyState extends ConsumerState<_FloorplanBody> {
  String? _selectedZoneId;

  @override
  Widget build(BuildContext context) {
    final spaceId = widget.spaceId;
    final isAdmin = widget.isAdmin;
    final listOnly = widget.listOnly;
    final lock = widget.lock;
    final t = AppLocalizations.of(context);
    final plan = ref.watch(floorplanForSpaceProvider(spaceId));
    final zones = ref.watch(zonesForSpaceProvider(spaceId));
    final decorations = ref.watch(zoneDecorationsForSpaceProvider(spaceId));
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(floorplanForSpaceProvider(spaceId));
        ref.invalidate(zonesForSpaceProvider(spaceId));
        ref.invalidate(zoneDecorationsForSpaceProvider(spaceId));
        ref.invalidate(tasksForSpaceProvider(spaceId));
        try {
          await Future.wait([
            ref.read(floorplanForSpaceProvider(spaceId).future),
            ref.read(zonesForSpaceProvider(spaceId).future),
            ref.read(zoneDecorationsForSpaceProvider(spaceId).future),
            ref.read(tasksForSpaceProvider(spaceId).future),
          ]);
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  friendlyErrorMessage(t, e, fallback: t.floorplanLoadError),
                ),
              ),
            );
          }
        }
      },
      child: plan.when(
        loading: () => const LuminaLoading(),
        error: (e, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            LuminaLoadError(
              message: t.floorplanLoadError,
              error: e,
              onRetry: () {
                ref.invalidate(floorplanForSpaceProvider(spaceId));
                ref.invalidate(zonesForSpaceProvider(spaceId));
              },
            ),
          ],
        ),
        data: (fp) {
          if (zones.hasError) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                LuminaLoadError(
                  message: t.floorplanLoadError,
                  error: zones.error,
                  onRetry: () => ref.invalidate(zonesForSpaceProvider(spaceId)),
                ),
              ],
            );
          }
          // Espera pela decoração para a planta não mudar de aspeto a meio. Se
          // ela falhar, a planta abre na mesma, com o aspeto de sempre.
          if ((zones.isLoading && !zones.hasValue) ||
              (decorations.isLoading &&
                  !decorations.hasValue &&
                  !decorations.hasError)) {
            return const LuminaLoading();
          }
          final decorated =
              decorations.value ?? const <String, ZoneDecoration>{};
          final items = zones.value ?? const <Zone>[];
          if (fp == null) {
            return LuminaPageList(
              physics: const AlwaysScrollableScrollPhysics(),
              top: LuminaSpacing.xl,
              children: [
                LuminaEmptyState(
                  key: const Key('floorplan-empty'),
                  icon: Icons.grid_view_outlined,
                  title: t.floorplanEmpty,
                  actionKey: const Key('floorplan-apply'),
                  actionLabel: isAdmin ? t.floorplanApply : null,
                  onAction: lock.busy
                      ? null
                      : () => _pickTemplate(context, ref, spaceId, lock),
                  secondaryActionKey: const Key('floorplan-blank'),
                  secondaryActionLabel: isAdmin ? t.floorplanBlank : null,
                  onSecondaryAction: lock.busy
                      ? null
                      : () => _startBlank(context, ref, spaceId, lock),
                ),
              ],
            );
          }
          final tasks = ref.watch(tasksForSpaceProvider(spaceId));
          final knowledge = _knowledge(
            tasks,
            ref.watch(spaceMembersForSpaceProvider(spaceId)),
            ref.watch(authRepositoryProvider).userId,
          );
          final statuses = ZoneStatus.of(
            zoneIds: [for (final z in items) z.id],
            knowledge: knowledge,
            tasks: tasks.value ?? const [],
            decorations: decorated,
            now: ref.watch(clockProvider)(),
          );
          final marks = {for (final status in statuses.values) ...status.marks};

          final activeZoneId = items.any((z) => z.id == _selectedZoneId)
              ? _selectedZoneId
              : (items.isNotEmpty ? items.first.id : null);

          final rows = [
            for (final z in items)
              ListTile(
                key: Key('floorplan-item-${z.id}'),
                contentPadding: EdgeInsets.zero,
                leading: LuminaZoneFurniture(
                  kind: z.kind,
                  size: 40,
                  showBackdrop: true,
                ),
                title: Text(zoneLabel(t, z.name)),
                subtitle: Text(
                  _zoneSubtitle(
                    t,
                    z,
                    statuses[z.id]!,
                    decorated[z.id] ?? ZoneDecoration.none,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  setState(() => _selectedZoneId = z.id);
                  _openZone(context, ref, spaceId, fp, items, z);
                },
              ),
          ];
          return LuminaPageList(
            key: listOnly ? const Key('floorplan-accessible-list') : null,
            physics: const AlwaysScrollableScrollPhysics(),
            top: LuminaSpacing.sm,
            children: [
              if (decorations.hasError)
                LuminaInlineError(
                  key: const Key('floorplan-decor-error'),
                  message: t.decorLoadError,
                  error: decorations.error,
                  onRetry: () =>
                      ref.invalidate(zoneDecorationsForSpaceProvider(spaceId)),
                ),
              if (tasks.hasError && !tasks.isLoading)
                LuminaInlineError(
                  key: const Key('floorplan-tasks-error'),
                  message: tasks.hasValue
                      ? t.errorShowingPrevious
                      : t.floorplanTasksError,
                  error: tasks.error,
                  onRetry: () => ref.invalidate(tasksForSpaceProvider(spaceId)),
                ),
              if (listOnly)
                ...rows
              else
                LuminaTwoColumns(
                  left: [
                    DaylightBuilder(
                      builder: (context, phase) => Column(
                        spacing: 10,
                        children: [
                          FloorplanGrid(
                            plan: fp,
                            zones: items,
                            decorations: decorated,
                            selectedZoneId: activeZoneId,
                            statuses: statuses,
                            phase: phase,
                            onZoneTap: (z) {
                              setState(() => _selectedZoneId = z.id);
                              _openZone(context, ref, spaceId, fp, items, z);
                            },
                          ),
                          _FloorplanLegend(
                            selectedLabel: t.floorplanLegendSelected,
                            marks: [
                              for (final mark in ZoneMark.values)
                                if (marks.contains(mark))
                                  (mark, zoneMarkLabel(t, mark, knowledge)),
                            ],
                            phase: phase,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  right: rows,
                ),
            ],
          );
        },
      ),
    );
  }
}

/// O que se pode dizer das tarefas: sem a lista, nunca «Em dia».
ZoneTasksKnowledge _knowledge(
  AsyncValue<List<Task>> tasks,
  AsyncValue<List<SpaceMember>> members,
  String? myId,
) {
  if (!tasks.hasValue) {
    return tasks.hasError && !tasks.isLoading
        ? ZoneTasksKnowledge.unknown
        : ZoneTasksKnowledge.checking;
  }
  final list = members.value;
  if (list == null) {
    // Sem os membros não se sabe se faltam tarefas de outros.
    return members.isLoading
        ? ZoneTasksKnowledge.checking
        : ZoneTasksKnowledge.own;
  }
  return list.any((m) => m.userId == myId && !m.canSeeOthersTasks)
      ? ZoneTasksKnowledge.own
      : ZoneTasksKnowledge.all;
}

String _zoneSubtitle(
  AppLocalizations t,
  Zone z,
  ZoneStatus status,
  ZoneDecoration decoration,
) {
  final objects = decoration.known.length;
  final name = zoneLabel(t, z.name).trim().toLowerCase();
  final kind = zoneKindLabel(t, z.kind).trim().toLowerCase();
  return [
    if (name != kind) zoneKindLabel(t, z.kind),
    ...status.texts(t),
    if (objects > 0) t.decorObjectCount(objects),
  ].join(' · ');
}

class _FloorplanLegend extends StatelessWidget {
  const _FloorplanLegend({
    required this.selectedLabel,
    required this.marks,
    required this.phase,
  });

  final String selectedLabel;

  /// Só os selos que estão à vista na planta.
  final List<(ZoneMark, String)> marks;
  final DayPhase? phase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Wrap(
      key: const Key('floorplan-legend'),
      spacing: 16,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CustomPaint(
                painter: _MiniCornerIconPainter(color: accent),
              ),
            ),
            const SizedBox(width: 6),
            Text(selectedLabel, style: theme.textTheme.labelSmall),
          ],
        ),
        for (final (mark, label) in marks)
          Row(
            key: Key('floorplan-legend-${mark.name}'),
            mainAxisSize: MainAxisSize.min,
            children: [
              ZoneMarkBadge(mark, ground: context.palette),
              const SizedBox(width: 5),
              Flexible(child: Text(label, style: theme.textTheme.labelSmall)),
            ],
          ),
        if (phase case final phase?)
          Row(
            key: const Key('floorplan-daylight'),
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(phase.icon, size: 16, color: theme.colorScheme.onSurface),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  phase.label(AppLocalizations.of(context)),
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _MiniCornerIconPainter extends CustomPainter {
  const _MiniCornerIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const arm = 4.5;
    const i = 1.5;
    final path = Path()
      ..moveTo(i, i + arm)
      ..lineTo(i, i)
      ..lineTo(i + arm, i)
      ..moveTo(size.width - i - arm, i)
      ..lineTo(size.width - i, i)
      ..lineTo(size.width - i, i + arm)
      ..moveTo(i, size.height - i - arm)
      ..lineTo(i, size.height - i)
      ..lineTo(i + arm, size.height - i)
      ..moveTo(size.width - i - arm, size.height - i)
      ..lineTo(size.width - i, size.height - i)
      ..lineTo(size.width - i, size.height - i - arm);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _MiniCornerIconPainter old) =>
      old.color != color;
}

Future<void> _reload(ProviderContainer container, String spaceId) async {
  container.invalidate(floorplanForSpaceProvider(spaceId));
  container.invalidate(zonesForSpaceProvider(spaceId));
  container.invalidate(zoneDecorationsForSpaceProvider(spaceId));
  await Future.wait([
    container.read(floorplanForSpaceProvider(spaceId).future),
    container.read(zonesForSpaceProvider(spaceId).future),
  ]);
}

Future<void> _startBlank(
  BuildContext context,
  WidgetRef ref,
  String spaceId,
  _ActionLock lock,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  if (!lock.tryStart()) return;
  final t = AppLocalizations.of(context);
  try {
    await container.read(floorplanRepositoryProvider).createEmpty(spaceId);
    await _reload(container, spaceId);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.floorplanBlankError)));
    }
  } finally {
    lock.finish();
  }
}

Future<void> _pickTemplate(
  BuildContext context,
  WidgetRef ref,
  String spaceId,
  _ActionLock lock,
) async {
  if (!lock.tryStart()) return;
  try {
    await _pickTemplateLocked(context, ref, spaceId);
  } finally {
    lock.finish();
  }
}

Future<void> _pickTemplateLocked(
  BuildContext context,
  WidgetRef ref,
  String spaceId,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final t = AppLocalizations.of(context);
  List<FloorplanTemplate> templates;
  try {
    templates = await container.read(floorplanTemplatesProvider.future);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.floorplanApplyError)));
    }
    return;
  }
  if (!context.mounted) return;
  final spaces = container.read(mySpacesProvider).value ?? const [];
  final kind = spaces.where((s) => s.id == spaceId).firstOrNull?.kind;
  final sorted = sortTemplates([...templates], prefer: kind);
  final chosen = await openDialog<FloorplanTemplate>(
    context,
    builder: (ctx) => LuminaFormDialog(
      title: t.floorplanApplyTitle,
      icon: Icons.dashboard_customize_outlined,
      children: [
        Text(t.floorplanApplyHint),
        if (sorted.isEmpty)
          Text(t.floorplanApplyError)
        else
          Column(
            children: [
              for (final tpl in sorted)
                ListTile(
                  key: Key('floorplan-template-${tpl.id}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(templateLabel(t, tpl.nameKey)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => closeDialog(ctx, tpl),
                ),
            ],
          ),
      ],
    ),
  );
  if (chosen == null || !context.mounted) return;
  // S17: se já há planta com zonas, avisar e pedir confirmação, porque o
  // modelo apaga as zonas atuais e as tarefas e regras da Luma ligadas a
  // elas ficam sem zona (zone_id passa a null na base de dados).
  bool replacesZones;
  try {
    final plan = await container.read(
      floorplanForSpaceProvider(spaceId).future,
    );
    final zones = await container.read(zonesForSpaceProvider(spaceId).future);
    replacesZones = plan != null && zones.isNotEmpty;
  } catch (_) {
    // Sem saber o estado atual, é mais seguro pedir confirmação.
    replacesZones = true;
  }
  if (!context.mounted) return;
  if (replacesZones) {
    final ok = await confirmAction(
      context,
      title: t.floorplanApplyConfirmTitle,
      body: [
        t.floorplanApplyConfirmBody,
        if (_hasDecoration(container, spaceId))
          t.floorplanApplyDecoratedWarning,
      ].join(' '),
      confirmLabel: t.floorplanApplyConfirmAction,
      bodyKey: const Key('floorplan-apply-confirm'),
      confirmKey: const Key('floorplan-apply-confirm-ok'),
      cancelKey: const Key('floorplan-apply-cancel'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
  }
  try {
    await container
        .read(floorplanRepositoryProvider)
        .applyTemplate(spaceId, chosen.id);
    // As tarefas e as regras da Luma perderam a zona: recarregar essas listas.
    container.invalidate(tasksForSpaceProvider(spaceId));
    container.invalidate(lumaRulesForSpaceProvider(spaceId));
    container.invalidate(lumaProposalsForSpaceProvider(spaceId));
    container.invalidate(myDashboardProvider(spaceId));
    container.invalidate(spaceDashboardProvider(spaceId));
    await _reload(container, spaceId);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.floorplanApplyError)));
    }
  }
}

Future<void> _addZone(
  BuildContext context,
  WidgetRef ref,
  String spaceId,
  _ActionLock lock,
) async {
  if (!lock.tryStart()) return;
  try {
    await _addZoneLocked(context, ref, spaceId);
  } finally {
    lock.finish();
  }
}

Future<void> _addZoneLocked(
  BuildContext context,
  WidgetRef ref,
  String spaceId,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final t = AppLocalizations.of(context);
  void showLoadError(Object e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          friendlyErrorMessage(t, e, fallback: t.floorplanLoadError),
        ),
      ),
    );
  }

  Floorplan? plan;
  try {
    plan = await container.read(floorplanForSpaceProvider(spaceId).future);
  } catch (e) {
    showLoadError(e);
    return;
  }
  if (plan == null) {
    try {
      plan = await container
          .read(floorplanRepositoryProvider)
          .createEmpty(spaceId);
      await _reload(container, spaceId);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.floorplanBlankError)));
      }
      return;
    }
  }
  if (!context.mounted) return;
  final List<Zone> zones;
  try {
    zones = await container.read(zonesForSpaceProvider(spaceId).future);
  } catch (e) {
    showLoadError(e);
    return;
  }
  if (!context.mounted) return;
  final spot =
      suggestZonePlacement(
        existing: zones,
        cols: plan.gridCols,
        rows: plan.gridRows,
      ) ??
      (x: 0, y: 0);
  await _editZoneDialog(
    context,
    ref,
    spaceId: spaceId,
    plan: plan,
    existing: zones,
    initial: Zone(
      id: '',
      floorplanId: plan.id,
      spaceId: spaceId,
      name: '',
      kind: ZoneKind.other,
      x: spot.x,
      y: spot.y,
      width: 3,
      height: 3,
      sortOrder: zones.length,
    ),
    isNew: true,
  );
}

Future<void> _openZone(
  BuildContext context,
  WidgetRef ref,
  String spaceId,
  Floorplan plan,
  List<Zone> existing,
  Zone zone,
) async {
  await _editZoneDialog(
    context,
    ref,
    spaceId: spaceId,
    plan: plan,
    existing: existing,
    initial: zone,
    isNew: false,
  );
}

Future<void> _editZoneDialog(
  BuildContext context,
  WidgetRef ref, {
  required String spaceId,
  required Floorplan plan,
  required List<Zone> existing,
  required Zone initial,
  required bool isNew,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final members =
      container.read(spaceMembersForSpaceProvider(spaceId)).value ?? [];
  final myId = container.read(authRepositoryProvider).userId;
  final isAdmin = members.any(
    (m) => m.userId == myId && m.role == SpaceRole.admin,
  );
  final router = GoRouter.maybeOf(context);
  await openDialog<void>(
    context,
    barrierDismissible: false,
    builder: (ctx) => _ZoneDialog(
      decorated: _hasDecoration(container, spaceId, initial.id),
      hasPlants:
          container
              .read(zoneDecorationsForSpaceProvider(spaceId))
              .value?[initial.id]
              ?.plants
              .isNotEmpty ??
          false,
      onCustomize: isNew || router == null
          ? null
          : () => router.go(AppRoutes.customizeZone(initial.id)),
      plan: plan,
      existing: existing,
      initial: initial,
      isNew: isNew,
      readOnly: !isAdmin,
      onSave: (zone) async {
        final repo = container.read(floorplanRepositoryProvider);
        if (isNew) {
          await repo.createZone(
            floorplanId: zone.floorplanId,
            spaceId: zone.spaceId,
            name: zone.name,
            kind: zone.kind,
            x: zone.x,
            y: zone.y,
            width: zone.width,
            height: zone.height,
            sortOrder: zone.sortOrder,
          );
        } else {
          await repo.updateZone(zone);
        }
        await _reload(container, spaceId);
      },
      onDelete: isNew
          ? null
          : () async {
              await container
                  .read(floorplanRepositoryProvider)
                  .deleteZone(initial.id);
              // As tarefas e as regras da Luma ficam sem zona (K3).
              container.invalidate(tasksForSpaceProvider(spaceId));
              container.invalidate(lumaRulesForSpaceProvider(spaceId));
              container.invalidate(lumaProposalsForSpaceProvider(spaceId));
              container.invalidate(myDashboardProvider(spaceId));
              container.invalidate(spaceDashboardProvider(spaceId));
              await _reload(container, spaceId);
            },
    ),
  );
}

/// Verdade se há decoração guardada na divisão, ou em qualquer uma do espaço.
/// Se não se conseguiu ler, conta que sim: mais vale avisar a mais.
bool _hasDecoration(
  ProviderContainer container,
  String spaceId, [
  String? zoneId,
]) {
  final decorations = container.read(zoneDecorationsForSpaceProvider(spaceId));
  if (!decorations.hasValue) return true;
  return zoneId == null
      ? decorations.requireValue.isNotEmpty
      : decorations.requireValue.containsKey(zoneId);
}

class _ZoneDialog extends StatefulWidget {
  const _ZoneDialog({
    required this.plan,
    required this.existing,
    required this.initial,
    required this.isNew,
    required this.readOnly,
    required this.onSave,
    this.onDelete,
    this.onCustomize,
    this.decorated = false,
    this.hasPlants = false,
  });
  final Floorplan plan;
  final List<Zone> existing;
  final Zone initial;
  final bool isNew;
  final bool readOnly;
  final Future<void> Function(Zone zone) onSave;
  final Future<void> Function()? onDelete;

  /// Abre o editor da decoração, depois de este diálogo se fechar.
  final VoidCallback? onCustomize;

  /// A divisão tem chão, cor ou objetos que se perdem ao apagá-la.
  final bool decorated;

  /// A divisão tem plantas para regar e podar.
  final bool hasPlants;

  @override
  State<_ZoneDialog> createState() => _ZoneDialogState();
}

class _ZoneDialogState extends State<_ZoneDialog> {
  late final TextEditingController _name;
  late final TextEditingController _x;
  late final TextEditingController _y;
  late final TextEditingController _width;
  late final TextEditingController _height;
  late ZoneKind _kind;
  String? _error;
  bool _busy = false;

  /// S20: texto mostrado no campo do nome quando o diálogo abriu.
  String? _shownName;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _x = TextEditingController(text: '${widget.initial.x}');
    _y = TextEditingController(text: '${widget.initial.y}');
    _width = TextEditingController(text: '${widget.initial.width}');
    _height = TextEditingController(text: '${widget.initial.height}');
    _kind = widget.initial.kind;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shownName != null) return;
    // S20: uma chave de modelo (ex.: zone.kitchen) aparece traduzida.
    _shownName = widget.isNew
        ? ''
        : zoneLabel(AppLocalizations.of(context), widget.initial.name);
    _name.text = _shownName!;
  }

  @override
  void dispose() {
    _name.dispose();
    _x.dispose();
    _y.dispose();
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  /// S20: se o nome mostrado não mudou, mantém o valor guardado (a chave
  /// original); se mudou, guarda o texto novo escrito pelo utilizador.
  String _nameToSave() {
    final typed = _name.text.trim();
    if (!widget.isNew && _shownName != null && typed == _shownName!.trim()) {
      return widget.initial.name;
    }
    return typed;
  }

  Zone _draft() => Zone(
    id: widget.initial.id,
    floorplanId: widget.initial.floorplanId,
    spaceId: widget.initial.spaceId,
    name: _nameToSave(),
    kind: _kind,
    x: int.tryParse(_x.text.trim()) ?? -1,
    y: int.tryParse(_y.text.trim()) ?? -1,
    width: int.tryParse(_width.text.trim()) ?? 0,
    height: int.tryParse(_height.text.trim()) ?? 0,
    sortOrder: widget.initial.sortOrder,
  );

  String _issueText(AppLocalizations t, ZonePlacementIssue issue) =>
      switch (issue) {
        ZonePlacementIssue.name => t.floorplanZoneNameInvalid,
        ZonePlacementIssue.bounds => t.floorplanZoneBounds,
        ZonePlacementIssue.overlap => t.floorplanZoneOverlap,
      };

  Future<void> _save() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    final zone = _draft();
    final issue = zonePlacementIssue(
      name: zone.name,
      zone: zone,
      cols: widget.plan.gridCols,
      rows: widget.plan.gridRows,
      others: widget.existing,
    );
    if (issue != null) {
      setState(() => _error = _issueText(t, issue));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(zone);
      if (mounted) closeDialog(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = t.floorplanSaveError;
        });
      }
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: t.floorplanZoneDeleteConfirmTitle,
      body: widget.decorated
          ? t.floorplanZoneDeleteDecoratedBody
          : t.floorplanZoneDeleteConfirmBody,
      confirmLabel: t.floorplanZoneDeleteConfirmAction,
      confirmKey: const Key('floorplan-zone-delete-confirm'),
      destructive: true,
    );
    if (!ok || !mounted || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onDelete!();
      if (mounted) closeDialog(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = t.floorplanDeleteError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    if (widget.readOnly) return _readOnly(t);
    return LuminaFormDialog(
      title: widget.isNew ? t.floorplanAdd : t.floorplanEdit,
      icon: widget.isNew ? Icons.add_home_outlined : Icons.edit_outlined,
      busy: _busy,
      error: _error,
      errorKey: const Key('floorplan-zone-error'),
      submitKey: const Key('floorplan-zone-save'),
      submitLabel: t.floorplanZoneSave,
      onSubmit: _save,
      children: [
        if (widget.hasPlants) _plants(),
        TextField(
          key: const Key('floorplan-zone-name'),
          controller: _name,
          decoration: InputDecoration(labelText: t.floorplanZoneName),
          textInputAction: TextInputAction.next,
        ),
        luminaDropdown<ZoneKind>(
          context,
          key: const Key('floorplan-zone-kind'),
          label: t.floorplanZoneKind,
          value: _kind,
          options: [for (final k in ZoneKind.values) (k, zoneKindLabel(t, k))],
          onChanged: _busy ? null : (k) => setState(() => _kind = k!),
        ),
        Row(
          spacing: LuminaSpacing.sm,
          children: [
            _number('floorplan-zone-x', _x, t.floorplanZoneX),
            _number('floorplan-zone-y', _y, t.floorplanZoneY),
          ],
        ),
        Row(
          spacing: LuminaSpacing.sm,
          children: [
            _number('floorplan-zone-width', _width, t.floorplanZoneWidth),
            _number('floorplan-zone-height', _height, t.floorplanZoneHeight),
          ],
        ),
        if (widget.onCustomize != null)
          OutlinedButton.icon(
            key: const Key('floorplan-zone-customize'),
            onPressed: _busy
                ? null
                : () {
                    closeDialog(context);
                    widget.onCustomize!();
                  },
            icon: const Icon(Icons.palette_outlined),
            label: Text(t.decorCustomize),
          ),
        if (widget.onDelete != null)
          OutlinedButton.icon(
            key: const Key('floorplan-zone-delete'),
            style: luminaDestructiveOutlineStyle(context),
            onPressed: _busy ? null : _delete,
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(t.floorplanZoneDelete),
          ),
      ],
    );
  }

  Widget _plants() =>
      PlantCareList(spaceId: widget.initial.spaceId, zoneId: widget.initial.id);

  Widget _number(String key, TextEditingController controller, String label) =>
      Expanded(
        child: TextField(
          key: Key(key),
          controller: controller,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: label),
        ),
      );

  /// Quem não é admin lê a zona como texto, sem campos apagados.
  Widget _readOnly(AppLocalizations t) {
    final zone = widget.initial;
    Widget fact(String label, String value) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(value),
    );
    return LuminaFormDialog(
      title: zoneLabel(t, zone.name),
      icon: Icons.grid_view_rounded,
      children: [
        if (widget.hasPlants) _plants(),
        Column(
          children: [
            fact(t.floorplanZoneKind, zoneKindLabel(t, zone.kind)),
            Row(
              children: [
                Expanded(child: fact(t.floorplanZoneX, '${zone.x}')),
                Expanded(child: fact(t.floorplanZoneY, '${zone.y}')),
              ],
            ),
            Row(
              children: [
                Expanded(child: fact(t.floorplanZoneWidth, '${zone.width}')),
                Expanded(child: fact(t.floorplanZoneHeight, '${zone.height}')),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
