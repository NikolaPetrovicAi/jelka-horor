-- Privremeno (Faza 1): u Play testu ukljuci noc i maglu. U uredjivanju ostaje dan bez magle.
-- Pravo svetlo i magla dolaze u Fazi 2/8; tada ovu skriptu brisemo.
local L = game:GetService("Lighting")
L.ClockTime = 0
L.FogStart = 20
L.FogEnd = 250
L.FogColor = Color3.fromRGB(18, 22, 32)
