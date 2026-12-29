import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../i18n/gen/app_localizations.dart';
import '../theme/lumina_tokens.dart';

/// Ecrã de erro amigável em pt-PT, sem stacktraces nem texto técnico (R-33).
class LuminaErrorScreen extends StatelessWidget {
  const LuminaErrorScreen({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final t = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final title = t?.errorUnexpectedTitle ?? 'Algo correu mal';
    final body =
        t?.errorUnexpectedBody ??
        'Ocorreu um erro inesperado. Tenta outra vez.';
    final retryLabel = t?.retry ?? 'Tentar outra vez';
    final theme = Theme.of(context);
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;

    return Directionality(
      textDirection: direction,
      child: Material(
        color: theme.colorScheme.surface,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(LuminaSpacing.lg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.error_outline,
                        size: 48,
                        color: theme.colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Semantics(
                      header: true,
                      liveRegion: true,
                      child: Text(
                        title,
                        key: const Key('lumina-error-title'),
                        style: theme.textTheme.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        body,
                        key: const Key('lumina-error-body'),
                        style: theme.textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (onRetry != null) ...[
                      const SizedBox(height: 20),
                      FilledButton(
                        key: const Key('lumina-error-retry'),
                        onPressed: onRetry,
                        child: Text(retryLabel),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Instala os gestores globais de erros não tratados (R-33), sem serviços externos.
void installGlobalErrorHandlers({
  void Function(Object error, StackTrace? stack)? onError,
  VoidCallback? onRetry,
}) {
  FlutterError.onError = (FlutterErrorDetails details) {
    if (kDebugMode) {
      FlutterError.presentError(details);
    }
    onError?.call(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    onError?.call(error, stack);
    return true;
  };
  ErrorWidget.builder = (FlutterErrorDetails details) =>
      LuminaErrorScreen(onRetry: onRetry);
}
