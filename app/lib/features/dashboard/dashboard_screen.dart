import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/dashboard.dart';

/// Painel com dois separadores: o pessoal (`my_dashboard`) e o do espaço
/// (`space_dashboard`), ambos da migração 0007.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    void toSpaces() => GoRouter.maybeOf(context)?.go(AppRoutes.spaces);
    if (spaceId == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(t.navDashboard),
          actions: [
            IconButton(
              key: const Key('dash-privacy'),
              tooltip: t.navPrivacy,
              icon: const Icon(Icons.policy_outlined),
              onPressed: () =>
                  GoRouter.maybeOf(context)?.push(AppRoutes.privacy),
            ),
          ],
        ),
        body: _Message(
          text: t.dashNoSpace,
          action: t.dashChooseSpace,
          onAction: toSpaces,
        ),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t.navDashboard),
          actions: [
            IconButton(
              tooltip: t.navTasks,
              icon: const Icon(Icons.task_alt),
              onPressed: () => GoRouter.maybeOf(context)?.push(AppRoutes.tasks),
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
              onPressed: () => GoRouter.maybeOf(context)?.push(AppRoutes.luma),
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
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: t.dashTabMine),
              Tab(text: t.dashTabSpace),
            ],
          ),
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
          if (allClear)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                t.dashAllClear,
                key: const Key('my-all-clear'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          _Stat('my-open', Icons.task_alt, t.dashOpen, '${d.openTasks}'),
          _Stat('my-due-soon', Icons.schedule, t.dashDueSoon, '${d.dueSoon}'),
          _Stat(
            'my-overdue',
            Icons.warning_amber,
            t.dashOverdue,
            '${d.overdue}',
          ),
          _Stat(
            'my-balance',
            Icons.euro,
            t.dashBalance,
            formatEuros(d.balanceCents),
          ),
          _Stat('my-points', Icons.star, t.dashPoints, '${d.points}'),
          _Stat(
            'my-shopping',
            Icons.shopping_cart,
            t.dashMyShopping,
            '${d.myShoppingNeeded}',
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
    return _AsyncList<SpaceDashboard>(
      value: ref.watch(p),
      onRefresh: () => ref.refresh(p.future),
      onRetry: () => ref.invalidate(p),
      children: (v) {
        final d = v;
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
          _Section(t.dashZones),
          if (zones.isEmpty)
            _Empty(t.dashZonesEmpty, key: const Key('zones-empty'))
          else
            for (final z in zones)
              Card(
                child: ListTile(
                  key: Key('zone-${z.zoneId ?? 'none'}'),
                  title: Text(zoneLabel(t, z.name)),
                  subtitle: Text(
                    t.dashZoneCounts(z.todo, z.inProgress, z.done, z.cancelled),
                  ),
                ),
              ),
          _Stat(
            'space-shopping',
            Icons.shopping_cart,
            t.dashShoppingNeeded,
            '${d.shoppingNeeded}',
          ),
          if (d.pointsTotal != null)
            _Stat(
              'space-points',
              Icons.star,
              t.dashPointsTotal,
              '${d.pointsTotal}',
            ),
          _Section(t.dashRanking),
          if (d.ranking.isEmpty)
            _Empty(t.dashRankingEmpty, key: const Key('ranking-empty'))
          else
            for (final (i, r) in d.ranking.indexed)
              ListTile(
                key: Key('rank-${r.userId}'),
                leading: Text('${i + 1}.'),
                title: Text(who(r)),
                trailing: Text('${r.value}'),
              ),
          if (d.balances != null) ...[
            _Section(t.dashBalances, key: const Key('balances')),
            if (d.balances!.isEmpty)
              _Empty(t.dashBalancesEmpty)
            else
              for (final b in d.balances!)
                ListTile(
                  key: Key('balance-${b.userId}'),
                  title: Text(who(b)),
                  trailing: Text(formatEuros(b.value)),
                ),
          ],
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
      error: (_, _) =>
          _Message(text: t.dashLoadError, action: t.retry, onAction: onRetry),
      data: (d) => RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: children(d),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.id, this.icon, this.label, this.value);
  final String id;
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      key: Key(id),
      leading: Icon(icon),
      title: Text(label),
      trailing: Text(value, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.all(8), child: Text(text));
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
