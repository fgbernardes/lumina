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
