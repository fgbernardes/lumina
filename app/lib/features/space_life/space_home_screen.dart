import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../../shared/widgets/premium_badge.dart';
import 'space_page.dart';

/// A porta para o que o espaço faz em conjunto e para as configurações dele.
class SpaceHomeScreen extends StatelessWidget {
  const SpaceHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SpacePage(
      title: t.spaceHomeTitle,
      builder: (context, ref, spaceId) {
        final isAdmin = ref.watch(isSpaceAdminProvider(spaceId));
        // Sem resposta (ou sem esta parte no servidor), é um espaço normal.
        final edition = ref.watch(editionForSpaceProvider(spaceId)).value;
        return LuminaPageList(
          children: [
            if (edition != null) const EditionCard(),
            LuminaSectionHeader(title: t.spaceHomeTogether),
            _Door(
              key: const Key('space-goals'),
              icon: Icons.emoji_events_outlined,
              title: t.livingGoalsTitle,
              body: t.spaceHomeGoalsBody,
              route: AppRoutes.spaceGoals,
            ),
            _Door(
              key: const Key('space-animals'),
              icon: Icons.pets_outlined,
              title: t.animalsTitle,
              body: t.spaceHomeAnimalsBody,
              route: AppRoutes.spaceAnimals,
            ),
            LuminaSectionHeader(title: t.spaceHomeSettings),
            _Door(
              key: const Key('space-members'),
              icon: Icons.group_outlined,
              title: t.navMembers,
              body: t.spaceHomeMembersBody,
              route: AppRoutes.members,
            ),
            if (isAdmin)
              _Door(
                key: const Key('space-children'),
                icon: Icons.child_care_outlined,
                title: t.childrenTitle,
                body: t.spaceHomeChildrenBody,
                route: AppRoutes.spaceChildren,
              ),
            if (isAdmin && edition != null)
              _Door(
                key: const Key('space-edition-invite'),
                icon: Icons.workspace_premium_outlined,
                title: t.editionInviteTitle,
                body: t.spaceHomeInviteBody,
                route: AppRoutes.editionInvite,
              ),
          ],
        );
      },
    );
  }
}

class _Door extends StatelessWidget {
  const _Door({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.route,
  });

  final IconData icon;
  final String title;
  final String body;
  final String route;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    void open() => GoRouter.of(context).push(route);
    if (LuminaLeadRow.stacks(context)) {
      return LuminaCard(
        onTap: open,
        child: LuminaLeadRow(
          leading: LuminaIconTile(icon),
          trailing: const Icon(Icons.chevron_right_rounded),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LuminaFitText(title, style: text.titleSmall),
              LuminaFitText(body, style: text.bodyMedium),
            ],
          ),
        ),
      );
    }
    return LuminaCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        leading: LuminaIconTile(icon),
        title: Text(title, style: text.titleSmall),
        subtitle: Text(body),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: open,
      ),
    );
  }
}

/// O que a Edição Especial oferece, e onde deixa de o fazer.
class EditionCard extends StatelessWidget {
  const EditionCard({super.key = const Key('edition-card')});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: LuminaSpacing.sm,
        children: [
          Semantics(
            header: true,
            child: Text(
              t.editionTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Text(t.editionIncluded),
          const PremiumBadge(),
          Text(t.editionElsewhere),
        ],
      ),
    );
  }
}
