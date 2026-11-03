import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../shared/widgets/placeholder_screen.dart';

class FloorplanScreen extends StatelessWidget {
  const FloorplanScreen({super.key});

  @override
  Widget build(BuildContext context) => PlaceholderScreen(
    title: AppLocalizations.of(context).navFloorplan,
    icon: Icons.grid_view,
  );
}
