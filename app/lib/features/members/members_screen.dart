import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/formatters.dart';
import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../data/repositories/points_repository.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/space_invites_repository.dart';
import '../../data/repositories/space_members_repository.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/space_invite.dart';
import '../../domain/models/space_member.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_back_button.dart';
import '../../shared/widgets/lumina_illustrations.dart';

/// Membros do espaço atual e, para um admin, convites pendentes.
class MembersScreen extends ConsumerStatefulWidget {
  const MembersScreen({super.key});

  @override
  ConsumerState<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends ConsumerState<MembersScreen> {
  bool _inviting = false;

  Future<void> _invite(String spaceId) async {
    if (_inviting) return;
    setState(() => _inviting = true);
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    try {
      final role = await showDialog<SpaceRole>(
        context: context,
        builder: (_) => const _CreateInviteRoleDialog(),
      );
      if (role == null || !mounted) return;
      final invite = await container
          .read(spaceInvitesRepositoryProvider)
          .create(spaceId: spaceId, role: role);
      container.invalidate(pendingInvitesForSpaceProvider(spaceId));
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _InviteCreatedDialog(invite: invite),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(t, e, fallback: t.membersInviteCreateError),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _inviting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    final myId = ref.watch(authRepositoryProvider).userId;
    void toSpaces() => GoRouter.maybeOf(context)?.go(AppRoutes.spaces);
    if (spaceId == null) {
      return Scaffold(
        appBar: AppBar(
          leading: const LuminaBackButton(),
          title: Text(t.navMembers),
        ),
        body: _Message(
          text: t.dashNoSpace,
          action: t.dashChooseSpace,
          onAction: toSpaces,
        ),
      );
    }
    final members = ref.watch(spaceMembersForSpaceProvider(spaceId));
    final isAdmin = (members.value ?? const <SpaceMember>[]).any(
      (m) => m.userId == myId && m.role == SpaceRole.admin,
    );
    return Scaffold(
      appBar: AppBar(
        leading: const LuminaBackButton(),
        title: Text(t.navMembers),
        actions: [
          if (isAdmin)
            IconButton(
              key: const Key('members-invite'),
              tooltip: t.membersInvite,
              icon: const Icon(Icons.person_add),
              onPressed: _inviting ? null : () => _invite(spaceId),
            ),
        ],
      ),
      body: _MembersBody(spaceId: spaceId, myId: myId, isAdmin: isAdmin),
    );
  }
}

class _MembersBody extends ConsumerStatefulWidget {
  const _MembersBody({
    required this.spaceId,
    required this.myId,
    required this.isAdmin,
  });
  final String spaceId;
  final String? myId;
  final bool isAdmin;

  @override
  ConsumerState<_MembersBody> createState() => _MembersBodyState();
}

class _MembersBodyState extends ConsumerState<_MembersBody> {
  bool _leaving = false;

  /// Lê o saldo antes de abrir o diálogo: sem esta trava, dois toques
  /// seguidos abriam dois.
  Future<void> _leave(List<SpaceMember> items) async {
    if (_leaving) return;
    setState(() => _leaving = true);
    final myId = widget.myId;
    try {
      await _leaveSpace(
        context,
        ref,
        widget.spaceId,
        isOwner: items.any((m) => m.userId == myId && m.isOwner),
        others: [
          for (final m in items)
            if (m.userId != myId) m,
        ],
      );
    } finally {
      if (mounted) setState(() => _leaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final _MembersBody(:spaceId, :myId, :isAdmin) = widget;
    final t = AppLocalizations.of(context);
    final list = ref.watch(spaceMembersForSpaceProvider(spaceId));
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(spaceMembersForSpaceProvider(spaceId));
        ref.invalidate(pendingInvitesForSpaceProvider(spaceId));
        try {
          await Future.wait([
            ref.read(spaceMembersForSpaceProvider(spaceId).future),
            if (isAdmin)
              ref.read(pendingInvitesForSpaceProvider(spaceId).future),
          ]);
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  friendlyErrorMessage(t, e, fallback: t.membersLoadError),
                ),
              ),
            );
          }
        }
      },
      child: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 80),
            _Message(
              text: t.membersLoadError,
              action: t.retry,
              onAction: () =>
                  ref.invalidate(spaceMembersForSpaceProvider(spaceId)),
            ),
          ],
        ),
        data: (items) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 8),
                  child: Text(
                    t.membersEmpty,
                    key: const Key('members-empty'),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                for (final m in items)
                  _MemberTile(
                    member: m,
                    spaceId: spaceId,
                    myId: myId,
                    isAdmin: isAdmin,
                    viewerIsOwner: items.any(
                      (x) => x.userId == myId && x.isOwner,
                    ),
                  ),
              if (isAdmin) _PendingInvites(spaceId: spaceId),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('members-leave-space'),
                icon: const Icon(Icons.exit_to_app),
                label: Text(t.membersLeaveSpace),
                onPressed: _leaving ? null : () => _leave(items),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MemberTile extends ConsumerStatefulWidget {
  const _MemberTile({
    required this.member,
    required this.spaceId,
    required this.myId,
    required this.isAdmin,
    required this.viewerIsOwner,
  });
  final SpaceMember member;
  final String spaceId;
  final String? myId;
  final bool isAdmin;

  /// Quem vê a lista é o owner atual do espaço (R-56).
  final bool viewerIsOwner;

  @override
  ConsumerState<_MemberTile> createState() => _MemberTileState();
}

class _MemberTileState extends ConsumerState<_MemberTile> {
  bool _busy = false;

  Future<void> _set({bool? expenses, bool? tasks}) async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (_busy) return;
    setState(() => _busy = true);
    final t = AppLocalizations.of(context);
    try {
      await container
          .read(spaceMembersRepositoryProvider)
          .setVisibility(
            widget.spaceId,
            widget.member.userId,
            canSeeExpenses: expenses,
            canSeeOthersTasks: tasks,
          );
      container.invalidate(spaceMembersForSpaceProvider(widget.spaceId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.membersVisibilityError),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openAdjustPoints(
    BuildContext context,
    SpaceMember member,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _AdjustPointsDialog(spaceId: widget.spaceId, member: member),
    );
    if (ok != true) return;
    container.invalidate(myPointsEventsProvider(widget.spaceId));
    container.invalidate(myDashboardProvider(widget.spaceId));
    container.invalidate(spaceDashboardProvider(widget.spaceId));
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.membersAdjustSuccess)));
    }
  }

  Future<void> _changeRole(SpaceMember member, SpaceRole nextRole) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final name = memberDisplayName(member, t.dashUnknownMember);
    final promoting = nextRole == SpaceRole.admin;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(promoting ? t.membersPromoteTitle : t.membersDemoteTitle),
        content: Text(
          promoting ? t.membersPromoteBody(name) : t.membersDemoteBody(name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('members-role-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(promoting ? t.membersPromote : t.membersDemote),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await container
          .read(spaceMembersRepositoryProvider)
          .setRole(widget.spaceId, member.userId, nextRole);
      container.invalidate(spaceMembersForSpaceProvider(widget.spaceId));
      // Despromover um admin caduca os convites pendentes (0025).
      container.invalidate(pendingInvitesForSpaceProvider(widget.spaceId));
      container.invalidate(mySpacesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.membersRoleUpdated)));
      }
    } catch (e) {
      if (mounted) {
        final msg = _isLastAdminError(e)
            ? t.membersDemoteLastAdmin
            : friendlyErrorMessage(t, e, fallback: t.membersRoleError);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeMember(SpaceMember member) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final name = memberDisplayName(member, t.dashUnknownMember);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.membersRemoveTitle),
        content: Text(t.membersRemoveBody(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('members-remove-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.membersRemove),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await container
          .read(spaceMembersRepositoryProvider)
          .removeMember(widget.spaceId, member.userId);
      container.invalidate(spaceMembersForSpaceProvider(widget.spaceId));
      container.invalidate(pendingInvitesForSpaceProvider(widget.spaceId));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.membersRemoved)));
      }
    } catch (e) {
      if (mounted) {
        final msg = _isLastAdminError(e)
            ? t.membersDemoteLastAdmin
            : friendlyErrorMessage(t, e, fallback: t.membersRemoveError);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _transferOwnership(SpaceMember member) async {
    setState(() => _busy = true);
    try {
      await _confirmTransferOwnership(context, ref, widget.spaceId, member);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setRanking(bool show) async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (_busy) return;
    setState(() => _busy = true);
    final t = AppLocalizations.of(context);
    try {
      await container
          .read(spaceMembersRepositoryProvider)
          .setMyRanking(widget.spaceId, show: show);
      container.invalidate(spaceMembersForSpaceProvider(widget.spaceId));
      container.invalidate(spaceDashboardProvider(widget.spaceId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.membersRankingError),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final member = widget.member;
    final isSelf = member.userId == widget.myId;
    final canEdit = widget.isAdmin && member.role != SpaceRole.admin;
    final rawName = memberDisplayName(member, t.dashUnknownMember);
    final displayName = isSelf ? t.dashMemberYou(rawName) : rawName;
    final roleText = member.isOwner
        ? '${t.roleAdmin} · ${t.roleOwner}'
        : (member.role == SpaceRole.admin ? t.roleAdmin : t.roleMember);

    return LuminaCard(
      key: Key('members-card-${member.userId}'),
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        key: Key('members-item-${member.userId}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              LuminaMemberAvatar(
                name: rawName,
                seed: member.userId,
                size: 46,
                highlight: member.isOwner,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(roleText, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              if (widget.isAdmin)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Tooltip(
                      message: t.membersAdjustPoints,
                      child: OutlinedButton.icon(
                        key: Key('members-adjust-points-${member.userId}'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            LuminaTokens.touchMin,
                            LuminaTokens.touchMin,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          side: BorderSide(
                            color: isDark
                                ? LuminaTokens.ambar
                                : LuminaTokens.verdeProfundo,
                            width: 1.2,
                          ),
                          foregroundColor: isDark
                              ? LuminaTokens.ambar
                              : LuminaTokens.verdeProfundo,
                        ),
                        onPressed: _busy
                            ? null
                            : () => _openAdjustPoints(context, member),
                        icon: const Icon(Icons.stars_rounded, size: 18),
                        label: Text(t.membersAdjustPointsShort),
                      ),
                    ),
                    if (!member.isOwner)
                      PopupMenuButton<String>(
                        key: Key('members-actions-${member.userId}'),
                        tooltip: t.membersActions,
                        enabled: !_busy,
                        onSelected: (action) {
                          if (action == 'promote') {
                            _changeRole(member, SpaceRole.admin);
                          } else if (action == 'demote') {
                            _changeRole(member, SpaceRole.member);
                          } else if (action == 'remove') {
                            _removeMember(member);
                          } else if (action == 'transfer') {
                            _transferOwnership(member);
                          }
                        },
                        itemBuilder: (_) => [
                          if (member.role == SpaceRole.member)
                            PopupMenuItem(
                              key: Key('members-promote-${member.userId}'),
                              value: 'promote',
                              child: Text(t.membersPromote),
                            )
                          else
                            PopupMenuItem(
                              key: Key('members-demote-${member.userId}'),
                              value: 'demote',
                              child: Text(t.membersDemote),
                            ),
                          if (widget.viewerIsOwner && !isSelf)
                            PopupMenuItem(
                              key: Key('members-transfer-${member.userId}'),
                              value: 'transfer',
                              child: Text(t.membersTransfer),
                            ),
                          if (!isSelf)
                            PopupMenuItem(
                              key: Key('members-remove-${member.userId}'),
                              value: 'remove',
                              child: Text(t.membersRemove),
                            ),
                        ],
                      ),
                  ],
                ),
            ],
          ),
          if (isSelf || canEdit) ...[
            const SizedBox(height: 10),
            Material(
              color: isDark
                  ? LuminaTokens.escuroSuperficie
                  : LuminaTokens.marfim,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LuminaRadius.sm),
                side: BorderSide(
                  color: isDark
                      ? LuminaTokens.escuroBordaSuave
                      : LuminaTokens.bordaSuave,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: Column(
                  children: [
                    if (isSelf)
                      SwitchListTile(
                        key: const Key('members-my-ranking'),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(t.membersShowInRanking),
                        subtitle: Text(t.membersShowInRankingHint),
                        value: member.showInRanking,
                        onChanged: _busy ? null : _setRanking,
                      ),
                    if (canEdit) ...[
                      SwitchListTile(
                        key: Key('members-see-expenses-${member.userId}'),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(t.membersSeeExpenses),
                        value: member.canSeeExpenses,
                        onChanged: _busy ? null : (v) => _set(expenses: v),
                      ),
                      SwitchListTile(
                        key: Key('members-see-tasks-${member.userId}'),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(t.membersSeeOthersTasks),
                        value: member.canSeeOthersTasks,
                        onChanged: _busy ? null : (v) => _set(tasks: v),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PendingInvites extends ConsumerWidget {
  const _PendingInvites({required this.spaceId});
  final String spaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final value = ref.watch(pendingInvitesForSpaceProvider(spaceId));
    return value.when(
      loading: () => const SizedBox(height: 16),
      error: (_, _) => ListTile(
        key: const Key('members-invites-error'),
        contentPadding: EdgeInsets.zero,
        title: Text(t.membersInvitesLoadError),
        trailing: TextButton(
          onPressed: () =>
              ref.invalidate(pendingInvitesForSpaceProvider(spaceId)),
          child: Text(t.retry),
        ),
      ),
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: Text(
                t.membersInvites,
                key: const Key('members-invites'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            for (final i in items)
              LuminaCard(
                key: Key('members-invite-${i.id}'),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? LuminaTokens.escuroMentaSuave
                                : LuminaTokens.mentaSuave,
                            borderRadius: BorderRadius.circular(
                              LuminaRadius.sm,
                            ),
                          ),
                          child: Icon(
                            Icons.mail_outline_rounded,
                            size: 20,
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? LuminaTokens.turquesa
                                : LuminaTokens.verdeProfundo,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.membersInviteCardTitle,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${i.role == SpaceRole.admin ? t.roleAdmin : t.roleMember} · ${t.membersInviteExpires(formatDay(i.expiresAt))}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: t.membersInviteCopyCode,
                          onPressed: () => copyInviteCode(context, i.token),
                          icon: const Icon(Icons.copy),
                        ),
                        IconButton(
                          key: Key('members-invite-revoke-${i.id}'),
                          tooltip: t.membersInviteRevoke,
                          onPressed: () => _revokeInvite(context, ref, i),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? LuminaTokens.escuroSuperficie
                            : LuminaTokens.marfim,
                        borderRadius: BorderRadius.circular(LuminaRadius.sm),
                      ),
                      child: Row(
                        children: [
                          Text(
                            '${t.membersInviteCode}: ',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          Expanded(
                            child: SelectionArea(
                              child: Text(
                                i.token,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _InviteCreatedDialog extends StatelessWidget {
  const _InviteCreatedDialog({required this.invite});
  final SpaceInvite invite;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final httpLink = inviteHttpLink(invite.token);
    return AlertDialog(
      title: Text(t.membersInviteTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.membersInviteHint),
          const SizedBox(height: 12),
          SelectionArea(
            child: Text(
              invite.token,
              key: const Key('members-invite-token'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (httpLink != null) ...[
            const SizedBox(height: 8),
            SelectionArea(
              child: Text(
                httpLink,
                key: const Key('members-invite-http-link'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const Key('members-invite-copy-code'),
          onPressed: () => copyInviteCode(context, invite.token),
          child: Text(t.membersInviteCopyCode),
        ),
        TextButton(
          key: const Key('members-invite-copy-link'),
          onPressed: () => copyInviteLink(context, invite.token),
          child: Text(t.membersInviteCopyLink),
        ),
        FilledButton(
          key: const Key('members-invite-done'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.close),
        ),
      ],
    );
  }
}

Future<void> copyInviteCode(BuildContext context, String token) async {
  final t = AppLocalizations.of(context);
  await Clipboard.setData(ClipboardData(text: token));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(t.membersInviteCopiedCode)));
}

Future<void> copyInviteLink(BuildContext context, String token) async {
  final t = AppLocalizations.of(context);
  await Clipboard.setData(ClipboardData(text: inviteShareLink(token)));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(t.membersInviteCopiedLink)));
}

class _Message extends StatelessWidget {
  const _Message({
    required this.text,
    required this.action,
    required this.onAction,
  });
  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: onAction, child: Text(action)),
        ],
      ),
    ),
  );
}

class _AdjustPointsDialog extends ConsumerStatefulWidget {
  const _AdjustPointsDialog({required this.spaceId, required this.member});
  final String spaceId;
  final SpaceMember member;

  @override
  ConsumerState<_AdjustPointsDialog> createState() =>
      _AdjustPointsDialogState();
}

class _AdjustPointsDialogState extends ConsumerState<_AdjustPointsDialog> {
  final _form = GlobalKey<FormState>();
  final _points = TextEditingController();
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _points.dispose();
    _note.dispose();
    super.dispose();
  }

  int? _parsePoints(String? raw) {
    final v = int.tryParse((raw ?? '').trim());
    if (v == null || v == 0 || v.abs() > kMaxPointsAdjust) return null;
    return v;
  }

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    final pts = _parsePoints(_points.text);
    if (pts == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(pointsRepositoryProvider)
          .adjust(
            spaceId: widget.spaceId,
            userId: widget.member.userId,
            points: pts,
            note: _note.text.trim(),
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = friendlyErrorMessage(
            t,
            e,
            fallback: t.membersAdjustError,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.membersAdjustPointsTitle),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(memberDisplayName(widget.member, t.dashUnknownMember)),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('adjust-points-value'),
              controller: _points,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: InputDecoration(
                labelText: t.membersAdjustPointsField,
              ),
              validator: (v) =>
                  _parsePoints(v) == null ? t.membersAdjustPointsInvalid : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('adjust-points-note'),
              controller: _note,
              maxLength: 200,
              decoration: InputDecoration(labelText: t.membersAdjustNoteField),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? t.membersAdjustNoteRequired : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('adjust-points-save'),
          onPressed: _busy ? null : _save,
          child: Text(t.membersAdjustSave),
        ),
      ],
    );
  }
}

bool _isLastAdminError(Object e) {
  final s = e.toString().toLowerCase();
  return s.contains('pelo menos um admin') || s.contains('último admin');
}

/// Passa a posse a [member], com confirmação (R-56). Usado pelo menu do
/// membro e pelo aviso ao dono que tenta sair (J3).
Future<void> _confirmTransferOwnership(
  BuildContext context,
  WidgetRef ref,
  String spaceId,
  SpaceMember member,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final t = AppLocalizations.of(context);
  final name = memberDisplayName(member, t.dashUnknownMember);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t.membersTransferTitle),
      content: Text(
        t.membersTransferBody(name),
        key: const Key('members-transfer-body'),
      ),
      actions: [
        TextButton(
          key: const Key('members-transfer-cancel'),
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('members-transfer-confirm'),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(t.membersTransfer),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await container
        .read(spaceMembersRepositoryProvider)
        .transferOwnership(spaceId: spaceId, newOwnerUserId: member.userId);
    container.invalidate(spaceMembersForSpaceProvider(spaceId));
    container.invalidate(mySpacesProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.membersTransferSuccess)));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(t, e, fallback: t.membersTransferError),
          ),
        ),
      );
    }
  }
}

/// O dono não pode sair antes de passar a posse (decisão 29, R-56).
/// Mostra a explicação e, se houver outros membros, leva à passagem de posse.
Future<void> _showOwnerMustTransfer(
  BuildContext context,
  WidgetRef ref,
  String spaceId,
  List<SpaceMember> others,
) async {
  final t = AppLocalizations.of(context);
  final transfer = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t.membersLeaveOwnerTitle),
      content: Text(
        t.membersLeaveOwnerBody,
        key: const Key('members-leave-owner-body'),
      ),
      actions: [
        TextButton(
          key: const Key('members-leave-owner-close'),
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(t.close),
        ),
        if (others.isNotEmpty)
          FilledButton(
            key: const Key('members-leave-owner-transfer'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.membersTransfer),
          ),
      ],
    ),
  );
  if (transfer != true || !context.mounted) return;
  SpaceMember? target;
  if (others.length == 1) {
    target = others.single;
  } else {
    target = await showDialog<SpaceMember>(
      context: context,
      builder: (ctx) => SimpleDialog(
        key: const Key('members-leave-owner-pick'),
        title: Text(t.membersLeaveOwnerPick),
        children: [
          for (final m in others)
            SimpleDialogOption(
              key: Key('members-leave-owner-pick-${m.userId}'),
              onPressed: () => Navigator.of(ctx).pop(m),
              child: Text(memberDisplayName(m, t.dashUnknownMember)),
            ),
        ],
      ),
    );
  }
  if (target == null || !context.mounted) return;
  await _confirmTransferOwnership(context, ref, spaceId, target);
}

Future<void> _leaveSpace(
  BuildContext context,
  WidgetRef ref,
  String spaceId, {
  required bool isOwner,
  required List<SpaceMember> others,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final t = AppLocalizations.of(context);
  if (isOwner) {
    // Não chama a saída: o dono tem de passar a posse primeiro.
    await _showOwnerMustTransfer(context, ref, spaceId, others);
    return;
  }
  int balanceCents = 0;
  try {
    final dash = await container.read(myDashboardProvider(spaceId).future);
    balanceCents = dash.balanceCents;
  } catch (_) {
    // Se o painel não carregar, deixa prosseguir com a confirmação normal.
  }
  if (!context.mounted) return;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogCtx) => AlertDialog(
      title: Text(t.membersLeaveTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.membersLeaveBody),
          if (balanceCents != 0) ...[
            const SizedBox(height: 12),
            Text(
              t.membersLeaveBalanceWarning(formatEuros(balanceCents)),
              key: const Key('members-leave-balance-warning'),
              style: TextStyle(
                color: Theme.of(dialogCtx).colorScheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogCtx).pop(false),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('members-leave-confirm'),
          onPressed: () => Navigator.of(dialogCtx).pop(true),
          child: Text(t.membersLeaveConfirm),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await container.read(spaceMembersRepositoryProvider).leaveSpace(spaceId);
    await container.read(currentSpaceProvider.notifier).select(null);
    container.invalidate(mySpacesProvider);
    if (context.mounted) {
      GoRouter.maybeOf(context)?.go(AppRoutes.spaces);
    }
  } catch (e) {
    if (!context.mounted) return;
    final msg = _isLastAdminError(e)
        ? t.membersLeaveLastAdmin
        : friendlyErrorMessage(t, e, fallback: t.membersLeaveError);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

Future<void> _revokeInvite(
  BuildContext context,
  WidgetRef ref,
  SpaceInvite invite,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final t = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t.membersInviteRevokeTitle),
      content: Text(t.membersInviteRevokeBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('members-invite-revoke-confirm'),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(t.membersInviteRevoke),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await container
        .read(spaceInvitesRepositoryProvider)
        .revoke(spaceId: invite.spaceId, inviteId: invite.id);
    container.invalidate(pendingInvitesForSpaceProvider(invite.spaceId));
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.membersInviteRevoked)));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(t, e, fallback: t.membersInviteRevokeError),
          ),
        ),
      );
    }
  }
}

class _CreateInviteRoleDialog extends StatefulWidget {
  const _CreateInviteRoleDialog();

  @override
  State<_CreateInviteRoleDialog> createState() =>
      _CreateInviteRoleDialogState();
}

class _CreateInviteRoleDialogState extends State<_CreateInviteRoleDialog> {
  SpaceRole _role = SpaceRole.member;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.membersInvite),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.membersInviteRoleLabel),
          const SizedBox(height: 12),
          SegmentedButton<SpaceRole>(
            key: const Key('members-invite-role'),
            segments: [
              ButtonSegment(value: SpaceRole.member, label: Text(t.roleMember)),
              ButtonSegment(value: SpaceRole.admin, label: Text(t.roleAdmin)),
            ],
            selected: {_role},
            onSelectionChanged: (s) => setState(() => _role = s.first),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('members-invite-create-confirm'),
          onPressed: () => Navigator.of(context).pop(_role),
          child: Text(t.membersInviteCreateConfirm),
        ),
      ],
    );
  }
}
