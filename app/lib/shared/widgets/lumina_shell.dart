import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import 'lumina_page_list.dart';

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
///
/// O conteúdo nunca passa de [LuminaTokens.contentMaxWidth]: o corpo é uma
/// [LuminaPageList] ou usa as margens de [luminaPagePadding].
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
    final isWide = width >= LuminaTokens.compactBreakpoint;
    final spaceNameRoom = isWide ? 168.0 : _phoneSpaceNameRoom(context, width);

    final appBar = AppBar(
      titleSpacing: isWide ? null : _phoneTitleSpacing,
      title: Row(
        children: [
          if (!isWide) ...[
            const LuminaLogo(
              variant: LuminaLogoVariant.symbol,
              height: _phoneLogoHeight,
            ),
            const SizedBox(width: _phoneLogoGap),
          ],
          Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
        ],
      ),
      actions: [
        if (showSpaceChip && spaceName != null)
          Padding(
            padding: const EdgeInsets.only(right: _pillMargin),
            child: _SpacePill(
              name: spaceName,
              compact: !isWide,
              nameRoom: spaceNameRoom,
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
            // Com o teclado percorre-se primeiro o menu todo e só depois o
            // conteúdo, em vez de saltar entre os dois linha a linha.
            FocusTraversalGroup(
              child: NavigationRail(
                key: const Key('lumina-nav-rail'),
                selectedIndex: selectedIdx >= 0 ? selectedIdx : 0,
                onDestinationSelected: onSelect,
                extended: width >= LuminaTokens.railBreakpoint,
                minExtendedWidth: LuminaTokens.railWidth,
                // Numa janela baixa o menu desloca-se em vez de transbordar.
                scrollable: true,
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
                      // 44 dp do Flutter mais 4 para chegar aos 48.
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      icon: Icon(item.icon),
                      selectedIcon: Icon(item.selectedIcon),
                      label: Text(item.label),
                    ),
                ],
              ),
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: isDark
                  ? LuminaTokens.escuroBorda
                  : LuminaTokens.bordaSuave,
            ),
            Expanded(child: FocusTraversalGroup(child: body)),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      body: FocusTraversalGroup(child: body),
      bottomNavigationBar: selectedIdx >= 0
          ? FocusTraversalGroup(
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: _navLabelScale(context, width, items),
                child: NavigationBar(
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
                ),
              ),
            )
          : null,
    );
  }

  static const double _phoneTitleSpacing = 8;
  static const double _phoneLogoHeight = 24;
  static const double _phoneLogoGap = 6;
  static const double _pillMargin = 4;

  /// Espaço que sobra para o nome do espaço no cabeçalho do telemóvel, depois
  /// do logótipo, do título inteiro e dos botões. O título manda: sem isto lia-se
  /// «Tar...» e «Lu...» num telemóvel estreito.
  double _phoneSpaceNameRoom(BuildContext context, double width) {
    final titleWidth = luminaTextWidth(
      context,
      title,
      Theme.of(context).appBarTheme.titleTextStyle,
      // A AppBar não deixa o título crescer mais do que isto.
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.34),
    );
    return width -
        2 * _phoneTitleSpacing -
        _phoneLogoHeight -
        _phoneLogoGap -
        titleWidth -
        actions.length * LuminaTokens.touchMin -
        _pillMargin -
        _SpacePill.chromeWidth(compact: true);
  }

  /// Quanto podem crescer os nomes da barra de baixo sem que o mais comprido se
  /// parta ao meio: com letra grande lia-se «Despes» numa linha e «as» na outra.
  static double _navLabelScale(
    BuildContext context,
    double width,
    List<_NavItem> items,
  ) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyMedium!.merge(
      theme.navigationBarTheme.labelTextStyle?.resolve({WidgetState.selected}),
    );
    final widest = items
        .map(
          (i) => luminaTextWidth(context, i.label, style, TextScaler.noScaling),
        )
        .reduce(math.max);
    return math.max(1, width / items.length / widest);
  }
}

/// Separadores no cabeçalho de um ecrã. Repartem a largura entre si; quando a
/// letra grande não deixa, passam a deslocar-se para o lado em vez de cortarem
/// os nomes.
class LuminaTabBar extends StatelessWidget implements PreferredSizeWidget {
  const LuminaTabBar({
    super.key,
    required this.labels,
    this.controller,
    this.width,
  });

  final List<String> labels;

  /// Nulo usa o [DefaultTabController] do ecrã.
  final TabController? controller;

  /// Largura da barra. Nulo é a do ecrã inteiro.
  final double? width;

  @override
  Size get preferredSize => const Size.fromHeight(kTextTabBarHeight);

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).tabBarTheme.labelStyle;
    final scaler = MediaQuery.textScalerOf(context);
    final room =
        (width ?? MediaQuery.sizeOf(context).width) / labels.length -
        kTabLabelPadding.horizontal;
    final fits = labels.every(
      (label) => luminaTextWidth(context, label, style, scaler) <= room,
    );
    return TabBar(
      controller: controller,
      isScrollable: !fits,
      tabAlignment: fits ? null : TabAlignment.start,
      tabs: [for (final label in labels) Tab(text: label)],
    );
  }
}

/// Atalho para trocar de espaço, com o nome do espaço atual. Quando o nome não
/// cabe fica só o ícone, com o nome na dica e no leitor de ecrã.
class _SpacePill extends StatelessWidget {
  const _SpacePill({
    required this.name,
    required this.onTap,
    required this.nameRoom,
    this.compact = false,
  });
  final String name;
  final VoidCallback onTap;

  /// Largura disponível para o nome.
  final double nameRoom;
  final bool compact;

  static const double _iconSize = 17;
  static const double _iconGap = 4;

  static const double _longestName = 136;

  static double _sidePadding(bool compact) => compact ? 8 : 12;

  /// Tudo o que a etiqueta gasta além do nome.
  static double chromeWidth({required bool compact}) =>
      _iconSize + _iconGap + 2 * _sidePadding(compact);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    // Menos de quatro letras e reticências não se percebe.
    final showName = nameRoom >= MediaQuery.textScalerOf(context).scale(14) * 4;
    final label = AppLocalizations.of(context).spaceSwitch(name);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: isDark
              ? LuminaTokens.escuroMentaSuave
              : LuminaTokens.mentaSuave,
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
                  horizontal: _sidePadding(compact),
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.home_rounded,
                      size: showName ? _iconSize : 22,
                      color: isDark
                          ? LuminaTokens.escuroSucessoTexto
                          : LuminaTokens.verdeProfundo,
                    ),
                    if (showName) ...[
                      const SizedBox(width: _iconGap),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: compact
                              ? math.min(nameRoom, _longestName)
                              : nameRoom,
                        ),
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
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
