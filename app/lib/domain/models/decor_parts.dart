// Os campos de venda dos catálogos existem, mas na 1.0 ninguém os preenche
// (ADR-065).
// ignore_for_file: unused_element_parameter

/// Partes de um objeto que podem mudar de cor e cores à escolha (ADR-062). As
/// chaves e as combinações são as da base de dados (0040).
library;

import 'customization_item.dart';

/// Cores à escolha: as seis da paleta aprovada e três tons de madeira.
enum DecorColor implements CustomizationItem {
  teal('color_teal', 0xFF00BFA6),
  green('color_green', 0xFF00796B),
  petrol('color_petrol', 0xFF263D42),
  ivory('color_ivory', 0xFFF7F5EF),
  amber('color_amber', 0xFFFFB86B),
  lavender('color_lavender', 0xFFB9A5E8),
  woodLight('color_wood_light', 0xFFFBD3A6),
  woodHoney('color_wood_honey', 0xFFD8A264),
  woodDark('color_wood_dark', 0xFFA8875B);

  const DecorColor(this.key, this.argb, {this.priceCents, this.unlockKey});
  final String key;
  final int argb;
  @override
  final int? priceCents;
  @override
  final String? unlockKey;

  static DecorColor? fromKey(String? key) =>
      values.where((c) => c.key == key).firstOrNull;
}

const _paints = [
  DecorColor.teal,
  DecorColor.green,
  DecorColor.petrol,
  DecorColor.ivory,
  DecorColor.amber,
  DecorColor.lavender,
];

/// Uma parte que muda de cor. O nome é a chave guardada.
enum DecorPart {
  fabric,
  cushions,
  seat,
  headboard,
  wood,
  body,
  accent,
  pot;

  /// Uma madeira pinta-se com tons de madeira e só três tintas.
  List<DecorColor> get palette => this == wood
      ? const [
          DecorColor.woodLight,
          DecorColor.woodHoney,
          DecorColor.woodDark,
          DecorColor.ivory,
          DecorColor.green,
          DecorColor.petrol,
        ]
      : _paints;
}
