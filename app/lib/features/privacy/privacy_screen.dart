import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../data/repositories/providers.dart';
import '../../shared/widgets/lumina_back_button.dart';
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
    final style = Theme.of(context).textTheme.bodyLarge;
    return Scaffold(
      appBar: AppBar(
        leading: const LuminaBackButton(),
        title: Text(t.navPrivacy),
      ),
      body: ListView(
        key: const Key('privacy-body'),
        padding: const EdgeInsets.all(24),
        children: [
          Text(t.privacyEu, style: style),
          const SizedBox(height: 16),
          Text(t.privacyRls, style: style),
          const SizedBox(height: 16),
          Text(t.privacyEncryption, style: style),
          const SizedBox(height: 16),
          Text(t.privacyExport, style: style),
          const SizedBox(height: 8),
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
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_outlined),
                label: Text(t.privacyExportAction),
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
            Text(
              _error!,
              key: const Key('privacy-export-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (_exportedJson != null) ...[
            const SizedBox(height: 16),
            Text(
              t.privacyExportReady,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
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
    );
  }
}
