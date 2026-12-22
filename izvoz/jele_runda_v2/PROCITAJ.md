# Jele iz runde v2 – uvoz u Studio

Nikola odobrio izgled 22. 12. 2026. Zamenjuje `Telo_*` i `Vrh_*` (v1) iz `izvoz/otvaranje_fx`. Uvezeno u Studio 22. 12. (verzija mesta 232), `Okret = 180`, id-jevi u `asset_ids.json`. Izgled u Studiju još nije viđen okom (snimanje ekrana ističe).

## Delovi
| FBX | MeshPart-ovi |
|---|---|
| `Telo_Sever`, `Telo_Istok`, `Telo_Jug`, `Telo_Zapad` | `_Deblo`, `_Iglice`, `_Sjaj` |
| `Vrh_Seeker`, `Vrh_Listener`, `Vrh_Wardrobe` | `Vrh_X`, `Vrh_X_Sjaj` |
| `Prsten_Nivo` | `Prsten_Nivo` (isti kao v1) |

Telo = biom, vrh = vrsta. Oko 10–11 hiljada trouglova po jeli. Nema novih slika: atlas `Mladice_Prosto` je već otpremljen.
Svi `_Sjaj` delovi i prsten: Neon u boji vrste. Seeker 255,190,30; Listener 255,28,40; Wardrobe 20,225,255.

## Koraci
1. Uvezi 8 FBX-ova iz `fbx/` u `ServerStorage.Uvoz_JeleRunda`. Imena delova ne menjati.
2. Pokreni `PodesiJele_v2.luau` u Edit režimu. Delovi prelaze u `ReplicatedStorage.TillDawn.ModeliJela` (klijent ne vidi ServerStorage).
3. Pročitaj ispis. Ako piše `Okret = 180`, uvoz je okrenuo mreže, pa svaki deo ide na `osnova * CFrame.new(centar) * CFrame.Angles(0, math.pi, 0)`. Isti broj je u atributu `Okret` na folderu.
4. Za snimak postavi `PRIKAZ` na slobodno mesto i pokreni ponovo. Pre čuvanja obriši `workspace.Proba_Jele_v2`.
5. Kad je sve dobro, obriši prazan `ServerStorage.Uvoz_JeleRunda` i sačuvaj mesto.

Mere (centar, veličina) i mesto vrha po biomu su u skripti. Nivo N: `ScaleTo(1 + 0.15 * (N - 1))` i N − 1 prstenova.
Highlight samo na upaljenim jelama, nikad ugašen u šablonu (troši mesto od 255). PointLight samo na jelama blizu igrača, bez senki.
