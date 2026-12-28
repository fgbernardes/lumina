import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_theme.dart';
import 'avatar_defaults.dart';
import 'avatar_editor.dart';
import 'avatar_editor_strings.dart';
import 'avatar_recipe.dart';

/// Página solta, sem rota, para rever o editor de uma pessoa e de um animal.
///
/// O gravar de teste falha nas tentativas ímpares e passa nas pares.
class AvatarEditorDemoPage extends StatefulWidget {
  const AvatarEditorDemoPage({super.key});

  @override
  State<AvatarEditorDemoPage> createState() => _AvatarEditorDemoPageState();
}

class _AvatarEditorDemoPageState extends State<AvatarEditorDemoPage> {
  var _dark = false;
  var _animal = false;
  var _attempts = 0;

  @override
  Widget build(BuildContext context) {
    final recipe = _animal
        ? defaultAnimalAvatar('demo-animal', species: 'cao')
        : defaultPersonAvatar('demo-pessoa');
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('pt', 'PT'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _dark ? LuminaTheme.dark() : LuminaTheme.light(),
      home: Builder(
        builder: (context) {
          final strings = AvatarEditorStrings.of(context);
          return Scaffold(
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => setState(() => _dark = !_dark),
                        child: Text(
                          _dark
                              ? strings.demoThemeLight
                              : strings.demoThemeDark,
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => setState(() {
                          _animal = !_animal;
                          _attempts = 0;
                        }),
                        child: Text(
                          _animal
                              ? strings.demoSeePerson
                              : strings.demoSeeAnimal,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: LuminaAvatarEditor(
                    key: ValueKey('${_animal ? 'animal' : 'pessoa'}-$_dark'),
                    initialRecipe: recipe,
                    isNew: true,
                    onSave: (saved) => _save(saved, strings.demoSaveFail),
                    onCancel: () {},
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _save(AvatarRecipe recipe, String failure) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    _attempts += 1;
    if (_attempts.isOdd) {
      throw StateError(failure);
    }
  }
}
