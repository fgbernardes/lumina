import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';

/// Texto honesto sobre os dados, sem prazo de retenção inventado
/// e sem RPC de exportação neste passo.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodyLarge;
    return Scaffold(
      appBar: AppBar(title: Text(t.navPrivacy)),
      body: ListView(
        key: const Key('privacy-body'),
        padding: const EdgeInsets.all(24),
        children: [
          Text(t.privacyEu, style: style),
          const SizedBox(height: 16),
          Text(t.privacyRls, style: style),
          const SizedBox(height: 16),
          Text(t.privacyEncryption, style: style),
          const SizedBox(height: 16),
          Text(t.privacyExport, style: style),
        ],
      ),
    );
  }
}
