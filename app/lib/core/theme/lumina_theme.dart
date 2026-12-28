import 'package:flutter/material.dart';

import 'lumina_tokens.dart';

/// Tema centralizado da Lumina 1.0 (claro e escuro), alinhado com a
/// paleta oficial fechada a 26/12/2026, fontes locais Nunito e Inter, e WCAG 2.2 AA.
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

    final primaryBtnBg = LuminaTokens.verdeProfundo;
    final primaryBtnFg = isDark ? LuminaTokens.marfim : Colors.white;
    final primaryBtnSide = isDark
        ? const BorderSide(color: LuminaTokens.marfim, width: 1.5)
        : BorderSide.none;
    // Um botão desativado não leva o contorno vivo: parecia pronto a usar.
    final primaryBtnSides = WidgetStateProperty.resolveWith<BorderSide?>(
      (states) => states.contains(WidgetState.disabled)
          ? BorderSide(color: borderColor)
          : primaryBtnSide,
    );

    // Janelas por cima do ecrã (diálogos, calendário, menus e folhas): fundo do
    // cartão, para o texto manter 4,5:1, e contorno forte, para se ver onde
    // acabam também no modo escuro.
    final overlaySide = BorderSide(color: fieldBorderColor, width: 1.2);
    final overlayShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(LuminaRadius.lg),
      side: overlaySide,
    );
    final menuStyle = MenuStyle(
      backgroundColor: WidgetStatePropertyAll(cardBg),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.md),
          side: overlaySide,
        ),
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: LuminaTokens.fontBody,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      visualDensity: VisualDensity.standard,
      // Na Web em computador o Flutter encolhe os alvos para 40 dp.
      materialTapTargetSize: MaterialTapTargetSize.padded,
      // Uma lista pendente desativada continua a ser informação para ler.
      disabledColor: scheme.onSurfaceVariant,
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
          backgroundColor: primaryBtnBg,
          foregroundColor: primaryBtnFg,
          disabledBackgroundColor: disabledBg,
          disabledForegroundColor: disabledFg,
          minimumSize: const Size(LuminaTokens.touchMin, LuminaTokens.touchMin),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LuminaRadius.button),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          textStyle: textTheme.labelLarge,
        ).copyWith(side: primaryBtnSides),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryBtnBg,
          foregroundColor: primaryBtnFg,
          disabledBackgroundColor: disabledBg,
          disabledForegroundColor: disabledFg,
          minimumSize: const Size(LuminaTokens.touchMin, LuminaTokens.touchMin),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LuminaRadius.button),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          textStyle: textTheme.labelLarge,
        ).copyWith(side: primaryBtnSides),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style:
            OutlinedButton.styleFrom(
              foregroundColor: scheme.onSurface,
              minimumSize: const Size(
                LuminaTokens.touchMin,
                LuminaTokens.touchMin,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LuminaRadius.button),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              textStyle: textTheme.labelLarge,
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? BorderSide(color: borderColor, width: 1.5)
                    : BorderSide(color: fieldBorderColor, width: 1.5),
              ),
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
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return isDark
                  ? LuminaTokens.escuroMentaSuave
                  : LuminaTokens.mentaSuave;
            }
            return Colors.transparent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return isDark ? LuminaTokens.marfim : LuminaTokens.azulPetroleo;
            }
            return scheme.onSurface;
          }),
          side: WidgetStatePropertyAll(
            BorderSide(color: fieldBorderColor, width: 1.5),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(LuminaRadius.button),
            ),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        barrierColor: scheme.scrim,
        shape: overlayShape,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: LuminaSpacing.md,
          vertical: LuminaSpacing.lg,
        ),
        iconColor: scheme.primary,
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardBg,
        modalBackgroundColor: cardBg,
        modalBarrierColor: scheme.scrim,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: fieldBorderColor,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(LuminaRadius.lg),
          ),
          side: overlaySide,
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        shape: overlayShape,
        headerForegroundColor: scheme.onSurface,
        headerHeadlineStyle: textTheme.headlineSmall,
        headerHelpStyle: textTheme.labelMedium,
        weekdayStyle: textTheme.labelMedium,
        dayStyle: textTheme.bodyMedium,
        yearStyle: textTheme.bodyMedium,
        subHeaderForegroundColor: scheme.onSurface,
        // Com 16 lia-se «dezembro de 20...» num ecrã de 320 dp.
        toggleButtonTextStyle: textTheme.titleSmall?.copyWith(fontSize: 15),
        dividerColor: borderColor,
        todayBorder: BorderSide(color: scheme.primary, width: 1.5),
      ),
      menuTheme: MenuThemeData(style: menuStyle),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: textTheme.bodyMedium,
        menuStyle: menuStyle,
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return borderColor;
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : fieldBorderColor;
        }),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return borderColor;
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : fieldBorderColor;
        }),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(LuminaRadius.sm),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(fieldBorderColor),
        radius: const Radius.circular(LuminaRadius.pill),
      ),
      popupMenuTheme: PopupMenuThemeData(
        position: PopupMenuPosition.under,
        color: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: isDark
            ? Colors.black.withValues(alpha: 0.55)
            : const Color(0x33263D42),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.md),
          side: overlaySide,
        ),
        textStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primaryBtnBg,
        foregroundColor: primaryBtnFg,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        disabledElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.button),
          side: primaryBtnSide,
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
        // Num telemóvel estreito a explicação do erro não cabe numa linha.
        errorMaxLines: 8,
        helperMaxLines: 8,
        helperStyle: textTheme.bodySmall,
        counterStyle: textTheme.bodySmall,
        errorStyle: textTheme.bodySmall?.copyWith(color: scheme.error),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.field),
          borderSide: BorderSide(color: fieldBorderColor, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.field),
          borderSide: BorderSide(color: fieldBorderColor, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.field),
          borderSide: BorderSide(color: borderColor, width: 1.5),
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
            return scheme.primary;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(scheme.onPrimary),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: isDark
            ? LuminaTokens.progressoPreenchimentoEscuro
            : LuminaTokens.progressoPreenchimentoClaro,
        linearTrackColor: isDark
            ? LuminaTokens.escuroTrilho
            : LuminaTokens.trilhoProgresso,
        linearMinHeight: 10,
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: overlaySide,
        deleteIconColor: scheme.onSurface,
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
        indicatorColor: scheme.primary,
        indicatorSize: TabBarIndicatorSize.label,
        // Linha baixa: com a letra a 200% o nome ainda cabe na altura da barra.
        labelStyle: textTheme.labelLarge?.copyWith(height: 1.2),
        unselectedLabelStyle: textTheme.labelLarge?.copyWith(height: 1.2),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark
            ? LuminaTokens.escuroSuperficie
            : LuminaTokens.marfim,
        surfaceTintColor: Colors.transparent,
        indicatorColor: isDark
            ? LuminaTokens.escuroMentaSuave
            : LuminaTokens.verdeProfundo,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          if (isDark) {
            return IconThemeData(
              color: selected ? LuminaTokens.turquesa : scheme.onSurfaceVariant,
            );
          }
          return IconThemeData(
            color: selected ? LuminaTokens.marfim : LuminaTokens.azulPetroleo,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected
                ? (isDark ? LuminaTokens.turquesa : LuminaTokens.verdeProfundo)
                : scheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: isDark
            ? LuminaTokens.escuroSuperficie
            : LuminaTokens.marfim,
        indicatorColor: isDark
            ? LuminaTokens.escuroMentaSuave
            : LuminaTokens.verdeProfundo,
        selectedIconTheme: IconThemeData(
          color: isDark ? LuminaTokens.turquesa : LuminaTokens.marfim,
        ),
        unselectedIconTheme: IconThemeData(
          color: isDark ? scheme.onSurfaceVariant : LuminaTokens.azulPetroleo,
        ),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: isDark ? LuminaTokens.turquesa : LuminaTokens.verdeProfundo,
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
        backgroundColor: isDark
            ? LuminaTokens.escuroCartao
            : LuminaTokens.azulPetroleo,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: LuminaTokens.marfim,
        ),
        actionTextColor: LuminaTokens.turquesa,
        closeIconColor: LuminaTokens.marfim,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.md),
          side: isDark ? overlaySide : BorderSide.none,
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
    tertiary: LuminaTokens.lavanda,
    onTertiary: LuminaTokens.azulPetroleo,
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
    onInverseSurface: LuminaTokens.marfim,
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
    onTertiary: LuminaTokens.azulPetroleo,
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
    scrim: Colors.black54,
    inverseSurface: LuminaTokens.marfim,
    onInverseSurface: LuminaTokens.azulPetroleo,
    inversePrimary: LuminaTokens.verdeProfundo,
  );
}
