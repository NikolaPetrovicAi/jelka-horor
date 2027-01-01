# Ukras na vrhu 4 jele (1.1.2027)
Sever: glava Listenera, Istok: fenjer, Jug: sekira (nova), Zapad: kaput. Boja sjaja = biom. Koji vrh ide gde: `MereFX.VRH`.
UVEZENO 1.1. (v373, Okret 180), id-jevi u asset_ids.json.
Prva tri vrha su već u Studiju (`ReplicatedStorage.TillDawn.ModeliJela`), nova je samo sekira.

1. Uvezi `Vrh_Axe.fbx` u `ServerStorage.Uvoz_JeleRunda` (Folder), imena delova ne menjati. Atlas je isti, nema novih tekstura.
2. Edit režim: pokreni `PodesiSekiru.luau`, pročitaj ispis, obriši `Uvoz_JeleRunda`.
3. 8 PNG slika otpremi kao Image: `UI_Jela_<Biom>` -> `UI/SlikeUI.luau`, `Jela_<Biom>` -> `Ranac/SlikeJela.luau`; id-jevi u `asset_ids.json`.
4. Sačuvaj mesto.

Skripte (Blender, bpy 5.3): `vrh4.py` (modeli), `slike.py` (render), `slozi.py` (sjaj i obris). Traže `jele_runda2.py` i `jele_v5.py` iz /mnt/project-files/till_dawn/runda_jele_v2/skripte.
