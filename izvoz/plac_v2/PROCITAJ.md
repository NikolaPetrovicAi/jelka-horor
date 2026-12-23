# Plac "Zimski gaj" v1 – uvoz u Studio

Nikola odobrio izgled 22. 12. 2026. Izvor, skripte i slike: projektni folder `till_dawn/plac_v2/v1/`. Uvezeno 23. 12. (mesto v261), id-jevi u `asset_ids.json`. Provereno brojkama i u Play-u; izgled u Studiju još niko nije video (snimak ističe).

## Koraci (EDIT mod)
1. Otpremi 12 FBX-ova odavde kao Model i ubaci ih u `ServerStorage.Uvoz_Plac`, ime = ime FBX-a. Imena delova ne menjati.
2. Otpremi samo 3 nove slike: `Plac_Natpisi_ColorMap/NormalMap/RoughnessMap`. Ostalo je već u Studiju: `asset_ids.json`, a `Lodge_Brvno_B`,
   `Presek`, `Sindra_A/B` i `Zavesa` alat uzima sa Lodge-a na trgu.
3. Pokreni `alati/plac_uvoz.luau`, pa `podaci(spisak, asset_ids, novi id-jevi)`, `izvestaj()` (mora „problema 0“), `postavi()`.
4. `proba(cf, 1..4)` i `proba(cf, 0)` slažu ceo plac za pregled. Proveri: ulaz gleda ka trgu, tabla MERGE WITH A FRIEND je levo od ulaza, licem ka unutra, table mesta gledaju ka sredini, slova nisu u ogledalu.
5. `bezProbe()`, pa Play: kod sam uzima modele iz `ServerStorage.TillDawn.Plac.Modeli`; proveri ime na ulazu i ciljeve na tablama.
6. Obriši `ServerStorage.Uvoz_Plac`, sačuvaj mesto, upiši id-jeve u `asset_ids.json`.

## Pravila
- Pivot = centar na tlu, napred = -Z. `centar_lokalno` u `spisak.json` je u tom prostoru.
- Modeli nemaju koliziju; nju prave nevidljivi delovi u `PlacPrikaz.luau`.
- Tekst ide na nevidljive delove `Tabla_Ime` i `Tabla_Cilj` koje pravi alat. Natpis LOCKED je već na modelu.
- Pun plac: 25.214 trouglova bez jela, najviše 2 prava svetla po placu.
- Zlatno jutro (predlog, nije u kodu): ClockTime 7,2; Brightness 2,4; ColorShift_Top 255,190,130; Ambient 78,74,88; OutdoorAmbient 128,122,140; ExposureCompensation 0,1.
