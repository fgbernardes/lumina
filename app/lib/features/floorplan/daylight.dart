import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/living_home_provider.dart';
import '../../data/repositories/providers.dart';

/// A altura do dia, pela hora do aparelho.
enum DayPhase {
  /// Das 6h às 12h.
  morning(6),

  /// Das 12h às 19h.
  afternoon(12),

  /// Das 19h às 6h.
  night(19);

  const DayPhase(this.startHour);

  final int startHour;

  static DayPhase at(DateTime now) => switch (now.hour) {
    >= 6 && < 12 => morning,
    >= 12 && < 19 => afternoon,
    _ => night,
  };

  /// Quando começa a seguinte.
  DateTime endsAfter(DateTime now) => switch (this) {
    morning => DateTime(now.year, now.month, now.day, afternoon.startHour),
    afternoon => DateTime(now.year, now.month, now.day, night.startHour),
    night => DateTime(
      now.year,
      now.month,
      now.hour < morning.startHour ? now.day : now.day + 1,
      morning.startHour,
    ),
  };

  IconData get icon => switch (this) {
    morning => Icons.wb_twilight_rounded,
    afternoon => Icons.wb_sunny_outlined,
    night => Icons.nightlight_outlined,
  };

  String label(AppLocalizations t) => switch (this) {
    morning => t.daylightMorning,
    afternoon => t.daylightAfternoon,
    night => t.daylightNight,
  };
}

/// As duas pontas da luz que entra numa divisão, de cima à esquerda para baixo
/// à direita. São leves de propósito: o nome e os cantos de seleção têm de se
/// ler por cima delas em todos os temas (ver `daylight_test.dart`).
({Color from, Color to}) daylightColors(
  DayPhase phase, {
  required bool onDark,
}) => switch ((phase, onDark)) {
  (DayPhase.morning, false) => (
    from: const Color(0x33FFD79A),
    to: const Color(0x00FFD79A),
  ),
  (DayPhase.morning, true) => (
    from: const Color(0x1FFFD79A),
    to: const Color(0x00FFD79A),
  ),
  (DayPhase.afternoon, false) => (
    from: const Color(0x33FFF6DC),
    to: const Color(0x24FFB86B),
  ),
  (DayPhase.afternoon, true) => (
    from: const Color(0x0FFFF6DC),
    to: const Color(0x1AFFB86B),
  ),
  (DayPhase.night, false) => (
    from: const Color(0x1AB9A5E8),
    to: const Color(0x18707AB8),
  ),
  (DayPhase.night, true) => (
    from: const Color(0x140B1430),
    to: const Color(0x400B1430),
  ),
};

/// Dá a altura do dia a quem desenha a planta, ou nada com a luz desligada, e
/// volta a desenhar quando ela muda, mesmo com o ecrã aberto.
class DaylightBuilder extends ConsumerStatefulWidget {
  const DaylightBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, DayPhase? phase) builder;

  @override
  ConsumerState<DaylightBuilder> createState() => _DaylightBuilderState();
}

class _DaylightBuilderState extends ConsumerState<DaylightBuilder> {
  Timer? _next;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Com a app em segundo plano o relógio pode ter parado.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _next?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _next?.cancel();
    final enabled = ref.watch(
      livingHomeProvider.select((o) => o.contains(LivingHomeOption.daylight)),
    );
    if (!enabled) return widget.builder(context, null);
    final now = ref.watch(clockProvider)();
    final phase = DayPhase.at(now);
    // Mais um segundo, para não acordar ainda do lado de cá.
    _next = Timer(
      phase.endsAfter(now).difference(now) + const Duration(seconds: 1),
      _refresh,
    );
    return widget.builder(context, phase);
  }
}

/// A luz do dia por cima do chão e dos objetos, e por baixo do nome. Está
/// parada; ao mudar a altura do dia passa devagar de uma para a outra, ou de
/// uma vez para quem pediu menos movimento.
class DaylightLayer extends StatelessWidget {
  const DaylightLayer({
    super.key,
    required this.phase,
    required this.onDark,
    required this.child,
  });

  final DayPhase? phase;
  final bool onDark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final phase = this.phase;
    if (phase == null) return child;
    final colors = daylightColors(phase, onDark: onDark);
    return TweenAnimationBuilder<_Light>(
      tween: _LightTween(end: _Light(colors.from, colors.to)),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(seconds: 1),
      builder: (_, light, child) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [light.from, light.to],
          ),
        ),
        child: child,
      ),
      child: child,
    );
  }
}

class _Light {
  const _Light(this.from, this.to);

  final Color from;
  final Color to;

  @override
  bool operator ==(Object other) =>
      other is _Light && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}

class _LightTween extends Tween<_Light> {
  _LightTween({super.end});

  @override
  _Light lerp(double t) => _Light(
    Color.lerp(begin!.from, end!.from, t)!,
    Color.lerp(begin!.to, end!.to, t)!,
  );
}
