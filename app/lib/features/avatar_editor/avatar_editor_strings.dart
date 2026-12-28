import 'package:flutter/widgets.dart';

import '../../core/i18n/gen/app_localizations.dart';
import 'avatar_recipe.dart';

/// Textos pt-PT do editor, lidos de [AppLocalizations].
class AvatarEditorStrings {
  const AvatarEditorStrings(this.t);

  final AppLocalizations t;

  static AvatarEditorStrings of(BuildContext context) =>
      AvatarEditorStrings(AppLocalizations.of(context));

  String get createPerson => t.avatarEditorCreatePerson;
  String get editPerson => t.avatarEditorEditPerson;
  String get createAnimal => t.avatarEditorCreateAnimal;
  String get editAnimal => t.avatarEditorEditAnimal;
  String get back => t.avatarEditorBack;
  String get portrait => t.avatarEditorPortrait;
  String get fullBody => t.avatarEditorFullBody;
  String get surprise => t.avatarEditorSurprise;
  String get save => t.avatarEditorSave;
  String get saving => t.avatarEditorSaving;
  String get saved => t.avatarEditorSaved;
  String get saveFailed => t.avatarEditorSaveFailed;
  String get retry => t.avatarEditorRetry;
  String get undo => t.avatarEditorUndo;
  String get nothingToUndo => t.avatarEditorNothingToUndo;
  String get noChanges => t.avatarEditorNoChanges;
  String get noneM => t.avatarEditorNoneM;
  String get noneF => t.avatarEditorNoneF;
  String get barefoot => t.avatarEditorBarefoot;
  String get noHair => t.avatarEditorNoHair;
  String get leaveTitle => t.avatarEditorLeaveTitle;
  String get leaveBody => t.avatarEditorLeaveBody;
  String get keepEditing => t.avatarEditorKeepEditing;
  String get leave => t.avatarEditorLeave;
  String get previewLabel => t.avatarEditorPreviewLabel;
  String get categoriesLabel => t.avatarEditorCategoriesLabel;
  String get optionsLabel => t.avatarEditorOptionsLabel;
  String get catBody => t.avatarEditorCatBody;
  String get catFace => t.avatarEditorCatFace;
  String get catSkin => t.avatarEditorCatSkin;
  String get catHair => t.avatarEditorCatHair;
  String get catBeard => t.avatarEditorCatBeard;
  String get catClothes => t.avatarEditorCatClothes;
  String get catShoes => t.avatarEditorCatShoes;
  String get catAccessories => t.avatarEditorCatAccessories;
  String get catMobility => t.avatarEditorCatMobility;
  String get catSpecies => t.avatarEditorCatSpecies;
  String get catShape => t.avatarEditorCatShape;
  String get catCoat => t.avatarEditorCatCoat;
  String get catEyes => t.avatarEditorCatEyes;
  String get silhouette => t.avatarEditorSilhouette;
  String get ageBand => t.avatarEditorAgeBand;
  String get face => t.avatarEditorFace;
  String get eyes => t.avatarEditorEyes;
  String get eyebrows => t.avatarEditorEyebrows;
  String get iris => t.avatarEditorIris;
  String get skinTone => t.avatarEditorSkinTone;
  String get skinMarks => t.avatarEditorSkinMarks;
  String get hairStyle => t.avatarEditorHairStyle;
  String get hairColor => t.avatarEditorHairColor;
  String get beardStyle => t.avatarEditorBeardStyle;
  String get beardColor => t.avatarEditorBeardColor;
  String get top => t.avatarEditorTop;
  String get bottom => t.avatarEditorBottom;
  String get outfit => t.avatarEditorOutfit;
  String get outerwear => t.avatarEditorOuterwear;
  String get topColor => t.avatarEditorTopColor;
  String get bottomColor => t.avatarEditorBottomColor;
  String get outfitColor => t.avatarEditorOutfitColor;
  String get outerColor => t.avatarEditorOuterColor;
  String get shoes => t.avatarEditorShoes;
  String get shoesColor => t.avatarEditorShoesColor;
  String get glasses => t.avatarEditorGlasses;
  String get glassesColor => t.avatarEditorGlassesColor;
  String get headwear => t.avatarEditorHeadwear;
  String get headwearColor => t.avatarEditorHeadwearColor;
  String get extras => t.avatarEditorExtras;
  String get pose => t.avatarEditorPose;
  String get supports => t.avatarEditorSupports;
  String get species => t.avatarEditorSpecies;
  String get shape => t.avatarEditorShape;
  String get baseCaption => t.avatarEditorBaseCaption;
  String get coatKind => t.avatarEditorCoatKind;
  String get coatColor => t.avatarEditorCoatColor;
  String get collar => t.avatarEditorCollar;
  String get collarColor => t.avatarEditorCollarColor;
  String get harness => t.avatarEditorHarness;
  String get harnessColor => t.avatarEditorHarnessColor;
  String get medal => t.avatarEditorMedal;
  String get medalColor => t.avatarEditorMedalColor;
  String get medalNeeds => t.avatarEditorMedalNeeds;
  String get standingNeeds => t.avatarEditorStandingNeeds;
  String get dog => t.avatarEditorDog;
  String get cat => t.avatarEditorCat;
  String get coatUni => t.avatarEditorCoatUni;
  String get coatBi => t.avatarEditorCoatBi;
  String get coatTri => t.avatarEditorCoatTri;
  String get demoThemeLight => t.avatarEditorDemoThemeLight;
  String get demoThemeDark => t.avatarEditorDemoThemeDark;
  String get demoSeePerson => t.avatarEditorDemoSeePerson;
  String get demoSeeAnimal => t.avatarEditorDemoSeeAnimal;
  String get demoSaveFail => t.avatarEditorDemoSaveFail;

  String piece(String id) => switch (id) {
    'avatar-corpo-01' => t.avatarEditorPieceAvatarCorpo01,
    'avatar-corpo-02' => t.avatarEditorPieceAvatarCorpo02,
    'avatar-corpo-03' => t.avatarEditorPieceAvatarCorpo03,
    'avatar-rosto-01' => t.avatarEditorPieceAvatarRosto01,
    'avatar-rosto-02' => t.avatarEditorPieceAvatarRosto02,
    'avatar-rosto-03' => t.avatarEditorPieceAvatarRosto03,
    'avatar-pele-marca-01' => t.avatarEditorPieceAvatarPeleMarca01,
    'avatar-pele-marca-02' => t.avatarEditorPieceAvatarPeleMarca02,
    'avatar-olhos-01' => t.avatarEditorPieceAvatarOlhos01,
    'avatar-olhos-02' => t.avatarEditorPieceAvatarOlhos02,
    'avatar-olhos-03' => t.avatarEditorPieceAvatarOlhos03,
    'avatar-sobrancelhas-01' => t.avatarEditorPieceAvatarSobrancelhas01,
    'avatar-sobrancelhas-02' => t.avatarEditorPieceAvatarSobrancelhas02,
    'avatar-sobrancelhas-03' => t.avatarEditorPieceAvatarSobrancelhas03,
    'avatar-cabelo-01' => t.avatarEditorPieceAvatarCabelo01,
    'avatar-cabelo-02' => t.avatarEditorPieceAvatarCabelo02,
    'avatar-cabelo-03' => t.avatarEditorPieceAvatarCabelo03,
    'avatar-cabelo-04' => t.avatarEditorPieceAvatarCabelo04,
    'avatar-cabelo-05' => t.avatarEditorPieceAvatarCabelo05,
    'avatar-cabelo-06' => t.avatarEditorPieceAvatarCabelo06,
    'avatar-cabelo-07' => t.avatarEditorPieceAvatarCabelo07,
    'avatar-cabelo-08' => t.avatarEditorPieceAvatarCabelo08,
    'avatar-barba-01' => t.avatarEditorPieceAvatarBarba01,
    'avatar-barba-02' => t.avatarEditorPieceAvatarBarba02,
    'avatar-barba-03' => t.avatarEditorPieceAvatarBarba03,
    'avatar-oculos-01' => t.avatarEditorPieceAvatarOculos01,
    'avatar-oculos-02' => t.avatarEditorPieceAvatarOculos02,
    'avatar-cabeca-01' => t.avatarEditorPieceAvatarCabeca01,
    'avatar-cabeca-02' => t.avatarEditorPieceAvatarCabeca02,
    'avatar-cabeca-03' => t.avatarEditorPieceAvatarCabeca03,
    'avatar-roupa-superior-01' => t.avatarEditorPieceAvatarRoupaSuperior01,
    'avatar-roupa-superior-02' => t.avatarEditorPieceAvatarRoupaSuperior02,
    'avatar-roupa-superior-03' => t.avatarEditorPieceAvatarRoupaSuperior03,
    'avatar-roupa-inferior-01' => t.avatarEditorPieceAvatarRoupaInferior01,
    'avatar-roupa-inferior-02' => t.avatarEditorPieceAvatarRoupaInferior02,
    'avatar-roupa-inferior-03' => t.avatarEditorPieceAvatarRoupaInferior03,
    'avatar-conjunto-01' => t.avatarEditorPieceAvatarConjunto01,
    'avatar-conjunto-02' => t.avatarEditorPieceAvatarConjunto02,
    'avatar-casaco-01' => t.avatarEditorPieceAvatarCasaco01,
    'avatar-casaco-02' => t.avatarEditorPieceAvatarCasaco02,
    'avatar-calcado-01' => t.avatarEditorPieceAvatarCalcado01,
    'avatar-calcado-02' => t.avatarEditorPieceAvatarCalcado02,
    'avatar-calcado-03' => t.avatarEditorPieceAvatarCalcado03,
    'avatar-acessorio-01' => t.avatarEditorPieceAvatarAcessorio01,
    'avatar-acessorio-03' => t.avatarEditorPieceAvatarAcessorio03,
    'avatar-acessorio-04' => t.avatarEditorPieceAvatarAcessorio04,
    'avatar-apoio-cadeira-01' => t.avatarEditorPieceAvatarApoioCadeira01,
    'avatar-apoio-bengala-01' => t.avatarEditorPieceAvatarApoioBengala01,
    'avatar-apoio-auditivo-01' => t.avatarEditorPieceAvatarApoioAuditivo01,
    'avatar-apoio-auditivo-02' => t.avatarEditorPieceAvatarApoioAuditivo02,
    'avatar-expressao-01' => t.avatarEditorPieceAvatarExpressao01,
    'avatar-pose-01' => t.avatarEditorPieceAvatarPose01,
    'avatar-pose-02' => t.avatarEditorPieceAvatarPose02,
    'animal-cao-base' => t.avatarEditorPieceAnimalCaoBase,
    'animal-gato-base' => t.avatarEditorPieceAnimalGatoBase,
    'animal-cao-forma-01' => t.avatarEditorPieceAnimalCaoForma01,
    'animal-cao-forma-02' => t.avatarEditorPieceAnimalCaoForma02,
    'animal-cao-forma-03' => t.avatarEditorPieceAnimalCaoForma03,
    'animal-gato-forma-01' => t.avatarEditorPieceAnimalGatoForma01,
    'animal-gato-forma-02' => t.avatarEditorPieceAnimalGatoForma02,
    'animal-olhos-01' => t.avatarEditorPieceAnimalOlhos01,
    'animal-olhos-02' => t.avatarEditorPieceAnimalOlhos02,
    'animal-coleira-01' => t.avatarEditorPieceAnimalColeira01,
    'animal-peitoral-01' => t.avatarEditorPieceAnimalPeitoral01,
    'animal-medalha-01' => t.avatarEditorPieceAnimalMedalha01,
    'animal-expressao-01' => t.avatarEditorPieceAnimalExpressao01,
    'animal-pose-01' => t.avatarEditorPieceAnimalPose01,
    'pele-clara-neutra' => t.avatarEditorPiecePeleClaraNeutra,
    'pele-clara-rosada' => t.avatarEditorPiecePeleClaraRosada,
    'pele-media-dourada' => t.avatarEditorPiecePeleMediaDourada,
    'pele-media' => t.avatarEditorPiecePeleMedia,
    'pele-escura' => t.avatarEditorPiecePeleEscura,
    'pele-escura-profunda' => t.avatarEditorPiecePeleEscuraProfunda,
    'cabelo-preto' => t.avatarEditorPieceCabeloPreto,
    'cabelo-castanho-escuro' => t.avatarEditorPieceCabeloCastanhoEscuro,
    'cabelo-castanho' => t.avatarEditorPieceCabeloCastanho,
    'cabelo-ruivo' => t.avatarEditorPieceCabeloRuivo,
    'cabelo-loiro' => t.avatarEditorPieceCabeloLoiro,
    'cabelo-grisalho' => t.avatarEditorPieceCabeloGrisalho,
    'cabelo-branco' => t.avatarEditorPieceCabeloBranco,
    'cabelo-coral' => t.avatarEditorPieceCabeloCoral,
    'cabelo-rosa' => t.avatarEditorPieceCabeloRosa,
    'iris-castanha' => t.avatarEditorPieceIrisCastanha,
    'iris-verde' => t.avatarEditorPieceIrisVerde,
    'iris-azul' => t.avatarEditorPieceIrisAzul,
    'iris-mel' => t.avatarEditorPieceIrisMel,
    'roupa-turquesa' => t.avatarEditorPieceRoupaTurquesa,
    'roupa-verde' => t.avatarEditorPieceRoupaVerde,
    'roupa-petroleo' => t.avatarEditorPieceRoupaPetroleo,
    'roupa-ambar' => t.avatarEditorPieceRoupaAmbar,
    'roupa-lavanda' => t.avatarEditorPieceRoupaLavanda,
    'roupa-coral' => t.avatarEditorPieceRoupaCoral,
    'roupa-creme' => t.avatarEditorPieceRoupaCreme,
    'roupa-azul' => t.avatarEditorPieceRoupaAzul,
    'pelagem-branco' => t.avatarEditorPiecePelagemBranco,
    'pelagem-cinzento' => t.avatarEditorPiecePelagemCinzento,
    'pelagem-preto' => t.avatarEditorPiecePelagemPreto,
    'pelagem-amarelo' => t.avatarEditorPiecePelagemAmarelo,
    'pelagem-laranja' => t.avatarEditorPiecePelagemLaranja,
    'pelagem-castanho' => t.avatarEditorPiecePelagemCastanho,
    'pelagem-castanho-claro' => t.avatarEditorPiecePelagemCastanhoClaro,
    'pelagem-castanho-escuro' => t.avatarEditorPiecePelagemCastanhoEscuro,
    'pelagem-bege' => t.avatarEditorPiecePelagemBege,
    'crianca' => t.avatarEditorPieceCrianca,
    'jovem' => t.avatarEditorPieceJovem,
    'adulto' => t.avatarEditorPieceAdulto,
    'pessoa-mais-velha' => t.avatarEditorPiecePessoaMaisVelha,
    _ => id,
  };

  String titleFor(AvatarRecipe recipe, {required bool isNew}) {
    if (recipe is AnimalAvatarRecipe) {
      return isNew ? createAnimal : editAnimal;
    }
    return isNew ? createPerson : editPerson;
  }

  String coatPair(String second) =>
      t.avatarEditorCoatPair(piece('pelagem-branco'), piece(second));

  String coatTrio(String first, String second) => t.avatarEditorCoatTrio(
    piece('pelagem-branco'),
    piece(first),
    piece(second),
  );

  String pieceColor(String name) => t.avatarEditorPieceColor(name);

  /// Texto do aviso de validação. O código fica na receita; a frase vem do ARB.
  String warning(String code, {String? detail}) {
    if (code.startsWith('colors.')) return t.avatarEditorWarnColor;
    const optionalLayers = {
      'outfit',
      'top',
      'bottom',
      'outerwear',
      'beard',
      'glasses',
      'headwear',
      'skinMarks',
      'shoes',
      'collar',
      'harness',
      'medal',
    };
    if (optionalLayers.contains(code)) return t.avatarEditorWarnOptional;
    const requiredLayers = {
      'body',
      'face',
      'eyes',
      'eyebrows',
      'expression',
      'pose',
    };
    if (requiredLayers.contains(code)) return t.avatarEditorWarnRequired;
    if (code == 'supports' || code == 'accessories') {
      return t.avatarEditorWarnDropped;
    }
    return switch (code) {
      'type.unknown' => t.avatarEditorWarnTypeUnknown,
      'schema.version' => t.avatarEditorWarnSchemaVersion,
      'ageBand.unknown' => t.avatarEditorWarnAgeBand,
      'clothes.conflict' => t.avatarEditorWarnClothesConflict,
      'clothes.incomplete' => t.avatarEditorWarnClothesIncomplete,
      'pose.wheelchair' => t.avatarEditorWarnPoseWheelchair,
      'animation.ignored' => t.avatarEditorWarnAnimation,
      'species.unknown' => t.avatarEditorWarnSpecies,
      'shape.species' => t.avatarEditorWarnShape(detail ?? ''),
      'base.species' => t.avatarEditorWarnBase,
      'medal.needsHolder' => t.avatarEditorWarnMedal,
      'coat.bicolor' => t.avatarEditorWarnCoatBi,
      'coat.tricolor' => t.avatarEditorWarnCoatTri,
      'coat.unicolor' => t.avatarEditorWarnCoatUni,
      'view.unknown' => t.avatarEditorWarnView,
      'hair.unknown' => t.avatarEditorWarnHairUnknown,
      _ => code,
    };
  }
}
