import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../data/repositories/expenses_repository.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/space_members_repository.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/space_member.dart';

/// Despesas do espaço atual: saldo, lista e criação com rateio.
class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    String spaceId,
  ) async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _CreateExpenseDialog(spaceId: spaceId),
    );
    if (created == true) {
      ref.invalidate(expensesForSpaceProvider(spaceId));
      ref.invalidate(myBalanceProvider(spaceId));
      ref.invalidate(myDashboardProvider(spaceId));
      ref.invalidate(spaceDashboardProvider(spaceId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    void toSpaces() => GoRouter.maybeOf(context)?.go(AppRoutes.spaces);
    if (spaceId == null) {
      return Scaffold(
        appBar: AppBar(title: Text(t.navExpenses)),
        body: _Message(
          text: t.dashNoSpace,
          action: t.dashChooseSpace,
          onAction: toSpaces,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(t.navExpenses)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('expenses-create'),
        onPressed: () => _create(context, ref, spaceId),
        icon: const Icon(Icons.add),
        label: Text(t.expensesCreate),
      ),
      body: _ExpensesBody(spaceId: spaceId),
    );
  }
}

class _ExpensesBody extends ConsumerWidget {
  const _ExpensesBody({required this.spaceId});
  final String spaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final list = ref.watch(expensesForSpaceProvider(spaceId));
    final members = ref.watch(spaceMembersForSpaceProvider(spaceId));
    final names = {
      for (final m in members.value ?? const <SpaceMember>[])
        m.userId: memberDisplayName(m, t.dashUnknownMember),
    };

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(expensesForSpaceProvider(spaceId));
        ref.invalidate(myBalanceProvider(spaceId));
        ref.invalidate(spaceMembersForSpaceProvider(spaceId));
        await Future.wait([
          ref.read(expensesForSpaceProvider(spaceId).future),
          ref.read(myBalanceProvider(spaceId).future),
          ref.read(spaceMembersForSpaceProvider(spaceId).future),
        ]);
      },
      child: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 80),
            _Message(
              text: t.expensesLoadError,
              action: t.retry,
              onAction: () => ref.invalidate(expensesForSpaceProvider(spaceId)),
            ),
          ],
        ),
        data: (items) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              _BalanceBanner(spaceId: spaceId),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: Text(
                    t.expensesEmpty,
                    key: const Key('expenses-empty'),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                for (final e in items)
                  _ExpenseTile(
                    expense: e,
                    paidByName: names[e.paidBy] ?? t.dashUnknownMember,
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _BalanceBanner extends ConsumerWidget {
  const _BalanceBanner({required this.spaceId});
  final String spaceId;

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
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            text,
            key: const Key('expenses-balance'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        );
      },
    );
  }
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({required this.expense, required this.paidByName});
  final Expense expense;
  final String paidByName;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final split = switch (expense.split) {
      SplitMethod.equal => t.expensesSplitEqual,
      SplitMethod.shares => t.expensesSplitShares,
      SplitMethod.exact => t.expensesSplitExact,
    };
    return ListTile(
      key: Key('expenses-item-${expense.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(expense.title),
      subtitle: Text(
        '${t.expensesPaidByLabel(paidByName)} · $split · ${formatDay(expense.spentAt)}',
      ),
      trailing: Text(formatEuros(expense.amountCents)),
    );
  }
}

class _CreateExpenseDialog extends ConsumerStatefulWidget {
  const _CreateExpenseDialog({required this.spaceId});
  final String spaceId;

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
  DateTime _spentAt = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  String? _paidBy;
  SplitMethod _split = SplitMethod.equal;
  bool _busy = false;
  String? _error;
  bool _initedMembers = false;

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
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _spentAt = picked);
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
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = t.expensesCreateError;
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
    return AlertDialog(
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
                      decoration: InputDecoration(labelText: t.expensesAmount),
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
                      decoration: InputDecoration(labelText: t.expensesPaidBy),
                      items: [
                        for (final m in members)
                          DropdownMenuItem(
                            value: m.userId,
                            child: Text(
                              m.userId == myId
                                  ? t.dashMemberYou(
                                      memberDisplayName(m, t.dashUnknownMember),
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
