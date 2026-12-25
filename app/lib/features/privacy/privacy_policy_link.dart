import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n/gen/app_localizations.dart';

/// Página pública da política (ficheiro `web/privacidade.html`).
const kPrivacyPolicyUrl = 'https://lumina.indole.pt/privacidade';

/// Abre um endereço fora da app. Devolve `false` se não conseguir.
final linkOpenerProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

/// Ligação para a política de privacidade.
class PrivacyPolicyLink extends ConsumerWidget {
  const PrivacyPolicyLink({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await ref.read(linkOpenerProvider)(Uri.parse(kPrivacyPolicyUrl));
    } catch (_) {
      // Sem browser disponível: mostra o endereço.
    }
    if (opened) return;
    messenger.showSnackBar(
      SnackBar(content: Text(t.privacyPolicyError(kPrivacyPolicyUrl))),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton(
    key: const Key('privacy-policy-link'),
    onPressed: () => _open(context, ref),
    child: Text(AppLocalizations.of(context).privacyPolicy),
  );
}
