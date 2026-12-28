import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/goals_repository.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/space_goal.dart';
import '../../domain/models/zone_decoration.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../floorplan/decoration/decor_objects.dart';
import 'space_page.dart';

/// As chaves da base de dados com o nome que os textos usam.
String goalTextKey(String key) => switch (key) {
  'light_week' => 'lightWeek',
  'happy_garden' => 'happyGarden',
  'tidy_garage' => 'tidyGarage',
  'full_pantry' => 'fullPantry',
  _ => 'other',
};

/// Objetivos em conjunto. Mostra só a conta da casa toda: quem fez o quê não
/// aparece, nem o servidor o guarda.
class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SpacePage(
      title: t.livingGoalsTitle,
      onRefresh: (ref, spaceId) =>
          ref.invalidate(goalsForSpaceProvider(spaceId)),
      builder: (context, ref, spaceId) => SpaceAsync(
        value: ref.watch(goalsForSpaceProvider(spaceId)),
        errorMessage: t.goalsLoadError,
        onRetry: () => ref.invalidate(goalsForSpaceProvider(spaceId)),
        builder: (goals) => LuminaPageList(
          children: [
            // Desligar o interruptor não esconde o que já se fez.
            if (!goals.enabled)
              LuminaEmptyState(
                key: const Key('goals-off'),
                icon: Icons.emoji_events_outlined,
                title: t.goalsOffTitle,
                subtitle: t.goalsOffBody,
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(t.livingGoalsHint),
              ),
            for (final (title, list) in [
              (t.goalsChosen, goals.chosen),
              (t.goalsDone, goals.done),
              if (goals.enabled) (t.goalsAvailable, goals.available),
            ])
              if (list.isNotEmpty) ...[
                LuminaSectionHeader(title: title),
                LuminaCardGrid(
                  children: [
                    for (final goal in list)
                      _GoalCard(
                        key: Key('goal-${goal.key}'),
                        spaceId: spaceId,
                        goal: goal,
                        enabled: goals.enabled,
                      ),
                  ],
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _GoalCard extends ConsumerStatefulWidget {
  const _GoalCard({
    super.key,
    required this.spaceId,
    required this.goal,
    required this.enabled,
  });

  final String spaceId;
  final SpaceGoal goal;
  final bool enabled;

  @override
  ConsumerState<_GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends ConsumerState<_GoalCard> {
  bool _busy = false;

  Future<void> _run(
    Future<void> Function(GoalsRepository repository) action,
    String done,
  ) async {
    if (_busy) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    await runSpaceAction(
      context,
      action: () => action(container.read(goalsRepositoryProvider)),
      refresh: () =>
          container.invalidate(goalsForSpaceProvider(widget.spaceId)),
      fallback: AppLocalizations.of(context).goalError,
      done: done,
    );
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final _GoalCard(:goal, :enabled, :spaceId) = widget;
    final name = t.livingGoalName(goalTextKey(goal.key));
    final reward = DecorItem.fromKey(goal.rewardKey);
    final rewardName = t.decorItemName(goal.rewardKey);
    final countsTasks = goal.key == 'light_week' || goal.key == 'tidy_garage';
    return LuminaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: LuminaSpacing.sm,
        children: [
          Row(
            spacing: 12,
            children: [
              // Uma recompensa que esta versão não conhece fica só com o nome.
              if (reward != null)
                ExcludeSemantics(child: DecorItemThumbnail(reward, size: 56)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.completed ? t.livingGoalDone(name) : name,
                      style: text.titleMedium,
                    ),
                    Text(t.livingGoalBody(goalTextKey(goal.key))),
                  ],
                ),
              ),
            ],
          ),
          Text(
            goal.completed
                ? t.goalRewardReady(rewardName)
                : t.goalReward(rewardName),
            style: text.bodySmall,
          ),
          if (goal.started && !goal.completed)
            LuminaProgressBar(
              completed: goal.progress,
              total: goal.target,
              label: t.livingGoalProgress(goal.progress, goal.target),
            ),
          if (goal.paused && !goal.completed)
            Text(t.goalPaused, style: text.bodySmall)
          else if (countsTasks && !goal.completed)
            Text(t.goalsTasksHint, style: text.bodySmall),
          if (goal.completed)
            LuminaCardAction(
              child: OutlinedButton.icon(
                key: Key('goal-plan-${goal.key}'),
                onPressed: () => GoRouter.of(context).push(AppRoutes.floorplan),
                icon: const Icon(Icons.grid_view_rounded),
                label: Text(t.goalOpenPlan),
              ),
            )
          else if (enabled && !goal.active)
            LuminaCardAction(
              child: FilledButton(
                key: Key('goal-choose-${goal.key}'),
                onPressed: _busy
                    ? null
                    : () => _run(
                        (r) => r.choose(spaceId, goal.key),
                        t.goalChosenDone,
                      ),
                child: Text(goal.paused ? t.goalResume : t.goalChoose),
              ),
            )
          else if (goal.active && ref.watch(isSpaceAdminProvider(spaceId)))
            LuminaCardAction(
              child: OutlinedButton(
                key: Key('goal-pause-${goal.key}'),
                onPressed: _busy
                    ? null
                    : () => _run(
                        (r) => r.pause(spaceId, goal.key),
                        t.goalPausedDone,
                      ),
                child: Text(t.goalPause),
              ),
            ),
        ],
      ),
    );
  }
}
