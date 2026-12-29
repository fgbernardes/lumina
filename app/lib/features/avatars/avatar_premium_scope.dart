import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/avatar_access_repository.dart';
import '../../domain/models/avatar_access.dart';

class AvatarPremiumScope extends InheritedWidget {
  const AvatarPremiumScope({
    super.key,
    required this.access,
    this.initialSaved = true,
    required this.retry,
    required super.child,
  });

  final AvatarAccess access;
  final bool initialSaved;
  final VoidCallback retry;

  static AvatarPremiumScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AvatarPremiumScope>();

  static Widget wrap(
    WidgetRef ref, {
    required Widget child,
    bool initialSaved = true,
  }) {
    final result = ref.watch(avatarAccessProvider);
    if (result.isLoading && !result.isRefreshing) {
      return const Center(child: CircularProgressIndicator());
    }
    return AvatarPremiumScope(
      initialSaved: initialSaved,
      access: result.value ?? AvatarAccess(incomplete: result.hasError),
      retry: () => ref.invalidate(avatarAccessProvider),
      child: child,
    );
  }

  @override
  bool updateShouldNotify(AvatarPremiumScope oldWidget) =>
      access != oldWidget.access || initialSaved != oldWidget.initialSaved;
}
