import 'package:flutter/material.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../shared/widgets/lumina_dialogs.dart';

/// Pede um texto curto e guarda-o sem fechar se falhar. Fecha com `true`.
class NameDialog extends StatefulWidget {
  const NameDialog({
    super.key,
    required this.title,
    required this.icon,
    required this.label,
    required this.maxLength,
    required this.invalid,
    required this.onSave,
    required this.refresh,
    this.helper,
    this.initial,
    this.extra,
  });

  final String title;
  final IconData icon;
  final String label;
  final String? helper;
  final String? initial;
  final int maxLength;
  final String invalid;
  final Future<void> Function(String text) onSave;
  final VoidCallback refresh;

  /// Mais campos, por baixo do texto.
  final List<Widget> Function(bool busy)? extra;

  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> {
  final _form = GlobalKey<FormState>();
  late final _text = TextEditingController(text: widget.initial);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !validateForm(_form)) return;
    final t = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(_text.text.trim());
      widget.refresh();
      if (mounted) closeDialog(context, true);
    } catch (e) {
      // Se afinal ficou guardado, já aparece quando se fechar o aviso.
      if (mayHaveBeenSaved(e)) widget.refresh();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyErrorMessage(
          t,
          e,
          fallback: t.avatarsSaveError,
          creating: widget.initial == null,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => LuminaFormDialog(
    title: widget.title,
    icon: widget.icon,
    formKey: _form,
    busy: _busy,
    error: _error,
    errorKey: const Key('name-dialog-error'),
    submitLabel: AppLocalizations.of(context).lumaRuleSave,
    submitKey: const Key('name-dialog-save'),
    cancelKey: const Key('name-dialog-cancel'),
    onSubmit: _save,
    children: [
      TextFormField(
        key: const Key('name-dialog-text'),
        controller: _text,
        enabled: !_busy,
        maxLength: widget.maxLength,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: widget.label,
          helperText: widget.helper,
          helperMaxLines: 4,
        ),
        onFieldSubmitted: (_) => _save(),
        validator: (value) {
          final length = (value ?? '').trim().length;
          return length < 1 || length > widget.maxLength
              ? widget.invalid
              : null;
        },
      ),
      ...?widget.extra?.call(_busy),
    ],
  );
}
