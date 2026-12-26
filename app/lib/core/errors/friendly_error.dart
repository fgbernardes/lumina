import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../i18n/gen/app_localizations.dart';

/// Lançada quando um update/delete não afeta nenhuma linha (M4).
class NoRowUpdatedException implements Exception {
  const NoRowUpdatedException();
}

/// Lançada quando a regra da Luma foi criada mas falhou a gravação dos membros (S16).
class PartialRuleSaveException implements Exception {
  const PartialRuleSaveException(this.ruleId, this.cause);
  final String ruleId;
  final Object cause;
}

/// Garante que o update afetou pelo menos uma linha (M4).
void ensureRowUpdated(List<dynamic> rows) {
  if (rows.isEmpty) {
    throw const NoRowUpdatedException();
  }
}

bool _looksLikeNetworkError(Object error) {
  if (error is TimeoutException || error is AuthRetryableFetchException) {
    return true;
  }
  final name = error.runtimeType.toString().toLowerCase();
  if (name.contains('socketexception') || name.contains('clientexception')) {
    return true;
  }
  final msg = error.toString().toLowerCase();
  return msg.contains('failed host lookup') ||
      msg.contains('failed to fetch') ||
      msg.contains('connection refused') ||
      msg.contains('network is unreachable') ||
      msg.contains('socketexception') ||
      msg.contains('connection closed') ||
      msg.contains('timed out');
}

/// Traduz erros técnicos (rede, RLS, RPC, Postgrest, Auth) para mensagens
/// amigáveis em pt-PT, sem nunca expor stacktraces ou toString() cru (R-33).
String friendlyErrorMessage(
  AppLocalizations t,
  Object error, {
  String? fallback,
}) {
  if (error is PartialRuleSaveException) {
    return friendlyErrorMessage(t, error.cause, fallback: fallback);
  }
  if (error is NoRowUpdatedException) {
    return t.errorPermission;
  }
  if (_looksLikeNetworkError(error)) {
    return t.errorNetwork;
  }
  if (error is AuthException) {
    return t.errorSessionExpired;
  }
  if (error is PostgrestException) {
    final code = (error.code ?? '').trim();
    switch (code) {
      case '28000':
        return t.errorSessionExpired;
      case '42501':
        return t.errorPermission;
      case '23505':
        return t.errorDuplicate;
      case '22023':
      case '23514':
      case '22P02':
        return t.errorInvalidData;
      case '23503':
      case 'PGRST116':
        return t.errorNotFound;
    }
    final msg = error.message.toLowerCase();
    if (msg.contains('só admins') ||
        msg.contains('não és membro') ||
        msg.contains('permissão') ||
        msg.contains('row-level security')) {
      return t.errorPermission;
    }
    return fallback ?? t.errorGeneric;
  }
  return fallback ?? t.errorGeneric;
}

/// Erro ao eliminar a conta. Uma recusa da base de dados não se resolve a
/// tentar outra vez, por isso indica o contacto.
String accountDeleteErrorMessage(AppLocalizations t, Object error) {
  final text = friendlyErrorMessage(t, error);
  if (text == t.errorNetwork || text == t.errorSessionExpired) return text;
  final code = error is PostgrestException ? (error.code ?? '') : '';
  final refused =
      code == '42501' || code == 'P0001' || RegExp(r'^23\d{3}$').hasMatch(code);
  return refused ? t.accountDeleteRefused : t.accountDeleteError;
}

/// Erro ao aceitar um convite: só a falta de rede e a sessão expirada têm
/// mensagem própria; o resto é o código não servir.
String inviteErrorMessage(AppLocalizations t, Object error) {
  final text = friendlyErrorMessage(t, error);
  return text == t.errorNetwork || text == t.errorSessionExpired
      ? text
      : t.spacesAcceptInviteError;
}
