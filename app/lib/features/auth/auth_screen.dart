import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/i18n/gen/app_localizations.dart';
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
    return Scaffold(
      appBar: AppBar(title: Text(t.signInTitle)),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!Env.isConfigured)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(t.configMissing),
                    ),
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: false, label: Text(t.authSignInTab)),
                      ButtonSegment(value: true, label: Text(t.authSignUpTab)),
                    ],
                    selected: {_signUp},
                    onSelectionChanged: _busy
                        ? null
                        : (s) => setState(() {
                            _signUp = s.first;
                            _error = null;
                          }),
                  ),
                  const SizedBox(height: 16),
                  if (_signUp)
                    TextFormField(
                      key: const Key('auth-name'),
                      controller: _name,
                      decoration: InputDecoration(labelText: t.authDisplayName),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? t.authNameRequired
                          : null,
                    ),
                  TextFormField(
                    key: const Key('auth-email'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: InputDecoration(labelText: t.authEmail),
                    validator: (v) =>
                        RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch((v ?? '').trim())
                        ? null
                        : t.authEmailInvalid,
                  ),
                  TextFormField(
                    key: const Key('auth-password'),
                    controller: _password,
                    obscureText: true,
                    decoration: InputDecoration(labelText: t.authPassword),
                    validator: (v) =>
                        (v ?? '').length < 6 ? t.authPasswordShort : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 16),
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (_info != null) Text(_info!),
                  const SizedBox(height: 8),
                  FilledButton(
                    key: const Key('auth-submit'),
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _signUp ? t.authSignUpButton : t.authSignInButton,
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
