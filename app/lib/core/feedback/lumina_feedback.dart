import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/living_home_provider.dart';

/// Os momentos em que a casa responde, com o ficheiro de som de cada um (ver
/// `assets/sounds/ORIGEM.md`). Um erro nunca tem som nem vibração.
enum LuminaCue {
  /// Um objeto ficou colocado.
  place('colocar.wav'),

  /// Uma planta foi regada.
  water('regar.wav'),

  /// Uma tarefa ficou feita.
  done('feito.wav');

  const LuminaCue(this.file);

  final String file;
}

typedef LuminaCuePlayer = Future<void> Function(LuminaCue cue);

/// Faz a resposta tátil. Os testes trocam-no por um que só anota.
final hapticPlayerProvider = Provider<LuminaCuePlayer>(
  (_) =>
      (cue) => switch (cue) {
        LuminaCue.place => HapticFeedback.lightImpact(),
        LuminaCue.done => HapticFeedback.mediumImpact(),
        // Regar só tem som: é um gesto que se repete planta a planta.
        LuminaCue.water => Future.value(),
      },
);

/// Toca o som. O leitor só se cria no primeiro som, e nunca com o som
/// desligado.
final soundPlayerProvider = Provider<LuminaCuePlayer>((ref) {
  AudioPlayer? player;
  ref.onDispose(() => player?.dispose());
  return (cue) async {
    var current = player;
    if (current == null) {
      current = player = AudioPlayer();
      // Não cala a música que a pessoa esteja a ouvir.
      await current.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
      );
    }
    await current.stop();
    await current.play(AssetSource('sounds/${cue.file}'));
  };
});

/// Resposta da casa ao que se faz, conforme as opções da Casa Viva. É sempre
/// um extra: o resultado está também escrito no ecrã.
class LuminaFeedback {
  const LuminaFeedback(this._ref);

  final Ref _ref;

  void play(LuminaCue cue) {
    final options = _ref.read(livingHomeProvider);
    if (options.contains(LivingHomeOption.haptics) &&
        _ref.read(hapticsSupportedProvider)) {
      unawaited(_quietly(_ref.read(hapticPlayerProvider), cue));
    }
    if (options.contains(LivingHomeOption.sound)) {
      unawaited(_quietly(_ref.read(soundPlayerProvider), cue));
    }
  }

  /// Um aparelho sem som ou sem vibração não pode estragar a ação.
  static Future<void> _quietly(LuminaCuePlayer player, LuminaCue cue) async {
    try {
      await player(cue);
    } catch (_) {}
  }
}

final feedbackProvider = Provider<LuminaFeedback>(LuminaFeedback.new);
