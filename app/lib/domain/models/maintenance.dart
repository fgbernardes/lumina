import 'enums.dart';

/// Unidade do intervalo entre duas manutenções.
enum MaintenanceUnit { day, week, month }

/// Um dos modelos do servidor (0050). O nome vive nos textos da app.
class MaintenanceTemplate {
  const MaintenanceTemplate({
    required this.key,
    required this.spaceKind,
    required this.everyCount,
    required this.everyUnit,
  });

  final String key;
  final SpaceKind spaceKind;
  final int everyCount;
  final MaintenanceUnit everyUnit;
}

/// Alguma coisa do espaço que precisa de manutenção de tempos a tempos.
class MaintenanceItem {
  const MaintenanceItem({
    required this.id,
    required this.title,
    required this.points,
    required this.everyCount,
    required this.everyUnit,
    required this.nextDueOn,
    this.zoneId,
    this.templateKey,
    this.lastDoneOn,
    this.active = true,
  });

  final String id;
  final String? zoneId;
  final String? templateKey;
  final String title;
  final int points;
  final int everyCount;
  final MaintenanceUnit everyUnit;
  final DateTime? lastDoneOn;
  final DateTime nextDueOn;

  /// Falso enquanto os avisos estão em pausa.
  final bool active;
}

/// O que uma pessoa escreve no formulário. A próxima data é conta do servidor.
class MaintenanceDraft {
  const MaintenanceDraft({
    required this.title,
    required this.points,
    required this.everyCount,
    required this.everyUnit,
    this.templateKey,
    this.zoneId,
    this.lastDoneOn,
    this.active = true,
  });

  final String title;
  final int points;
  final int everyCount;
  final MaintenanceUnit everyUnit;

  /// Só conta ao criar: depois já não muda.
  final String? templateKey;
  final String? zoneId;
  final DateTime? lastDoneOn;
  final bool active;
}

/// Aviso da Luma à espera de um admin.
class MaintenanceProposal {
  const MaintenanceProposal({
    required this.id,
    required this.itemId,
    required this.title,
    required this.dueOn,
  });

  final String id;
  final String itemId;
  final String title;
  final DateTime dueOn;
}

class MaintenanceBoard {
  const MaintenanceBoard({this.items = const [], this.proposals = const []});

  /// Pela data mais próxima, com as que estão em pausa no fim.
  final List<MaintenanceItem> items;

  /// Vazia para quem não é admin: o servidor não as mostra.
  final List<MaintenanceProposal> proposals;
}
