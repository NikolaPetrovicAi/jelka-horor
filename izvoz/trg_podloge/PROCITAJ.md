# Podloge trga (23.12.2026): 6 podloga, 8 staza, led, trava, cveće, novi sneg trga

Izvor, skripte i snimci: projektni folder `till_dawn/trg/podloge_v1/`. Sve po delu je u `spisak.json`. Oko 98.000 trouglova. Stvari ostale 3 niti (još oko 134.000 trouglova, 51 model, 95 mesta) su u `okolina_sve.json`; pravi ga `podloge_v1/skripte/spoji.py`, visine su već uračunate.

## Uvoz u Studio (EDIT mod)
1. Upload 17 FBX-ova odavde i FBX-ova iz `okolina_cocoa_lomaca`, `okolina_lodge_izlazi`, `trg_okolina_bell_pond` kao Model, ubaciti u `ServerStorage.Uvoz_Podloge`, ime = ime FBX-a. Položaj i okret nisu bitni.
2. Upload slika `Okolina_*.png` (22) i novih slika iz ostala 3 paketa (šta već postoji u igri piše u njihovim PROCITAJ; `izvestaj()` ispiše tačno šta fali). `Sneg`, `Sneg_Tanak` i `Baza_Sneg_Utaban` su već u mestu, alat ih sam nađe.
3. `alati/trg_podloge.luau`, pa `_G.TP.podaci(spisakJson, okolinaJson, slike)`, `_G.TP.izvestaj()` (mora „fali 0“), `_G.TP.postavi()`. Nazad: `_G.TP.vrati()`.
4. Provera: ništa ne treperi, trava se vidi sa obe strane, prolazi i vrata slobodni, koraci zvuče kao podloga (led, sneg, zemlja, šljunak). Sačuvati mesto, upisati `asset_ids.json`.

## Pravila
- Vizuelni delovi nemaju koliziju ni senku. Koliziju prave nevidljive ravne ploče iz `spisak.json` → `kolizija`.
- `Trg_Sneg_02` menja `Trg_Sneg_01` (isti sneg, ali se topi oko novih podloga). Jugoistočni ugao kita se sklanja, tu je jezerce.
- Visina podloge na (x, z): `podloge_v1/skripte/tlo_visina.py` → `h(x, z)`; za stvari ostalih niti Y se dodaje na nju.
- Trava: zelena samo kod zvona, zlatna drugde, crna samo iza ograde na izlazima.
