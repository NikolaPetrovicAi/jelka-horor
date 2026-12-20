# Srce trga v1: lomača, kružna klupa, drva, stubovi za girlande (20.12.2026). Nikola odobrio 20.12. ("odlicno je").

Izvor i skripte: projektni folder `till_dawn/trg/lomaca_v1/` (Blender u oblaku). Skripta igre: `src/StarterPlayer/StarterPlayerScripts/TrgLomaca.client.luau`
(vatra, dim, varnice, svetlo, para, girlande). Sve vrednosti po delu su u `spisak.json`.

## Uvoz u Studio
1. Importer, 5 FBX-ova: `Trg_Lomaca_01`, `Trg_Klupa_Krug_01`, `Trg_Drva_Slozena_01`, `Trg_Stub_Girlanda_01`, `Trg_Jarbol_Girlanda_01`.
   Imena modela ostaju TAČNO ova (skripta ih nalazi po imenu; kopije smeju imati isti naziv).
2. Rod: `workspace.Mapa.Baza4x4.Lomaca` – privremene delove (KameniKrug, Vatra sa PointLight/Fire, KlupaKrug) obriši ili premesti u ServerStorage.
   Svetlo i vatru sada pravi skripta.
3. Položaj (centar trga 0,0; dno na kaldrmu): lomača i klupa u (0,0); prolazi klupe su na osama (ka ulicama). Jarboli na (±12,7, ±12,7),
   složena drva pored jarbola okrenuta dužom stranom tangentno, 8 stubova na (±20, ±60) i (±60, ±20). Sve je kružno, pa okret FBX-a za 180° ne smeta.
4. Svi delovi Anchored. CanCollide samo gde piše u `spisak.json` (Drva, Kamen, Daske; CollisionFidelity Hull), ostalo CanCollide/CanQuery/CanTouch = false.
5. SurfaceAppearance: deo sa `tekstura` dobija `<tekstura>_ColorMap/NormalMap/RoughnessMap.png`. `*_Tlo`: AlphaMode = **Transparency**.
   `*__Sneg` = zajednički sneg (Sneg_*), isti kao na ostatku mape. Delovi bez teksture: Material/Color/Transparency iz tabele:

| deo | Material | Color | Transparency |
|---|---|---|---|
| `_Zar` | Neon | 255,70,20 | 0 |
| `_Plamen` | Neon | 255,140,40 | 0.35 |
| `_Plamen_Jezgro` | Neon | 255,236,170 | 0.05 |
| `_Gvozdje`, `_Kuka` | Metal | 40,36,33 | 0 |
| `_Masna` | Fabric | 150,22,20 | 0 |
| `_Solja` | SmoothPlastic | 232,226,210 | 0 |

   CastShadow = false za Zar, Plamen, Plamen_Jezgro, Tlo, Pepeo, Sneg, Cebad.
6. Model `Trg_Lomaca_01`: ModelStreamingMode = **Persistent** (stub dima se vidi iz cele šume).
7. Ne dodavati PointLight ni čestice ručno: skripta ih pravi lokalno (1 svetlo za vatru, girlande bez pravih svetala).
