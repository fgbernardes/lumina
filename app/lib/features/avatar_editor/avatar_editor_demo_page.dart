import 'package:flutter/material.dart';

import '../../core/theme/lumina_theme.dart';
import 'avatar_defaults.dart';
import 'avatar_editor.dart';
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

  Future<void> _save(AvatarRecipe recipe) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    _attempts += 1;
    if (_attempts.isOdd) {
      throw StateError('falha de teste');
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _animal
        ? defaultAnimalAvatar('demo-animal', species: 'cao')
        : defaultPersonAvatar('demo-pessoa');
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _dark ? LuminaTheme.dark() : LuminaTheme.light(),
      home: Scaffold(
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
                    child: Text(_dark ? 'Tema claro' : 'Tema escuro'),
                  ),
                  OutlinedButton(
                    onPressed: () => setState(() {
                      _animal = !_animal;
                      _attempts = 0;
                    }),
                    child: Text(_animal ? 'Ver pessoa' : 'Ver animal'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LuminaAvatarEditor(
                key: ValueKey('${_animal ? 'animal' : 'pessoa'}-$_dark'),
                initialRecipe: recipe,
                isNew: true,
                onSave: _save,
                onCancel: () {},
              ),
            ),
          ],
        ),
      ),
    );
  }
}
