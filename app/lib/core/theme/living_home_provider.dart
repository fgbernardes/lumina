import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// O que se pode ligar e desligar na Casa Viva (V1). Nada disto dá uma
/// informação que não esteja também escrita.
enum LivingHomeOption {
  daylight('lumina_daylight', standard: true),
  haptics('lumina_haptics', standard: true),

  /// Desligado de origem: só há sons para quem os pede.
  sound('lumina_sound', standard: false);

  const LivingHomeOption(this.storageKey, {required this.standard});

  /// Chave guardada no aparelho.
  final String storageKey;

  /// Como fica para quem ainda não escolheu.
  final bool standard;
}

/// Um browser não tem resposta tátil: aí a opção nem aparece.
final hapticsSupportedProvider = Provider<bool>((_) => !kIsWeb);

/// As opções ligadas neste aparelho.
///
/// Começa com as de origem e repõe as guardadas logo a seguir, sem nunca
/// desfazer uma escolha feita entretanto.
class LivingHomeNotifier extends Notifier<Set<LivingHomeOption>> {
  bool _disposed = false;
  final _changed = <LivingHomeOption>{};

  @override
  Set<LivingHomeOption> build() {
    _disposed = false;
    _changed.clear();
    ref.onDispose(() => _disposed = true);
    Future<void>.microtask(_restore);
    return {
      for (final option in LivingHomeOption.values)
        if (option.standard) option,
    };
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      final restored = {
        for (final option in LivingHomeOption.values)
          if (_changed.contains(option)
              ? state.contains(option)
              : prefs.getBool(option.storageKey) ?? option.standard)
            option,
      };
      if (!setEquals(restored, state)) state = restored;
    } catch (_) {
      // Sem preferências disponíveis, ficam as de origem.
    }
  }

  /// Liga ou desliga [option] já e guarda a escolha neste aparelho.
  Future<void> set(LivingHomeOption option, {required bool enabled}) async {
    _changed.add(option);
    state = {
      for (final other in LivingHomeOption.values)
        if (other == option ? enabled : state.contains(other)) other,
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(option.storageKey, enabled);
    } catch (_) {
      // A escolha continua nesta sessão mesmo sem conseguir gravar.
    }
  }
}

final livingHomeProvider =
    NotifierProvider<LivingHomeNotifier, Set<LivingHomeOption>>(
      LivingHomeNotifier.new,
    );
