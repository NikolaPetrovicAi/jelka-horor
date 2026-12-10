# Proba: proređena senka Mlade i Obične (10. 12. 2026)

Isti L5 model kao na mapi (provereno: ista temena, isti okvir), samo su iglice podeljene u 3 MeshPart-a
po granama (svaka treća grana u istoj grupi). Izgled se ne menja; menja se samo koji deo baca senku:
- `..._Iglice_L5`   grupa A (baca senku uvek)
- `..._Iglice_L5_B` grupa B
- `..._Iglice_L5_C` grupa C

100 % = A+B+C (kao sada), 67 % = A+B, 33 % = samo A.

## Uvoz (RC sesija ili ručno)
1. 3D Importer: `Drvo_Jela_Mlada_01_Iglice_L5.fbx` i `Drvo_Jela_Obicna_01_Iglice_L5.fbx` (bez rig-a).
   Svaki daje Model sa 3 MeshPart-a. Skini PackageLink ako ga ima.
2. U `ReplicatedStorage.DetaljiOkoIgraca` napravi Folder `SenkaProba`.
3. Modele preimenuj u `Mlada` i `Obicna` i stavi u `SenkaProba`.
   SurfaceAppearance nije potreban (panel kopira onaj sa jele na mapi).
4. Play, F6, dugme **Split shadow row**: ispred igrača se postave Mlada 100/67/33, Obična 100/67/33 i Velika.
   Uporedi senke. Ništa se ne čuva posle Play-a.

Mapa se NE menja dok Nikola ne izabere procenat. Posle izbora: ista podela za L5 na mapi
(Faza5_JeleL5) i za kopije sa kostima N4 (da zamena ostane neprimetna).

Generator: /mnt/project-files/faza5_senka_jela/skripte/jela_senka.py (bpy 5.0.1, SEG=2, isti ulazi kao jela_lite.py).
