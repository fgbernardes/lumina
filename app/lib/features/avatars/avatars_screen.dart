import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/router/exit_guard.dart';
import '../../core/theme/lumina_palette.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/avatar_catalog.dart';
import '../../domain/models/avatar_defaults.dart';
import '../../domain/models/avatar_recipe.dart';
import '../../domain/models/saved_avatar.dart';
import '../../shared/avatars/avatar_view.dart';
import '../../shared/widgets/lumina_back_button.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_item_menu.dart';
import '../../shared/widgets/lumina_page_list.dart';
import 'avatar_editor.dart';
import 'avatar_premium_scope.dart';

/// O meu avatar e os meus animais.
class AvatarsScreen extends ConsumerWidget {
  const AvatarsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: const LuminaBackButton(),
        title: LuminaFitText(t.avatarsTitle, oneLine: true),
      ),
      body: ref
          .watch(avatarsProvider)
          .when(
            skipLoadingOnReload: true,
            loading: () => const LuminaLoading(),
            error: (e, _) => LuminaLoadError(
              message: friendlyErrorMessage(t, e, fallback: t.avatarsLoadError),
              onRetry: () => ref.invalidate(avatarsProvider),
            ),
            data: (all) => _AvatarsList(
              mine: [
                for (final avatar in all)
                  if (avatar.ownerId == ref.watch(currentUserIdProvider))
                    avatar,
              ],
            ),
          ),
    );
  }
}

class _AvatarsList extends StatelessWidget {
  const _AvatarsList({required this.mine});

  final List<SavedAvatar> mine;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final person = mine.where((a) => a.isPerson).firstOrNull;
    final animals = mine.where((a) => !a.isPerson).toList();
    Widget heading(String title) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        header: true,
        child: Text(title, style: text.titleMedium),
      ),
    );
    return LuminaPageList(
      children: [
        LuminaTwoColumns(
          left: [
            LuminaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading(t.avatarsMine),
                  if (person == null)
                    Text(t.avatarsMineEmpty)
                  else
                    Center(
                      child: AvatarFrame(
                        recipe: person.recipe,
                        size: 200,
                        label: t.avatarsMine,
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(t.avatarsHint, style: text.bodySmall),
                  const SizedBox(height: 12),
                  LuminaCardAction(
                    child: FilledButton.icon(
                      key: const Key('avatars-mine'),
                      onPressed: () => context.push(AppRoutes.myAvatar),
                      icon: const Icon(Icons.brush_outlined),
                      label: Text(
                        person == null
                            ? t.avatarsCreateMine
                            : t.avatarsEditMine,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: LuminaSpacing.md),
          ],
          right: [
            LuminaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading(t.avatarsAnimals),
                  if (animals.isEmpty) Text(t.avatarsAnimalsEmpty),
                  for (final animal in animals) _AnimalTile(animal),
                  const SizedBox(height: 12),
                  if (animals.length >= kMaxAnimalAvatars)
                    Text(t.avatarsAnimalsFull)
                  else
                    LuminaCardAction(
                      child: OutlinedButton.icon(
                        key: const Key('avatars-add-animal'),
                        onPressed: () => _add(context),
                        icon: const Icon(Icons.pets_outlined),
                        label: Text(t.avatarsAddAnimal),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _add(BuildContext context) async {
    final id = await openDialog<String>(
      context,
      builder: (_) => const _AnimalDialog(),
    );
    if (id != null && context.mounted) {
      await context.push(AppRoutes.animalAvatar(id));
    }
  }
}

/// Moldura arredondada com o avatar em retrato.
class AvatarFrame extends StatelessWidget {
  const AvatarFrame({
    super.key,
    required this.recipe,
    required this.size,
    this.label,
  });

  final AvatarRecipe recipe;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: context.palette.tint,
      borderRadius: BorderRadius.circular(LuminaRadius.lg),
      border: Border.all(color: Theme.of(context).colorScheme.outline),
    ),
    child: LuminaLayeredAvatar(
      recipe: recipe,
      size: size,
      semanticLabel: label,
    ),
  );
}

class _AnimalTile extends ConsumerWidget {
  const _AnimalTile(this.animal);

  final SavedAvatar animal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final name = animal.name ?? '';
    void edit() => context.push(AppRoutes.animalAvatar(animal.id));
    return Padding(
      key: Key('avatars-animal-${animal.id}'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        spacing: 12,
        children: [
          AvatarFrame(recipe: animal.recipe, size: 64),
          Expanded(
            child: Text(name, style: Theme.of(context).textTheme.titleSmall),
          ),
          LuminaItemMenu(
            key: Key('avatars-animal-menu-${animal.id}'),
            itemName: name,
            actions: [
              LuminaMenuAction(
                key: Key('avatars-animal-edit-${animal.id}'),
                label: t.avatarsEditAnimal,
                icon: Icons.brush_outlined,
                onSelected: edit,
              ),
              LuminaMenuAction(
                key: Key('avatars-animal-rename-${animal.id}'),
                label: t.avatarsRenameAnimal,
                icon: Icons.edit_outlined,
                onSelected: () => openDialog<String>(
                  context,
                  builder: (_) => _AnimalDialog(animal: animal),
                ),
              ),
              LuminaMenuAction(
                key: Key('avatars-animal-delete-${animal.id}'),
                label: t.avatarsDeleteAnimal,
                icon: Icons.delete_outline,
                destructive: true,
                onSelected: () => _delete(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final confirmed = await confirmAction(
      context,
      title: t.avatarsDeleteTitle(animal.name ?? ''),
      body: t.avatarsDeleteBody,
      confirmLabel: t.avatarsDeleteAnimal,
      confirmKey: const Key('avatars-delete-confirm'),
      cancelKey: const Key('avatars-delete-cancel'),
      destructive: true,
    );
    if (!confirmed) return;
    String message;
    try {
      await container.read(avatarsRepositoryProvider).deleteAnimal(animal.id);
      message = t.avatarsDeleted;
    } catch (e) {
      message = friendlyErrorMessage(t, e, fallback: t.avatarsSaveError);
    }
    container.invalidate(avatarsProvider);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Junta um animal, com o nome e a espécie, ou muda o nome de um que já existe.
/// Fecha com o id do animal.
class _AnimalDialog extends ConsumerStatefulWidget {
  const _AnimalDialog({this.animal});

  final SavedAvatar? animal;

  @override
  ConsumerState<_AnimalDialog> createState() => _AnimalDialogState();
}

class _AnimalDialogState extends ConsumerState<_AnimalDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.animal?.name);
  String _species = AvatarCatalog.dog;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !validateForm(_form)) return;
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final repository = container.read(avatarsRepositoryProvider);
    final name = _name.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var id = widget.animal?.id;
      if (id == null) {
        id = await repository.addAnimal(
          name,
          defaultAnimalAvatar(name, species: _species),
        );
      } else {
        await repository.renameAnimal(id, name);
      }
      container.invalidate(avatarsProvider);
      if (mounted) closeDialog(context, id);
    } catch (e) {
      if (!mounted) return;
      // Se afinal ficou guardado, já aparece quando se fechar o aviso.
      if (mayHaveBeenSaved(e)) ref.invalidate(avatarsProvider);
      setState(() {
        _busy = false;
        _error = friendlyErrorMessage(
          t,
          e,
          fallback: t.avatarsSaveError,
          creating: widget.animal == null,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final adding = widget.animal == null;
    return LuminaFormDialog(
      title: adding ? t.avatarsAddAnimal : t.avatarsRenameAnimal,
      icon: Icons.pets_outlined,
      formKey: _form,
      busy: _busy,
      error: _error,
      submitLabel: t.accountSave,
      submitKey: const Key('avatars-animal-save'),
      cancelKey: const Key('avatars-animal-cancel'),
      onSubmit: _save,
      children: [
        TextFormField(
          key: const Key('avatars-animal-name'),
          controller: _name,
          enabled: !_busy,
          maxLength: kMaxAnimalNameLength,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: t.avatarsAnimalName),
          onFieldSubmitted: (_) => _save(),
          validator: (value) {
            final length = (value ?? '').trim().length;
            return length < 1 || length > kMaxAnimalNameLength
                ? t.avatarsAnimalNameLength
                : null;
          },
        ),
        if (adding)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (species, label) in [
                (AvatarCatalog.dog, t.avatarEditorDog),
                (AvatarCatalog.cat, t.avatarEditorCat),
              ])
                ChoiceChip(
                  key: Key('avatars-species-$species'),
                  label: Text(label),
                  selected: _species == species,
                  onSelected: _busy
                      ? null
                      : (_) => setState(() => _species = species),
                ),
            ],
          ),
      ],
    );
  }
}

/// Editor do meu avatar ou, com [animalId], de um dos meus animais.
class AvatarEditorScreen extends ConsumerStatefulWidget {
  const AvatarEditorScreen({super.key, this.animalId});

  final String? animalId;

  @override
  ConsumerState<AvatarEditorScreen> createState() => _AvatarEditorScreenState();
}

class _AvatarEditorScreenState extends ConsumerState<AvatarEditorScreen> {
  final _editor = GlobalKey<LuminaAvatarEditorState>();
  late final ExitGuard _guard;

  /// A receita com que o editor abriu. Guardar não a muda, para o editor não
  /// recomeçar por baixo de quem está a escolher.
  AvatarRecipe? _initial;
  String? _name;
  bool _isNew = false;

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
      context.canPop() ? context.pop() : context.go(AppRoutes.avatars);

  Future<void> _save(AvatarRecipe recipe) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final repository = container.read(avatarsRepositoryProvider);
    switch (recipe) {
      case final PersonAvatarRecipe person:
        await repository.savePerson(person);
      case final AnimalAvatarRecipe animal:
        await repository.saveAnimal(widget.animalId!, animal);
    }
    container.invalidate(avatarsProvider);
  }

  /// Falso se o animal já não existe.
  bool _open(List<SavedAvatar> all) {
    if (_initial != null) return true;
    final userId = ref.read(currentUserIdProvider);
    final saved = all
        .where(
          (a) =>
              a.ownerId == userId &&
              (widget.animalId == null ? a.isPerson : a.id == widget.animalId),
        )
        .firstOrNull;
    if (saved == null && widget.animalId != null) return false;
    _isNew = saved == null;
    _name = saved?.name;
    _initial =
        saved?.recipe ??
        defaultPersonAvatar(userId).copyWith(ageBand: AvatarAgeBand.adulto);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    ref.listen(currentUserIdProvider, (_, _) => _initial = null);
    final avatars = ref.watch(avatarsProvider);
    final all = avatars.asData?.value;
    if (all == null && _initial == null) {
      return _frame(
        t,
        avatars.hasError
            ? LuminaLoadError(
                message: friendlyErrorMessage(
                  t,
                  avatars.error!,
                  fallback: t.avatarsLoadError,
                ),
                onRetry: () => ref.invalidate(avatarsProvider),
              )
            : const LuminaLoading(),
      );
    }
    if (!_open(all ?? const [])) {
      return _frame(
        t,
        LuminaEmptyState(
          icon: Icons.pets_outlined,
          title: t.avatarsAnimalGone,
          actionLabel: t.avatarsTitle,
          onAction: () => context.go(AppRoutes.avatars),
        ),
      );
    }
    return Scaffold(
      body: AvatarPremiumScope.wrap(
        ref,
        child: LuminaAvatarEditor(
          key: _editor,
          initialRecipe: _initial!,
          isNew: _isNew,
          title: _name == null ? null : t.avatarsOf(_name!),
          onSave: _save,
          onCancel: _leave,
        ),
      ),
    );
  }

  Widget _frame(AppLocalizations t, Widget body) => Scaffold(
    appBar: AppBar(
      leading: const LuminaBackButton(),
      title: LuminaFitText(t.avatarsTitle, oneLine: true),
    ),
    body: body,
  );
}
