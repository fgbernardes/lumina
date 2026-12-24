import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/errors/error_screen.dart';
import 'core/router/url_strategy.dart';
import 'data/supabase_client.dart';

Future<void> main() async {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      configureUrlStrategy();
      installGlobalErrorHandlers();
      await initializeDateFormatting('pt_PT');
      await initSupabase();
      runApp(const ProviderScope(child: LuminaApp()));
    },
    (Object error, StackTrace stack) {
      // Sem serviços externos de relatório (R-33).
    },
  );
}
