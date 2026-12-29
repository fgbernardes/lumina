import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/exit_guard.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/avatar_recipe.dart';
import '../../domain/models/child_profile.dart';
import '../../domain/models/space_animal.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../avatars/avatar_editor.dart';
import '../avatars/avatar_premium_scope.dart';
import 'space_page.dart';

/// De quem é o avatar que se está a desenhar.
enum SpaceAvatarKind { animal, child }

/// Editor do avatar de um animal do espaço ou de uma criança. Só para admins.
class SpaceAvatarScreen extends ConsumerStatefulWidget {
  const SpaceAvatarScreen({
    super.key,
    required this.kind,
    required this.id,
    required this.listRoute,
  });

  final SpaceAvatarKind kind;
  final String id;

  /// Para onde se volta quando não há nada por baixo.
  final String listRoute;

  @override
  ConsumerState<SpaceAvatarScreen> createState() => _SpaceAvatarScreenState();
}

class _SpaceAvatarScreenState extends ConsumerState<SpaceAvatarScreen> {
  final _editor = GlobalKey<LuminaAvatarEditorState>();
  late final ExitGuard _guard;

  /// Com que o editor abriu. Guardar não o muda, para o editor não recomeçar.
  ({String name, AvatarRecipe recipe, bool initialSaved})? _opened;

  bool get _isAnimal => widget.kind == SpaceAvatarKind.animal;

  @override
  void initState() {
    super.initState();
    _guard = ref.read(exitGuardProvider)
      ..ask = () async => await _editor.currentState?.mayLeave() ?? true;
  }

  @override
  void dispose() {
    _guard.ask = null;
    super.dispose();
  }

  void _leave() =>
      context.canPop() ? context.pop() : context.go(widget.listRoute);

  Future<void> _save(String spaceId, AvatarRecipe recipe) async {
    final container = ProviderScope.containerOf(context, listen: false);
    switch (recipe) {
      case final AnimalAvatarRecipe animal:
        await container
            .read(spaceAnimalsRepositoryProvider)
            .saveRecipe(widget.id, animal);
        container.invalidate(animalsForSpaceProvider(spaceId));
      case final PersonAvatarRecipe person:
        await container
            .read(childrenRepositoryProvider)
            .saveRecipe(widget.id, person);
        container.invalidate(childrenForSpaceProvider(spaceId));
    }
  }

  ({String name, AvatarRecipe recipe, bool initialSaved})? _find(
    List<Object> all,
  ) {
    for (final one in all) {
      if (one case SpaceAnimal(:final id, :final name, :final look)
          when id == widget.id) {
        return (name: name, recipe: look, initialSaved: one.recipe != null);
      }
      if (one case ChildProfile(:final id, :final name, :final look)
          when id == widget.id) {
        return (name: name, recipe: look, initialSaved: one.recipe != null);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    final opened = _opened;
    if (spaceId != null && opened != null) {
      return Scaffold(
        body: AvatarPremiumScope.wrap(
          ref,
          initialSaved: opened.initialSaved,
          child: LuminaAvatarEditor(
            key: _editor,
            initialRecipe: opened.recipe,
            title: t.avatarsOf(opened.name),
            onSave: (recipe) => _save(spaceId, recipe),
            onCancel: _leave,
          ),
        ),
      );
    }
    return SpacePage(
      title: _isAnimal ? t.animalsTitle : t.childrenTitle,
      builder: (context, ref, spaceId) => AdminOnly(
        spaceId: spaceId,
        child: Consumer(
          builder: (context, ref, _) {
            final AsyncValue<List<Object>> all = _isAnimal
                ? ref.watch(animalsForSpaceProvider(spaceId))
                : ref.watch(childrenForSpaceProvider(spaceId));
            return SpaceAsync(
              value: all,
              errorMessage: t.avatarsLoadError,
              onRetry: () => _isAnimal
                  ? ref.invalidate(animalsForSpaceProvider(spaceId))
                  : ref.invalidate(childrenForSpaceProvider(spaceId)),
              builder: (list) {
                final found = _find(list);
                if (found == null) {
                  return LuminaPageList(
                    children: [
                      LuminaEmptyState(
                        icon: Icons.search_off_rounded,
                        title: _isAnimal ? t.avatarsAnimalGone : t.childGone,
                        actionLabel: _isAnimal
                            ? t.animalsTitle
                            : t.childrenTitle,
                        onAction: () => context.go(widget.listRoute),
                      ),
                    ],
                  );
                }
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && _opened == null) {
                    setState(() => _opened = found);
                  }
                });
                return const LuminaLoading();
              },
            );
          },
        ),
      ),
    );
  }
}
