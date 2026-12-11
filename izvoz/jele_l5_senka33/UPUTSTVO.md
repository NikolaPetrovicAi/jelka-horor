# Obična jela: senka od trećine grana (11. 12. 2026)

Nikola izabrao u probi: **Obična 33 %** (izgleda kao Velika), **Mlada bez promene**.
Izgled Obične se NE menja (ista temena kao sada), iglice su samo podeljene u 2 dela:
glavni deo (trećina grana, baca senku) i `_BezSenke` (ostale grane, ne baca senku).

| Fajl | Delovi |
|---|---|
| `Drvo_Jela_Obicna_01_Iglice_L5_Senka33.fbx` | statična (mapa): `Drvo_Jela_Obicna_01_Iglice_L5` 1.186 tris + `..._Iglice_L5_BezSenke` 2.170 tris |
| `Drvo_Jela_Obicna_01_N4_Savija_Senka33.fbx` | kopija sa kostima: `Drvo_Jela_Obicna_01_Iglice_N4` 6.530 + `..._Iglice_N4_BezSenke` 12.652, kosti Koren + Grana_1..12 (oba dela imaju težine) |

Oba dela svakog fajla imaju isti okvir (2 sićušna trougla u uglovima), isti kao sadašnje iglice.

## 1. Mapa (statične Obične)
1. Uvezi `..._Iglice_L5_Senka33.fbx` (bez rig-a). U `ServerStorage` napravi Folder `JeleL5_Senka`
   i stavi u njega oba MeshPart-a sa imenima `Drvo_Jela_Obicna_01_Iglice_L5` i
   `Drvo_Jela_Obicna_01_Iglice_L5_BezSenke` (SurfaceAppearance stavlja modul).
2. Command Bar:
   ```lua
   local J = require(game.ServerStorage.Modeli_Faza5.Faza5_JeleL5)
   print(J.senkaObicne())   -- povratak: print(J.vratiSenku())
   ```
   Očekivano ~1028 jela. Stari delovi idu u `ServerStorage.JeleL5_Senka_Stare`.

## 2. Kopija koja se savija (Savijanje.Obicna)
1. Uvezi `..._N4_Savija_Senka33.fbx` kao do sada za N4 (rig: custom/bez R15).
2. Na OBA MeshPart-a stavi SurfaceAppearance kao na sadašnjem `Savijanje.Obicna` (kopiraj ga:
   Grane_Jela, AlphaMode Transparency), DoubleSided = false, RenderFidelity Automatic.
   Glavni deo CastShadow = true, `_BezSenke` CastShadow = false.
3. Sadašnji `ReplicatedStorage.DetaljiOkoIgraca.Savijanje.Obicna` premesti u
   `ServerStorage.Rezerva_Granje` kao `Obicna_N4_pre_senke`. Novi model nazovi `Obicna` i stavi u `Savijanje`.
4. Proveri u Play-u: kod Obične obe polovine grana se savijaju zajedno (nema delova koji stoje),
   zamena se ne vidi, i senka se ne menja kad priđeš (Branch swap ON/OFF isto).

## 3. Sačuvaj verziju mesta.

Skripta: GranjeSavija zna za `_BezSenke` (deo bez senke, prati providnost glavnog dela).
Generator: /mnt/project-files/faza5_senka_jela/skripte/jela_senka_final.py (DVA=1; N4=1 za kopiju sa kostima).
