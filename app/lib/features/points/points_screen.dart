import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/list_limits.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/points_event.dart';
import '../../shared/widgets/lumina_back_button.dart';
import '../../shared/widgets/lumina_item_card.dart';
import '../../shared/widgets/lumina_list_tail.dart';
import '../../shared/widgets/lumina_page_list.dart';

String pointsReasonLabel(AppLocalizations t, PointsReason reason) =>
    switch (reason) {
      PointsReason.taskDone => t.pointsReasonTaskDone,
      PointsReason.onTimeBonus => t.pointsReasonOnTimeBonus,
      PointsReason.taskReopened => t.pointsReasonTaskReopened,
      PointsReason.manualAdjust => t.pointsReasonManualAdjust,
    };

/// Ecrã «Os meus pontos»: histórico dos eventos de pontos do próprio (R-17).
class PointsScreen extends ConsumerWidget {
  const PointsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    void toSpaces() => GoRouter.maybeOf(context)?.go(AppRoutes.spaces);
    if (spaceId == null) {
      return Scaffold(
        appBar: AppBar(
          leading: const LuminaBackButton(),
          title: LuminaFitText(t.pointsTitle, oneLine: true),
        ),
        body: Padding(
          padding: const EdgeInsets.all(LuminaSpacing.lg),
          child: LuminaEmptyState(
            title: t.dashNoSpace,
            actionLabel: t.dashChooseSpace,
            onAction: toSpaces,
          ),
        ),
      );
    }

    final list = (LongList.points, spaceId);
    final limit = ref.watch(listLimitProvider(list));
    final events = ref.watch(myPointsEventsProvider(spaceId));
    final dash = ref.watch(myDashboardProvider(spaceId));
    return Scaffold(
      appBar: AppBar(
        leading: const LuminaBackButton(),
        title: LuminaFitText(t.pointsTitle, oneLine: true),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myPointsEventsProvider(spaceId));
          ref.invalidate(myDashboardProvider(spaceId));
          try {
            await ref.read(myPointsEventsProvider(spaceId).future);
          } catch (e) {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  friendlyErrorMessage(t, e, fallback: t.pointsLoadError),
                ),
              ),
            );
          }
        },
        child: events.when(
          skipLoadingOnReload: true,
          skipError: true,
          loading: () => const LuminaLoading(),
          error: (e, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(LuminaSpacing.lg),
            children: [
              LuminaLoadError(
                message: friendlyErrorMessage(
                  t,
                  e,
                  fallback: t.pointsLoadError,
                ),
                onRetry: () => ref.invalidate(myPointsEventsProvider(spaceId)),
              ),
            ],
          ),
          data: (rows) {
            final (shown: items, :hasMore) = cutToLimit(rows, limit);
            final computedTotal = items.fold<int>(
              0,
              (acc, e) => acc + e.points,
            );
            // Com eventos por mostrar, a soma da lista não é o total e
            // espera-se pelo painel.
            final total =
                dash.value?.points ?? (hasMore ? null : computedTotal);
            return LayoutBuilder(
              builder: (context, constraints) => ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: luminaPagePadding(context, constraints.maxWidth),
                itemCount: items.isEmpty
                    ? 2
                    : luminaRowCount(context, items.length) + 2,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        children: [
                          LuminaStaleNotice(
                            value: events,
                            onRetry: () =>
                                ref.invalidate(myPointsEventsProvider(spaceId)),
                          ),
                          _PointsTotal(
                            total != null
                                ? '$total'
                                : dash.isLoading
                                ? t.loadingLabel
                                : t.pointsTotalUnavailable,
                          ),
                        ],
                      ),
                    );
                  }
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: LuminaEmptyState(
                        key: const Key('points-empty'),
                        title: t.pointsEmpty,
                      ),
                    );
                  }
                  if (index > luminaRowCount(context, items.length)) {
                    return LuminaListTail(
                      list: list,
                      value: events,
                      hasMore: hasMore,
                      shown: items.length,
                      onRetry: () =>
                          ref.invalidate(myPointsEventsProvider(spaceId)),
                    );
                  }
                  return LuminaCardRow(
                    row: index - 1,
                    count: items.length,
                    itemBuilder: (i) => _PointsEventTile(event: items[i]),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

/// O total, em destaque no topo.
class _PointsTotal extends StatelessWidget {
  const _PointsTotal(this.value);
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LuminaCard(
      key: const Key('points-total'),
      backgroundColor: theme.colorScheme.primaryContainer,
      padding: const EdgeInsets.all(LuminaSpacing.lg),
      child: Row(
        spacing: LuminaSpacing.md,
        children: [
          const LuminaIconTile(
            Icons.star_rounded,
            tone: LuminaBadgeTone.warning,
            size: 64,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppLocalizations.of(context).pointsTotal),
                LuminaFitText(
                  value,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PointsEventTile extends StatelessWidget {
  const _PointsEventTile({required this.event});
  final PointsEvent event;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final sign = event.points > 0 ? '+' : '';
    final tone = event.points >= 0
        ? LuminaBadgeTone.success
        : LuminaBadgeTone.error;
    final subtitleParts = <String>[
      formatDay(event.createdAt),
      if (event.note != null && event.note!.trim().isNotEmpty)
        event.note!.trim(),
    ];
    final badge = LuminaStatusBadge(
      label: '$sign${event.points}',
      icon: event.points >= 0 ? Icons.arrow_upward : Icons.arrow_downward,
      tone: tone,
    );
    // Com letra grande num ecrã estreito, ao lado do valor o título partia-se.
    final sideBySide =
        MediaQuery.sizeOf(context).width >=
        MediaQuery.textScalerOf(context).scale(16) * 12;
    return LuminaItemCard(
      key: Key('points-event-${event.id}'),
      leading: LuminaIconTile(switch (event.reason) {
        PointsReason.taskDone => Icons.task_alt,
        PointsReason.onTimeBonus => Icons.schedule,
        PointsReason.taskReopened => Icons.undo,
        PointsReason.manualAdjust => Icons.tune,
      }, tone: LuminaBadgeTone.neutral),
      title: pointsReasonLabel(t, event.reason),
      trailing: sideBySide ? badge : null,
      children: [Text(subtitleParts.join(' · ')), if (!sideBySide) badge],
    );
  }
}
