import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../domain/models/enums.dart';

/// Estado de uma tarefa, igual na lista e no detalhe.
class TaskStatusBadge extends StatelessWidget {
  const TaskStatusBadge(this.status, {super.key});

  final TaskStatus status;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final (label, icon, tone) = switch (status) {
      TaskStatus.todo => (
        t.tasksStatusTodo,
        Icons.radio_button_unchecked,
        LuminaBadgeTone.warning,
      ),
      TaskStatus.inProgress => (
        t.tasksStatusInProgress,
        Icons.timelapse,
        LuminaBadgeTone.info,
      ),
      TaskStatus.done => (
        t.tasksStatusDone,
        Icons.check_circle_outline,
        LuminaBadgeTone.success,
      ),
      TaskStatus.cancelled => (
        t.tasksStatusCancelled,
        Icons.block,
        LuminaBadgeTone.neutral,
      ),
    };
    return LuminaStatusBadge(label: label, icon: icon, tone: tone);
  }
}
