import 'package:flutter_web_plugins/url_strategy.dart';

/// Ativa URLs limpos sem '#' na Web (R-46).
void configureUrlStrategy() {
  usePathUrlStrategy();
}
