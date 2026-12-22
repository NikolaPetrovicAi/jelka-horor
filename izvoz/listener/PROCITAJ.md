# The Listener v2 – uvoz u Studio (nit L, skrivalica talas 1)

Izvor: projektni folder `till_dawn/T3_listener/v2/` (UPUTSTVO.md, blend, snimci). Izgled odobren 15.12.

## Fajlovi
- `Listener.fbx` – model sa kostima: `Listener_Telo` (telo, glava, uši) + `Listener_Plast` (plašt), 50 kostiju.
- `anim/Listener_<Ime>.fbx` – 11 animacija, 30 fps, u mestu.
- `teksture/Listener_{Telo,Plast}_{ColorMap,NormalMap,RoughnessMap}.png` (1024).

## Koraci
1. Avatar → Import 3D → `Listener.fbx` (Rig General, kosti ostaju). Model nazovi **`TheListener`** i stavi u
   **`ServerStorage.TillDawn.Cuvar`** (napravi foldere ako ne postoje).
2. SurfaceAppearance na oba MeshPart-a sa njegove 3 mape. `Listener_Plast`: DoubleSided = true.
3. U modelu mora biti `AnimationController` + `Animator` (dodaj ako ih uvoznik nije napravio).
   Skripta `TillDawn/Cuvar` model klonira čuvaru, zavari ga za koren lika i sama ga spusti na tlo.
4. Animation Editor (na kopiji modela u workspace-u) → Import → From FBX Animation → `anim/Listener_<Ime>.fbx`
   → Loop/Priority po tabeli → Publish. Id-jeve upiši u `src/ReplicatedStorage/TillDawn/Cuvar/KonfigCuvara.luau`
   (`K.ANIMACIJE.<Ime>.id = "rbxassetid://..."`) – to je commit u repou, ne izmena u Studiju.

| Animacija | Loop | Priority |
|---|---|---|
| Osluskivanje, Hod, Sunjanje, Trk, Nosenje, TrkSaJelom | da | Movement (Osluskivanje: Idle) |
| Hvatanje, OkretKaZvuku_Desno, OkretKaZvuku_Levo, PokrivaUsi, BekstvoOdSvetla | ne | Action |

5. Ako Listener u igri hoda unazad (FBX okrenut 180°): `K.OKRET_MODELA_STEPENI = 180` u KonfigCuvara.
