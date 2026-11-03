import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/data/repositories/current_space_store.dart';
import 'package:lumina/data/repositories/my_spaces_repository.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space.dart';

class FakeAuth implements AuthRepository {
  FakeAuth({this.signedIn = false});
  bool signedIn;
  AuthFailure? failWith;
  SignUpOutcome signUpOutcome = SignUpOutcome.signedIn;
  final calls = <String>[];
  final _ctrl = StreamController<void>.broadcast();

  @override
  bool get isSignedIn => signedIn;
  @override
  String? get userId => signedIn ? 'u1' : null;
  @override
  Stream<void> authChanges() => _ctrl.stream;

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('signIn:$email');
    if (failWith != null) throw AuthError(failWith!);
    signedIn = true;
    _ctrl.add(null);
  }

  @override
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    calls.add('signUp:$email:$displayName');
    if (failWith != null) throw AuthError(failWith!);
    if (signUpOutcome == SignUpOutcome.signedIn) {
      signedIn = true;
      _ctrl.add(null);
    }
    return signUpOutcome;
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    signedIn = false;
    _ctrl.add(null);
  }
}

class FakeSpaces implements MySpacesRepository {
  FakeSpaces([List<SpaceSummary>? initial]) : spaces = initial ?? [];
  List<SpaceSummary> spaces;
  Object? listError;
  Object? createError;
  Completer<void>? gate;
  int listCalls = 0;

  @override
  Future<List<SpaceSummary>> listMine() async {
    listCalls++;
    if (gate != null) await gate!.future;
    if (listError != null) throw listError!;
    return sortSpaces([...spaces]);
  }

  @override
  Future<String> create({required String name, required SpaceKind kind}) async {
    if (createError != null) throw createError!;
    final id = 's${spaces.length + 1}';
    spaces.add(
      SpaceSummary(id: id, name: name, kind: kind, role: SpaceRole.admin),
    );
    return id;
  }
}

const casa = SpaceSummary(
  id: 's1',
  name: 'Casa da Graça',
  kind: SpaceKind.house,
  role: SpaceRole.admin,
);
const garagem = SpaceSummary(
  id: 's2',
  name: 'Arrumos',
  kind: SpaceKind.garage,
  role: SpaceRole.member,
);

Widget localized({required Widget child}) => MaterialApp(
  locale: const Locale('pt', 'PT'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: child,
);

Widget scoped(
  Widget child, {
  AuthRepository? auth,
  MySpacesRepository? spaces,
  CurrentSpaceStore? store,
}) => ProviderScope(
  overrides: [
    currentSpaceStoreProvider.overrideWithValue(
      store ?? MemoryCurrentSpaceStore(),
    ),
    authRepositoryProvider.overrideWithValue(auth ?? FakeAuth()),
    mySpacesRepositoryProvider.overrideWithValue(spaces ?? FakeSpaces()),
  ],
  child: child,
);
