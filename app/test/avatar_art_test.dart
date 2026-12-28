import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/domain/models/avatar_catalog.dart';
import 'package:lumina/domain/models/avatar_defaults.dart';
import 'package:lumina/domain/models/avatar_recipe.dart';
import 'package:lumina/shared/avatars/avatar_art.dart';
import 'package:lumina/shared/avatars/avatar_painter.dart';
import 'package:lumina/shared/avatars/avatar_pieces.dart';
import 'package:lumina/shared/avatars/avatar_view.dart';

/// Uma pessoa com as camadas, as cores e o resto que se pedir.
PersonAvatarRecipe _person({
  Map<String, Object?> layers = const {},
  Map<String, Object?> colors = const {},
  Map<String, Object?> rest = const {},
}) {
  final json = defaultPersonAvatar('teste').toJson();
  return AvatarRecipe.fromJson({
    ...json,
    'ageBand': 'adulto',
    ...rest,
    'layers': {...json['layers']! as Map<String, Object?>, ...layers},
    'colors': {...json['colors']! as Map<String, Object?>, ...colors},
  }) as PersonAvatarRecipe;
}

List<String> _names(PersonAvatarRecipe recipe) => [
  for (final layer in avatarLayers(recipe)) layer.piece,
];

Future<Uint8List> _bytes(ui.Image image) async =>
    Uint8List.sublistView((await image.toByteData())!);

class _BrokenBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => key.endsWith('.png')
      ? throw StateError('falta $key')
      : rootBundle.load(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final art = AvatarArt();
  setUpAll(art.load);

  Future<ui.Image> draw(
    PersonAvatarRecipe recipe, {
    bool portrait = true,
    bool small = true,
  }) async => (await art.draw(recipe, portrait: portrait, small: small))!;

  group('peças', () {
    test('todas as escolhas do catálogo têm peça ilustrada', () {
      for (final (layer, options) in [
        ('body', AvatarCatalog.bodies),
        ('face', AvatarCatalog.faces),
        ('eyes', AvatarCatalog.eyes),
        ('eyebrows', AvatarCatalog.eyebrows),
        ('hair', AvatarCatalog.hairs),
        ('beard', AvatarCatalog.beards),
        ('glasses', AvatarCatalog.glasses),
        ('headwear', AvatarCatalog.headwear),
        ('top', AvatarCatalog.tops),
        ('bottom', AvatarCatalog.bottoms),
        ('outfit', AvatarCatalog.outfits),
        ('outerwear', AvatarCatalog.outerwear),
        ('shoes', AvatarCatalog.shoes),
        ('skinMarks', AvatarCatalog.skinMarks),
      ]) {
        for (final option in options) {
          final recipe = _person(layers: {layer: option.id});
          expect(
            recipe.layers.toJson()[layer],
            option.id,
            reason: 'a receita não ficou com ${option.id}',
          );
          expect(art.canDraw(recipe), isTrue, reason: option.id);
        }
      }
      final all = _person(
        rest: {
          'accessories': [for (final a in AvatarCatalog.accessories) a.id],
          'supports': [
            for (final s in AvatarCatalog.supports)
              if (s.id != AvatarCatalog.wheelchairId) s.id,
          ],
        },
      );
      expect(art.canDraw(all), isTrue);
      expect(
        _names(all),
        containsAll([
          'brincos',
          'cachecol',
          'mochila-saco',
          'mochila-alcas',
          'bengala',
          'aparelho-1',
          'aparelho-2',
        ]),
      );
    });

    test('sentado, de cadeira de rodas e os animais usam o código', () {
      final chair = _person(
        rest: {
          'supports': [AvatarCatalog.wheelchairId],
        },
      );
      final seated = _person(layers: {'pose': AvatarCatalog.poseSeated});
      expect(art.canDraw(chair), isFalse);
      expect(art.canDraw(seated), isFalse);
      expect(
        art.canDraw(defaultAnimalAvatar('a', species: AvatarCatalog.dog)),
        isFalse,
      );
    });

    test('o hijab e o turbante escondem o cabelo; o chapéu não', () {
      bool hair(String cap) =>
          _names(_person(layers: {'headwear': cap}))
              .any((name) => name.startsWith('cabelo'));
      expect(hair('avatar-cabeca-01'), isFalse);
      expect(hair('avatar-cabeca-02'), isFalse);
      expect(hair('avatar-cabeca-03'), isTrue);
    });

    test('um conjunto toma o lugar da parte de cima e da de baixo', () {
      List<AvatarLayer> outfit(String id) => avatarLayers(
        _person(
          layers: {'outfit': id, 'top': null, 'bottom': null},
          colors: {'outfit': 'roupa-lavanda'},
        ),
      );
      int? color(List<AvatarLayer> layers, String piece) =>
          layers.firstWhere((l) => l.piece == piece).colors.values.single;
      final dungarees = outfit('avatar-conjunto-01');
      expect(color(dungarees, 'peitilho'), 0xFFB9A5E8);
      expect(color(dungarees, 'calcas'), 0xFFB9A5E8);
      expect(color(dungarees, 'tshirt'), 0xFFF7F5EF);
      final dress = outfit('avatar-conjunto-02');
      expect(color(dress, 'saia'), 0xFFB9A5E8);
      expect(color(dress, 'tshirt'), 0xFFB9A5E8);
    });
  });

  group('imagem', () {
    test('cada cor muda o avatar e nada mais do que a sua parte', () async {
      const shoes = Rect.fromLTRB(80, 1030, 436, 1183);
      final teal = _person(colors: {'shoes': 'roupa-turquesa'});
      final coral = _person(colors: {'shoes': 'roupa-coral'});
      final a = await draw(teal, portrait: false, small: false);
      final b = await draw(coral, portrait: false, small: false);
      final before = await _bytes(a), after = await _bytes(b);
      var changed = 0;
      for (var i = 0; i < before.length; i += 4) {
        if (before[i] == after[i] && before[i + 1] == after[i + 1]) continue;
        changed++;
        final y = i ~/ 4 ~/ a.width, x = i ~/ 4 % a.width;
        expect(
          shoes.contains(Offset(x + 0.0, y + 0.0)),
          isTrue,
          reason: 'mudou $x,$y',
        );
      }
      expect(changed, greaterThan(1000));
    });

    test('a pele, o rosto, o corpo e a idade dão imagens diferentes', () async {
      final base = _person();
      final seen = <String, Uint8List>{
        'base': await _bytes(await draw(base, portrait: false)),
      };
      for (final (name, recipe) in [
        (
          'pele',
          _person(
            colors: {
              'skin': AvatarCatalog.skinColors.firstWhere(
                (c) => c != base.colors.skin,
              ),
            },
          ),
        ),
        for (final body in AvatarCatalog.bodies)
          if (body.id != base.layers.body)
            (body.id, _person(layers: {'body': body.id})),
        for (final face in AvatarCatalog.faces)
          if (face.id != base.layers.face)
            (face.id, _person(layers: {'face': face.id})),
        for (final age in AvatarCatalog.ageBands)
          if (age != 'adulto') (age, _person(rest: {'ageBand': age})),
        for (final marks in AvatarCatalog.skinMarks)
          (marks.id, _person(layers: {'skinMarks': marks.id})),
      ]) {
        final image = await _bytes(await draw(recipe, portrait: false));
        for (final MapEntry(:key, :value) in seen.entries) {
          expect(image, isNot(equals(value)), reason: '$name igual a $key');
        }
        seen[name] = image;
      }
    });

    test('nada fica cortado nas bordas de corpo inteiro', () async {
      final wide = _person(
        layers: {
          'body': 'avatar-corpo-03',
          'outerwear': 'avatar-casaco-01',
          'headwear': 'avatar-cabeca-03',
        },
        rest: {
          'supports': ['avatar-apoio-bengala-01'],
        },
      );
      final image = await draw(wide, portrait: false);
      final bytes = await _bytes(image);
      for (var y = 0; y < image.height; y++) {
        for (final x in [0, image.width - 1]) {
          expect(bytes[(y * image.width + x) * 4 + 3], 0, reason: '$x,$y');
        }
      }
      for (var x = 0; x < image.width; x++) {
        expect(bytes[x * 4 + 3], 0, reason: 'topo, $x');
      }
    });

    test('a mesma receita não se volta a montar', () async {
      final recipe = _person();
      expect(await draw(recipe), same(await draw(_person())));
    });

    test('sem ficheiros usa-se o desenho em código', () async {
      final broken = AvatarArt();
      await broken.load(_BrokenBundle());
      expect(broken.canDraw(_person()), isTrue);
      expect(await broken.draw(_person(), portrait: true, small: true), isNull);
      expect(AvatarArt().canDraw(_person()), isFalse);
    });
  });

  group('na app', () {
    tearDown(() => AvatarArt.instance.load(_EmptyBundle()));

    testWidgets('mostra a imagem quando está pronta e o código no resto', (
      tester,
    ) async {
      final recipe = _person();
      await tester.runAsync(() async {
        await AvatarArt.instance.load();
        await AvatarArt.instance.draw(recipe, portrait: true, small: true);
      });
      Future<void> show(AvatarRecipe recipe) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: LuminaLayeredAvatar(
                recipe: recipe,
                size: 40,
                semanticLabel: 'O meu avatar',
              ),
            ),
          ),
        );
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }

      final code = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is AvatarPainter,
      );
      await show(recipe);
      expect(find.byType(RawImage), findsOneWidget);
      expect(code, findsNothing);
      expect(find.bySemanticsLabel('O meu avatar'), findsOneWidget);
      await show(defaultAnimalAvatar('a', species: AvatarCatalog.dog));
      expect(find.byType(RawImage), findsNothing);
      expect(code, findsOneWidget);
    });
  });
}

class _EmptyBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => throw StateError('vazio');
}
