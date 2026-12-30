import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/maintenance_repository.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/floorplan.dart';
import '../../domain/models/maintenance.dart';
import '../../domain/models/space_member.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_item_card.dart';
import '../../shared/widgets/lumina_item_menu.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../space_life/space_page.dart';

const _maxTitleLength = 120;

/// Manutenção preventiva: o que há para manter e, para os admins, os avisos da
/// Luma à espera de resposta. Vai dentro de uma lista.
class MaintenanceSection extends ConsumerWidget {
  const MaintenanceSection({
    super.key,
    required this.spaceId,
    required this.members,
    required this.isAdmin,
  });

  final String spaceId;
  final List<SpaceMember> members;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = maintenanceForSpaceProvider(spaceId);
    // Sem a planta, a manutenção vê-se na mesma, só sem a divisão.
    final zones =
        ref.watch(zonesForSpaceProvider(spaceId)).value ?? const <Zone>[];
    void add() => openDialog<bool>(
      context,
      barrierDismissible: false,
      builder: (_) => _MaintenanceForm(spaceId: spaceId),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LuminaSectionHeader(
          title: t.maintenanceTitle,
          subtitle: t.maintenanceHint,
          showAccent: true,
        ),
        SpaceSectionAsync(
          value: ref.watch(p),
          errorMessage: t.maintenanceLoadError,
          onRetry: () => ref.invalidate(p),
          builder: (board) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (board.proposals.isNotEmpty) ...[
                LuminaSectionHeader(title: t.maintenancePending),
                LuminaCardGrid(
                  children: [
                    for (final proposal in board.proposals)
                      _ProposalCard(
                        key: Key('maintenance-proposal-${proposal.id}'),
                        spaceId: spaceId,
                        proposal: proposal,
                        members: members,
                      ),
                  ],
                ),
              ],
              if (board.items.isEmpty)
                LuminaEmptyState(
                  key: const Key('maintenance-empty'),
                  icon: Icons.build_outlined,
                  title: t.maintenanceEmpty,
                  subtitle: isAdmin
                      ? t.maintenanceEmptyAdmin
                      : t.maintenanceEmptyMember,
                  actionLabel: isAdmin ? t.maintenanceAdd : null,
                  actionIcon: Icons.add,
                  actionKey: const Key('maintenance-add'),
                  onAction: isAdmin ? add : null,
                )
              else ...[
                LuminaSectionHeader(title: t.maintenanceList),
                LuminaCardGrid(
                  children: [
                    for (final item in board.items)
                      _ItemCard(
                        key: Key('maintenance-item-${item.id}'),
                        spaceId: spaceId,
                        item: item,
                        zone: zones
                            .where((z) => z.id == item.zoneId)
                            .firstOrNull,
                        isAdmin: isAdmin,
                      ),
                  ],
                ),
                if (isAdmin) ...[
                  const SizedBox(height: LuminaSpacing.sm),
                  LuminaCardAction(
                    child: OutlinedButton.icon(
                      key: const Key('maintenance-add'),
                      onPressed: add,
                      icon: const Icon(Icons.add),
                      label: Text(t.maintenanceAdd),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

DateTime _today(WidgetRef ref) {
  final now = ref.read(clockProvider)();
  return DateTime(now.year, now.month, now.day);
}

/// Aviso à espera de resposta. Só os admins os recebem.
class _ProposalCard extends ConsumerWidget {
  const _ProposalCard({
    super.key,
    required this.spaceId,
    required this.proposal,
    required this.members,
  });

  final String spaceId;
  final MaintenanceProposal proposal;
  final List<SpaceMember> members;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final day = formatDay(proposal.dueOn);
    void open(Widget dialog) =>
        openDialog<bool>(context, builder: (_) => dialog);
    return LuminaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: LuminaSpacing.sm,
        children: [
          Text(proposal.title, style: text.titleSmall),
          Text(
            proposal.dueOn.isBefore(_today(ref))
                ? t.maintenanceProposalLate(day)
                : t.maintenanceProposalDue(day),
          ),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: LuminaSpacing.sm,
            overflowSpacing: LuminaSpacing.sm,
            children: [
              TextButton(
                key: Key('maintenance-skip-${proposal.id}'),
                onPressed: () =>
                    open(_SkipDialog(spaceId: spaceId, proposal: proposal)),
                child: Text(
                  t.maintenanceSkip,
                  semanticsLabel: t.maintenanceActionFor(
                    t.maintenanceSkip,
                    proposal.title,
                  ),
                ),
              ),
              FilledButton(
                key: Key('maintenance-accept-${proposal.id}'),
                onPressed: () => open(
                  _AcceptDialog(
                    spaceId: spaceId,
                    proposal: proposal,
                    members: members,
                  ),
                ),
                child: Text(
                  t.maintenanceAccept,
                  semanticsLabel: t.maintenanceActionFor(
                    t.maintenanceAccept,
                    proposal.title,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// O que os três diálogos têm em comum: gravar uma vez, dizer o que falhou sem
/// fechar e reler tudo no fim.
mixin _SaveState<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  bool busy = false;
  String? error;

  Future<void> save(
    String spaceId,
    Future<void> Function(MaintenanceRepository repository) action, {
    String? done,
    bool creating = false,
  }) async {
    if (busy) return;
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      busy = true;
      error = null;
    });
    void refresh() {
      container
        ..invalidate(maintenanceForSpaceProvider(spaceId))
        ..invalidate(tasksForSpaceProvider(spaceId))
        ..invalidate(myDashboardProvider(spaceId))
        ..invalidate(spaceDashboardProvider(spaceId));
    }

    try {
      await action(container.read(maintenanceRepositoryProvider));
      refresh();
      if (!mounted) return;
      closeDialog(context, true);
      if (done != null && messenger.mounted) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(done)));
      }
    } catch (e) {
      // Outro admin pode ter respondido antes: por trás já se vê como ficou.
      refresh();
      if (!mounted) return;
      setState(() {
        busy = false;
        error = friendlyErrorMessage(
          t,
          e,
          fallback: t.maintenanceSaveError,
          creating: creating,
        );
      });
    }
  }
}

class _AcceptDialog extends ConsumerStatefulWidget {
  const _AcceptDialog({
    required this.spaceId,
    required this.proposal,
    required this.members,
  });

  final String spaceId;
  final MaintenanceProposal proposal;
  final List<SpaceMember> members;

  @override
  ConsumerState<_AcceptDialog> createState() => _AcceptDialogState();
}

class _AcceptDialogState extends ConsumerState<_AcceptDialog> with _SaveState {
  String? _assigneeId;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaFormDialog(
      title: t.maintenanceAcceptTitle,
      icon: Icons.task_alt_rounded,
      busy: busy,
      error: error,
      errorKey: const Key('maintenance-error'),
      submitLabel: t.maintenanceAccept,
      submitKey: const Key('maintenance-accept-ok'),
      onSubmit: () => save(
        widget.spaceId,
        (r) => r.accept(widget.proposal.id, assigneeId: _assigneeId),
        done: t.maintenanceAccepted,
      ),
      children: [
        Text(t.maintenanceAcceptBody(widget.proposal.title)),
        luminaDropdown<String?>(
          context,
          key: const Key('maintenance-assignee'),
          label: t.maintenanceAssignee,
          value: _assigneeId,
          options: [
            (null, t.maintenanceAssigneeLater),
            for (final m in widget.members) (m.userId, m.displayName),
          ],
          onChanged: busy ? null : (id) => setState(() => _assigneeId = id),
        ),
      ],
    );
  }
}

class _SkipDialog extends ConsumerStatefulWidget {
  const _SkipDialog({required this.spaceId, required this.proposal});

  final String spaceId;
  final MaintenanceProposal proposal;

  @override
  ConsumerState<_SkipDialog> createState() => _SkipDialogState();
}

class _SkipDialogState extends ConsumerState<_SkipDialog> with _SaveState {
  DateTime? _next;

  Future<void> _pick() async {
    final today = _today(ref);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final picked = await pickLuminaDate(
      context,
      initialDate: _next ?? tomorrow,
      firstDate: tomorrow,
      lastDate: DateTime(today.year + 5, today.month, today.day),
    );
    if (picked != null && mounted) setState(() => _next = picked);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaFormDialog(
      title: t.maintenanceSkipTitle,
      icon: Icons.skip_next_rounded,
      busy: busy,
      error: error,
      errorKey: const Key('maintenance-error'),
      submitLabel: t.maintenanceSkip,
      submitKey: const Key('maintenance-skip-ok'),
      onSubmit: () => save(
        widget.spaceId,
        (r) => r.skip(widget.proposal.id, next: _next),
        done: t.maintenanceSkipped,
      ),
      children: [
        Text(t.maintenanceSkipBody(widget.proposal.title)),
        LuminaDateField(
          key: const Key('maintenance-next'),
          label: t.maintenanceSkipNext,
          value: _next == null ? t.maintenanceSkipNextNone : formatDay(_next!),
          onTap: busy ? null : _pick,
          onClear: busy || _next == null
              ? null
              : () => setState(() => _next = null),
          clearTooltip: t.maintenanceClearDate,
        ),
      ],
    );
  }
}

class _ItemCard extends ConsumerWidget {
  const _ItemCard({
    super.key,
    required this.spaceId,
    required this.item,
    required this.zone,
    required this.isAdmin,
  });

  final String spaceId;
  final MaintenanceItem item;
  final Zone? zone;
  final bool isAdmin;

  Future<void> _remove(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final confirmed = await confirmAction(
      context,
      title: t.maintenanceRemoveTitle(item.title),
      body: t.maintenanceRemoveBody,
      confirmLabel: t.maintenanceRemove,
      confirmKey: const Key('maintenance-remove-ok'),
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await runSpaceAction(
      context,
      action: () =>
          container.read(maintenanceRepositoryProvider).remove(item.id),
      refresh: () => container.invalidate(maintenanceForSpaceProvider(spaceId)),
      fallback: t.maintenanceSaveError,
      done: t.maintenanceRemoved,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final late = item.active && item.nextDueOn.isBefore(_today(ref));
    final day = formatDay(item.nextDueOn);
    final details = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return LuminaItemCard(
      leading: LuminaIconTile(
        Icons.build_outlined,
        tone: late ? LuminaBadgeTone.warning : LuminaBadgeTone.success,
      ),
      title: item.title,
      menu: !isAdmin
          ? null
          : LuminaItemMenu(
              key: Key('maintenance-menu-${item.id}'),
              itemName: item.title,
              actions: [
                LuminaMenuAction(
                  key: Key('maintenance-edit-${item.id}'),
                  icon: Icons.edit_outlined,
                  label: t.maintenanceEdit,
                  onSelected: () => openDialog<bool>(
                    context,
                    barrierDismissible: false,
                    builder: (_) =>
                        _MaintenanceForm(spaceId: spaceId, item: item),
                  ),
                ),
                LuminaMenuAction(
                  key: Key('maintenance-remove-${item.id}'),
                  icon: Icons.delete_outline,
                  label: t.maintenanceRemove,
                  destructive: true,
                  onSelected: () => _remove(context),
                ),
              ],
            ),
      children: [
        Text(switch (item.active) {
          false => t.maintenancePaused,
          _ when late => t.maintenanceLate(day),
          _ => t.maintenanceNext(day),
        }),
        Text(
          [
            t.maintenanceEvery(item.everyUnit.name, item.everyCount),
            if (zone != null) zoneLabel(t, zone!.name),
            if (item.lastDoneOn case final last?)
              t.maintenanceLast(formatDay(last)),
          ].join(' · '),
          style: details,
        ),
      ],
    );
  }
}

/// Juntar, a partir de um modelo ou do zero, e mudar.
class _MaintenanceForm extends ConsumerStatefulWidget {
  const _MaintenanceForm({required this.spaceId, this.item});

  final String spaceId;
  final MaintenanceItem? item;

  @override
  ConsumerState<_MaintenanceForm> createState() => _MaintenanceFormState();
}

class _MaintenanceFormState extends ConsumerState<_MaintenanceForm>
    with _SaveState {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.item?.title);
  late final _count = TextEditingController(
    text: '${widget.item?.everyCount ?? 6}',
  );
  late final _points = TextEditingController(
    text: '${widget.item?.points ?? 10}',
  );
  late MaintenanceUnit _unit = widget.item?.everyUnit ?? MaintenanceUnit.month;
  late String? _zoneId = widget.item?.zoneId;
  late DateTime? _lastDoneOn = widget.item?.lastDoneOn;
  late bool _active = widget.item?.active ?? true;
  String? _templateKey;

  @override
  void dispose() {
    _title.dispose();
    _count.dispose();
    _points.dispose();
    super.dispose();
  }

  /// Preenche o nome e o intervalo, que ficam à mão para mudar.
  void _useTemplate(AppLocalizations t, MaintenanceTemplate? template) =>
      setState(() {
        _templateKey = template?.key;
        if (template == null) return;
        _title.text = t.maintenanceTemplateName(template.key);
        _count.text = '${template.everyCount}';
        _unit = template.everyUnit;
      });

  Future<void> _pickLastDone() async {
    final today = _today(ref);
    final picked = await pickLuminaDate(
      context,
      initialDate: _lastDoneOn ?? today,
      firstDate: DateTime(today.year - 20),
      lastDate: today,
    );
    if (picked != null && mounted) setState(() => _lastDoneOn = picked);
  }

  Future<void> _submit() async {
    if (busy || !validateForm(_form)) return;
    // Uma divisão entretanto apagada não se volta a gravar.
    final zones = ref.read(zonesForSpaceProvider(widget.spaceId)).value;
    final draft = MaintenanceDraft(
      title: _title.text,
      points: int.parse(_points.text),
      everyCount: int.parse(_count.text),
      everyUnit: _unit,
      templateKey: _templateKey,
      zoneId: zones == null || zones.any((z) => z.id == _zoneId)
          ? _zoneId
          : null,
      lastDoneOn: _lastDoneOn,
      active: _active,
    );
    final item = widget.item;
    await save(
      widget.spaceId,
      (r) => item == null
          ? r.create(widget.spaceId, draft)
          : r.update(item.id, draft),
      creating: item == null,
    );
  }

  static bool _between(String? raw, int min, int max) {
    final value = int.tryParse(raw ?? '');
    return value != null && value >= min && value <= max;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final zones =
        ref.watch(zonesForSpaceProvider(widget.spaceId)).value ??
        const <Zone>[];
    return LuminaFormDialog(
      title: widget.item == null ? t.maintenanceAdd : t.maintenanceEdit,
      icon: Icons.build_outlined,
      formKey: _form,
      busy: busy,
      error: error,
      errorKey: const Key('maintenance-error'),
      submitLabel: t.lumaRuleSave,
      submitKey: const Key('maintenance-save'),
      onSubmit: _submit,
      children: [
        if (widget.item == null) _templates(t),
        TextFormField(
          key: const Key('maintenance-title'),
          controller: _title,
          enabled: !busy,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: t.maintenanceName),
          validator: (value) {
            final length = (value ?? '').trim().length;
            return length < 1 || length > _maxTitleLength
                ? t.maintenanceNameInvalid
                : null;
          },
        ),
        TextFormField(
          key: const Key('maintenance-count'),
          controller: _count,
          enabled: !busy,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: t.maintenanceCount),
          validator: (value) =>
              _between(value, 1, 365) ? null : t.maintenanceCountInvalid,
        ),
        luminaDropdown<MaintenanceUnit>(
          context,
          // A chave muda com o modelo, para o campo mostrar a unidade dele.
          key: ValueKey(('maintenance-unit', _templateKey)),
          label: t.maintenanceUnit,
          value: _unit,
          options: [
            for (final unit in MaintenanceUnit.values)
              (unit, t.maintenanceUnitName(unit.name)),
          ],
          onChanged: busy ? null : (unit) => setState(() => _unit = unit!),
        ),
        LuminaDateField(
          key: const Key('maintenance-last'),
          label: t.maintenanceLastDone,
          value: _lastDoneOn == null
              ? t.maintenanceLastDoneNone
              : formatDay(_lastDoneOn!),
          onTap: busy ? null : _pickLastDone,
          onClear: busy || _lastDoneOn == null
              ? null
              : () => setState(() => _lastDoneOn = null),
          clearTooltip: t.maintenanceClearDate,
        ),
        if (zones.isNotEmpty)
          luminaDropdown<String?>(
            context,
            key: const Key('maintenance-zone'),
            label: t.tasksZone,
            value: zones.any((z) => z.id == _zoneId) ? _zoneId : null,
            options: [
              (null, t.dashNoZone),
              for (final zone in zones) (zone.id, zoneLabel(t, zone.name)),
            ],
            onChanged: busy ? null : (id) => setState(() => _zoneId = id),
          ),
        TextFormField(
          key: const Key('maintenance-points'),
          controller: _points,
          enabled: !busy,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: t.lumaRulePoints),
          validator: (value) =>
              _between(value, 0, 100) ? null : t.lumaRulePointsInvalid,
        ),
        if (widget.item != null)
          SwitchListTile(
            key: const Key('maintenance-active'),
            contentPadding: EdgeInsets.zero,
            title: Text(t.maintenanceActive),
            value: _active,
            onChanged: busy ? null : (on) => setState(() => _active = on),
          ),
      ],
    );
  }

  /// Os 12 modelos, com os deste tipo de espaço primeiro. Sem eles, escreve-se
  /// à mão.
  Widget _templates(AppLocalizations t) {
    final kind = ref
        .watch(mySpacesProvider)
        .value
        ?.where((s) => s.id == widget.spaceId)
        .firstOrNull
        ?.kind;
    final all =
        ref.watch(maintenanceCatalogProvider).value ??
        const <MaintenanceTemplate>[];
    if (all.isEmpty) return const SizedBox.shrink();
    final sorted = [
      ...all.where((template) => template.spaceKind == kind),
      ...all.where((template) => template.spaceKind != kind),
    ];
    return luminaDropdown<String?>(
      context,
      key: const Key('maintenance-template'),
      label: t.maintenanceTemplate,
      value: _templateKey,
      options: [
        (null, t.maintenanceCustom),
        for (final template in sorted)
          (template.key, t.maintenanceTemplateName(template.key)),
      ],
      onChanged: busy
          ? null
          : (key) => _useTemplate(
              t,
              sorted.where((template) => template.key == key).firstOrNull,
            ),
    );
  }
}
