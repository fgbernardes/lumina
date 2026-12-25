import 'package:flutter/foundation.dart';

/// Identificador da app (Android applicationId, iOS bundle id e esquema de
/// deep link). Escolhido porque culturagratis.com é o domínio do Filipe.
const kAppId = 'com.culturagratis.lumina';

/// Deep link usado no email de confirmação (e noutros callbacks de auth).
const kAppAuthRedirectUri = '$kAppId://login-callback';

/// Destino do link de confirmação de email (e de reset, se existir).
/// Na web usa o origin atual; no Android e no iOS usa o deep link da app.
String authEmailRedirectTo({bool? isWeb, String? webOrigin}) {
  if (isWeb ?? kIsWeb) {
    return webOrigin ?? Uri.base.origin;
  }
  return kAppAuthRedirectUri;
}

/// Destino depois de entrar com uma conta externa ou de confirmar o email.
/// Na Web a página recarrega, por isso o convite [from] (`/invite/...`) vai no
/// endereço para não se perder; no Android a app continua aberta no mesmo sítio.
String authReturnTo({String? from, bool? isWeb, String? webOrigin}) {
  final base = authEmailRedirectTo(isWeb: isWeb, webOrigin: webOrigin);
  if (!(isWeb ?? kIsWeb) || from == null) return base;
  return '$base/auth?from=${Uri.encodeComponent(from)}';
}
