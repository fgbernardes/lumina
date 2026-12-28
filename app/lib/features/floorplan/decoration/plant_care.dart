import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/friendly_error.dart';
import '../../../core/feedback/lumina_feedback.dart';
import '../../../core/i18n/gen/app_localizations.dart';
import '../../../core/theme/lumina_tokens.dart';
import '../../../data/repositories/providers.dart';
import '../../../domain/models/plant.dart';
import '../../../domain/models/zone_decoration.dart';
import '../../../shared/widgets/lumina_dialogs.dart';
import 'decor_objects.dart';

/// «Murcha, precisa de água · Média»: o estado está sempre escrito, para não
/// depender da cor das folhas.
String describePlant(AppLocalizations t, PlantState plant) => [
  switch (plant.mood) {
    PlantMood.green => t.plantGreen,
    PlantMood.thirsty => t.plantThirsty,
    PlantMood.wilted => t.plantWilted,
  },
  t.plantSizeName(plant.size.name),
].join(' · ');

/// As plantas de uma divisão, para regar e podar (ADR-063). Qualquer membro do
/// espaço pode. Sem plantas não ocupa lugar.
class PlantCareList extends ConsumerStatefulWidget {
  const PlantCareList({super.key, required this.spaceId, required this.zoneId});

  final String spaceId;
  final String zoneId;

  @override
  ConsumerState<PlantCareList> createState() => _PlantCareListState();
}

class _PlantCareListState extends ConsumerState<PlantCareList> {
  /// O cuidado em curso. Enquanto dura, os outros botões esperam.
  (String, PlantAction)? _busy;
  String? _done;
  String? _error;

  ZoneDecoration get _zone =>
      ref
          .read(zoneDecorationsForSpaceProvider(widget.spaceId))
          .value?[widget.zoneId] ??
      ZoneDecoration.none;

  PlantSize? _sizeOf(String id) =>
      _zone.plants.where((o) => o.id == id).firstOrNull?.plant?.size;

  Future<void> _care(
    DecorObject object,
    String name,
    PlantAction action,
  ) async {
    if (_busy != null) return;
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final decorations = zoneDecorationsForSpaceProvider(widget.spaceId);
    setState(() {
      _busy = (object.id, action);
      _done = null;
      _error = null;
    });
    String? error;
    try {
      await container
          .read(zoneDecorationRepositoryProvider)
          .care(object.id, action);
    } catch (e) {
      error = friendlyErrorMessage(t, e, fallback: t.plantCareError);
    }
    // Mesmo depois de uma falha: outra pessoa pode ter retirado a planta.
    container.invalidate(decorations);
    if (error == null && action == PlantAction.water) {
      container.read(feedbackProvider).play(LuminaCue.water);
    }
    try {
      await container.read(decorations.future);
    } catch (_) {
      // Fica o que já se via; o ecrã da planta mostra que a leitura falhou.
    }
    if (!mounted) return;
    final size = _sizeOf(object.id);
    final grew =
        size != null &&
        object.plant != null &&
        size.index > object.plant!.size.index;
    setState(() {
      _busy = null;
      _error = error;
      _done = error != null
          ? null
          : switch (action) {
              PlantAction.water when grew => t.plantGrew(name),
              PlantAction.water => t.plantWatered(name),
              PlantAction.prune => t.plantPruned(name),
            };
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    ref.watch(zoneDecorationsForSpaceProvider(widget.spaceId));
    final plants = _zone.plants;
    if (plants.isEmpty && _error == null) return const SizedBox.shrink();
    final names = _names(t, plants);
    return Column(
      key: const Key('plant-care'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Semantics(
          header: true,
          child: Text(
            t.plantsTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (_error case final error?)
          LuminaErrorText(error, key: const Key('plant-care-error')),
        if (_done case final done?)
          LuminaLiveMessage(
            message: done,
            child: Text(done, key: const Key('plant-care-done')),
          ),
        for (final (i, object) in plants.indexed) _row(t, object, names[i]),
      ],
    );
  }

  /// O nome de cada planta, com um número quando há mais do que uma igual.
  List<String> _names(AppLocalizations t, List<DecorObject> plants) {
    final seen = <String, int>{};
    return [
      for (final plant in plants)
        if (plants.where((o) => o.catalogKey == plant.catalogKey).length == 1)
          t.decorItemName(plant.catalogKey)
        else
          t.plantNumbered(
            t.decorItemName(plant.catalogKey),
            seen.update(plant.catalogKey, (n) => n + 1, ifAbsent: () => 1),
          ),
    ];
  }

  Widget _row(AppLocalizations t, DecorObject object, String name) {
    final theme = Theme.of(context);
    final plant = object.plant ?? PlantState.fresh;
    return Column(
      key: Key('plant-${object.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: LuminaSpacing.sm,
      children: [
        MergeSemantics(
          child: Row(
            spacing: 12,
            children: [
              DecorItemThumbnail.of(object, size: 56),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.titleSmall),
                    Text(
                      describePlant(t, plant),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      t.livingPlantPhrase(plant.mood.name),
                      key: Key('plant-phrase-${object.id}'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: LuminaSpacing.sm,
          runSpacing: LuminaSpacing.sm,
          children: [
            _button(
              t,
              object,
              name,
              PlantAction.water,
              Icons.water_drop_outlined,
              t.plantWater,
            ),
            _button(
              t,
              object,
              name,
              PlantAction.prune,
              Icons.content_cut_rounded,
              t.plantPrune,
              enabled: plant.canPrune,
            ),
          ],
        ),
      ],
    );
  }

  Widget _button(
    AppLocalizations t,
    DecorObject object,
    String name,
    PlantAction action,
    IconData icon,
    String label, {
    bool enabled = true,
  }) => OutlinedButton.icon(
    key: Key('plant-${action.name}-${object.id}'),
    onPressed: _busy == null && enabled
        ? () => _care(object, name, action)
        : null,
    icon: Icon(icon, size: 20),
    label: LuminaBusyLabel(
      busy: _busy == (object.id, action),
      child: Text(label, semanticsLabel: t.plantCareLabel(label, name)),
    ),
  );
}
