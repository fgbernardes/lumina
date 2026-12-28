import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/providers.dart';
import '../../domain/models/avatar_recipe.dart';

/// O avatar guardado de cada pessoa, para o mesmo desenho aparecer em toda a
/// app. Quem não criou o seu, ou se não der para os ler, fica com o de sempre.
class MemberAvatars extends InheritedWidget {
  const MemberAvatars({super.key, required this.byUser, required super.child});

  final Map<String, PersonAvatarRecipe> byUser;

  static PersonAvatarRecipe? of(BuildContext context, String? userId) => context
      .dependOnInheritedWidgetOfExactType<MemberAvatars>()
      ?.byUser[userId];

  @override
  bool updateShouldNotify(MemberAvatars oldWidget) =>
      byUser != oldWidget.byUser;
}

/// Lê os avatares e dá-os a [child].
class MemberAvatarsScope extends ConsumerWidget {
  const MemberAvatarsScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      MemberAvatars(byUser: ref.watch(memberAvatarsProvider), child: child);
}
