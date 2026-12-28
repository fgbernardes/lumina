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
import '../../domain/models/floorplan.dart';
import '../../domain/models/luma.dart';
import '../../domain/models/space_member.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../../shared/widgets/lumina_item_card.dart';
import '../../shared/widgets/lumina_item_menu.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../../shared/widgets/lumina_shell.dart';
import '../space_life/space_page.dart';
import 'fairness_section.dart';
import 'luma_rule_form.dart';
import 'maintenance_section.dart';

/// Propostas, regras, manutenção e carga. Só um admin pede, aprova e gere
/// regras. As outras pessoas veem a sua carga e o que há para manter.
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
        body: LuminaEmptyState(
          showLogo: true,
          title: t.dashNoSpace,
          actionLabel: t.dashChooseSpace,
          onAction: toSpaces,
        ),
      );
    }
    final membersValue = ref.watch(spaceMembersForSpaceProvider(spaceId));
    return membersValue.when(
      loading: () => LuminaScaffold(
        title: t.navLuma,
        currentRoute: AppRoutes.luma,
        body: const LuminaLoading(),
      ),
      error: (e, _) => LuminaScaffold(
        title: t.navLuma,
        currentRoute: AppRoutes.luma,
        body: LuminaLoadError(
          message: t.lumaLoadError,
          error: e,
          onRetry: () => ref.invalidate(spaceMembersForSpaceProvider(spaceId)),
        ),
      ),
      data: (members) {
        final isAdmin = members.any(
          (m) => m.userId == myId && m.role == SpaceRole.admin,
        );
        if (!isAdmin) {
          // As duas partes seguem na mesma lista: a que sai do ecrã não se
          // volta a pedir, para a página não saltar.
          ref
            ..listen(fairnessForSpaceProvider(spaceId), (_, _) {})
            ..listen(maintenanceForSpaceProvider(spaceId), (_, _) {});
          return LuminaScaffold(
            title: t.navLuma,
            currentRoute: AppRoutes.luma,
            body: _RefreshableList(
              spaceId: spaceId,
              children: [
                LuminaLumaBanner(
                  key: const Key('luma-admin-only'),
                  message: t.lumaAdminOnly,
                ),
                FairnessSection(
                  spaceId: spaceId,
                  members: members,
                  isAdmin: false,
                  // A manutenção, logo a seguir, já o diz.
                  hideWhenMissing: true,
                ),
                MaintenanceSection(
                  spaceId: spaceId,
                  members: members,
                  isAdmin: false,
                ),
              ],
            ),
          );
        }
        return DefaultTabController(
          length: 4,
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
            bottom: LuminaTabBar(
              labels: [
                t.lumaTabProposals,
                t.lumaTabRules,
                t.lumaTabMaintenance,
                t.lumaTabFairness,
              ],
            ),
            body: TabBarView(
              children: [
                _ProposalsTab(spaceId: spaceId, members: members),
                _RulesTab(spaceId: spaceId, members: members),
                _RefreshableList(
                  spaceId: spaceId,
                  children: [
                    MaintenanceSection(
                      spaceId: spaceId,
                      members: members,
                      isAdmin: true,
                    ),
                  ],
                ),
                _RefreshableList(
                  spaceId: spaceId,
                  children: [
                    FairnessSection(
                      spaceId: spaceId,
                      members: members,
                      isAdmin: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Uma página da Luma que se puxa para atualizar. O que falhar diz-se em cada
/// parte.
class _RefreshableList extends ConsumerWidget {
  const _RefreshableList({required this.spaceId, required this.children});

  final String spaceId;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RefreshIndicator(
    onRefresh: () async {
      ref
        ..invalidate(maintenanceForSpaceProvider(spaceId))
        ..invalidate(fairnessForSpaceProvider(spaceId));
    },
    child: LuminaPageList(
      physics: const AlwaysScrollableScrollPhysics(),
      top: 12,
      children: children,
    ),
  );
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
    final picked = await pickLuminaDate(
      context,
      initialDate: start ? _start : _end,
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

  /// Leva às regras e abre logo o formulário da primeira.
  void _firstRule() {
    DefaultTabController.of(context).animateTo(1);
    showLumaRuleForm(
      context,
      ref,
      spaceId: widget.spaceId,
      members: widget.members,
    );
  }

  Future<void> _propose() async {
    if (_busy) return;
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
    final ok = await confirmAction(
      context,
      title: approve ? t.lumaApproveTitle : t.lumaRejectTitle,
      body: approve ? t.lumaApproveConfirm : t.lumaRejectConfirm,
      confirmKey: Key(
        approve
            ? 'luma-approve-ok-${proposal.id}'
            : 'luma-reject-ok-${proposal.id}',
      ),
      confirmLabel: approve ? t.lumaApprove : t.lumaReject,
    );
    if (!ok || !mounted || _busy) return;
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

  Future<void> _reassign(LumaProposalItem item) async {
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final userId = await openDialog<String>(
      context,
      builder: (_) => _ReassignDialog(item: item, members: widget.members),
    );
    if (userId == null || userId == item.assigneeId || !mounted || _busy) {
      return;
    }
    setState(() => _busy = true);
    await runSpaceAction(
      context,
      action: () => container.read(lumaStoreProvider).reassign(item.id, userId),
      refresh: () =>
          container.invalidate(lumaProposalsForSpaceProvider(widget.spaceId)),
      fallback: t.lumaReassignError,
      done: t.lumaReassigned,
    );
    if (mounted) setState(() => _busy = false);
  }

  String _nameOf(String? userId) {
    // Ninguém disponível, ou alguém que apagou a conta.
    if (userId == null) return AppLocalizations.of(context).lumaNobody;
    for (final m in widget.members) {
      if (m.userId == userId) return m.displayName;
    }
    return AppLocalizations.of(context).dashUnknownMember;
  }

  Future<void> _refresh() async {
    final p = lumaProposalsForSpaceProvider(widget.spaceId);
    ref.invalidate(p);
    try {
      await ref.read(p.future);
    } catch (e) {
      if (!mounted) return;
      final t = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(t, e, fallback: t.lumaLoadError)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = lumaProposalsForSpaceProvider(widget.spaceId);
    final value = ref.watch(p);
    // S8 (0021): só uma proposta pendente de cada vez no espaço
    final hasPending = value.value?.any((x) => x.isPending) ?? false;
    final hasRules =
        ref
            .watch(lumaRulesForSpaceProvider(widget.spaceId))
            .value
            ?.isNotEmpty ??
        true;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: LuminaPageList(
        physics: const AlwaysScrollableScrollPhysics(),
        top: 12,
        children: [
          _PeriodFields(
            start: _start,
            end: _end,
            onPickStart: _busy ? null : () => _pick(start: true),
            onPickEnd: _busy ? null : () => _pick(start: false),
          ),
          const SizedBox(height: 12),
          Center(
            child: FilledButton(
              key: const Key('luma-propose'),
              onPressed: _busy || hasPending ? null : _propose,
              child: LuminaBusyLabel(busy: _busy, child: Text(t.lumaPropose)),
            ),
          ),
          if (hasPending)
            Padding(
              padding: const EdgeInsets.only(top: LuminaSpacing.sm),
              child: Text(
                t.lumaPendingBlocksPropose,
                key: const Key('luma-pending-hint'),
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: LuminaSpacing.sm),
          ...value.when(
            loading: () => const [LuminaLoading()],
            error: (e, _) => [
              LuminaLoadError(
                message: t.lumaLoadError,
                error: e,
                onRetry: () => ref.invalidate(p),
              ),
            ],
            data: (proposals) => [
              if (proposals.isEmpty)
                LuminaEmptyState(
                  key: const Key('luma-empty'),
                  showMascot: true,
                  title: t.lumaEmpty,
                  // Sem regras não há o que propor: o passo seguinte é criá-las.
                  subtitle: hasRules ? t.lumaEmptyAsk : t.lumaRulesEmptySteps,
                  actionLabel: hasRules ? null : t.lumaAddRule,
                  actionIcon: Icons.add,
                  actionKey: const Key('luma-empty-add-rule'),
                  onAction: _firstRule,
                ),
              LuminaCardGrid(
                children: [
                  for (final proposal in proposals)
                    _ProposalCard(
                      proposal: proposal,
                      busy: _busy,
                      nameOf: _nameOf,
                      onApprove: () =>
                          _review(proposal: proposal, approve: true),
                      onReject: () =>
                          _review(proposal: proposal, approve: false),
                      onReassign: _reassign,
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Início e fim do período, lado a lado, ou um por baixo do outro quando a
/// data não cabe (letra muito grande).
class _PeriodFields extends StatelessWidget {
  const _PeriodFields({
    required this.start,
    required this.end,
    required this.onPickStart,
    required this.onPickEnd,
  });

  final DateTime start;
  final DateTime end;
  final VoidCallback? onPickStart;
  final VoidCallback? onPickEnd;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final t = AppLocalizations.of(context);
      final letter = MediaQuery.textScalerOf(context).scale(1);
      final sideBySide = constraints.maxWidth >= 280 * letter;
      final showIcon = !sideBySide || constraints.maxWidth >= 320 * letter;
      final fields = [
        LuminaDateField(
          key: const Key('luma-start'),
          label: t.lumaPeriodStart,
          value: formatDay(start),
          showIcon: showIcon,
          onTap: onPickStart,
        ),
        LuminaDateField(
          key: const Key('luma-end'),
          label: t.lumaPeriodEnd,
          value: formatDay(end),
          showIcon: showIcon,
          onTap: onPickEnd,
        ),
      ];
      return sideBySide
          ? Row(
              spacing: LuminaSpacing.sm,
              children: [for (final field in fields) Expanded(child: field)],
            )
          : Column(spacing: LuminaSpacing.md, children: fields);
    },
  );
}

class _ProposalCard extends StatelessWidget {
  const _ProposalCard({
    required this.proposal,
    required this.busy,
    required this.nameOf,
    required this.onApprove,
    required this.onReject,
    required this.onReassign,
  });

  final LumaProposal proposal;
  final bool busy;
  final String Function(String? userId) nameOf;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final ValueChanged<LumaProposalItem> onReassign;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // Pelo id: duas pessoas podem ter o mesmo nome.
    final people = {for (final item in proposal.items) item.assigneeId}
        .toList();

    return LuminaCard(
      key: Key('luma-proposal-${proposal.id}'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LuminaSplitRow(
            start: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    proposalPeriodLine(
                      t,
                      proposal.periodStart,
                      proposal.periodEnd,
                    ),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  proposalStatusLabel(t, proposal.status),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            end: proposal.items.isEmpty
                ? const SizedBox.shrink()
                : LuminaPointsBadge(
                    badgeKey: Key('luma-proposal-reward-${proposal.id}'),
                    label: '+${proposal.items.length * 10} pts',
                  ),
          ),
          if (people.length >= 2) ...[
            const SizedBox(height: 12),
            _ProposalPeopleGrid(people: people, nameOf: nameOf),
          ],
          const SizedBox(height: 6),
          if (proposal.items.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Text(t.lumaNoItems),
            )
          else
            for (final item in proposal.items)
              _ProposalLine(
                key: Key('luma-item-${item.id}'),
                leading: LuminaMemberAvatar(
                  name: nameOf(item.assigneeId),
                  userId: item.assigneeId,
                  size: 32,
                ),
                text: proposalItemLine(
                  t,
                  item: item,
                  assigneeName: nameOf(item.assigneeId),
                ),
                trailing: !proposal.isPending
                    ? null
                    : IconButton(
                        key: Key('luma-reassign-${item.id}'),
                        tooltip: t.lumaReassignFor(item.ruleTitle ?? ''),
                        icon: const Icon(Icons.swap_horiz_rounded),
                        onPressed: busy ? null : () => onReassign(item),
                      ),
              ),
          if (proposal.isPending)
            OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: LuminaSpacing.sm,
              overflowSpacing: LuminaSpacing.sm,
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
    );
  }
}

/// Uma tarefa da proposta: quem a faz, o texto e o botão para trocar.
class _ProposalLine extends StatelessWidget {
  const _ProposalLine({
    super.key,
    required this.leading,
    required this.text,
    this.trailing,
  });

  final Widget leading;
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => LuminaLeadRow.stacks(context)
      ? Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: LuminaLeadRow(
            leading: leading,
            trailing: trailing,
            child: LuminaFitText(text),
          ),
        )
      : ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          dense: true,
          leading: leading,
          title: Text(text),
          trailing: trailing,
        );
}

/// Escolhe outra pessoa para uma tarefa proposta. Devolve o id dela.
class _ReassignDialog extends StatefulWidget {
  const _ReassignDialog({required this.item, required this.members});

  final LumaProposalItem item;
  final List<SpaceMember> members;

  @override
  State<_ReassignDialog> createState() => _ReassignDialogState();
}

class _ReassignDialogState extends State<_ReassignDialog> {
  // Quem já saiu do espaço não se pode voltar a escolher.
  late String? _userId = widget.members
      .where((m) => m.userId == widget.item.assigneeId)
      .firstOrNull
      ?.userId;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaFormDialog(
      title: t.lumaReassign,
      icon: Icons.swap_horiz_rounded,
      submitLabel: t.lumaRuleSave,
      submitKey: const Key('luma-reassign-save'),
      onSubmit: _userId == null ? null : () => closeDialog(context, _userId),
      children: [
        if (widget.item.ruleTitle case final title?) Text(title),
        luminaDropdown<String>(
          context,
          key: const Key('luma-reassign-who'),
          label: t.lumaReassignWho,
          value: _userId,
          options: [for (final m in widget.members) (m.userId, m.displayName)],
          onChanged: (id) => setState(() => _userId = id),
        ),
      ],
    );
  }
}

/// Grelha equilibrada de avatares na proposta da Luma (3 colunas quando ha 3+ pessoas).
class _ProposalPeopleGrid extends StatelessWidget {
  const _ProposalPeopleGrid({required this.people, required this.nameOf});

  final List<String?> people;
  final String Function(String? userId) nameOf;

  @override
  Widget build(BuildContext context) {
    final cols = people.length >= 3 ? 3 : people.length;
    final rows = <List<String?>>[];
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final userId in row)
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        LuminaMemberAvatar(
                          name: nameOf(userId),
                          userId: userId,
                          size: 40,
                        ),
                        const SizedBox(height: 4),
                        LuminaFitText(
                          nameOf(userId),
                          maxLines: 2,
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

class _RulesTab extends ConsumerStatefulWidget {
  const _RulesTab({required this.spaceId, required this.members});
  final String spaceId;
  final List<SpaceMember> members;

  @override
  ConsumerState<_RulesTab> createState() => _RulesTabState();
}

class _RulesTabState extends ConsumerState<_RulesTab> {
  /// Regras a ser apagadas: o cartão delas fica desativado.
  final _deleting = <String>{};

  String _nameOf(AppLocalizations t, String? userId) {
    if (userId == null) return t.dashUnknownMember;
    for (final m in widget.members) {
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

  void _edit(TaskRule rule) => showLumaRuleForm(
    context,
    ref,
    spaceId: widget.spaceId,
    members: widget.members,
    rule: rule,
  );

  Future<void> _deleteRule(TaskRule rule) async {
    final spaceId = widget.spaceId;
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: t.lumaRuleDeleteTitle,
      body: t.lumaRuleDeleteBody(rule.title),
      confirmKey: const Key('luma-rule-delete-confirm'),
      confirmLabel: t.lumaRuleDelete,
      destructive: true,
    );
    if (!ok || !mounted || !_deleting.add(rule.id)) return;
    setState(() {});
    try {
      await container.read(lumaStoreProvider).deleteRule(rule.id);
      container.invalidate(lumaRulesForSpaceProvider(spaceId));
      container.invalidate(lumaProposalsForSpaceProvider(spaceId));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.lumaRuleDeleted)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.lumaRuleDeleteError),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting.remove(rule.id));
    }
  }

  Future<void> _refresh() async {
    final p = lumaRulesForSpaceProvider(widget.spaceId);
    ref.invalidate(p);
    try {
      await ref.read(p.future);
    } catch (e) {
      if (!mounted) return;
      final t = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(t, e, fallback: t.lumaRulesLoadError),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = lumaRulesForSpaceProvider(widget.spaceId);
    final value = ref.watch(p);
    final zones =
        ref.watch(zonesForSpaceProvider(widget.spaceId)).value ?? const [];
    return value.when(
      loading: () => const LuminaLoading(),
      error: (e, _) => LuminaLoadError(
        message: t.lumaRulesLoadError,
        error: e,
        onRetry: () => ref.invalidate(p),
      ),
      data: (rules) {
        if (rules.isEmpty) {
          return LuminaEmptyState(
            key: const Key('luma-rules-empty'),
            showMascot: true,
            title: t.lumaRulesEmpty,
            subtitle: t.lumaRulesEmptySteps,
            actionLabel: t.lumaAddRule,
            actionIcon: Icons.add,
            actionKey: const Key('luma-rules-empty-add'),
            onAction: () => showLumaRuleForm(
              context,
              ref,
              spaceId: widget.spaceId,
              members: widget.members,
            ),
          );
        }
        final preview = previewNextProposal(
          rules,
          start: ref.watch(clockProvider)(),
        );
        return RefreshIndicator(
          onRefresh: _refresh,
          child: LuminaPageList(
            physics: const AlwaysScrollableScrollPhysics(),
            top: LuminaSpacing.sm,
            children: [
              LuminaCard(
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  key: const Key('luma-next-preview'),
                  shape: const Border(),
                  title: Text(t.lumaPreviewTitle),
                  subtitle: Text(t.lumaPreviewCount(preview.length)),
                  children: [
                    if (preview.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Text(t.lumaPreviewEmpty),
                      ),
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
              ),
              LuminaCardGrid(
                children: [for (final rule in rules) _ruleCard(t, rule, zones)],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _ruleCard(AppLocalizations t, TaskRule rule, List<Zone> zones) {
    final zone = zones.where((z) => z.id == rule.zoneId).firstOrNull;
    final people = <String>[
      if (rule.mode == AssignmentMode.fixed && rule.fixedUserId != null)
        rule.fixedUserId!,
      if (rule.mode == AssignmentMode.rotation)
        for (final rm in rule.membersInOrder) rm.userId,
    ];
    final busy = _deleting.contains(rule.id);
    final colors = Theme.of(context).colorScheme;
    return LuminaItemCard(
      key: Key('luma-rule-${rule.id}'),
      onTap: busy ? null : () => _edit(rule),
      leading: LuminaZoneFurniture(
        kind: zone?.kind ?? ZoneKind.other,
        size: 42,
        showBackdrop: true,
      ),
      title: rule.title,
      menu: LuminaItemMenu(
        key: Key('luma-rule-menu-${rule.id}'),
        itemName: rule.title,
        enabled: !busy,
        actions: [
          LuminaMenuAction(
            key: Key('luma-rule-edit-${rule.id}'),
            icon: Icons.edit_outlined,
            label: t.lumaEditRule,
            onSelected: () => _edit(rule),
          ),
          LuminaMenuAction(
            key: Key('luma-rule-delete-${rule.id}'),
            icon: Icons.delete_outline,
            label: t.lumaRuleDelete,
            destructive: true,
            onSelected: () => _deleteRule(rule),
          ),
        ],
      ),
      children: [
        Text(
          _subtitle(t, rule, zone == null ? null : zoneLabel(t, zone.name)),
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
        if (people.isNotEmpty)
          ExcludeSemantics(
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final userId in people.take(4))
                  LuminaMemberAvatar(
                    name: _nameOf(t, userId),
                    userId: userId,
                    size: 30,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
