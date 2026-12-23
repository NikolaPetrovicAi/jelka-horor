# Podloge trga (23.12.2026): 6 podloga, 8 staza, led, trava, cveće, novi sneg trga

Izvor, skripte i snimci: projektni folder `till_dawn/trg/podloge_v1/`. Sve po delu je u `spisak.json`. Oko 104.000 trouglova ukupno (Lodge i Dawn Bell dvorište oko 18.500 i 21.000).

## Uvoz u Studio (EDIT mod)
1. Upload 17 FBX-ova odavde kao Model, ubaciti u `ServerStorage.Uvoz_Podloge`, ime = ime FBX-a. Položaj i okret nisu bitni.
2. Upload slika `Okolina_*.png` (22). `Sneg`, `Sneg_Tanak` i `Baza_Sneg_Utaban` su već u mestu, alat ih sam nađe.
3. `alati/trg_podloge.luau`, pa `_G.TP.podaci(spisakJson, slike)`, `_G.TP.izvestaj()` (mora „fali 0“), `_G.TP.postavi()`. Nazad: `_G.TP.vrati()`.
4. Provera: ništa ne treperi, trava se vidi sa obe strane, prolazi i vrata slobodni, koraci zvuče kao podloga (led, sneg, zemlja, šljunak). Sačuvati mesto, upisati `asset_ids.json`.

## Pravila
- Vizuelni delovi nemaju koliziju ni senku. Koliziju prave nevidljive ravne ploče iz `spisak.json` → `kolizija`.
- `Trg_Sneg_02` menja `Trg_Sneg_01` (isti sneg, ali se topi oko novih podloga). Jugoistočni ugao kita se sklanja, tu je jezerce.
- Visina podloge na (x, z): `podloge_v1/skripte/tlo_visina.py` → `h(x, z)`; za stvari ostalih niti Y se dodaje na nju.
- Trava: zelena samo kod zvona, zlatna drugde, crna samo iza ograde na izlazima.
