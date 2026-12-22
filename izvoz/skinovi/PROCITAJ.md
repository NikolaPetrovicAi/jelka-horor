# Skinovi v1 – uvoz u Studio (za pregled "All skins")

22.12.2026. Izvori i opisi: projektni folderi `till_dawn/skinovi/<komplet>/PROCITAJ.md` i `till_dawn/skinovi_listener/UPUTSTVO.md`.
Jakne su izbačene (22.12.) i nisu ovde. Kod za oblačenje skinova još ne postoji; ovo je samo da se modeli vide.

## Gde idu u Studiju
`ServerStorage.TillDawn.Skinovi.<Slot>.<SkinId>` – Model sa imenom = id skina (iz `KonfigSkinova`):

| Folder ovde (= SkinId) | Slot | FBX |
|---|---|---|
| SnowshoeTracks, HobnailTracks, SawdustTracks, CrowTracks | `Otisci` | 9 FBX otisaka (Model sa 9 delova) |
| HollowLogPack, OreCartPack, LogCarrierPack, BirchBarkPack | `Ranac` | 1 FBX |
| StarjarLantern, CrystalLamp, TinCanLantern, ChapelLantern | `Fenjer` | 1 FBX |
| PineListener | `ListenerTelo` | `PineListener.fbx` (kostur kao Listener v2) |

Dugme "All skins" (Studio, dole levo) traži model po imenu bilo gde ispod `ServerStorage.TillDawn.Skinovi`.

## Podešavanja posle uvoza
- Svaki MeshPart: SurfaceAppearance sa mapama istog imena (ColorMap, NormalMap, RoughnessMap, MetalnessMap gde postoji).
  Otisci jednog skina dele jedan atlas (`Otisci_*`), mladice LogCarrier imaju svoj atlas `_Mladice_*`.
- Svi delovi: Anchored, CanCollide/CanQuery/CanTouch = false. Otisci: CastShadow = false.
- Fenjeri: deo `_Staklo` → SurfaceAppearance ColorMap `_Staklo_ColorMap`, AlphaMode = Transparency. `_SvetloTacka` → Transparency 1 + PointLight
  (ista jačina/domet kao obični fenjer; boja: Starjar 200,215,255 · Crystal 140,200,255 · TinCan i Chapel kao obični plamen).
  Plamen (`_Plamen_*`, `_Zar`, `_Fitilj`) i Starjar `_Zvezda_1..6` → Material Neon (Starjar zvezde 215,228,255; Crystal `_Plamen_Kristal` 70,160,255 Transparency 0.35, `_Plamen_Jezgro` 150,215,255 Transparency 0.05).
- Rančevi: pomoćni delovi (`_Kacenje`, BirchBark `_Mladica_1..3` kockice) Transparency 1.
- PineListener: 4 dela `Listener_Telo/Glava/Plast/Dodaci` sa teksturama `Listener_<deo>_*` (1024). `Listener_Plast` i `Listener_Dodaci` DoubleSided = true,
  `Listener_Dodaci` AlphaMode = Transparency, CastShadow = false. Ako gleda unazad: okret 180° (kao Listener v2).
- Okretanje: FBX iz Blendera često stiže okrenut 180°; za pregled nije bitno.
