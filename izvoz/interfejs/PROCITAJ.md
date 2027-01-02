# Slike interfejsa (stil odobren 23.12., nit "Osmisli šareni izgled interfejsa")
107 PNG-ova, upload kao Image. ID-jevi idu u `src/ReplicatedStorage/TillDawn/UI/SlikeUI.luau` i u `asset_ids.json` ovde
(ime fajla bez .png -> broj). Slike su bez teksta; tekst crta igra (Fondamento).
- `UI_t_*` traka vremena, `UI_novac`, `UI_dgrove`/`UI_dcabin` dugmad levo, `UI_znacka` broj na dugmetu
- `UI_grove` prozor gaja, `UI_nisa*`, `UI_zaklj`, `UI_panj`, `UI_red`, `UI_strelica`
- `UI_orman` prozor kolibe, `UI_natpis`, `UI_tab_*`, `UI_papir`, `UI_j_<Retkost>` tegle
- `UI_d_*` dugmad (rastežu se, 9-slice), `UI_pecat` zatvaranje
- `UI_sv_sina|telo|cas` sveća izdržljivosti (isto platno), `UI_fx_*` plamen, sjaj, dim, kvačica, crta
- `UI_Jela_<Biom><Vrsta>` + `UI_Krug_zad_N` / `UI_Krug_pred_N` (N = nivo 2..6, bele, boji ih ImageColor3): isto platno, slažu se jedna preko druge
- `UI_Pow_<id powerupa>`, `UI_Skin_<id skina>` 256x256
Izvor i skripte: /mnt/project-files/till_dawn/interfejs/v2 (paket.py pravi ovaj folder)
- `UI_gl_*` prozor glasanja (tabla, ram, zlatni ram, papir), `UI_Glas_<Biom>` slika bioma; pravi ih glasanje.py iz ekrani_v2
- `UI_Mapa_<Biom>` mapa bioma za čuvarev juriš (1024x594), pravi je `alati/mapa_cuvara.py`
- `UI_pl_*` ploče koje se rastežu (9-slice, `Stil.obuci` / `plocaSlika` / `dugmePloca`), `UI_pl_tabla` tabla prozora Settings, `UI_pl_dugme` ručka klizača; izvor ekrani_v2/slike_3d/png
- `UI_znak_Tragac` / `UI_znak_Cuvar` znak za koga je powerup (Hider plavo, Listener crveno), izvor `znak_*.svg`; crta ga `UI/ZnakStrane.luau`
- "Mraz i crne suze" (2.1.2027): `UI_karta_<strana>` velika kartica u kolibi, `UI_plocica_<strana>` pločica iza slike powerupa; kod otvaranja jele `UI_mraz_ugao`, `UI_grana`, `UI_iskra` (Hider) i `UI_suza`, `UI_kap` (Listener), crta ih `OtvaranjeFX/OkvirFX.luau`. Izvor: /mnt/project-files/till_dawn/interfejs/znak_strane/v5_izrada/izvor (ruke4.py, pa slike.py, pa r.js)
