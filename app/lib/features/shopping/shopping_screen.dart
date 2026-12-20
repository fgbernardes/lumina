import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/shopping_item.dart';

/// Lista de compras do espaço atual: criar com nome e marcar como comprado.
class ShoppingScreen extends ConsumerWidget {
  const ShoppingScreen({super.key});

  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    String spaceId,
  ) async {
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateItemDialog(spaceId: spaceId),
    );
    if (created == true) {
      ref.invalidate(shoppingForSpaceProvider(spaceId));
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
        appBar: AppBar(title: Text(t.navShopping)),
        body: _Message(
          text: t.dashNoSpace,
          action: t.dashChooseSpace,
          onAction: toSpaces,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(t.navShopping)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('shopping-create'),
        onPressed: () => _create(context, ref, spaceId),
        icon: const Icon(Icons.add),
        label: Text(t.shoppingCreate),
      ),
      body: _ShoppingList(spaceId: spaceId),
    );
  }
}

class _ShoppingList extends ConsumerStatefulWidget {
  const _ShoppingList({required this.spaceId});
  final String spaceId;

  @override
  ConsumerState<_ShoppingList> createState() => _ShoppingListState();
}

class _ShoppingListState extends ConsumerState<_ShoppingList> {
  final _busy = <String>{};

  Future<void> _buy(ShoppingItem item) async {
    if (!_busy.add(item.id)) return;
    setState(() {});
    final t = AppLocalizations.of(context);
    try {
      await ref.read(shoppingRepositoryProvider).markBought(item.id);
      ref.invalidate(shoppingForSpaceProvider(widget.spaceId));
      ref.invalidate(myDashboardProvider(widget.spaceId));
      ref.invalidate(spaceDashboardProvider(widget.spaceId));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.shoppingBuyError)));
      }
    } finally {
      if (mounted) setState(() => _busy.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = shoppingForSpaceProvider(widget.spaceId);
    final value = ref.watch(p);
    return value.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _Message(
        text: t.shoppingLoadError,
        action: t.retry,
        onAction: () => ref.invalidate(p),
      ),
      data: (items) {
        if (items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                t.shoppingEmpty,
                key: const Key('shopping-empty'),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        final needed = [
          for (final item in items)
            if (item.status == ShoppingStatus.needed) item,
        ];
        final bought = [
          for (final item in items)
            if (item.status == ShoppingStatus.bought) item,
        ];
        final cancelled = [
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
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
            children: [
              _Section(
                t.shoppingSectionNeeded,
                key: const Key('shopping-section-needed'),
              ),
              for (final item in needed) _tile(item, kind: _TileKind.needed),
              _Section(
                t.shoppingSectionBought,
                key: const Key('shopping-section-bought'),
              ),
              for (final item in bought) _tile(item, kind: _TileKind.bought),
              if (cancelled.isNotEmpty) ...[
                _Section(
                  t.shoppingSectionCancelled,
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
    final fromTask = item.sourceTaskTitle != null
        ? t.shoppingFromTask(item.sourceTaskTitle!)
        : (item.sourceTaskId != null ? t.shoppingFromTaskUnknown : null);
    final subtitle = fromTask == null ? null : Text(fromTask);
    if (kind == _TileKind.cancelled) {
      return ListTile(
        key: Key('shopping-tile-${item.id}'),
        title: Text(item.name),
        subtitle: subtitle,
      );
    }
    final busy = _busy.contains(item.id);
    final isBought = kind == _TileKind.bought;
    return ListTile(
      key: Key('shopping-tile-${item.id}'),
      leading: Checkbox(
        key: Key('shopping-check-${item.id}'),
        value: isBought,
        onChanged: isBought || busy ? null : (_) => _buy(item),
      ),
      title: Text(item.name),
      subtitle: subtitle,
    );
  }
}

enum _TileKind { needed, bought, cancelled }

class _Section extends StatelessWidget {
  const _Section(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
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
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = t.shoppingCreateError;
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
