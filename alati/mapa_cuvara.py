"""Mape bioma za čuvarev juriš (KonfigCuvara.MAPA): izvoz/interfejs/UI_Mapa_<Biom>.png, 1024x594.

Pergament sa mastilom; gore = dalje od baze, isto preslikavanje kao CuvarLogika.naMapu. Bez teksta (crta ga igra).
Drveće: slika rasporeda /mnt/project-files/faza5_raspored_v2/2_cela_mapa_odozgo.jpg (2 studa po pikselu, centar 800,800).
Staze i zone: /mnt/project-files/tlo_biomi/B_mapa_bioma/maska_769.npz.  Pokretanje: python3 alati/mapa_cuvara.py [izlaz]
"""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

PF = "/mnt/project-files/"
KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IZLAZ = sys.argv[1] if len(sys.argv) > 1 else os.path.join(KOREN, "izvoz", "interfejs")
POLA, OD, DO = 1180, 190, 1560  # KonfigCuvara.MAPA
R1, R2, UGAO = 380, 1490, 46  # KonfigRunde.GRANICA_*
SIR, VIS, SS = 1024, 594, 2
W, H = SIR * SS, VIS * SS
PX = W / (2 * POLA)
OSE = {"Sever": (0, -1), "Istok": (1, 0), "Jug": (0, 1), "Zapad": (-1, 0)}
MASTILO = (58, 38, 26)

raspored = np.asarray(Image.open(PF + "faza5_raspored_v2/2_cela_mapa_odozgo.jpg").convert("RGB")).astype(int)
maska = np.load(PF + "tlo_biomi/B_mapa_bioma/maska_769.npz")


def tacke(uslov, najmanje):
    lab, n = ndimage.label(uslov)
    vel = ndimage.sum(uslov, lab, range(1, n + 1))
    c = ndimage.center_of_mass(uslov, lab, range(1, n + 1))
    # velike mrlje (krošnje koje se dodiruju) dele se na više tačaka
    t = [((x - 800) * 2, (y - 800) * 2) for (y, x), v in zip(c, vel) if najmanje <= v < 260]
    yy, xx = np.nonzero(np.isin(lab, 1 + np.nonzero(vel >= 260)[0]))
    t += [((x - 800) * 2, (y - 800) * 2) for x, y in zip(xx, yy) if x % 9 == 0 and y % 9 == 0]
    return [(x, z) for x, z in t if R1 < math.hypot(x, z) < 1480]


R, G, B = raspored[..., 0], raspored[..., 1], raspored[..., 2]
jele = tacke((G > R + 18) & (G > B + 8) & (G < 170), 14)
belo = (raspored.min(2) > 246)
breze = tacke(belo, 4)
kamen = tacke((abs(R - G) < 14) & (B > R + 4) & (R > 50) & (R < 105), 40)


def razredi(t, d, rnd):
    t = t[:]
    rnd.shuffle(t)
    izlaz, mreza = [], {}
    for x, z in t:
        k = (int(x // d), int(z // d))
        if all(math.hypot(x - a, z - b) >= d for i in (-1, 0, 1) for j in (-1, 0, 1) for a, b in mreza.get((k[0] + i, k[1] + j), [])):
            mreza.setdefault(k, []).append((x, z))
            izlaz.append((x, z))
    return izlaz


def sum_(oblik, sigma, rng):
    s = ndimage.gaussian_filter(rng.standard_normal((oblik[0] // 4 + 1, oblik[1] // 4 + 1)), sigma / 4)
    s = ndimage.zoom(s / s.std(), 4, order=1)[: oblik[0], : oblik[1]]
    return s


def napravi(biom):
    osa = OSE[biom]
    rnd = random.Random(biom)
    rng = np.random.default_rng(sum(map(ord, biom)))

    def m(x, z):
        return (-x * osa[1] + z * osa[0] + POLA) * PX, (DO - (x * osa[0] + z * osa[1])) * PX

    def polar(r, a):  # r, stepeni od ose
        return POLA * PX + math.sin(math.radians(a)) * r * PX, (DO - math.cos(math.radians(a)) * r) * PX

    # pergament sa iskrzanim ivicama
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    ivica = np.minimum(np.minimum(xx, W - xx), np.minimum(yy, H - yy)) + 5 * sum_((H, W), 24, rng) + 2 * sum_((H, W), 6, rng)
    alfa = np.clip((ivica - 20) / 3, 0, 1)
    ton = 1 + 0.035 * sum_((H, W), 90, rng) + 0.03 * sum_((H, W), 12, rng) - 0.32 * np.exp(-np.clip(ivica - 20, 0, None) / 55)
    papir = np.clip(np.array([214, 194, 160], np.float32) * ton[..., None], 0, 255)
    im = Image.fromarray(papir.astype(np.uint8), "RGB")

    # biom: malo svetliji, van njega mastilo u kosim crtama
    unutra = Image.new("L", (W, H), 0)
    luk = [polar(R2, a) for a in np.linspace(-UGAO, UGAO, 90)] + [polar(R1, a) for a in np.linspace(UGAO, -UGAO, 50)]
    luk = [(x + rnd.uniform(-2.5, 2.5), y + rnd.uniform(-2.5, 2.5)) for x, y in luk]
    ImageDraw.Draw(unutra).polygon(luk, fill=255)
    crte = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(crte)
    for i in range(-H, W, 17):
        d.line([(i, H), (i + H * 0.8, 0)], fill=52, width=2)
    crte = Image.composite(Image.new("L", (W, H), 0), crte, unutra)
    im.paste(MASTILO, mask=crte)
    im.paste((236, 222, 194), mask=unutra.point(lambda v: v * 90 // 255))
    d = ImageDraw.Draw(im, "RGBA")
    d.line(luk + luk[:1], fill=MASTILO + (225,), width=6, joint="curve")
    unutarnja = [polar(R2 - 14, a) for a in np.linspace(-UGAO + 0.6, UGAO - 0.6, 90)]
    d.line(unutarnja, fill=MASTILO + (110,), width=2)

    # staza: isprekidana
    st = [(float(maska["x"][i]), float(maska["z"][j])) for j, i in zip(*np.nonzero(maska["staza"])) if maska["staza"][j, i]]
    po = {}
    for x, z in st:
        nap = x * osa[0] + z * osa[1]
        if R1 < nap < R2 and abs(-x * osa[1] + z * osa[0]) < 90:
            po.setdefault(int(nap // 14), []).append((x, z))
    staza = []
    for k in sorted(po):
        a = np.mean(po[k], axis=0)
        staza.append(tuple(a))
        if k % 2 == 0 and k + 1 in po:
            b = np.mean(po[k + 1], axis=0)
            d.line([m(*a), m(*b)], fill=(120, 62, 34, 230), width=6)

    ZNACI = {
        "Sever": [("ceka", 80, -1240), ("zvezda", 0, -1335)],
        "Istok": [("lift", 716, 127), ("rudnik", 905, 50), ("kamen", 995, -315)],
        "Jug": [("koliba", 255, 668), ("koliba", -335, 802), ("koliba", 395, 978), ("pilana", -110, 1224), ("bara", -336, 1240)],
        "Zapad": [("groblje", -1256, 4)],
    }[biom]

    def slobodno(x, z, r):
        return all(math.hypot(x - a, z - b) > r for _, a, b in ZNACI) and all(math.hypot(x - a, z - b) > 26 for a, b in staza)

    def u_biomu(x, z):
        r = math.hypot(x, z)
        a = math.degrees(math.acos(max(-1, min(1, (x * osa[0] + z * osa[1]) / r))))
        return R1 + 22 < r < R2 - 30 and a < UGAO - 1.6

    def jela(x, y, v):
        n = 3
        pts_l, pts_r = [], []
        for i in range(n):
            y0 = y - v * (1 - i * 0.27)
            s = v * (0.17 + 0.11 * i)
            pts_l += [(x - s * 0.35 if i else x, y0 + (v * 0.08 if i else 0)), (x - s, y0 + v * 0.36)]
            pts_r += [(x + s * 0.35 if i else x, y0 + (v * 0.08 if i else 0)), (x + s, y0 + v * 0.36)]
        obris = pts_l + pts_r[::-1]
        d.line([(x, y - v * 0.12), (x, y + v * 0.08)], fill=MASTILO + (255,), width=3)
        d.polygon(obris, fill=(151, 141, 108, 255))
        d.polygon([(x, y - v)] + [p for p in pts_r] + [(x, y - v * 0.12)], fill=(112, 102, 76, 255))
        d.line(obris + obris[:1], fill=MASTILO + (255,), width=2)

    def breza(x, y, v):
        d.line([(x, y), (x + v * 0.04, y - v)], fill=MASTILO + (255,), width=3)
        for k, s in ((0.45, -1), (0.6, 1), (0.78, -1)):
            d.line([(x + v * 0.02, y - v * k), (x + s * v * 0.26, y - v * (k + 0.24))], fill=MASTILO + (255,), width=2)

    def stena(x, y, v):
        p = [(x - v * 0.6, y), (x - v * 0.4, y - v * 0.55), (x + v * 0.1, y - v * 0.7), (x + v * 0.55, y - v * 0.3), (x + v * 0.65, y)]
        d.polygon(p, fill=(168, 152, 126, 255))
        d.line(p + p[:1], fill=MASTILO + (255,), width=2)
        d.line([(x + v * 0.1, y - v * 0.7), (x + v * 0.2, y - v * 0.1)], fill=MASTILO + (180,), width=2)

    sve = [("j",) + t for t in razredi([t for t in jele if u_biomu(*t) and slobodno(*t, 62)], 38, rnd)]
    sve += [("b",) + t for t in razredi([t for t in breze if u_biomu(*t) and slobodno(*t, 62)], 40, rnd)]
    sve += [("k",) + t for t in razredi([t for t in kamen if u_biomu(*t) and slobodno(*t, 62)], 75, rnd)]
    sve = [(v, *m(x, z)) for v, x, z in sve]
    sve.sort(key=lambda t: t[2])
    for v, x, y in sve:
        s = rnd.uniform(0.85, 1.2)
        {"j": jela, "b": breza, "k": stena}[v](x, y + 10, {"j": 40, "b": 34, "k": 24}[v] * s)

    # znaci mesta: tamniji i veći od drveća
    T, C = MASTILO + (255,), (139, 44, 30, 255)
    for ime, wx, wz in ZNACI:
        x, y = m(wx, wz)
        if ime in ("koliba", "pilana"):
            s = 30 if ime == "koliba" else 42
            d.rectangle([x - s, y - s * 0.7, x + s, y + s * 0.4], fill=(222, 204, 172, 255), outline=T, width=4)
            d.polygon([(x - s * 1.3, y - s * 0.65), (x, y - s * 1.6), (x + s * 1.3, y - s * 0.65)], fill=C, outline=T, width=4)
            d.rectangle([x - s * 0.25, y - s * 0.2, x + s * 0.25, y + s * 0.4], fill=T)
        elif ime == "ceka":
            for dx in (-16, 16):
                d.line([(x + dx * 1.4, y + 26), (x + dx, y - 20)], fill=T, width=5)
            d.line([(x - 21, y + 12), (x + 18, y - 12)], fill=T, width=3)
            d.rectangle([x - 24, y - 46, x + 24, y - 18], fill=(222, 204, 172, 255), outline=T, width=4)
            d.polygon([(x - 32, y - 44), (x, y - 70), (x + 32, y - 44)], fill=C, outline=T, width=4)
        elif ime == "zvezda":
            p = [(x + math.sin(i * math.pi / 5) * (30 if i % 2 == 0 else 12), y - math.cos(i * math.pi / 5) * (30 if i % 2 == 0 else 12)) for i in range(10)]
            d.polygon(p, fill=C, outline=T, width=4)
        elif ime == "lift":
            for s in (-1, 1):
                d.line([(x + s * 26, y + 26), (x + s * 9, y - 58)], fill=T, width=6)
            for k in (0, 0.33, 0.66):
                d.line([(x - 26 + 17 * k, y + 26 - 84 * k), (x + 26 - 17 * (k + 0.3), y + 26 - 84 * (k + 0.3))], fill=T, width=3)
            d.ellipse([x - 17, y - 80, x + 17, y - 46], fill=(222, 204, 172, 255), outline=C, width=6)
        elif ime == "rudnik":
            d.pieslice([x - 40, y - 48, x + 40, y + 60], 180, 360, fill=(150, 130, 104, 255), outline=T, width=4)
            d.pieslice([x - 23, y - 26, x + 23, y + 38], 180, 360, fill=T)
            d.line([(x - 26, y + 6), (x - 26, y - 22), (x + 26, y - 22), (x + 26, y + 6)], fill=C, width=6)
        elif ime == "kamen":
            stena(x, y + 12, 50)
        elif ime == "bara":
            d.ellipse([x - 52, y - 28, x + 52, y + 28], fill=(188, 196, 192, 255), outline=T, width=4)
            d.line([(x - 30, y - 6), (x - 4, y + 4), (x + 8, y - 10), (x + 34, y + 2)], fill=T, width=2)
        elif ime == "groblje":
            for dx, dy, s in ((-34, 4, 1), (30, 0, 1), (0, 22, 1.15), (-2, -26, 0.9)):
                a, b = x + dx, y + dy
                d.rectangle([a - 13 * s, b - 16 * s, a + 13 * s, b + 14 * s], fill=(186, 174, 152, 255))
                d.pieslice([a - 13 * s, b - 29 * s, a + 13 * s, b - 3 * s], 180, 360, fill=(186, 174, 152, 255))
                d.line([(a - 13 * s, b + 14 * s), (a - 13 * s, b - 16 * s)], fill=T, width=4)
                d.line([(a + 13 * s, b + 14 * s), (a + 13 * s, b - 16 * s)], fill=T, width=4)
                d.arc([a - 13 * s, b - 29 * s, a + 13 * s, b - 3 * s], 180, 360, fill=T, width=4)
                d.line([(a - 17 * s, b + 14 * s), (a + 17 * s, b + 14 * s)], fill=T, width=4)
                d.line([(a, b - 20 * s), (a, b + 2 * s)], fill=C, width=4)
                d.line([(a - 7 * s, b - 13 * s), (a + 7 * s, b - 13 * s)], fill=C, width=4)

    # baza na donjoj ivici
    x, y = polar(OD + 95, 0)
    d.polygon([(x - 22, y + 16), (x + 22, y + 16), (x, y - 26)], fill=C, outline=T, width=4)

    im = im.convert("RGBA")
    im.putalpha(Image.fromarray((alfa * 255).astype(np.uint8)))
    im = im.resize((SIR, VIS), Image.LANCZOS)
    im.save(os.path.join(IZLAZ, f"UI_Mapa_{biom}.png"))
    print(biom, len(sve), "znakova")


print("jele", len(jele), "breze", len(breze), "kamen", len(kamen))
for b in OSE:
    napravi(b)
