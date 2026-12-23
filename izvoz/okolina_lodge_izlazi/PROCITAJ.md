# Okolina Lodge-a i LAST LIGHT izlaza (23.12.2026), nit 2 od 4 okoline trga

Uvozi nit "Napravi podloge i travu trga". Izvor, skripte i snimci: projektni folder `till_dawn/trg/okolina_lodge_izlazi_v1/`.
`spisak.json` je u formatu kao `izvoz/trg_kit` (deo, poz, vel, tekstura, Material/Color), plus:
- `raspored` = [model, X, Z, pravac prednje strane X, Z, Y iznad tla].
- `kolizija` po modelu: nevidljivi delovi [veličina], [mesto], lokalno, +Z = prednja strana. Svi MeshPart-ovi su bez kolizije.
- `zamene` = šta se sklanja.

## Koraci
1. Upload FBX-ova i slika iz ovog foldera. Slike sa `slika_vec_u` (Sneg, Sneg_Tanak, Led, Kamen) su VEĆ u igri, ne uploadovati ponovo.
2. **THE LODGE:** iz `Zgrade.Lodge` skloniti `Gradjevina_Lodge_01__Natpis` i `Gradjevina_Lodge_01__Farba_Zelena`, pa `Trg_Ok_Lodge_Tabla_01` na isti CFrame kao Lodge. U starom `__Natpis` su bile i sveće u fenjerima trema; nove su u delu `_Svece`.
3. **LAST LIGHT:** sva 4 `Trg_Lampion_LastLight_01` zameniti sa `Trg_Lampion_LastLight_02`, isto mesto i pravac. PointLight preneti sa starog.
4. Ostalo po `raspored`. Y se dodaje na visinu podloge.
5. Bez novih svetala: plamen sveća je samo Neon, CastShadow = false.

## Pazi
- `Trg_Ok_Otisci_01` je jedan ravan komad dug ~19 (od 138,6 do ~157,5 od centra). Ako teren iza ograde nije ravan, podići ili nagnuti po terenu.
- `Trg_Ok_Ploce_Lodge_01` je vezan za centar Lodge-a (38, -38), ploče idu od trema ka trgu.
- Trava mora da ostavi čizme, baštu, tablu i stvari na izlazima slobodne.

Trouglovi: Lodge dvorište 14,1 hiljada (bez trave i kuće), svaki izlaz 7,9–8,7 hiljada.
Proba u Studiju još nije rađena.
