import 'package:flutter/material.dart';

import 'lumina_tokens.dart';

/// Tema centralizado da Lumina 1.0 (claro e escuro), alinhado com o
/// Kit Visual 1.0 (tokens.json), fontes locais Nunito e Inter, e WCAG 2.2 AA.
class LuminaTheme {
  const LuminaTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = isDark ? _darkScheme : _lightScheme;

    const displayStyle = TextStyle(
      fontFamily: LuminaTokens.fontDisplay,
      fontWeight: FontWeight.w700,
    );
    const bodyStyle = TextStyle(
      fontFamily: LuminaTokens.fontBody,
      fontWeight: FontWeight.w400,
    );
    const buttonStyle = TextStyle(
      fontFamily: LuminaTokens.fontBody,
      fontWeight: FontWeight.w700,
    );

    final textTheme = TextTheme(
      displayLarge: displayStyle.copyWith(
        fontSize: 36,
        height: 44 / 36,
        color: scheme.onSurface,
      ),
      displayMedium: displayStyle.copyWith(
        fontSize: 32,
        height: 40 / 32,
        color: scheme.onSurface,
      ),
      headlineLarge: displayStyle.copyWith(
        fontSize: 32,
        height: 40 / 32,
        color: scheme.onSurface,
      ),
      headlineMedium: displayStyle.copyWith(
        fontSize: 28,
        height: 36 / 28,
        color: scheme.onSurface,
      ),
      headlineSmall: displayStyle.copyWith(
        fontSize: 24,
        height: 32 / 24,
        color: scheme.onSurface,
      ),
      titleLarge: displayStyle.copyWith(
        fontSize: 22,
        height: 28 / 22,
        color: scheme.onSurface,
      ),
      titleMedium: displayStyle.copyWith(
        fontSize: 18,
        height: 24 / 18,
        color: scheme.onSurface,
      ),
      titleSmall: displayStyle.copyWith(
        fontSize: 16,
        height: 22 / 16,
        color: scheme.onSurface,
      ),
      bodyLarge: bodyStyle.copyWith(
        fontSize: 16,
        height: 24 / 16,
        color: scheme.onSurface,
      ),
      bodyMedium: bodyStyle.copyWith(
        fontSize: 16,
        height: 24 / 16,
        color: scheme.onSurface,
      ),
      bodySmall: bodyStyle.copyWith(
        fontSize: 14,
        height: 20 / 14,
        color: scheme.onSurfaceVariant,
      ),
      labelLarge: buttonStyle.copyWith(
        fontSize: 16,
        height: 24 / 16,
        color: scheme.onSurface,
      ),
      labelMedium: buttonStyle.copyWith(
        fontSize: 14,
        height: 20 / 14,
        color: scheme.onSurface,
      ),
      labelSmall: bodyStyle.copyWith(
        fontSize: 12,
        height: 16 / 12,
        color: scheme.onSurfaceVariant,
      ),
    );

    final borderColor = isDark
        ? LuminaTokens.escuroBordaSuave
        : LuminaTokens.bordaSuave;
    final fieldBorderColor = isDark
        ? LuminaTokens.escuroBorda
        : LuminaTokens.borda;
    final focusColor = isDark
        ? LuminaTokens.focoEscuro
        : LuminaTokens.focoClaro;
    final scaffoldBg = isDark
        ? LuminaTokens.escuroFundo
        : LuminaTokens.fundoClaro;
    final cardBg = isDark ? LuminaTokens.escuroCartao : LuminaTokens.superficie;
    final disabledBg = isDark
        ? LuminaTokens.escuroDesativado
        : LuminaTokens.desativado;
    final disabledFg = isDark
        ? LuminaTokens.escuroSobreDesativado
        : LuminaTokens.sobreDesativado;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: LuminaTokens.fontBody,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: isDark
            ? LuminaTokens.escuroSuperficie
            : LuminaTokens.superficie,
        foregroundColor: scheme.onSurface,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardBg,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.lg),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: disabledBg,
          disabledForegroundColor: disabledFg,
          minimumSize: const Size(LuminaTokens.touchMin, LuminaTokens.touchMin),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LuminaRadius.button),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          textStyle: textTheme.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: disabledBg,
          disabledForegroundColor: disabledFg,
          minimumSize: const Size(LuminaTokens.touchMin, LuminaTokens.touchMin),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LuminaRadius.button),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: const Size(LuminaTokens.touchMin, LuminaTokens.touchMin),
          side: BorderSide(color: fieldBorderColor, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LuminaRadius.button),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size(LuminaTokens.touchMin, LuminaTokens.touchMin),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(LuminaTokens.touchMin, LuminaTokens.touchMin),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(LuminaTokens.touchMin, LuminaTokens.touchMin),
          ),
          textStyle: WidgetStatePropertyAll(textTheme.labelMedium),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(LuminaRadius.button),
            ),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: isDark ? 0 : 2,
        focusElevation: isDark ? 0 : 3,
        hoverElevation: isDark ? 0 : 3,
        highlightElevation: isDark ? 0 : 1,
        disabledElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.button),
          side: isDark
              ? const BorderSide(color: LuminaTokens.escuroBorda, width: 1)
              : BorderSide.none,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? LuminaTokens.escuroSuperficie
            : LuminaTokens.superficie,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
        floatingLabelStyle: textTheme.bodySmall?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.field),
          borderSide: BorderSide(color: fieldBorderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.field),
          borderSide: BorderSide(color: fieldBorderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.field),
          borderSide: BorderSide(
            color: focusColor,
            width: LuminaTokens.focusWidth,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.field),
          borderSide: BorderSide(color: scheme.error, width: 1.8),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.field),
          borderSide: BorderSide(
            color: scheme.error,
            width: LuminaTokens.focusWidth,
          ),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: fieldBorderColor, width: 2),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return LuminaTokens.turquesa;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(LuminaTokens.onAccent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: LuminaTokens.turquesa,
        linearTrackColor: isDark
            ? LuminaTokens.escuroTrilho
            : LuminaTokens.trilhoProgresso,
        linearMinHeight: 10,
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: borderColor),
        backgroundColor: isDark
            ? LuminaTokens.escuroSuperficieSuave
            : LuminaTokens.superficieSuave,
        selectedColor: isDark
            ? LuminaTokens.escuroMentaSuave
            : LuminaTokens.mentaSuave,
        labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: LuminaTokens.turquesa,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: textTheme.labelLarge,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark
            ? LuminaTokens.escuroSuperficie
            : LuminaTokens.superficie,
        surfaceTintColor: Colors.transparent,
        indicatorColor: isDark
            ? LuminaTokens.escuroMentaSuave
            : LuminaTokens.mentaSuave,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: isDark
            ? LuminaTokens.escuroSuperficie
            : LuminaTokens.superficie,
        indicatorColor: isDark
            ? LuminaTokens.escuroMentaSuave
            : LuminaTokens.mentaSuave,
        selectedIconTheme: IconThemeData(color: scheme.primary),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w400,
        ),
      ),
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: LuminaTokens.azulPetroleo,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.md),
        ),
      ),
    );
  }

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: LuminaTokens.verdeProfundo,
    onPrimary: Colors.white,
    primaryContainer: LuminaTokens.mentaSuave,
    onPrimaryContainer: LuminaTokens.onAccent,
    secondary: LuminaTokens.turquesa,
    onSecondary: LuminaTokens.onAccent,
    secondaryContainer: LuminaTokens.mentaSuave,
    onSecondaryContainer: LuminaTokens.azulPetroleo,
    tertiary: LuminaTokens.infoTexto,
    onTertiary: Colors.white,
    tertiaryContainer: LuminaTokens.avisoFundo,
    onTertiaryContainer: LuminaTokens.avisoTexto,
    error: LuminaTokens.erroTexto,
    onError: Colors.white,
    errorContainer: LuminaTokens.erroFundo,
    onErrorContainer: LuminaTokens.erroTexto,
    surface: LuminaTokens.superficie,
    onSurface: LuminaTokens.textoPrimario,
    surfaceContainerLowest: LuminaTokens.superficie,
    surfaceContainerLow: LuminaTokens.marfim,
    surfaceContainer: LuminaTokens.superficieSuave,
    surfaceContainerHigh: LuminaTokens.mentaSuave,
    surfaceContainerHighest: LuminaTokens.desativado,
    onSurfaceVariant: LuminaTokens.textoSecundario,
    outline: LuminaTokens.borda,
    outlineVariant: LuminaTokens.bordaSuave,
    shadow: Color(0x14263D42),
    scrim: Color(0x66263D42),
    inverseSurface: LuminaTokens.azulPetroleo,
    onInverseSurface: Colors.white,
    inversePrimary: LuminaTokens.escuroPrimario,
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: LuminaTokens.escuroPrimario,
    onPrimary: LuminaTokens.escuroOnPrimario,
    primaryContainer: LuminaTokens.escuroMentaSuave,
    onPrimaryContainer: LuminaTokens.escuroTextoPrimario,
    secondary: LuminaTokens.turquesa,
    onSecondary: LuminaTokens.onAccent,
    secondaryContainer: LuminaTokens.escuroMentaSuave,
    onSecondaryContainer: LuminaTokens.escuroSucessoTexto,
    tertiary: LuminaTokens.ambar,
    onTertiary: LuminaTokens.onAccent,
    tertiaryContainer: LuminaTokens.escuroAvisoFundo,
    onTertiaryContainer: LuminaTokens.escuroAvisoTexto,
    error: LuminaTokens.escuroErroTexto,
    onError: LuminaTokens.onAccent,
    errorContainer: LuminaTokens.escuroErroFundo,
    onErrorContainer: LuminaTokens.escuroErroTexto,
    surface: LuminaTokens.escuroCartao,
    onSurface: LuminaTokens.escuroTextoPrimario,
    surfaceContainerLowest: LuminaTokens.escuroFundo,
    surfaceContainerLow: LuminaTokens.escuroSuperficie,
    surfaceContainer: LuminaTokens.escuroCartao,
    surfaceContainerHigh: LuminaTokens.escuroSuperficieSuave,
    surfaceContainerHighest: LuminaTokens.escuroDesativado,
    onSurfaceVariant: LuminaTokens.escuroTextoSecundario,
    outline: LuminaTokens.escuroBorda,
    outlineVariant: LuminaTokens.escuroBordaSuave,
    shadow: Colors.black,
    scrim: Colors.black87,
    inverseSurface: LuminaTokens.superficie,
    onInverseSurface: LuminaTokens.azulPetroleo,
    inversePrimary: LuminaTokens.verdeProfundo,
  );
}
