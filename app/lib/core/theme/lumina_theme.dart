import 'package:flutter/material.dart';

import 'lumina_tokens.dart';

/// Tema centralizado da Lumina (claro e escuro), fiel à Prancha Proposta 01
/// do ChatGPT e validado para contraste WCAG 2.2 AA.
class LuminaTheme {
  const LuminaTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = isDark ? _darkScheme : _lightScheme;

    final baseText =
        (isDark
                ? Typography.material2021().white
                : Typography.material2021().black)
            .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

    final textTheme = baseText.copyWith(
      headlineLarge: baseText.headlineLarge?.copyWith(
        fontWeight: FontWeight.w900,
        letterSpacing: -0.6,
      ),
      headlineMedium: baseText.headlineMedium?.copyWith(
        fontWeight: FontWeight.w900,
        letterSpacing: -0.4,
      ),
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
      ),
      titleMedium: baseText.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: baseText.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: baseText.bodyLarge?.copyWith(height: 1.4),
      bodyMedium: baseText.bodyMedium?.copyWith(height: 1.4),
      labelLarge: baseText.labelLarge?.copyWith(fontWeight: FontWeight.w700),
    );

    final borderColor = isDark
        ? LuminaTokens.escuroBorda
        : LuminaTokens.bordaSuave;
    final scaffoldBg = isDark
        ? LuminaTokens.escuroFundo
        : LuminaTokens.fundoLavanda;
    final cardBg = isDark
        ? LuminaTokens.escuroSuperficie
        : LuminaTokens.superficie;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: cardBg,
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
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: textTheme.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: const BorderSide(color: LuminaTokens.turquesa, width: 1.6),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: textTheme.labelLarge,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: const StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? LuminaTokens.escuroSuperficieSuave
            : LuminaTokens.superficie,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.md),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.md),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.md),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.md),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: const BorderSide(color: LuminaTokens.turquesa, width: 2),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return LuminaTokens.turquesa;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(LuminaTokens.noite),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: LuminaTokens.turquesa,
        linearTrackColor: isDark
            ? LuminaTokens.escuroSuperficieSuave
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
            ? LuminaTokens.escuroInfoFundo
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
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        indicatorColor: isDark
            ? LuminaTokens.escuroInfoFundo
            : LuminaTokens.mentaSuave,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: cardBg,
        indicatorColor: isDark
            ? LuminaTokens.escuroInfoFundo
            : LuminaTokens.mentaSuave,
        selectedIconTheme: IconThemeData(color: scheme.primary),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w800,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: LuminaTokens.noite,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.md),
        ),
      ),
    );
  }

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: LuminaTokens.azul,
    onPrimary: Colors.white,
    primaryContainer: LuminaTokens.infoFundo,
    onPrimaryContainer: LuminaTokens.noite,
    secondary: LuminaTokens.turquesa,
    onSecondary: LuminaTokens.azulPetroleo,
    secondaryContainer: LuminaTokens.mentaSuave,
    onSecondaryContainer: LuminaTokens.noite,
    tertiary: LuminaTokens.verdeProfundo,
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
    surfaceContainerHigh: LuminaTokens.fundoLavanda,
    surfaceContainerHighest: Color(0xFFE7EBF6),
    onSurfaceVariant: LuminaTokens.textoSecundario,
    outline: LuminaTokens.bordaSuave,
    outlineVariant: Color(0xFFE6EBF5),
    shadow: Color(0x1F102858),
    scrim: Color(0x66102858),
    inverseSurface: LuminaTokens.noite,
    onInverseSurface: Colors.white,
    inversePrimary: LuminaTokens.escuroPrimario,
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: LuminaTokens.escuroPrimario,
    onPrimary: LuminaTokens.escuroOnPrimario,
    primaryContainer: LuminaTokens.escuroInfoFundo,
    onPrimaryContainer: LuminaTokens.escuroInfoTexto,
    secondary: LuminaTokens.turquesa,
    onSecondary: LuminaTokens.noite,
    secondaryContainer: LuminaTokens.escuroMentaSuave,
    onSecondaryContainer: LuminaTokens.escuroSucessoTexto,
    tertiary: LuminaTokens.mel,
    onTertiary: LuminaTokens.noite,
    tertiaryContainer: LuminaTokens.escuroAvisoFundo,
    onTertiaryContainer: LuminaTokens.escuroAvisoTexto,
    error: LuminaTokens.escuroErroTexto,
    onError: Color(0xFF3E0B0E),
    errorContainer: LuminaTokens.escuroErroFundo,
    onErrorContainer: LuminaTokens.escuroErroTexto,
    surface: LuminaTokens.escuroSuperficie,
    onSurface: LuminaTokens.escuroTextoPrimario,
    surfaceContainerLowest: LuminaTokens.escuroFundo,
    surfaceContainerLow: LuminaTokens.escuroSuperficie,
    surfaceContainer: LuminaTokens.escuroSuperficieSuave,
    surfaceContainerHigh: Color(0xFF233968),
    surfaceContainerHighest: Color(0xFF2A4276),
    onSurfaceVariant: LuminaTokens.escuroTextoSecundario,
    outline: LuminaTokens.escuroBorda,
    outlineVariant: Color(0xFF223661),
    shadow: Colors.black,
    scrim: Colors.black87,
    inverseSurface: LuminaTokens.superficie,
    onInverseSurface: LuminaTokens.noite,
    inversePrimary: LuminaTokens.azul,
  );
}
