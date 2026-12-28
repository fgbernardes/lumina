import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_item_menu.dart';
import '../../shared/widgets/lumina_list_tail.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../../shared/widgets/lumina_shell.dart';
import '../../data/repositories/list_limits.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../domain/models/enums.dart';
import '../../core/errors/friendly_error.dart';
import '../../domain/models/shopping_item.dart';
import '../expenses/expenses_screen.dart';
import '../../domain/models/space_member.dart';
import 'shopping_suggestions.dart';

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
    final created = await openDialog<bool>(
      context,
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
    final nextQty = await openDialog<num>(
      context,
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
    final ok = await confirmAction(
      context,
      title: t.shoppingDeleteConfirmTitle,
      body: t.shoppingDeleteConfirmBody(item.name),
      confirmKey: const Key('shopping-delete-confirm'),
      confirmLabel: t.shoppingDeleteConfirm,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _runItemAction(
      item,
      () => ref.read(shoppingRepositoryProvider).deleteItem(item.id),
      t.shoppingDeleteError,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Fora do ecrã, a lista desmonta as sugestões. Sem isto voltavam a pedir-se
    // ao subir e a página saltava.
    ref.listen(shoppingSuggestionsForSpaceProvider(widget.spaceId), (_, _) {});
    final t = AppLocalizations.of(context);
    final p = shoppingForSpaceProvider(widget.spaceId);
    final value = ref.watch(p);
    final list = (LongList.shopping, widget.spaceId);
    final limit = ref.watch(listLimitProvider(list));
    final members =
        ref.watch(spaceMembersForSpaceProvider(widget.spaceId)).value ??
        const <SpaceMember>[];
    return value.when(
      // Ao ver mais ou ao falhar uma atualização, a lista não desaparece.
      skipLoadingOnReload: true,
      skipError: true,
      loading: () => const LuminaSkeletonList(),
      error: (e, _) => LuminaLoadError(
        message: t.shoppingLoadError,
        error: e,
        onRetry: () => ref.invalidate(p),
      ),
      data: (items) {
        if (items.isEmpty && !value.hasError) {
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
        final isAdmin = members.any(
          (m) => m.userId == myId && m.role == SpaceRole.admin,
        );
        ({List<ShoppingItem> shown, bool hasMore}) closed(
          ShoppingStatus status,
        ) => cutToLimit([
          if (!filterActive)
            for (final item in items)
              if (item.status == status) item,
        ], limit);
        final (shown: bought, hasMore: moreBought) = closed(
          ShoppingStatus.bought,
        );
        final (shown: cancelled, hasMore: moreCancelled) = closed(
          ShoppingStatus.cancelled,
        );
        Widget tile(ShoppingItem item, _TileKind kind) =>
            _tile(item, kind: kind, myId: myId, isAdmin: isAdmin);
        Widget tail(int shown, {required bool hasMore}) => LuminaListTail(
          list: list,
          value: value,
          hasMore: hasMore,
          shown: shown,
          onRetry: () => ref.invalidate(p),
        );
        return RefreshIndicator(
          onRefresh: () => ref
              .refresh(p.future)
              .then<void>(
                (_) {},
                onError: (Object _, StackTrace _) {
                  // o erro aparece no próprio ecrã
                },
              ),
          child: LuminaPageList(
            physics: const AlwaysScrollableScrollPhysics(),
            top: 12,
            children: [
              LuminaStaleNotice(value: value, onRetry: () => ref.invalidate(p)),
              if (filterActive)
                LuminaActiveFilter(
                  key: const Key('shopping-active-filter'),
                  label: mine ? t.shoppingFilterMine : t.shoppingFilterNeeded,
                  clearKey: const Key('shopping-clear-filter'),
                  onClear: _clearFilter,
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
                    LuminaCardAction(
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
              if (!filterActive) ShoppingSuggestions(spaceId: widget.spaceId),
              LuminaSectionHeader(
                title: t.shoppingSectionNeeded,
                key: const Key('shopping-section-needed'),
                showAccent: true,
              ),
              ...luminaCardRows(
                context,
                needed.length,
                (i) => tile(needed[i], _TileKind.needed),
              ),
              LuminaSectionHeader(
                title: t.shoppingSectionBought,
                key: const Key('shopping-section-bought'),
              ),
              ...luminaCardRows(
                context,
                bought.length,
                (i) => tile(bought[i], _TileKind.bought),
              ),
              if (!filterActive) tail(bought.length, hasMore: moreBought),
              if (cancelled.isNotEmpty) ...[
                LuminaSectionHeader(
                  title: t.shoppingSectionCancelled,
                  key: const Key('shopping-section-cancelled'),
                ),
                ...luminaCardRows(
                  context,
                  cancelled.length,
                  (i) => tile(cancelled[i], _TileKind.cancelled),
                ),
                tail(cancelled.length, hasMore: moreCancelled),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _tile(
    ShoppingItem item, {
    required _TileKind kind,
    required String? myId,
    required bool isAdmin,
  }) {
    final t = AppLocalizations.of(context);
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
    final subtitle = subParts.isEmpty
        ? null
        : LuminaFitText(subParts.join(' · '));
    final busy = _busy.contains(item.id);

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

    // Num telemóvel dois botões ao lado do nome deixavam-no em três letras:
    // com menu, a despesa passa lá para dentro.
    final canCreateExpense = kind == _TileKind.bought;
    final expenseInMenu =
        canCreateExpense &&
        canManage &&
        (MediaQuery.sizeOf(context).width < 600 || luminaColumns(context) > 1);

    final menu = !canManage
        ? null
        : LuminaItemMenu(
            key: Key('shopping-menu-${item.id}'),
            itemName: item.name,
            enabled: !busy,
            actions: [
              if (expenseInMenu)
                LuminaMenuAction(
                  key: Key('shopping-create-expense-${item.id}'),
                  icon: Icons.euro,
                  label: t.expenseCreateFromItem,
                  onSelected: createExpenseFromItem,
                ),
              if (kind == _TileKind.needed) ...[
                LuminaMenuAction(
                  key: Key('shopping-edit-qty-${item.id}'),
                  icon: Icons.edit_outlined,
                  label: t.shoppingEditQuantity,
                  onSelected: () => _editQuantity(item),
                ),
                LuminaMenuAction(
                  key: Key('shopping-cancel-${item.id}'),
                  icon: Icons.block,
                  label: t.shoppingCancelItem,
                  onSelected: () => _cancelItem(item),
                ),
              ],
              LuminaMenuAction(
                key: Key('shopping-delete-${item.id}'),
                icon: Icons.delete_outline,
                label: t.shoppingDeleteItem,
                destructive: true,
                onSelected: () => _deleteItem(item),
              ),
            ],
          );
    final trailingActions = canCreateExpense || menu != null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canCreateExpense && !expenseInMenu)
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
      children: [?subtitle, const SizedBox(height: 6), badge],
    );

    if (kind == _TileKind.cancelled) {
      return LuminaCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          key: Key('shopping-tile-${item.id}'),
          contentPadding: luminaTilePadding(hasMenu: menu != null),
          title: LuminaFitText(item.name),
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
      borderColor: isBought ? Theme.of(context).colorScheme.primary : null,
      child: ListTile(
        key: Key('shopping-tile-${item.id}'),
        contentPadding: luminaTilePadding(hasMenu: menu != null),
        leading: Checkbox(
          key: Key('shopping-check-${item.id}'),
          semanticLabel: t.shoppingCheckLabel(item.name),
          value: isBought,
          onChanged: isBought || busy ? null : (_) => _buy(item),
        ),
        title: LuminaFitText(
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
    if (_busy) return;
    final t = AppLocalizations.of(context);
    if (!validateForm(_form)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(shoppingRepositoryProvider)
          .create(spaceId: widget.spaceId, name: _name.text);
      if (mounted) closeDialog(context, true);
    } catch (e) {
      if (mounted) {
        // Se afinal ficou guardado, já aparece quando se fechar o aviso.
        if (mayHaveBeenSaved(e)) {
          ref.invalidate(shoppingForSpaceProvider(widget.spaceId));
          ref.invalidate(myDashboardProvider(widget.spaceId));
          ref.invalidate(spaceDashboardProvider(widget.spaceId));
        }
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(
            t,
            e,
            fallback: t.shoppingCreateError,
            creating: true,
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaFormDialog(
      title: t.shoppingCreateTitle,
      icon: Icons.add_shopping_cart,
      formKey: _form,
      busy: _busy,
      error: _error,
      submitKey: const Key('shopping-create-submit'),
      submitLabel: t.create,
      onSubmit: _submit,
      children: [
        TextFormField(
          key: const Key('shopping-name'),
          controller: _name,
          autofocus: true,
          decoration: InputDecoration(labelText: t.shoppingName),
          validator: (v) =>
              isShoppingNameValid(v ?? '') ? null : t.shoppingNameInvalid,
        ),
      ],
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

  void _save() {
    final parsed = parseShoppingQuantity(_ctrl.text);
    if (parsed == null) {
      setState(
        () => _err = AppLocalizations.of(context).shoppingQuantityInvalid,
      );
      return;
    }
    closeDialog(context, parsed);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaFormDialog(
      title: t.shoppingEditQuantity,
      icon: Icons.edit_outlined,
      submitKey: const Key('shopping-qty-save'),
      submitLabel: t.shoppingSave,
      onSubmit: _save,
      children: [
        TextField(
          key: const Key('shopping-qty-input'),
          controller: _ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: t.shoppingQuantityLabel,
            errorText: _err,
          ),
        ),
      ],
    );
  }
}
