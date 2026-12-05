# Nova obična jela L5 (liči na detaljnu N4) — uvoz u Studio (5. 12. 2026)

Šta je ovo: nove **statične** iglice za Mladu i Običnu jelu na mapi. Imaju isti atlas `Grane_Jela`
kao detaljne N4 jele i grane na istim mestima (isto seme), samo bez sitnih grančica, busenova i 3D snega.
Zato je prelaz obična → detaljna (GranjeSavija) mnogo manje vidljiv.

| Fajl | Trouglova | Stara v4 |
|---|---|---|
| `fbx/Drvo_Jela_Mlada_01_Iglice_L5.fbx` | 3.802 | 1.944 |
| `fbx/Drvo_Jela_Obicna_01_Iglice_L5.fbx` | 3.354 | 2.624 |

Okvir (veličina/položaj) je isti kao kod v4 iglica (2 sićušna trougla u uglovima), pa se svaka jela
zamenjuje 1:1, sa istom skalom. Slike: već otpremljen atlas Grane_Jela (isti ID-jevi kao N4).
Snimci: `snimci/*_v4_L5_N4.jpg` (levo sada, sredina nova, desno detaljna).

## Koraci u Studiju
1. Uvezi oba FBX (3D Importer, bez rig-a), kao za N4. Svaki daje jedan MeshPart.
2. U `ServerStorage` napravi folder `JeleL5` i stavi u njega oba MeshPart-a sa imenima
   `Drvo_Jela_Mlada_01_Iglice_L5` i `Drvo_Jela_Obicna_01_Iglice_L5` (skini PackageLink ako ga ima).
3. Command Bar:
   ```lua
   local J = require(game.ServerStorage.Modeli_Faza5.Faza5_JeleL5)
   print(J.status())
   print(J.zameni())
   ```
   Stare iglice idu u `ServerStorage.JeleL5_StareIglice` (ne brišu se).
4. Play: prošetaj kroz šumu; zamena u detaljnu jelu (krug 100, pretapanje 0,6 s) treba jedva da se vidi.
   Proveri FPS (u Studiju i na Xiaomiju).
5. Sačuvaj verziju mesta.

## Ako nešto ne valja
- Povratak: `print(J.vrati())`.
- Pad FPS-a: javi; može L5 sa manje kartica (Mlada ~2.600 trouglova) ili kraći `DetaljKrug`.
- Skripte: `skripte/jela_lite.py` (bpy 5.0, SEG=2, SA_N4=1 pravi i N4 za poređenje), `skripte/rend.py`.
