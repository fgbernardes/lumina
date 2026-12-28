/// Quanto tempo a pessoa tem para as tarefas do espaço.
enum AvailabilityLevel { all, half, little }

/// Disponibilidade de uma pessoa num espaço (0051). Nunca se pergunta o motivo
/// de uma ausência.
class Availability {
  const Availability({
    this.level = AvailabilityLevel.all,
    this.awayFrom,
    this.awayUntil,
  });

  final AvailabilityLevel level;

  /// As duas datas ou nenhuma.
  final DateTime? awayFrom;
  final DateTime? awayUntil;
}

/// Pontos de uma pessoa nos últimos 30 dias: ter a ideia, organizar e fazer.
class Workload {
  const Workload({
    required this.userId,
    required this.conceived,
    required this.planned,
    required this.executed,
    required this.total,
    this.level = AvailabilityLevel.all,
  });

  final String userId;
  final int conceived;
  final int planned;
  final int executed;

  /// 20% da ideia, 20% da organização e 60% de fazer.
  final double total;
  final AvailabilityLevel level;
}

class Fairness {
  const Fairness({
    this.availability = const Availability(),
    this.workloads = const [],
  });

  /// A de quem está a ver.
  final Availability availability;

  /// Só a própria, ou a de toda a gente para um admin. Quem decide é o servidor.
  final List<Workload> workloads;
}
