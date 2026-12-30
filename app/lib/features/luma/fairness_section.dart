import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/fairness.dart';
import '../../domain/models/space_member.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../space_life/space_page.dart';

/// A minha disponibilidade e a carga dos últimos 30 dias. Cada pessoa vê só a
/// sua e um admin vê a de toda a gente: é o servidor que decide o que manda.
class FairnessSection extends ConsumerWidget {
  const FairnessSection({
    super.key,
    required this.spaceId,
    required this.members,
    required this.isAdmin,
    this.hideWhenMissing = false,
  });

  final String spaceId;
  final List<SpaceMember> members;
  final bool isAdmin;

  /// Num ecrã que já tem outra parte a dizer que ainda não está disponível.
  final bool hideWhenMissing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = fairnessForSpaceProvider(spaceId);
    final value = ref.watch(p);
    if (hideWhenMissing && isFeatureMissing(value.error)) {
      return const SizedBox.shrink();
    }
    return SpaceSectionAsync(
      value: value,
      errorMessage: t.fairnessLoadError,
      onRetry: () => ref.invalidate(p),
      builder: (fairness) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LuminaSectionHeader(
            title: t.fairnessMine,
            subtitle: t.fairnessMineHint,
            showAccent: true,
          ),
          _AvailabilityCard(spaceId: spaceId, mine: fairness.availability),
          LuminaSectionHeader(
            title: t.fairnessWorkTitle,
            subtitle: isAdmin ? t.fairnessWorkAdmin : t.fairnessWorkMine,
          ),
          _WorkloadCard(workloads: fairness.workloads, members: members),
        ],
      ),
    );
  }
}

class _AvailabilityCard extends StatelessWidget {
  const _AvailabilityCard({required this.spaceId, required this.mine});

  final String spaceId;
  final Availability mine;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: LuminaSpacing.sm,
        children: [
          Text(
            t.fairnessLevel(mine.level.name),
            key: const Key('availability-level'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Text(switch ((mine.awayFrom, mine.awayUntil)) {
            (final from?, final until?) => t.fairnessAway(
              formatDay(from),
              formatDay(until),
            ),
            _ => t.fairnessNotAway,
          }, key: const Key('availability-away')),
          LuminaCardAction(
            child: OutlinedButton.icon(
              key: const Key('availability-change'),
              onPressed: () => openDialog<bool>(
                context,
                builder: (_) =>
                    _AvailabilityDialog(spaceId: spaceId, mine: mine),
              ),
              icon: const Icon(Icons.event_available_outlined),
              label: LuminaFitText(t.fairnessChange),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvailabilityDialog extends ConsumerStatefulWidget {
  const _AvailabilityDialog({required this.spaceId, required this.mine});

  final String spaceId;
  final Availability mine;

  @override
  ConsumerState<_AvailabilityDialog> createState() =>
      _AvailabilityDialogState();
}

class _AvailabilityDialogState extends ConsumerState<_AvailabilityDialog> {
  late AvailabilityLevel _level = widget.mine.level;
  late DateTime? _from = widget.mine.awayFrom;
  late DateTime? _until = widget.mine.awayUntil;
  bool _busy = false;
  String? _error;

  Future<void> _pick({required bool from}) async {
    final now = ref.read(clockProvider)();
    final picked = await pickLuminaDate(
      context,
      initialDate: (from ? _from : _until ?? _from) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null || !mounted) return;
    setState(() => from ? _from = picked : _until = picked);
  }

  Future<void> _save() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    final from = _from;
    final until = _until;
    if ((from == null) != (until == null) ||
        (from != null && until!.isBefore(from))) {
      setState(() => _error = t.fairnessAwayInvalid);
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await container
          .read(fairnessRepositoryProvider)
          .saveAvailability(
            widget.spaceId,
            Availability(level: _level, awayFrom: from, awayUntil: until),
          );
      container.invalidate(fairnessForSpaceProvider(widget.spaceId));
      if (!mounted) return;
      closeDialog(context, true);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(t.fairnessSaved)));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyErrorMessage(t, e, fallback: t.maintenanceSaveError);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    Widget date(
      String key,
      String label,
      DateTime? value, {
      required bool from,
    }) => LuminaDateField(
      key: Key(key),
      label: label,
      value: value == null ? t.fairnessAwayNone : formatDay(value),
      onTap: _busy ? null : () => _pick(from: from),
      onClear: _busy || value == null
          ? null
          : () => setState(() => from ? _from = null : _until = null),
      clearKey: Key('$key-clear'),
      clearTooltip: t.maintenanceClearDate,
    );
    return LuminaFormDialog(
      title: t.fairnessMine,
      icon: Icons.event_available_outlined,
      busy: _busy,
      error: _error,
      errorKey: const Key('availability-error'),
      submitLabel: t.lumaRuleSave,
      submitKey: const Key('availability-save'),
      onSubmit: _save,
      children: [
        luminaDropdown<AvailabilityLevel>(
          context,
          key: const Key('availability-level-field'),
          label: t.fairnessLevelLabel,
          value: _level,
          options: [
            for (final level in AvailabilityLevel.values)
              (level, t.fairnessLevel(level.name)),
          ],
          onChanged: _busy ? null : (level) => setState(() => _level = level!),
        ),
        Text(t.fairnessAwayHint),
        date('availability-from', t.fairnessAwayFrom, _from, from: true),
        date('availability-until', t.fairnessAwayUntil, _until, from: false),
      ],
    );
  }
}

class _WorkloadCard extends StatelessWidget {
  const _WorkloadCard({required this.workloads, required this.members});

  final List<Workload> workloads;
  final List<SpaceMember> members;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final most = workloads.fold(0.0, (m, w) => w.total > m ? w.total : m);
    if (most == 0) {
      return LuminaCard(
        child: Text(t.fairnessWorkEmpty, key: const Key('workload-empty')),
      );
    }
    final names = {for (final m in members) m.userId: m.displayName};
    // Pelo nome e não pela carga: isto é para repartir, não é uma tabela de
    // classificação.
    final sorted = [
      for (final w in workloads)
        (name: names[w.userId] ?? t.dashUnknownMember, load: w),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return LuminaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: LuminaSpacing.md,
        children: [
          for (final (:name, :load) in sorted)
            Row(
              key: Key('workload-${load.userId}'),
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                ExcludeSemantics(
                  child: LuminaMemberAvatar(
                    name: name,
                    userId: load.userId,
                    size: 36,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 4,
                    children: [
                      Text(name, style: text.titleSmall),
                      Text(t.fairnessTotal(_decimal(load.total))),
                      // O número já está escrito em cima.
                      ExcludeSemantics(
                        child: LinearProgressIndicator(
                          value: load.total / most,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(
                            LuminaRadius.pill,
                          ),
                        ),
                      ),
                      Text(
                        '${t.fairnessLevel(load.level.name)}. '
                        '${t.fairnessParts(load.conceived, load.planned, load.executed)}',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          Text(t.fairnessFormula, style: text.bodySmall),
        ],
      ),
    );
  }

  static String _decimal(double value) => value == value.roundToDouble()
      ? '${value.toInt()}'
      : value.toStringAsFixed(1).replaceAll('.', ',');
}
