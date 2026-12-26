import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/floorplan.dart';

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
  });

  final List<Zone> zones;
  final String? zoneId;
  final DateTime? dueAt;
  final ValueChanged<String?> onZoneId;
  final ValueChanged<DateTime?> onDueAt;
  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (zones.isNotEmpty)
          DropdownButtonFormField<String?>(
            key: const Key('task-zone'),
            // O valor tem de mudar depois de escolher a zona.
            // Uma zona entretanto apagada aparece como «sem zona».
            // ignore: deprecated_member_use
            value: zones.any((z) => z.id == zoneId) ? zoneId : null,
            decoration: InputDecoration(labelText: t.tasksZone),
            items: [
              DropdownMenuItem<String?>(value: null, child: Text(t.dashNoZone)),
              for (final z in zones)
                DropdownMenuItem<String?>(
                  value: z.id,
                  child: Text(zoneLabel(t, z.name)),
                ),
            ],
            onChanged: readOnly ? null : onZoneId,
          ),
        ListTile(
          key: const Key('task-due'),
          contentPadding: EdgeInsets.zero,
          title: Text(t.tasksDue),
          subtitle: Text(dueAt == null ? t.tasksNoDue : formatDay(dueAt!)),
          trailing: dueAt == null || readOnly
              ? null
              : IconButton(
                  key: const Key('task-due-clear'),
                  tooltip: t.tasksClearDue,
                  icon: const Icon(Icons.clear),
                  onPressed: () => onDueAt(null),
                ),
          onTap: readOnly
              ? null
              : () async {
                  final now = ref.read(clockProvider)();
                  final picked = await showDatePicker(
                    context: context,
                    locale: const Locale('pt', 'PT'),
                    initialDate: dueAt ?? now,
                    firstDate: DateTime(now.year - 2),
                    lastDate: DateTime(now.year + 5),
                  );
                  if (picked != null && context.mounted) onDueAt(picked);
                },
        ),
      ],
    );
  }
}
