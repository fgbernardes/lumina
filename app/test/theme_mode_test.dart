import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/core/theme/lumina_widgets.dart';
import 'package:lumina/core/theme/theme_mode_provider.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/features/account/account_screen.dart';
import 'package:lumina/features/auth/auth_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const _delegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

/// App de teste que segue o tema escolhido, tal como a [LuminaApp].
Widget _themedApp(Widget home, {FakeAuth? auth, FakeAccount? account}) =>
    scoped(
      Consumer(
        builder: (context, ref, _) => MaterialApp(
          theme: LuminaTheme.light(),
          darkTheme: LuminaTheme.dark(),
          themeMode: ref.watch(themeModeProvider),
          locale: const Locale('pt', 'PT'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: _delegates,
          home: home,
        ),
      ),
      auth: auth ?? FakeAuth(),
      account: account,
    );

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

ProviderContainer _containerOf(WidgetTester tester, Type type) =>
    ProviderScope.containerOf(tester.element(find.byType(type)));

String? _logoAsset(WidgetTester tester) {
  final image = tester.widget<Image>(
    find.descendant(of: find.byType(LuminaLogo), matching: find.byType(Image)),
  );
  return (image.image as AssetImage).assetName;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('themeModeProvider', () {
    test('começa na predefinição do sistema', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(themeModeProvider), ThemeMode.system);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(themeModeProvider), ThemeMode.system);
    });

    test('alterna entre claro, escuro e sistema e guarda a escolha', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(themeModeProvider.notifier);

      await notifier.setMode(ThemeMode.light);
      expect(container.read(themeModeProvider), ThemeMode.light);
      var prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(themeModeStorageKey), 'light');

      await notifier.setMode(ThemeMode.dark);
      expect(container.read(themeModeProvider), ThemeMode.dark);
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(themeModeStorageKey), 'dark');

      await notifier.setMode(ThemeMode.system);
      expect(container.read(themeModeProvider), ThemeMode.system);
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(themeModeStorageKey), 'system');
    });

    test('repõe a escolha guardada ao arrancar', () async {
      SharedPreferences.setMockInitialValues({themeModeStorageKey: 'dark'});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(themeModeProvider);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(themeModeProvider), ThemeMode.dark);
    });

    test('valor guardado desconhecido volta ao sistema', () {
      expect(themeModeFromStorage('roxo'), ThemeMode.system);
      expect(themeModeFromStorage(null), ThemeMode.system);
      expect(themeModeFromStorage('light'), ThemeMode.light);
      expect(themeModeToStorage(ThemeMode.dark), 'dark');
    });

    test('uma escolha feita antes da reposição não é desfeita', () async {
      SharedPreferences.setMockInitialValues({themeModeStorageKey: 'dark'});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(themeModeProvider.notifier).setMode(ThemeMode.light);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(themeModeProvider), ThemeMode.light);
    });
  });

  group('entrada: botões de tema e logótipo', () {
    // Largura mínima do ecrã largo, portátil baixo e a janela do pedido.
    for (final size in const [
      Size(900, 800),
      Size(1280, 600),
      Size(1474, 714),
    ]) {
      testWidgets('logótipo grande cabe inteiro em $size', (tester) async {
        _setViewport(tester, size);
        await tester.pumpWidget(_themedApp(const AuthScreen()));
        // A largura só é conhecida depois de ler a imagem.
        await tester.runAsync(
          () => precacheImage(
            const AssetImage('assets/brand/lumina_logo.png'),
            tester.element(find.byType(LuminaLogo)),
          ),
        );
        await tester.pumpAndSettle();

        final logo = tester.getRect(find.byType(LuminaLogo));
        expect(logo.height, 240);
        // Largura natural da imagem (512x375): não foi espremida.
        expect(logo.width, closeTo(240 * 512 / 375, 1));
        expect(logo.left, greaterThanOrEqualTo(0));
        expect(logo.top, greaterThanOrEqualTo(0));

        final tagline = tester.getRect(
          find.textContaining('Tarefas, compras e despesas'),
        );
        expect(tagline.top, greaterThanOrEqualTo(logo.bottom));
        final form = tester.getRect(find.byType(Form));
        expect(logo.right, lessThan(form.left));
        expect(tester.takeException(), isNull);
      });
    }

    for (final size in const [Size(360, 800), Size(1280, 800)]) {
      testWidgets('sol e lua mudam o tema e o logótipo em $size', (
        tester,
      ) async {
        _setViewport(tester, size);
        await tester.pumpWidget(_themedApp(const AuthScreen()));
        await tester.pumpAndSettle();

        final sun = find.byKey(const Key('auth-theme-light'));
        final moon = find.byKey(const Key('auth-theme-dark'));
        expect(sun, findsOneWidget);
        expect(moon, findsOneWidget);
        expect(find.byTooltip('Tema claro'), findsOneWidget);
        expect(find.byTooltip('Tema escuro'), findsOneWidget);
        for (final button in [sun, moon]) {
          final s = tester.getSize(button);
          expect(s.width, greaterThanOrEqualTo(48));
          expect(s.height, greaterThanOrEqualTo(48));
        }

        final logo = tester.widget<LuminaLogo>(find.byType(LuminaLogo));
        final desktop = size.width >= 900;
        expect(
          logo.height,
          desktop ? authLogoDesktopHeight : authLogoNarrowHeight,
        );
        expect(logo.height, greaterThan(desktop ? 96 : 74));

        final container = _containerOf(tester, AuthScreen);

        await tester.tap(moon);
        await tester.pumpAndSettle();
        expect(container.read(themeModeProvider), ThemeMode.dark);
        expect(
          Theme.of(tester.element(find.byType(AuthScreen))).brightness,
          Brightness.dark,
        );
        expect(_logoAsset(tester), 'assets/brand/lumina_logo_night.png');
        expect(find.byIcon(Icons.dark_mode), findsOneWidget);

        await tester.tap(sun);
        await tester.pumpAndSettle();
        expect(container.read(themeModeProvider), ThemeMode.light);
        expect(
          Theme.of(tester.element(find.byType(AuthScreen))).brightness,
          Brightness.light,
        );
        expect(_logoAsset(tester), 'assets/brand/lumina_logo.png');
        expect(find.byIcon(Icons.light_mode), findsOneWidget);

        expect(tester.takeException(), isNull, reason: 'overflow em $size');

        // Os botões ficam no canto superior direito, sem tapar o logótipo.
        final toggle = tester.getRect(
          find.byKey(const Key('auth-theme-toggle')),
        );
        expect(toggle.right, greaterThan(size.width - 32));
        expect(toggle.top, lessThan(32));
        final logoRect = tester.getRect(find.byType(LuminaLogo));
        expect(logoRect.top, greaterThanOrEqualTo(toggle.bottom));
        expect(logoRect.left, greaterThanOrEqualTo(0));
        expect(logoRect.right, lessThanOrEqualTo(size.width));
      });
    }

    testWidgets('a escolha feita na entrada fica guardada', (tester) async {
      await tester.pumpWidget(_themedApp(const AuthScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('auth-theme-dark')));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(themeModeStorageKey), 'dark');
    });

    testWidgets('registo mostra o aviso sem revelar se o email já tem conta', (
      tester,
    ) async {
      final auth = FakeAuth()..signUpOutcome = SignUpOutcome.confirmEmail;
      await tester.pumpWidget(_themedApp(const AuthScreen(), auth: auth));
      await tester.tap(find.text('Criar conta').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('auth-email')),
        'ana@exemplo.pt',
      );
      await tester.enterText(
        find.byKey(const Key('auth-password')),
        'segredo1',
      );
      await tester.enterText(find.byKey(const Key('auth-name')), 'Ana');
      await tester.ensureVisible(find.byKey(const Key('auth-submit')));
      await tester.tap(find.byKey(const Key('auth-submit')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Se este email ainda não tiver conta, enviámos um link para o confirmares. Se já tiveres conta, entra ou recupera a palavra-passe.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Conta criada. Confirma o email e depois entra.'),
        findsNothing,
      );
    });
  });

  group('conta: aparência', () {
    testWidgets('mostra Claro, Escuro e Sistema e cada um muda o tema', (
      tester,
    ) async {
      _setViewport(tester, const Size(360, 800));
      await tester.pumpWidget(
        _themedApp(
          const AccountScreen(),
          auth: FakeAuth(signedIn: true, email: 'filipe@indole.pt'),
          account: FakeAccount(displayName: 'Filipe'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Aparência'), findsOneWidget);
      expect(find.text('Claro'), findsOneWidget);
      expect(find.text('Escuro'), findsOneWidget);
      expect(find.text('Sistema'), findsOneWidget);
      final container = _containerOf(tester, AccountScreen);
      expect(container.read(themeModeProvider), ThemeMode.system);

      for (final (key, mode, stored) in [
        ('account-theme-dark', ThemeMode.dark, 'dark'),
        ('account-theme-light', ThemeMode.light, 'light'),
        ('account-theme-system', ThemeMode.system, 'system'),
      ]) {
        final option = find.byKey(Key(key));
        await tester.ensureVisible(option);
        await tester.pumpAndSettle();
        expect(tester.getSize(option).height, greaterThanOrEqualTo(48));
        await tester.tap(option);
        await tester.pumpAndSettle();
        expect(container.read(themeModeProvider), mode);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(themeModeStorageKey), stored);
        // Estado ativo indicado com visto, não só pela cor.
        expect(
          find.descendant(
            of: option,
            matching: find.byIcon(Icons.check_rounded),
          ),
          findsOneWidget,
        );
        // Um visto no modo e outro no tema de cor.
        expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
      }
      expect(tester.takeException(), isNull);
    });
  });
}
