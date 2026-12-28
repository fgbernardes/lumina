import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_item_card.dart';
import '../../shared/widgets/lumina_item_menu.dart';
import '../../shared/widgets/lumina_list_tail.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../../shared/widgets/lumina_shell.dart';
import '../../data/repositories/expenses_repository.dart';
import '../../data/repositories/list_limits.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/space_members_repository.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/settlement.dart';
import '../../domain/models/dashboard.dart';
import '../../domain/models/space_member.dart';

/// Pessoa com quem se pode acertar contas: membro atual ou ex-membro.
class _SettlePerson {
  const _SettlePerson(this.userId, this.name);
  final String userId;
  final String name;
}

/// Nomes dos ex-membros que aparecem nos saldos de `space_dashboard`.
/// A RPC devolve «Membro removido» quando a conta foi apagada.
Map<String, String> _formerNamesFromBalances(
  List<UserAmount>? balances,
  Set<String> currentIds,
  String unknown,
) => {
  if (balances != null)
    for (final b in balances)
      if (!currentIds.contains(b.userId)) b.userId: b.displayName ?? unknown,
};

/// Pessoas para o diálogo de acerto (J1): os membros atuais e quem já saiu
/// mas ainda tem contas por acertar. Com saldos visíveis (`can_see_expenses`),
/// entram os ex-membros com saldo diferente de zero e o nome vem da RPC.
/// Sem saldos visíveis, entram os ex-membros que aparecem nas despesas e nos
/// acertos que o utilizador consegue ver, sem nome conhecido.
List<_SettlePerson> _settlementPeople({
  required List<SpaceMember> members,
  required SpaceDashboard? dashboard,
  required List<SettlementPerson> rpcPeople,
  required List<Expense> expenses,
  required List<Settlement> settlements,
  required String unknown,
  required String removedMember,
}) {
  final currentIds = {for (final m in members) m.userId};
  final people = [
    for (final m in members)
      _SettlePerson(m.userId, memberDisplayName(m, unknown)),
  ];
  final balances = dashboard?.balances;
  if (balances != null) {
    final former = _formerNamesFromBalances(balances, currentIds, unknown);
    for (final b in balances) {
      if (!currentIds.contains(b.userId) && b.value != 0) {
        people.add(_SettlePerson(b.userId, former[b.userId]!));
      }
    }
    return people;
  }
  final seen = <String>{};
  void add(String id, String name) {
    if (currentIds.contains(id) || !seen.add(id)) return;
    people.add(_SettlePerson(id, name));
  }

  for (final p in rpcPeople) {
    add(p.id, p.displayName ?? removedMember);
  }
  for (final e in expenses) {
    add(e.paidBy, unknown);
  }
  for (final st in settlements) {
    add(st.fromUser, unknown);
    add(st.toUser, unknown);
  }
  return people;
}

/// Despesas do espaço atual: saldo, lista e criação com rateio.
class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    String spaceId,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final created = await openDialog<bool>(
      context,
      barrierDismissible: false,
      builder: (_) => _CreateExpenseDialog(spaceId: spaceId),
    );
    if (created == true) {
      container.invalidate(expensesForSpaceProvider(spaceId));
      container.invalidate(myBalanceProvider(spaceId));
      container.invalidate(myDashboardProvider(spaceId));
      container.invalidate(spaceDashboardProvider(spaceId));
    }
  }

  Future<void> _settle(
    BuildContext context,
    WidgetRef ref,
    String spaceId,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final created = await openDialog<bool>(
      context,
      barrierDismissible: false,
      builder: (_) => _CreateSettlementDialog(spaceId: spaceId),
    );
    if (created == true) {
      container.invalidate(settlementsForSpaceProvider(spaceId));
      container.invalidate(settlementPeopleForSpaceProvider(spaceId));
      container.invalidate(myBalanceProvider(spaceId));
      container.invalidate(myDashboardProvider(spaceId));
      container.invalidate(spaceDashboardProvider(spaceId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    void toSpaces() => GoRouter.maybeOf(context)?.go(AppRoutes.spaces);
    if (spaceId == null) {
      return LuminaScaffold(
        title: t.navExpenses,
        currentRoute: AppRoutes.expenses,
        showSpaceChip: false,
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
    return LuminaScaffold(
      title: t.navExpenses,
      currentRoute: AppRoutes.expenses,
      actions: [
        LuminaRefreshButton(
          key: const Key('expenses-refresh'),
          tooltip: t.actionRefresh,
          onPressed: () {
            ref.invalidate(expensesForSpaceProvider(spaceId));
            ref.invalidate(settlementsForSpaceProvider(spaceId));
            ref.invalidate(myBalanceProvider(spaceId));
            ref.invalidate(spaceMembersForSpaceProvider(spaceId));
            ref.invalidate(spaceDashboardProvider(spaceId));
          },
        ),
      ],
      body: _ExpensesBody(
        spaceId: spaceId,
        onCreate: () => _create(context, ref, spaceId),
        onSettle: () => _settle(context, ref, spaceId),
      ),
    );
  }
}

class _ExpensesBody extends ConsumerStatefulWidget {
  const _ExpensesBody({
    required this.spaceId,
    required this.onCreate,
    required this.onSettle,
  });
  final String spaceId;
  final VoidCallback onCreate;
  final VoidCallback onSettle;

  @override
  ConsumerState<_ExpensesBody> createState() => _ExpensesBodyState();
}

class _ExpensesBodyState extends ConsumerState<_ExpensesBody> {
  /// Despesas e acertos a ser apagados: o menu deles fica desativado.
  final _deleting = <String>{};

  Future<void> _confirmDelete({
    required String id,
    required String title,
    required String body,
    required Key confirmKey,
    required String confirmLabel,
    required Future<void> Function(ExpenseStore store) delete,
    required String fallbackError,
  }) async {
    final spaceId = widget.spaceId;
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: title,
      body: body,
      confirmKey: confirmKey,
      confirmLabel: confirmLabel,
      destructive: true,
    );
    if (!ok || !mounted || !_deleting.add(id)) return;
    setState(() {});
    try {
      await delete(container.read(expenseStoreProvider));
      container.invalidate(expensesForSpaceProvider(spaceId));
      container.invalidate(settlementsForSpaceProvider(spaceId));
      container.invalidate(myBalanceProvider(spaceId));
      container.invalidate(myDashboardProvider(spaceId));
      container.invalidate(spaceDashboardProvider(spaceId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyErrorMessage(t, e, fallback: fallbackError)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting.remove(id));
    }
  }

  Future<void> _deleteExpense(Expense expense) {
    final t = AppLocalizations.of(context);
    return _confirmDelete(
      id: expense.id,
      title: t.expensesDeleteConfirmTitle,
      body: t.expensesDeleteConfirmBody(
        expense.title,
        formatEuros(expense.amountCents),
      ),
      confirmKey: const Key('expenses-delete-confirm'),
      confirmLabel: t.expensesDeleteConfirm,
      delete: (store) => store.deleteExpense(expense.id),
      fallbackError: t.expensesDeleteError,
    );
  }

  Future<void> _deleteSettlement(Settlement settlement, String label) {
    final t = AppLocalizations.of(context);
    return _confirmDelete(
      id: settlement.id,
      title: t.settlementsDeleteConfirmTitle,
      body: t.settlementsDeleteConfirmBody(label),
      confirmKey: const Key('settlements-delete-confirm'),
      confirmLabel: t.settlementsDeleteConfirm,
      delete: (store) => store.deleteSettlement(settlement.id),
      fallbackError: t.settlementsDeleteError,
    );
  }

  Future<void> _refresh() async {
    final spaceId = widget.spaceId;
    ref.invalidate(expensesForSpaceProvider(spaceId));
    ref.invalidate(settlementsForSpaceProvider(spaceId));
    ref.invalidate(settlementPeopleForSpaceProvider(spaceId));
    ref.invalidate(myBalanceProvider(spaceId));
    ref.invalidate(spaceMembersForSpaceProvider(spaceId));
    try {
      await Future.wait([
        ref.read(expensesForSpaceProvider(spaceId).future),
        ref.read(settlementsForSpaceProvider(spaceId).future),
        ref.read(myBalanceProvider(spaceId).future),
        ref.read(spaceMembersForSpaceProvider(spaceId).future),
      ]);
    } catch (e) {
      if (!mounted) return;
      final t = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(t, e, fallback: t.expensesLoadError),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final spaceId = widget.spaceId;
    final list = ref.watch(expensesForSpaceProvider(spaceId));
    final expensesList = (LongList.expenses, spaceId);
    final limit = ref.watch(listLimitProvider(expensesList));
    void retryList() => ref.invalidate(expensesForSpaceProvider(spaceId));
    final settlements = ref.watch(settlementsForSpaceProvider(spaceId));
    final members = ref.watch(spaceMembersForSpaceProvider(spaceId));
    final myId = ref.watch(authRepositoryProvider).userId;
    final memberList = members.value ?? const <SpaceMember>[];
    final isAdmin = memberList.any(
      (m) => m.userId == myId && m.role == SpaceRole.admin,
    );
    final dashboard = ref.watch(spaceDashboardProvider(spaceId)).value;
    final names = {
      for (final m in memberList)
        m.userId: memberDisplayName(m, t.dashUnknownMember),
    };
    // Ex-membros: usa o nome dos saldos do painel do espaço, quando visíveis.
    _formerNamesFromBalances(
      dashboard?.balances,
      {for (final m in memberList) m.userId},
      t.dashUnknownMember,
    ).forEach((id, name) => names.putIfAbsent(id, () => name));

    return RefreshIndicator(
      onRefresh: _refresh,
      child: list.when(
        // Ao ver mais ou ao falhar uma atualização, a lista não desaparece.
        skipLoadingOnReload: true,
        skipError: true,
        loading: () => const LuminaSkeletonList(),
        error: (e, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            LuminaLoadError(
              message: t.expensesLoadError,
              error: e,
              onRetry: () {
                ref.invalidate(expensesForSpaceProvider(spaceId));
                ref.invalidate(settlementsForSpaceProvider(spaceId));
                ref.invalidate(myBalanceProvider(spaceId));
              },
            ),
          ],
        ),
        data: (rows) => LayoutBuilder(
          builder: (context, constraints) {
            final (shown: items, :hasMore) = cutToLimit(rows, limit);
            final page = luminaPagePadding(context, constraints.maxWidth);
            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: page.copyWith(top: LuminaSpacing.sm, bottom: 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LuminaStaleNotice(value: list, onRetry: retryList),
                        _BalanceBanner(
                          spaceId: spaceId,
                          onCreate: widget.onCreate,
                          onSettle: widget.onSettle,
                        ),
                      ],
                    ),
                  ),
                ),
                if (items.isEmpty)
                  SliverPadding(
                    padding: page.copyWith(top: 12, bottom: 12),
                    sliver: SliverToBoxAdapter(
                      child: LuminaEmptyState(
                        icon: Icons.payments_outlined,
                        title: t.expensesEmpty,
                        actionKey: const Key('expenses-empty-create'),
                        actionIcon: Icons.add,
                        actionLabel: t.expensesCreate,
                        onAction: widget.onCreate,
                        key: const Key('expenses-empty'),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: page.copyWith(top: 0, bottom: 0),
                    sliver: SliverList.builder(
                      itemCount: luminaRowCount(context, items.length),
                      itemBuilder: (context, row) => LuminaCardRow(
                        row: row,
                        count: items.length,
                        itemBuilder: (index) {
                          final e = items[index];
                          return _ExpenseTile(
                            expense: e,
                            paidByName: names[e.paidBy] ?? t.dashUnknownMember,
                            busy: _deleting.contains(e.id),
                            onDelete:
                                canDeleteExpense(
                                  expense: e,
                                  userId: myId,
                                  isAdmin: isAdmin,
                                )
                                ? () => _deleteExpense(e)
                                : null,
                          );
                        },
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: page.copyWith(top: 0, bottom: 0),
                  sliver: SliverToBoxAdapter(
                    child: LuminaListTail(
                      list: expensesList,
                      value: list,
                      hasMore: hasMore,
                      shown: items.length,
                      onRetry: retryList,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: page.copyWith(top: 0, bottom: 0),
                  sliver: _SettlementsSection(
                    spaceId: spaceId,
                    value: settlements,
                    names: names,
                    isAdmin: isAdmin,
                    deleting: _deleting,
                    onDeleteSettlement: _deleteSettlement,
                  ),
                ),
                SliverPadding(
                  padding: page.copyWith(top: LuminaSpacing.sm),
                  sliver: SliverToBoxAdapter(
                    child: LuminaLumaBanner(message: t.expensesSettleLumaTip),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BalanceBanner extends ConsumerWidget {
  const _BalanceBanner({
    required this.spaceId,
    required this.onCreate,
    required this.onSettle,
  });
  final String spaceId;
  final VoidCallback onCreate;
  final VoidCallback onSettle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final value = ref.watch(myBalanceProvider(spaceId));
    // Os botões ficam sempre à vista: sem o saldo também se registam despesas.
    final actions = Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        FilledButton.icon(
          key: const Key('expenses-create'),
          onPressed: onCreate,
          icon: const Icon(Icons.add, size: 18),
          label: Text(t.expensesCreate),
        ),
        OutlinedButton.icon(
          key: const Key('expenses-settle'),
          onPressed: onSettle,
          icon: const Icon(Icons.handshake_outlined, size: 18),
          label: Text(t.expensesSettle),
        ),
      ],
    );
    return value.when(
      loading: () => LuminaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [const LuminaLoading(padding: 12), actions],
        ),
      ),
      error: (e, _) => LuminaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LuminaInlineError(
              key: const Key('expenses-balance-error'),
              message: t.expensesBalanceError,
              error: e,
              onRetry: () => ref.invalidate(myBalanceProvider(spaceId)),
            ),
            actions,
          ],
        ),
      ),
      data: (cents) {
        final text = cents > 0
            ? t.expensesBalanceCredit(formatEuros(cents))
            : cents < 0
            ? t.expensesBalanceDebt(formatEuros(-cents))
            : t.expensesBalanceEven;
        final tone = cents > 0
            ? LuminaBadgeTone.success
            : (cents < 0 ? LuminaBadgeTone.warning : LuminaBadgeTone.neutral);
        final icon = cents > 0
            ? Icons.arrow_downward_rounded
            : (cents < 0
                  ? Icons.arrow_upward_rounded
                  : Icons.check_circle_outline);
        final badgeText = cents > 0
            ? t.expensesBadgeCredit
            : (cents < 0 ? t.expensesBadgeDebt : t.expensesBadgeEven);
        return LuminaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LuminaStatusBadge(label: badgeText, icon: icon, tone: tone),
              const SizedBox(height: 10),
              LuminaFitText(
                text,
                key: const Key('expenses-balance'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              actions,
            ],
          ),
        );
      },
    );
  }
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({
    required this.expense,
    required this.paidByName,
    required this.busy,
    this.onDelete,
  });
  final Expense expense;
  final String paidByName;
  final bool busy;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final split = switch (expense.split) {
      SplitMethod.equal => t.expensesSplitEqual,
      SplitMethod.shares => t.expensesSplitShares,
      SplitMethod.exact => t.expensesSplitExact,
    };
    return LuminaItemCard(
      key: Key('expenses-item-${expense.id}'),
      leading: const LuminaIconTile(Icons.receipt_long_outlined),
      title: expense.title,
      menu: onDelete == null
          ? null
          : LuminaItemMenu(
              key: Key('expenses-menu-${expense.id}'),
              itemName: expense.title,
              enabled: !busy,
              actions: [
                LuminaMenuAction(
                  key: Key('expenses-delete-${expense.id}'),
                  icon: Icons.delete_outline,
                  label: t.expensesDelete,
                  destructive: true,
                  onSelected: onDelete!,
                ),
              ],
            ),
      children: [
        Text(
          '${t.expensesPaidByLabel(paidByName)} · $split · ${formatDay(expense.spentAt)}',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        // Montante em linha propria e com simbolo de euro unico (ex.: 45,00 €)
        LuminaStatusBadge(
          key: Key('expenses-amount-${expense.id}'),
          label: formatEuros(expense.amountCents),
          icon: Icons.payments_outlined,
          tone: LuminaBadgeTone.info,
        ),
      ],
    );
  }
}

/// Abre o diálogo de criação de despesa, opcionalmente pré-ligado a um item
/// de compras ou a uma tarefa (R-27).
Future<bool?> showCreateExpenseDialog(
  BuildContext context,
  WidgetRef ref, {
  required String spaceId,
  String? initialTitle,
  String? shoppingItemId,
  String? taskId,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final created = await openDialog<bool>(
    context,
    barrierDismissible: false,
    builder: (_) => _CreateExpenseDialog(
      spaceId: spaceId,
      initialTitle: initialTitle,
      shoppingItemId: shoppingItemId,
      taskId: taskId,
    ),
  );
  if (created == true) {
    container.invalidate(expensesForSpaceProvider(spaceId));
    container.invalidate(myBalanceProvider(spaceId));
    container.invalidate(myDashboardProvider(spaceId));
    container.invalidate(spaceDashboardProvider(spaceId));
  }
  return created;
}

class _CreateExpenseDialog extends ConsumerStatefulWidget {
  const _CreateExpenseDialog({
    required this.spaceId,
    this.initialTitle,
    this.shoppingItemId,
    this.taskId,
  });
  final String spaceId;
  final String? initialTitle;
  final String? shoppingItemId;
  final String? taskId;

  @override
  ConsumerState<_CreateExpenseDialog> createState() =>
      _CreateExpenseDialogState();
}

class _CreateExpenseDialogState extends ConsumerState<_CreateExpenseDialog> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _weights = <String, TextEditingController>{};
  final _exacts = <String, TextEditingController>{};
  final _selected = <String>{};
  late DateTime _spentAt;
  String? _paidBy;
  SplitMethod _split = SplitMethod.equal;
  bool _busy = false;
  String? _error;
  bool _initedMembers = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialTitle != null) {
      _title.text = widget.initialTitle!;
    }
    final now = ref.read(clockProvider)();
    _spentAt = DateTime(now.year, now.month, now.day);
  }

  TextEditingController _ctrl(
    Map<String, TextEditingController> map,
    String id,
    String initial,
  ) {
    return map.putIfAbsent(id, () => TextEditingController(text: initial));
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    for (final c in _weights.values) {
      c.dispose();
    }
    for (final c in _exacts.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _ensureMembers(List<SpaceMember> members, String? myId) {
    if (_initedMembers || members.isEmpty) return;
    _initedMembers = true;
    _selected
      ..clear()
      ..addAll(members.map((m) => m.userId));
    _paidBy = (myId != null && members.any((m) => m.userId == myId))
        ? myId
        : members.first.userId;
  }

  Future<void> _pickDate() async {
    final picked = await pickLuminaDate(
      context,
      initialDate: _spentAt,
      firstDate: DateTime(2000),
      lastDate: ref.read(clockProvider)(),
    );
    if (picked == null || !mounted) return;
    setState(() => _spentAt = picked);
  }

  List<ExpenseParticipant>? _participants() {
    final t = AppLocalizations.of(context);
    if (_selected.isEmpty) {
      _error = t.expensesParticipantsInvalid;
      return null;
    }
    if (_split == SplitMethod.equal) {
      return [for (final id in _selected) ExpenseParticipant(id)];
    }
    if (_split == SplitMethod.shares) {
      final parts = <ExpenseParticipant>[];
      for (final id in _selected) {
        final w = parseShareWeight(_ctrl(_weights, id, '1').text);
        if (w == null) {
          _error = t.expensesWeightInvalid;
          return null;
        }
        parts.add(ExpenseParticipant(id, weight: w));
      }
      return parts;
    }
    final total = parseEurosToCents(_amount.text);
    if (total == null) {
      _error = t.expensesAmountInvalid;
      return null;
    }
    final parts = <ExpenseParticipant>[];
    var sum = 0;
    for (final id in _selected) {
      final cents = parseEurosToCents(_ctrl(_exacts, id, '').text);
      if (cents == null) {
        _error = t.expensesAmountInvalid;
        return null;
      }
      sum += cents;
      parts.add(ExpenseParticipant(id, amountCents: cents));
    }
    if (sum != total) {
      _error = t.expensesExactSumInvalid;
      return null;
    }
    return parts;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    setState(() => _error = null);
    if (!validateForm(_form)) return;
    final participants = _participants();
    if (participants == null) {
      setState(() {});
      return;
    }
    final amount = parseEurosToCents(_amount.text);
    if (amount == null || _paidBy == null) {
      setState(() => _error = t.expensesAmountInvalid);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(expenseStoreProvider)
          .createExpense(
            spaceId: widget.spaceId,
            title: _title.text.trim(),
            amountCents: amount,
            paidBy: _paidBy!,
            split: _split,
            participants: participants,
            spentAt: _spentAt,
            shoppingItemId: widget.shoppingItemId,
            taskId: widget.taskId,
          );
      if (mounted) closeDialog(context, true);
    } catch (e) {
      if (mounted) {
        // Se afinal ficou guardado, já aparece quando se fechar o aviso.
        if (mayHaveBeenSaved(e)) {
          ref.invalidate(expensesForSpaceProvider(widget.spaceId));
          ref.invalidate(myBalanceProvider(widget.spaceId));
          ref.invalidate(myDashboardProvider(widget.spaceId));
          ref.invalidate(spaceDashboardProvider(widget.spaceId));
        }
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(
            t,
            e,
            fallback: t.expensesCreateError,
            creating: true,
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final myId = ref.watch(authRepositoryProvider).userId;
    final membersAsync = ref.watch(
      spaceMembersForSpaceProvider(widget.spaceId),
    );
    return LuminaFormDialog(
      title: t.expensesCreateTitle,
      icon: Icons.receipt_long_outlined,
      formKey: _form,
      busy: _busy,
      error: _error,
      errorKey: const Key('expenses-create-error'),
      submitKey: const Key('expenses-create-submit'),
      submitLabel: t.create,
      onSubmit: membersAsync.hasError || !membersAsync.hasValue
          ? null
          : _submit,
      children: membersAsync.when(
        loading: () => const [LuminaLoading()],
        error: (e, _) => [
          LuminaInlineError(
            message: t.expensesMembersError,
            error: e,
            onRetry: () =>
                ref.invalidate(spaceMembersForSpaceProvider(widget.spaceId)),
          ),
        ],
        data: (members) {
          _ensureMembers(members, myId);
          return [
            TextFormField(
              key: const Key('expenses-title'),
              controller: _title,
              autofocus: true,
              decoration: InputDecoration(labelText: t.expensesTitle),
              validator: (v) =>
                  isExpenseTitleValid(v ?? '') ? null : t.expensesTitleInvalid,
            ),
            TextFormField(
              key: const Key('expenses-amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: t.expensesAmount),
              validator: (v) => parseEurosToCents(v ?? '') != null
                  ? null
                  : t.expensesAmountInvalid,
            ),
            LuminaDateField(
              key: const Key('expenses-spent-at'),
              label: t.expensesSpentAt,
              value: formatDay(_spentAt),
              onTap: _busy ? null : _pickDate,
            ),
            luminaDropdown<String>(
              context,
              key: const Key('expenses-paid-by'),
              label: t.expensesPaidBy,
              value: _paidBy,
              options: [
                for (final m in members) (m.userId, _memberLabel(t, m, myId)),
              ],
              onChanged: _busy ? null : (v) => setState(() => _paidBy = v),
            ),
            luminaDropdown<SplitMethod>(
              context,
              key: const Key('expenses-split'),
              label: t.expensesSplit,
              value: _split,
              options: [
                (SplitMethod.equal, t.expensesSplitEqual),
                (SplitMethod.shares, t.expensesSplitShares),
                (SplitMethod.exact, t.expensesSplitExact),
              ],
              onChanged: _busy
                  ? null
                  : (v) {
                      if (v != null) setState(() => _split = v);
                    },
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    t.expensesParticipants,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                for (final m in members)
                  _ParticipantRow(
                    label: _memberLabel(t, m, myId),
                    userId: m.userId,
                    selected: _selected.contains(m.userId),
                    split: _split,
                    weight: _ctrl(_weights, m.userId, '1'),
                    exact: _ctrl(_exacts, m.userId, ''),
                    onChanged: _busy
                        ? null
                        : (v) => setState(() {
                            if (v) {
                              _selected.add(m.userId);
                            } else {
                              _selected.remove(m.userId);
                            }
                          }),
                  ),
              ],
            ),
          ];
        },
      ),
    );
  }
}

/// Nome do membro, com «(tu)» no próprio.
String _memberLabel(AppLocalizations t, SpaceMember member, String? myId) {
  final name = memberDisplayName(member, t.dashUnknownMember);
  return member.userId == myId ? t.dashMemberYou(name) : name;
}

class _ParticipantRow extends StatelessWidget {
  const _ParticipantRow({
    required this.label,
    required this.userId,
    required this.selected,
    required this.split,
    required this.weight,
    required this.exact,
    required this.onChanged,
  });

  final String label;
  final String userId;
  final bool selected;
  final SplitMethod split;
  final TextEditingController weight;
  final TextEditingController exact;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          key: Key('expenses-member-$userId'),
          contentPadding: EdgeInsets.zero,
          value: selected,
          onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false),
          title: Text(label),
        ),
        if (selected && split == SplitMethod.shares)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 0, 8),
            child: TextField(
              key: Key('expenses-weight-$userId'),
              controller: weight,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: t.expensesWeightOf(label)),
            ),
          ),
        if (selected && split == SplitMethod.exact)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 0, 8),
            child: TextField(
              key: Key('expenses-exact-$userId'),
              controller: exact,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: t.expensesShareAmountOf(label),
              ),
            ),
          ),
      ],
    );
  }
}

class _SettlementsSection extends ConsumerWidget {
  const _SettlementsSection({
    required this.spaceId,
    required this.value,
    required this.names,
    required this.isAdmin,
    required this.deleting,
    required this.onDeleteSettlement,
  });
  final String spaceId;
  final AsyncValue<List<Settlement>> value;
  final Map<String, String> names;
  final bool isAdmin;
  final Set<String> deleting;
  final void Function(Settlement settlement, String label) onDeleteSettlement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final list = (LongList.settlements, spaceId);
    final limit = ref.watch(listLimitProvider(list));
    void retry() => ref.invalidate(settlementsForSpaceProvider(spaceId));
    return value.when(
      skipLoadingOnReload: true,
      skipError: true,
      loading: () => const SliverToBoxAdapter(
        child: LuminaLoading(padding: LuminaSpacing.md),
      ),
      error: (e, _) => SliverToBoxAdapter(
        child: LuminaInlineError(
          key: const Key('expenses-settlements-error'),
          message: t.expensesSettleLoadError,
          error: e,
          onRetry: retry,
        ),
      ),
      data: (rows) {
        final (shown: items, :hasMore) = cutToLimit(rows, limit);
        if (items.isEmpty && !value.hasError) {
          return const SliverToBoxAdapter();
        }
        String label(Settlement s) => t.expensesSettleLabel(
          names[s.fromUser] ?? t.dashUnknownMember,
          formatEuros(s.amountCents),
          names[s.toUser] ?? t.dashUnknownMember,
        );
        return SliverList.list(
          children: [
            LuminaSectionHeader(
              key: const Key('expenses-settlements'),
              title: t.expensesSettlements,
            ),
            if (value.hasError)
              LuminaInlineError(
                key: const Key('expenses-settlements-error'),
                message: t.errorShowingPrevious,
                error: value.error,
                onRetry: retry,
              ),
            ...luminaCardRows(context, items.length, (index) {
              final s = items[index];
              return _SettlementTile(
                settlement: s,
                label: label(s),
                busy: deleting.contains(s.id),
                onDelete: canDeleteSettlement(settlement: s, isAdmin: isAdmin)
                    ? () => onDeleteSettlement(s, label(s))
                    : null,
              );
            }),
            LuminaListTail(
              list: list,
              value: value,
              hasMore: hasMore,
              shown: items.length,
              onRetry: retry,
            ),
          ],
        );
      },
    );
  }
}

class _SettlementTile extends StatelessWidget {
  const _SettlementTile({
    required this.settlement,
    required this.label,
    required this.busy,
    this.onDelete,
  });
  final Settlement settlement;
  final String label;
  final bool busy;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaItemCard(
      key: Key('expenses-settlement-${settlement.id}'),
      leading: const LuminaIconTile(
        Icons.handshake_outlined,
        tone: LuminaBadgeTone.warning,
      ),
      title: label,
      menu: onDelete == null
          ? null
          : LuminaItemMenu(
              key: Key('settlements-menu-${settlement.id}'),
              itemName: label,
              enabled: !busy,
              actions: [
                LuminaMenuAction(
                  key: Key('settlements-delete-${settlement.id}'),
                  icon: Icons.delete_outline,
                  label: t.settlementsDelete,
                  destructive: true,
                  onSelected: onDelete!,
                ),
              ],
            ),
      children: [Text(formatDay(settlement.settledAt))],
    );
  }
}

class _CreateSettlementDialog extends ConsumerStatefulWidget {
  const _CreateSettlementDialog({required this.spaceId});
  final String spaceId;

  @override
  ConsumerState<_CreateSettlementDialog> createState() =>
      _CreateSettlementDialogState();
}

class _CreateSettlementDialogState
    extends ConsumerState<_CreateSettlementDialog> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  String? _from;
  String? _to;
  bool _busy = false;
  String? _error;
  bool _inited = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _ensureDefaults(
    List<_SettlePerson> people,
    String? myId,
    int? balance,
    bool isAdmin,
    List<UserAmount> balances,
  ) {
    if (_inited || people.length < 2) return;
    _inited = true;
    final me = (myId != null && people.any((p) => p.userId == myId))
        ? myId
        : people.first.userId;
    if (people.length != 2) {
      _from = null;
      _to = isAdmin ? null : me;
      return;
    }
    final other = people
        .firstWhere((p) => p.userId != me, orElse: () => people.last)
        .userId;
    // K1: só sugere a outra pessoa se a conta dela for o reverso da minha. Se
    // não for, falta alguém na lista (um ex-membro com contas por acertar, por
    // exemplo) e o dinheiro pode ser com essa pessoa.
    final otherBalance = balances
        .where((b) => b.userId == other)
        .fold<int>(0, (sum, b) => sum + b.value);
    if ((balance ?? 0) + otherBalance != 0) {
      _to = isAdmin ? null : me;
      return;
    }
    if (!isAdmin) {
      _from = other;
      _to = me;
      if (balance != null && balance > 0) {
        _amount.text = _eurosFromCents(balance);
      }
      return;
    }
    if (balance != null && balance > 0) {
      _from = other;
      _to = me;
      _amount.text = _eurosFromCents(balance);
    } else if (balance != null && balance < 0) {
      _from = me;
      _to = other;
      _amount.text = _eurosFromCents(-balance);
    } else {
      _from = me;
      _to = other;
    }
  }

  String _eurosFromCents(int cents) {
    final euros = cents ~/ 100;
    final rem = cents % 100;
    if (rem == 0) return '$euros,00';
    return '$euros,${rem.toString().padLeft(2, '0')}';
  }

  Future<void> _submit(
    List<_SettlePerson> people,
    String? myId, {
    required String? to,
  }) async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    setState(() => _error = null);
    // J1: basta haver outra pessoa, mesmo que já tenha saído do espaço.
    final hasOther = people.any((p) => p.userId != myId);
    if (!hasOther) {
      setState(() => _error = t.expensesSettleNeedOther);
      return;
    }
    if (!validateForm(_form)) return;
    if (_from == null || to == null || !isSettlementPairValid(_from!, to)) {
      setState(() => _error = t.expensesSettleSamePerson);
      return;
    }
    final amount = parseEurosToCents(_amount.text);
    if (amount == null) {
      setState(() => _error = t.expensesAmountInvalid);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(expenseStoreProvider)
          .createSettlement(
            spaceId: widget.spaceId,
            fromUser: _from!,
            toUser: to,
            amountCents: amount,
          );
      if (mounted) closeDialog(context, true);
    } catch (e) {
      if (mounted) {
        // Se afinal ficou guardado, já aparece quando se fechar o aviso.
        if (mayHaveBeenSaved(e)) {
          ref.invalidate(settlementsForSpaceProvider(widget.spaceId));
          ref.invalidate(settlementPeopleForSpaceProvider(widget.spaceId));
          ref.invalidate(myBalanceProvider(widget.spaceId));
          ref.invalidate(myDashboardProvider(widget.spaceId));
          ref.invalidate(spaceDashboardProvider(widget.spaceId));
        }
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(
            t,
            e,
            fallback: t.expensesSettleError,
            creating: true,
          );
        });
      }
    }
  }

  List<(String, String)> _options(
    AppLocalizations t,
    List<_SettlePerson> people,
    String? myId,
  ) => [
    for (final p in people)
      (p.userId, p.userId == myId ? t.dashMemberYou(p.name) : p.name),
  ];

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final myId = ref.watch(authRepositoryProvider).userId;
    final spaceId = widget.spaceId;
    final membersAsync = ref.watch(spaceMembersForSpaceProvider(spaceId));
    final dashboardAsync = ref.watch(spaceDashboardProvider(spaceId));
    final expensesAsync = ref.watch(expensesForSpaceProvider(spaceId));
    final settlementsAsync = ref.watch(settlementsForSpaceProvider(spaceId));
    final balanceAsync = ref.watch(myBalanceProvider(spaceId));

    // Espera pelo painel do espaço (nomes e saldos dos ex-membros). Se falhar,
    // segue com settlement_people e com as despesas e os acertos visíveis.
    final dashboardReady = dashboardAsync.hasValue || dashboardAsync.hasError;
    final dashboard = dashboardAsync.value;
    final balancesHidden =
        dashboardReady && (dashboard == null || dashboard.balances == null);
    final rpcPeopleAsync = balancesHidden
        ? ref.watch(settlementPeopleForSpaceProvider(spaceId))
        : const AsyncValue<List<SettlementPerson>>.data(<SettlementPerson>[]);
    final listsReady =
        !balancesHidden ||
        ((rpcPeopleAsync.hasValue || rpcPeopleAsync.hasError) &&
            (expensesAsync.hasValue || expensesAsync.hasError) &&
            (settlementsAsync.hasValue || settlementsAsync.hasError));
    final ready = membersAsync.hasValue && dashboardReady && listsReady;
    // W10: não pré-preencher com saldo antigo enquanto os dados recarregam.
    final balanceStale =
        balanceAsync.isLoading ||
        balanceAsync.isRefreshing ||
        balanceAsync.hasError ||
        dashboardAsync.isLoading ||
        dashboardAsync.isRefreshing ||
        expensesAsync.isLoading ||
        expensesAsync.isRefreshing ||
        settlementsAsync.isLoading ||
        settlementsAsync.isRefreshing;
    final balance = balanceStale ? null : balanceAsync.value;
    final people = ready
        ? _settlementPeople(
            members: membersAsync.value ?? const <SpaceMember>[],
            dashboard: dashboard,
            rpcPeople: rpcPeopleAsync.value ?? const <SettlementPerson>[],
            expenses: expensesAsync.value ?? const <Expense>[],
            settlements: settlementsAsync.value ?? const <Settlement>[],
            unknown: t.dashUnknownMember,
            removedMember: t.expensesRemovedMember,
          )
        : const <_SettlePerson>[];

    final isAdmin = (membersAsync.value ?? const <SpaceMember>[]).any(
      (m) => m.userId == myId && m.role == SpaceRole.admin,
    );
    // K1: sem saldos visíveis, não pré-preencher nada.
    // W10: enquanto recarrega, não pré-preencher saldo antigo.
    if (ready &&
        !balancesHidden &&
        !balanceStale &&
        _from == null &&
        _to == null &&
        _amount.text.isEmpty) {
      _ensureDefaults(
        people,
        myId,
        balance,
        isAdmin,
        dashboard?.balances ?? const <UserAmount>[],
      );
    }
    final fromPeople = isAdmin
        ? people
        : people.where((p) => p.userId != myId).toList();
    final toPeople = isAdmin
        ? people
        : people.where((p) => p.userId == myId).toList();
    final toIsMe = !isAdmin && !balancesHidden;
    // O que se vê no campo é o que se envia, mesmo sem nada pré-preenchido.
    final to = toIsMe ? myId : _to;

    return LuminaFormDialog(
      title: t.expensesSettleTitle,
      icon: Icons.handshake_outlined,
      formKey: _form,
      busy: _busy,
      error: _error,
      errorKey: const Key('expenses-settle-error'),
      submitKey: const Key('expenses-settle-submit'),
      submitLabel: t.expensesSettle,
      onSubmit: ready ? () => _submit(people, myId, to: to) : null,
      children: [
        if (membersAsync.hasError)
          LuminaInlineError(
            message: t.expensesMembersError,
            error: membersAsync.error,
            onRetry: () =>
                ref.invalidate(spaceMembersForSpaceProvider(spaceId)),
          )
        else if (!ready)
          const LuminaLoading()
        else ...[
          // K1: sem saldos e sem a lista de quem saiu, pode faltar a pessoa
          // certa nos campos de baixo.
          if (balancesHidden && rpcPeopleAsync.hasError)
            LuminaInlineError(
              key: const Key('expenses-settle-people-error'),
              message: t.expensesSettlePeopleError,
              error: rpcPeopleAsync.error,
              onRetry: () =>
                  ref.invalidate(settlementPeopleForSpaceProvider(spaceId)),
            ),
          luminaDropdown<String>(
            context,
            key: const Key('expenses-settle-from'),
            label: t.expensesSettleFrom,
            value: _from,
            options: _options(t, fromPeople, myId),
            onChanged: _busy ? null : (v) => setState(() => _from = v),
          ),
          luminaDropdown<String>(
            context,
            key: const Key('expenses-settle-to'),
            label: t.expensesSettleTo,
            value: to,
            options: _options(t, toPeople, myId),
            onChanged: toIsMe || _busy ? null : (v) => setState(() => _to = v),
          ),
          TextFormField(
            key: const Key('expenses-settle-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: t.expensesAmount),
            validator: (v) => parseEurosToCents(v ?? '') != null
                ? null
                : t.expensesAmountInvalid,
          ),
        ],
      ],
    );
  }
}
