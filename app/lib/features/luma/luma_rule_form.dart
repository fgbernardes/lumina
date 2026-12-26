import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/formatters.dart';
import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../data/repositories/luma_repository.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/floorplan.dart';
import '../../domain/models/luma.dart';
import '../../domain/models/space_member.dart';

Future<void> showLumaRuleForm(
  BuildContext context,
  WidgetRef ref, {
  required String spaceId,
  required List<SpaceMember> members,
  TaskRule? rule,
}) async {
  await showDialog<void>(
    context: context,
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
  String? _issue;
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
      setState(() => _issue = issue);
      return;
    }
    setState(() {
      _issue = null;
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
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (e is PartialRuleSaveException) {
          _editingRuleId = e.ruleId;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(t, e, fallback: t.lumaRuleSaveError),
          ),
        ),
      );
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

  String _issueText(AppLocalizations t) => switch (_issue) {
    'title' => t.lumaRuleTitleInvalid,
    'points' => t.lumaRulePointsInvalid,
    'weekday' => t.lumaRuleWeekdayInvalid,
    'fixed' => t.lumaRuleFixedInvalid,
    'rotation' => t.lumaRuleRotationInvalid,
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final zones =
        ref.watch(zonesForSpaceProvider(widget.spaceId)).value ??
        const <Zone>[];
    final issue = _issueText(t);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(widget.rule == null ? t.lumaAddRule : t.lumaEditRule),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                const SizedBox(height: 12),
                DropdownButtonFormField<Recurrence>(
                  key: const Key('luma-rule-recurrence'),
                  // O valor tem de mudar depois de escolher a repetição.
                  // ignore: deprecated_member_use
                  value: _recurrence,
                  decoration: InputDecoration(labelText: t.lumaRuleRecurrence),
                  items: [
                    for (final r in Recurrence.values)
                      DropdownMenuItem(
                        value: r,
                        child: Text(recurrenceLabel(t, r)),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (v) {
                          if (v != null) setState(() => _recurrence = v);
                        },
                ),
                if (_recurrence == Recurrence.weekly)
                  DropdownButtonFormField<int>(
                    key: const Key('luma-rule-weekday'),
                    // O valor tem de mudar depois de escolher o dia.
                    // ignore: deprecated_member_use
                    value: _weekday,
                    decoration: InputDecoration(labelText: t.lumaWeekday),
                    items: [
                      for (var d = 1; d <= 7; d++)
                        DropdownMenuItem(
                          value: d,
                          child: Text(weekdayLabel(t, d)),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _weekday = v),
                  ),
                const SizedBox(height: 12),
                Text(t.lumaRuleMode),
                const SizedBox(height: 8),
                SegmentedButton<AssignmentMode>(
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
                if (_mode == AssignmentMode.fixed)
                  DropdownButtonFormField<String>(
                    key: const Key('luma-rule-fixed'),
                    // O valor tem de mudar depois de escolher a pessoa.
                    // ignore: deprecated_member_use
                    value: _fixedUserId,
                    decoration: InputDecoration(labelText: t.lumaRuleFixedUser),
                    items: [
                      for (final m in widget.members)
                        DropdownMenuItem(
                          value: m.userId,
                          child: Text(m.displayName),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _fixedUserId = v),
                  )
                else ...[
                  const SizedBox(height: 8),
                  Text(t.lumaRuleRotation),
                  for (final m in widget.members)
                    CheckboxListTile(
                      key: Key('luma-rule-rot-${m.userId}'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(m.displayName),
                      value: _rotation.contains(m.userId),
                      onChanged: _busy
                          ? null
                          : (v) => _toggleRotation(m.userId, v ?? false),
                    ),
                ],
                if (zones.isNotEmpty)
                  DropdownButtonFormField<String?>(
                    key: const Key('luma-rule-zone'),
                    // O valor tem de mudar depois de escolher a zona.
                    // ignore: deprecated_member_use
                    value: zones.any((z) => z.id == _zoneId) ? _zoneId : null,
                    decoration: InputDecoration(labelText: t.tasksZone),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(t.dashNoZone),
                      ),
                      for (final z in zones)
                        DropdownMenuItem<String?>(
                          value: z.id,
                          child: Text(zoneLabel(t, z.name)),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _zoneId = v),
                  ),
                SwitchListTile(
                  key: const Key('luma-rule-active'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.lumaRuleActive),
                  value: _active,
                  onChanged: _busy ? null : (v) => setState(() => _active = v),
                ),
                if (issue.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      issue,
                      key: const Key('luma-rule-issue'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(t.lumaCancel),
          ),
          FilledButton(
            key: const Key('luma-rule-save'),
            onPressed: _busy ? null : _save,
            child: Text(t.lumaRuleSave),
          ),
        ],
      ),
    );
  }
}
