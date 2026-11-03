import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../shared/widgets/placeholder_screen.dart';

class AdminPanelScreen extends StatelessWidget {
  const AdminPanelScreen({super.key});

  @override
  Widget build(BuildContext context) => PlaceholderScreen(
    title: AppLocalizations.of(context).navAdminPanel,
    icon: Icons.admin_panel_settings,
  );
}
