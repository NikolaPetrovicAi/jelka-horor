# Zvuk granja (šuškanje) – uvoz u Studio

`granje_atlas.ogg` (8 s, mono, sintetički, bez tuđih snimaka; pravi ga `alati/granje_zvuk_atlas.py`).
8 delova: 3 tiha (čučanj), 3 za hod, 2 za trk sa pucketanjem grančica. Granice su u `regije.txt`
i već upisane u `KonfigBuke.GRANJE_ZVUK_REGIJE`.

1. Otpremiti kao Audio (Studio MCP upload, folder ima Local file access).
2. Id upisati u `src/ReplicatedStorage/TillDawn/Buka/KonfigBuke.luau` → `K.GRANJE_ZVUK_ID = "rbxassetid://<id>"`, commit.
3. Proba: Play, prođi kroz mladu/običnu jelu; čuješ šuškanje, merač buke skoči i zatrese se.
