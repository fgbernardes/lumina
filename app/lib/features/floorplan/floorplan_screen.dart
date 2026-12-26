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
import '../../shared/widgets/lumina_back_button.dart';
import '../../shared/widgets/lumina_illustrations.dart';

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
          title: Text(t.navFloorplan),
        ),
        body: _Message(
          text: t.dashNoSpace,
          action: t.dashChooseSpace,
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
        title: Text(t.navFloorplan),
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
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 80),
            _Message(
              text: t.floorplanLoadError,
              action: t.retry,
              onAction: () {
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
                const SizedBox(height: 80),
                _Message(
                  text: t.floorplanLoadError,
                  action: t.retry,
                  onAction: () =>
                      ref.invalidate(zonesForSpaceProvider(spaceId)),
                ),
              ],
            );
          }
          if (zones.isLoading && !zones.hasValue) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = zones.value ?? const <Zone>[];
          if (fp == null) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 48),
                Text(
                  t.floorplanEmpty,
                  key: const Key('floorplan-empty'),
                  textAlign: TextAlign.center,
                ),
                if (isAdmin) ...[
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const Key('floorplan-apply'),
                    onPressed: lock.busy
                        ? null
                        : () => _pickTemplate(context, ref, spaceId, lock),
                    child: Text(t.floorplanApply),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    key: const Key('floorplan-blank'),
                    onPressed: lock.busy
                        ? null
                        : () => _startBlank(context, ref, spaceId, lock),
                    child: Text(t.floorplanBlank),
                  ),
                ],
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

          return ListView(
            key: listOnly ? const Key('floorplan-accessible-list') : null,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (!listOnly) ...[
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
              for (final z in items)
                Semantics(
                  button: true,
                  label:
                      '${zoneLabel(t, z.name)}, ${zoneKindLabel(t, z.kind)}, ${statusLabelFor(z)}',
                  child: ListTile(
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
              final cell = ((c.maxWidth - 8) / plan.gridCols).clamp(1.0, 200.0);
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
                            color: Color(0x1C263D42),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    for (final z in zones)
                      Positioned(
                        left: z.x * cell + 2.5,
                        top: z.y * cell + 2.5,
                        width: (z.width * cell - 5).clamp(
                          12.0,
                          double.infinity,
                        ),
                        height: (z.height * cell - 5).clamp(
                          12.0,
                          double.infinity,
                        ),
                        child: _FloorplanZoneCell(
                          zone: z,
                          label: zoneLabel(t, z.name),
                          semanticsLabel:
                              '${zoneLabel(t, z.name)}, ${zoneKindLabel(t, z.kind)}, ${statusFor(z)}',
                          selected: z.id == selectedZoneId,
                          isOk: (openByZone[z.id] ?? 0) == 0,
                          onTap: () => onZoneTap(z),
                        ),
                      ),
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
}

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

/// Textura de pavimento subtil (4% a 8% de opacidade) por tipo de divisao,
/// mais pequeno vaso verde num canto da sala.
class _RoomFloorTexturePainter extends CustomPainter {
  const _RoomFloorTexturePainter({required this.kind, required this.isDark});

  final ZoneKind kind;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final baseInk = isDark ? LuminaTokens.marfim : LuminaTokens.azulPetroleo;
    final tilePaint = Paint()
      ..color = baseInk.withValues(alpha: isDark ? 0.07 : 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    if (kind == ZoneKind.kitchen ||
        kind == ZoneKind.bathroom ||
        kind == ZoneKind.laundry) {
      // Azulejo subtil
      const step = 14.0;
      for (double x = step; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), tilePaint);
      }
      for (double y = step; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), tilePaint);
      }
    } else {
      // Tabuas de madeira suaves e tapete central quente
      const plankH = 12.0;
      for (double y = plankH; y < size.height; y += plankH) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), tilePaint);
      }
      final rugRect = Rect.fromCenter(
        center: Offset(size.width * 0.5, size.height * 0.56),
        width: size.width * 0.62,
        height: size.height * 0.48,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rugRect, const Radius.circular(8)),
        Paint()
          ..color = (isDark ? LuminaTokens.ambar : LuminaTokens.marfim)
              .withValues(alpha: isDark ? 0.06 : 0.24),
      );
    }

    // Micro detalhe de vida: pequena planta verde num canto da sala
    if (kind == ZoneKind.livingRoom && size.width >= 60 && size.height >= 48) {
      final plantCenter = Offset(size.width - 14, size.height - 14);
      canvas.drawCircle(
        plantCenter.translate(0, 1.5),
        6.5,
        Paint()..color = LuminaTokens.azulPetroleo.withValues(alpha: 0.14),
      );
      canvas.drawCircle(plantCenter, 5.5, Paint()..color = LuminaTokens.ambar);
      canvas.drawCircle(
        plantCenter.translate(-2.2, -1.8),
        3.2,
        Paint()..color = LuminaTokens.verdeProfundo,
      );
      canvas.drawCircle(
        plantCenter.translate(2.2, -1.2),
        3.0,
        Paint()..color = LuminaTokens.turquesa,
      );
      canvas.drawCircle(
        plantCenter.translate(0, 2.0),
        2.8,
        Paint()..color = LuminaTokens.verdeProfundo,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RoomFloorTexturePainter old) =>
      old.kind != kind || old.isDark != isDark;
}

class _FloorplanZoneCell extends StatelessWidget {
  const _FloorplanZoneCell({
    required this.zone,
    required this.label,
    required this.semanticsLabel,
    required this.selected,
    required this.isOk,
    required this.onTap,
  });

  final Zone zone;
  final String label;
  final String semanticsLabel;
  final bool selected;
  final bool isOk;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      child: Material(
        color: zoneFill(zone.kind, isDark: isDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('floorplan-zone-${zone.id}'),
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Textura subtil de pavimento + detalhe de planta na sala
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _RoomFloorTexturePainter(
                      kind: zone.kind,
                      isDark: isDark,
                    ),
                  ),
                ),
              ),
              // Moveis vistos de cima com detalhe e ligeiro volume
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 22, 6, 6),
                  child: LayoutBuilder(
                    builder: (_, box) {
                      final side = box.maxWidth < box.maxHeight
                          ? box.maxWidth
                          : box.maxHeight;
                      if (side < 14) return const SizedBox.shrink();
                      return Center(
                        child: LuminaZoneFurniture(
                          kind: zone.kind,
                          size: side.clamp(14.0, 72.0),
                        ),
                      );
                    },
                  ),
                ),
              ),
              // Nome da divisao + selo caloroso reservado ao estado Em dia
              Positioned(
                left: 6,
                right: 6,
                top: 4,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: isDark
                              ? LuminaTokens.marfim
                              : LuminaTokens.azulPetroleo,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isOk)
                      Container(
                        key: Key('floorplan-zone-ok-${zone.id}'),
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: isDark
                              ? LuminaTokens.escuroSucessoFundo
                              : LuminaTokens.mentaSuave,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark
                                ? LuminaTokens.turquesa
                                : LuminaTokens.verdeProfundo,
                            width: 1.2,
                          ),
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          size: 12,
                          color: isDark
                              ? LuminaTokens.turquesa
                              : LuminaTokens.verdeProfundo,
                        ),
                      ),
                  ],
                ),
              ),
              // Quatro cantos de selecao (nunca visto) quando selecionada
              if (selected)
                const Positioned.fill(child: LuminaCornerBrackets()),
            ],
          ),
        ),
      ),
    );
  }
}

Color zoneFill(ZoneKind kind, {bool isDark = false}) {
  if (isDark) {
    return switch (kind) {
      ZoneKind.kitchen => const Color(0xFF1F3C3B),
      ZoneKind.livingRoom => const Color(0xFF33392E),
      ZoneKind.bedroom => const Color(0xFF2D2B42),
      ZoneKind.bathroom => const Color(0xFF1D3A3E),
      ZoneKind.laundry => const Color(0xFF203B38),
      ZoneKind.balcony => const Color(0xFF34382C),
      ZoneKind.hallway => const Color(0xFF2D393B),
      ZoneKind.garageBay => const Color(0xFF23353A),
      ZoneKind.storageArea => const Color(0xFF2C3738),
      ZoneKind.workspace => const Color(0xFF2B2D40),
      ZoneKind.outdoor => const Color(0xFF1F3A34),
      ZoneKind.other => const Color(0xFF253A3F),
    };
  }
  return switch (kind) {
    ZoneKind.kitchen => LuminaTokens.divisaoCozinha,
    ZoneKind.livingRoom => LuminaTokens.divisaoSala,
    ZoneKind.bedroom => LuminaTokens.divisaoQuarto,
    ZoneKind.bathroom => LuminaTokens.divisaoBanho,
    ZoneKind.laundry => LuminaTokens.mentaSuave,
    ZoneKind.balcony => const Color(0xFFFFEBD0),
    ZoneKind.hallway => LuminaTokens.marfim,
    ZoneKind.garageBay => const Color(0xFFE6ECEA),
    ZoneKind.storageArea => const Color(0xFFEFECE2),
    ZoneKind.workspace => const Color(0xFFEDE7FA),
    ZoneKind.outdoor => const Color(0xFFD9F3EC),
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
  final chosen = await showDialog<FloorplanTemplate>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t.floorplanApplyTitle),
      content: SizedBox(
        width: 360,
        height: 320,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.floorplanApplyHint),
            const SizedBox(height: 12),
            if (sorted.isEmpty)
              Text(t.floorplanApplyError)
            else
              Expanded(
                child: ListView(
                  children: [
                    for (final tpl in sorted)
                      ListTile(
                        key: Key('floorplan-template-${tpl.id}'),
                        title: Text(templateLabel(t, tpl.nameKey)),
                        onTap: () => Navigator.of(ctx).pop(tpl),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(t.close),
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('floorplan-apply-confirm'),
        title: Text(t.floorplanApplyConfirmTitle),
        content: Text(t.floorplanApplyConfirmBody),
        actions: [
          TextButton(
            key: const Key('floorplan-apply-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('floorplan-apply-confirm-ok'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.floorplanApplyConfirmAction),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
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
  await showDialog<void>(
    context: context,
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
              // As tarefas ficam sem zona e as regras da Luma são removidas (K3).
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
      if (mounted) Navigator.of(context).pop();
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
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.floorplanZoneDeleteConfirmTitle),
        content: Text(t.floorplanZoneDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('floorplan-zone-delete-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.floorplanZoneDeleteConfirmAction),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onDelete!();
      if (mounted) Navigator.of(context).pop();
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
    final title = widget.isNew
        ? t.floorplanAdd
        : widget.readOnly
        ? zoneLabel(t, widget.initial.name)
        : t.floorplanEdit;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('floorplan-zone-name'),
                controller: _name,
                enabled: !widget.readOnly,
                decoration: InputDecoration(labelText: t.floorplanZoneName),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 8),
              DropdownMenu<ZoneKind>(
                key: const Key('floorplan-zone-kind'),
                enabled: !widget.readOnly,
                initialSelection: _kind,
                label: Text(t.floorplanZoneKind),
                onSelected: widget.readOnly
                    ? null
                    : (v) {
                        if (v != null) setState(() => _kind = v);
                      },
                dropdownMenuEntries: [
                  for (final k in ZoneKind.values)
                    DropdownMenuEntry(value: k, label: zoneKindLabel(t, k)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('floorplan-zone-x'),
                      controller: _x,
                      enabled: !widget.readOnly,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: t.floorplanZoneX),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('floorplan-zone-y'),
                      controller: _y,
                      enabled: !widget.readOnly,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: t.floorplanZoneY),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('floorplan-zone-width'),
                      controller: _width,
                      enabled: !widget.readOnly,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: t.floorplanZoneWidth,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('floorplan-zone-height'),
                      controller: _height,
                      enabled: !widget.readOnly,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: t.floorplanZoneHeight,
                      ),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  key: const Key('floorplan-zone-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (!widget.isNew && !widget.readOnly && widget.onDelete != null)
            TextButton.icon(
              key: const Key('floorplan-zone-delete'),
              style: TextButton.styleFrom(
                backgroundColor: LuminaTokens.marfim,
                foregroundColor: LuminaTokens.azulPetroleo,
                side: const BorderSide(color: LuminaTokens.bordaSuave),
              ),
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(t.floorplanZoneDelete),
            ),
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(t.close),
          ),
          if (!widget.readOnly)
            FilledButton(
              key: const Key('floorplan-zone-save'),
              onPressed: _busy ? null : _save,
              child: Text(t.floorplanZoneSave),
            ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.text,
    required this.action,
    required this.onAction,
  });
  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: onAction, child: Text(action)),
        ],
      ),
    ),
  );
}
