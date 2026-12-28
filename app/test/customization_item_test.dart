import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/domain/models/avatar_catalog.dart';
import 'package:lumina/domain/models/customization_item.dart';
import 'package:lumina/domain/models/decor_parts.dart';
import 'package:lumina/domain/models/zone_decoration.dart';

class _Item implements CustomizationItem {
  const _Item({this.priceCents, this.unlockKey});
  @override
  final int? priceCents;
  @override
  final String? unlockKey;
}

/// Os campos de preço e de desbloqueio existem, mas na 1.0 ninguém os usa
/// (ADR-065).
void main() {
  test('na 1.0 todos os itens de personalização estão disponíveis', () {
    final items = <CustomizationItem>[
      ...DecorItem.values,
      ...DecorFloor.values,
      ...DecorWall.values,
      ...DecorColor.values,
      for (final pieces in const [
        AvatarCatalog.bodies,
        AvatarCatalog.faces,
        AvatarCatalog.skinMarks,
        AvatarCatalog.eyes,
        AvatarCatalog.eyebrows,
        AvatarCatalog.hairs,
        AvatarCatalog.beards,
        AvatarCatalog.glasses,
        AvatarCatalog.headwear,
        AvatarCatalog.tops,
        AvatarCatalog.bottoms,
        AvatarCatalog.outfits,
        AvatarCatalog.outerwear,
        AvatarCatalog.shoes,
        AvatarCatalog.accessories,
        AvatarCatalog.supports,
        AvatarCatalog.dogShapes,
        AvatarCatalog.catShapes,
        AvatarCatalog.collars,
        AvatarCatalog.harnesses,
        AvatarCatalog.medals,
      ])
        ...pieces,
    ];
    expect(items.length, greaterThan(120));
    expect(items.where((i) => !i.isAvailable), isEmpty);
  });

  test('um preço ou uma condição tiram o item do que está disponível', () {
    expect(const _Item().isAvailable, isTrue);
    expect(const _Item(priceCents: 50).isAvailable, isFalse);
    expect(const _Item(unlockKey: 'verao').isAvailable, isFalse);
  });
}
