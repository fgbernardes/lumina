import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../shared/widgets/placeholder_screen.dart';

class SpacesScreen extends StatelessWidget {
  const SpacesScreen({super.key});

  @override
  Widget build(BuildContext context) => PlaceholderScreen(
    title: AppLocalizations.of(context).navSpaces,
    icon: Icons.home_work,
  );
}
