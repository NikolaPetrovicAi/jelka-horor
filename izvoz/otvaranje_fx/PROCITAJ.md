# Otvaranje jele (OtvaranjeFX) – uvoz u Studio

Predstava radi i bez ovoga (jela od blokova, Roblox čestice, bez zvuka). Posle uvoza dobija pravi izgled.
Kod: `src/ReplicatedStorage/TillDawn/OtvaranjeFX` i `src/StarterPlayer/StarterPlayerScripts/TillDawn/OtvaranjeFX`.

## 1. Modeli
Sve iz `fbx/` u Folder `ReplicatedStorage.TillDawn.OtvaranjeFX.Modeli`. Traže se **po imenu MeshPart-a** bilo gde ispod foldera;
razmera i pivot nisu bitni (kod postavlja tačnu veličinu i mesto iz `MereFX`). Imena delova ne menjati.

| Fajl | SurfaceAppearance |
|---|---|
| `Telo_*` (_Deblo, _Iglice), `Vrh_*` (bez _Svetlo), `Otv_Krhotine`, `Otv_Lampica_Grlo` | atlas `Mladice_Prosto`, već otpremljen: Color 116211232002607, Normal 103551453972381, Roughness 137701466776959, Metalness 94643591743023 |
| `Otv_Panj` | ista kao postojeći `Prica_Sekira_Panj_01` u Studiju (kopirati njegov SurfaceAppearance) |
| `Drvo_Silueta_Daleka_01` | ista kao postojeća silueta (`Silueta_Jela_*`), AlphaMode Transparency, DoubleSided |
| `*_Sjaj`, `*_Svetlo`, `Prsten_Nivo`, `Otv_Lampica_Staklo`, `Otv_Cistina` | bez teksture (kod stavlja Neon / Snow) |

Provera: ako su jele okrenute za 180° (lice Listener vrha gleda od kamere), okrenuti deo u FBX-u, ne u kodu.
Skinovi na karti: Model sa imenom = id skina u `Modeli.Skinovi` (klijent ne vidi ServerStorage). Bez njega se vidi vrh jele.

## 2. Slike
Otpremiti `teksture/*.png` kao Image i upisati id-jeve u `KonfigFX.TEKSTURE` (ključ = ime fajla), pa commit.

## 3. Zvuk
`zvuk/otvaranje_atlas.ogg` (31 s, sintetički, bez tuđih snimaka, pravi ga `alati/otvaranje_zvuk_atlas.py`) kao Audio,
id u `KonfigFX.ZVUK_ID`. Delovi fajla su već u `KonfigFX.REGIJE`.

## 4. Proba
Play, dugme "Test trees" (tema Otvaranje). Proći svih 7 retkosti, sve 3 vrste, "Open all", izlaz usred predstave i početak runde.
