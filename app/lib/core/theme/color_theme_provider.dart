import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'lumina_palette.dart';

/// Chave onde fica guardado o tema de cor neste aparelho.
const colorThemeStorageKey = 'lumina_color_theme';

/// Converte o valor guardado; um valor desconhecido volta ao tema de origem.
LuminaColorTheme colorThemeFromStorage(String? value) =>
    LuminaColorTheme.values.firstWhere(
      (theme) => theme.key == value,
      orElse: () => LuminaColorTheme.standard,
    );

/// Tema de cor escolhido (ADR-064), guardado em [SharedPreferences].
///
/// Começa no tema de origem e repõe a escolha guardada logo a seguir, sem nunca
/// desfazer uma escolha feita entretanto pelo utilizador.
class ColorThemeNotifier extends Notifier<LuminaColorTheme> {
  bool _disposed = false;
  bool _userChanged = false;

  @override
  LuminaColorTheme build() {
    _disposed = false;
    _userChanged = false;
    ref.onDispose(() => _disposed = true);
    Future<void>.microtask(_restore);
    return LuminaColorTheme.standard;
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed || _userChanged) return;
      final restored = colorThemeFromStorage(
        prefs.getString(colorThemeStorageKey),
      );
      if (restored != state) state = restored;
    } catch (_) {
      // Sem preferências disponíveis, fica o tema de origem.
    }
  }

  /// Aplica [theme] já e guarda a escolha neste aparelho.
  Future<void> setTheme(LuminaColorTheme theme) async {
    _userChanged = true;
    if (state != theme) state = theme;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(colorThemeStorageKey, theme.key);
    } catch (_) {
      // A escolha continua nesta sessão mesmo sem conseguir gravar.
    }
  }
}

final colorThemeProvider =
    NotifierProvider<ColorThemeNotifier, LuminaColorTheme>(
      ColorThemeNotifier.new,
    );
