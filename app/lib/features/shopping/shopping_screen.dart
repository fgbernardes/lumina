import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_shell.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../domain/models/enums.dart';
import '../../core/errors/friendly_error.dart';
import '../../domain/models/shopping_item.dart';
import '../expenses/expenses_screen.dart';
import '../../domain/models/space_member.dart';

/// Filtro rápido aberto a partir do painel pessoal (R-28).
enum ShoppingFilter { needed }

ShoppingFilter? shoppingFilterFromQuery(String? raw) =>
    raw == 'needed' ? ShoppingFilter.needed : null;

/// Lista de compras do espaço atual: criar com nome e marcar como comprado.
class ShoppingScreen extends ConsumerWidget {
  const ShoppingScreen({
    super.key,
    this.initialFilter,
    this.initialMine = false,
  });

  final ShoppingFilter? initialFilter;

  /// Só os itens que o utilizador atual pôs na lista (atalho do painel pessoal).
  final bool initialMine;

  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    String spaceId,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateItemDialog(spaceId: spaceId),
    );
    if (created == true) {
      container.invalidate(shoppingForSpaceProvider(spaceId));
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
        title: t.navShopping,
        currentRoute: AppRoutes.shopping,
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
      title: t.navShopping,
      currentRoute: AppRoutes.shopping,
      actions: [
        LuminaRefreshButton(
          key: const Key('shopping-refresh'),
          tooltip: t.actionRefresh,
          onPressed: () {
            ref.invalidate(shoppingForSpaceProvider(spaceId));
            ref.invalidate(myDashboardProvider(spaceId));
            ref.invalidate(spaceDashboardProvider(spaceId));
          },
        ),
      ],
      body: _ShoppingList(
        spaceId: spaceId,
        initialFilter: initialFilter,
        initialMine: initialMine,
        onCreate: () => _create(context, ref, spaceId),
      ),
    );
  }
}

class _ShoppingList extends ConsumerStatefulWidget {
  const _ShoppingList({
    required this.spaceId,
    required this.onCreate,
    this.initialFilter,
    this.initialMine = false,
  });
  final String spaceId;
  final VoidCallback onCreate;
  final ShoppingFilter? initialFilter;
  final bool initialMine;

  @override
  ConsumerState<_ShoppingList> createState() => _ShoppingListState();
}

class _ShoppingListState extends ConsumerState<_ShoppingList> {
  final _busy = <String>{};
  ShoppingFilter? _filter;
  bool _mine = false;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    _mine = widget.initialMine;
  }

  @override
  void didUpdateWidget(covariant _ShoppingList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter ||
        oldWidget.initialMine != widget.initialMine) {
      _filter = widget.initialFilter;
      _mine = widget.initialMine;
    }
  }

  void _clearFilter() => setState(() {
    _filter = null;
    _mine = false;
  });

  Future<void> _runItemAction(
    ShoppingItem item,
    Future<void> Function() action,
    String fallbackError,
  ) async {
    if (!_busy.add(item.id)) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {});
    final t = AppLocalizations.of(context);
    try {
      await action();
      container.invalidate(shoppingForSpaceProvider(widget.spaceId));
      container.invalidate(myDashboardProvider(widget.spaceId));
      container.invalidate(spaceDashboardProvider(widget.spaceId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyErrorMessage(t, e, fallback: fallbackError)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(item.id));
    }
  }

  Future<void> _buy(ShoppingItem item) => _runItemAction(
    item,
    () => ref.read(shoppingRepositoryProvider).markBought(item.id),
    AppLocalizations.of(context).shoppingBuyError,
  );

  Future<void> _editQuantity(ShoppingItem item) async {
    final t = AppLocalizations.of(context);
    final nextQty = await showDialog<num>(
      context: context,
      builder: (_) => _EditQuantityDialog(initialQuantity: item.quantity),
    );
    if (nextQty == null || !mounted) return;
    await _runItemAction(
      item,
      () => ref
          .read(shoppingRepositoryProvider)
          .updateQuantity(item.id, quantity: nextQty),
      t.shoppingQuantityError,
    );
  }

  Future<void> _cancelItem(ShoppingItem item) => _runItemAction(
    item,
    () => ref.read(shoppingRepositoryProvider).cancelItem(item.id),
    AppLocalizations.of(context).shoppingCancelError,
  );

  Future<void> _deleteItem(ShoppingItem item) async {
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.shoppingDeleteConfirmTitle),
        content: Text(t.shoppingDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('shopping-delete-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.shoppingDeleteConfirm),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _runItemAction(
      item,
      () => ref.read(shoppingRepositoryProvider).deleteItem(item.id),
      t.shoppingDeleteError,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = shoppingForSpaceProvider(widget.spaceId);
    final value = ref.watch(p);
    return value.when(
      loading: () => const LuminaSkeletonList(),
      error: (_, _) => _Message(
        text: t.shoppingLoadError,
        action: t.retry,
        onAction: () => ref.invalidate(p),
      ),
      data: (items) {
        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(LuminaSpacing.lg),
            child: LuminaEmptyState(
              showMascot: true,
              title: t.shoppingEmpty,
              actionKey: const Key('shopping-create'),
              actionIcon: Icons.add,
              actionLabel: t.shoppingCreate,
              onAction: widget.onCreate,
              secondaryActionLabel: t.actionRefresh,
              onSecondaryAction: () => ref.invalidate(p),
              key: const Key('shopping-empty'),
            ),
          );
        }
        final activeFilter = _filter;
        final mine = _mine;
        final myId = ref.watch(authRepositoryProvider).userId;
        final filterActive = activeFilter != null || mine;
        final needed = [
          for (final item in items)
            if (item.status == ShoppingStatus.needed &&
                (!mine || (myId != null && item.addedBy == myId)))
              item,
        ];
        final bought = filterActive
            ? const <ShoppingItem>[]
            : [
                for (final item in items)
                  if (item.status == ShoppingStatus.bought) item,
              ];
        final cancelled = filterActive
            ? const <ShoppingItem>[]
            : [
                for (final item in items)
                  if (item.status == ShoppingStatus.cancelled) item,
              ];
        return RefreshIndicator(
          onRefresh: () => ref
              .refresh(p.future)
              .then<void>(
                (_) {},
                onError: (Object _, StackTrace _) {
                  // o erro aparece no próprio ecrã
                },
              ),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              if (filterActive)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      InputChip(
                        key: const Key('shopping-active-filter'),
                        label: Text(
                          mine ? t.shoppingFilterMine : t.shoppingFilterNeeded,
                        ),
                        deleteButtonTooltipMessage: t.filterClear,
                        onDeleted: _clearFilter,
                      ),
                      TextButton(
                        key: const Key('shopping-clear-filter'),
                        onPressed: _clearFilter,
                        child: Text(t.filterClear),
                      ),
                    ],
                  ),
                ),
              if (filterActive && needed.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    t.shoppingFilterEmpty,
                    key: const Key('shopping-filter-empty'),
                    textAlign: TextAlign.center,
                  ),
                ),
              LuminaCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LuminaProgressBar(
                      completed: bought.length,
                      total: needed.length + bought.length,
                      label: t.shoppingProgress(
                        bought.length,
                        needed.length + bought.length,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const Key('shopping-create'),
                        onPressed: widget.onCreate,
                        icon: const Icon(Icons.add),
                        label: Text(t.shoppingCreate),
                      ),
                    ),
                  ],
                ),
              ),
              LuminaLumaBanner(
                message: t.shoppingLumaTip,
                onTap: () =>
                    GoRouter.maybeOf(context)?.push(AppRoutes.expenses),
              ),
              LuminaSectionHeader(
                title: t.shoppingSectionNeeded,
                key: const Key('shopping-section-needed'),
                showAccent: true,
              ),
              for (final item in needed) _tile(item, kind: _TileKind.needed),
              LuminaSectionHeader(
                title: t.shoppingSectionBought,
                key: const Key('shopping-section-bought'),
              ),
              for (final item in bought) _tile(item, kind: _TileKind.bought),
              if (cancelled.isNotEmpty) ...[
                LuminaSectionHeader(
                  title: t.shoppingSectionCancelled,
                  key: const Key('shopping-section-cancelled'),
                ),
                for (final item in cancelled)
                  _tile(item, kind: _TileKind.cancelled),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _tile(ShoppingItem item, {required _TileKind kind}) {
    final t = AppLocalizations.of(context);
    final myId = ref.watch(authRepositoryProvider).userId;
    final members =
        ref.watch(spaceMembersForSpaceProvider(widget.spaceId)).value ??
        const <SpaceMember>[];
    final isAdmin = members.any(
      (m) => m.userId == myId && m.role == SpaceRole.admin,
    );
    final canManage = canManageShoppingItem(
      item: item,
      userId: myId,
      isAdmin: isAdmin,
    );
    final qtyLabel = shoppingQuantityLabel(item.quantity, item.unit);
    final fromTask = item.sourceTaskTitle != null
        ? t.shoppingFromTask(item.sourceTaskTitle!)
        : (item.sourceTaskId != null ? t.shoppingFromTaskUnknown : null);
    final subParts = [?qtyLabel, ?fromTask];
    final subtitle = subParts.isEmpty ? null : Text(subParts.join(' · '));
    final busy = _busy.contains(item.id);

    Widget? menu = !canManage
        ? null
        : PopupMenuButton<String>(
            key: Key('shopping-menu-${item.id}'),
            enabled: !busy,
            onSelected: (action) {
              switch (action) {
                case 'qty':
                  _editQuantity(item);
                case 'cancel':
                  _cancelItem(item);
                case 'delete':
                  _deleteItem(item);
              }
            },
            itemBuilder: (_) => [
              if (kind == _TileKind.needed) ...[
                PopupMenuItem(
                  key: Key('shopping-edit-qty-${item.id}'),
                  value: 'qty',
                  child: Text(t.shoppingEditQuantity),
                ),
                PopupMenuItem(
                  key: Key('shopping-cancel-${item.id}'),
                  value: 'cancel',
                  child: Text(t.shoppingCancelItem),
                ),
              ],
              PopupMenuItem(
                key: Key('shopping-delete-${item.id}'),
                value: 'delete',
                child: Text(t.shoppingDeleteItem),
              ),
            ],
          );

    Future<void> createExpenseFromItem() async {
      final created = await showCreateExpenseDialog(
        context,
        ref,
        spaceId: item.spaceId,
        initialTitle: item.name,
        shoppingItemId: item.id,
      );
      if (created == true && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.expenseCreatedFromOrigin)));
      }
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasTrailingActions = kind == _TileKind.bought || menu != null;
    final trailingActions = hasTrailingActions
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (kind == _TileKind.bought)
                IconButton(
                  key: Key('shopping-create-expense-${item.id}'),
                  tooltip: t.expenseCreateFromItem,
                  icon: const Icon(Icons.euro),
                  onPressed: busy ? null : createExpenseFromItem,
                ),
              ?menu,
            ],
          )
        : null;

    Widget buildSubtitleWithBadge(Widget badge) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ?subtitle,
        const SizedBox(height: 6),
        badge,
      ],
    );

    if (kind == _TileKind.cancelled) {
      return LuminaCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          key: Key('shopping-tile-${item.id}'),
          title: Text(item.name),
          subtitle: buildSubtitleWithBadge(
            LuminaStatusBadge(
              label: t.shoppingBadgeCancelled,
              icon: Icons.block,
              tone: LuminaBadgeTone.neutral,
            ),
          ),
          trailing: trailingActions,
        ),
      );
    }
    final isBought = kind == _TileKind.bought;
    return LuminaCard(
      padding: EdgeInsets.zero,
      borderColor: isBought
          ? (isDark ? LuminaTokens.turquesa : LuminaTokens.verdeProfundo)
          : null,
      child: ListTile(
        key: Key('shopping-tile-${item.id}'),
        leading: Checkbox(
          key: Key('shopping-check-${item.id}'),
          value: isBought,
          onChanged: isBought || busy ? null : (_) => _buy(item),
        ),
        title: Text(
          item.name,
          style: isBought
              ? TextStyle(
                  decoration: TextDecoration.lineThrough,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                )
              : null,
        ),
        subtitle: buildSubtitleWithBadge(
          LuminaStatusBadge(
            label: isBought ? t.shoppingBadgeBought : t.shoppingBadgeNeeded,
            icon: isBought
                ? Icons.check_circle_outline
                : Icons.shopping_cart_outlined,
            tone: isBought ? LuminaBadgeTone.success : LuminaBadgeTone.info,
          ),
        ),
        trailing: trailingActions,
      ),
    );
  }
}

enum _TileKind { needed, bought, cancelled }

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

class _CreateItemDialog extends ConsumerStatefulWidget {
  const _CreateItemDialog({required this.spaceId});
  final String spaceId;

  @override
  ConsumerState<_CreateItemDialog> createState() => _CreateItemDialogState();
}

class _CreateItemDialogState extends ConsumerState<_CreateItemDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final t = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(shoppingRepositoryProvider)
          .create(spaceId: widget.spaceId, name: _name.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(t, e, fallback: t.shoppingCreateError);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(t.shoppingCreateTitle),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('shopping-name'),
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(labelText: t.shoppingName),
                validator: (v) =>
                    isShoppingNameValid(v ?? '') ? null : t.shoppingNameInvalid,
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('shopping-create-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(t.create),
          ),
        ],
      ),
    );
  }
}

class _EditQuantityDialog extends StatefulWidget {
  const _EditQuantityDialog({required this.initialQuantity});
  final num initialQuantity;

  @override
  State<_EditQuantityDialog> createState() => _EditQuantityDialogState();
}

class _EditQuantityDialogState extends State<_EditQuantityDialog> {
  late final TextEditingController _ctrl;
  String? _err;

  @override
  void initState() {
    super.initState();
    final q = widget.initialQuantity;
    _ctrl = TextEditingController(
      text: q == q.roundToDouble()
          ? '${q.toInt()}'
          : q.toString().replaceAll('.', ','),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.shoppingEditQuantity),
      content: TextField(
        key: const Key('shopping-qty-input'),
        controller: _ctrl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: t.shoppingQuantityLabel,
          errorText: _err,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('shopping-qty-save'),
          onPressed: () {
            final parsed = parseShoppingQuantity(_ctrl.text);
            if (parsed == null) {
              setState(() => _err = t.shoppingQuantityInvalid);
              return;
            }
            Navigator.of(context).pop(parsed);
          },
          child: Text(t.shoppingSave),
        ),
      ],
    );
  }
}
