# Modeli otisaka za PRIKAZ (iz jele, "All skins", slika u Cabin-u)

24.12.2026. Ovo NISU otisci koji ostaju u snegu (oni su u `izvoz/skinovi/*Tracks` i ne menjaju se).
Komad snega sa dva traga, stoji uspravno, isti otisak sa obe strane jer se u predstavi okreće u krug.

| Model | Trouglova |
|---|---|
| Prikaz_SnowshoeTracks | 7.062 |
| Prikaz_HobnailTracks | 6.240 |
| Prikaz_SawdustTracks | 6.824 |
| Prikaz_CrowTracks | 6.684 |

## Uvoz (UVEZENO 24.12., id-jevi u asset_ids.json)
1. Svaki `Prikaz_<id>.fbx` -> Model `Prikaz_<id>` u `ServerStorage.TillDawn.Skinovi.Prikaz` (Folder; ime Modela mora biti tačno, deo unutra može isto).
2. SurfaceAppearance: `Prikaz_<id>_ColorMap / NormalMap / RoughnessMap` (1024). DoubleSided ne treba.
3. Anchored, CanCollide/CanQuery/CanTouch = false. Razmera nije bitna, visina oko 2,5 studa. Gore mora biti gore (prsti gore).
4. `ikone/UI_Skin_<id>.png` (256) kao Image -> id-jevi u `SlikeUI.luau` (`Skin_<id>`) i `izvoz/interfejs/asset_ids.json`; PNG prepisati u `izvoz/interfejs`.

Kod sam bira `Prikaz_<id>` kad postoji; bez njega radi kao pre. Izvor i skripte: `/mnt/project-files/till_dawn/skinovi/otisci_prikaz_v1`.
