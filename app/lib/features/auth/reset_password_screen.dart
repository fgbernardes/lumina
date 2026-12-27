import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/providers.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import 'auth_screen.dart';

/// Ecrã de definição da nova palavra-passe depois do link de recuperação (R-26).
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, this.showTechnicalDiagnostics});

  final bool? showTechnicalDiagnostics;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    if (!validateForm(_form)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .updatePassword(password: _password.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.authNewPasswordSaved)));
      context.go(AppRoutes.start);
    } on AuthError catch (e) {
      if (mounted) {
        setState(
          () => _error = authFailureText(
            t,
            e.failure,
            showTechnicalDiagnostics:
                widget.showTechnicalDiagnostics ?? kDebugMode,
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = t.authNewPasswordError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: LuminaCard(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(
                        child: LuminaLogo(
                          variant: LuminaLogoVariant.horizontal,
                          height: 44,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        t.authNewPasswordTitle,
                        style: theme.textTheme.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t.authNewPasswordHint,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        key: const Key('reset-new-password'),
                        controller: _password,
                        obscureText: _obscure,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: InputDecoration(
                          label: LuminaFitText(
                            t.authNewPasswordField,
                            oneLine: true,
                          ),
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          suffixIcon: IconButton(
                            key: const Key('reset-toggle-password'),
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            tooltip: _obscure
                                ? t.authShowPassword
                                : t.authHidePassword,
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: (v) =>
                            (v ?? '').length < 6 ? t.authPasswordShort : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        key: const Key('reset-confirm-password'),
                        controller: _confirm,
                        obscureText: _obscure,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: InputDecoration(
                          label: LuminaFitText(
                            t.authNewPasswordConfirm,
                            oneLine: true,
                          ),
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                        ),
                        validator: (v) => v != _password.text
                            ? t.authNewPasswordMismatch
                            : null,
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        AuthFeedbackBox(
                          message: _error!,
                          icon: Icons.error_outline,
                          tone: LuminaBadgeTone.error,
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        key: const Key('reset-save'),
                        onPressed: _busy ? null : _submit,
                        child: LuminaBusyLabel(
                          busy: _busy,
                          child: Text(t.authNewPasswordSave),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
