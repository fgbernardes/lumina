import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';

/// Ecrã provisório comum a todas as features enquanto não há UI real.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, required this.title, this.icon});
  final String title;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon ?? Icons.auto_awesome, size: 48),
            const SizedBox(height: 12),
            Text(t.placeholderSoon),
          ],
        ),
      ),
    );
  }
}
