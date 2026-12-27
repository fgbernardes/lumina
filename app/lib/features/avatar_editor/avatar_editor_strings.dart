import 'avatar_recipe.dart';

/// Textos pt-PT do editor. Passam para o ARB na integração.
class AvatarEditorStrings {
  const AvatarEditorStrings._();

  static const createPerson = 'Criar o meu avatar';
  static const editPerson = 'Editar avatar';
  static const createAnimal = 'Adicionar animal';
  static const editAnimal = 'Editar animal';

  static const back = 'Voltar';
  static const portrait = 'Retrato';
  static const fullBody = 'Corpo inteiro';
  static const surprise = 'Surpreende-me';
  static const save = 'Guardar';
  static const saving = 'A guardar…';
  static const saved = 'Avatar guardado';
  static const saveFailed =
      'Não foi possível guardar. As tuas escolhas estão aqui.';
  static const retry = 'Tentar novamente';
  static const undo = 'Desfazer';
  static const nothingToUndo = 'Nada para desfazer';
  static const noChanges = 'Não há alterações';
  static const selected = 'Selecionado';
  static const noneM = 'Nenhum';
  static const noneF = 'Nenhuma';
  static const barefoot = 'Descalço';
  static const noHair = 'Sem cabelo';

  static const leaveTitle = 'Sair sem guardar?';
  static const leaveBody = 'As tuas escolhas ainda não foram guardadas.';
  static const keepEditing = 'Continuar a editar';
  static const leave = 'Sair sem guardar';

  static const previewLabel = 'Prévia do avatar';
  static const categoriesLabel = 'Categorias';
  static const optionsLabel = 'Escolhas';

  static const catBody = 'Corpo';
  static const catFace = 'Rosto';
  static const catSkin = 'Pele';
  static const catHair = 'Cabelo';
  static const catBeard = 'Barba';
  static const catClothes = 'Vestuário';
  static const catShoes = 'Calçado';
  static const catAccessories = 'Acessórios';
  static const catMobility = 'Mobilidade e apoio';
  static const catSpecies = 'Espécie';
  static const catShape = 'Base e forma';
  static const catCoat = 'Pelagem';
  static const catEyes = 'Olhos';

  static const silhouette = 'Silhueta';
  static const ageBand = 'Faixa visual';
  static const face = 'Rosto';
  static const eyes = 'Olhos';
  static const eyebrows = 'Sobrancelhas';
  static const iris = 'Cor dos olhos';
  static const skinTone = 'Tom de pele';
  static const skinMarks = 'Marcas';
  static const hairStyle = 'Penteado';
  static const hairColor = 'Cor do cabelo';
  static const beardStyle = 'Forma da barba';
  static const beardColor = 'Cor da barba';
  static const top = 'Parte de cima';
  static const bottom = 'Parte de baixo';
  static const outfit = 'Conjunto';
  static const outerwear = 'Casaco';
  static const topColor = 'Cor de cima';
  static const bottomColor = 'Cor de baixo';
  static const outfitColor = 'Cor do conjunto';
  static const outerColor = 'Cor do casaco';
  static const shoes = 'Calçado';
  static const glasses = 'Óculos';
  static const headwear = 'Peça de cabeça';
  static const extras = 'Extras';
  static const pose = 'Pose';
  static const supports = 'Apoios';
  static const species = 'Espécie';
  static const shape = 'Forma';
  static const baseCaption = 'Base';
  static const coatKind = 'Tipo de pelagem';
  static const coatColor = 'Cores';
  static const collar = 'Coleira';
  static const harness = 'Peitoral';
  static const medal = 'Medalha';
  static const medalNeeds = 'Põe uma coleira ou um peitoral primeiro.';
  static const standingNeeds = 'Tira a cadeira para ficar em pé.';
  static const dog = 'Cão';
  static const cat = 'Gato';
  static const coatUni = 'Uma cor';
  static const coatBi = 'Duas cores';
  static const coatTri = 'Três cores';

  static const pieces = <String, String>{
    'avatar-corpo-01': 'Silhueta de referência',
    'avatar-corpo-02': 'Silhueta esguia',
    'avatar-corpo-03': 'Silhueta robusta',
    'avatar-rosto-01': 'Rosto arredondado',
    'avatar-rosto-02': 'Rosto oval',
    'avatar-rosto-03': 'Rosto largo',
    'avatar-pele-marca-01': 'Sardas',
    'avatar-pele-marca-02': 'Marcas de pigmentação',
    'avatar-olhos-01': 'Olhos amendoados',
    'avatar-olhos-02': 'Olhos redondos',
    'avatar-olhos-03': 'Olhos grandes',
    'avatar-sobrancelhas-01': 'Sobrancelhas curvas',
    'avatar-sobrancelhas-02': 'Sobrancelhas retas',
    'avatar-sobrancelhas-03': 'Sobrancelhas grossas',
    'avatar-cabelo-01': 'Ondulado curto',
    'avatar-cabelo-02': 'Locs',
    'avatar-cabelo-03': 'Curto liso',
    'avatar-cabelo-04': 'Encaracolado',
    'avatar-cabelo-05': 'Comprido liso',
    'avatar-cabelo-06': 'Tranças',
    'avatar-cabelo-07': 'Ruivo com franja',
    'avatar-cabelo-08': 'Careca com pouco cabelo lateral',
    'avatar-barba-01': 'Barba curta',
    'avatar-barba-02': 'Bigode',
    'avatar-barba-03': 'Barba cheia',
    'avatar-oculos-01': 'Óculos redondos',
    'avatar-oculos-02': 'Óculos retangulares',
    'avatar-cabeca-01': 'Hijab',
    'avatar-cabeca-02': 'Turbante',
    'avatar-cabeca-03': 'Chapéu',
    'avatar-roupa-superior-01': 'Camisola com capuz',
    'avatar-roupa-superior-02': 'T-shirt',
    'avatar-roupa-superior-03': 'Camisa',
    'avatar-roupa-inferior-01': 'Calças',
    'avatar-roupa-inferior-02': 'Saia',
    'avatar-roupa-inferior-03': 'Calções',
    'avatar-conjunto-01': 'Jardineiras',
    'avatar-conjunto-02': 'Vestido',
    'avatar-casaco-01': 'Casaco',
    'avatar-casaco-02': 'Colete',
    'avatar-calcado-01': 'Sapatilhas',
    'avatar-calcado-02': 'Botas',
    'avatar-calcado-03': 'Sandálias',
    'avatar-acessorio-01': 'Brincos',
    'avatar-acessorio-03': 'Cachecol',
    'avatar-acessorio-04': 'Mochila',
    'avatar-apoio-cadeira-01': 'Cadeira de rodas',
    'avatar-apoio-bengala-01': 'Bengala',
    'avatar-apoio-auditivo-01': 'Aparelho auditivo à direita',
    'avatar-apoio-auditivo-02': 'Aparelho auditivo à esquerda',
    'avatar-expressao-01': 'Expressão neutra',
    'avatar-pose-01': 'Em pé',
    'avatar-pose-02': 'Sentado',
    'animal-cao-base': 'Cão',
    'animal-gato-base': 'Gato',
    'animal-cao-forma-01': 'Porte médio e orelhas caídas',
    'animal-cao-forma-02': 'Porte pequeno e orelhas em pé',
    'animal-cao-forma-03': 'Porte grande',
    'animal-gato-forma-01': 'Pelo comprido',
    'animal-gato-forma-02': 'Pelo curto e orelhas em pé',
    'animal-olhos-01': 'Olhos arredondados',
    'animal-olhos-02': 'Olhos amendoados',
    'animal-coleira-01': 'Coleira simples',
    'animal-peitoral-01': 'Peitoral simples',
    'animal-medalha-01': 'Medalha redonda',
    'animal-expressao-01': 'Expressão calma',
    'animal-pose-01': 'De pé',
    'pele-clara-neutra': 'Clara',
    'pele-clara-rosada': 'Clara rosada',
    'pele-media-dourada': 'Média dourada',
    'pele-media': 'Média',
    'pele-escura': 'Escura',
    'pele-escura-profunda': 'Escura profunda',
    'cabelo-preto': 'Preto',
    'cabelo-castanho-escuro': 'Castanho escuro',
    'cabelo-castanho': 'Castanho',
    'cabelo-ruivo': 'Ruivo',
    'cabelo-loiro': 'Loiro',
    'cabelo-grisalho': 'Grisalho',
    'cabelo-branco': 'Branco',
    'cabelo-coral': 'Coral',
    'cabelo-rosa': 'Rosa',
    'iris-castanha': 'Castanha',
    'iris-verde': 'Verde',
    'iris-azul': 'Azul',
    'iris-mel': 'Mel',
    'roupa-turquesa': 'Turquesa',
    'roupa-verde': 'Verde',
    'roupa-petroleo': 'Petróleo',
    'roupa-ambar': 'Âmbar',
    'roupa-lavanda': 'Lavanda',
    'roupa-coral': 'Coral',
    'roupa-creme': 'Creme',
    'roupa-azul': 'Azul',
    'pelagem-branco': 'Branco',
    'pelagem-cinzento': 'Cinzento',
    'pelagem-preto': 'Preto',
    'pelagem-amarelo': 'Amarelo',
    'pelagem-laranja': 'Laranja',
    'pelagem-castanho': 'Castanho',
    'pelagem-castanho-claro': 'Castanho claro',
    'pelagem-castanho-escuro': 'Castanho escuro',
    'pelagem-bege': 'Bege',
    'crianca': 'Criança',
    'jovem': 'Jovem',
    'adulto': 'Adulto',
    'pessoa-mais-velha': 'Pessoa mais velha',
  };

  static String piece(String id) => pieces[id] ?? id;

  static String titleFor(AvatarRecipe recipe, {required bool isNew}) {
    if (recipe is AnimalAvatarRecipe) {
      return isNew ? createAnimal : editAnimal;
    }
    return isNew ? createPerson : editPerson;
  }

  static String coatPair(String second) =>
      '${piece('pelagem-branco')} e ${piece(second)}';

  static String coatTrio(String first, String second) =>
      '${piece('pelagem-branco')}, ${piece(first)} e ${piece(second)}';
}
