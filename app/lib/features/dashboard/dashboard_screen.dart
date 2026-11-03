import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../shared/widgets/placeholder_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => PlaceholderScreen(
    title: AppLocalizations.of(context).navDashboard,
    icon: Icons.dashboard,
  );
}
