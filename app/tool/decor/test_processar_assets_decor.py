"""Testes locais sem imagens externas."""
import io
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import processar_assets_decor as p


def exemplo(planta=False):
    im = Image.new("RGB", (240, 160), "#ff00ff")
    d = ImageDraw.Draw(im)
    if planta:
        d.ellipse((66, 12, 174, 85), "#469944", "#263D42", 6)
        d.rectangle((69, 82, 171, 146), "#FFB86B", "#263D42", 6)
        d.rectangle((80, 88, 160, 95), "#523621")
        d.ellipse((90, 20, 109, 39), "#ffb86b")
    else:
        d.rectangle((20, 30, 219, 129), "#263D42")
        d.rectangle((28, 38, 114, 121), "#3c9998")
        d.rectangle((125, 38, 211, 121), "#ffb86b")
    return im


class Testes(unittest.TestCase):
    def test_partes(self):
        im = p.recortar(exemplo(), (1,1))
        m = p.mascaras(im, "armchair")
        self.assertEqual(im.size, (1024,1024))
        self.assertEqual(im.getchannel("A").getbbox(), (41,276,983,747))
        for parte, x in [("fabric", 300), ("cushions", 700)]:
            self.assertEqual(m[parte].mode, "L")
            self.assertEqual(m[parte].size, im.size)
            self.assertEqual(m[parte].getpixel((x,512)), 255)
            self.assertEqual(m[parte].getpixel((512,512)), 0)
            self.assertFalse(np.any(np.asarray(m[parte])[np.asarray(im)[:,:,3] == 0]))
        self.assertFalse(np.any(np.asarray(m["fabric"]) & np.asarray(m["cushions"])))

    def test_planta(self):
        m = p.mascaras(exemplo(True).convert("RGBA"), "plant_fern")
        self.assertEqual(list(m), ["pot"])
        self.assertEqual(m["pot"].getpixel((120,120)), 255)
        for y in (30, 60, 90, 145):
            self.assertEqual(m["pot"].getpixel((100,y)), 0)

    def test_jpeg(self):
        buf = io.BytesIO()
        exemplo().save(buf, "JPEG", quality=78)
        with Image.open(buf) as im:
            a = np.asarray(p.recortar(im, (3,1))).astype(int)
        self.assertEqual(a.shape, (341,1023,4))
        self.assertFalse(a[:10,:,3].any())
        r,g,b,alfa = a.transpose(2,0,1)
        self.assertFalse(np.any((alfa > 80) & (np.minimum(r,b)-g > 35)))
        self.assertTrue(np.allclose(a[170,511,:3], (38,61,66), atol=12))

    def test_vazio(self):
        with self.assertRaises(ValueError):
            p.recortar(Image.new("RGB", (40,40), "#ff00ff"), (1,1))

    def test_limites(self):
        for n, esperado in [(0,"vazia"), (1,None), (95,None), (96,"grande demais")]:
            self.assertEqual(p.cobertura(np.ones(n), 100)["aviso"], esperado)

    def test_lote(self):
        self.assertEqual(len(p.CATALOGO), 36)
        with tempfile.TemporaryDirectory() as pasta:
            raiz = Path(pasta)
            doc = raiz / "IMAGENS_GEMINI.md"
            doc.write_text("| 09 | `tv_stand` | 3 × 1 | wood |", encoding="utf-8")
            exemplo().save(raiz / "09-tv_stand.jpeg")
            exemplo().save(raiz / "01-chair.png")
            for estado in ("green", "wilted"):
                exemplo(True).save(raiz / f"37-plant_fern.{estado}.png")
            out = raiz / "out"
            rel = p.executar(raiz, out, {"tv_stand","plant_fern"}, doc)
            self.assertFalse(rel["erros"])
            self.assertEqual(len(rel["imagens"]), 3)
            self.assertEqual(rel["imagens"]["tv_stand"]["celulas"], (3,1))
            for nome in ("relatorio.json", "previa-mascaras.jpg", "tv_stand.mask.wood.png",
                         "plant_fern.green.mask.pot.png", "plant_fern.wilted.mask.pot.png"):
                self.assertTrue((out/nome).is_file())


if __name__ == "__main__":
    unittest.main()
