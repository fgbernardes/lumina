import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../shared/widgets/placeholder_screen.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) => PlaceholderScreen(
    title: AppLocalizations.of(context).navOnboarding,
    icon: Icons.waving_hand,
  );
}
