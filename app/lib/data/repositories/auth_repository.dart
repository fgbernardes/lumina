import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Erros de autenticação que a UI sabe traduzir.
enum AuthFailure {
  invalidCredentials,
  emailNotConfirmed,
  userExists,
  weakPassword,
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
  String? get userId;
  Stream<void> authChanges();
  Future<void> signIn({required String email, required String password});
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String displayName,
  });
  Future<void> signOut();
}

/// Usado quando faltam SUPABASE_URL/SUPABASE_ANON_KEY.
class UnconfiguredAuthRepository implements AuthRepository {
  @override
  bool get isSignedIn => false;
  @override
  String? get userId => null;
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
  Future<void> signOut() async {}
}

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);
  final SupabaseClient _client;

  GoTrueClient get _auth => _client.auth;

  @override
  bool get isSignedIn => _auth.currentSession != null;
  @override
  String? get userId => _auth.currentUser?.id;
  @override
  Stream<void> authChanges() => _auth.onAuthStateChange.map((_) {});

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(() async {
        await _auth.signInWithPassword(email: email, password: password);
        await _ensureProfile();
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
    );
    if (res.session == null) return SignUpOutcome.confirmEmail;
    await _ensureProfile();
    return SignUpOutcome.signedIn;
  });

  @override
  Future<void> signOut() => _auth.signOut();

  /// A 0001 não cria o perfil ao registar (não há trigger em auth.users),
  /// por isso a app cria-o no primeiro login com o nome dos metadados.
  Future<void> _ensureProfile() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final existing = await _client
        .from('profiles')
        .select('id')
        .eq('id', user.id)
        .maybeSingle();
    if (existing != null) return;
    final meta = user.userMetadata?['display_name'] as String?;
    final fallback = (user.email ?? '').split('@').first;
    await _client.from('profiles').insert({
      'id': user.id,
      'display_name': (meta == null || meta.trim().isEmpty)
          ? (fallback.isEmpty ? 'Eu' : fallback)
          : meta.trim(),
    });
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
  return AuthFailure.unknown;
}
