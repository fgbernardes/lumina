"""Prepara as imagens ilustradas dos objetos e das plantas para a app.

Junta três passos ao recorte de processar_assets_decor.py:

1. afina a máscara de cada parte, objeto a objeto, pela cor e pela zona da
   imagem, para bater certo com as partes que o desenho em código pinta;
2. troca por terra as pedras brancas que já vinham desenhadas em cinco plantas
   (as pedras são uma escolha de cada pessoa, ADR-065) e faz a máscara da terra;
3. reduz o tamanho e o número de cores de cada ficheiro.

Uso, a partir da raiz do repositório:

    python3 app/tool/decor/preparar_assets_decor.py \\
        --entrada <pasta com os jpeg> --saida app/assets/decor

Requer Pillow, numpy e scipy.
"""
import argparse
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.cluster.vq import kmeans2
from scipy.spatial import cKDTree

import processar_assets_decor as base

# Matiz em graus, saturação e valor entre 0 e 255.
TUDO = (0, 360, 0, 255, 0, 255)
BRANCO = (0, 360, 0, 78, 135, 255)
CINZENTO = (0, 360, 0, 62, 75, 235)
TURQUESA = (145, 200, 95, 255, 62, 255)
AMBAR = (8, 46, 62, 235, 105, 255)
MADEIRA = (8, 48, 45, 235, 80, 255)
LILAS = (239, 293, 24, 145, 90, 255)


def r(x0, y0, x1, y1):
    """Retângulo, em frações da imagem."""
    return ("r", x0, y0, x1, y1)


def a(x0, y0, x1, y1, raio):
    """Retângulo de cantos redondos: o raio é uma fração da largura."""
    return ("a", x0, y0, x1, y1, raio)


def e(cx, cy, rx, ry):
    """Elipse, pelo centro e pelos raios, em frações da imagem."""
    return ("e", cx, cy, rx, ry)


def p(*pontos):
    """Polígono, em frações da imagem."""
    return ("p", *pontos)


def parte(*cores, so=(), sem=()):
    """Uma parte: que cores tem, onde está ([so]) e o que fica de fora ([sem])."""
    return dict(cores=cores, so=so, sem=sem)


JANELAS_CARRO = [
    p((.28, .175), (.725, .175), (.7, .285), (.31, .285)),
    p((.295, .565), (.71, .565), (.76, .7), (.5, .715), (.245, .7)),
    r(.3, .285, .7, .565),
    r(.2, .25, .268, .405), r(.195, .405, .272, .652),
    r(.735, .25, .803, .405), r(.731, .405, .808, .652),
]
CESTO = p((.29, .64), (.4, .635), (.47, .505), (.56, .565), (.63, .6), (.75, .615),
          (.76, .72), (.56, .862), (.49, .85), (.29, .77), (.255, .71))
TORNEIRA = [e(.5, .14, .048, .052), r(.452, .14, .548, .25), r(.472, .2, .528, .4),
            p((.54, .15), (.6, .11), (.63, .11), (.632, .215), (.6, .22), (.54, .23))]
MARTELO = p((.395, .6), (.42, .47), (.46, .455), (.452, .55), (.645, .59),
            (.642, .68), (.452, .645), (.437, .73), (.395, .73))

PARTES = {
    "sofa_2": dict(fabric=parte(TURQUESA), cushions=parte(AMBAR, LILAS)),
    "armchair": dict(fabric=parte(LILAS), cushions=parte(AMBAR)),
    "coffee_table": dict(wood=parte(MADEIRA, sem=[e(.709, .487, .143, .285)])),
    "tv_stand": dict(wood=parte(MADEIRA)),
    "bookshelf": dict(wood=parte(MADEIRA, sem=[r(.108, .215, .627, .785),
                                               e(.79, .5, .1, .23)])),
    "rug_round": dict(fabric=parte(AMBAR), accent=parte(TURQUESA)),
    "dining_table": dict(wood=parte(MADEIRA), seat=parte(LILAS)),
    "chair": dict(wood=parte(MADEIRA), seat=parte(TURQUESA)),
    "stove": dict(body=parte(BRANCO, sem=[
        e(x, y, .146, .146) for x in (.29, .708) for y in (.279, .608)])),
    "counter": dict(body=parte(TURQUESA, so=[r(0, .72, 1, 1)])),
    "sink_kitchen": dict(body=parte(CINZENTO, sem=[a(.162, .28, .838, .835, .06), *TORNEIRA])),
    "fridge": dict(body=parte(TURQUESA)),
    "dishwasher": dict(body=parte(BRANCO, sem=[a(.224, .3, .776, .65, .045),
                                               r(0, .793, 1, .907)])),
    "bed_double": dict(fabric=parte(TURQUESA, (145, 200, 60, 255, 120, 255), so=[r(0, .38, 1, 1)]),
                       cushions=parte(LILAS),
                       headboard=parte(TURQUESA, so=[r(0, 0, 1, .2)]),
                       wood=parte(MADEIRA)),
    "bed_single": dict(fabric=parte(AMBAR, so=[r(.08, .398, .93, .497), r(.1, .497, .902, .878)]),
                       cushions=parte(LILAS),
                       headboard=parte(TURQUESA, so=[r(0, 0, 1, .2)]),
                       wood=parte(MADEIRA, sem=[r(.08, .2, .93, .497), r(.1, .2, .902, .878)])),
    "nightstand": dict(wood=parte(MADEIRA, sem=[e(.5, .503, .172, .172)])),
    "wardrobe": dict(body=parte(TURQUESA)),
    "bathtub": dict(body=parte(BRANCO, sem=[a(.16, .19, .862, .81, .14), r(.06, .46, .215, .54),
                                            *(e(.093, y, .026, .052) for y in (.37, .5, .637)),
                                            e(.745, .41, .035, .07), e(.792, .5, .03, .06),
                                            e(.755, .58, .025, .05)])),
    "shower": dict(body=parte(BRANCO, sem=[
        e(.278, .277, .087, .087), e(.5, .5, .056, .056),
        p((.095, .085), (.15, .08), (.275, .205), (.25, .26), (.1, .145))])),
    "toilet": dict(body=parte(BRANCO, sem=[e(.5, .678, .138, .163), e(.5, .147, .046, .046)])),
    "basin": dict(body=parte(TURQUESA, sem=[e(.5, .504, .325, .256), e(.5, .145, .048, .055), r(.452, .15, .548, .27)])),
    "washer": dict(body=parte(BRANCO, sem=[a(.101, .084, .899, .221, .025), e(.5, .576, .329, .329)])),
    "laundry_basket": dict(wood=parte(MADEIRA, sem=[CESTO])),
    "desk": dict(wood=parte(MADEIRA, sem=[e(.807, .405, .062, .125), e(.865, .47, .03, .07)])),
    "office_chair": dict(seat=parte((145, 200, 110, 255, 62, 255),
                                    so=[r(.235, .27, .765, .765), r(.235, .03, .765, .29)])),
    "filing_cabinet": dict(body=parte(CINZENTO, sem=[a(.387, y, .611, y + .046, .022)
                                                     for y in (.186, .477, .769)])),
    "floor_lamp": dict(fabric=parte(AMBAR, sem=[e(.5, .5, .13, .13)])),
    "coat_rack": dict(wood=parte(MADEIRA), fabric=parte(LILAS)),
    "car": dict(body=parte(TURQUESA, sem=JANELAS_CARRO)),
    "workbench": dict(wood=parte(MADEIRA, sem=[a(.066, .1, .937, .252, .01), MARTELO,
                                               a(.082, .33, .298, .615, .015)])),
    "toolbox": dict(body=parte(TURQUESA)),
    "bicycle": dict(body=parte(TURQUESA)),
    "metal_shelf": dict(body=parte(CINZENTO, sem=[a(.118, .205, .353, .775, .015), a(.38, .2, .62, .79, .02),
                                                  a(.65, .205, .882, .775, .015)])),
    "metal_cabinet": dict(body=parte(TURQUESA)),
    "pallet": dict(wood=parte(MADEIRA, sem=[a(.106, .106, .618, .512, .02)])),
    "hand_truck": dict(body=parte(TURQUESA)),
}

# O aro do vaso é igual em todas as plantas redondas, menos na «plant_pot» verde.
ARO = dict(pot=parte(AMBAR, sem=[e(.5, .5, .375, .375)]))
VASO = {
    "plant_pot.green": dict(pot=parte(AMBAR, so=[e(.5, .5, .26, .26)], sem=[e(.5, .5, .165, .165)])),
    "planter.green": dict(pot=parte(AMBAR, sem=[r(.1, .2, .9, .8)])),
    "planter.wilted": dict(pot=parte(AMBAR, sem=[r(.09, .2, .91, .8)])),
}
# Onde pode haver terra.
DENTRO = {
    "plant_pot.green": e(.5, .5, .2, .2),
    "planter.green": r(.105, .2, .895, .8),
    "planter.wilted": r(.09, .2, .91, .8),
}
TERRA = (92, 60, 39)
COM_PEDRAS = {"plant_orchid", "plant_lavender", "plant_basil", "plant_olive", "plant_lemon"}


def zona(forma, w, h):
    tipo, *v = forma
    im = Image.new("L", (w, h))
    d = ImageDraw.Draw(im)
    if tipo == "r":
        d.rectangle((v[0] * w, v[1] * h, v[2] * w, v[3] * h), fill=255)
    elif tipo == "a":
        d.rounded_rectangle((v[0] * w, v[1] * h, v[2] * w, v[3] * h), v[4] * w, fill=255)
    elif tipo == "e":
        d.ellipse(((v[0] - v[2]) * w, (v[1] - v[3]) * h, (v[0] + v[2]) * w, (v[1] + v[3]) * h), fill=255)
    else:
        d.polygon([(x * w, y * h) for x, y in v], fill=255)
    return np.asarray(im) > 0


def hsv(im):
    h, s, v = np.asarray(im.convert("RGB").convert("HSV")).transpose(2, 0, 1)
    return h.astype(np.float32) * (360 / 255), s, v


def mascara(im, regra):
    """Os pontos de [im] que pertencem à parte, limpos de pintas e de buracos."""
    w, h = im.size
    m = np.logical_or.reduce([base.faixa(*hsv(im), c) for c in regra["cores"]])
    m &= np.asarray(im.getchannel("A")) > 200
    if regra["so"]:
        m &= np.logical_or.reduce([zona(f, w, h) for f in regra["so"]])
    m = ndimage.binary_opening(m, iterations=1)
    # Tapa os pontos soltos (um brilho, um grão), mas não os objetos.
    furos, n = ndimage.label(~m)
    if n:
        areas = np.bincount(furos.ravel())
        m |= (areas < w * h * .0004)[furos] & (furos > 0)
    for f in regra["sem"]:
        m &= ~zona(f, w, h)
    ilhas, n = ndimage.label(m)
    if n:
        areas = np.bincount(ilhas.ravel())
        m &= (areas >= w * h * .0002)[ilhas]
    return m


def folhagem(im, nome):
    """O que está por cima da terra ou das pedras, dentro do vaso."""
    chave = nome.split(".")[0]
    h, s, v = hsv(im)
    if chave in COM_PEDRAS:
        petala = (h > 235) & (h < 310) & (s > 14)
        pedra = (s < 62) & (v > 128) & ~petala
        # Entre duas pedras há sombra escura e sem cor.
        pedra = ndimage.binary_closing(ndimage.binary_opening(pedra, iterations=1), iterations=5)
        return ~pedra
    terra = (h > 6) & (h < 34) & (s > 95) & (v < 122) & (v > 26)
    terra = ndimage.binary_opening(terra, iterations=2)
    return ~ndimage.binary_closing(terra, iterations=3)


def terra(im, nome):
    """Máscara da terra à vista, onde as pedras de escolher vão assentar."""
    w, h = im.size
    raio = zona(DENTRO.get(nome, e(.5, .5, .392, .392)), w, h)
    m = raio & ~folhagem(im, nome)
    if nome.split(".")[0] in COM_PEDRAS:
        # Junto ao vaso só sobra o que tem cor de folha ou de flor.
        h_, s_, v_ = hsv(im)
        vivo = ndimage.binary_opening((h_ > 48) & (h_ < 310) & (s_ > 62), iterations=2)
        m |= raio & ~zona(e(.5, .5, .352, .352), w, h) & ~vivo
    ilhas, n = ndimage.label(m)
    if n:
        areas = np.bincount(ilhas.ravel())
        m &= (areas >= w * h * .0003)[ilhas]
    return m


def tirar_pedras(im, m):
    """Põe terra no lugar das pedras: a cor da terra das outras plantas, com grão."""
    w, h = im.size
    acaso = np.random.default_rng(65)
    grao = np.zeros((h, w), np.float32)
    for sigma, forca in ((2, .035), (9, .05), (34, .06)):
        g = ndimage.gaussian_filter(acaso.standard_normal((h, w)), sigma)
        grao += forca * g / g.std()
    y, x = np.mgrid[0:h, 0:w]
    raio = np.hypot(x / w - .5, y / h - .5) / .392
    canto = np.hypot(x / w - .53, y / h - .535) / .392
    luz = (1 + grao) * (1 - .45 * np.clip((np.maximum(raio, canto) - .82) / .2, 0, 1))
    out = np.asarray(TERRA, np.float32) * luz[..., None]
    # A sombra das folhas sobre a terra, com a luz de cima e da esquerda.
    solido = (np.asarray(im.getchannel("A")) > 200) & ~m & zona(e(.5, .5, .39, .39), *im.size)
    sombra = ndimage.gaussian_filter(np.roll(solido.astype(np.float32), (10, 7), (0, 1)), 7)
    out[m] *= (1 - .45 * sombra[m])[:, None]
    # Esbate a passagem, para não ficar uma orla branca à volta das folhas.
    peso = ndimage.gaussian_filter(m.astype(np.float32), 1.0)[..., None]
    novo = np.asarray(im.convert("RGB")).astype(np.float32) * (1 - peso) + out * peso
    novo[m] = out[m]
    fim = Image.fromarray(novo.clip(0, 255).astype("uint8")).convert("RGBA")
    fim.putalpha(im.getchannel("A"))
    return fim


def reduzir(im, lado):
    f = lado / max(im.size)
    medida = (round(im.width * f), round(im.height * f))
    if im.mode != "RGBA":
        return im.resize(medida, Image.Resampling.LANCZOS)
    # Com a cor já multiplicada pela transparência não aparece uma orla escura.
    return im.convert("RGBa").resize(medida, Image.Resampling.LANCZOS).convert("RGBA")


def paleta(im):
    """As 256 cores que melhor contam a imagem, para os sombreados ficarem lisos."""
    pontos = np.asarray(im).reshape(-1, 4).astype(np.float32)
    # Na orla conta a cor já multiplicada pela transparência.
    pontos[pontos[:, 3] < 10] = 0
    pontos[:, :3] *= pontos[:, 3:] / 255
    unicos = np.unique(pontos, axis=0)
    amostra = unicos[np.random.default_rng(1).permutation(len(unicos))[:12000]]
    inicio = amostra[:: max(1, len(amostra) // 255)][:255]
    centros, _ = kmeans2(amostra, inicio, iter=12, minit="matrix", missing="warn")
    centros = np.vstack([[0, 0, 0, 0], centros]).clip(0, 255)
    _, qual = cKDTree(centros).query(pontos)
    fim = Image.fromarray(qual.reshape(im.height, im.width).astype("uint8"), "P")
    cores = centros[:, :3] * 255 / np.maximum(centros[:, 3:], 1)
    fim.putpalette(cores.round().clip(0, 255).astype("uint8").tobytes())
    fim.info["transparency"] = bytes(centros[:, 3].round().astype("uint8"))
    return fim


def gravar(im, caminho):
    """PNG com paleta: até 256 cores para uma imagem, 16 cinzentos para uma máscara."""
    if im.mode == "RGBA":
        im = paleta(im)
    else:
        im = im.point(lambda x: round(x / 17) * 17).quantize(16, dither=Image.Dither.NONE)
    im.save(caminho, optimize=True)


def lado(celulas):
    """A app não usa mais de 384 pontos (loadRecolored)."""
    return 320 if max(celulas) == 1 else 384


def preparar_um(ficheiro, saida):
    chave, nome = base.identificar(ficheiro.stem)
    with Image.open(ficheiro) as original:
        im = base.recortar(original, base.TAMANHOS[chave])
    partes = PARTES.get(chave) or VASO.get(nome, ARO)
    mascaras = {k: mascara(im, regra) for k, regra in partes.items()}
    if chave.startswith("plant"):
        mascaras["soil"] = terra(im, nome)
        if chave in COM_PEDRAS:
            im = tirar_pedras(im, mascaras["soil"])
    n = lado(base.TAMANHOS[chave])
    pequena = reduzir(im, n)
    gravar(pequena, saida / f"{nome}.png")
    prontas = {}
    for k, m in mascaras.items():
        prontas[k] = reduzir(Image.fromarray(m.astype("uint8") * 255), n)
        gravar(prontas[k], saida / f"{nome}.mask.{k}.png")
    return nome, pequena, prontas


def preparar(entrada, saida):
    saida.mkdir(parents=True, exist_ok=True)
    ficheiros = [f for f in sorted(entrada.iterdir()) if f.suffix.lower() in (".jpeg", ".jpg", ".png")]
    with ProcessPoolExecutor() as grupo:
        return list(grupo.map(preparar_um, ficheiros, [saida] * len(ficheiros)))


def folha(previas, caminho, colunas=3, celula=150):
    """Uma folha para ver as máscaras de uma vez: a parte fica a azul."""
    linhas = -(-len(previas) // colunas)
    im = Image.new("RGB", (colunas * celula * 5, linhas * (celula + 14)), "#eff3f5")
    d = ImageDraw.Draw(im)
    for i, (nome, obj, mascaras) in enumerate(previas):
        x, y = i % colunas * celula * 5, i // colunas * (celula + 14)
        d.text((x + 2, y), nome + ": " + ", ".join(mascaras), fill="#263d42")
        for j, m in enumerate([None, *mascaras.values()]):
            mini = obj.copy()
            if m is not None:
                mini.paste((0, 97, 255, 255), mask=m)
            mini.thumbnail((celula - 4, celula - 4))
            im.paste(mini, (x + j * celula, y + 12), mini)
    im.save(caminho)


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--entrada", required=True, type=Path)
    a.add_argument("--saida", required=True, type=Path)
    a.add_argument("--previa", type=Path, help="Folha com as máscaras, para rever")
    o = a.parse_args()
    previas = preparar(o.entrada, o.saida)
    if o.previa:
        folha(previas, o.previa)
    total = sum(f.stat().st_size for f in o.saida.glob("*.png"))
    print(f"{len(previas)} imagens, {total / 1024:.0f} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
