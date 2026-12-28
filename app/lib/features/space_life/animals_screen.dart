import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/space_animals_repository.dart';
import '../../domain/models/avatar_catalog.dart';
import '../../domain/models/floorplan.dart';
import '../../domain/models/saved_avatar.dart' show kMaxAnimalNameLength;
import '../../domain/models/space_animal.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_item_menu.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../avatars/avatars_screen.dart' show AvatarFrame;
import 'name_dialog.dart';
import 'space_page.dart';

/// Os animais do espaço. Toda a gente lhes dá atenção e os muda de divisão. Só
/// os admins os criam, mudam ou retiram.
class SpaceAnimalsScreen extends StatelessWidget {
  const SpaceAnimalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SpacePage(
      title: t.animalsTitle,
      onRefresh: (ref, spaceId) =>
          ref.invalidate(animalsForSpaceProvider(spaceId)),
      builder: (context, ref, spaceId) {
        final isAdmin = ref.watch(isSpaceAdminProvider(spaceId));
        // Sem a planta, os animais veem-se na mesma, só sem divisão.
        final zones =
            ref.watch(zonesForSpaceProvider(spaceId)).value ?? const <Zone>[];
        void add() => openDialog<bool>(
          context,
          builder: (_) => _AddAnimalDialog(spaceId: spaceId, zones: zones),
        );
        return SpaceAsync(
          value: ref.watch(animalsForSpaceProvider(spaceId)),
          errorMessage: t.animalsLoadError,
          onRetry: () => ref.invalidate(animalsForSpaceProvider(spaceId)),
          builder: (animals) => LuminaPageList(
            children: [
              if (animals.isEmpty)
                LuminaEmptyState(
                  key: const Key('animals-empty'),
                  icon: Icons.pets_outlined,
                  title: t.animalsEmpty,
                  subtitle: isAdmin
                      ? t.animalsEmptyAdmin
                      : t.animalsEmptyMember,
                  actionLabel: isAdmin ? t.avatarsAddAnimal : null,
                  actionKey: const Key('animal-add'),
                  onAction: isAdmin ? add : null,
                )
              else ...[
                LuminaCardGrid(
                  children: [
                    for (final animal in animals)
                      _AnimalCard(
                        key: Key('animal-${animal.id}'),
                        spaceId: spaceId,
                        animal: animal,
                        zones: zones,
                        isAdmin: isAdmin,
                      ),
                  ],
                ),
                if (isAdmin) ...[
                  const SizedBox(height: LuminaSpacing.md),
                  if (animals.length >= kMaxSpaceAnimals)
                    Text(t.animalsFull)
                  else
                    LuminaCardAction(
                      child: OutlinedButton.icon(
                        key: const Key('animal-add'),
                        onPressed: add,
                        icon: const Icon(Icons.pets_outlined),
                        label: Text(t.avatarsAddAnimal),
                      ),
                    ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

class _AnimalCard extends ConsumerStatefulWidget {
  const _AnimalCard({
    super.key,
    required this.spaceId,
    required this.animal,
    required this.zones,
    required this.isAdmin,
  });

  final String spaceId;
  final SpaceAnimal animal;
  final List<Zone> zones;
  final bool isAdmin;

  @override
  ConsumerState<_AnimalCard> createState() => _AnimalCardState();
}

class _AnimalCardState extends ConsumerState<_AnimalCard> {
  bool _busy = false;

  SpaceAnimal get _animal => widget.animal;

  Future<void> _run(
    Future<void> Function(SpaceAnimalsRepository repository) action, {
    String? done,
  }) async {
    if (_busy) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    await runSpaceAction(
      context,
      action: () => action(container.read(spaceAnimalsRepositoryProvider)),
      refresh: () =>
          container.invalidate(animalsForSpaceProvider(widget.spaceId)),
      fallback: AppLocalizations.of(context).avatarsSaveError,
      done: done,
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _move() async {
    final t = AppLocalizations.of(context);
    final choice = await openDialog<({String? zoneId})>(
      context,
      builder: (_) => _MoveDialog(animal: _animal, zones: widget.zones),
    );
    if (choice == null || choice.zoneId == _animal.zoneId || !mounted) return;
    await _run(
      (r) => r.move(_animal.id, choice.zoneId),
      done: t.animalMoved(_animal.name),
    );
  }

  Future<void> _rename() {
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    return openDialog<bool>(
      context,
      builder: (_) => NameDialog(
        title: t.avatarsRenameAnimal,
        icon: Icons.pets_outlined,
        label: t.avatarsAnimalName,
        maxLength: kMaxAnimalNameLength,
        invalid: t.avatarsAnimalNameLength,
        initial: _animal.name,
        onSave: (name) => container
            .read(spaceAnimalsRepositoryProvider)
            .rename(_animal.id, name),
        refresh: () =>
            container.invalidate(animalsForSpaceProvider(widget.spaceId)),
      ),
    );
  }

  Future<void> _remove() async {
    final t = AppLocalizations.of(context);
    final confirmed = await confirmAction(
      context,
      title: t.animalRemoveTitle(_animal.name),
      body: t.animalRemoveBody,
      confirmLabel: t.animalRemove,
      confirmKey: const Key('animal-remove-confirm'),
      cancelKey: const Key('animal-remove-cancel'),
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _run(
      (r) => r.remove(_animal.id),
      done: t.animalRemoved(_animal.name),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final id = _animal.id;
    final zone = widget.zones
        .where((z) => z.id == _animal.zoneId)
        .firstOrNull
        ?.name;
    final mood = t.livingPetPhrase(switch (_animal.moodAt(
      ref.watch(clockProvider)(),
    )) {
      AnimalAction.pet => 'pet',
      AnimalAction.play => 'played',
      AnimalAction.feed => 'fed',
      null => 'sleep',
    }, _animal.name);
    return LuminaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            spacing: 12,
            children: [
              AvatarFrame(recipe: _animal.look, size: 72),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LuminaFitText(_animal.name, style: text.titleMedium),
                    Text(
                      zone == null ? t.animalNoZone : zoneLabel(t, zone),
                      style: text.bodySmall,
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(mood, key: Key('animal-mood-$id')),
                    ),
                  ],
                ),
              ),
              if (widget.isAdmin)
                LuminaItemMenu(
                  key: Key('animal-menu-$id'),
                  itemName: _animal.name,
                  enabled: !_busy,
                  actions: [
                    LuminaMenuAction(
                      key: Key('animal-edit-$id'),
                      label: t.avatarsEditAnimal,
                      icon: Icons.brush_outlined,
                      onSelected: () =>
                          context.push(AppRoutes.spaceAnimalAvatar(id)),
                    ),
                    LuminaMenuAction(
                      key: Key('animal-rename-$id'),
                      label: t.avatarsRenameAnimal,
                      icon: Icons.edit_outlined,
                      onSelected: _rename,
                    ),
                    LuminaMenuAction(
                      key: Key('animal-remove-$id'),
                      label: t.animalRemove,
                      icon: Icons.delete_outline,
                      destructive: true,
                      onSelected: _remove,
                    ),
                  ],
                ),
            ],
          ),
          Wrap(
            spacing: LuminaSpacing.sm,
            runSpacing: LuminaSpacing.sm,
            children: [
              for (final (action, icon, label) in [
                (AnimalAction.pet, Icons.favorite_outline, t.animalPet),
                (
                  AnimalAction.play,
                  Icons.sports_baseball_outlined,
                  t.animalPlay,
                ),
                (AnimalAction.feed, Icons.restaurant_outlined, t.animalFeed),
              ])
                _button(
                  Key('animal-${action.name}-$id'),
                  icon,
                  label,
                  () => _run((r) => r.interact(id, action)),
                ),
              if (widget.zones.isNotEmpty)
                _button(
                  Key('animal-move-$id'),
                  Icons.meeting_room_outlined,
                  t.animalMove,
                  _move,
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// O leitor de ecrã diz também de que animal é o botão.
  Widget _button(Key key, IconData icon, String label, VoidCallback onTap) =>
      OutlinedButton.icon(
        key: key,
        onPressed: _busy ? null : onTap,
        icon: Icon(icon),
        label: Text(
          label,
          semanticsLabel: AppLocalizations.of(context)
              .animalActionFor(label, _animal.name),
        ),
      );
}

List<(String?, String)> _zoneOptions(AppLocalizations t, List<Zone> zones) => [
  (null, t.animalNoZone),
  for (final zone in zones) (zone.id, zoneLabel(t, zone.name)),
];

class _MoveDialog extends StatefulWidget {
  const _MoveDialog({required this.animal, required this.zones});

  final SpaceAnimal animal;
  final List<Zone> zones;

  @override
  State<_MoveDialog> createState() => _MoveDialogState();
}

class _MoveDialogState extends State<_MoveDialog> {
  // Se a divisão já não existir, o animal está sem nenhuma.
  late String? _zoneId = widget.zones
      .where((z) => z.id == widget.animal.zoneId)
      .firstOrNull
      ?.id;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaFormDialog(
      title: t.animalMove,
      icon: Icons.meeting_room_outlined,
      submitLabel: t.accountSave,
      submitKey: const Key('animal-move-save'),
      onSubmit: () => closeDialog(context, (zoneId: _zoneId)),
      children: [
        luminaDropdown<String?>(
          context,
          key: const Key('animal-zone'),
          label: t.animalZone,
          value: _zoneId,
          options: _zoneOptions(t, widget.zones),
          onChanged: (id) => setState(() => _zoneId = id),
        ),
      ],
    );
  }
}

class _AddAnimalDialog extends ConsumerStatefulWidget {
  const _AddAnimalDialog({required this.spaceId, required this.zones});

  final String spaceId;
  final List<Zone> zones;

  @override
  ConsumerState<_AddAnimalDialog> createState() => _AddAnimalDialogState();
}

class _AddAnimalDialogState extends ConsumerState<_AddAnimalDialog> {
  String _species = AvatarCatalog.dog;
  String? _zoneId;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    return NameDialog(
      title: t.avatarsAddAnimal,
      icon: Icons.pets_outlined,
      label: t.avatarsAnimalName,
      maxLength: kMaxAnimalNameLength,
      invalid: t.avatarsAnimalNameLength,
      onSave: (name) => container
          .read(spaceAnimalsRepositoryProvider)
          .add(widget.spaceId, name: name, species: _species, zoneId: _zoneId),
      refresh: () =>
          container.invalidate(animalsForSpaceProvider(widget.spaceId)),
      extra: (busy) => [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (species, label) in [
              (AvatarCatalog.dog, t.avatarEditorDog),
              (AvatarCatalog.cat, t.avatarEditorCat),
            ])
              ChoiceChip(
                key: Key('animal-species-$species'),
                label: Text(label),
                selected: _species == species,
                onSelected: busy
                    ? null
                    : (_) => setState(() => _species = species),
              ),
          ],
        ),
        if (widget.zones.isNotEmpty)
          luminaDropdown<String?>(
            context,
            key: const Key('animal-zone'),
            label: t.animalZone,
            value: _zoneId,
            options: _zoneOptions(t, widget.zones),
            onChanged: busy ? null : (id) => setState(() => _zoneId = id),
          ),
      ],
    );
  }
}
