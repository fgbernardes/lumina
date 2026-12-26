import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../data/repositories/luma_repository.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/luma.dart';
import '../../domain/models/space_member.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../../shared/widgets/lumina_shell.dart';
import 'luma_rule_form.dart';

/// Propostas e regras da Luma. Só um admin pede, aprova e gere regras.
class LumaScreen extends ConsumerWidget {
  const LumaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    final myId = ref.watch(authRepositoryProvider).userId;
    void toSpaces() => GoRouter.maybeOf(context)?.go(AppRoutes.spaces);
    if (spaceId == null) {
      return LuminaScaffold(
        title: t.navLuma,
        currentRoute: AppRoutes.luma,
        showSpaceChip: false,
        body: _Message(
          text: t.dashNoSpace,
          action: t.dashChooseSpace,
          onAction: toSpaces,
        ),
      );
    }
    final membersValue = ref.watch(spaceMembersForSpaceProvider(spaceId));
    return membersValue.when(
      loading: () => LuminaScaffold(
        title: t.navLuma,
        currentRoute: AppRoutes.luma,
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => LuminaScaffold(
        title: t.navLuma,
        currentRoute: AppRoutes.luma,
        body: _Message(
          text: t.lumaLoadError,
          action: t.retry,
          onAction: () => ref.invalidate(spaceMembersForSpaceProvider(spaceId)),
        ),
      ),
      data: (members) {
        final isAdmin = members.any(
          (m) => m.userId == myId && m.role == SpaceRole.admin,
        );
        if (!isAdmin) {
          return LuminaScaffold(
            title: t.navLuma,
            currentRoute: AppRoutes.luma,
            body: _Message(
              text: t.lumaAdminOnly,
              key: const Key('luma-admin-only'),
            ),
          );
        }
        return DefaultTabController(
          length: 2,
          child: LuminaScaffold(
            title: t.navLuma,
            currentRoute: AppRoutes.luma,
            actions: [
              IconButton(
                key: const Key('luma-add-rule'),
                tooltip: t.lumaAddRule,
                icon: const Icon(Icons.add),
                onPressed: () => showLumaRuleForm(
                  context,
                  ref,
                  spaceId: spaceId,
                  members: members,
                ),
              ),
            ],
            bottom: TabBar(
              tabs: [
                Tab(text: t.lumaTabProposals),
                Tab(text: t.lumaTabRules),
              ],
            ),
            body: TabBarView(
              children: [
                _ProposalsTab(spaceId: spaceId, members: members),
                _RulesTab(spaceId: spaceId, members: members),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ProposalsTab extends ConsumerStatefulWidget {
  const _ProposalsTab({required this.spaceId, required this.members});
  final String spaceId;
  final List<SpaceMember> members;

  @override
  ConsumerState<_ProposalsTab> createState() => _ProposalsTabState();
}

class _ProposalsTabState extends ConsumerState<_ProposalsTab> {
  late DateTime _start;
  late DateTime _end;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final today = ref.read(clockProvider)();
    _start = DateTime(today.year, today.month, today.day);
    _end = DateTime(today.year, today.month, today.day + 6);
  }

  Future<void> _pick({required bool start}) async {
    final now = ref.read(clockProvider)();
    final initial = start ? _start : _end;
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('pt', 'PT'),
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _start = DateTime(picked.year, picked.month, picked.day);
      } else {
        _end = DateTime(picked.year, picked.month, picked.day);
      }
    });
  }

  Future<void> _propose() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    if (!isProposalPeriodValid(_start, _end)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.lumaPeriodInvalid)));
      return;
    }
    setState(() => _busy = true);
    try {
      await container
          .read(lumaStoreProvider)
          .propose(spaceId: widget.spaceId, start: _start, end: _end);
      container.invalidate(lumaProposalsForSpaceProvider(widget.spaceId));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(t, e, fallback: t.lumaProposeError),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _review({
    required LumaProposal proposal,
    required bool approve,
  }) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(approve ? t.lumaApproveConfirm : t.lumaRejectConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t.lumaCancel),
          ),
          TextButton(
            key: Key(
              approve
                  ? 'luma-approve-ok-${proposal.id}'
                  : 'luma-reject-ok-${proposal.id}',
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(approve ? t.lumaApprove : t.lumaReject),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final store = container.read(lumaStoreProvider);
      if (approve) {
        final created = await store.approve(proposal.id);
        // Aprovar cria as tarefas e avança a rotação das regras.
        container.invalidate(lumaProposalsForSpaceProvider(widget.spaceId));
        container.invalidate(lumaRulesForSpaceProvider(widget.spaceId));
        container.invalidate(tasksForSpaceProvider(widget.spaceId));
        container.invalidate(myDashboardProvider(widget.spaceId));
        container.invalidate(spaceDashboardProvider(widget.spaceId));
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.lumaApproved(created))));
      } else {
        await store.reject(proposal.id);
        container.invalidate(lumaProposalsForSpaceProvider(widget.spaceId));
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.lumaRejected)));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              t,
              e,
              fallback: approve ? t.lumaApproveError : t.lumaRejectError,
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _nameOf(String? userId) {
    for (final m in widget.members) {
      if (m.userId == userId) return m.displayName;
    }
    return AppLocalizations.of(context).dashUnknownMember;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = lumaProposalsForSpaceProvider(widget.spaceId);
    final value = ref.watch(p);
    // S8 (0021): só uma proposta pendente de cada vez no espaço
    final hasPending = value.value?.any((x) => x.isPending) ?? false;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: LuminaCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      key: const Key('luma-start'),
                      borderRadius: BorderRadius.circular(LuminaRadius.sm),
                      onTap: _busy ? null : () => _pick(start: true),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              t.lumaPeriodStart,
                              style: theme.textTheme.labelSmall,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 14,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    formatDay(_start),
                                    style: theme.textTheme.titleSmall,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  VerticalDivider(
                    width: 12,
                    thickness: 1,
                    indent: 6,
                    endIndent: 6,
                    color: isDark
                        ? LuminaTokens.escuroBordaSuave
                        : LuminaTokens.bordaSuave,
                  ),
                  Expanded(
                    child: InkWell(
                      key: const Key('luma-end'),
                      borderRadius: BorderRadius.circular(LuminaRadius.sm),
                      onTap: _busy ? null : () => _pick(start: false),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              t.lumaPeriodEnd,
                              style: theme.textTheme.labelSmall,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Icon(
                                  Icons.event_outlined,
                                  size: 14,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    formatDay(_end),
                                    style: theme.textTheme.titleSmall,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: FilledButton(
            key: const Key('luma-propose'),
            onPressed: _busy || hasPending ? null : _propose,
            child: Text(t.lumaPropose),
          ),
        ),
        if (hasPending)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              t.lumaPendingBlocksPropose,
              key: const Key('luma-pending-hint'),
              textAlign: TextAlign.center,
            ),
          ),
        Expanded(
          child: value.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => _Message(
              text: t.lumaLoadError,
              action: t.retry,
              onAction: () => ref.invalidate(p),
            ),
            data: (proposals) {
              if (proposals.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      t.lumaEmpty,
                      key: const Key('luma-empty'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(p);
                  try {
                    await ref.read(p.future);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            friendlyErrorMessage(
                              t,
                              e,
                              fallback: t.lumaLoadError,
                            ),
                          ),
                        ),
                      );
                    }
                  }
                },
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 56),
                  itemCount: proposals.length,
                  itemBuilder: (context, i) {
                    final proposal = proposals[i];
                    return _ProposalCard(
                      proposal: proposal,
                      busy: _busy,
                      nameOf: _nameOf,
                      onApprove: () =>
                          _review(proposal: proposal, approve: true),
                      onReject: () =>
                          _review(proposal: proposal, approve: false),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ProposalCard extends StatelessWidget {
  const _ProposalCard({
    required this.proposal,
    required this.busy,
    required this.nameOf,
    required this.onApprove,
    required this.onReject,
  });

  final LumaProposal proposal;
  final bool busy;
  final String Function(String? userId) nameOf;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final assignees = <String, int>{};
    for (final item in proposal.items) {
      final name = nameOf(item.assigneeId);
      assignees[name] = (assignees[name] ?? 0) + 1;
    }
    final people = assignees.entries.toList();

    return Card(
      key: Key('luma-proposal-${proposal.id}'),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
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
                        proposalPeriodLine(
                          t,
                          proposal.periodStart,
                          proposal.periodEnd,
                        ),
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        proposalStatusLabel(t, proposal.status),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (proposal.items.isNotEmpty)
                  LuminaPointsBadge(
                    badgeKey: Key('luma-proposal-reward-${proposal.id}'),
                    label: '+${proposal.items.length * 10} pts',
                  ),
              ],
            ),
            if (people.length >= 2) ...[
              const SizedBox(height: 12),
              _ProposalPeopleGrid(people: people),
            ],
            const SizedBox(height: 6),
            if (proposal.items.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                child: Text(t.lumaNoItems),
              )
            else
              for (final item in proposal.items)
                ListTile(
                  key: Key('luma-item-${item.id}'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  dense: true,
                  leading: LuminaMemberAvatar(
                    name: nameOf(item.assigneeId),
                    size: 32,
                  ),
                  title: Text(
                    proposalItemLine(
                      t,
                      item: item,
                      assigneeName: nameOf(item.assigneeId),
                    ),
                  ),
                ),
            if (proposal.isPending)
              OverflowBar(
                children: [
                  TextButton(
                    key: Key('luma-reject-${proposal.id}'),
                    onPressed: busy ? null : onReject,
                    child: Text(t.lumaReject),
                  ),
                  FilledButton(
                    key: Key('luma-approve-${proposal.id}'),
                    onPressed: busy ? null : onApprove,
                    child: Text(t.lumaApprove),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Grelha equilibrada de avatares na proposta da Luma (3 colunas quando ha 3+ pessoas).
class _ProposalPeopleGrid extends StatelessWidget {
  const _ProposalPeopleGrid({required this.people});

  final List<MapEntry<String, int>> people;

  @override
  Widget build(BuildContext context) {
    final cols = people.length >= 3 ? 3 : people.length;
    final rows = <List<MapEntry<String, int>>>[];
    for (int i = 0; i < people.length; i += cols) {
      rows.add(people.sublist(i, (i + cols).clamp(0, people.length)));
    }
    final theme = Theme.of(context);
    return Column(
      key: const Key('luma-proposal-avatars-grid'),
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (final entry in row)
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        LuminaMemberAvatar(name: entry.key, size: 40),
                        const SizedBox(height: 4),
                        Text(
                          entry.key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                for (int pad = row.length; pad < cols; pad++)
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ),
      ],
    );
  }
}

class _RulesTab extends ConsumerWidget {
  const _RulesTab({required this.spaceId, required this.members});
  final String spaceId;
  final List<SpaceMember> members;

  String _nameOf(AppLocalizations t, String? userId) {
    if (userId == null) return t.dashUnknownMember;
    for (final m in members) {
      if (m.userId == userId) return m.displayName;
    }
    return t.dashUnknownMember;
  }

  String _subtitle(AppLocalizations t, TaskRule rule, String? zoneName) {
    final parts = <String>[
      recurrenceLabel(t, rule.recurrence),
      if (rule.recurrence == Recurrence.weekly && rule.weekday != null)
        weekdayLabel(t, rule.weekday!),
      assignmentModeLabel(t, rule.mode),
      if (rule.mode == AssignmentMode.fixed) _nameOf(t, rule.fixedUserId),
      if (rule.mode == AssignmentMode.rotation)
        rule.membersInOrder.map((m) => _nameOf(t, m.userId)).join(', '),
      if (zoneName != null && zoneName.isNotEmpty) zoneName,
      if (!rule.active) t.lumaRuleInactive,
    ];
    return parts.where((s) => s.isNotEmpty).join(' · ');
  }

  Future<void> _deleteRule(
    BuildContext context,
    WidgetRef ref,
    TaskRule rule,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.lumaRuleDeleteTitle),
        content: Text(t.lumaRuleDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('luma-rule-delete-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.lumaRuleDelete),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await container.read(lumaStoreProvider).deleteRule(rule.id);
      container.invalidate(lumaRulesForSpaceProvider(spaceId));
      container.invalidate(lumaProposalsForSpaceProvider(spaceId));
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.lumaRuleDeleted)));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.lumaRuleDeleteError),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = lumaRulesForSpaceProvider(spaceId);
    final value = ref.watch(p);
    final zones = ref.watch(zonesForSpaceProvider(spaceId)).value ?? const [];
    return value.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _Message(
        text: t.lumaRulesLoadError,
        action: t.retry,
        onAction: () => ref.invalidate(p),
      ),
      data: (rules) {
        if (rules.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                t.lumaRulesEmpty,
                key: const Key('luma-rules-empty'),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        final preview = previewNextProposal(
          rules,
          start: ref.watch(clockProvider)(),
        );
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(p);
            try {
              await ref.read(p.future);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      friendlyErrorMessage(
                        t,
                        e,
                        fallback: t.lumaRulesLoadError,
                      ),
                    ),
                  ),
                );
              }
            }
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              ExpansionTile(
                key: const Key('luma-next-preview'),
                title: Text(t.lumaPreviewTitle),
                subtitle: Text('${preview.length}'),
                children: preview.isEmpty
                    ? [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Text(t.lumaPreviewEmpty),
                        ),
                      ]
                    : [
                        for (final item in preview)
                          ListTile(
                            dense: true,
                            title: Text(item.title),
                            subtitle: Text(
                              '${formatDay(item.dueDate)} · ${_nameOf(t, item.assigneeId)}',
                            ),
                          ),
                      ],
              ),
              for (final rule in rules)
                Builder(
                  builder: (context) {
                    String? zoneName;
                    ZoneKind? zoneKind;
                    for (final z in zones) {
                      if (z.id == rule.zoneId) {
                        zoneName = zoneLabel(t, z.name);
                        zoneKind = z.kind;
                        break;
                      }
                    }
                    final rulePeople = <String>[
                      if (rule.mode == AssignmentMode.fixed &&
                          rule.fixedUserId != null)
                        _nameOf(t, rule.fixedUserId),
                      if (rule.mode == AssignmentMode.rotation)
                        for (final rm in rule.membersInOrder)
                          _nameOf(t, rm.userId),
                    ];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: LuminaCard(
                        padding: EdgeInsets.zero,
                        onTap: () => showLumaRuleForm(
                          context,
                          ref,
                          spaceId: spaceId,
                          members: members,
                          rule: rule,
                        ),
                        child: ListTile(
                          key: Key('luma-rule-${rule.id}'),
                          leading: LuminaZoneFurniture(
                            kind: zoneKind ?? ZoneKind.other,
                            size: 42,
                            showBackdrop: true,
                          ),
                          title: Text(
                            rule.title,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 2),
                              Text(_subtitle(t, rule, zoneName)),
                              if (rulePeople.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    for (final person in rulePeople.take(4))
                                      LuminaMemberAvatar(
                                        name: person,
                                        size: 26,
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.edit_outlined,
                                key: Key('luma-rule-edit-${rule.id}'),
                                size: 20,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              IconButton(
                                key: Key('luma-rule-delete-${rule.id}'),
                                tooltip: t.lumaRuleDelete,
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () =>
                                    _deleteRule(context, ref, rule),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action, this.onAction, super.key});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}
