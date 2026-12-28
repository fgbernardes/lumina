/// Um objetivo do catálogo e o ponto em que o espaço vai (0047). Só há a conta
/// da casa toda: o servidor não guarda quem contribuiu.
class SpaceGoal {
  const SpaceGoal({
    required this.key,
    required this.target,
    required this.rewardKey,
    this.progress = 0,
    this.started = false,
    this.paused = false,
    this.completed = false,
  });

  final String key;
  final int target;

  /// A peça de casa que o espaço ganha, pela chave do catálogo.
  final String rewardKey;
  final int progress;
  final bool started;
  final bool paused;
  final bool completed;

  bool get active => started && !paused && !completed;
}

/// Os objetivos de um espaço. Com o interruptor desligado não se escolhem.
class SpaceGoals {
  const SpaceGoals({required this.enabled, required this.goals});

  final bool enabled;
  final List<SpaceGoal> goals;

  List<SpaceGoal> get done => [
    for (final g in goals)
      if (g.completed) g,
  ];
  List<SpaceGoal> get chosen => [
    for (final g in goals)
      if (g.started && !g.completed) g,
  ];
  List<SpaceGoal> get available => [
    for (final g in goals)
      if (!g.started) g,
  ];
}
