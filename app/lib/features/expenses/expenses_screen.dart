import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_shell.dart';
import '../../data/repositories/expenses_repository.dart';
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
    final created = await showDialog<bool>(
      context: context,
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
    final created = await showDialog<bool>(
      context: context,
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

class _ExpensesBody extends ConsumerWidget {
  const _ExpensesBody({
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
    final list = ref.watch(expensesForSpaceProvider(spaceId));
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

    Future<void> confirmDeleteExpense(Expense expense) async {
      final container = ProviderScope.containerOf(context, listen: false);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(t.expensesDeleteConfirmTitle),
          content: Text(t.expensesDeleteConfirmBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(t.cancel),
            ),
            FilledButton(
              key: const Key('expenses-delete-confirm'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(t.expensesDeleteConfirm),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      try {
        await container.read(expenseStoreProvider).deleteExpense(expense.id);
        container.invalidate(expensesForSpaceProvider(spaceId));
        container.invalidate(myBalanceProvider(spaceId));
        container.invalidate(myDashboardProvider(spaceId));
        container.invalidate(spaceDashboardProvider(spaceId));
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                friendlyErrorMessage(t, e, fallback: t.expensesDeleteError),
              ),
            ),
          );
        }
      }
    }

    Future<void> confirmDeleteSettlement(Settlement settlement) async {
      final container = ProviderScope.containerOf(context, listen: false);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(t.settlementsDeleteConfirmTitle),
          content: Text(t.settlementsDeleteConfirmBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(t.cancel),
            ),
            FilledButton(
              key: const Key('settlements-delete-confirm'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(t.settlementsDeleteConfirm),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      try {
        await container
            .read(expenseStoreProvider)
            .deleteSettlement(settlement.id);
        container.invalidate(settlementsForSpaceProvider(spaceId));
        container.invalidate(myBalanceProvider(spaceId));
        container.invalidate(myDashboardProvider(spaceId));
        container.invalidate(spaceDashboardProvider(spaceId));
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                friendlyErrorMessage(t, e, fallback: t.settlementsDeleteError),
              ),
            ),
          );
        }
      }
    }

    return RefreshIndicator(
      onRefresh: () async {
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
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  friendlyErrorMessage(t, e, fallback: t.expensesLoadError),
                ),
              ),
            );
          }
        }
      },
      child: list.when(
        loading: () => const LuminaSkeletonList(),
        error: (_, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 80),
            _Message(
              text: t.expensesLoadError,
              action: t.retry,
              onAction: () {
                ref.invalidate(expensesForSpaceProvider(spaceId));
                ref.invalidate(settlementsForSpaceProvider(spaceId));
                ref.invalidate(myBalanceProvider(spaceId));
              },
            ),
          ],
        ),
        data: (items) {
          return CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: _BalanceBanner(
                    spaceId: spaceId,
                    onCreate: onCreate,
                    onSettle: onSettle,
                  ),
                ),
              ),
              if (items.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: LuminaEmptyState(
                      icon: Icons.payments_outlined,
                      title: t.expensesEmpty,
                      actionKey: const Key('expenses-empty-create'),
                      actionIcon: Icons.add,
                      actionLabel: t.expensesCreate,
                      onAction: onCreate,
                      key: const Key('expenses-empty'),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final e = items[index];
                      return _ExpenseTile(
                        expense: e,
                        paidByName: names[e.paidBy] ?? t.dashUnknownMember,
                        onDelete:
                            canDeleteExpense(
                              expense: e,
                              userId: myId,
                              isAdmin: isAdmin,
                            )
                            ? () => confirmDeleteExpense(e)
                            : null,
                      );
                    },
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 112),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SettlementsSection(
                        spaceId: spaceId,
                        value: settlements,
                        names: names,
                        isAdmin: isAdmin,
                        onDeleteSettlement: confirmDeleteSettlement,
                      ),
                      const SizedBox(height: 8),
                      LuminaLumaBanner(message: t.expensesSettleLumaTip),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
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
    return value.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => ListTile(
        key: const Key('expenses-balance-error'),
        title: Text(t.expensesLoadError),
        trailing: TextButton(
          onPressed: () => ref.invalidate(myBalanceProvider(spaceId)),
          child: Text(t.retry),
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
              Text(
                text,
                key: const Key('expenses-balance'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Wrap(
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
              ),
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
    this.onDelete,
  });
  final Expense expense;
  final String paidByName;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final split = switch (expense.split) {
      SplitMethod.equal => t.expensesSplitEqual,
      SplitMethod.shares => t.expensesSplitShares,
      SplitMethod.exact => t.expensesSplitExact,
    };
    return LuminaCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        key: Key('expenses-item-${expense.id}'),
        isThreeLine: true,
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isDark
                ? LuminaTokens.escuroMentaSuave
                : LuminaTokens.mentaSuave,
            borderRadius: BorderRadius.circular(LuminaRadius.sm),
          ),
          child: Icon(
            Icons.receipt_long_outlined,
            color: isDark ? LuminaTokens.turquesa : LuminaTokens.verdeProfundo,
          ),
        ),
        title: Text(expense.title, style: theme.textTheme.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              '${t.expensesPaidByLabel(paidByName)} · $split · ${formatDay(expense.spentAt)}',
            ),
            const SizedBox(height: 8),
            // Montante em linha propria e com simbolo de euro unico (ex.: 45,00 €)
            LuminaStatusBadge(
              key: Key('expenses-amount-${expense.id}'),
              label: formatEuros(expense.amountCents),
              icon: Icons.payments_outlined,
              tone: LuminaBadgeTone.info,
            ),
          ],
        ),
        trailing: onDelete != null
            ? IconButton(
                key: Key('expenses-delete-${expense.id}'),
                tooltip: t.expensesDelete,
                icon: const Icon(Icons.delete_outline),
                onPressed: onDelete,
              )
            : null,
      ),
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
  final created = await showDialog<bool>(
    context: context,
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
    final picked = await showDatePicker(
      context: context,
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
    final t = AppLocalizations.of(context);
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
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
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(t, e, fallback: t.expensesCreateError);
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
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(t.expensesCreateTitle),
        content: SizedBox(
          width: 420,
          child: membersAsync.when(
            loading: () => const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => _Message(
              text: t.expensesMembersError,
              action: t.retry,
              onAction: () =>
                  ref.invalidate(spaceMembersForSpaceProvider(widget.spaceId)),
            ),
            data: (members) {
              _ensureMembers(members, myId);
              return Form(
                key: _form,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        key: const Key('expenses-title'),
                        controller: _title,
                        autofocus: true,
                        decoration: InputDecoration(labelText: t.expensesTitle),
                        validator: (v) => isExpenseTitleValid(v ?? '')
                            ? null
                            : t.expensesTitleInvalid,
                      ),
                      TextFormField(
                        key: const Key('expenses-amount'),
                        controller: _amount,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: t.expensesAmount,
                        ),
                        validator: (v) => parseEurosToCents(v ?? '') != null
                            ? null
                            : t.expensesAmountInvalid,
                      ),
                      ListTile(
                        key: const Key('expenses-spent-at'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(t.expensesSpentAt),
                        subtitle: Text(formatDay(_spentAt)),
                        onTap: _busy ? null : _pickDate,
                      ),
                      DropdownButtonFormField<String>(
                        key: const Key('expenses-paid-by'),
                        // ignore: deprecated_member_use
                        value: _paidBy,
                        decoration: InputDecoration(
                          labelText: t.expensesPaidBy,
                        ),
                        items: [
                          for (final m in members)
                            DropdownMenuItem(
                              value: m.userId,
                              child: Text(
                                m.userId == myId
                                    ? t.dashMemberYou(
                                        memberDisplayName(
                                          m,
                                          t.dashUnknownMember,
                                        ),
                                      )
                                    : memberDisplayName(m, t.dashUnknownMember),
                              ),
                            ),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _paidBy = v),
                      ),
                      DropdownButtonFormField<SplitMethod>(
                        key: const Key('expenses-split'),
                        initialValue: _split,
                        decoration: InputDecoration(labelText: t.expensesSplit),
                        items: [
                          DropdownMenuItem(
                            value: SplitMethod.equal,
                            child: Text(t.expensesSplitEqual),
                          ),
                          DropdownMenuItem(
                            value: SplitMethod.shares,
                            child: Text(t.expensesSplitShares),
                          ),
                          DropdownMenuItem(
                            value: SplitMethod.exact,
                            child: Text(t.expensesSplitExact),
                          ),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) {
                                if (v != null) setState(() => _split = v);
                              },
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t.expensesParticipants,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      for (final m in members)
                        _ParticipantRow(
                          member: m,
                          myId: myId,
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
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            _error!,
                            key: const Key('expenses-create-error'),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('expenses-create-submit'),
            onPressed: _busy || membersAsync.hasError || !membersAsync.hasValue
                ? null
                : _submit,
            child: Text(t.create),
          ),
        ],
      ),
    );
  }
}

class _ParticipantRow extends StatelessWidget {
  const _ParticipantRow({
    required this.member,
    required this.myId,
    required this.selected,
    required this.split,
    required this.weight,
    required this.exact,
    required this.onChanged,
  });

  final SpaceMember member;
  final String? myId;
  final bool selected;
  final SplitMethod split;
  final TextEditingController weight;
  final TextEditingController exact;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final name = memberDisplayName(member, t.dashUnknownMember);
    final label = member.userId == myId ? t.dashMemberYou(name) : name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          key: Key('expenses-member-${member.userId}'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: selected,
          onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false),
          title: Text(label),
        ),
        if (selected && split == SplitMethod.shares)
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 8),
            child: TextField(
              key: Key('expenses-weight-${member.userId}'),
              controller: weight,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: t.expensesWeight),
            ),
          ),
        if (selected && split == SplitMethod.exact)
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 8),
            child: TextField(
              key: Key('expenses-exact-${member.userId}'),
              controller: exact,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: t.expensesShareAmount),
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
    required this.onDeleteSettlement,
  });
  final String spaceId;
  final AsyncValue<List<Settlement>> value;
  final Map<String, String> names;
  final bool isAdmin;
  final ValueChanged<Settlement> onDeleteSettlement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return value.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => ListTile(
        key: const Key('expenses-settlements-error'),
        contentPadding: EdgeInsets.zero,
        title: Text(t.expensesSettleLoadError),
        trailing: TextButton(
          onPressed: () => ref.invalidate(settlementsForSpaceProvider(spaceId)),
          child: Text(t.retry),
        ),
      ),
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: Text(
                t.expensesSettlements,
                key: const Key('expenses-settlements'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            for (final s in items)
              _SettlementTile(
                settlement: s,
                fromName: names[s.fromUser] ?? t.dashUnknownMember,
                toName: names[s.toUser] ?? t.dashUnknownMember,
                onDelete: canDeleteSettlement(settlement: s, isAdmin: isAdmin)
                    ? () => onDeleteSettlement(s)
                    : null,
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
    required this.fromName,
    required this.toName,
    this.onDelete,
  });
  final Settlement settlement;
  final String fromName;
  final String toName;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return ListTile(
      key: Key('expenses-settlement-${settlement.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(
        t.expensesSettleLabel(
          fromName,
          formatEuros(settlement.amountCents),
          toName,
        ),
      ),
      subtitle: Text(formatDay(settlement.settledAt)),
      trailing: onDelete == null
          ? null
          : IconButton(
              key: Key('settlements-delete-${settlement.id}'),
              tooltip: t.settlementsDelete,
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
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

  Future<void> _submit(List<_SettlePerson> people, String? myId) async {
    final t = AppLocalizations.of(context);
    setState(() => _error = null);
    // J1: basta haver outra pessoa, mesmo que já tenha saído do espaço.
    final hasOther = people.any((p) => p.userId != myId);
    if (!hasOther) {
      setState(() => _error = t.expensesSettleNeedOther);
      return;
    }
    if (!_form.currentState!.validate()) return;
    if (_from == null || _to == null || !isSettlementPairValid(_from!, _to!)) {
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
            toUser: _to!,
            amountCents: amount,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(t, e, fallback: t.expensesSettleError);
        });
      }
    }
  }

  List<DropdownMenuItem<String>> _items(
    AppLocalizations t,
    List<_SettlePerson> people,
    String? myId,
  ) => [
    for (final p in people)
      DropdownMenuItem(
        value: p.userId,
        child: Text(p.userId == myId ? t.dashMemberYou(p.name) : p.name),
      ),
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

    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(t.expensesSettleTitle),
        content: SizedBox(
          width: 420,
          child: membersAsync.hasError
              ? _Message(
                  text: t.expensesMembersError,
                  action: t.retry,
                  onAction: () =>
                      ref.invalidate(spaceMembersForSpaceProvider(spaceId)),
                )
              : !ready
              ? const SizedBox(
                  height: 80,
                  child: Center(child: CircularProgressIndicator()),
                )
              : Builder(
                  builder: (context) {
                    final members = membersAsync.value ?? const <SpaceMember>[];
                    final isAdmin =
                        myId != null &&
                        members.any(
                          (m) => m.userId == myId && m.role == SpaceRole.admin,
                        );
                    // K1: sem saldos visíveis, não pré-preencher nada.
                    // W10: enquanto recarrega, não pré-preencher saldo antigo.
                    if (!balancesHidden &&
                        !balanceStale &&
                        _from == null &&
                        _to == null &&
                        _amount.text.isEmpty) {
                      _ensureDefaults(people, myId, balance, isAdmin);
                    }
                    final fromPeople = isAdmin
                        ? people
                        : people.where((p) => p.userId != myId).toList();
                    final toPeople = isAdmin
                        ? people
                        : people.where((p) => p.userId == myId).toList();
                    return Form(
                      key: _form,
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DropdownButtonFormField<String>(
                              key: const Key('expenses-settle-from'),
                              // ignore: deprecated_member_use
                              value: _from,
                              decoration: InputDecoration(
                                labelText: t.expensesSettleFrom,
                              ),
                              items: _items(t, fromPeople, myId),
                              onChanged: _busy
                                  ? null
                                  : (v) => setState(() => _from = v),
                            ),
                            DropdownButtonFormField<String>(
                              key: const Key('expenses-settle-to'),
                              // ignore: deprecated_member_use
                              value: (!isAdmin && !balancesHidden) ? myId : _to,
                              decoration: InputDecoration(
                                labelText: t.expensesSettleTo,
                              ),
                              items: _items(t, toPeople, myId),
                              onChanged:
                                  ((!isAdmin && !balancesHidden) || _busy)
                                  ? null
                                  : (v) => setState(() => _to = v),
                            ),
                            TextFormField(
                              key: const Key('expenses-settle-amount'),
                              controller: _amount,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: t.expensesAmount,
                              ),
                              validator: (v) =>
                                  parseEurosToCents(v ?? '') != null
                                  ? null
                                  : t.expensesAmountInvalid,
                            ),
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  _error!,
                                  key: const Key('expenses-settle-error'),
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('expenses-settle-submit'),
            onPressed: _busy || !ready ? null : () => _submit(people, myId),
            child: Text(t.expensesSettle),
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
