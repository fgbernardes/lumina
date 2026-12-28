import 'hardening_matrix.dart';
import 'hardening_scenes.dart';

void main() => auditScenes([...auditLoadingScreens, ...auditErrorScreens]);
