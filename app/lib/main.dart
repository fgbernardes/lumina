import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/errors/error_screen.dart';
import 'data/supabase_client.dart';

Future<void> main() async {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      installGlobalErrorHandlers();
      await initSupabase();
      runApp(const ProviderScope(child: LuminaApp()));
    },
    (Object error, StackTrace stack) {
      // Sem serviços externos de relatório (R-33).
    },
  );
}
