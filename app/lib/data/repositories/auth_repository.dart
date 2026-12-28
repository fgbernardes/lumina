import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/auth_redirect.dart';
import '../../core/config/env.dart';

/// Erros de autenticação que a UI sabe traduzir.
enum AuthFailure {
  invalidCredentials,
  emailNotConfirmed,
  userExists,
  weakPassword,

  /// O servidor não conseguiu enviar o email (confirmação ou recuperação).
  emailNotSent,

  /// O servidor recusou por haver pedidos a mais em pouco tempo.
  tooManyRequests,
  notConfigured,
  socialFailed,
  socialCancelled,
  socialConfirmEmail,
  socialEmailInUse,

  /// Link de um email (confirmação ou recuperação) expirado ou já usado.
  linkExpired,

  /// O pedido não chegou ao servidor.
  offline,

  /// Não houve resposta dentro do tempo limite.
  timeout,
  unknown,
}

/// Contas externas com que se pode entrar.
enum SocialProvider { google, spotify }

class AuthError implements Exception {
  const AuthError(this.failure);
  final AuthFailure failure;
  @override
  String toString() => 'AuthError($failure)';
}

/// Resultado do registo: com sessão entra logo; sem sessão falta confirmar o email.
enum SignUpOutcome { signedIn, confirmEmail }

abstract class AuthRepository {
  bool get isSignedIn;
  bool get isPasswordRecovery => false;
  String? get userId;
  String? get userEmail => null;
  Stream<void> authChanges();

  /// Contas externas ligadas no Supabase. Lança se não der para saber, para
  /// se voltar a perguntar em vez de esconder os botões até reabrir a app.
  Future<Set<SocialProvider>> enabledSocialProviders();

  /// Abre a página da conta externa. A sessão chega depois por [authChanges].
  /// [from] é o convite a que se volta depois de entrar, se houver.
  Future<void> signInWithProvider(SocialProvider provider, {String? from});

  /// Erro do último regresso de uma conta externa. Só se lê uma vez.
  AuthFailure? takeCallbackFailure();
  Future<void> signIn({required String email, required String password});

  /// [from] é o convite a que se volta ao confirmar o email, se houver.
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String displayName,
    String? from,
  });

  /// Volta a enviar o email de confirmação do registo. O servidor responde da
  /// mesma forma se a conta não existir ou já estiver confirmada.
  Future<void> resendConfirmation({required String email, String? from});
  Future<void> resetPassword({required String email});
  Future<void> updatePassword({required String password});
  Future<void> signOut();
}

/// Usado quando faltam SUPABASE_URL/SUPABASE_ANON_KEY.
class UnconfiguredAuthRepository implements AuthRepository {
  @override
  bool get isSignedIn => false;
  @override
  bool get isPasswordRecovery => false;
  @override
  String? get userId => null;
  @override
  String? get userEmail => null;
  @override
  Stream<void> authChanges() => const Stream.empty();
  @override
  Future<Set<SocialProvider>> enabledSocialProviders() async => const {};
  @override
  Future<void> signInWithProvider(SocialProvider provider, {String? from}) =>
      Future.error(const AuthError(AuthFailure.notConfigured));
  @override
  AuthFailure? takeCallbackFailure() => null;
  @override
  Future<void> signIn({required String email, required String password}) =>
      Future.error(const AuthError(AuthFailure.notConfigured));
  @override
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String displayName,
    String? from,
  }) => Future.error(const AuthError(AuthFailure.notConfigured));
  @override
  Future<void> resendConfirmation({required String email, String? from}) =>
      Future.error(const AuthError(AuthFailure.notConfigured));
  @override
  Future<void> resetPassword({required String email}) =>
      Future.error(const AuthError(AuthFailure.notConfigured));
  @override
  Future<void> updatePassword({required String password}) =>
      Future.error(const AuthError(AuthFailure.notConfigured));
  @override
  Future<void> signOut() async {}
}

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client, {http.Client? httpClient})
    : _http = httpClient ?? http.Client() {
    _sub = _auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) {
        _passwordRecovery = true;
      } else if (state.event == AuthChangeEvent.signedOut) {
        _passwordRecovery = false;
      }
      _changes.add(null);
    }, onError: _onAuthStreamError);
  }

  final SupabaseClient _client;
  final http.Client _http;
  final _changes = StreamController<void>.broadcast();
  StreamSubscription<AuthState>? _sub;
  bool _passwordRecovery = false;
  AuthFailure? _callbackFailure;

  GoTrueClient get _auth => _client.auth;

  @override
  bool get isSignedIn => _auth.currentSession != null;
  @override
  bool get isPasswordRecovery => _passwordRecovery;
  @override
  String? get userId => _auth.currentUser?.id;
  @override
  String? get userEmail => _auth.currentUser?.email;
  @override
  Stream<void> authChanges() => _changes.stream;

  void dispose() {
    _sub?.cancel();
    _changes.close();
    _http.close();
  }

  /// O Supabase entrega aqui os erros que vêm no endereço de regresso. No
  /// arranque da Web isto acontece antes de haver ecrã, por isso fica guardado.
  void _onAuthStreamError(Object error, StackTrace _) {
    if (error is! AuthException) return;
    final failure = mapCallbackError(error);
    if (failure == null) return;
    // Quem já tem sessão segue para a app: um link velho não lhe diz nada, e o
    // aviso apareceria fora de tempo quando terminasse a sessão.
    if (failure == AuthFailure.linkExpired && isSignedIn) return;
    _callbackFailure = failure;
    _changes.add(null);
  }

  @override
  AuthFailure? takeCallbackFailure() {
    final failure = _callbackFailure;
    _callbackFailure = null;
    return failure;
  }

  @override
  Future<Set<SocialProvider>> enabledSocialProviders() async {
    final res = await _http
        .get(
          Uri.parse('${Env.supabaseUrl}/auth/v1/settings'),
          headers: {'apikey': Env.supabaseAnonKey},
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      throw http.ClientException('auth settings: ${res.statusCode}');
    }
    return socialProvidersFromSettings(jsonDecode(res.body));
  }

  @override
  Future<void> signInWithProvider(SocialProvider provider, {String? from}) =>
      _guard(() async {
        _callbackFailure = null;
        final opened = await _auth.signInWithOAuth(switch (provider) {
          SocialProvider.google => OAuthProvider.google,
          SocialProvider.spotify => OAuthProvider.spotify,
        }, redirectTo: authReturnTo(from: from));
        if (!opened) throw const AuthError(AuthFailure.socialFailed);
      });

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(() async {
        await _auth.signInWithPassword(email: email, password: password);
      });

  @override
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String displayName,
    String? from,
  }) => _guard(() async {
    final res = await _auth.signUp(
      email: email,
      password: password,
      data: {'display_name': displayName},
      emailRedirectTo: authReturnTo(from: from),
    );
    // O perfil é criado na BD pelo trigger on_auth_user_created (0008).
    return res.session == null
        ? SignUpOutcome.confirmEmail
        : SignUpOutcome.signedIn;
  });

  @override
  Future<void> resendConfirmation({required String email, String? from}) =>
      _guard(() async {
        await _auth.resend(
          type: OtpType.signup,
          email: email,
          emailRedirectTo: authReturnTo(from: from),
        );
      });

  @override
  Future<void> resetPassword({required String email}) => _guard(() async {
    await _auth.resetPasswordForEmail(email, redirectTo: authEmailRedirectTo());
  });

  @override
  Future<void> updatePassword({required String password}) => _guard(() async {
    await _auth.updateUser(UserAttributes(password: password));
    _passwordRecovery = false;
    _changes.add(null);
  });

  @override
  Future<void> signOut() async {
    _passwordRecovery = false;
    await _auth.signOut();
  }

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on AuthRetryableFetchException catch (e) {
      // Só há código de resposta quando o servidor respondeu.
      throw AuthError(
        e.statusCode != null
            ? mapAuthCode(e.code, e.message)
            : e.message.contains('TimeoutException')
            ? AuthFailure.timeout
            : AuthFailure.offline,
      );
    } on AuthException catch (e) {
      throw AuthError(mapAuthCode(e.code, e.message));
    }
  }
}

/// Lê de `/auth/v1/settings` as contas externas ligadas (testável sem rede).
Set<SocialProvider> socialProvidersFromSettings(Object? json) {
  final external = json is Map ? json['external'] : null;
  if (external is! Map) return const {};
  return {
    for (final p in SocialProvider.values)
      if (external[p.name] == true) p,
  };
}

/// Traduz os erros do endereço de regresso. O `gotrue` põe o `error` em
/// [AuthException.code] e o `error_code` em [AuthException.statusCode].
/// Devolve null para erros que não vêm de um link nem de uma conta externa,
/// como uma falha a renovar a sessão.
AuthFailure? mapCallbackError(AuthException e) {
  switch (e.statusCode) {
    case 'provider_email_needs_verification':
      // Se o email já é de outra conta, o Supabase não envia a confirmação.
      return e.message.contains('confirmation email has been sent')
          ? AuthFailure.socialConfirmEmail
          : AuthFailure.socialEmailInUse;
    case 'email_exists':
      return AuthFailure.socialEmailInUse;
    case 'otp_expired':
      return AuthFailure.linkExpired;
  }
  return switch (e.code) {
    'access_denied' when e.statusCode == null => AuthFailure.socialCancelled,
    'access_denied' ||
    'server_error' ||
    'invalid_request' ||
    'temporarily_unavailable' => AuthFailure.socialFailed,
    _ => null,
  };
}

/// Converte códigos do GoTrue em [AuthFailure] (testável sem rede).
AuthFailure mapAuthCode(String? code, String message) {
  switch (code) {
    case 'invalid_credentials':
      return AuthFailure.invalidCredentials;
    case 'email_not_confirmed':
      return AuthFailure.emailNotConfirmed;
    case 'user_already_exists':
    case 'email_exists':
      return AuthFailure.userExists;
    case 'weak_password':
      return AuthFailure.weakPassword;
    case 'over_email_send_rate_limit':
    case 'over_request_rate_limit':
      return AuthFailure.tooManyRequests;
  }
  final m = message.toLowerCase();
  if (m.contains('invalid login')) return AuthFailure.invalidCredentials;
  if (m.contains('not confirmed')) return AuthFailure.emailNotConfirmed;
  if (m.contains('already registered')) return AuthFailure.userExists;
  // O GoTrue responde 500 `unexpected_failure` quando o SMTP falha; só a
  // mensagem («Error sending confirmation email») o distingue.
  if (m.contains('error sending')) return AuthFailure.emailNotSent;
  return AuthFailure.unknown;
}
