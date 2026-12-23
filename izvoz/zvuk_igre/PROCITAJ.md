# Zvuk i muzika igre – uvoz u Studio

12 ogg fajlova, sve sintetički (bez tuđih snimaka), pravi ih `alati/zvuk_igre.py`. Melodija je Silent Night (Gruber, 1818, javno dobro).
Nikola odobrio 23.12.

1. Otpremiti svaki `.ogg` kao Audio (Studio MCP upload; folder ima Local file access).
2. Id-jeve upisati u `src/ReplicatedStorage/TillDawn/Zvuk/KonfigZvuka.luau` → `K.ID`, commit. Prazan id = taj zvuk ćuti.

| fajl | ključ u K.ID | | fajl | ključ |
| --- | --- | --- | --- | --- |
| suma_sever | Suma_Sever | | plac | Plac |
| suma_istok | Suma_Istok | | trg | Trg |
| suma_jug | Suma_Jug | | svitanje | Svitanje |
| suma_zapad | Suma_Zapad | | klik | Klik |
| runda1 / runda2 / runda3 | Runda1 / Runda2 / Runda3 | | udarci | Udarci |

`runda1/2/3` moraju ostati iste dužine (48 s, isti takt). `regije.txt` = granice u atlasu `udarci`, prepisane u `KonfigZvuka.REGIJE`
(test proverava da su iste). Test: `python3 testovi/pokreni_zvuk.py <luau>`.
