# Fenjer_Rucni_01 (T5, 15.12.2026) — ručni fenjer igrača

Realističan "hurricane" fenjer, visina ~1,06 studa, 3686 trouglova ukupno. Pravi ga `fenjer.py`
(bpy 5.3 u oblaku: `python fenjer.py -- <izlaz> [--bez-snimaka]`). Metal = CC0 Metal046B + rusty_metal_02
(nepravilna rđa, curenje rđe ispod kape, čađ na kapi, izlizane svetle ivice, malo mraza), plamen = zajednički plamen v1.

## Uvoz u Studio
1. Importer: `fbx/Fenjer_Rucni_01.fbx` (jedan model, delovi ispod).
2. Model nazovi **`Fenjer`** i stavi u **`ServerStorage.TillDawn.Nosenje`** (napravi foldere TillDawn i Nosenje ako ne postoje).
   Skripta `TillDawn/Nosenje` ga sama klonira svakom igraču, zavari, nađe vrh drške, napravi PointLight.
3. SurfaceAppearance po delu:

| deo | podešavanje |
|---|---|
| `Fenjer_Rucni_01` | SurfaceAppearance: ColorMap, NormalMap, RoughnessMap, MetalnessMap (`Fenjer_Rucni_01_*.png`) |
| `Fenjer_Rucni_01_Staklo` | SurfaceAppearance ColorMap = `Fenjer_Rucni_01_Staklo_ColorMap.png` (ima alfu: čađ i prašina), AlphaMode = Transparency |
| `Fenjer_Rucni_01_Plamen_Spolja` | Neon, Color 255,140,40, Transparency 0.35 |
| `Fenjer_Rucni_01_Plamen_Jezgro` | Neon, Color 255,236,170, Transparency 0.05 |
| `Fenjer_Rucni_01_Plamen_Plavo` | Neon, Color 70,110,255, Transparency 0.55 |
| `Fenjer_Rucni_01_Zar` | Neon, Color 255,70,20 |
| `Fenjer_Rucni_01_Fitilj` | SmoothPlastic, Color 20,16,12 |
| `Fenjer_Rucni_01_SvetloTacka` | Transparency 1 (skripta ovde stavlja PointLight) |

Plamen se sam sakrije kad je fenjer ugašen (skripta pamti providnost iz Studija). Svetlo blago treperi (klijent).
Model je simetričan, pa okret od 180° pri uvozu FBX-a ne smeta.
