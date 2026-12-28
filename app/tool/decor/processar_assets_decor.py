"""Lumina. Requer Pillow e numpy. Executar com a opção de ajuda para ver a CLI."""
import argparse
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps

# Dimensões da tabela IMAGENS_GEMINI.md
TAMANHOS = {
    "sofa_2": (3, 1),
    "armchair": (1, 1),
    "coffee_table": (2, 1),
    "tv_stand": (2, 1),
    "bookshelf": (2, 1),
    "rug_round": (2, 2),
    "dining_table": (2, 2),
    "chair": (1, 1),
    "stove": (1, 1),
    "counter": (2, 1),
    "sink_kitchen": (1, 1),
    "fridge": (1, 1),
    "dishwasher": (1, 1),
    "bed_double": (2, 3),
    "bed_single": (1, 2),
    "nightstand": (1, 1),
    "wardrobe": (2, 1),
    "bathtub": (2, 1),
    "shower": (1, 1),
    "toilet": (1, 1),
    "basin": (1, 1),
    "washer": (1, 1),
    "laundry_basket": (1, 1),
    "desk": (2, 1),
    "office_chair": (1, 1),
    "filing_cabinet": (1, 1),
    "floor_lamp": (1, 1),
    "coat_rack": (1, 1),
    "car": (2, 3),
    "workbench": (2, 1),
    "toolbox": (1, 1),
    "bicycle": (1, 2),
    "metal_shelf": (2, 1),
    "metal_cabinet": (2, 1),
    "pallet": (2, 2),
    "hand_truck": (1, 2),
    "plant_pot": (1, 1),
    "planter": (2, 1),
    "plant_monstera": (1, 1),
    "plant_ficus": (1, 1),
    "plant_snake": (1, 1),
    "plant_fern": (1, 1),
    "plant_palm": (1, 1),
    "plant_cactus": (1, 1),
    "plant_succulent": (1, 1),
    "plant_aloe": (1, 1),
    "plant_peace_lily": (1, 1),
    "plant_orchid": (1, 1),
    "plant_lavender": (1, 1),
    "plant_basil": (1, 1),
    "plant_olive": (1, 1),
    "plant_lemon": (1, 1),
}

# Matiz em graus, saturação e valor entre 0 e 255.
AMBAR = (16, 43, 62, 215, 121, 255)
MADEIRA = (12, 46, 45, 218, 102, 255)
AZUL = (145, 202, 36, 255, 96, 255)
LILAS = (239, 293, 24, 145, 110, 255)
PETROLEO = (163, 195, 83, 255, 96, 255)
CORAL = (344, 18, 55, 255, 140, 255)
CREME = (28, 62, 18, 92, 175, 255)
CORPO = (145, 234, 58, 255, 115, 255)
CATALOGO = {k: dict(body=[CORPO]) for k in TAMANHOS if not k.startswith("plant")}
for chave in "coffee_table tv_stand bookshelf nightstand laundry_basket desk workbench pallet".split():
    CATALOGO[chave] = dict(wood=[MADEIRA])
for chave in ("sofa_2", "armchair"):
    CATALOGO[chave] = dict(fabric=[AZUL, CREME], cushions=[AMBAR, CORAL, LILAS])
for chave in ("chair", "dining_table"):
    CATALOGO[chave] = dict(wood=[MADEIRA], seat=[AZUL, CORAL])
for chave in ("bed_double", "bed_single"):
    CATALOGO[chave] = dict(fabric=[AZUL, CREME], cushions=[LILAS, CORAL],
                           headboard=[PETROLEO], wood=[MADEIRA])
CATALOGO.update(rug_round=dict(fabric=[AZUL, CREME], accent=[AMBAR, CORAL]),
                coat_rack=dict(wood=[MADEIRA], fabric=[LILAS, CORAL]),
                floor_lamp=dict(fabric=[AMBAR, CREME]),
                office_chair=dict(seat=[AZUL, CORAL, AMBAR]))
for chave in "fridge stove counter sink_kitchen dishwasher washer filing_cabinet metal_shelf metal_cabinet".split():
    CATALOGO[chave] = dict(body=[AZUL])
for chave in ("car", "bicycle", "toolbox", "hand_truck"):
    CATALOGO[chave] = dict(body=[CORPO, CORAL, AMBAR])
for chave in ("bathtub", "basin", "toilet"):
    CATALOGO[chave] = dict(body=[AZUL, CREME])
CATALOGO["wardrobe"] = dict(body=[MADEIRA, AZUL])
PLANTA = dict(pot=[AMBAR])


def tabela(caminho):
    dados = {}
    for linha in caminho.read_text(encoding="utf-8-sig").splitlines():
        if "|" not in linha:
            continue
        medida = re.search(r"(?<!\d)([1-9])\s*(?:[xX×]|por)\s*([1-9])(?!\d)", linha)
        if medida:
            for nome in re.findall(r"[a-z][a-z0-9_]*", linha.lower()):
                if nome in CATALOGO or nome == "planter" or nome.startswith("plant_"):
                    dados[nome] = tuple(map(int, medida.groups()))
    return dados


def identificar(stem):
    nome = re.sub(r"^\d+[-_ ]+", "", stem.lower())
    if nome in TAMANHOS and nome.startswith("plant"):
        return nome, nome + ".green"
    if nome in CATALOGO:
        return nome, nome
    m = re.fullmatch(r"(plant_\w+?|planter)[._-](green|wilted|verde|murcho|murcha)", nome)
    if not m:
        raise ValueError("Chave desconhecida ou estado da planta em falta")
    base, estado = m.groups()
    return base, base + (".green" if estado in ("green", "verde") else ".wilted")


def dilatar(m, n):
    return np.asarray(Image.fromarray(m.astype("uint8")).filter(ImageFilter.MaxFilter(n))) > 0


def recortar(im, celulas):
    pixels = np.array(ImageOps.exif_transpose(im).convert("RGBA"))
    r, g, b = pixels[:, :, :3].astype(np.int16).transpose(2, 0, 1)
    excesso = np.minimum(r, b) - g
    fundo = (excesso > 100) & (np.abs(r-b) < 92) & (g < 125)
    perto = dilatar(fundo, 7)
    # Na transição JPEG a luminância conserva melhor a borda que a crominância.
    luz = (77*r.astype(np.int32) + 150*g + 29*b) / 256
    borda = perto & (excesso > 0) & (luz < 151)
    opacidade = np.clip((105 - luz) / 49, 0, 1)
    opacidade[fundo & (excesso > 185)] = 0
    pixels[borda, 3] = np.rint(pixels[borda, 3] * opacidade[borda])
    pixels[borda, :3] = (38, 61, 66)
    pixels[fundo & ~borda, 3] = 0
    franja = perto & (excesso > 5) & ~borda
    pixels[franja, :3] = np.minimum(pixels[franja, :3], g[franja, None] + 5)
    obj = Image.fromarray(pixels)
    caixa = obj.getchannel("A").getbbox()
    if not caixa:
        raise ValueError("Imagem sem objeto visível")
    passo = 1024 // max(celulas)
    w, h = (c * passo for c in celulas)
    obj = ImageOps.contain(obj.crop(caixa), (w-2*round(.04*w), h-2*round(.04*h)),
                           Image.Resampling.LANCZOS)
    tela = Image.new("RGBA", (w, h))
    tela.paste(obj, ((w-obj.width)//2, (h-obj.height)//2))
    return tela


def faixa(h, s, v, limites):
    a, b, c, d, e, f = limites
    matiz = (h >= a) & (h <= b) if a <= b else (h >= a) | (h <= b)
    return matiz & (s >= c) & (s <= d) & (v >= e) & (v <= f)


def vaso(m):
    # Conserva o grupo inferior de linhas com largura significativa.
    contagem = m.sum(axis=1)
    linhas = np.flatnonzero(contagem >= max(2, contagem.max() * .12))
    if not len(linhas):
        return m
    meio = len(m)//2
    superior, inferior = contagem[:meio].sum(), contagem[meio:].sum()
    if (linhas[0] < len(m)*.35 and linhas[-1] > len(m)*.65
            and .55 * inferior < superior < 1.8 * inferior):
        # Vaso visto de cima com a borda entre as folhas.
        return m
    grupos = np.split(linhas, np.where(np.diff(linhas) > max(4, len(m)*.014))[0]+1)
    grupo = max(grupos, key=lambda a: contagem[a].sum() * (a[-1]+1)**2)
    m[:grupo[0]] = False
    m[grupo[-1]+1:] = False
    return m


def mascaras(im, chave):
    h, s, v = np.asarray(im.convert("RGB").convert("HSV")).transpose(2, 0, 1)
    h = h.astype(np.float32) * (360/255)
    livre = (np.asarray(im.getchannel("A")) == 255) & ~dilatar(v < 95, 3)
    partes = CATALOGO.get(chave, PLANTA)
    resultado = {}
    if "headboard" in partes:
        topo, fundo = im.getchannel("A").getbbox()[1::2]
        limite = round(topo + .14*(fundo-topo))
    for parte, limites in partes.items():
        m = livre & np.logical_or.reduce([faixa(h, s, v, x) for x in limites])
        if parte == "pot":
            m = vaso(m)
        if parte == "body":
            # Evita reflexos azulados claros e superfícies quase neutras.
            m &= ~((h > 175) & (h < 218) & (s < 100) & (v > 180))
        if parte == "headboard":
            m[limite:] = False
        if parte == "fabric" and "headboard" in partes:
            m[:limite] &= ~faixa(h, s, v, PETROLEO)[:limite]
        livre &= ~m
        resultado[parte] = Image.fromarray(m.astype("uint8") * 255)
    return resultado


def cobertura(m, total):
    p = 100 * np.count_nonzero(m) / total
    return dict(percentagem=round(p, 4), aviso="vazia" if p < 1 else
                "grande demais" if p > 95 else None)


def linha_previa(nome, im, masks):
    linha = Image.new("RGB", (1100, 245), "#eff3f5")
    desenho = ImageDraw.Draw(linha)
    desenho.text((10, 6), nome, fill="#263d42")
    for i, (parte, mascara) in enumerate([("original", None), *masks.items()]):
        mini = im.copy()
        if mascara is not None:
            mini.paste((0, 97, 255, 255), mask=mascara)
        mini.thumbnail((208, 184))
        x = i * 220
        linha.paste(mini, (x+(220-mini.width)//2, 28+(184-mini.height)//2), mini)
        desenho.text((x+10, 220), parte, fill="#263d42")
    return linha


def executar(entrada, saida, apenas=None, documento=None):
    if entrada.resolve() == saida.resolve():
        raise ValueError("Escolha pastas distintas")
    tamanhos = tabela(documento) if documento else {}
    saida.mkdir(parents=True, exist_ok=True)
    rel = dict(base="píxeis com alfa superior a zero", imagens={}, erros={})
    linhas = []
    encontrados = set()
    for arq in sorted(entrada.iterdir()):
        if not arq.is_file() or arq.suffix.lower() not in (".jpeg", ".jpg", ".png"):
            continue
        if ".mask." in arq.name or arq.name == "previa-mascaras.jpg":
            continue
        try:
            chave, nome = identificar(arq.stem)
            if apenas and not {nome, chave} & apenas:
                continue
            encontrados.update((nome, chave))
            if nome in rel["imagens"]:
                raise ValueError("Nome duplicado " + nome)
            cel = tamanhos.get(chave, TAMANHOS.get(chave, (1,1)))
            with Image.open(arq) as original:
                im = recortar(original, cel)
            masks = mascaras(im, chave)
            im.save(saida / (nome + ".png"))
            info = dict(celulas=cel, provisoria=chave not in tamanhos and chave not in TAMANHOS,
                        origem=arq.name, mascaras={})
            total = np.count_nonzero(im.getchannel("A"))
            for parte, m in masks.items():
                m.save(saida / f"{nome}.mask.{parte}.png")
                info["mascaras"][parte] = cobertura(m, total)
            linhas.append(linha_previa(nome, im, masks))
            rel["imagens"][nome] = info
        except (ValueError, OSError, Image.DecompressionBombError) as exc:
            if apenas and not any(k in arq.stem.lower() for k in apenas):
                continue
            rel["erros"][arq.name] = str(exc)
    for k in (apenas or set()) - encontrados:
        rel["erros"][k] = "Chave sem ficheiro"
    if linhas:
        folha = Image.new("RGB", (1100, 245*len(linhas)))
        for i, linha in enumerate(linhas):
            folha.paste(linha, (0, i*245))
        folha.save(saida / "previa-mascaras.jpg", quality=92)
    else:
        rel["erros"]["entrada"] = "Nenhuma imagem processada"
    (saida / "relatorio.json").write_text(json.dumps(rel, ensure_ascii=False, indent=2),
                                           encoding="utf-8")
    return rel


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--entrada", required=True, type=Path)
    p.add_argument("--saida", required=True, type=Path)
    p.add_argument("--apenas", help="Chaves separadas por vírgula")
    p.add_argument("--tabela", type=Path, help="Localização de IMAGENS_GEMINI.md")
    a = p.parse_args()
    doc = a.tabela or next((base / "IMAGENS_GEMINI.md" for base in
        (a.entrada, a.entrada/"docs", a.entrada.parent, a.entrada.parent/"docs", Path("docs"))
        if (base / "IMAGENS_GEMINI.md").is_file()), None)
    filtro = {s.strip().lower() for s in a.apenas.split(",")} if a.apenas else None
    try:
        rel = executar(a.entrada, a.saida, filtro, doc)
    except (ValueError, OSError) as exc:
        p.error(str(exc))
    for nome, info in rel["imagens"].items():
        if info["provisoria"]:
            print(nome, "dimensões provisórias", info["celulas"], file=sys.stderr)
        for parte, dados in info["mascaras"].items():
            if dados["aviso"]:
                print(nome, parte, dados["aviso"], file=sys.stderr)
    for nome, erro in rel["erros"].items():
        print(nome, erro, file=sys.stderr)
    return int(bool(rel["erros"]))


if __name__ == "__main__":
    sys.exit(main())
