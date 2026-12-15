# Till Dawn T2 v5: jele od tankih prostih oblika (15. 12. 2026, Nikola odobrio stil)

22 jele u crtanom stilu: lišće od tankih šiljatih iglica (bez studova), obris u boji retkosti (Roblox Highlight),
svaka vrsta ima prepoznatljiv detalj (šišarke, ledenice, paučina, sveće, duhovi, planeta...). Grudva i stablo imaju studove.
Snimci: `snimci/svih22_dan.jpg`, `snimci/svih22_noc.jpg`, `snimci/saksije.jpg`.

## Modeli
| Model | Ime u igri | Retkost | Visina | Trouglova | Delovi |
|---|---|---|---|---|---|
| `Jela_Blatnjava` | Muddy Fir | Common | 2.83 | 9936 | Deblo, Iglice, Sjaj |
| `Jela_Suva` | Withered Fir | Common | 2.77 | 5988 | Deblo, Iglice, Sjaj |
| `Jela_Snezna` | Snowcap Fir | Common | 2.85 | 10406 | Deblo, Iglice, Sjaj |
| `Jela_Sisarkasta` | Pinecone Fir | Uncommon | 4.04 | 15836 | Deblo, Iglice, Sjaj |
| `Jela_Ledena` | Frost Fir | Uncommon | 4.07 | 10994 | Deblo, Iglice, Sjaj |
| `Jela_Svetlucava` | Flicker Fir | Uncommon | 3.8 | 10610 | Deblo, Iglice, Sjaj, Svetlo |
| `Jela_Paucinasta` | Cobweb Fir | Uncommon | 3.8 | 12114 | Deblo, Iglice, Sjaj |
| `Jela_Slatkis` | Sugar Fir | Rare | 5.52 | 14738 | Deblo, Iglice, Sjaj, Svetlo |
| `Jela_Testera` | Sawtooth Fir | Rare | 4.77 | 13278 | Deblo, Iglice, Sjaj |
| `Jela_Kristalna` | Crystal Fir | Rare | 5.3 | 12639 | Deblo, Iglice, Sjaj, Svetlo |
| `Jela_Kostana` | Bone Fir | Rare | 4.88 | 14956 | Deblo, Iglice, Sjaj |
| `Jela_Gljivarka` | Glowcap Fir | Rare | 4.77 | 14620 | Deblo, Iglice, Sjaj, Svetlo |
| `Jela_Srebrna` | Silver Fir | Epic | 6.31 | 14492 | Deblo, Iglice, Sjaj |
| `Jela_Vostana` | Candle Fir | Epic | 6.56 | 14052 | Deblo, Iglice, Sjaj, Svetlo |
| `Jela_Ukleta` | Haunted Fir | Epic | 6.22 | 12514 | Deblo, Iglice, Sjaj, Svetlo |
| `Jela_Zlatna` | Golden Fir | Legendary | 7.67 | 16368 | Deblo, Iglice, Sjaj |
| `Jela_Aurora` | Aurora Fir | Legendary | 7.67 | 15212 | Deblo, Iglice, Sjaj, Svetlo |
| `Jela_Meseceva` | Moon Fir | Legendary | 8.66 | 16072 | Deblo, Iglice, Sjaj, Svetlo |
| `Jela_Senka` | Shadow Fir | Legendary | 7.67 | 14376 | Deblo, Iglice, Sjaj, Svetlo |
| `Jela_Galaksija` | Galaxy Fir | Mythic | 9.74 | 13292 | Deblo, Iglice, Sjaj, Svetlo |
| `Jela_Dijamantska` | Diamond Fir | Mythic | 9.64 | 13564 | Deblo, Iglice, Sjaj, Svetlo |
| `Jela_Prastara` | Elder Fir | Secret | 10.52 | 15950 | Deblo, Iglice, Sjaj, Svetlo |
| `Saksija_Obicna` | | | jedinična (grudva r=1) | 1000 | Saksija_Obicna |
| `Saksija_Bound` | | | jedinična (grudva r=1) | 744 | Saksija_Bound, Saksija_Bound_Sjaj |

Nijedan deo ne prelazi 20.000 trouglova. Svi podaci po vrsti: `jele_v5.json`.

## Delovi (MeshPart)
| Deo | Šta je | U Studiju |
|---|---|---|
| `_Deblo` | grudva, koren, stablo (**PrimaryPart**); kod Elder i lice | SurfaceAppearance `Mladice_Prosto_*` (4 slike), AlphaMode Overlay |
| `_Iglice` | grane od tankih iglica, sneg, ukrasi vrste | isti SurfaceAppearance |
| `_Sjaj` | svetle pukotine u grudvi, **boja retkosti** | Neon, Transparency 0.55 (T6 menja 0.55 / 0.92) |
| `_Svetlo` | svetli deo vrste (svici, pečurke, sveće, duhovi, aurora, srpovi, oči, zvezde, dijamanti...) | Neon, boja vrste |
| `Obris` (Highlight) | obris u boji retkosti | **ugašen** u šablonu; skripta jela u šumi pali ga na ~30 najbližih (Roblox limit 31) |

Atributi modela: `ObrisBoja` (Color3), `Lebdi` (Haunted), `ImeEn`.
Pivot: dno grudve na osi stabla (2 sićušna trougla 0.03 ispod dna, u igri su pod zemljom). `Ruke` Attachment na vrhu grudve.
Saksije: `saksija:ScaleTo(grudva_poluprecnik)`, jela na `pivot saksije + (0, 0.12 × grudva_poluprecnik, 0)`.

## Uvoz u Studio
1. Otpremi 4 slike iz `teksture/`: `Mladice_Prosto_ColorMap/NormalMap/RoughnessMap/MetalnessMap` (1024).
2. Uvezi 24 FBX iz `fbx/` (3D Importer, bez rig-a), yaw π kao i ranije. Jele u `ServerStorage.TillDawn.Jele` (stari v1 modeli istog imena se zamenjuju), saksije u `ServerStorage.TillDawn.Saksije`.
3. Upiši ID-jeve slika u `PodesiJele_v5_CommandBar.luau` (SLIKE) i pokreni u Command Bar-u. Ispisuje `OK <id>`.
4. Proba danju i noću, FPS na Xiaomiju.

## Skripte (Blender bpy, Python 3.11)
`skripte/atlas_v5.py <teksture_dir>`, `skripte/jele_v5.py -- <izlaz> [Vrsta…]`, `skripte/saksije_v5.py -- <izlaz>`, `skripte/render.py` (FS=jele_v5.json FST=2 VT=Standard).
