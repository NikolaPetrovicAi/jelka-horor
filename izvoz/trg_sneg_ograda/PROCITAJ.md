# Trg: sneg na kaldrmi + mala ograda (22.12.2026), zajedno sa izvoz/trg_kit (Dawn Bell, LAST LIGHT, sitni kit)

Izvor, skripte i snimci: projektni folder `till_dawn/trg/trg_sneg_ograda_v1/`. Sve po delu je u oba `spisak.json`.

## Uvoz u Studio (EDIT mod)
1. Upload kao Model: 5 FBX-ova odavde (`Trg_Sneg_01`, `Trg_Ograda_01/02/03`, `Trg_Ograda_Stub_01`) i 8 iz `izvoz/trg_kit`.
   Ubaciti ih u `ServerStorage.Uvoz_Trg`, ime modela = ime FBX-a. Položaj i okret pri uvozu nisu bitni.
2. Slike: `izvoz/trg_kit/*.png` uploadovati. `Sneg`, `Sneg_Tanak`, `Led`, `Lodge_Brvno_A` i `Lodge_Daska_A/B/C` su VEĆ u Studiju
   (ID-jevi: `izvoz/lodge/asset_ids.json` na PC-u ili SurfaceAppearance u `workspace.Mapa.Baza4x4.Zgrade.Lodge`). Ne uploadovati ponovo.
   Pouka sa Lodge-a: upload je umeo da vrati isti ID za različite RoughnessMap; proveriti da ID-jevi nisu dupli.
3. Pokrenuti `alati/trg_postavi.luau`, pa: `_G.TRG.podaci(kitJson, snegJson, slike)`, `_G.TRG.izvestaj()` (mora "fali 0"),
   `_G.TRG.pripremi()`, `_G.TRG.postavi()`. Vraćanje na staro: `_G.TRG.vrati()`.
4. Provera: tabla DAWN BELL i sneškovi gledaju ka lomači, sneg leži na kaldrmi (ne lebdi i ne treperi), kroz otvore ograde se prolazi.
   Snimci, pa sačuvati mesto. ID-jeve upisati u `izvoz/trg_sneg_ograda/asset_ids.json`.

## Raspored
- Ograda: linija |x| ili |z| = 65, visina ~2,6; otvori 14 na 0 (izlazi) i na ±36 (naspram placeva). 48 segmenata od 7,33 + 12 završnih stubova.
- Sneg: 21% kaldrme pod snegom, još oko 8% pod prahom; nanosi uz ogradu i zgrade, oko vatre i na prolazima ga nema. Bez kolizije.
- Dawn Bell (-40, 40), okrenut ka lomači, umesto kocke `Zgrade.DawnBell`. LAST LIGHT na 4 izlaza umesto privremenih stubova.
