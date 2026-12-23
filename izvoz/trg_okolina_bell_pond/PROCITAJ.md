# Okolina Dawn Bell-a i Snowman Pond (23.12.2026)

Pravi nit "Napravi okolinu Dawn Bell-a i jezerceta", u Studio uvozi nit "Napravi podloge i travu trga".
Podloge, trava, cveće i ravan led NISU ovde. Izvor i skripte: projektni folder `till_dawn/trg/okolina_bell_pond_v1/`.

## Uvoz
1. Upload FBX-ova odavde kao Model i svih .png odavde. Slike koje su već u Studiju su sa ID-jem u `spisak.json` -> `vec_uploadovane_slike`.
2. `modeli`: isti format kao `izvoz/trg_kit/spisak.json` (deo, poz, vel, tekstura, Metalness, AlphaMode, Color_lin ili Material/Color/Transparency).
   Dodato: `kolizija` (v = veličina, p = sredina, lokalno, +Z = napred; `valjak` = uspravan cilindar) i `svetlo` (PointLight).
   Model bez `kolizija` nema koliziju.
3. `raspored`: [model, X, Z, pravac napred X, Z, Y]. Y = visina iznad podloge na tom mestu.
   `ZVONIK` = isti CFrame kao `Trg_Zvonik_Zora_01` (nova daska staje preko stare).
4. `ukloni_deo`: iz zvonika skloniti deo `Trg_Zvonik_Zora_01__Farba_Bela` (stara 3D slova; u tom delu nema ničeg drugog).
5. `ukloni_iz_KitTrga`: stari položaji dva sneška, dve klupe i lopata u uglu jezerceta (sad su u novom rasporedu).
6. `Trska_*` DoubleSided = true. `Jela_Zatrpana_01`: iglice/kora/sneg koriste slike jela i snega koje su već u Studiju (vidi `faza4/priroda_veci/PROCITAJ.md`).

## Šta je šta
- `Trg_Tabla_NightsSurvived_01`, `Trg_Tabla_NotOurs_01`, `Trg_Tabla_DawnBell_01`: slova i crtice su naslikani (rukopis.py) i pečeni u ColorMap dela `_Daske`.
- `Trg_Zvono_Puklo_01`: prava pukotina kroz zid; napred su usta zvona.
- `Trg_Ploca_01-03`, `Trg_Kamen_Krug_01-02`, `Trg_Kamen_Sveca_01-03`: staza i krug oko zvonika. Plamen je Neon, bez svetla.
- `Trg_Snesko_Mali_01` (samo oči), `Trg_Snesko_Tudji_01` (bez lica, sedam ruku, dečja rukavica).
- `Trg_Fenjer_U_Ledu_01`: pravi fenjer u providnoj gromadi leda; jedino novo svetlo u oba dvorišta (bez senke).
- `Trg_Klupa_Jezerce_01` + klizaljke, `Trg_Hokej_01` (dva štapa i pak).
