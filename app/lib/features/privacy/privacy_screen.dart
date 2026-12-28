import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_palette.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../shared/widgets/lumina_back_button.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_page_list.dart';
import 'privacy_policy_link.dart';

/// Ecrã «Os teus dados»: texto honesto sobre os dados e exportação em JSON (R-49).
class PrivacyScreen extends ConsumerStatefulWidget {
  const PrivacyScreen({super.key});

  @override
  ConsumerState<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends ConsumerState<PrivacyScreen> {
  bool _busy = false;
  String? _exportedJson;
  String? _error;

  Future<void> _export() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await ref.read(privacyRepositoryProvider).exportMyData();
      const encoder = JsonEncoder.withIndent('  ');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _exportedJson = encoder.convert(data);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyErrorMessage(t, e, fallback: t.privacyExportError);
      });
    }
  }

  Future<void> _copy() async {
    final json = _exportedJson;
    if (json == null) return;
    final t = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: json));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t.privacyExportCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: const LuminaBackButton(),
        title: LuminaFitText(t.navPrivacy, oneLine: true),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          key: const Key('privacy-body'),
          padding: luminaPagePadding(
            context,
            constraints.maxWidth,
            top: LuminaSpacing.lg,
            maxWidth: LuminaTokens.readingMaxWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PrivacyTopicBlock(
                icon: Icons.public_rounded,
                title: t.privacyEuTitle,
                body: t.privacyEu,
              ),
              const SizedBox(height: 20),
              _PrivacyTopicBlock(
                icon: Icons.shield_outlined,
                title: t.privacyRlsTitle,
                body: t.privacyRls,
              ),
              const SizedBox(height: 20),
              _PrivacyTopicBlock(
                icon: Icons.lock_outline_rounded,
                title: t.privacyEncryptionTitle,
                body: t.privacyEncryption,
              ),
              const SizedBox(height: 20),
              _PrivacyTopicBlock(
                icon: Icons.child_care_outlined,
                title: t.privacyChildrenTitle,
                body: t.privacyChildren,
              ),
              const SizedBox(height: 20),
              _PrivacyTopicBlock(
                icon: Icons.download_for_offline_outlined,
                title: t.privacyExportTitle,
                body: t.privacyExport,
              ),
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerLeft,
                child: PrivacyPolicyLink(),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  FilledButton.icon(
                    key: const Key('privacy-export'),
                    onPressed: _busy ? null : _export,
                    icon: const Icon(Icons.download_outlined),
                    label: LuminaBusyLabel(
                      busy: _busy,
                      child: Text(t.privacyExportAction),
                    ),
                  ),
                  if (_exportedJson != null)
                    OutlinedButton.icon(
                      key: const Key('privacy-export-copy'),
                      onPressed: _copy,
                      icon: const Icon(Icons.copy_outlined),
                      label: Text(t.privacyExportCopy),
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                LuminaErrorText(
                  _error!,
                  key: const Key('privacy-export-error'),
                ),
              ],
              if (_exportedJson != null) ...[
                const SizedBox(height: 16),
                LuminaLiveMessage(
                  message: _exportedJson!,
                  child: Text(
                    t.privacyExportReady,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SelectableText(
                    _exportedJson!,
                    key: const Key('privacy-export-json'),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontFamily: 'monospace'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PrivacyTopicBlock extends StatelessWidget {
  const _PrivacyTopicBlock({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: context.palette.tint,
            borderRadius: BorderRadius.circular(LuminaRadius.sm),
          ),
          child: Icon(icon, size: 20, color: theme.colorScheme.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: theme.textTheme.titleSmall),
              ),
              const SizedBox(height: 4),
              Text(body, style: theme.textTheme.bodyLarge),
            ],
          ),
        ),
      ],
    );
  }
}
