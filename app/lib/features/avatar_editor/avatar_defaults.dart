import 'avatar_catalog.dart';
import 'avatar_recipe.dart';

/// A mesma conta do avatar atual da app: trim, minúsculas e hash * 31.
int avatarSeedHash(String? id) {
  final normalized = (id ?? '').trim().toLowerCase();
  var hash = 0;
  for (final unit in normalized.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return hash;
}

int avatarDerived(int hash, int n) =>
    (hash * (2 * n + 1) + 17 * n) & 0x7fffffff;

T _pick<T>(int hash, int n, List<T> options) =>
    options[avatarDerived(hash, n) % options.length];

/// Receita de pessoa estável para o mesmo identificador. Sem barba, óculos,
/// peça de cabeça, casaco, acessórios, apoios nem marcas. Nunca sem roupa.
PersonAvatarRecipe defaultPersonAvatar(String? userId) {
  final hash = avatarSeedHash(userId);
  final hair = _pick(hash, 6, AvatarCatalog.hairs).id;
  final top = _pick(hash, 9, AvatarCatalog.tops).id;
  final bottom = _pick(hash, 10, AvatarCatalog.bottoms).id;
  return PersonAvatarRecipe(
    ageBand: _pick(hash, 14, AvatarAgeBand.values),
    layers: PersonLayers(
      body: _pick(hash, 1, AvatarCatalog.bodies).id,
      face: _pick(hash, 2, AvatarCatalog.faces).id,
      skinMarks: null,
      eyes: _pick(hash, 4, AvatarCatalog.eyes).id,
      eyebrows: _pick(hash, 8, AvatarCatalog.eyebrows).id,
      hair: hair,
      beard: null,
      glasses: null,
      headwear: null,
      top: top,
      bottom: bottom,
      outfit: null,
      outerwear: null,
      shoes: _pick(hash, 11, AvatarCatalog.shoes).id,
      expression: AvatarCatalog.expressionPerson,
      pose: AvatarCatalog.poseStanding,
      animation: null,
    ),
    colors: PersonColors(
      skin: _pick(hash, 3, AvatarCatalog.skinColors),
      hair: _pick(hash, 7, AvatarCatalog.hairColors),
      beard: null,
      eyes: _pick(hash, 5, AvatarCatalog.irisColors),
      top: _pick(hash, 12, AvatarCatalog.clothesColors),
      bottom: _pick(hash, 13, AvatarCatalog.clothesColors),
      outfit: null,
      outerwear: null,
      shoes: _pick(hash, 15, AvatarCatalog.clothesColors),
    ),
  );
}

/// Receita de animal estável. Sem coleira, peitoral nem medalha.
AnimalAvatarRecipe defaultAnimalAvatar(
  String? animalId, {
  required String species,
}) {
  final resolved = species == AvatarCatalog.cat
      ? AvatarCatalog.cat
      : AvatarCatalog.dog;
  final hash = avatarSeedHash(animalId);
  final shapes = AvatarCatalog.shapesFor(resolved);
  return AnimalAvatarRecipe(
    species: resolved,
    layers: AnimalLayers(
      base: AvatarCatalog.baseFor(resolved),
      shape: _pick(hash, 1, shapes).id,
      eyes: _pick(hash, 2, AvatarCatalog.animalEyes).id,
      collar: null,
      harness: null,
      medal: null,
      expression: AvatarCatalog.expressionAnimal,
      pose: AvatarCatalog.poseAnimal,
      animation: null,
    ),
    coat: AvatarCoat.unicolor(_pick(hash, 4, AvatarCatalog.unicolorColors)),
    colors: AnimalColors(eyes: _pick(hash, 3, AvatarCatalog.irisColors)),
  );
}
