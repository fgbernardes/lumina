import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Chave onde fica guardada a escolha de tema neste aparelho.
const themeModeStorageKey = 'lumina_theme_mode';

/// Converte o valor guardado em [ThemeMode]; valores desconhecidos voltam ao sistema.
ThemeMode themeModeFromStorage(String? value) => switch (value) {
  'light' => ThemeMode.light,
  'dark' => ThemeMode.dark,
  _ => ThemeMode.system,
};

/// Valor guardado para cada [ThemeMode].
String themeModeToStorage(ThemeMode mode) => switch (mode) {
  ThemeMode.light => 'light',
  ThemeMode.dark => 'dark',
  ThemeMode.system => 'system',
};

/// Tema escolhido (claro, escuro ou sistema), guardado em [SharedPreferences].
///
/// Começa em [ThemeMode.system] e repõe a escolha guardada logo a seguir,
/// sem nunca desfazer uma escolha feita entretanto pelo utilizador.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  bool _disposed = false;
  bool _userChanged = false;

  @override
  ThemeMode build() {
    _disposed = false;
    _userChanged = false;
    ref.onDispose(() => _disposed = true);
    Future<void>.microtask(_restore);
    return ThemeMode.system;
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed || _userChanged) return;
      final restored = themeModeFromStorage(
        prefs.getString(themeModeStorageKey),
      );
      if (restored != state) state = restored;
    } catch (_) {
      // Sem preferências disponíveis, fica a predefinição do sistema.
    }
  }

  /// Aplica [mode] já e guarda a escolha neste aparelho.
  Future<void> setMode(ThemeMode mode) async {
    _userChanged = true;
    if (state != mode) state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(themeModeStorageKey, themeModeToStorage(mode));
    } catch (_) {
      // A escolha continua nesta sessão mesmo sem conseguir gravar.
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
