import 'dart:math' as math;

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
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_back_button.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../../shared/widgets/lumina_page_list.dart';
import 'zone_floor.dart';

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
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(floorplanForSpaceProvider(spaceId));
        ref.invalidate(zonesForSpaceProvider(spaceId));
        try {
          await Future.wait([
            ref.read(floorplanForSpaceProvider(spaceId).future),
            ref.read(zonesForSpaceProvider(spaceId).future),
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
        error: (_, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            LuminaLoadError(
              message: t.floorplanLoadError,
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
                  onRetry: () => ref.invalidate(zonesForSpaceProvider(spaceId)),
                ),
              ],
            );
          }
          if (zones.isLoading && !zones.hasValue) {
            return const LuminaLoading();
          }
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
          final tasks =
              ref.watch(tasksForSpaceProvider(spaceId)).value ?? const <Task>[];
          final openByZone = <String, int>{};
          for (final task in tasks) {
            if (task.zoneId != null &&
                (task.status == TaskStatus.todo ||
                    task.status == TaskStatus.inProgress)) {
              openByZone[task.zoneId!] = (openByZone[task.zoneId!] ?? 0) + 1;
            }
          }
          String statusLabelFor(Zone z) {
            final count = openByZone[z.id] ?? 0;
            return count == 0
                ? t.floorplanZoneOk
                : t.floorplanZonePending(count);
          }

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
                subtitle: Text(_zoneSubtitle(t, z, statusLabelFor(z))),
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
              if (listOnly)
                ...rows
              else
                LuminaTwoColumns(
                  left: [
                    _FloorplanGrid(
                      plan: fp,
                      zones: items,
                      selectedZoneId: activeZoneId,
                      openByZone: openByZone,
                      statusFor: statusLabelFor,
                      onZoneTap: (z) {
                        setState(() => _selectedZoneId = z.id);
                        _openZone(context, ref, spaceId, fp, items, z);
                      },
                    ),
                    const SizedBox(height: 10),
                    _FloorplanLegend(
                      selectedLabel: t.floorplanLegendSelected,
                      okLabel: t.floorplanZoneOk,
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

String _zoneSubtitle(AppLocalizations t, Zone z, String status) {
  final name = zoneLabel(t, z.name).trim().toLowerCase();
  final kind = zoneKindLabel(t, z.kind).trim().toLowerCase();
  if (name == kind) return status;
  return '${zoneKindLabel(t, z.kind)} · $status';
}

class _FloorplanLegend extends StatelessWidget {
  const _FloorplanLegend({required this.selectedLabel, required this.okLabel});

  final String selectedLabel;
  final String okLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? LuminaTokens.turquesa : LuminaTokens.verdeProfundo;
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
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_rounded, size: 15, color: accent),
            const SizedBox(width: 5),
            Text(okLabel, style: theme.textTheme.labelSmall),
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

/// Área de toque de uma divisão: pelo menos 48 dp de lado, sem sair da planta.
/// Num telemóvel uma divisão com uma só linha fica com 18 dp de altura.
Rect _touchRect(Rect cell, Size plan) {
  final width = math.max(
    cell.width,
    math.min(LuminaTokens.touchMin, plan.width),
  );
  final height = math.max(
    cell.height,
    math.min(LuminaTokens.touchMin, plan.height),
  );
  return Rect.fromLTWH(
    (cell.center.dx - width / 2).clamp(0, math.max(0, plan.width - width)),
    (cell.center.dy - height / 2).clamp(0, math.max(0, plan.height - height)),
    width,
    height,
  );
}

class _FloorplanGrid extends StatelessWidget {
  const _FloorplanGrid({
    required this.plan,
    required this.zones,
    required this.selectedZoneId,
    required this.openByZone,
    required this.statusFor,
    required this.onZoneTap,
  });
  final Floorplan plan;
  final List<Zone> zones;
  final String? selectedZoneId;
  final Map<String, int> openByZone;
  final String Function(Zone zone) statusFor;
  final void Function(Zone zone) onZoneTap;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final outerWall = isDark
        ? LuminaTokens.escuroBorda
        : LuminaTokens.azulPetroleo.withValues(alpha: 0.72);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: AspectRatio(
          aspectRatio: plan.gridCols / plan.gridRows,
          child: LayoutBuilder(
            builder: (context, c) {
              final inner = Size(c.maxWidth - 8, c.maxHeight - 8);
              final cell = (inner.width / plan.gridCols).clamp(1.0, 200.0);
              // As mais pequenas ficam por cima, para a área de toque delas
              // ganhar à da vizinha grande.
              final bySize = [...zones]
                ..sort((a, b) => _area(b).compareTo(_area(a)));
              return Container(
                key: const Key('floorplan-grid'),
                decoration: BoxDecoration(
                  color: isDark
                      ? LuminaTokens.escuroSuperficie
                      : LuminaTokens.superficieSuave,
                  borderRadius: BorderRadius.circular(LuminaRadius.md),
                  border: Border.all(color: outerWall, width: 4),
                  boxShadow: isDark
                      ? const []
                      : const [
                          BoxShadow(
                            color: LuminaTokens.sombraPlanta,
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    for (final z in bySize) _zone(t, z, cell, inner),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _FloorplanWallsPainter(
                            plan: plan,
                            zones: zones,
                            cell: cell,
                            wallColor: isDark
                                ? LuminaTokens.escuroBorda.withValues(
                                    alpha: 0.72,
                                  )
                                : LuminaTokens.azulPetroleo.withValues(
                                    alpha: 0.48,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _zone(AppLocalizations t, Zone z, double cell, Size inner) {
    final visible = Rect.fromLTWH(
      z.x * cell + 2.5,
      z.y * cell + 2.5,
      math.max(12, z.width * cell - 5),
      math.max(12, z.height * cell - 5),
    );
    final touch = _touchRect(visible, inner);
    return Positioned.fromRect(
      rect: touch,
      child: Semantics(
        container: true,
        button: true,
        selected: z.id == selectedZoneId,
        label:
            '${zoneLabel(t, z.name)}, ${zoneKindLabel(t, z.kind)}, ${statusFor(z)}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: () => onZoneTap(z),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              math.max(0, visible.left - touch.left),
              math.max(0, visible.top - touch.top),
              math.max(0, touch.right - visible.right),
              math.max(0, touch.bottom - visible.bottom),
            ),
            child: _FloorplanZoneCell(
              zone: z,
              label: zoneLabel(t, z.name),
              selected: z.id == selectedZoneId,
              isOk: (openByZone[z.id] ?? 0) == 0,
              onTap: () => onZoneTap(z),
            ),
          ),
        ),
      ),
    );
  }
}

int _area(Zone zone) => zone.width * zone.height;

/// Desenha divisorias internas entre divisoes com pequenas aberturas de porta.
class _FloorplanWallsPainter extends CustomPainter {
  const _FloorplanWallsPainter({
    required this.plan,
    required this.zones,
    required this.cell,
    required this.wallColor,
  });

  final Floorplan plan;
  final List<Zone> zones;
  final double cell;
  final Color wallColor;

  @override
  void paint(Canvas canvas, Size size) {
    final wall = Paint()
      ..color = wallColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    for (final z in zones) {
      final left = z.x * cell;
      final top = z.y * cell;
      final right = (z.x + z.width) * cell;
      final bottom = (z.y + z.height) * cell;
      final doorGap = (cell * 0.42).clamp(10.0, 22.0);

      // Divisoria interna direita (quando nao encosta a parede exterior)
      if (z.x + z.width < plan.gridCols) {
        final midY = (top + bottom) / 2;
        if (bottom - top > doorGap + 12) {
          canvas.drawLine(
            Offset(right, top + 2),
            Offset(right, midY - doorGap / 2),
            wall,
          );
          canvas.drawLine(
            Offset(right, midY + doorGap / 2),
            Offset(right, bottom - 2),
            wall,
          );
        } else {
          canvas.drawLine(
            Offset(right, top + 2),
            Offset(right, bottom - 2),
            wall,
          );
        }
      }

      // Divisoria interna inferior (quando nao encosta a parede exterior)
      if (z.y + z.height < plan.gridRows) {
        final midX = (left + right) / 2;
        if (right - left > doorGap + 12) {
          canvas.drawLine(
            Offset(left + 2, bottom),
            Offset(midX - doorGap / 2, bottom),
            wall,
          );
          canvas.drawLine(
            Offset(midX + doorGap / 2, bottom),
            Offset(right - 2, bottom),
            wall,
          );
        } else {
          canvas.drawLine(
            Offset(left + 2, bottom),
            Offset(right - 2, bottom),
            wall,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FloorplanWallsPainter old) =>
      old.zones != zones || old.cell != cell || old.wallColor != wallColor;
}

class _FloorplanZoneCell extends StatelessWidget {
  const _FloorplanZoneCell({
    required this.zone,
    required this.label,
    required this.selected,
    required this.isOk,
    required this.onTap,
  });

  final Zone zone;
  final String label;
  final bool selected;
  final bool isOk;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(6),
    );
    return Material(
      color: zoneFill(zone.kind, isDark: isDark),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('floorplan-zone-${zone.id}'),
        customBorder: shape,
        onTap: onTap,
        // O nome e o estado já vêm na etiqueta da divisão.
        child: ExcludeSemantics(
          child: CustomPaint(
            painter: ZoneFloorPainter(kind: zone.kind, isDark: isDark),
            child: LayoutBuilder(builder: _content),
          ),
        ),
      ),
    );
  }

  /// Nome inteiro em cima, móvel no espaço que sobra e selo no canto de baixo.
  /// As divisões não crescem com a letra: o nome passa à linha seguinte e, se
  /// uma palavra não couber, encolhe um pouco. Um nome comprido demais para a
  /// divisão está completo na lista ao lado da planta.
  Widget _content(BuildContext context, BoxConstraints box) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final width = box.maxWidth;
    final height = box.maxHeight;
    // Uma divisão com uma só linha tem 18 dp de altura num telemóvel: o nome
    // vai ao meio, com o selo ao lado.
    final slim = height < 36;
    final badge = isOk ? _okBadge(isDark, small: slim || width < 56) : null;
    final style = Theme.of(context).textTheme.labelSmall!.copyWith(
      color: isDark ? LuminaTokens.marfim : LuminaTokens.azulPetroleo,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    );
    final edge = width < 72 ? 5.0 : 8.0;
    final room = width - 2 * edge - (slim && isOk ? 18 : 0);
    final scaler = _nameScaler(
      context,
      style,
      room,
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: slim ? 1 : 1.3),
    );

    if (slim) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: edge),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
                textScaler: scaler,
              ),
            ),
            ?badge,
          ],
        ),
      );
    }

    final line = scaler.scale(style.fontSize!) * style.height!;
    // Reticências antes de uma palavra partida a meio.
    final wholeWords = _widestWord(context, style, scaler) <= room;
    final maxLines = wholeWords
        ? ((height - 10) / line).floor().clamp(1, 3)
        : 1;
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: maxLines,
    )..layout(maxWidth: room);
    final nameBottom = 6 + painter.height;
    final nameRight = edge + painter.width;
    painter.dispose();

    // Numa divisão baixa e larga o móvel cabe ao lado do nome, e não por baixo.
    final tall = height - 12;
    final alongside = (width - tall) / 2 > nameRight + 6;
    final top = alongside ? 6.0 : nameBottom + 2;
    final free = height - top - 6;
    final side = math.min(math.min(width - 12, free), _maxFurniture(free));
    // Sem folga para os dois lado a lado, o móvel chega-se para a esquerda.
    final beside = isOk && (width - side) / 2 < 26;
    return Stack(
      children: [
        Positioned(
          left: edge,
          right: edge,
          top: 6,
          child: Text(
            label,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: style,
            textScaler: scaler,
          ),
        ),
        if (side >= 18)
          Positioned(
            left: 6,
            right: beside ? 24 : 6,
            top: top,
            bottom: 6,
            child: Center(
              child: LuminaZoneFurniture(
                kind: zone.kind,
                size: beside ? math.min(side, width - 30) : side,
              ),
            ),
          ),
        if (badge != null)
          Positioned(
            right: selected ? 9 : 6,
            bottom: selected ? 9 : 6,
            child: badge,
          ),
        // Quatro cantos de seleção, nunca um visto, que é do «Em dia».
        if (selected) const Positioned.fill(child: LuminaCornerBrackets()),
      ],
    );
  }

  /// Num ecrã largo o móvel cresce com a divisão, sem a encher.
  static double _maxFurniture(double free) =>
      math.max(72, math.min(free * 0.7, 120));

  /// Encolhe o nome só o preciso para a palavra mais comprida caber, até um
  /// mínimo que ainda se lê.
  TextScaler _nameScaler(
    BuildContext context,
    TextStyle style,
    double room,
    TextScaler scaler,
  ) {
    final size = style.fontSize!;
    var scale = scaler.scale(size) / size;
    while (scale > 0.8) {
      final widest = _widestWord(context, style, scaler);
      if (widest <= room) break;
      scale = math.max(0.8, scale * room / widest - 0.01);
      scaler = TextScaler.linear(scale);
    }
    return scaler;
  }

  double _widestWord(
    BuildContext context,
    TextStyle style,
    TextScaler scaler,
  ) => label
      .split(' ')
      .map((word) => luminaTextWidth(context, word, style, scaler))
      .reduce(math.max);

  Widget _okBadge(bool isDark, {required bool small}) {
    final color = isDark ? LuminaTokens.turquesa : LuminaTokens.verdeProfundo;
    return Container(
      key: Key('floorplan-zone-ok-${zone.id}'),
      padding: EdgeInsets.all(small ? 1 : 2),
      decoration: BoxDecoration(
        color: isDark
            ? LuminaTokens.escuroSucessoFundo
            : LuminaTokens.mentaSuave,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 1.2),
      ),
      child: Icon(Icons.check_rounded, size: small ? 10 : 12, color: color),
    );
  }
}

Color zoneFill(ZoneKind kind, {bool isDark = false}) {
  if (isDark) {
    return switch (kind) {
      ZoneKind.kitchen => LuminaTokens.escuroDivisaoCozinha,
      ZoneKind.livingRoom => LuminaTokens.escuroDivisaoSala,
      ZoneKind.bedroom => LuminaTokens.escuroDivisaoQuarto,
      ZoneKind.bathroom => LuminaTokens.escuroDivisaoBanho,
      ZoneKind.laundry => LuminaTokens.escuroDivisaoLavandaria,
      ZoneKind.balcony => LuminaTokens.escuroDivisaoVaranda,
      ZoneKind.hallway => LuminaTokens.escuroDivisaoCorredor,
      ZoneKind.garageBay => LuminaTokens.escuroDivisaoGaragem,
      ZoneKind.storageArea => LuminaTokens.escuroDivisaoArrumos,
      ZoneKind.workspace => LuminaTokens.escuroDivisaoEscritorio,
      ZoneKind.outdoor => LuminaTokens.escuroDivisaoExterior,
      ZoneKind.other => LuminaTokens.escuroDivisaoOutra,
    };
  }
  return switch (kind) {
    ZoneKind.kitchen => LuminaTokens.divisaoCozinha,
    ZoneKind.livingRoom => LuminaTokens.divisaoSala,
    ZoneKind.bedroom => LuminaTokens.divisaoQuarto,
    ZoneKind.bathroom => LuminaTokens.divisaoBanho,
    ZoneKind.laundry => LuminaTokens.mentaSuave,
    ZoneKind.balcony => LuminaTokens.divisaoVaranda,
    ZoneKind.hallway => LuminaTokens.marfim,
    ZoneKind.garageBay => LuminaTokens.divisaoGaragem,
    ZoneKind.storageArea => LuminaTokens.divisaoArrumos,
    ZoneKind.workspace => LuminaTokens.divisaoEscritorio,
    ZoneKind.outdoor => LuminaTokens.divisaoExterior,
    ZoneKind.other => LuminaTokens.superficieSuave,
  };
}

Future<void> _reload(ProviderContainer container, String spaceId) async {
  container.invalidate(floorplanForSpaceProvider(spaceId));
  container.invalidate(zonesForSpaceProvider(spaceId));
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
      body: t.floorplanApplyConfirmBody,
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
  await openDialog<void>(
    context,
    barrierDismissible: false,
    builder: (ctx) => _ZoneDialog(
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

class _ZoneDialog extends StatefulWidget {
  const _ZoneDialog({
    required this.plan,
    required this.existing,
    required this.initial,
    required this.isNew,
    required this.readOnly,
    required this.onSave,
    this.onDelete,
  });
  final Floorplan plan;
  final List<Zone> existing;
  final Zone initial;
  final bool isNew;
  final bool readOnly;
  final Future<void> Function(Zone zone) onSave;
  final Future<void> Function()? onDelete;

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
      body: t.floorplanZoneDeleteConfirmBody,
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
