import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/i18n/gen/app_localizations.dart';
import 'core/router/app_router.dart';
import 'core/theme/color_theme_provider.dart';
import 'core/theme/lumina_theme.dart';
import 'core/theme/theme_mode_provider.dart';
import 'shared/avatars/member_avatars.dart';
import 'shared/widgets/lumina_focus_ring.dart';

class LuminaApp extends ConsumerWidget {
  const LuminaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
    theme: LuminaTheme.light(ref.watch(colorThemeProvider)),
    darkTheme: LuminaTheme.dark(ref.watch(colorThemeProvider)),
    themeMode: ref.watch(themeModeProvider),
    locale: const Locale('pt', 'PT'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    routerConfig: ref.watch(routerProvider),
    builder: (_, child) => LuminaFocusRing(
      child: MemberAvatarsScope(child: child ?? const SizedBox.shrink()),
    ),
  );
}
