import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../i18n/gen/app_localizations.dart';

class TaskConflict implements Exception {
  const TaskConflict();
}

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

/// Verdade se o servidor ainda não tem a tabela, a coluna ou a função que a app
/// pediu, ou se a tem desligada. Acontece quando a app chega antes da migração.
bool isFeatureMissing(Object? error) =>
    error is PostgrestException &&
    const {
      'PGRST202',
      'PGRST204',
      'PGRST205',
      '42883',
      '42P01',
      '42703',
      '0A000',
    }.contains(error.code?.trim());

/// A rede não respondeu a tempo. O `gotrue` embrulha a causa num erro dele e só
/// a deixa no texto.
bool _isTimeout(Object error) =>
    error is TimeoutException ||
    (error is AuthRetryableFetchException &&
        error.message.contains('TimeoutException'));

/// O pedido pode ter chegado ao servidor antes de a ligação falhar: não se sabe
/// se ficou guardado.
bool mayHaveBeenSaved(Object error) {
  // Sem sessão renovada, o pedido nem chegou a sair.
  if (error is AuthException) return false;
  if (_isTimeout(error)) return true;
  final text = error.toString().toLowerCase();
  return text.contains('connection closed') ||
      text.contains('connection reset');
}

/// Explica uma falha de rede, ou null se a causa for outra.
String? networkErrorHint(AppLocalizations t, Object? error) {
  if (error == null) return null;
  if (_isTimeout(error)) return t.errorTimeout;
  return _looksLikeNetworkError(error) ? t.errorNetwork : null;
}

bool _looksLikeNetworkError(Object error) {
  if (error is AuthRetryableFetchException) return true;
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
      msg.contains('connection reset') ||
      msg.contains('timed out');
}

/// Traduz erros técnicos (rede, RLS, RPC, Postgrest, Auth) para mensagens
/// amigáveis em pt-PT, sem nunca expor stacktraces ou toString() cru (R-33).
/// Com [creating], avisa que a repetição pode criar uma coisa em duplicado.
String friendlyErrorMessage(
  AppLocalizations t,
  Object error, {
  String? fallback,
  bool creating = false,
}) {
  if (error is TaskConflict) {
    return 'Esta tarefa foi alterada por outra pessoa. Atualiza e tenta outra vez.';
  }
  if (error is PartialRuleSaveException) {
    return friendlyErrorMessage(t, error.cause, fallback: fallback);
  }
  if (creating && mayHaveBeenSaved(error)) return t.errorMaybeSaved;
  if (error is NoRowUpdatedException) {
    return t.errorPermission;
  }
  if (networkErrorHint(t, error) case final hint?) return hint;
  if (error is AuthException) {
    return t.errorSessionExpired;
  }
  if (isFeatureMissing(error)) return t.featureMissingTitle;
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
  if (networkErrorHint(t, error) case final hint?) return hint;
  final text = friendlyErrorMessage(t, error);
  if (text == t.errorSessionExpired) return text;
  final code = error is PostgrestException ? (error.code ?? '') : '';
  final refused =
      code == '42501' || code == 'P0001' || RegExp(r'^23\d{3}$').hasMatch(code);
  return refused ? t.accountDeleteRefused : t.accountDeleteError;
}

/// Erro ao aceitar um convite: só a falta de rede e a sessão expirada têm
/// mensagem própria; o resto é o código não servir.
String inviteErrorMessage(AppLocalizations t, Object error) {
  if (networkErrorHint(t, error) case final hint?) return hint;
  final text = friendlyErrorMessage(t, error);
  return text == t.errorSessionExpired ? text : t.spacesAcceptInviteError;
}
