import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_palette.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/plant.dart';
import '../../domain/models/task.dart';
import '../../domain/models/zone_decoration.dart';

/// O que se sabe das tarefas do espaço quando se desenha a planta.
enum ZoneTasksKnowledge {
  /// A lista ainda está a chegar.
  checking,

  /// A lista não chegou: nada se pode dizer das divisões.
  unknown,

  /// Só se veem as próprias tarefas: não se sabe se a divisão está em dia.
  own,

  /// Veem-se todas.
  all,
}

/// Um aviso de uma divisão: ícone (ou número) no selo da planta, o mesmo ícone
/// na legenda, e texto na lista e no leitor de ecrã. Nunca só a cor.
enum ZoneMark {
  checking(LuminaBadgeTone.neutral, Icons.more_horiz_rounded),
  unknown(LuminaBadgeTone.neutral, Icons.question_mark_rounded),

  /// Sem tarefas por fazer.
  ok(LuminaBadgeTone.success, Icons.check_rounded),

  /// Com tarefas por fazer: o selo leva o número delas.
  open(LuminaBadgeTone.warning, Icons.tag_rounded),

  /// Há uma planta com sede ou murcha.
  water(LuminaBadgeTone.info, Icons.water_drop_rounded),

  /// Hoje acabou-se aqui uma tarefa ou regou-se uma planta.
  cared(LuminaBadgeTone.success, Icons.auto_awesome_rounded);

  const ZoneMark(this.tone, this.icon);

  final LuminaBadgeTone tone;
  final IconData icon;
}

/// Como está uma divisão: as tarefas, as plantas e o que lá se fez hoje.
class ZoneStatus {
  const ZoneStatus({
    this.knowledge = ZoneTasksKnowledge.all,
    this.open = 0,
    this.thirsty = 0,
    this.wilted = 0,
    this.caredToday = false,
  });

  /// Os estados de todas as divisões com decoração ou tarefas em [tasks].
  static Map<String, ZoneStatus> of({
    required Iterable<String> zoneIds,
    required ZoneTasksKnowledge knowledge,
    required List<Task> tasks,
    required Map<String, ZoneDecoration> decorations,
    required DateTime now,
  }) {
    bool today(DateTime? at) {
      if (at == null) return false;
      final local = at.toLocal();
      return local.year == now.year &&
          local.month == now.month &&
          local.day == now.day;
    }

    final open = <String, int>{};
    final cared = <String>{};
    for (final task in tasks) {
      final zoneId = task.zoneId;
      if (zoneId == null) continue;
      if (task.isOpen) open[zoneId] = (open[zoneId] ?? 0) + 1;
      if (task.status == TaskStatus.done &&
          (today(task.completedAt) || today(task.verifiedAt))) {
        cared.add(zoneId);
      }
    }
    return {
      for (final id in zoneIds)
        id: () {
          final plants = [
            for (final object
                in decorations[id]?.plants ?? const <DecorObject>[])
              ?object.plant,
          ];
          int count(PlantMood mood) =>
              plants.where((plant) => plant.mood == mood).length;
          return ZoneStatus(
            knowledge: knowledge,
            open: open[id] ?? 0,
            thirsty: count(PlantMood.thirsty),
            wilted: count(PlantMood.wilted),
            caredToday:
                cared.contains(id) ||
                plants.any((plant) => today(plant.wateredAt)),
          );
        }(),
    };
  }

  final ZoneTasksKnowledge knowledge;

  /// Tarefas por fazer que se podem ver.
  final int open;
  final int thirsty;
  final int wilted;
  final bool caredToday;

  /// O selo das tarefas, que está sempre à vista.
  ZoneMark get tasksMark => switch (knowledge) {
    ZoneTasksKnowledge.checking => ZoneMark.checking,
    ZoneTasksKnowledge.unknown => ZoneMark.unknown,
    _ when open > 0 => ZoneMark.open,
    _ => ZoneMark.ok,
  };

  /// Todos os selos, com o das tarefas primeiro.
  List<ZoneMark> get marks => [
    tasksMark,
    if (thirsty + wilted > 0) ZoneMark.water,
    if (caredToday) ZoneMark.cared,
  ];

  String tasksText(AppLocalizations t) => switch (tasksMark) {
    ZoneMark.open => t.floorplanZonePending(open),
    final mark => zoneMarkLabel(t, mark, knowledge),
  };

  /// Tudo o que os selos dizem, por palavras.
  List<String> texts(AppLocalizations t) => [
    tasksText(t),
    if (thirsty > 0) t.plantThirstyCount(thirsty),
    if (wilted > 0) t.plantWiltedCount(wilted),
    if (caredToday) t.floorplanZoneCared,
  ];
}

/// O nome de um selo na legenda.
String zoneMarkLabel(
  AppLocalizations t,
  ZoneMark mark,
  ZoneTasksKnowledge knowledge,
) => switch (mark) {
  ZoneMark.checking => t.floorplanZoneChecking,
  ZoneMark.unknown => t.floorplanZoneUnknown,
  ZoneMark.ok when knowledge == ZoneTasksKnowledge.own => t.floorplanZoneOwnOk,
  ZoneMark.ok => t.floorplanZoneOk,
  ZoneMark.open => t.floorplanLegendOpen,
  ZoneMark.water => t.floorplanLegendWater,
  ZoneMark.cared => t.floorplanZoneCared,
};

/// Selo redondo de uma divisão, igual na planta e na legenda.
class ZoneMarkBadge extends StatelessWidget {
  const ZoneMarkBadge(
    this.mark, {
    super.key,
    required this.ground,
    this.count,
    this.small = false,
  });

  final ZoneMark mark;

  /// As cores para o chão por baixo do selo.
  final LuminaPalette ground;

  /// O número de tarefas, em vez do ícone.
  final int? count;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final tone = luminaToneColors(ground, mark.tone);
    final size = small ? 10.0 : 12.0;
    final count = this.count;
    return Container(
      // Redondo com um algarismo, comprido com mais.
      constraints: BoxConstraints(minWidth: size + (small ? 4.4 : 6.4)),
      padding: EdgeInsets.all(small ? 1 : 2),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(LuminaRadius.lg),
        border: Border.all(color: tone.foreground, width: 1.2),
      ),
      child: count == null
          ? Icon(mark.icon, size: size, color: tone.foreground)
          : Padding(
              padding: EdgeInsets.symmetric(horizontal: count > 9 ? 2 : 0),
              child: Text(
                count > 99 ? '99+' : '$count',
                textAlign: TextAlign.center,
                // Não cresce com a letra: o número está escrito na lista.
                textScaler: TextScaler.noScaling,
                style: Theme.of(context).textTheme.labelSmall!.copyWith(
                  color: tone.foreground,
                  fontSize: size,
                  height: 1,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
    );
  }
}
