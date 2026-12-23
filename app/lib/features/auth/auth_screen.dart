import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/providers.dart';

String authFailureText(AppLocalizations t, AuthFailure f) => switch (f) {
  AuthFailure.invalidCredentials => t.authErrInvalidCredentials,
  AuthFailure.emailNotConfirmed => t.authErrEmailNotConfirmed,
  AuthFailure.userExists => t.authErrUserExists,
  AuthFailure.weakPassword => t.authErrWeakPassword,
  AuthFailure.notConfigured => t.configMissing,
  AuthFailure.unknown => t.authErrUnknown,
};

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final t = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    final repo = ref.read(authRepositoryProvider);
    try {
      if (_signUp) {
        final out = await repo.signUp(
          email: _email.text.trim(),
          password: _password.text,
          displayName: _name.text.trim(),
        );
        if (out == SignUpOutcome.confirmEmail && mounted) {
          setState(() {
            _info = t.authConfirmEmail;
            _signUp = false;
          });
        }
      } else {
        await repo.signIn(email: _email.text.trim(), password: _password.text);
      }
    } on AuthError catch (e) {
      if (mounted) setState(() => _error = authFailureText(t, e.failure));
    } catch (_) {
      if (mounted) setState(() => _error = t.authErrUnknown);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? LuminaTokens.escuroFundo : LuminaTokens.marfim,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(LuminaSpacing.md),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: LuminaLogo(
                      variant: LuminaLogoVariant.full,
                      height: 56,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t.signInTitle,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  LuminaCard(
                    padding: const EdgeInsets.all(LuminaSpacing.md),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!Env.isConfigured)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: _FeedbackBox(
                                message: t.configMissing,
                                icon: Icons.warning_amber_rounded,
                                tone: LuminaBadgeTone.warning,
                              ),
                            ),
                          SegmentedButton<bool>(
                            segments: [
                              ButtonSegment(
                                value: false,
                                label: Text(t.authSignInTab),
                              ),
                              ButtonSegment(
                                value: true,
                                label: Text(t.authSignUpTab),
                              ),
                            ],
                            selected: {_signUp},
                            onSelectionChanged: _busy
                                ? null
                                : (s) => setState(() {
                                    _signUp = s.first;
                                    _error = null;
                                  }),
                          ),
                          const SizedBox(height: 12),
                          if (_signUp) ...[
                            TextFormField(
                              key: const Key('auth-name'),
                              controller: _name,
                              decoration: InputDecoration(
                                labelText: t.authDisplayName,
                                prefixIcon: const Icon(Icons.person_outline),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? t.authNameRequired
                                  : null,
                            ),
                            const SizedBox(height: 10),
                          ],
                          TextFormField(
                            key: const Key('auth-email'),
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: InputDecoration(
                              labelText: t.authEmail,
                              prefixIcon: const Icon(Icons.mail_outline),
                            ),
                            validator: (v) =>
                                RegExp(r'^[^@s]+@[^@s]+.[^@s]+$')
                                    .hasMatch((v ?? '').trim())
                                ? null
                                : t.authEmailInvalid,
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            key: const Key('auth-password'),
                            controller: _password,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: t.authPassword,
                              prefixIcon: const Icon(Icons.lock_outline),
                            ),
                            validator: (v) => (v ?? '').length < 6
                                ? t.authPasswordShort
                                : null,
                            onFieldSubmitted: (_) => _submit(),
                          ),
                          const SizedBox(height: 12),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _FeedbackBox(
                                message: _error!,
                                icon: Icons.error_outline,
                                tone: LuminaBadgeTone.error,
                              ),
                            ),
                          if (_info != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _FeedbackBox(
                                message: _info!,
                                icon: Icons.info_outline,
                                tone: LuminaBadgeTone.info,
                              ),
                            ),
                          FilledButton(
                            key: const Key('auth-submit'),
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: theme.colorScheme.onPrimary,
                                    ),
                                  )
                                : Text(
                                    _signUp
                                        ? t.authSignUpButton
                                        : t.authSignInButton,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedbackBox extends StatelessWidget {
  const _FeedbackBox({
    required this.message,
    required this.icon,
    required this.tone,
  });

  final String message;
  final IconData icon;
  final LuminaBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (bg, fg) = switch (tone) {
      LuminaBadgeTone.error =>
        isDark
            ? (LuminaTokens.escuroErroFundo, LuminaTokens.escuroErroTexto)
            : (LuminaTokens.erroFundo, LuminaTokens.erroTexto),
      LuminaBadgeTone.warning =>
        isDark
            ? (LuminaTokens.escuroAvisoFundo, LuminaTokens.escuroAvisoTexto)
            : (LuminaTokens.avisoFundo, LuminaTokens.avisoTexto),
      LuminaBadgeTone.info =>
        isDark
            ? (LuminaTokens.escuroInfoFundo, LuminaTokens.escuroInfoTexto)
            : (LuminaTokens.infoFundo, LuminaTokens.infoTexto),
      _ =>
        isDark
            ? (
                LuminaTokens.escuroSuperficieSuave,
                LuminaTokens.escuroTextoPrimario,
              )
            : (LuminaTokens.neutroFundo, LuminaTokens.neutroTexto),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(LuminaRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: fg, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
