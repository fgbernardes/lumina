import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../domain/models/enums.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/dashboard.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_shell.dart';

/// Painel com dois separadores: o pessoal (`my_dashboard`, "O meu dia")
/// e o do espaço (`space_dashboard`, "O nosso espaço").
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    void toSpaces() => GoRouter.maybeOf(context)?.go(AppRoutes.spaces);
    if (spaceId == null) {
      return LuminaScaffold(
        title: t.navDashboard,
        currentRoute: AppRoutes.dashboard,
        showSpaceChip: false,
        actions: [
          IconButton(
            key: const Key('dash-privacy'),
            tooltip: t.navPrivacy,
            icon: const Icon(Icons.policy_outlined),
            onPressed: () => GoRouter.maybeOf(context)?.push(AppRoutes.privacy),
          ),
        ],
        body: Padding(
          padding: const EdgeInsets.all(LuminaSpacing.lg),
          child: LuminaEmptyState(
            showLogo: true,
            title: t.dashNoSpace,
            actionLabel: t.dashChooseSpace,
            onAction: toSpaces,
          ),
        ),
      );
    }
    final isWide = MediaQuery.sizeOf(context).width >= 760;
    void refreshBoth() {
      ref.invalidate(myDashboardProvider(spaceId));
      ref.invalidate(spaceDashboardProvider(spaceId));
    }

    return DefaultTabController(
      length: 2,
      child: LuminaScaffold(
        title: t.navDashboard,
        currentRoute: AppRoutes.dashboard,
        actions: isWide
            ? [
                LuminaRefreshButton(
                  key: const Key('dash-refresh'),
                  tooltip: t.actionRefresh,
                  onPressed: refreshBoth,
                ),
                IconButton(
                  key: const Key('dash-members'),
                  tooltip: t.navMembers,
                  icon: const Icon(Icons.group),
                  onPressed: () =>
                      GoRouter.maybeOf(context)?.push(AppRoutes.members),
                ),
                IconButton(
                  key: const Key('dash-floorplan'),
                  tooltip: t.navFloorplan,
                  icon: const Icon(Icons.grid_view),
                  onPressed: () =>
                      GoRouter.maybeOf(context)?.push(AppRoutes.floorplan),
                ),
                IconButton(
                  key: const Key('dash-account'),
                  tooltip: t.navAccount,
                  icon: const Icon(Icons.person_outline),
                  onPressed: () =>
                      GoRouter.maybeOf(context)?.push(AppRoutes.account),
                ),
                IconButton(
                  key: const Key('dash-privacy'),
                  tooltip: t.navPrivacy,
                  icon: const Icon(Icons.policy_outlined),
                  onPressed: () =>
                      GoRouter.maybeOf(context)?.push(AppRoutes.privacy),
                ),
              ]
            : [
                LuminaRefreshButton(
                  key: const Key('dash-refresh'),
                  tooltip: t.actionRefresh,
                  onPressed: refreshBoth,
                ),
                IconButton(
                  key: const Key('dash-more-menu'),
                  tooltip: t.moreOptions,
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => _openMenu(context),
                ),
              ],
        bottom: LuminaTabBar(labels: [t.dashTabMine, t.dashTabSpace]),
        body: TabBarView(
          children: [
            MyDashboardView(spaceId: spaceId),
            SpaceDashboardPanel(spaceId: spaceId),
          ],
        ),
      ),
    );
  }
}

class MyDashboardView extends ConsumerWidget {
  const MyDashboardView({super.key, required this.spaceId});
  final String spaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = myDashboardProvider(spaceId);
    final router = GoRouter.maybeOf(context);
    return _AsyncList<MyDashboard>(
      value: ref.watch(p),
      onRefresh: () => ref.refresh(p.future),
      onRetry: () => ref.invalidate(p),
      twoColumnBuilder: (d) {
        final allClear =
            d.openTasks == 0 &&
            d.overdue == 0 &&
            d.myShoppingNeeded == 0 &&
            d.balanceCents == 0;
        final left = <Widget>[
          LuminaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.dashTabMine,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 6),
                        Container(
                          key: const Key('dash-my-day-accent'),
                          width: 52,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            borderRadius: BorderRadius.circular(
                              LuminaRadius.pill,
                            ),
                          ),
                        ),
                      ],
                    ),
                    LuminaStatusBadge(
                      label: allClear
                          ? t.floorplanZoneOk
                          : (d.overdue > 0
                                ? t.dashOverdueBadge(d.overdue)
                                : t.dashOpenBadge(d.openTasks)),
                      icon: allClear
                          ? Icons.check_circle_outline
                          : (d.overdue > 0
                                ? Icons.warning_amber_rounded
                                : Icons.schedule),
                      tone: allClear
                          ? LuminaBadgeTone.success
                          : (d.overdue > 0
                                ? LuminaBadgeTone.error
                                : LuminaBadgeTone.info),
                    ),
                  ],
                ),
                if (allClear) ...[
                  const SizedBox(height: 12),
                  Text(
                    t.dashAllClear,
                    key: const Key('my-all-clear'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => router?.push(AppRoutes.tasks),
                      icon: const Icon(Icons.task_alt, size: 18),
                      label: Text(t.navTasks),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => router?.push(AppRoutes.shopping),
                      icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                      label: Text(t.navShopping),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          _CardRow(
            rowKey: const Key('dash-my-grid-row-1'),
            children: [
              LuminaCompactStatCard(
                tileKey: const Key('my-open'),
                icon: Icons.task_alt,
                label: t.dashOpen,
                value: '${d.openTasks}',
                tone: LuminaBadgeTone.info,
                onTap: () =>
                    router?.push('${AppRoutes.tasks}?filter=open&mine=1'),
              ),
              LuminaCompactStatCard(
                tileKey: const Key('my-due-soon'),
                icon: Icons.schedule,
                label: t.dashDueSoon.replaceAll('48 h', '48\u00A0h'),
                value: '${d.dueSoon}',
                tone: d.dueSoon > 0
                    ? LuminaBadgeTone.warning
                    : LuminaBadgeTone.neutral,
                onTap: () =>
                    router?.push('${AppRoutes.tasks}?filter=due_soon&mine=1'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _CardRow(
            rowKey: const Key('dash-my-grid-row-2'),
            children: [
              LuminaCompactStatCard(
                tileKey: const Key('my-overdue'),
                icon: Icons.warning_amber_rounded,
                label: t.dashOverdue,
                value: '${d.overdue}',
                tone: d.overdue > 0
                    ? LuminaBadgeTone.error
                    : LuminaBadgeTone.success,
                onTap: () =>
                    router?.push('${AppRoutes.tasks}?filter=overdue&mine=1'),
              ),
              LuminaCompactStatCard(
                tileKey: const Key('my-shopping'),
                icon: Icons.shopping_cart_outlined,
                label: t.dashMyShopping,
                value: '${d.myShoppingNeeded}',
                tone: d.myShoppingNeeded > 0
                    ? LuminaBadgeTone.info
                    : LuminaBadgeTone.neutral,
                onTap: () =>
                    router?.push('${AppRoutes.shopping}?filter=needed&mine=1'),
              ),
            ],
          ),
        ];
        final right = <Widget>[
          const SizedBox(height: 10),
          _CardRow(
            rowKey: const Key('dash-my-grid-row-3'),
            children: [
              LuminaCompactStatCard(
                tileKey: const Key('my-balance'),
                icon: Icons.euro,
                label: t.dashBalance,
                value: formatEuros(d.balanceCents),
                tone: d.balanceCents > 0
                    ? LuminaBadgeTone.success
                    : (d.balanceCents < 0
                          ? LuminaBadgeTone.warning
                          : LuminaBadgeTone.neutral),
                onTap: () => router?.push(AppRoutes.expenses),
              ),
              LuminaCompactStatCard(
                tileKey: const Key('my-points'),
                icon: Icons.star_rounded,
                label: t.dashPoints,
                value: '${d.points}',
                tone: LuminaBadgeTone.warning,
                rewardStyle: true,
                onTap: () => router?.push(AppRoutes.points),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const SizedBox(height: 6),
          LuminaLumaBanner(
            message: d.myShoppingNeeded > 0
                ? t.dashLumaTipShopping
                : t.dashLumaTipFair,
            onTap: () => router?.push(AppRoutes.luma),
          ),
        ];
        return (left, right);
      },
    );
  }
}

/// Menu do painel no telemóvel. Abre por cima do ecrã, com o fundo escurecido,
/// para se perceber que o resto fica à espera.
Future<void> _openMenu(BuildContext context) async {
  if (!isOnTop(context)) return;
  final t = AppLocalizations.of(context);
  final router = GoRouter.maybeOf(context);
  final route = await showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: LuminaSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (route, icon, label) in [
              (AppRoutes.floorplan, Icons.grid_view_rounded, t.navFloorplan),
              (AppRoutes.members, Icons.group_outlined, t.navMembers),
              (AppRoutes.account, Icons.person_outline, t.navAccount),
              (AppRoutes.privacy, Icons.policy_outlined, t.navPrivacy),
              (AppRoutes.spaces, Icons.swap_horiz, t.dashChooseSpace),
            ])
              ListTile(
                leading: LuminaIconTile(icon),
                title: Text(label),
                onTap: () => closeDialog(sheet, route),
              ),
          ],
        ),
      ),
    ),
  );
  if (route == AppRoutes.spaces) {
    router?.go(AppRoutes.spaces);
  } else if (route != null) {
    await router?.push(route);
  }
}

class SpaceDashboardPanel extends ConsumerWidget {
  const SpaceDashboardPanel({super.key, required this.spaceId});
  final String spaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final me = ref.watch(authRepositoryProvider).userId;
    final p = spaceDashboardProvider(spaceId);
    final floorZones =
        ref.watch(zonesForSpaceProvider(spaceId)).value ?? const [];
    ZoneKind kindForZone(String? zoneId, String? name) {
      if (zoneId != null) {
        for (final fz in floorZones) {
          if (fz.id == zoneId) return fz.kind;
        }
      }
      final n = (name ?? '').toLowerCase();
      if (n.contains('cozinha')) return ZoneKind.kitchen;
      if (n.contains('sala')) return ZoneKind.livingRoom;
      if (n.contains('quarto')) return ZoneKind.bedroom;
      if (n.contains('banho') || n.contains('wc')) return ZoneKind.bathroom;
      if (n.contains('lavandaria')) return ZoneKind.laundry;
      if (n.contains('varanda')) return ZoneKind.balcony;
      if (n.contains('garagem')) return ZoneKind.garageBay;
      if (n.contains('escrit')) return ZoneKind.workspace;
      if (n.contains('arrumo') || n.contains('despensa')) {
        return ZoneKind.storageArea;
      }
      return ZoneKind.other;
    }

    final router = GoRouter.maybeOf(context);
    final isAdmin =
        ref
            .watch(mySpacesProvider)
            .value
            ?.any((s) => s.id == spaceId && s.role == SpaceRole.admin) ??
        false;
    return _AsyncList<SpaceDashboard>(
      value: ref.watch(p),
      onRefresh: () => ref.refresh(p.future),
      onRetry: () => ref.invalidate(p),
      twoColumnBuilder: (d) {
        String who(UserAmount u) {
          final name = u.displayName ?? t.dashUnknownMember;
          return u.userId == me ? t.dashMemberYou(name) : name;
        }

        // a linha "Sem zona" só aparece quando há tarefas sem zona
        final zones = d.zones
            .where(
              (z) =>
                  z.zoneId != null ||
                  z.todo + z.inProgress + z.done + z.cancelled > 0,
            )
            .toList();
        final left = <Widget>[
          LuminaSectionHeader(title: t.dashZones, showAccent: true),
          if (zones.isEmpty)
            LuminaEmptyState(
              key: const Key('zones-empty'),
              icon: Icons.grid_view_rounded,
              title: t.dashZonesEmpty,
              subtitle: isAdmin
                  ? t.dashZonesEmptyAdmin
                  : t.dashZonesEmptyMember,
              actionLabel: isAdmin ? t.dashCreateFloorplan : null,
              actionKey: const Key('zones-empty-floorplan'),
              onAction: () => router?.push(AppRoutes.floorplan),
              secondaryActionLabel: isAdmin ? t.dashInvitePeople : null,
              secondaryActionKey: const Key('zones-empty-invite'),
              onSecondaryAction: () => router?.push(AppRoutes.members),
            )
          else
            for (final z in zones)
              LuminaCard(
                onTap: () => router?.push(AppRoutes.tasks),
                child: Column(
                  key: Key('zone-${z.zoneId ?? 'none'}'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        LuminaZoneFurniture(
                          kind: kindForZone(z.zoneId, z.name),
                          size: 42,
                          showBackdrop: true,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: LuminaSplitRow(
                            start: Text(
                              zoneLabel(t, z.name),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            end: z.todo + z.inProgress > 0
                                ? LuminaStatusBadge(
                                    label: t.dashTodoBadge(
                                      z.todo + z.inProgress,
                                    ),
                                    icon: Icons.pending_actions,
                                    tone: LuminaBadgeTone.warning,
                                    compact: true,
                                  )
                                : LuminaStatusBadge(
                                    label: t.floorplanZoneOk,
                                    icon: Icons.check_circle_outline,
                                    tone: LuminaBadgeTone.success,
                                    compact: true,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LuminaProgressBar(
                      completed: z.done,
                      total: z.todo + z.inProgress + z.done,
                      labelWeight: FontWeight.w400,
                      label: t.dashZoneCounts(
                        z.todo,
                        z.inProgress,
                        z.done,
                        z.cancelled,
                      ),
                    ),
                  ],
                ),
              ),
          LuminaStatTile(
            tileKey: const Key('space-shopping'),
            icon: Icons.shopping_cart_outlined,
            label: t.dashShoppingNeeded,
            value: '${d.shoppingNeeded}',
            tone: LuminaBadgeTone.info,
            onTap: () => router?.push(AppRoutes.shopping),
          ),
          if (d.pointsTotal != null)
            LuminaStatTile(
              tileKey: const Key('space-points'),
              icon: Icons.star_rounded,
              label: t.dashPointsTotal,
              value: '${d.pointsTotal}',
              tone: LuminaBadgeTone.warning,
            ),
        ];
        final right = <Widget>[
          LuminaSectionHeader(title: t.dashRanking, showAccent: true),
          if (d.ranking.isEmpty)
            LuminaCard(
              child: Text(t.dashRankingEmpty, key: const Key('ranking-empty')),
            )
          else
            LuminaCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final (i, r) in d.ranking.indexed)
                    ListTile(
                      key: Key('rank-${r.userId}'),
                      leading: CircleAvatar(
                        backgroundColor: i == 0
                            ? LuminaTokens.mel
                            : LuminaTokens.superficieSuave,
                        foregroundColor: LuminaTokens.noite,
                        child: Text(
                          '${i + 1}.',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      title: LuminaSplitRow(
                        start: Text(who(r)),
                        end: LuminaPointsBadge(
                          label: '${r.value}',
                          compact: true,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (d.balances != null) ...[
            LuminaSectionHeader(
              key: const Key('balances'),
              title: t.dashBalances,
            ),
            if (d.balances!.isEmpty)
              LuminaCard(child: Text(t.dashBalancesEmpty))
            else
              LuminaCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final b in d.balances!)
                      ListTile(
                        key: Key('balance-${b.userId}'),
                        title: LuminaSplitRow(
                          start: Text(who(b)),
                          end: LuminaStatusBadge(
                            label: formatEuros(b.value),
                            icon: b.value > 0
                                ? Icons.arrow_downward_rounded
                                : (b.value < 0
                                      ? Icons.arrow_upward_rounded
                                      : Icons.check_circle_outline),
                            tone: b.value > 0
                                ? LuminaBadgeTone.success
                                : (b.value < 0
                                      ? LuminaBadgeTone.warning
                                      : LuminaBadgeTone.neutral),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 6),
          LuminaLumaBanner(
            message: t.dashLumaTipSpace,
            onTap: () => router?.push(AppRoutes.luma),
          ),
        ];
        return (left, right);
      },
    );
  }
}

/// Dois cartões lado a lado, sempre com a mesma altura. Com a letra grande num
/// ecrã estreito ficam um por cima do outro, para as palavras não se partirem.
class _CardRow extends StatelessWidget {
  const _CardRow({required this.rowKey, required this.children});

  final Key rowKey;
  final List<Widget> children;

  /// Largura mínima de cada cartão: oito vezes a letra dos nomes.
  static const double _minCardWidthInLetters = 8;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final letter = MediaQuery.textScalerOf(context)
          .scale(Theme.of(context).textTheme.bodySmall?.fontSize ?? 14);
      final needed = letter * _minCardWidthInLetters;
      if (box.maxWidth < needed * children.length) {
        return Column(
          key: rowKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: children,
        );
      }
      return IntrinsicHeight(
        child: Row(
          key: rowKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [for (final child in children) Expanded(child: child)],
        ),
      );
    },
  );
}

/// Carregamento com esqueleto, erro com "Tentar outra vez" e layout responsivo
/// (1 coluna em mobile, 2 colunas em Web desktop >= 1024 px conforme ADR-050).
class _AsyncList<T> extends StatelessWidget {
  const _AsyncList({
    required this.value,
    required this.onRefresh,
    required this.onRetry,
    this.children,
    this.twoColumnBuilder,
  }) : assert(children != null || twoColumnBuilder != null);

  final AsyncValue<T> value;
  final Future<T> Function() onRefresh;
  final VoidCallback onRetry;
  final List<Widget> Function(T)? children;
  final (List<Widget>, List<Widget>) Function(T)? twoColumnBuilder;

  Future<void> _refresh() async {
    try {
      await onRefresh();
    } catch (_) {
      // o erro aparece no próprio ecrã
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final isDesktop = MediaQuery.sizeOf(context).width >= 1024;
    return value.when(
      loading: () => const LuminaSkeletonList(),
      error: (_, _) =>
          LuminaLoadError(message: t.dashLoadError, onRetry: onRetry),
      data: (d) => RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            LuminaSpacing.md,
            LuminaSpacing.md,
            LuminaSpacing.md,
            48 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            if (isDesktop && twoColumnBuilder != null)
              Builder(
                builder: (_) {
                  final (left, right) = twoColumnBuilder!(d);
                  return Row(
                    key: const Key('dash-two-columns'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    // Com o teclado percorre-se uma coluna de cada vez, em
                    // vez de saltar entre as duas linha a linha.
                    children: [
                      for (final (index, column) in [left, right].indexed) ...[
                        if (index > 0) const SizedBox(width: LuminaSpacing.md),
                        Expanded(
                          child: FocusTraversalGroup(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: column,
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              )
            else if (twoColumnBuilder != null)
              Builder(
                builder: (_) {
                  final (left, right) = twoColumnBuilder!(d);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [...left, ...right],
                  );
                },
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children!(d),
              ),
          ],
        ),
      ),
    );
  }
}
