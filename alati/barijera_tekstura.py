"""Slike ledene barijere na granici bioma: izvoz/barijera/led.png i dah.png (512x1024, spajaju se gore-dole).

Pokretanje:  python3 alati/barijera_tekstura.py
Beam vodi sliku tako da joj VISINA ide duž zida, a širina uvis, zato se na kraju okreće za 90 stepeni.
led = tanke pukotine i inje, guste pri tlu, nazubljen vrh; dah = mek veo magle koji se polako kreće.
"""
import os
import numpy as np
from PIL import Image

W, H = 1024, 512
IZLAZ = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "izvoz", "barijera")
rng = np.random.default_rng(24)
Y, X = np.mgrid[0:H, 0:W].astype(np.float32)


def sum_(nx, ny, oktava=5):
    """Šum periodičan po X (i po Y)."""
    v, a, uk = np.zeros((H, W), np.float32), 1.0, 0.0
    for _ in range(oktava):
        g = rng.random((ny, nx), dtype=np.float32)
        fx, fy = X / W * nx, Y / H * ny
        x0, y0 = fx.astype(int), fy.astype(int)
        tx, ty = fx - x0, fy - y0
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        x1, y1 = (x0 + 1) % nx, (y0 + 1) % ny
        x0, y0 = x0 % nx, y0 % ny
        v += a * ((g[y0, x0] * (1 - tx) + g[y0, x1] * tx) * (1 - ty) + (g[y1, x0] * (1 - tx) + g[y1, x1] * tx) * ty)
        uk += a
        a *= 0.5
        nx, ny = nx * 2, ny * 2
    return v / uk


def pukotine(n, sirina, krivo):
    """Ivice Voronoi ćelija (F2 - F1), savijene šumom."""
    px, py = rng.random(n) * W, rng.random(n) * (H + 160) - 80
    sx, sy = X + (sum_(8, 4) - 0.5) * krivo, Y + (sum_(8, 4) - 0.5) * krivo
    f1 = np.full((H, W), 1e9, np.float32)
    f2 = f1.copy()
    for a, b in zip(px, py):
        dx = np.abs(sx - a) % W
        dx = np.minimum(dx, W - dx)
        d = np.hypot(dx, (sy - b) * 0.6)  # ćelije izdužene uvis, kao ledene ploče
        f2 = np.minimum(f2, np.maximum(f1, d))
        f1 = np.minimum(f1, d)
    return np.exp(-(((f2 - f1) / sirina) ** 2))


visina = 1 - Y / (H - 1)  # 0 = tlo, 1 = vrh
kolone = sum_(24, 1, 4)[:1]  # nazubljen vrh: svaka kolona druge visine
vrh = 0.45 + 0.55 * np.clip((kolone - 0.25) / 0.5, 0, 1)
maska = np.clip((vrh - visina) / 0.33, 0, 1)
maska = maska * maska * (3 - 2 * maska)

velike = pukotine(46, 5.0, 70) * (0.45 + 0.55 * sum_(10, 5))
sitne = pukotine(330, 2.6, 34) * np.clip((sum_(9, 5) - 0.4) * 4, 0, 1)
inje = np.clip(sum_(40, 20, 4) * 1.7 - 0.62, 0, 1) * np.clip(1.15 - visina * 1.5, 0, 1)
a = np.clip(0.10 + 0.95 * velike + 0.55 * sitne + 0.75 * inje, 0, 1) * maska
svetlina = np.clip(0.62 + 0.38 * np.maximum(velike, sitne) + 0.2 * inje, 0, 1)
rgb = np.stack([svetlina * 0.86, svetlina * 0.95, np.minimum(1, svetlina * 1.06)], -1)

d = np.clip((sum_(6, 3, 5) - 0.34) * 2.3, 0, 1)
dah = d * np.clip((0.95 - visina) / 0.8, 0, 1) ** 1.3 * 0.8

# donja ivica je pod zemljom; prazna je da se ne prelije na gornju ivicu Beam-a kao tanka crta
ukopano = np.clip((H - 12 - Y) / 14, 0, 1)
a, dah = a * ukopano, dah * ukopano

os.makedirs(IZLAZ, exist_ok=True)


def snimi(ime, boja, alfa):
    slika = np.concatenate([boja, alfa[..., None]], -1)
    Image.fromarray((slika * 255 + 0.5).astype(np.uint8), "RGBA").transpose(Image.Transpose.ROTATE_90).save(os.path.join(IZLAZ, ime))


snimi("led.png", rgb, a)
snimi("dah.png", np.ones((H, W, 3), np.float32) * [0.85, 0.94, 1.0], dah)
