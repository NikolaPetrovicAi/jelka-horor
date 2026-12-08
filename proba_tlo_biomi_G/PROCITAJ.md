Privremeni fajlovi za probu niti G (podela terena po biomima) u Studiju. NIJE deo igre (nisu u src/, ne spajati u main).
teksture/: 18 MaterialVariant-a (Color/Normal/Roughness + .json: BaseMaterial, StudsPerTile, MaterialPattern).
fbx/: 3 reda terena + Staze_G.fbx + pozicije.json (p, yaw, mat). Postavljanje: CFrame.new(p) * CFrame.Angles(0, math.pi + yaw, 0).
