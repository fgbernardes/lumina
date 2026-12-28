import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/domain/models/zone_decoration.dart';

/// As imagens que vêm com a app: estão todas, com as máscaras, e não pesam
/// demais no telemóvel nem na Web.
void main() {
  Set<String> names(String folder) => {
    for (final file in Directory('assets/$folder').listSync())
      file.uri.pathSegments.last,
  };

  test('cada objeto tem a sua imagem e a máscara de cada parte', () {
    final expected = {
      // As recompensas dos objetivos ainda só têm o desenho feito em código.
      for (final item in DecorItem.values.where((i) => !i.isReward))
        for (final name in [
          if (item.isPlant) ...[
            '${item.key}.green',
            '${item.key}.wilted',
          ] else
            item.key,
        ]) ...[
          '$name.png',
          for (final part in item.parts) '$name.mask.${part.name}.png',
          if (item.isPlant) '$name.mask.soil.png',
        ],
    };
    final found = names('decor');
    expect(expected.difference(found), isEmpty, reason: 'faltam');
    expect(found.difference(expected), isEmpty, reason: 'estão a mais');
  });

  test('cada peça de avatar tem a imagem e as máscaras que anuncia', () {
    final pieces =
        (jsonDecode(File('assets/avatars/pecas.json').readAsStringSync())
                as Map)['pecas']
            as Map<String, dynamic>;
    expect(names('avatars'), {
      'pecas.json',
      for (final MapEntry(:key, :value) in pieces.entries) ...[
        '$key.png',
        for (final part in (value['partes'] as Map).entries)
          if (part.value == 'mascara') '$key.mask.${part.key}.png',
      ],
    });
  });

  test('as imagens todas juntas não passam dos 4 MB', () {
    final bytes = [
      for (final folder in ['decor', 'avatars'])
        for (final file in Directory('assets/$folder').listSync())
          (file as File).lengthSync(),
    ].reduce((a, b) => a + b);
    expect(bytes, lessThan(4 * 1024 * 1024));
  });
}
