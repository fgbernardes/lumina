import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/formatters.dart';
import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../data/repositories/luma_repository.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/floorplan.dart';
import '../../domain/models/luma.dart';
import '../../domain/models/space_member.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_illustrations.dart';

Future<void> showLumaRuleForm(
  BuildContext context,
  WidgetRef ref, {
  required String spaceId,
  required List<SpaceMember> members,
  TaskRule? rule,
}) async {
  await openDialog<void>(
    context,
    barrierDismissible: false,
    builder: (_) =>
        LumaRuleFormDialog(spaceId: spaceId, members: members, rule: rule),
  );
}

class LumaRuleFormDialog extends ConsumerStatefulWidget {
  const LumaRuleFormDialog({
    super.key,
    required this.spaceId,
    required this.members,
    this.rule,
  });

  final String spaceId;
  final List<SpaceMember> members;
  final TaskRule? rule;

  @override
  ConsumerState<LumaRuleFormDialog> createState() => _LumaRuleFormDialogState();
}

class _LumaRuleFormDialogState extends ConsumerState<LumaRuleFormDialog> {
  late final TextEditingController _title;
  late final TextEditingController _points;
  late Recurrence _recurrence;
  late AssignmentMode _mode;
  int? _weekday;
  String? _zoneId;
  String? _fixedUserId;
  late List<String> _rotation;
  late bool _active;
  String? _editingRuleId;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    _editingRuleId = rule?.id;
    final me = ref.read(authRepositoryProvider).userId;
    // Uma regra antiga pode ter pessoas que já saíram do espaço.
    final memberIds = {for (final m in widget.members) m.userId};
    final fixedUserId = rule?.fixedUserId ?? me;
    _title = TextEditingController(text: rule?.title ?? '');
    _points = TextEditingController(text: '${rule?.points ?? 10}');
    _recurrence = rule?.recurrence ?? Recurrence.weekly;
    _mode = rule?.mode ?? AssignmentMode.rotation;
    _weekday = rule?.weekday ?? 1;
    _zoneId = rule?.zoneId;
    _fixedUserId = memberIds.contains(fixedUserId) ? fixedUserId : null;
    _rotation = [
      for (final m in rule?.membersInOrder ?? const <TaskRuleMember>[])
        if (memberIds.contains(m.userId)) m.userId,
    ];
    _active = rule?.active ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _points.dispose();
    super.dispose();
  }

  int? get _pointsValue => int.tryParse(_points.text.trim());

  Future<void> _save() async {
    if (_busy) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final points = _pointsValue ?? -1;
    final issue = taskRuleIssue(
      title: _title.text,
      points: points,
      recurrence: _recurrence,
      mode: _mode,
      weekday: _weekday,
      fixedUserId: _fixedUserId,
      rotationUserIds: _rotation,
      active: _active,
    );
    if (issue != null) {
      setState(() => _error = _issueText(t, issue));
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    // Uma zona entretanto apagada não se volta a gravar.
    final zones = container.read(zonesForSpaceProvider(widget.spaceId)).value;
    final zoneId = zones == null || zones.any((z) => z.id == _zoneId)
        ? _zoneId
        : null;
    try {
      final store = container.read(lumaStoreProvider);
      if (_editingRuleId == null) {
        await store.createRule(
          spaceId: widget.spaceId,
          title: _title.text,
          points: points,
          recurrence: _recurrence,
          mode: _mode,
          weekday: _weekday,
          zoneId: zoneId,
          fixedUserId: _fixedUserId,
          rotationUserIds: _rotation,
          active: _active,
        );
      } else {
        await store.updateRule(
          ruleId: _editingRuleId!,
          title: _title.text,
          points: points,
          recurrence: _recurrence,
          mode: _mode,
          weekday: _weekday,
          zoneId: zoneId,
          fixedUserId: _fixedUserId,
          rotationUserIds: _rotation,
          active: _active,
        );
      }
      container.invalidate(lumaRulesForSpaceProvider(widget.spaceId));
      if (!mounted) return;
      closeDialog(context);
    } catch (e) {
      if (!mounted) return;
      // Se afinal ficou guardada, já aparece quando se fechar o aviso.
      if (mayHaveBeenSaved(e)) {
        ref.invalidate(lumaRulesForSpaceProvider(widget.spaceId));
      }
      setState(() {
        _busy = false;
        _error = friendlyErrorMessage(
          t,
          e,
          fallback: t.lumaRuleSaveError,
          creating: _editingRuleId == null,
        );
        if (e is PartialRuleSaveException) {
          _editingRuleId = e.ruleId;
        }
      });
    }
  }

  void _toggleRotation(String userId, bool selected) {
    setState(() {
      if (selected) {
        if (!_rotation.contains(userId)) _rotation = [..._rotation, userId];
      } else {
        _rotation = [
          for (final id in _rotation)
            if (id != userId) id,
        ];
      }
    });
  }

  String _issueText(AppLocalizations t, String issue) => switch (issue) {
    'title' => t.lumaRuleTitleInvalid,
    'points' => t.lumaRulePointsInvalid,
    'weekday' => t.lumaRuleWeekdayInvalid,
    'fixed' => t.lumaRuleFixedInvalid,
    'rotation' => t.lumaRuleRotationInvalid,
    _ => t.lumaRuleSaveError,
  };

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final zones =
        ref.watch(zonesForSpaceProvider(widget.spaceId)).value ??
        const <Zone>[];
    final media = MediaQuery.of(context);
    // Em telemóvel, lado a lado, «Responsável fixo» partia a meio da palavra.
    final roomy = media.size.width >= 480 * media.textScaler.scale(1);
    return LuminaFormDialog(
      title: widget.rule == null ? t.lumaAddRule : t.lumaEditRule,
      icon: Icons.auto_awesome_outlined,
      busy: _busy,
      error: _error,
      errorKey: const Key('luma-rule-issue'),
      submitKey: const Key('luma-rule-save'),
      submitLabel: t.lumaRuleSave,
      onSubmit: _save,
      children: [
        TextField(
          key: const Key('luma-rule-title'),
          controller: _title,
          enabled: !_busy,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: t.lumaRuleTitle),
        ),
        TextField(
          key: const Key('luma-rule-points'),
          controller: _points,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: t.lumaRulePoints),
        ),
        luminaDropdown<Recurrence>(
          context,
          key: const Key('luma-rule-recurrence'),
          label: t.lumaRuleRecurrence,
          value: _recurrence,
          options: [
            for (final r in Recurrence.values) (r, recurrenceLabel(t, r)),
          ],
          onChanged: _busy
              ? null
              : (v) {
                  if (v != null) setState(() => _recurrence = v);
                },
        ),
        if (_recurrence == Recurrence.weekly)
          luminaDropdown<int>(
            context,
            key: const Key('luma-rule-weekday'),
            label: t.lumaWeekday,
            value: _weekday,
            options: [for (var d = 1; d <= 7; d++) (d, weekdayLabel(t, d))],
            onChanged: _busy ? null : (v) => setState(() => _weekday = v),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: LuminaSpacing.sm,
          children: [
            Text(t.lumaRuleMode, style: Theme.of(context).textTheme.titleSmall),
            SegmentedButton<AssignmentMode>(
              key: const Key('luma-rule-mode'),
              direction: roomy ? Axis.horizontal : Axis.vertical,
              segments: [
                ButtonSegment(
                  value: AssignmentMode.fixed,
                  label: Text(t.lumaModeFixed),
                ),
                ButtonSegment(
                  value: AssignmentMode.rotation,
                  label: Text(t.lumaModeRotation),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: _busy
                  ? null
                  : (s) => setState(() => _mode = s.first),
            ),
          ],
        ),
        if (_mode == AssignmentMode.fixed)
          luminaDropdown<String>(
            context,
            key: const Key('luma-rule-fixed'),
            label: t.lumaRuleFixedUser,
            value: _fixedUserId,
            options: [
              for (final m in widget.members) (m.userId, m.displayName),
            ],
            onChanged: _busy ? null : (v) => setState(() => _fixedUserId = v),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t.lumaRuleRotation,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final m in widget.members)
                CheckboxListTile(
                  key: Key('luma-rule-rot-${m.userId}'),
                  contentPadding: EdgeInsets.zero,
                  secondary: ExcludeSemantics(
                    child: LuminaMemberAvatar(
                      name: m.displayName,
                      userId: m.userId,
                      size: 36,
                    ),
                  ),
                  title: Text(m.displayName),
                  value: _rotation.contains(m.userId),
                  onChanged: _busy
                      ? null
                      : (v) => _toggleRotation(m.userId, v ?? false),
                ),
            ],
          ),
        if (zones.isNotEmpty)
          luminaDropdown<String?>(
            context,
            key: const Key('luma-rule-zone'),
            label: t.tasksZone,
            value: zones.any((z) => z.id == _zoneId) ? _zoneId : null,
            options: [
              (null, t.dashNoZone),
              for (final z in zones) (z.id, zoneLabel(t, z.name)),
            ],
            onChanged: _busy ? null : (v) => setState(() => _zoneId = v),
          ),
        SwitchListTile(
          key: const Key('luma-rule-active'),
          contentPadding: EdgeInsets.zero,
          title: Text(t.lumaRuleActive),
          value: _active,
          onChanged: _busy ? null : (v) => setState(() => _active = v),
        ),
      ],
    );
  }
}
