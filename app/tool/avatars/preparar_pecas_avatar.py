"""Prepara as peças ilustradas dos avatares para a app.

As peças de origem são PNG de 1664 por 2496 pontos, todas no mesmo
enquadramento. Este programa:

1. tira os restos de pele e de fundo e separa sobrancelhas, olhos e calções da
   base, para cada um poder mudar;
2. faz a máscara da parte que muda de cor em cada peça (ADR-062);
3. deriva, das peças que existem, as que ainda não têm desenho próprio (barba
   cheia, bigode, casaco, colete, peitilho, rastas...) e modela as restantes
   (hijab, turbante, chapéu, sandálias, brincos, mochila, bengala, aparelhos).
   São provisórias: basta pôr a peça final na entrada para as trocar;
4. reduz para metade, corta o vazio e grava o índice `pecas.json`.

Uso, a partir da raiz do repositório:

    python3 app/tool/avatars/preparar_pecas_avatar.py \\
        --entrada <pasta com os png> --saida app/assets/avatars

Requer Pillow, numpy e scipy.
"""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "decor"))
from preparar_assets_decor import gravar  # noqa: E402

TELA = (1664, 2496)
ESCALA = .5
# A luz vem de cima, da direita e da frente, como na base.
LUZ = np.array([.42, -.5, .76])


def ler(pasta, nome):
    im = np.asarray(Image.open(pasta / f"{nome}.png").convert("RGBA")).astype(np.float32)
    if im.shape[:2] != TELA[::-1]:
        raise ValueError(f"{nome}: a tela tem de ser {TELA}")
    return im.copy()


def hsv(px):
    im = Image.fromarray(px[..., :3].clip(0, 255).astype("uint8")).convert("HSV")
    h, s, v = np.asarray(im).astype(np.float32).transpose(2, 0, 1)
    return h * (360 / 255), s, v


def suave(m, sigma=1.2):
    """Uma máscara com a orla macia, de 0 a 1."""
    return ndimage.gaussian_filter(m.astype(np.float32), sigma)


def forma(desenhar, sigma=1.2):
    im = Image.new("L", TELA)
    desenhar(ImageDraw.Draw(im))
    return suave(np.asarray(im) > 0, sigma)


def poligono(*pontos, sigma=1.2):
    return forma(lambda d: d.polygon(pontos, fill=255), sigma)


def elipse(cx, cy, rx, ry, sigma=1.2):
    return forma(lambda d: d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=255), sigma)


def curva(pontos, passos=24):
    """Uma linha macia que passa por todos os pontos (Catmull e Rom)."""
    p = [pontos[0], *pontos, pontos[-1]]
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(passos):
            t = i / passos
            out.append(tuple(
                .5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t
                      + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in (0, 1)))
    return [*out, tuple(pontos[-1])]


def traco(pontos, largura, sigma=1.2):
    pontos = curva(pontos, 220)

    def desenhar(d):
        for x, y in pontos:
            d.ellipse((x - largura / 2, y - largura / 2, x + largura / 2, y + largura / 2), fill=255)
    return forma(desenhar, sigma)


def pontos_fechados(pontos, sigma=1.2):
    return poligono(*curva([*pontos, pontos[0]]), sigma=sigma)


def ilhas(m, minimo):
    """Fica só com as manchas com pelo menos [minimo] pontos."""
    rotulo, n = ndimage.label(m)
    if not n:
        return m
    areas = np.bincount(rotulo.ravel())
    areas[0] = 0
    return (areas >= minimo)[rotulo]


def com_alfa(px, a):
    out = px.copy()
    out[..., 3] = a.clip(0, 1) * 255
    return out


def cortar(px, a):
    return com_alfa(px, px[..., 3] / 255 * a)


def por_cima(baixo, cima):
    a, b = cima[..., 3:] / 255, baixo[..., 3:] / 255
    alfa = a + b * (1 - a)
    cor = (cima[..., :3] * a + baixo[..., :3] * b * (1 - a)) / np.maximum(alfa, 1e-6)
    return np.concatenate([cor, alfa * 255], axis=2)


def mover(px, matriz, centro=(0, 0)):
    """Estica ou desloca uma peça: ((sx, k, dx), (kx, sy, dy)) à volta de [centro]."""
    (a, b, dx), (c, d, dy) = matriz
    inv = np.linalg.inv(np.array([[a, b], [c, d]], np.float64))
    cx, cy = centro
    ox = cx - inv[0, 0] * (cx + dx) - inv[0, 1] * (cy + dy)
    oy = cy - inv[1, 0] * (cx + dx) - inv[1, 1] * (cy + dy)
    im = Image.fromarray(px.clip(0, 255).astype("uint8")).convert("RGBa")
    im = im.transform(TELA, Image.Transform.AFFINE,
                      (inv[0, 0], inv[0, 1], ox, inv[1, 0], inv[1, 1], oy), Image.Resampling.BICUBIC)
    return np.asarray(im.convert("RGBA")).astype(np.float32).copy()


def volume(m, cor, raio, vincos=None, grao=2.5, brilho=0.0):
    """Dá volume a uma forma lisa: cheia ao meio e a cair para as orlas."""
    ligada = m > .5
    d = np.minimum(ndimage.distance_transform_edt(ligada) / raio, 1)
    altura = ndimage.gaussian_filter(np.sqrt(1 - (1 - d) ** 2) * raio, max(1.5, raio / 14))
    if vincos is not None:
        altura = altura - vincos * raio * .16
    gy, gx = np.gradient(altura)
    n = np.stack([-gx, -gy, np.ones_like(gx)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    difusa = np.clip(n @ (LUZ / np.linalg.norm(LUZ)), 0, 1)
    luz = .42 + .66 * difusa
    acaso = np.random.default_rng(62).standard_normal(luz.shape)
    px = np.asarray(cor, np.float32) * luz[..., None]
    px += (ndimage.gaussian_filter(acaso, 1.1) * grao)[..., None]
    if brilho:
        px += (difusa ** 24 * brilho * 255)[..., None]
    return com_alfa(np.concatenate([px, px[..., :1]], axis=2), m)


def preencher(px, buraco, voltas=900):
    """Continua a pele por cima de um buraco, sem costura."""
    ys, xs = np.nonzero(buraco)
    y0, y1, x0, x1 = ys.min() - 6, ys.max() + 7, xs.min() - 6, xs.max() + 7
    zona, b = px[y0:y1, x0:x1, :3].copy(), buraco[y0:y1, x0:x1]
    zona[b] = zona[~b].mean(axis=0)
    for _ in range(voltas):
        media = ndimage.uniform_filter(zona, (3, 3, 0))
        zona[b] = media[b]
    out = px.copy()
    out[y0:y1, x0:x1, :3] = zona
    return out


NEUTRO = (178, 176, 172)
TECIDO = (0, 191, 166)
METAL = (150, 158, 162)

# Centro de cada olho e de cada sobrancelha, na tela.
OLHOS = ((758, 388), (904, 388))


def pele_de(px):
    h, s, v = hsv(px)
    return ((h < 42) | (h > 345)) & (s > 62) & (px[..., 3] > 128)


def rosto(base):
    """A base sem sobrancelhas, as três sobrancelhas e os três olhos."""
    h, s, v = hsv(base)
    pecas = {}
    zona_s = np.zeros(v.shape, bool)
    zona_s[300:356, 698:802] = zona_s[300:356, 862:966] = True
    escuro = ilhas(zona_s & (v < 150) & ~((v > 128) & (s > 150)), 300)
    buraco = ndimage.binary_dilation(escuro, iterations=9)
    buraco[356:, :] = False
    limpa = preencher(base, buraco)
    claro, antes = limpa[..., :3].mean(axis=2), base[..., :3].mean(axis=2)
    alfa = np.clip((claro - antes - 6) / 62, 0, 1) * ndimage.binary_dilation(escuro, iterations=4)
    pelo = base.copy()
    # Na orla a cor é a do pelo, e não a mistura com a pele.
    dentro = ndimage.binary_erosion(escuro, iterations=2)
    perto = ndimage.distance_transform_edt(~dentro, return_distances=False, return_indices=True)
    pelo[..., :3] = base[perto[0], perto[1], :3]
    s1 = com_alfa(pelo, alfa)
    pecas["sobrancelhas-1"] = s1
    # Reta: cada coluna desce ou sobe para a altura média.
    s2 = s1.copy()
    for x0, x1 in ((690, 815), (850, 975)):
        colunas = [x for x in range(x0, x1) if s1[295:365, x, 3].sum() > 255]
        meio = {x: (np.arange(295, 365) * s1[295:365, x, 3]).sum() / s1[295:365, x, 3].sum() for x in colunas}
        linha = np.polyfit(colunas, [meio[x] for x in colunas], 3)
        alvo = 322
        for x in colunas:
            s2[280:380, x] = ndimage.shift(s1[280:380, x], ((alvo - np.polyval(linha, x)) * .85, 0), order=1)
    pecas["sobrancelhas-2"] = s2
    grossa = np.zeros_like(s1)
    for (x0, x1), cx in (((680, 832), 752), ((832, 985), 912)):
        lado = np.zeros_like(s1)
        lado[:, x0:x1] = s1[:, x0:x1]
        grossa = por_cima(grossa, mover(lado, ((1.05, 0, 0), (0, 1.5, 0)), (cx, 322)))
    pecas["sobrancelhas-3"] = grossa
    for nome, sx, sy in (("olhos-1", 1, 1), ("olhos-2", .97, 1.24), ("olhos-3", 1.2, 1.24)):
        junto = np.zeros_like(limpa)
        for cx, cy in OLHOS:
            olho = cortar(limpa, elipse(cx, cy, 46, 38, 5))
            junto = por_cima(junto, mover(olho, ((sx, 0, 0), (0, sy, 0)), (cx, cy)))
        pecas[nome] = junto
    return limpa, pecas


def iris_de(px, sx, sy):
    """O anel da íris: castanho escuro à volta da pupila."""
    h, s, v = hsv(px)
    m = np.zeros(v.shape, np.float32)
    for cx, cy in OLHOS:
        cx += 4 if cx < 832 else -4
        m = np.maximum(m, elipse(cx, cy, 22 * sx, 24 * sy, .8) * (1 - elipse(cx, cy, 13.5 * sx, 14.5 * sy, .8)))
    return m * ((s > 70) & (v > 28)) * (px[..., 3] / 255)


def branco_do_olho(px):
    h, s, v = hsv(px)
    zona = np.zeros(v.shape, bool)
    for cx, cy in OLHOS:
        zona |= elipse(cx, cy, 50, 34, .1) > .5
    olho = zona & ((s < 95) | (v < 105))
    return ndimage.binary_dilation(ndimage.binary_closing(olho, iterations=4), iterations=2)


def fazer(pasta):
    """Todas as peças: nome -> (imagem, {parte: máscara})."""
    p, m = {}, {}

    def juntar(nome, px, **partes):
        p[nome], m[nome] = px, partes

    base = ler(pasta, "base")
    base = cortar(base, 1 - ler(pasta, "calcas-recorte")[..., 3] / 255)
    h, s, v = hsv(base)
    roupa = (s < 62) & (base[..., 3] > 128)
    roupa[:600] = False
    # Das mangas cinzentas fica só o miolo da t-shirt: o resto via-se por trás
    # das peças de manga comprida.
    x = np.arange(TELA[0])
    fora = (roupa | ((s < 62) & (base[..., 3] > 0))) & ((x < 650) | (x > 1014)) & (np.arange(TELA[1])[:, None] > 600)
    fora &= np.arange(TELA[1])[:, None] < 1392
    base = cortar(base, 1 - suave(ndimage.binary_dilation(ndimage.binary_opening(fora, iterations=2), iterations=2), .8))
    limpa, faciais = rosto(base)
    juntar("base", limpa, skin=suave(pele_de(limpa) & ~branco_do_olho(limpa) & ~roupa, .8))
    for n, (sx, sy) in enumerate(((1, 1), (.97, 1.24), (1.2, 1.24)), 1):
        px = faciais[f"olhos-{n}"]
        juntar(f"olhos-{n}", px, eyes=iris_de(px, sx, sy),
               skin=suave(pele_de(px) & ~branco_do_olho(px), .8))
    for n in (1, 2, 3):
        juntar(f"sobrancelhas-{n}", faciais[f"sobrancelhas-{n}"], hair=None)

    # Os calções lisos da base têm a orla limpa. Os de coral vêm recortados.
    calcoes = roupa.copy()
    calcoes[:1375] = False
    inteira = ler(pasta, "base")
    h, s, v = hsv(inteira)
    calcoes = (s < 62) & (inteira[..., 3] > 128)
    calcoes[:1350] = False
    juntar("calcoes", cortar(inteira, suave(ndimage.binary_opening(ilhas(calcoes, 9000), iterations=2))), bottom=None)

    def sem_pele(nome, limite_v=0, sat=0):
        """Tira os restos de pele de uma peça que não é cor de pele."""
        px = ler(pasta, nome)
        h, s, v = hsv(px)
        resto = ((h < 38) | (h > 345)) & (s > sat) & (v > limite_v)
        fica = ndimage.binary_opening((px[..., 3] > 90) & ~resto, iterations=3)
        fica = ndimage.binary_fill_holes(ilhas(fica, 6000))
        return cortar(px, suave(ndimage.binary_erosion(fica), 1.1))

    juntar("camisola", sem_pele("camisola-azul", sat=60), top=None)
    juntar("tshirt", sem_pele("tshirt", sat=60), top=None)
    camisa = sem_pele("camisa", sat=92)
    h, s, v = hsv(camisa)
    # Por baixo da bainha vinha um bocado escuro dos calções: em cada coluna,
    # corta-se a partir do primeiro ponto escuro.
    y = np.arange(TELA[1])[:, None]
    escuro = (v < 175) & (y > 1395) & (camisa[..., 3] > 0)
    abaixo = np.maximum.accumulate(ndimage.binary_opening(escuro, iterations=1), axis=0)
    fica = ndimage.binary_opening((camisa[..., 3] > 90) & ~ndimage.binary_dilation(abaixo, iterations=2), iterations=3)
    camisa = cortar(camisa, suave(ilhas(fica, 6000)))
    juntar("camisa", camisa, top=None)
    juntar("calcas", sem_pele("calcas", sat=80, limite_v=70), bottom=None)
    juntar("saia", sem_pele("saia", sat=80), bottom=None)
    juntar("cachecol", sem_pele("cachecol", sat=70), accessory=None)

    def cabelo(nome):
        px = ler(pasta, nome)
        h, s, v = hsv(px)
        pele = (v > 142) & (s > 95)
        fica = ndimage.binary_opening((px[..., 3] > 100) & ~pele, iterations=2)
        fica = ndimage.binary_closing(ilhas(fica, 900), iterations=3) & (px[..., 3] > 100)
        return cortar(px, suave(fica, 1.0))

    curto, liso, comprido = cabelo("cabelo-curto"), cabelo("cabelo-curto-liso"), cabelo("cabelo-comprido")
    tranca = cabelo("trancas")
    juntar("cabelo-1", curto, hair=None)
    juntar("cabelo-3", liso, hair=None)
    juntar("cabelo-4", cabelo("cabelo-encaracolado"), hair=None)
    juntar("cabelo-5", comprido, hair=None)
    juntar("cabelo-6", tranca, hair=None)

    # Rastas: a touca do cabelo com trança e várias tranças finas de cada lado.
    lado_e, lado_d = tranca.copy(), tranca.copy()
    topo = tranca.copy()
    lado_e[:, 832:, 3] = lado_d[:, :832, 3] = 0
    lado_e[:480, :, 3] = lado_d[:480, :, 3] = topo[480:, :, 3] = 0
    rastas = np.zeros_like(tranca)
    for dx, sy, k in ((-50, 1.0, .02), (-28, 1.14, .0), (-6, 1.22, -.02)):
        for lado, sinal, cx in ((lado_e, 1, 680), (lado_d, -1, 985)):
            rastas = por_cima(rastas, mover(lado, ((.62, sinal * -k, sinal * dx), (0, sy, 80 * sy - 330)), (cx, 560)))
    rastas = por_cima(rastas, topo)
    juntar("cabelo-2", rastas, hair=None)

    # Franja: madeixas do cabelo comprido, cortadas a direito sobre a testa.
    zona = comprido[540:780, 560:720]
    cheias = np.flatnonzero((zona[..., 3] > 250).all(axis=0))
    fio = zona[:, cheias[4]:cheias[-4], :3]
    fio = np.concatenate([fio, fio[::-1]], axis=0)[:340]
    faixa = np.concatenate([fio, fio[:, ::-1]] * 12, axis=1)[:, :420]
    franja = np.zeros_like(comprido)
    franja[120:460, 622:1042, :3] = faixa
    luz = 1.2 - .5 * ((x - 850) / 190) ** 2
    franja[..., :3] *= luz.clip(.62, 1.2)[None, :, None]
    recorte = pontos_fechados([(692, 322), (668, 250), (706, 176), (832, 134), (958, 176), (996, 250), (972, 322),
                               (930, 300), (880, 306), (832, 299), (784, 306), (734, 300)], sigma=1.5)
    corte = np.arange(TELA[1])[:, None] < 604 - ((x - 832) / 270) ** 2 * 26
    curta = cortar(comprido, suave(corte * np.ones(v.shape), 1.5))
    curta = por_cima(curta, cortar(com_alfa(franja, np.ones(v.shape)), recorte))
    juntar("cabelo-7", curta, hair=None)

    # Pouco cabelo: só os lados do cabelo curto, a desaparecer para cima.
    y = np.arange(TELA[1], dtype=np.float32)
    lados = np.clip((y - 300) / 50, 0, 1)[:, None] * suave(ndimage.binary_dilation(base[..., 3] > 128, iterations=2), 1.2)
    juntar("cabelo-8", cortar(liso, lados), hair=None)

    b = ler(pasta, "barba-curta")
    h, s, v = hsv(b)
    pelos = (b[..., 3] > 100) & (v < 118)
    labio = elipse(832, 508, 92, 30, .1) > .5
    pelos &= ~(labio & (np.arange(TELA[1])[:, None] > 497) & (v > 60) & (s > 165))
    barba = cortar(b, suave(ilhas(ndimage.binary_opening(pelos, iterations=1), 500), 1.3))
    barba[600:, :, 3] *= (np.arange(TELA[1])[600:] < 630)[:, None]
    juntar("barba-1", barba, beard=None)
    bigode = cortar(barba, poligono((735, 440), (930, 440), (930, 500), (900, 492), (832, 496), (762, 492), (735, 500), sigma=2))
    bigode = mover(bigode, ((1.08, 0, 0), (0, 1.55, 2)), (832, 482))
    juntar("barba-2", bigode, beard=None)
    baixo = cortar(barba, forma(lambda d: d.rectangle((0, 505, 1664, 700), fill=255), 6))
    cheia = por_cima(mover(baixo, ((1.05, 0, 0), (0, 1.42, 0)), (832, 505)), barba)
    juntar("barba-3", cheia, beard=None)

    # Óculos: só a armação, sem os olhos nem a pele que vinham lá dentro.
    o = ler(pasta, "oculos")
    h, s, v = hsv(o)
    lilas = (h > 215) & (h < 290) & (s > 40) & (o[..., 3] > 90)
    lilas = ilhas(ndimage.binary_closing(lilas, iterations=3), 1500)
    juntar("oculos-1", com_alfa(o, suave(lilas, 1.0)), glasses=None)
    o = ler(pasta, "oculos-retangulares")
    h, s, v = hsv(o)
    negro = (v < 128) & (s < 150) & (o[..., 3] > 90)
    for cx, cy in OLHOS:
        negro &= ~(elipse(cx, cy, 44, 27, .1) > .5)
    negro = ilhas(negro, 700)
    juntar("oculos-2", com_alfa(o, suave(ndimage.binary_closing(negro, iterations=2), 1.0)), glasses=None)

    # Sapatilhas: a gáspea muda de cor; a sola e as riscas ficam claras.
    t = ler(pasta, "sapatilhas")
    h, s, v = hsv(t)
    risca = (h > 145) & (h < 200) & (s > 70) & (t[..., 3] > 90)
    t[risca, :3] = (t[risca, :3].mean(axis=1, keepdims=True) / 150 * np.array([247, 245, 239])).clip(0, 250)
    juntar("calcado-1", t, shoes=suave(ndimage.binary_opening(
        (t[..., 3] > 128) & ~ndimage.binary_dilation(risca, iterations=2) & (np.arange(TELA[1])[:, None] < 2318), iterations=2), 1.5))
    t = ler(pasta, "botas")
    juntar("calcado-2", t, shoes=suave((t[..., 3] > 128) & (np.arange(TELA[1])[:, None] < 2312), 1.5))

    # Colete e casaco: o tronco das peças de cima, aberto à frente.
    camisa, camisola = p["camisa"], p["camisola"]
    tronco = pontos_fechados([(700, 640), (622, 676), (600, 800), (606, 900), (612, 1100), (598, 1420), (832, 1440),
                              (1066, 1420), (1052, 1100), (1058, 900), (1064, 800), (1042, 676), (964, 640), (832, 1000)], 2)
    aberto = pontos_fechados([(716, 560), (948, 560), (900, 800), (884, 1100), (900, 1520), (764, 1520), (780, 1100), (764, 800)], 1.5)
    juntar("casaco-2", cortar(cortar(camisola, tronco), 1 - aberto), outerwear=None)
    longa = mover(camisa, ((1.035, 0, 0), (0, 1.05, 0)), (832, 640))
    juntar("casaco-1", cortar(longa, 1 - aberto), outerwear=None)

    # Jardineiras: o peitilho e as alças, por cima de uma t-shirt e das calças.
    alcas = np.maximum(traco([(706, 630), (716, 760), (738, 930)], 44), traco([(958, 630), (948, 760), (926, 930)], 44))
    peito = poligono((716, 905), (948, 905), (966, 1150), (1060, 1250), (1072, 1425), (592, 1425), (604, 1250), (698, 1150), sigma=2.5)
    tecido = np.maximum(alcas, peito)
    bolso = np.clip(traco([(764, 980), (764, 1090), (900, 1090), (900, 980), (764, 980)], 5, 2) * 1.0, 0, 1)
    p_ = volume(tecido, (92, 120, 128), 26, vincos=bolso, grao=3.5)
    for cx in (738, 926):
        p_ = por_cima(p_, volume(elipse(cx, 936, 15, 15), (247, 222, 170), 15, brilho=.3))
    juntar("peitilho", p_, outfit=tecido * (1 - elipse(738, 936, 17, 17)) * (1 - elipse(926, 936, 17, 17)))

    # Sandálias: tiras por cima dos pés da base.
    tiras = np.zeros_like(base)
    for sinal in (1, -1):
        def X(x):
            return x if sinal == 1 else 1664 - x
        sola = traco([(X(556), 2318), (X(610), 2350), (X(690), 2352), (X(732), 2290)], 16)
        frente = traco([(X(560), 2286), (X(612), 2272), (X(668), 2300), (X(700), 2338)], 34)
        meio = traco([(X(598), 2250), (X(652), 2236), (X(706), 2262), (X(738), 2290)], 26)
        tornozelo = traco([(X(646), 2186), (X(690), 2206), (X(742), 2196)], 24)
        for f in (sola, frente, meio, tornozelo):
            tiras = por_cima(tiras, volume(f, (168, 110, 66), 15))
    juntar("calcado-3", tiras, shoes=None)

    # Peças de cabeça.
    fora = pontos_fechados([(832, 118), (985, 176), (1034, 330), (1010, 500), (1040, 610), (1130, 740), (1060, 870), (832, 930),
                            (604, 870), (534, 740), (624, 610), (654, 500), (630, 330), (679, 176)], 2)
    cara = pontos_fechados([(832, 232), (925, 262), (966, 350), (960, 470), (920, 560), (832, 612),
                            (744, 560), (704, 470), (698, 350), (739, 262)], 2)
    dobras = sum(traco(t, 7, 6) for t in (
        [(700, 560), (760, 670), (900, 720), (1050, 700)], [(660, 620), (740, 760), (900, 810), (1080, 770)],
        [(980, 540), (930, 650), (800, 700), (640, 760)], [(690, 220), (832, 172), (975, 220)]))
    juntar("cabeca-1", volume(fora * (1 - cara), TECIDO, 60, vincos=np.clip(dobras, 0, 1) * 1.1), headwear=None)
    touca = pontos_fechados([(664, 318), (636, 240), (668, 150), (760, 84), (832, 72), (904, 84), (996, 150), (1028, 240), (1000, 318),
                             (915, 268), (832, 252), (749, 268)], 2)
    dobras = sum(traco(t, 7, 6) for t in (
        [(640, 250), (740, 190), (880, 180), (1000, 300)], [(1024, 250), (924, 190), (784, 180), (664, 300)],
        [(660, 180), (780, 120), (930, 130)], [(1004, 180), (884, 120), (760, 118)],
        [(690, 300), (800, 236), (930, 226), (1015, 262)]))
    juntar("cabeca-2", volume(touca, TECIDO, 70, vincos=np.clip(dobras, 0, 1) * 1.3), headwear=None)
    aba = elipse(832, 252, 262, 58, 2)
    copa = pontos_fechados([(672, 250), (676, 150), (716, 78), (832, 58), (948, 78), (988, 150), (992, 250), (832, 292)], 2)
    fita = copa * poligono((600, 196), (832, 232), (1064, 196), (1064, 244), (832, 284), (600, 244), sigma=2)
    chapeu = por_cima(volume(aba, TECIDO, 42), volume(copa, TECIDO, 80))
    chapeu = por_cima(chapeu, volume(fita, (38, 61, 66), 30))
    juntar("cabeca-3", chapeu, headwear=np.maximum(aba, copa) * (1 - fita))

    # Pequenos acessórios e apoios.
    brincos = np.zeros_like(base)
    for x_ in (678, 988):
        brincos = por_cima(brincos, volume(elipse(x_, 484, 11, 11), (255, 200, 110), 13, brilho=.45))
        brincos = por_cima(brincos, volume(elipse(x_, 507, 8, 14), (255, 200, 110), 10, brilho=.45))
    juntar("brincos", brincos, accessory=None)
    alca = np.maximum(traco([(650, 650), (628, 800), (622, 960), (606, 1080)], 46), traco([(1014, 650), (1036, 800), (1042, 960), (1058, 1080)], 46))
    alca_ = volume(alca, (232, 150, 80), 20, grao=3)
    for x_ in (624, 1040):
        alca_ = por_cima(alca_, volume(forma(lambda d: d.rounded_rectangle((x_ - 32, 930, x_ + 32, 964), 8, fill=255)), METAL, 10, brilho=.3))
    juntar("mochila-alcas", alca_, accessory=alca * (1 - forma(lambda d: [d.rounded_rectangle((x_ - 34, 928, x_ + 34, 966), 8, fill=255) for x_ in (624, 1040)])))
    saco = forma(lambda d: d.rounded_rectangle((520, 640, 1144, 1330), 130, fill=255), 2)
    juntar("mochila-saco", volume(saco, (232, 150, 80), 70, grao=3), accessory=None)
    punho = traco([(1118, 1486), (1160, 1474), (1204, 1474), (1240, 1488)], 34)
    vara = traco([(1192, 1486), (1192, 1900), (1192, 2330)], 24)
    beng = por_cima(volume(vara, (150, 96, 58), 11, brilho=.12), volume(punho, (38, 61, 66), 14, brilho=.15))
    juntar("bengala", por_cima(beng, volume(forma(lambda d: d.rounded_rectangle((1175, 2316, 1209, 2356), 8, fill=255)), (60, 72, 76), 14)))
    for nome, cx, sinal in (("aparelho-1", 990, 1), ("aparelho-2", 674, -1)):
        caixa = traco([(cx + sinal * 2, 366), (cx + sinal * 22, 384), (cx + sinal * 30, 424)], 19)
        fio_ = traco([(cx + sinal * 2, 368), (cx - sinal * 10, 392), (cx - sinal * 4, 424)], 6)
        px = por_cima(volume(fio_, (214, 224, 226), 4), volume(caixa, (185, 165, 232), 10, brilho=.35))
        juntar(nome, por_cima(px, volume(elipse(cx - sinal * 3, 426, 9, 9), (214, 224, 226), 9, brilho=.3)))
    return {n: (p[n], m[n]) for n in p}


def guardar(pecas, saida):
    saida.mkdir(parents=True, exist_ok=True)
    base, pele = pecas["base"][0], pecas["base"][1]["skin"] > .9
    tom = [round(float(c)) for c in np.median(base[pele][:, :3], axis=0)]
    indice = {}
    for nome, (px, partes) in pecas.items():
        im = Image.fromarray(px.clip(0, 255).astype("uint8"))
        im = im.convert("RGBa").resize((round(TELA[0] * ESCALA), round(TELA[1] * ESCALA)), Image.Resampling.LANCZOS)
        caixa = im.getchannel("a").point(lambda a: 255 * (a > 9)).getbbox()
        im = im.crop(caixa).convert("RGBA")
        gravar(im, saida / f"{nome}.png")
        for parte, mask in partes.items():
            if mask is None:
                continue
            g = Image.fromarray((mask.clip(0, 1) * 255).astype("uint8")).resize(
                (round(TELA[0] * ESCALA), round(TELA[1] * ESCALA)), Image.Resampling.LANCZOS)
            gravar(g.crop(caixa), saida / f"{nome}.mask.{parte}.png")
        indice[nome] = dict(x=caixa[0], y=caixa[1], w=caixa[2] - caixa[0], h=caixa[3] - caixa[1],
                            partes={k: "tudo" if v is None else "mascara" for k, v in partes.items()})
    (saida / "pecas.json").write_text(json.dumps(dict(pele="%02X%02X%02X" % tuple(tom), pecas=indice), indent=1) + "\n", encoding="utf-8")
    return indice


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--entrada", required=True, type=Path)
    a.add_argument("--saida", required=True, type=Path)
    o = a.parse_args()
    indice = guardar(fazer(o.entrada), o.saida)
    total = sum(f.stat().st_size for f in o.saida.iterdir())
    print(f"{len(indice)} peças, {total / 1024:.0f} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
