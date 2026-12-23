import 'package:flutter/material.dart';

import 'lumina_theme.dart';
import 'lumina_tokens.dart';

/// Fachada compatível com o tema centralizado [LuminaTheme].
class AppTheme {
  const AppTheme._();

  static const seed = LuminaTokens.turquesa;

  static ThemeData light() => LuminaTheme.light();
  static ThemeData dark() => LuminaTheme.dark();
}
