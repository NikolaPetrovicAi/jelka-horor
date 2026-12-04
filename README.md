# Jelka Horor – skripte (Rojo)

Ovde zive **sve skripte** igre. Rojo ih sinhronizuje u Roblox Studio.
Modeli, teren, svetlo i sve ostalo i dalje zive u mestu na Roblox-u
(„Jelka Horor – mapa”, placeId 139321987917514) i Rojo ih ne dira.

## Kako se radi svaki dan (Nikola)

1. Otvori Studio i mesto „Jelka Horor – mapa”.
2. Dvoklik na **`Pokreni Rojo.bat`** u ovom folderu. Ostavi prozor otvoren.
3. U Studiju: **Plugins → Rojo → Connect** (adresa `localhost`, port `34872`).
4. To je sve. Sta god niti posalju na GitHub, za ~15 sekundi stize u Studio.

Kad zavrsis: Disconnect u Rojo prozoru u Studiju, zatvori crni prozor.
Mesto i dalje cuvas normalno (Ctrl+S) – Rojo ne cuva mesto umesto tebe.

## Gde je sta

| Folder u `src/`                           | U Studiju                                  |
|-------------------------------------------|--------------------------------------------|
| `ReplicatedStorage/`                      | ReplicatedStorage                          |
| `ServerScriptService/`                    | ServerScriptService                        |
| `ServerStorage/`                          | ServerStorage                              |
| `StarterPlayer/StarterPlayerScripts/`     | StarterPlayer › StarterPlayerScripts       |
| `StarterPlayer/StarterCharacterScripts/`  | StarterPlayer › StarterCharacterScripts    |

Nastavak imena odredjuje vrstu skripte:
`Ime.server.luau` = Script, `Ime.client.luau` = LocalScript, `Ime.luau` = ModuleScript.

Svaki folder ima `init.meta.json` sa `ignoreUnknownInstances` – zato Rojo
**ne brise** modele i foldere koji postoje samo u Studiju (npr. `DetaljiOkoIgraca/Modeli`).

## Pravila
Pravila za rad vise niti su u [CLAUDE.md](CLAUDE.md).
