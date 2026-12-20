# Gradjevina_Lodge_01 (trg, 20.12.2026) — Lodge brvnara, bez enterijera. Nikola odobrio v1 20.12.

Kuća 22 × 16 + trem (dubina sa stepenicama ~21), sleme ~18,3, dimnjak ~20,6 studova. ~67,6k trouglova u 31 delu.
Izvor i skripte: projektni folder `till_dawn/trg/lodge/` (Blender u oblaku).

## Uvoz u Studio
1. Importer: `Gradjevina_Lodge_01.fbx` (jedan model, 31 MeshPart). Model nazovi **`Lodge`**.
2. Stavi ga u **`workspace.Mapa.Baza4x4.Zgrade`** umesto privremenog bloka `Lodge` (blok obriši ili premesti u ServerStorage).
3. Položaj: centar kuće (bez trema) na x = 38, z = −38, dno na tlo (kaldrma trga). **Trem i tabla THE LODGE gledaju ka jugu (+Z)**,
   dimnjak je na istočnoj strani (+X). FBX se zna uvesti okrenut 180°: proveri da je trem na jugu, inače okreni 180° oko Y.
4. Svi delovi: Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false (kolizija je posebno, korak 6).
5. SurfaceAppearance po delu (ime dela = `Gradjevina_Lodge_01__<Tekstura>` ili `..._<Tekstura>_1/_2/...`):
   ColorMap / NormalMap / RoughnessMap = `<Tekstura>_ColorMap.png` itd. UV je već u studovima, ništa se ne skalira.
   - `Sneg_Tanak*` i `Led*`: AlphaMode = **Transparency**, CastShadow = false.
   - Ostali: AlphaMode Overlay (podrazumevano).
   - Neon delovi (bez SurfaceAppearance), CastShadow = false:

| deo | Material | Color | Transparency |
|---|---|---|---|
| `__Prozor_Sjaj` | Neon | 255,178,96 | 0 |
| `__Plamen` | Neon | 255,140,40 | 0.35 |
| `__Plamen_Jezgro` | Neon | 255,236,170 | 0.05 |
| `__Plamen_Plavo` | Neon | 70,110,255 | 0.55 |
| `__Plamen_Zar` | Neon | 255,70,20 | 0 |
| `__Fitilj` | SmoothPlastic | 20,16,12 | 0 |

6. Kolizija: nevidljivi Part-ovi (Transparency 1, Anchored, CanCollide true) u modelu `Lodge`, folder `Kolizija`:
   zidovi kuće (kutija 21 × 11 × 15 na sredini), krov (dva nagnuta Part-a ili jedan klin), pod trema 12,8 × 1 × 4,5 ispred
   prednjeg zida, 2 stepenika, 4 stuba trema, dimnjak (2,8 × 9 × 3 + 1,8 × 12 × 1,9). Igrač mora moći da stane na trem i ispod table (visina 5).
7. Svetla (spisak.json, `svetla`, pozicije su Blender koordinate kuće: Blender X = Roblox X, Blender −Y = pravac trema, Blender Z = visina):
   PointLight u 2 fenjera, Color 255,170,90, Range 14, Brightness 1.3, Shadows false.
8. Dim: ParticleEmitter na vrhu dimnjaka (`dim_iz_dimnjaka_blender`): siv (150,150,155), Transparency 0.4 → 1, Size 2 → 7,
   Speed 3, Lifetime 6–9, Rate 3, SpreadAngle 10, blag vetar (Acceleration 1,0,0), LightInfluence 1.
