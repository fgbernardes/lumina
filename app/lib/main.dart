import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/errors/error_screen.dart';
import 'core/router/app_router.dart';
import 'core/router/url_strategy.dart';
import 'data/supabase_client.dart';
import 'features/floorplan/decoration/decor_art.dart';
import 'shared/avatars/avatar_art.dart';

/// A ligação que abriu a app e as que chegam com ela aberta. A primeira pede-se
/// à parte, porque o Supabase já a leu da stream quando isto começa a ouvir.
Stream<Uri> _deepLinks() async* {
  final links = AppLinks();
  final initial = await links.getInitialLink();
  if (initial != null) yield initial;
  yield* links.uriLinkStream;
}

Future<void> main() async {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      configureUrlStrategy();
      installGlobalErrorHandlers();
      await initializeDateFormatting('pt_PT');
      await initSupabase();
      // Sem esperar: até lá, a planta desenha os objetos em código.
      unawaited(DecorArt.instance.load());
      unawaited(AvatarArt.instance.load());
      runApp(
        ProviderScope(
          overrides: [
            // Na Web o endereço da página já chega ao router.
            if (!kIsWeb) deepLinksProvider.overrideWithValue(_deepLinks()),
          ],
          child: const LuminaApp(),
        ),
      );
    },
    (Object error, StackTrace stack) {
      // Sem serviços externos de relatório (R-33).
    },
  );
}
