import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/floorplan.dart';
import '../../shared/widgets/lumina_dialogs.dart';

/// Zona e prazo, usados na criação e no detalhe da tarefa.
class TaskPlacementFields extends ConsumerWidget {
  const TaskPlacementFields({
    super.key,
    required this.zones,
    required this.zoneId,
    required this.dueAt,
    required this.onZoneId,
    required this.onDueAt,
    this.readOnly = false,
    this.busy = false,
  });

  final List<Zone> zones;
  final String? zoneId;
  final DateTime? dueAt;
  final ValueChanged<String?> onZoneId;
  final ValueChanged<DateTime?> onDueAt;

  /// Quem não pode editar lê a zona e o prazo como texto, sem campos apagados.
  final bool readOnly;

  /// Uma gravação em curso: os campos ficam à vista, mas desativados.
  final bool busy;

  Future<void> _pickDue(BuildContext context, WidgetRef ref) async {
    final now = ref.read(clockProvider)();
    final picked = await pickLuminaDate(
      context,
      initialDate: dueAt ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null && context.mounted) onDueAt(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    // Uma zona entretanto apagada aparece como «sem zona».
    final zone = zones.where((z) => z.id == zoneId).firstOrNull;
    final due = dueAt == null ? t.tasksNoDue : formatDay(dueAt!);
    if (readOnly) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (zones.isNotEmpty)
            ListTile(
              key: const Key('task-zone-readonly'),
              contentPadding: EdgeInsets.zero,
              title: Text(t.tasksZone),
              subtitle: Text(
                zone == null ? t.dashNoZone : zoneLabel(t, zone.name),
              ),
            ),
          ListTile(
            key: const Key('task-due'),
            contentPadding: EdgeInsets.zero,
            title: Text(t.tasksDue),
            subtitle: Text(due),
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: LuminaSpacing.md,
      children: [
        if (zones.isNotEmpty)
          luminaDropdown<String?>(
            context,
            key: const Key('task-zone'),
            label: t.tasksZone,
            value: zone?.id,
            options: [
              (null, t.dashNoZone),
              for (final z in zones) (z.id, zoneLabel(t, z.name)),
            ],
            onChanged: busy ? null : onZoneId,
          ),
        LuminaDateField(
          key: const Key('task-due'),
          label: t.tasksDue,
          value: due,
          onTap: busy ? null : () => _pickDue(context, ref),
          onClear: dueAt == null || busy ? null : () => onDueAt(null),
          clearKey: const Key('task-due-clear'),
          clearTooltip: t.tasksClearDue,
        ),
      ],
    );
  }
}
