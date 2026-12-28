import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/core/theme/azul_lumina_tokens.dart';
import 'package:lumina/core/theme/color_theme_provider.dart';
import 'package:lumina/core/theme/lumina_palette.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/features/account/account_screen.dart';
import 'package:lumina/features/auth/auth_screen.dart';
import 'package:lumina/features/auth/reset_password_screen.dart';
import 'package:lumina/shared/widgets/lumina_focus_ring.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hardening_support.dart';
import 'source_scan.dart';

const _azul = LuminaColorTheme.azulLumina;
const _verde = LuminaColorTheme.verdeAgua;

/// Todas as paletas, com um nome para as mensagens de erro.
final _palettes = [
  for (final theme in LuminaColorTheme.values) ...[
    ('${theme.name} claro', theme.light),
    ('${theme.name} escuro', theme.dark),
  ],
];

void _expectColors(Map<String, (Color, String)> colors) {
  for (final MapEntry(:key, value: (color, hex)) in colors.entries) {
    expect(hexColor(color), hex, reason: key);
    expect(color.a, 1, reason: key);
  }
}

ThemeData _themeOf(WidgetTester tester, Type type) =>
    Theme.of(tester.element(find.byType(type)));

LuminaPalette _paletteOf(WidgetTester tester, Type type) =>
    tester.element(find.byType(type)).palette;

void main() {
  setUpAll(loadLuminaFonts);

  group('tokens', () {
    test('Azul Lumina claro tem os valores dos Tokens 1.0', () {
      final p = _azul.light;
      _expectColors({
        'background': (p.background, '#F7F5EF'),
        'surface': (p.surface, '#FFFFFF'),
        'card': (p.card, '#FFFFFF'),
        'border': (p.border, '#717E97'),
        'text': (p.scheme.onSurface, '#102858'),
        'secondary': (p.scheme.onSurfaceVariant, '#516182'),
        'primary': (p.scheme.primary, '#092B91'),
        'onPrimary': (p.scheme.onPrimary, '#FFFFFF'),
        'success': (p.success.foreground, '#116745'),
        'warning': (p.warning.foreground, '#794300'),
        'error': (p.scheme.error, '#A02038'),
        'onError': (p.scheme.onError, '#FFFFFF'),
        'info': (p.info.foreground, '#092B91'),
        'disabled': (p.disabled, '#D2D4D7'),
        'onDisabled': (p.onDisabled, '#435579'),
        'focus': (p.focus, '#416EFA'),
        'tint': (p.tint, '#DEE2F1'),
        'onAccent': (p.onAmber, '#102858'),
        'brand': (AzulLumina.brand, '#416EFA'),
        'amber': (p.amber, '#FFD089'),
        'lavender': (AzulLumina.lavanda, '#B9A5E8'),
        'coral': (AzulLumina.coral, '#FF806E'),
        'track': (p.track, '#CFD7F1'),
        'bedroom': (p.zones.bedroom, '#E6DDF8'),
        'bath': (p.zones.bath, '#BEECE6'),
        'living': (p.zones.living, '#FFE3B5'),
        'kitchen': (p.zones.kitchen, '#C7F8F1'),
      });
    });

    test('Azul Lumina escuro tem os valores dos Tokens 1.0', () {
      final p = _azul.dark;
      _expectColors({
        'background': (p.background, '#102858'),
        'surface': (p.surface, '#1E3461'),
        'card': (p.card, '#273C67'),
        'border': (p.border, '#848EA4'),
        'text': (p.scheme.onSurface, '#F7F5EF'),
        'secondary': (p.scheme.onSurfaceVariant, '#ADB3BF'),
        'primary': (p.scheme.primary, '#95ACF5'),
        'onPrimary': (p.scheme.onPrimary, '#102858'),
        'success': (p.success.foreground, '#82E7AE'),
        'warning': (p.warning.foreground, '#FFB86B'),
        'error': (p.scheme.error, '#FF9B9F'),
        'onError': (p.scheme.onError, '#102858'),
        'info': (p.info.foreground, '#95ACF5'),
        'disabled': (p.disabled, '#3A4D73'),
        'onDisabled': (p.onDisabled, '#C4C8CE'),
        'focus': (p.focus, '#B9A5E8'),
        'tint': (p.tint, '#1E3C85'),
        'onAccent': (p.onAmber, '#102858'),
        'brand': (AzulLuminaEscuro.brand, '#95ACF5'),
        'onBrand': (AzulLuminaEscuro.onBrand, '#102858'),
        'amber': (p.amber, '#FFD089'),
        'track': (p.track, '#0E2966'),
        'bedroom': (p.zones.bedroom, '#E6DDF8'),
        'bath': (p.zones.bath, '#BEECE6'),
        'living': (p.zones.living, '#FFE3B5'),
        'kitchen': (p.zones.kitchen, '#C7F8F1'),
      });
    });

    test('Verde-água mantém os valores de sempre', () {
      final light = _verde.light;
      final dark = _verde.dark;
      _expectColors({
        'fundo': (light.background, '#F7F5EF'),
        'cartão': (light.card, '#FFFFFF'),
        'contorno': (light.border, '#647A7B'),
        'texto': (light.scheme.onSurface, '#263D42'),
        'secundário': (light.scheme.onSurfaceVariant, '#4A5D62'),
        'ação': (light.scheme.primary, '#00796B'),
        'marca': (light.scheme.secondary, '#00BFA6'),
        'escolhido': (light.tint, '#E2F6F1'),
        'foco': (light.focus, '#00796B'),
        'trilho': (light.track, '#CBDAD7'),
        'âmbar': (light.amber, '#FFB86B'),
        'escuro: fundo': (dark.background, '#263D42'),
        'escuro: superfície': (dark.surface, '#1E3237'),
        'escuro: cartão': (dark.card, '#1B2E33'),
        'escuro: contorno': (dark.border, '#9FB5B3'),
        'escuro: texto': (dark.scheme.onSurface, '#F7F5EF'),
        'escuro: ação': (dark.scheme.primary, '#00BFA6'),
        'escuro: botão': (dark.button, '#00796B'),
        'escuro: escolhido': (dark.tint, '#1D4441'),
        'escuro: foco': (dark.focus, '#B9A5E8'),
        'escuro: trilho': (dark.track, '#16272B'),
        'escuro: quarto': (dark.zones.bedroom, '#2D2B42'),
      });
    });
  });

  group('contraste WCAG 2.2 AA', () {
    for (final (name, p) in _palettes) {
      test('$name: texto a 4,5:1', () {
        final c = p.scheme;
        final pairs = <String, (Color, Color)>{
          for (final (where, back) in [
            ('fundo', p.background),
            ('superfície', p.surface),
            ('cartão', p.card),
            ('ficha', p.surfaceSoft),
            ('zona recuada', p.inset),
            ('escolhido', p.tint),
            ('caixa de dados', c.surfaceContainerHighest),
          ]) ...{
            'texto sobre $where': (c.onSurface, back),
            'secundário sobre $where': (c.onSurfaceVariant, back),
          },
          for (final (where, back) in [
            ('fundo', p.background),
            ('cartão', p.card),
            ('escolhido', p.tint),
          ])
            'ação sobre $where': (c.primary, back),
          'erro sobre cartão': (c.error, p.card),
          'erro sobre fundo': (c.error, p.background),
          'botão': (p.onButton, p.button),
          'botão desativado': (p.onDisabled, p.disabled),
          'aviso flutuante': (p.onSnackBar, p.snackBar),
          'ação do aviso': (p.snackBarAction, p.snackBar),
          'pontos': (p.onAmber, p.amber),
          'pontos, brilho': (p.onAmber, p.amberShine),
          'sucesso': (p.success.foreground, p.success.background),
          'atenção': (p.warning.foreground, p.warning.background),
          'erro': (p.error.foreground, p.error.background),
          'informação': (p.info.foreground, p.info.background),
          'neutro': (p.neutral.foreground, p.neutral.background),
          'onPrimary': (c.onPrimary, c.primary),
          'onPrimaryContainer': (c.onPrimaryContainer, c.primaryContainer),
          'onSecondary': (c.onSecondary, c.secondary),
          'onSecondaryContainer': (
            c.onSecondaryContainer,
            c.secondaryContainer,
          ),
          'onTertiary': (c.onTertiary, c.tertiary),
          'onTertiaryContainer': (c.onTertiaryContainer, c.tertiaryContainer),
          'onError': (c.onError, c.error),
          'onErrorContainer': (c.onErrorContainer, c.errorContainer),
          'onInverseSurface': (c.onInverseSurface, c.inverseSurface),
        };
        for (final MapEntry(:key, value: (front, back)) in pairs.entries) {
          expect(
            contrastRatio(front, back),
            greaterThanOrEqualTo(4.5),
            reason: '$key: ${hexColor(front)} sobre ${hexColor(back)}',
          );
        }
      });

      test('$name: comandos e foco a 3:1', () {
        final pairs = <String, (Color, Color)>{
          for (final (where, back) in [
            ('fundo', p.background),
            ('superfície', p.surface),
            ('cartão', p.card),
          ]) ...{
            'contorno sobre $where': (p.border, back),
            'foco sobre $where': (p.focus, back),
          },
          'progresso': (p.progress, p.track),
          'ícone do menu': (p.navIcon, p.navBackground),
          'ícone do menu escolhido': (p.navSelectedIcon, p.navIndicator),
        };
        for (final MapEntry(:key, value: (front, back)) in pairs.entries) {
          expect(
            contrastRatio(front, back),
            greaterThanOrEqualTo(3),
            reason: '$key: ${hexColor(front)} sobre ${hexColor(back)}',
          );
        }
      });
    }

    test('a Íris nunca é fundo de texto no modo claro', () {
      final p = _azul.light;
      final c = p.scheme;
      for (final back in [
        c.primary, c.primaryContainer, c.secondary, c.secondaryContainer,
        c.tertiary, c.tertiaryContainer, c.surface, c.inverseSurface, //
        p.button, p.tint, p.surfaceSoft, p.navIndicator, p.snackBar, p.amber,
        p.success.background, p.warning.background, p.error.background,
        p.info.background, p.neutral.background, //
        for (final kind in ZoneKind.values) p.zones.of(kind),
      ]) {
        expect(back, isNot(AzulLumina.iris));
      }
    });
  });

  group('escolha guardada', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Future<void> settle() async {
      for (var i = 0; i < 3; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    test('sem escolha a app abre em Azul Lumina', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(colorThemeProvider), _azul);
      await settle();
      expect(container.read(colorThemeProvider), _azul);
      expect(LuminaTheme.light().colorScheme, _azul.light.scheme);
      expect(LuminaTheme.dark().colorScheme, _azul.dark.scheme);
    });

    test('guarda a escolha e repõe-na ao arrancar', () async {
      final first = ProviderContainer();
      addTearDown(first.dispose);
      await first.read(colorThemeProvider.notifier).setTheme(_verde);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(colorThemeStorageKey), 'verde_agua');

      final second = ProviderContainer();
      addTearDown(second.dispose);
      second.read(colorThemeProvider);
      await settle();
      expect(second.read(colorThemeProvider), _verde);
    });

    test('uma escolha feita antes da reposição não é desfeita', () async {
      SharedPreferences.setMockInitialValues({
        colorThemeStorageKey: _verde.key,
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(colorThemeProvider.notifier).setTheme(_azul);
      await settle();
      expect(container.read(colorThemeProvider), _azul);
    });

    test('um valor desconhecido volta ao tema de origem', () {
      expect(colorThemeFromStorage('roxo'), LuminaColorTheme.standard);
      expect(colorThemeFromStorage(null), LuminaColorTheme.standard);
      for (final theme in LuminaColorTheme.values) {
        expect(colorThemeFromStorage(theme.key), theme);
      }
    });
  });

  group('na app', () {
    testWidgets('a Conta muda o tema de cor sem mexer no modo', (tester) async {
      await openLumina(
        tester,
        AuditHousehold(),
        mode: ThemeMode.dark,
        route: AppRoutes.account,
      );
      expect(_paletteOf(tester, AccountScreen), same(_azul.dark));
      expect(find.text('Tema de cor'), findsOneWidget);

      for (final (theme, label) in [
        (_verde, 'Verde-água'),
        (_azul, 'Azul Lumina'),
      ]) {
        final option = await reveal(tester, 'account-color-${theme.key}');
        expect(
          find.descendant(of: option, matching: find.text(label)),
          findsOneWidget,
        );
        expect(tester.getSize(option).height, greaterThanOrEqualTo(48));
        await tester.tap(option);
        await tester.pumpAndSettle();
        expect(_paletteOf(tester, AccountScreen), same(theme.dark));
        expect(
          _themeOf(tester, AccountScreen).scaffoldBackgroundColor,
          theme.dark.background,
        );
        // O escolhido vê-se por um visto, não só pela cor.
        expect(
          find.descendant(
            of: option,
            matching: find.byIcon(Icons.check_rounded),
          ),
          findsOneWidget,
        );
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(colorThemeStorageKey), theme.key);
      }
    });

    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('a entrada é sempre Azul Lumina (${mode.name})', (
        tester,
      ) async {
        final blue = mode == ThemeMode.dark ? _azul.dark : _azul.light;
        final home = AuditHousehold()..auth.signedIn = false;
        final container = await openLumina(
          tester,
          home,
          mode: mode,
          colorTheme: _verde,
          route: AppRoutes.auth,
        );
        // A escolha continua a ser o Verde-água: só a entrada não a segue.
        expect(container.read(colorThemeProvider), _verde);
        expect(_paletteOf(tester, AuthScreen), same(blue));
        expect(
          _themeOf(tester, AuthScreen).scaffoldBackgroundColor,
          blue.background,
        );

        // O foco por teclado é desenhado fora do ecrã, por cima de tudo.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final rings = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((paint) => paint.painter)
            .whereType<FocusRingPainter>();
        expect(rings.single.target.value?.palette, same(blue));

        // O diálogo de recuperar a palavra-passe também.
        await tapKey(tester, 'auth-forgot');
        expect(_paletteOf(tester, AlertDialog), same(blue));
      });
    }

    testWidgets('a palavra-passe nova é sempre Azul Lumina', (tester) async {
      await openLumina(
        tester,
        AuditHousehold(),
        colorTheme: _verde,
        route: AppRoutes.resetPassword,
      );
      expect(_paletteOf(tester, ResetPasswordScreen), same(_azul.light));
    });

    for (final theme in LuminaColorTheme.values) {
      testWidgets('o editor dos espaços segue o tema (${theme.name})', (
        tester,
      ) async {
        await openLumina(
          tester,
          AuditHousehold(),
          colorTheme: theme,
          route: AppRoutes.customizeZone('z-k'),
        );
        final chips = tester.widgetList<ChoiceChip>(find.byType(ChoiceChip));
        final selected = chips.where((chip) => chip.selected);
        expect(selected, isNotEmpty);
        for (final chip in selected) {
          expect(chip.selectedColor, theme.light.tint);
          expect(chip.side?.color, theme.light.scheme.primary);
          expect(chip.checkmarkColor, theme.light.scheme.primary);
        }
      });
    }
  });

  test('os ecrãs pedem as cores ao tema e não aos tokens fixos', () {
    // Só medidas e fontes, que são iguais em todos os temas.
    const shared = {
      'fontDisplay', 'fontBody', 'touchMin', 'focusWidth', 'railBreakpoint', //
      'railWidth', 'compactBreakpoint', 'contentMaxWidth', 'readingMaxWidth',
    };
    // Desenhos: móveis, plantas, pedras, chãos, avatares e a mascote.
    const drawings = {
      'lib/core/theme/lumina_tokens.dart',
      'lib/core/theme/verde_agua_palette.dart',
      'lib/features/floorplan/daylight.dart',
      'lib/features/floorplan/zone_floor.dart',
      'lib/features/floorplan/decoration/decor_items_paint.dart',
      'lib/features/floorplan/decoration/decor_objects.dart',
      'lib/features/floorplan/decoration/decor_pebbles.dart',
      'lib/features/floorplan/decoration/decor_pen.dart',
      'lib/features/floorplan/decoration/decor_plants_paint.dart',
      'lib/features/floorplan/decoration/decor_surfaces.dart',
      'lib/shared/widgets/lumina_illustrations.dart',
    };
    final found = <String>[];
    for (final (:path, :source) in libSources()) {
      if (drawings.contains(path) || path.contains('/avatar')) continue;
      final code = scanDart(source).code;
      for (final use in RegExp(r'LuminaTokens\.(\w+)').allMatches(code)) {
        if (shared.contains(use[1])) continue;
        found.add('$path:${lineAt(source, use.start)}: ${use[1]}');
      }
    }
    // A mascote de reserva, quando a imagem não abre, é um desenho.
    expect(found, [
      matches(r'lumina_widgets\.dart:\d+: ambar$'),
      matches(r'lumina_widgets\.dart:\d+: onAccent$'),
    ]);
  });
}
