import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../core/theme/theme_mode_provider.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/space_invites_repository.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../privacy/privacy_policy_link.dart';

String authFailureText(
  AppLocalizations t,
  AuthFailure f, {
  bool signUp = false,
  bool showTechnicalDiagnostics = kDebugMode,
}) => switch (f) {
  AuthFailure.invalidCredentials => t.authErrInvalidCredentials,
  AuthFailure.emailNotConfirmed => t.authErrEmailNotConfirmed,
  AuthFailure.userExists => t.authErrUserExists,
  AuthFailure.weakPassword => t.authErrWeakPassword,
  AuthFailure.emailNotSent => t.authErrEmailNotSent,
  AuthFailure.tooManyRequests => t.authErrTooManyRequests,
  AuthFailure.notConfigured =>
    showTechnicalDiagnostics ? t.configMissing : t.authServiceUnavailable,
  AuthFailure.socialFailed => t.authErrSocialFailed,
  AuthFailure.socialCancelled => t.authErrSocialCancelled,
  AuthFailure.socialConfirmEmail => t.authSocialConfirmEmail,
  AuthFailure.socialEmailInUse => t.authErrSocialEmailInUse,
  AuthFailure.linkExpired => t.authErrLinkExpired,
  AuthFailure.unknown => signUp ? t.authErrSignUpFailed : t.authErrUnknown,
};

/// Espera entre pedidos do email de confirmação. O Supabase recusa pedidos para
/// o mesmo email com menos de 60 segundos, e o próprio registo já conta.
const resendCooldown = Duration(seconds: 60);

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    super.key,
    this.isConfiguredOverride,
    this.showTechnicalDiagnostics,
  });

  final bool? isConfiguredOverride;
  final bool? showTechnicalDiagnostics;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _signUp = false;
  bool _obscurePassword = true;
  bool _busy = false;
  String? _error;
  String? _info;

  /// Conta por confirmar: enquanto existir, mostra-se o botão de reenviar.
  String? _unconfirmedEmail;
  bool _resending = false;
  DateTime? _resendAvailableAt;
  StreamSubscription<void>? _authSub;

  bool get _isConfigured => widget.isConfiguredOverride ?? Env.isConfigured;
  bool get _showTechnical => widget.showTechnicalDiagnostics ?? kDebugMode;

  @override
  void initState() {
    super.initState();
    final repo = ref.read(authRepositoryProvider);
    _authSub = repo.authChanges().listen((_) => _showCallbackFailure());
    // Na Web o erro chega antes de este ecrã existir.
    WidgetsBinding.instance.addPostFrameCallback((_) => _showCallbackFailure());
  }

  /// Mostra o erro com que se voltou de uma conta externa ou de um link de
  /// email, se houver.
  void _showCallbackFailure() {
    if (!mounted) return;
    final failure = ref.read(authRepositoryProvider).takeCallbackFailure();
    if (failure == null) return;
    final text = authFailureText(AppLocalizations.of(context), failure);
    final isInfo = failure == AuthFailure.socialConfirmEmail;
    setState(() {
      _error = isInfo ? null : text;
      _info = isInfo ? text : null;
    });
  }

  /// Convite de onde se veio (`?from=/invite/<código>`), se houver.
  String? get _inviteFrom => inviteRouteFromLocation(
    GoRouter.maybeOf(context)?.state.uri.queryParameters['from'],
  );

  Future<void> _signInWith(SocialProvider provider) async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    final from = _inviteFrom;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
      _unconfirmedEmail = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .signInWithProvider(provider, from: from);
    } on AuthError catch (e) {
      if (mounted) {
        setState(
          () => _error = authFailureText(
            t,
            e.failure,
            showTechnicalDiagnostics: _showTechnical,
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = t.authErrSocialFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  bool _isValidEmail(String v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());

  Future<void> _submit() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    if (!validateForm(_form)) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
      _unconfirmedEmail = null;
    });
    final repo = ref.read(authRepositoryProvider);
    final signUp = _signUp;
    final email = _email.text.trim();
    try {
      if (signUp) {
        final out = await repo.signUp(
          email: email,
          password: _password.text,
          displayName: _name.text.trim(),
          from: _inviteFrom,
        );
        if (out == SignUpOutcome.confirmEmail && mounted) {
          setState(() {
            _info = t.authConfirmEmail;
            _signUp = false;
            _unconfirmedEmail = email;
            _startResendCooldown();
          });
        }
      } else {
        await repo.signIn(email: email, password: _password.text);
      }
    } on AuthError catch (e) {
      if (mounted) {
        setState(() {
          _error = authFailureText(
            t,
            e.failure,
            signUp: signUp,
            showTechnicalDiagnostics: _showTechnical,
          );
          if (e.failure == AuthFailure.emailNotConfirmed) {
            _unconfirmedEmail = email;
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = authFailureText(t, AuthFailure.unknown, signUp: signUp),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startResendCooldown() =>
      _resendAvailableAt = ref.read(clockProvider)().add(resendCooldown);

  Future<void> _resendConfirmation() async {
    final email = _unconfirmedEmail;
    if (_busy || email == null) return;
    final t = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _resending = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .resendConfirmation(email: email, from: _inviteFrom);
      if (mounted) {
        setState(() {
          _info = t.authResendSent(email);
          _startResendCooldown();
        });
      }
    } on AuthError catch (e) {
      if (mounted) {
        setState(() {
          _info = null;
          _error = e.failure == AuthFailure.unknown
              ? t.authResendError
              : authFailureText(
                  t,
                  e.failure,
                  showTechnicalDiagnostics: _showTechnical,
                );
          if (e.failure == AuthFailure.tooManyRequests) _startResendCooldown();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _info = null;
          _error = t.authResendError;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _resending = false;
        });
      }
    }
  }

  Future<void> _openResetPassword() async {
    final t = AppLocalizations.of(context);
    final sent = await openDialog<bool>(
      context,
      builder: (_) => _ResetPasswordDialog(
        initialEmail: _email.text.trim(),
        showTechnicalDiagnostics: _showTechnical,
      ),
    );
    if (sent == true && mounted) {
      setState(() {
        _error = null;
        _info = t.authResetSent;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 900;

    final formCard = _buildFormCard(context, t, theme);

    return Scaffold(
      backgroundColor: isDark ? LuminaTokens.escuroFundo : LuminaTokens.marfim,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            // Os botões de tema deslocam-se com o resto, para nunca taparem o
            // formulário num telemóvel baixo ou com letra grande.
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    LuminaSpacing.lg,
                    // Espaço para os botões de tema no canto superior direito.
                    _themeToggleClearance,
                    LuminaSpacing.lg,
                    LuminaSpacing.md,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight:
                          constraints.maxHeight -
                          _themeToggleClearance -
                          LuminaSpacing.md,
                    ),
                    child: Center(
                      child: isDesktop
                          ? ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 940),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        right: 40,
                                        bottom:
                                            constraints.maxHeight >=
                                                _brandBottomSpaceMinHeight
                                            ? _brandBottomSpace
                                            : 0,
                                      ),
                                      child: _DesktopBrandColumn(t: t),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 5,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 440,
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            t.signInTitle,
                                            style:
                                                theme.textTheme.headlineMedium,
                                          ),
                                          const SizedBox(height: 16),
                                          formCard,
                                          const SizedBox(height: 8),
                                          const PrivacyPolicyLink(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Center(
                                    child: LuminaLogo(
                                      variant: LuminaLogoVariant.full,
                                      height: authLogoNarrowHeight,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Center(
                                    child: LumaWelcomeIllustration(height: 52),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    t.signInTitle,
                                    style: theme.textTheme.headlineSmall,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 10),
                                  formCard,
                                  const SizedBox(height: 4),
                                  const Center(child: PrivacyPolicyLink()),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),
                const Positioned(
                  top: LuminaSpacing.sm,
                  right: LuminaSpacing.sm,
                  child: _AuthThemeToggle(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSocialButtons(AppLocalizations t, ThemeData theme) {
    final providers = ref.watch(socialProvidersProvider).value ?? const {};
    if (providers.isEmpty) return const [];
    return [
      const SizedBox(height: 16),
      Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(t.authSocialOr, style: theme.textTheme.bodyMedium),
          ),
          const Expanded(child: Divider()),
        ],
      ),
      if (providers.contains(SocialProvider.google)) ...[
        const SizedBox(height: 16),
        _SocialButton(
          key: const Key('auth-google'),
          asset: 'assets/brand/google_g.png',
          label: t.authContinueGoogle,
          onPressed: _busy ? null : () => _signInWith(SocialProvider.google),
        ),
      ],
      if (providers.contains(SocialProvider.spotify)) ...[
        const SizedBox(height: 12),
        _SocialButton(
          key: const Key('auth-spotify'),
          asset: 'assets/brand/spotify_icon.png',
          label: t.authContinueSpotify,
          onPressed: _busy ? null : () => _signInWith(SocialProvider.spotify),
        ),
      ],
    ];
  }

  Widget _buildFormCard(
    BuildContext context,
    AppLocalizations t,
    ThemeData theme,
  ) {
    final isNarrow = MediaQuery.sizeOf(context).width < 900;
    return LuminaCard(
      padding: EdgeInsets.all(isNarrow ? LuminaSpacing.md : LuminaSpacing.lg),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_isConfigured)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: AuthFeedbackBox(
                  key: const Key('auth-config-banner'),
                  message: _showTechnical
                      ? t.configMissing
                      : t.authServiceUnavailable,
                  icon: Icons.warning_amber_rounded,
                  tone: LuminaBadgeTone.neutral,
                  subtle: true,
                ),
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
            if (_signUp) ...[
              TextFormField(
                key: const Key('auth-name'),
                controller: _name,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                decoration: InputDecoration(
                  labelText: t.authDisplayName,
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? t.authNameRequired : null,
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              key: const Key('auth-email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: InputDecoration(
                labelText: t.authEmail,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                prefixIcon: const Icon(Icons.mail_outline),
              ),
              validator: (v) =>
                  _isValidEmail(v ?? '') ? null : t.authEmailInvalid,
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('auth-password'),
              controller: _password,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              // Com o teclado aberto, o botão logo abaixo fica também à vista.
              scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
              autofillHints: [
                _signUp ? AutofillHints.newPassword : AutofillHints.password,
              ],
              decoration: InputDecoration(
                labelText: t.authPassword,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  key: const Key('auth-toggle-password'),
                  constraints: const BoxConstraints(
                    minWidth: LuminaTokens.touchMin,
                    minHeight: LuminaTokens.touchMin,
                  ),
                  tooltip: _obscurePassword
                      ? t.authShowPassword
                      : t.authHidePassword,
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: (v) =>
                  (v ?? '').length < 6 ? t.authPasswordShort : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            if (!_signUp) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const Key('auth-forgot'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 10,
                    ),
                    alignment: Alignment.centerRight,
                  ),
                  onPressed: _busy ? null : _openResetPassword,
                  child: Text(t.authForgotPassword),
                ),
              ),
            ] else
              const SizedBox(height: 16),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AuthFeedbackBox(
                  message: _error!,
                  icon: Icons.error_outline,
                  tone: LuminaBadgeTone.error,
                ),
              ),
            if (_info != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AuthFeedbackBox(
                  message: _info!,
                  icon: Icons.info_outline,
                  tone: LuminaBadgeTone.info,
                ),
              ),
            if (!_signUp && _unconfirmedEmail != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ResendButton(
                  availableAt: _resendAvailableAt,
                  sending: _resending,
                  onPressed: _busy ? null : _resendConfirmation,
                ),
              ),
            FilledButton(
              key: const Key('auth-submit'),
              onPressed: _busy ? null : _submit,
              child: LuminaBusyLabel(
                busy: _busy && !_resending,
                child: Text(_signUp ? t.authSignUpButton : t.authSignInButton),
              ),
            ),
            ..._buildSocialButtons(t, theme),
          ],
        ),
      ),
    );
  }
}

/// Botão de reenviar o email de confirmação, com a contagem até se poder
/// voltar a pedir. Conta a partir de uma hora certa: ir à app do email e
/// voltar não para a contagem.
class _ResendButton extends ConsumerStatefulWidget {
  const _ResendButton({
    required this.availableAt,
    required this.sending,
    required this.onPressed,
  });

  final DateTime? availableAt;
  final bool sending;
  final VoidCallback? onPressed;

  @override
  ConsumerState<_ResendButton> createState() => _ResendButtonState();
}

class _ResendButtonState extends ConsumerState<_ResendButton> {
  Timer? _ticker;

  int get _secondsLeft {
    final at = widget.availableAt;
    if (at == null) return 0;
    final left = at.difference(ref.read(clockProvider)()).inMilliseconds;
    // Se a hora do telemóvel recuar, a espera nunca passa do máximo.
    return (left / 1000).ceil().clamp(0, resendCooldown.inSeconds);
  }

  @override
  void initState() {
    super.initState();
    _startTicker();
  }

  @override
  void didUpdateWidget(_ResendButton old) {
    super.didUpdateWidget(old);
    if (old.availableAt != widget.availableAt) _startTicker();
  }

  void _startTicker() {
    _ticker?.cancel();
    if (_secondsLeft == 0) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft == 0) timer.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final left = _secondsLeft;
    return OutlinedButton.icon(
      key: const Key('auth-resend'),
      onPressed: left > 0 ? null : widget.onPressed,
      icon: widget.sending
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.forward_to_inbox_outlined),
      label: Text(
        widget.sending
            ? t.authResendSending
            : left > 0
            ? t.authResendWait(left)
            : t.authResendConfirmation,
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    super.key,
    required this.asset,
    required this.label,
    required this.onPressed,
  });

  final String asset;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: Image.asset(asset, width: 20, height: 20, excludeFromSemantics: true),
    label: Text(label),
  );
}

/// Altura do logótipo na entrada em ecrãs largos (antes: 96).
/// Depois 132, até 25/12/2026.
const authLogoDesktopHeight = 240.0;

/// Altura do logótipo na entrada em ecrãs estreitos (antes: 74).
const authLogoNarrowHeight = 88.0;

/// Espaço reservado no topo para os botões de tema (8 + 48 + 8).
const _themeToggleClearance = 64.0;

/// Folga por baixo da marca, para o logótipo crescer para cima e a frase e a
/// lista ficarem à altura do meio do formulário.
const _brandBottomSpace = 96.0;

/// Altura a partir da qual a folga cabe sem obrigar a deslocar o ecrã.
const _brandBottomSpaceMinHeight = 640.0;

/// Botões do sol e da lua no canto superior direito da entrada.
class _AuthThemeToggle extends ConsumerWidget {
  const _AuthThemeToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final mode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Com a predefinição do sistema, fica ativo o botão do aspeto atual.
    final lightActive =
        mode == ThemeMode.light || (mode == ThemeMode.system && !isDark);
    final darkActive =
        mode == ThemeMode.dark || (mode == ThemeMode.system && isDark);
    final notifier = ref.read(themeModeProvider.notifier);

    return Material(
      key: const Key('auth-theme-toggle'),
      color: isDark ? LuminaTokens.escuroCartao : LuminaTokens.superficie,
      shape: StadiumBorder(
        side: BorderSide(
          color: isDark ? LuminaTokens.escuroBorda : LuminaTokens.borda,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ThemeToggleButton(
              buttonKey: const Key('auth-theme-light'),
              label: t.themeLightOption,
              active: lightActive,
              icon: lightActive ? Icons.light_mode : Icons.light_mode_outlined,
              onPressed: () => notifier.setMode(ThemeMode.light),
            ),
            const SizedBox(width: 4),
            _ThemeToggleButton(
              buttonKey: const Key('auth-theme-dark'),
              label: t.themeDarkOption,
              active: darkActive,
              icon: darkActive ? Icons.dark_mode : Icons.dark_mode_outlined,
              onPressed: () => notifier.setMode(ThemeMode.dark),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeToggleButton extends StatelessWidget {
  const _ThemeToggleButton({
    required this.buttonKey,
    required this.label,
    required this.active,
    required this.icon,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final bool active;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: active,
      child: IconButton(
        key: buttonKey,
        tooltip: label,
        isSelected: active,
        onPressed: onPressed,
        icon: Icon(icon),
        style: IconButton.styleFrom(
          minimumSize: const Size(LuminaTokens.touchMin, LuminaTokens.touchMin),
          fixedSize: const Size(LuminaTokens.touchMin, LuminaTokens.touchMin),
          backgroundColor: active
              ? scheme.primaryContainer
              : Colors.transparent,
          foregroundColor: active
              ? scheme.onPrimaryContainer
              : scheme.onSurface,
          side: active
              ? BorderSide(color: scheme.primary, width: 2)
              : BorderSide.none,
        ),
      ),
    );
  }
}

class _DesktopBrandColumn extends StatelessWidget {
  const _DesktopBrandColumn({required this.t});
  final AppLocalizations t;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.zero,
          child: LuminaLogo(
            variant: LuminaLogoVariant.full,
            height: authLogoDesktopHeight,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          t.authTagline,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        const LumaWelcomeIllustration(height: 68),
        const SizedBox(height: 16),
        _BrandHighlight(icon: Icons.task_alt_rounded, text: t.navTasks),
        const SizedBox(height: 10),
        _BrandHighlight(icon: Icons.shopping_bag_rounded, text: t.navShopping),
        const SizedBox(height: 10),
        _BrandHighlight(icon: Icons.payments_rounded, text: t.navExpenses),
      ],
    );
  }
}

class _BrandHighlight extends StatelessWidget {
  const _BrandHighlight({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: isDark
                ? LuminaTokens.escuroMentaSuave
                : LuminaTokens.mentaSuave,
            borderRadius: BorderRadius.circular(LuminaRadius.sm),
          ),
          child: Icon(
            icon,
            size: 20,
            color: isDark
                ? LuminaTokens.escuroSucessoTexto
                : LuminaTokens.verdeProfundo,
          ),
        ),
        const SizedBox(width: 12),
        Text(text, style: theme.textTheme.bodyLarge),
      ],
    );
  }
}

class _ResetPasswordDialog extends ConsumerStatefulWidget {
  const _ResetPasswordDialog({
    required this.initialEmail,
    required this.showTechnicalDiagnostics,
  });

  final String initialEmail;
  final bool showTechnicalDiagnostics;

  @override
  ConsumerState<_ResetPasswordDialog> createState() =>
      _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends ConsumerState<_ResetPasswordDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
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
          .resetPassword(email: _email.text.trim());
      if (mounted) closeDialog(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is AuthError
              ? authFailureText(
                  t,
                  e.failure,
                  showTechnicalDiagnostics: widget.showTechnicalDiagnostics,
                )
              : t.authResetError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaFormDialog(
      title: t.authResetTitle,
      icon: Icons.lock_reset,
      formKey: _form,
      busy: _busy,
      error: _error,
      submitKey: const Key('auth-reset-submit'),
      submitLabel: t.authResetSend,
      onSubmit: _send,
      children: [
        Text(t.authResetHint),
        TextFormField(
          key: const Key('auth-reset-email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          onFieldSubmitted: (_) => _send(),
          decoration: InputDecoration(
            labelText: t.authEmail,
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
          validator: (v) =>
              RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim())
              ? null
              : t.authEmailInvalid,
        ),
      ],
    );
  }
}

/// Caixa com o resultado de uma ação na entrada (erro ou informação).
class AuthFeedbackBox extends StatelessWidget {
  const AuthFeedbackBox({
    super.key,
    required this.message,
    required this.icon,
    required this.tone,
    this.subtle = false,
  });

  final String message;
  final IconData icon;
  final LuminaBadgeTone tone;

  /// Aviso fixo do ecrã: discreto e sem interromper o leitor de ecrã.
  final bool subtle;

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
    final box = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: subtle
            ? (isDark ? LuminaTokens.escuroSuperficie : LuminaTokens.marfim)
            : bg,
        borderRadius: BorderRadius.circular(LuminaRadius.sm),
        border: subtle
            ? Border.all(
                color: isDark
                    ? LuminaTokens.escuroBordaSuave
                    : LuminaTokens.bordaSuave,
              )
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: fg, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    return subtle ? box : LuminaLiveMessage(message: message, child: box);
  }
}
