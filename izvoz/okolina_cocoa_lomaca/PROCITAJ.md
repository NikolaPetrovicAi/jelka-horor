# Okolina Cocoa Hut-a i lomače (23.12.2026), nit 3 od 4 okoline trga

Uvozi nit "Napravi podloge i travu trga". Izvor, skripte i snimci: projektni folder `till_dawn/trg/okolina_cocoa_lomaca_v1/`.
`spisak.json` je u formatu kao `izvoz/trg_kit` (deo, poz, vel, tekstura, Material/Color), plus:
- `raspored` = [model, X, Z, pravac prednje strane X, Z, visina]; `na_cemu` je isti redosled:
  `tlo` = iznad tvoje podloge, `terasa` = iznad gornje strane terase (dno `Trg_Terasa_Cocoa_01` + 0,42), `kucica` = isti CFrame kao `Zgrade.CocoaHut`.
- `kolizija` po modelu (kutija/valjak, lokalno, +Z = prednja strana). Svi MeshPart-ovi bez kolizije.

## Koraci
1. Upload 15 FBX-ova i 69 slika iz ovog foldera. Slike iz `slike_iz_igre` su VEĆ u igri (Lodge / Cocoa Hut), ne uploadovati ponovo.
2. **Kućica:** iz `Zgrade.CocoaHut` skloniti `__Farba_Drvo_Bela`, `__Sneg` i `__Sneg_Tanak` (samo prefiks `Gradjevina_CocoaHut_01`) i staviti ista tri dela iz `Trg_CocoaHut_Zamena_01`
   (bez 3D slova, sneg više ne krije tablu). Preko toga ide `Trg_CocoaHut_Natpisi_01` (HOT COCOA i WARM UP HERE, naslikano u slici).
3. **Burad sa vatrom** (`podici_burad`): dva postojeća `Trg_Bure_Vatra_01` samo podići na terasu.
4. Terasa počinje 5,2 studa ispred sredine kućice; pod njom podloga ne sme biti viša od ~0,3 iznad dna terase.
5. Bez novih svetala: sveće i žar su samo Neon (`_Sjaj`, `_Plamen*`), CastShadow = false.

Trouglovi: vidi `trouglova` u spisku; dvorište Cocoa Hut-a ima novih 30,2 hiljade (bez trave i bez same kućice), krug lomače 26,6 hiljada.
