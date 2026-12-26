import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';

class _NavItem {
  const _NavItem({
    required this.route,
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final String route;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Shell responsiva da Lumina: NavigationBar em ecrãs estreitos (Android/mobile)
/// e NavigationRail em ecrãs largos (Web desktop), com cabeçalho fiel às pranchas.
class LuminaScaffold extends ConsumerWidget {
  const LuminaScaffold({
    super.key,
    required this.title,
    required this.currentRoute,
    required this.body,
    this.actions = const [],
    this.bottom,
    this.floatingActionButton,
    this.showSpaceChip = true,
  });

  final String title;
  final String currentRoute;
  final Widget body;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;
  final Widget? floatingActionButton;
  final bool showSpaceChip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final items = [
      _NavItem(
        route: AppRoutes.dashboard,
        icon: Icons.wb_sunny_outlined,
        selectedIcon: Icons.wb_sunny_rounded,
        label: t.navHome,
      ),
      _NavItem(
        route: AppRoutes.tasks,
        icon: Icons.task_alt_outlined,
        selectedIcon: Icons.task_alt_rounded,
        label: t.navTasks,
      ),
      _NavItem(
        route: AppRoutes.shopping,
        icon: Icons.shopping_bag_outlined,
        selectedIcon: Icons.shopping_bag_rounded,
        label: t.navShopping,
      ),
      _NavItem(
        route: AppRoutes.expenses,
        icon: Icons.payments_outlined,
        selectedIcon: Icons.payments_rounded,
        label: t.navExpenses,
      ),
      _NavItem(
        route: AppRoutes.luma,
        icon: Icons.auto_awesome_outlined,
        selectedIcon: Icons.auto_awesome_rounded,
        label: t.navLuma,
      ),
    ];

    final selectedIdx = items.indexWhere((i) => i.route == currentRoute);
    final router = GoRouter.maybeOf(context);
    final spaceId = ref.watch(currentSpaceProvider);
    final spacesAsync = spaceId == null ? null : ref.watch(mySpacesProvider);
    String? spaceName;
    if (spaceId != null && spacesAsync != null) {
      final list = spacesAsync.asData?.value;
      if (list != null) {
        for (final s in list) {
          if (s.id == spaceId) {
            spaceName = s.name;
            break;
          }
        }
      }
    }

    void onSelect(int index) {
      final target = items[index].route;
      if (target == currentRoute) return;
      router?.go(target);
    }

    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 760;
    final tightHeader =
        !isWide && MediaQuery.textScalerOf(context).scale(14) >= 19;

    final appBar = AppBar(
      titleSpacing: isWide ? null : 8,
      title: Row(
        children: [
          if (!isWide) ...[
            const LuminaLogo(variant: LuminaLogoVariant.symbol, height: 24),
            const SizedBox(width: 6),
          ],
          Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
        ],
      ),
      actions: [
        if (showSpaceChip && spaceName != null && !tightHeader)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: _SpacePill(
              name: spaceName,
              compact: !isWide,
              onTap: () => router?.go(AppRoutes.spaces),
            ),
          ),
        ...actions,
      ],
      bottom: bottom,
    );

    if (isWide) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Scaffold(
        appBar: appBar,
        floatingActionButton: floatingActionButton,
        body: Row(
          children: [
            NavigationRail(
              key: const Key('lumina-nav-rail'),
              selectedIndex: selectedIdx >= 0 ? selectedIdx : 0,
              onDestinationSelected: onSelect,
              extended: width >= LuminaTokens.railBreakpoint,
              minExtendedWidth: LuminaTokens.railWidth,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: width >= LuminaTokens.railBreakpoint
                    ? const LuminaLogo(
                        variant: LuminaLogoVariant.horizontal,
                        height: 30,
                      )
                    : const LuminaLogo(
                        variant: LuminaLogoVariant.symbol,
                        height: 32,
                      ),
              ),
              destinations: [
                for (final item in items)
                  NavigationRailDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.selectedIcon),
                    label: Text(item.label),
                  ),
              ],
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: isDark
                  ? LuminaTokens.escuroBorda
                  : LuminaTokens.bordaSuave,
            ),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      body: body,
      bottomNavigationBar: selectedIdx >= 0
          ? NavigationBar(
              key: const Key('lumina-nav-bar'),
              selectedIndex: selectedIdx,
              onDestinationSelected: onSelect,
              destinations: [
                for (final item in items)
                  NavigationDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.selectedIcon),
                    label: item.label,
                  ),
              ],
            )
          : null,
    );
  }
}

class _SpacePill extends StatelessWidget {
  const _SpacePill({
    required this.name,
    required this.onTap,
    this.compact = false,
  });
  final String name;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? LuminaTokens.escuroMentaSuave : LuminaTokens.mentaSuave,
      borderRadius: BorderRadius.circular(LuminaRadius.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(LuminaRadius.pill),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: LuminaTokens.touchMin,
            minHeight: LuminaTokens.touchMin,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 12,
              vertical: 8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.home_rounded,
                  size: 17,
                  color: isDark
                      ? LuminaTokens.escuroSucessoTexto
                      : LuminaTokens.verdeProfundo,
                ),
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: compact ? 136 : 168),
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
