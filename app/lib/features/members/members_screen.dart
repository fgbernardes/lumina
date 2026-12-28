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
import '../../core/theme/lumina_palette.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_back_button.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../../shared/widgets/lumina_item_menu.dart';
import '../../shared/widgets/lumina_page_list.dart';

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
      final role = await openDialog<SpaceRole>(
        context,
        builder: (_) => const _CreateInviteRoleDialog(),
      );
      if (role == null || !mounted) return;
      final invite = await container
          .read(spaceInvitesRepositoryProvider)
          .create(spaceId: spaceId, role: role);
      container.invalidate(pendingInvitesForSpaceProvider(spaceId));
      if (!mounted) return;
      await openDialog<void>(
        context,
        builder: (_) => _InviteCreatedDialog(invite: invite),
      );
    } catch (e) {
      if (!mounted) return;
      // Se afinal ficou guardado, já aparece quando se fechar o aviso.
      if (mayHaveBeenSaved(e)) {
        container.invalidate(pendingInvitesForSpaceProvider(spaceId));
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              t,
              e,
              fallback: t.membersInviteCreateError,
              creating: true,
            ),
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
          title: LuminaFitText(t.navMembers, oneLine: true),
        ),
        body: LuminaEmptyState(
          showLogo: true,
          title: t.dashNoSpace,
          actionLabel: t.dashChooseSpace,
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
        title: LuminaFitText(t.navMembers, oneLine: true),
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
    // Ouvidos aqui em cima para ficarem em memória: ouvidos só na secção deles,
    // voltavam a ser pedidos (e a lista saltava) sempre que ela saía do ecrã.
    if (isAdmin) ref.watch(pendingInvitesForSpaceProvider(spaceId));
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(spaceMembersForSpaceProvider(spaceId));
        ref.invalidate(avatarsProvider);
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
        loading: () => const LuminaLoading(),
        error: (e, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            LuminaLoadError(
              message: t.membersLoadError,
              error: e,
              onRetry: () =>
                  ref.invalidate(spaceMembersForSpaceProvider(spaceId)),
            ),
          ],
        ),
        data: (items) {
          return LuminaPageList(
            physics: const AlwaysScrollableScrollPhysics(),
            top: LuminaSpacing.sm,
            children: [
              if (items.isEmpty)
                LuminaEmptyState(
                  key: const Key('members-empty'),
                  icon: Icons.group_outlined,
                  title: t.membersEmpty,
                )
              else
                LuminaCardGrid(
                  children: [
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
                  ],
                ),
              if (isAdmin) _PendingInvites(spaceId: spaceId),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 8),
              Center(
                child: OutlinedButton.icon(
                  key: const Key('members-leave-space'),
                  icon: const Icon(Icons.exit_to_app),
                  label: Text(t.membersLeaveSpace),
                  onPressed: _leaving ? null : () => _leave(items),
                ),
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

  Future<void> _openAdjustPoints(SpaceMember member) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await openDialog<bool>(
      context,
      barrierDismissible: false,
      builder: (_) =>
          _AdjustPointsDialog(spaceId: widget.spaceId, member: member),
    );
    if (ok != true) return;
    container.invalidate(myPointsEventsProvider(widget.spaceId));
    container.invalidate(myDashboardProvider(widget.spaceId));
    container.invalidate(spaceDashboardProvider(widget.spaceId));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.membersAdjustSuccess)));
    }
  }

  Future<void> _changeRole(SpaceMember member, SpaceRole nextRole) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final name = memberDisplayName(member, t.dashUnknownMember);
    final promoting = nextRole == SpaceRole.admin;
    final ok = await confirmAction(
      context,
      title: promoting ? t.membersPromoteTitle : t.membersDemoteTitle,
      body: promoting ? t.membersPromoteBody(name) : t.membersDemoteBody(name),
      confirmKey: const Key('members-role-confirm'),
      confirmLabel: promoting ? t.membersPromote : t.membersDemote,
    );
    if (!ok || !mounted || _busy) return;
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
    final ok = await confirmAction(
      context,
      title: t.membersRemoveTitle,
      body: t.membersRemoveBody(name),
      confirmKey: const Key('members-remove-confirm'),
      confirmLabel: t.membersRemove,
      destructive: true,
    );
    if (!ok || !mounted || _busy) return;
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
    if (_busy) return;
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

    final pointsColor = isDark
        ? context.palette.amber
        : theme.colorScheme.primary;
    final adjustPoints = !widget.isAdmin
        ? null
        : Tooltip(
            message: t.membersAdjustPoints,
            child: OutlinedButton.icon(
              key: Key('members-adjust-points-${member.userId}'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                side: BorderSide(color: pointsColor, width: 1.2),
                foregroundColor: pointsColor,
              ),
              onPressed: _busy ? null : () => _openAdjustPoints(member),
              icon: const Icon(Icons.stars_rounded, size: 18),
              label: Text(t.membersAdjustPointsShort),
            ),
          );

    return LuminaCard(
      key: Key('members-card-${member.userId}'),
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        key: Key('members-item-${member.userId}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // Num telemóvel, com o botão dos pontos ao lado, o nome partia
              // a meio: aí o botão passa para baixo dele.
              final letter = MediaQuery.textScalerOf(context).scale(1);
              final roomy = constraints.maxWidth >= 400 * letter;
              return Row(
                crossAxisAlignment: roomy
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  // O nome vem logo a seguir em texto.
                  ExcludeSemantics(
                    child: LuminaMemberAvatar(
                      name: rawName,
                      userId: member.userId,
                      size: 46,
                    ),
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
                        if (!roomy && adjustPoints != null) ...[
                          const SizedBox(height: LuminaSpacing.sm),
                          adjustPoints,
                        ],
                      ],
                    ),
                  ),
                  if (roomy) ?adjustPoints,
                  if (widget.isAdmin && !member.isOwner)
                    LuminaItemMenu(
                      key: Key('members-actions-${member.userId}'),
                      itemName: rawName,
                      enabled: !_busy,
                      actions: [
                        if (member.role == SpaceRole.member)
                          LuminaMenuAction(
                            key: Key('members-promote-${member.userId}'),
                            icon: Icons.admin_panel_settings_outlined,
                            label: t.membersPromote,
                            onSelected: () =>
                                _changeRole(member, SpaceRole.admin),
                          )
                        else
                          LuminaMenuAction(
                            key: Key('members-demote-${member.userId}'),
                            icon: Icons.person_outline,
                            label: t.membersDemote,
                            onSelected: () =>
                                _changeRole(member, SpaceRole.member),
                          ),
                        if (widget.viewerIsOwner && !isSelf)
                          LuminaMenuAction(
                            key: Key('members-transfer-${member.userId}'),
                            icon: Icons.key_outlined,
                            label: t.membersTransfer,
                            onSelected: () => _transferOwnership(member),
                          ),
                        if (!isSelf)
                          LuminaMenuAction(
                            key: Key('members-remove-${member.userId}'),
                            icon: Icons.person_remove_outlined,
                            label: t.membersRemove,
                            destructive: true,
                            onSelected: () => _removeMember(member),
                          ),
                      ],
                    ),
                ],
              );
            },
          ),
          if (isSelf || canEdit) ...[
            const SizedBox(height: 10),
            Material(
              color: context.palette.inset,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LuminaRadius.sm),
                side: BorderSide(color: context.palette.borderSoft),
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

class _PendingInvites extends ConsumerStatefulWidget {
  const _PendingInvites({required this.spaceId});
  final String spaceId;

  @override
  ConsumerState<_PendingInvites> createState() => _PendingInvitesState();
}

class _PendingInvitesState extends ConsumerState<_PendingInvites> {
  /// Convites a ser revogados: o botão deles fica desativado.
  final _revoking = <String>{};

  Future<void> _revoke(SpaceInvite invite) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: t.membersInviteRevokeTitle,
      body: t.membersInviteRevokeBody,
      confirmKey: const Key('members-invite-revoke-confirm'),
      confirmLabel: t.membersInviteRevoke,
      destructive: true,
    );
    if (!ok || !mounted || !_revoking.add(invite.id)) return;
    setState(() {});
    try {
      await container
          .read(spaceInvitesRepositoryProvider)
          .revoke(spaceId: invite.spaceId, inviteId: invite.id);
      container.invalidate(pendingInvitesForSpaceProvider(invite.spaceId));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.membersInviteRevoked)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.membersInviteRevokeError),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _revoking.remove(invite.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = pendingInvitesForSpaceProvider(widget.spaceId);
    return ref
        .watch(p)
        .when(
          loading: () => const SizedBox(height: 16),
          error: (e, _) => LuminaInlineError(
            key: const Key('members-invites-error'),
            message: t.membersInvitesLoadError,
            error: e,
            onRetry: () => ref.invalidate(p),
          ),
          data: (items) => items.isEmpty
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LuminaSectionHeader(
                      key: const Key('members-invites'),
                      title: t.membersInvites,
                    ),
                    for (final i in items) _inviteCard(t, i),
                  ],
                ),
        );
  }

  Widget _inviteCard(AppLocalizations t, SpaceInvite invite) {
    final theme = Theme.of(context);
    final role = invite.role == SpaceRole.admin ? t.roleAdmin : t.roleMember;
    return LuminaCard(
      key: Key('members-invite-${invite.id}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: context.palette.tint,
                  borderRadius: BorderRadius.circular(LuminaRadius.sm),
                ),
                child: Icon(
                  Icons.mail_outline_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.membersInviteCardTitle,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$role · ${t.membersInviteExpires(formatDay(invite.expiresAt))}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('members-invite-revoke-${invite.id}'),
                tooltip: t.membersInviteRevoke,
                onPressed: _revoking.contains(invite.id)
                    ? null
                    : () => _revoke(invite),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
            decoration: BoxDecoration(
              color: context.palette.inset,
              borderRadius: BorderRadius.circular(LuminaRadius.sm),
            ),
            child: Row(
              children: [
                Text(
                  '${t.membersInviteCode}: ',
                  style: theme.textTheme.labelMedium,
                ),
                Expanded(
                  child: SelectionArea(
                    child: Text(
                      invite.token,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                IconButton(
                  key: Key('members-invite-copy-${invite.id}'),
                  tooltip: t.membersInviteCopyCode,
                  onPressed: () => copyInviteCode(context, invite.token),
                  icon: const Icon(Icons.copy),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InviteCreatedDialog extends StatefulWidget {
  const _InviteCreatedDialog({required this.invite});
  final SpaceInvite invite;

  @override
  State<_InviteCreatedDialog> createState() => _InviteCreatedDialogState();
}

class _InviteCreatedDialogState extends State<_InviteCreatedDialog> {
  /// O aviso de que copiou aparece aqui dentro: uma barra ao fundo do ecrã
  /// ficava por trás do diálogo.
  String? _copied;

  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) setState(() => _copied = message);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final token = widget.invite.token;
    final httpLink = inviteHttpLink(token);
    return AlertDialog(
      scrollable: true,
      title: LuminaDialogTitle(
        t.membersInviteTitle,
        icon: Icons.person_add_alt_1_outlined,
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(t.membersInviteHint),
          SelectionArea(
            child: Text(
              token,
              key: const Key('members-invite-token'),
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (httpLink != null)
            SelectionArea(
              child: Text(
                httpLink,
                key: const Key('members-invite-http-link'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (_copied != null)
            Semantics(
              liveRegion: true,
              child: Text(
                _copied!,
                key: const Key('members-invite-copied'),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('members-invite-copy-code'),
          onPressed: () => _copy(token, t.membersInviteCopiedCode),
          child: Text(t.membersInviteCopyCode),
        ),
        TextButton(
          key: const Key('members-invite-copy-link'),
          onPressed: () =>
              _copy(inviteShareLink(token), t.membersInviteCopiedLink),
          child: Text(t.membersInviteCopyLink),
        ),
        FilledButton(
          key: const Key('members-invite-done'),
          onPressed: () => closeDialog(context),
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
    if (_busy) return;
    final t = AppLocalizations.of(context);
    if (!validateForm(_form)) return;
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
      if (mounted) closeDialog(context, true);
    } catch (e) {
      if (mounted) {
        // Se afinal ficou guardado, já aparece quando se fechar o aviso.
        if (mayHaveBeenSaved(e)) {
          ref.invalidate(myPointsEventsProvider(widget.spaceId));
          ref.invalidate(myDashboardProvider(widget.spaceId));
          ref.invalidate(spaceDashboardProvider(widget.spaceId));
        }
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(
            t,
            e,
            fallback: t.membersAdjustError,
            creating: true,
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaFormDialog(
      title: t.membersAdjustPointsTitle,
      icon: Icons.star_rounded,
      formKey: _form,
      busy: _busy,
      error: _error,
      errorKey: const Key('adjust-points-error'),
      submitKey: const Key('adjust-points-save'),
      submitLabel: t.membersAdjustSave,
      onSubmit: _save,
      children: [
        Text(memberDisplayName(widget.member, t.dashUnknownMember)),
        TextFormField(
          key: const Key('adjust-points-value'),
          controller: _points,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          decoration: InputDecoration(
            labelText: t.membersAdjustPointsField,
            helperText: t.membersAdjustPointsHelp,
          ),
          validator: (v) =>
              _parsePoints(v) == null ? t.membersAdjustPointsInvalid : null,
        ),
        TextFormField(
          key: const Key('adjust-points-note'),
          controller: _note,
          maxLength: 200,
          decoration: InputDecoration(labelText: t.membersAdjustNoteField),
          validator: (v) =>
              (v ?? '').trim().isEmpty ? t.membersAdjustNoteRequired : null,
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
  final ok = await confirmAction(
    context,
    title: t.membersTransferTitle,
    body: t.membersTransferBody(name),
    bodyKey: const Key('members-transfer-body'),
    cancelKey: const Key('members-transfer-cancel'),
    confirmKey: const Key('members-transfer-confirm'),
    confirmLabel: t.membersTransfer,
  );
  if (!ok || !context.mounted) return;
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
  final transfer = await openDialog<bool>(
    context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: LuminaDialogTitle(
        t.membersLeaveOwnerTitle,
        icon: Icons.key_outlined,
      ),
      content: Text(
        t.membersLeaveOwnerBody,
        key: const Key('members-leave-owner-body'),
      ),
      actions: [
        TextButton(
          key: const Key('members-leave-owner-close'),
          onPressed: () => closeDialog(ctx, false),
          child: Text(t.close),
        ),
        if (others.isNotEmpty)
          FilledButton(
            key: const Key('members-leave-owner-transfer'),
            onPressed: () => closeDialog(ctx, true),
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
    target = await openDialog<SpaceMember>(
      context,
      builder: (ctx) => SimpleDialog(
        key: const Key('members-leave-owner-pick'),
        title: Text(t.membersLeaveOwnerPick),
        children: [
          for (final m in others)
            SimpleDialogOption(
              key: Key('members-leave-owner-pick-${m.userId}'),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              onPressed: () => closeDialog(ctx, m),
              child: _PickableMember(
                name: memberDisplayName(m, t.dashUnknownMember),
                userId: m.userId,
              ),
            ),
        ],
      ),
    );
  }
  if (target == null || !context.mounted) return;
  await _confirmTransferOwnership(context, ref, spaceId, target);
}

class _PickableMember extends StatelessWidget {
  const _PickableMember({required this.name, required this.userId});
  final String name;
  final String userId;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 36),
    child: Row(
      spacing: 12,
      children: [
        ExcludeSemantics(
          child: LuminaMemberAvatar(name: name, userId: userId, size: 36),
        ),
        Expanded(child: Text(name)),
      ],
    ),
  );
}

/// Confirma a saída e avisa de contas por acertar. O saldo é pedido de novo ao
/// abrir. Se não carregar, diz que não o conseguiu verificar em vez de calar.
class _LeaveSpaceDialog extends ConsumerStatefulWidget {
  const _LeaveSpaceDialog({required this.spaceId});
  final String spaceId;

  @override
  ConsumerState<_LeaveSpaceDialog> createState() => _LeaveSpaceDialogState();
}

class _LeaveSpaceDialogState extends ConsumerState<_LeaveSpaceDialog> {
  void _check() => ref.invalidate(myDashboardProvider(widget.spaceId));

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dash = ref.watch(myDashboardProvider(widget.spaceId));
    final cents = dash.value?.balanceCents ?? 0;
    final alert = TextStyle(color: scheme.error, fontWeight: FontWeight.w600);
    return AlertDialog(
      scrollable: true,
      title: LuminaDialogTitle(
        t.membersLeaveTitle,
        icon: Icons.logout,
        tone: LuminaBadgeTone.error,
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(t.membersLeaveBody),
          if (dash.isLoading)
            Text(
              t.membersLeaveBalanceChecking,
              key: const Key('members-leave-balance-checking'),
            )
          else if (dash.hasError) ...[
            LuminaLiveMessage(
              message: t.membersLeaveBalanceUnknown,
              child: Text(
                t.membersLeaveBalanceUnknown,
                key: const Key('members-leave-balance-unknown'),
                style: alert,
              ),
            ),
            OutlinedButton(
              key: const Key('members-leave-balance-retry'),
              onPressed: _check,
              child: Text(t.retry),
            ),
          ] else if (cents != 0)
            Text(
              t.membersLeaveBalanceWarning(formatEuros(cents)),
              key: const Key('members-leave-balance-warning'),
              style: alert,
            ),
        ],
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => closeDialog(context, false),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('members-leave-confirm'),
          style: luminaDestructiveStyle(context),
          onPressed: dash.isLoading ? null : () => closeDialog(context, true),
          child: Text(t.membersLeaveConfirm),
        ),
      ],
    );
  }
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
  final confirmed = await openDialog<bool>(
    context,
    builder: (_) => _LeaveSpaceDialog(spaceId: spaceId),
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
    return LuminaFormDialog(
      title: t.membersInvite,
      icon: Icons.person_add_alt_1_outlined,
      submitKey: const Key('members-invite-create-confirm'),
      submitLabel: t.membersInviteCreateConfirm,
      onSubmit: () => closeDialog(context, _role),
      children: [
        Text(t.membersInviteRoleLabel),
        SegmentedButton<SpaceRole>(
          key: const Key('members-invite-role'),
          // Um por baixo do outro quando a letra é grande e o ecrã estreito.
          direction:
              MediaQuery.sizeOf(context).width >=
                  MediaQuery.textScalerOf(context).scale(16) * 12
              ? Axis.horizontal
              : Axis.vertical,
          segments: [
            ButtonSegment(value: SpaceRole.member, label: Text(t.roleMember)),
            ButtonSegment(value: SpaceRole.admin, label: Text(t.roleAdmin)),
          ],
          selected: {_role},
          onSelectionChanged: (s) => setState(() => _role = s.first),
        ),
      ],
    );
  }
}
