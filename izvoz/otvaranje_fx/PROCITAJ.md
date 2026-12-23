# Otvaranje jele (OtvaranjeFX) – uvoz u Studio

Predstava radi i bez ovoga (jela od blokova, Roblox čestice, bez zvuka). Posle uvoza dobija pravi izgled.
Kod: `src/ReplicatedStorage/TillDawn/OtvaranjeFX` i `src/StarterPlayer/StarterPlayerScripts/TillDawn/OtvaranjeFX`.

## 1. Modeli
Sve iz `fbx/` u Folder `ReplicatedStorage.TillDawn.OtvaranjeFX.Modeli`. Traže se **po imenu MeshPart-a** bilo gde ispod foldera;
razmera i pivot nisu bitni (kod postavlja tačnu veličinu i mesto iz `MereFX`). Imena delova ne menjati.

| Fajl | SurfaceAppearance |
|---|---|
| `Otv_Krhotine`, `Otv_Lampica_Grlo` | atlas `Mladice_Prosto`, već otpremljen: Color 116211232002607, Normal 103551453972381, Roughness 137701466776959, Metalness 94643591743023 |
| `Otv_Panj` | svoje slike `teksture/Otv_Panj_{ColorMap,NormalMap,RoughnessMap}.png` (NE kopirati sa panja na mapi, UV je drugačiji). Otpremljeno 23.12.: 130992818050107, 136906933096684, 97221201478597 |
| `Drvo_Silueta_Daleka_01` | ista kao postojeća silueta (`Silueta_Jela_*`), AlphaMode Transparency, DoubleSided |
| `Otv_Nagrade` (80 delova: `Nag_<id>`, `Nag_<id>_Sjaj`, `Nag_<id>_Obris`) | `Nag_<id>`: atlas `Mladice_Prosto` (kao gore); `_Sjaj` i `_Obris` bez teksture (kod stavlja Neon). `_Obris` je okrenuta ljuska, NE uključivati DoubleSided |
| `Prsten_Nivo`, `Otv_Lampica_Staklo`, `Otv_Cistina` | bez teksture (kod stavlja Neon / Snow) |

Jele (Telo_*, Vrh_*) su v2 i NISU ovde: `izvoz/jele_runda_v2` -> `ReplicatedStorage.TillDawn.ModeliJela`; okret od 180° se čita iz atributa `Okret` na tom folderu.
UVEZENO 22.12. (mesto v230): Krhotine 87081213789378, Lampica 119740448331782, Panj 110816848835163, Cistina 136677283976688, Prsten_Nivo 127334096422685, Silueta 72182743846982.
`Otv_Nagrade.fbx` (28 nagrada, spisak u `nagrade.json`) UVEZENO 23.12.: 71672058880070 (mesto v250).
Skinovi: server pri pokretanju sam kopira modele iz `ServerStorage.TillDawn.Skinovi` u `OtvaranjeFX.Skinovi`. Bez modela nagrade izlazi vrh jele.

## 2. Slike
Otpremiti `teksture/*.png` kao Image i upisati id-jeve u `KonfigFX.TEKSTURE` (ključ = ime fajla), pa commit. Upisano 22.12. (`Cest_Grancica` je siva, boju daje biom). `Karta_*` se više ne koriste.

## 3. Zvuk
`zvuk/otvaranje_atlas.ogg` (31 s, sintetički, bez tuđih snimaka, pravi ga `alati/otvaranje_zvuk_atlas.py`) kao Audio,
id u `KonfigFX.ZVUK_ID` (upisano 22.12.). Delovi fajla su već u `KonfigFX.REGIJE`.

## 4. Proba
Play, dugme "Test trees" (tema Otvaranje). Proći svih 7 retkosti, sve 3 vrste, "Open all", izlaz usred predstave i početak runde.
