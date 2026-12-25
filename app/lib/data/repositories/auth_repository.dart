import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/auth_redirect.dart';

/// Erros de autenticação que a UI sabe traduzir.
enum AuthFailure {
  invalidCredentials,
  emailNotConfirmed,
  userExists,
  weakPassword,

  /// O servidor não conseguiu enviar o email (confirmação ou recuperação).
  emailNotSent,
  notConfigured,
  unknown,
}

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
  Future<void> signIn({required String email, required String password});
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String displayName,
  });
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
  Future<void> signIn({required String email, required String password}) =>
      Future.error(const AuthError(AuthFailure.notConfigured));
  @override
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String displayName,
  }) => Future.error(const AuthError(AuthFailure.notConfigured));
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
  SupabaseAuthRepository(this._client) {
    _sub = _auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) {
        _passwordRecovery = true;
      } else if (state.event == AuthChangeEvent.signedOut) {
        _passwordRecovery = false;
      }
      _changes.add(null);
    });
  }

  final SupabaseClient _client;
  final _changes = StreamController<void>.broadcast();
  StreamSubscription<AuthState>? _sub;
  bool _passwordRecovery = false;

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
  }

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
  }) => _guard(() async {
    final res = await _auth.signUp(
      email: email,
      password: password,
      data: {'display_name': displayName},
      emailRedirectTo: authEmailRedirectTo(),
    );
    // O perfil é criado na BD pelo trigger on_auth_user_created (0008).
    return res.session == null
        ? SignUpOutcome.confirmEmail
        : SignUpOutcome.signedIn;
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
    } on AuthException catch (e) {
      throw AuthError(mapAuthCode(e.code, e.message));
    }
  }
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
