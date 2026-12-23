import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/dashboard.dart';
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
    return DefaultTabController(
      length: 2,
      child: LuminaScaffold(
        title: t.navDashboard,
        currentRoute: AppRoutes.dashboard,
        actions: isWide
            ? [
                IconButton(
                  tooltip: t.navTasks,
                  icon: const Icon(Icons.task_alt),
                  onPressed: () =>
                      GoRouter.maybeOf(context)?.push(AppRoutes.tasks),
                ),
                IconButton(
                  tooltip: t.navShopping,
                  icon: const Icon(Icons.shopping_cart),
                  onPressed: () =>
                      GoRouter.maybeOf(context)?.push(AppRoutes.shopping),
                ),
                IconButton(
                  key: const Key('dash-expenses'),
                  tooltip: t.navExpenses,
                  icon: const Icon(Icons.payments),
                  onPressed: () =>
                      GoRouter.maybeOf(context)?.push(AppRoutes.expenses),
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
                  key: const Key('dash-luma'),
                  tooltip: t.navLuma,
                  icon: const Icon(Icons.auto_awesome),
                  onPressed: () =>
                      GoRouter.maybeOf(context)?.push(AppRoutes.luma),
                ),
                IconButton(
                  key: const Key('dash-privacy'),
                  tooltip: t.navPrivacy,
                  icon: const Icon(Icons.policy_outlined),
                  onPressed: () =>
                      GoRouter.maybeOf(context)?.push(AppRoutes.privacy),
                ),
                IconButton(
                  tooltip: t.dashChooseSpace,
                  icon: const Icon(Icons.swap_horiz),
                  onPressed: toSpaces,
                ),
              ]
            : [
                PopupMenuButton<String>(
                  key: const Key('dash-more-menu'),
                  icon: const Icon(Icons.more_vert),
                  onSelected: (route) {
                    if (route == AppRoutes.spaces) {
                      toSpaces();
                    } else {
                      GoRouter.maybeOf(context)?.push(route);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: AppRoutes.floorplan,
                      child: Text(t.navFloorplan),
                    ),
                    PopupMenuItem(
                      value: AppRoutes.members,
                      child: Text(t.navMembers),
                    ),
                    PopupMenuItem(
                      value: AppRoutes.privacy,
                      child: Text(t.navPrivacy),
                    ),
                    PopupMenuItem(
                      value: AppRoutes.spaces,
                      child: Text(t.dashChooseSpace),
                    ),
                  ],
                ),
              ],
        bottom: TabBar(
          tabs: [
            Tab(text: t.dashTabMine),
            Tab(text: t.dashTabSpace),
          ],
        ),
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
      children: (d) {
        final allClear =
            d.openTasks == 0 &&
            d.overdue == 0 &&
            d.myShoppingNeeded == 0 &&
            d.balanceCents == 0;
        return [
          LuminaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.dashTabMine,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: 52,
                            height: 4,
                            decoration: BoxDecoration(
                              color: LuminaTokens.turquesa,
                              borderRadius: BorderRadius.circular(
                                LuminaRadius.pill,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    LuminaStatusBadge(
                      label: allClear
                          ? 'Em dia'
                          : (d.overdue > 0
                                ? '${d.overdue} em atraso'
                                : '${d.openTasks} abertas'),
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
          LuminaStatTile(
            tileKey: const Key('my-open'),
            icon: Icons.task_alt,
            label: t.dashOpen,
            value: '${d.openTasks}',
            tone: LuminaBadgeTone.info,
            onTap: () => router?.push(AppRoutes.tasks),
          ),
          LuminaStatTile(
            tileKey: const Key('my-due-soon'),
            icon: Icons.schedule,
            label: t.dashDueSoon,
            value: '${d.dueSoon}',
            tone: d.dueSoon > 0
                ? LuminaBadgeTone.warning
                : LuminaBadgeTone.neutral,
          ),
          LuminaStatTile(
            tileKey: const Key('my-overdue'),
            icon: Icons.warning_amber_rounded,
            label: t.dashOverdue,
            value: '${d.overdue}',
            tone: d.overdue > 0
                ? LuminaBadgeTone.error
                : LuminaBadgeTone.success,
          ),
          LuminaStatTile(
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
          LuminaStatTile(
            tileKey: const Key('my-points'),
            icon: Icons.star_rounded,
            label: t.dashPoints,
            value: '${d.points}',
            tone: LuminaBadgeTone.warning,
          ),
          LuminaStatTile(
            tileKey: const Key('my-shopping'),
            icon: Icons.shopping_cart_outlined,
            label: t.dashMyShopping,
            value: '${d.myShoppingNeeded}',
            tone: d.myShoppingNeeded > 0
                ? LuminaBadgeTone.info
                : LuminaBadgeTone.neutral,
            onTap: () => router?.push(AppRoutes.shopping),
          ),
          const SizedBox(height: 6),
          LuminaLumaBanner(
            message: d.myShoppingNeeded > 0
                ? 'Começa pela lista de compras.'
                : 'A Luma ajuda a distribuir tarefas de forma justa.',
            onTap: () => router?.push(AppRoutes.luma),
          ),
        ];
      },
    );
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
    final router = GoRouter.maybeOf(context);
    return _AsyncList<SpaceDashboard>(
      value: ref.watch(p),
      onRefresh: () => ref.refresh(p.future),
      onRetry: () => ref.invalidate(p),
      children: (d) {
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
        return [
          LuminaSectionHeader(title: t.dashZones, showAccent: true),
          if (zones.isEmpty)
            LuminaCard(
              child: Text(t.dashZonesEmpty, key: const Key('zones-empty')),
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
                        Expanded(
                          child: Text(
                            zoneLabel(t, z.name),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (z.todo + z.inProgress > 0)
                          LuminaStatusBadge(
                            label: '${z.todo + z.inProgress} por fazer',
                            icon: Icons.pending_actions,
                            tone: LuminaBadgeTone.warning,
                          )
                        else
                          const LuminaStatusBadge(
                            label: 'Em dia',
                            icon: Icons.check_circle_outline,
                            tone: LuminaBadgeTone.success,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LuminaProgressBar(
                      completed: z.done,
                      total: z.todo + z.inProgress + z.done,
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
          LuminaSectionHeader(title: t.dashRanking),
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
                      title: Text(who(r)),
                      trailing: LuminaStatusBadge(
                        label: '${r.value}',
                        icon: Icons.star_rounded,
                        tone: LuminaBadgeTone.warning,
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
                        title: Text(who(b)),
                        trailing: LuminaStatusBadge(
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
                  ],
                ),
              ),
          ],
          const SizedBox(height: 6),
          LuminaLumaBanner(
            message:
                'Consulta a Luma para sugestões de distribuição no espaço.',
            onTap: () => router?.push(AppRoutes.luma),
          ),
        ];
      },
    );
  }
}

/// Carregamento, erro com "Tentar outra vez" e lista com puxar para atualizar.
class _AsyncList<T> extends StatelessWidget {
  const _AsyncList({
    required this.value,
    required this.onRefresh,
    required this.onRetry,
    required this.children,
  });

  final AsyncValue<T> value;
  final Future<T> Function() onRefresh;
  final VoidCallback onRetry;
  final List<Widget> Function(T) children;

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
    return value.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Padding(
        padding: const EdgeInsets.all(LuminaSpacing.lg),
        child: LuminaEmptyState(
          icon: Icons.cloud_off_rounded,
          title: t.dashLoadError,
          actionLabel: t.retry,
          onAction: onRetry,
        ),
      ),
      data: (d) => RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(LuminaSpacing.md),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children(d),
            ),
          ],
        ),
      ),
    );
  }
}
