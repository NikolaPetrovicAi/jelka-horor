# Cocoa Hut v1 + bure sa vatrom + sanke (20.12.2026). Nikola odobrio 20.12. ("super je").

Izvor, snimci i skripte: projektni folder `till_dawn/trg/cocoa_hut_v1/` (Blender u oblaku). Sve vrednosti po delu su u `spisak.json`.

## Uvoz u Studio
1. Importer, 3 FBX-a: `Gradjevina_CocoaHut_01`, `Trg_Bure_Vatra_01`, `Trg_Sanke_01`. Imena modela ostaju tačno ova.
2. Kućica menja privremeni blok `workspace.Mapa.Baza4x4.Zgrade.CocoaHut` na (-38, -38). Dno na kaldrmu.
   Tezga i tabla HOT COCOA na krovu gledaju ka lomači (0,0), tj. ka jugoistoku. Ako je FBX okrenut 180°, okreni ga (poznato za ovaj izvoz).
3. Bure: 2 kopije ispred kućice, levo i desno od tezge (oko 6 studova ispred, 6–7 u stranu). Sanke: naslonjene na bok sa vratima, iza vrata.
4. Svi delovi Anchored. CanCollide samo gde piše u `spisak.json` (zidovi, podnožje, kamen; bure i sanke Hull). Ostalo CanCollide/CanQuery/CanTouch = false.
5. SurfaceAppearance za deo sa `tekstura`: `<tekstura>_ColorMap/NormalMap/RoughnessMap.png` (ponovljive, UV je već u studovima).
   `__Led` i `__Sneg_Tanak`: AlphaMode = **Transparency**, CastShadow = false. Bure i sanke imaju pečene slike `Trg_Bure_Vatra_01_*` i `Trg_Sanke_01_*`.
6. Delovi bez teksture:

| deo | Material | Color | Transparency |
|---|---|---|---|
| `*_Sjaj` (sijalice, prozori, lampice table, žar u buretu) | Neon | 255,170,90 | 0 |
| `Trg_Bure_Vatra_01_Plamen` | Neon | 255,140,40 | 0.35 |
| `Trg_Bure_Vatra_01_Plamen_Jezgro` | Neon | 255,236,170 | 0.05 |
| `Trg_Bure_Vatra_01_Plamen_Plavo` | Neon | 70,110,255 | 0.55 |
| `Trg_Bure_Vatra_01_Plamen_Zar` | Neon | 255,70,20 | 0 |

   Svi Neon delovi: CastShadow = false.
7. Svetla (bez senke): 1 PointLight u kućici kod fenjera iznad tezge (255,170,90, Range 14, Brightness 1.2) i 1 u svakom buretu
   (255,120,40, Range 16, Brightness 1.5, blago treperenje). Sijalice i prozori su samo Neon.

Trouglovi: kućica 57,4k (najveći deo 10k), bure 2,1k + plamen, sanke 2,4k.
