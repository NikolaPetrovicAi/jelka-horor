-- Testovi za KonfigFX / TokFX / MereFX (nit za animacije otvaranja). Pokreće ih testovi/pokreni_otvaranje_fx.py
local K = require("./KonfigFX")
local T = require("./TokFX")
local M = require("./MereFX")
local n, lose = 0, 0
local function ok(uslov, opis)
	n += 1
	if not uslov then
		lose += 1
		print("PAO: " .. opis)
	end
end
local prosli = 0
for i, r in K.RED do
	for _, brzo in { false, true } do
		local t = T.tok(r, brzo)
		local ime = r .. (if brzo then " brzo" else "")
		ok(#t.zvona >= 3 and t.zvona[1] > t.pukne and t.otkrij > t.zvona[#t.zvona] and t.karta > t.otkrij, ime .. ": pukne, zvoni, otkrije se, miruje")
		for j = 2, #t.zvona do ok(t.zvona[j] - t.zvona[j - 1] >= 0.28, ime .. ": razmak zvona") end
		ok(t.koraci[#t.koraci].nivo == i, ime .. ": lestvica stane na pravoj boji")
		for j = 1, #t.koraci do
			local kraj = if t.koraci[j + 1] then t.koraci[j + 1].od else t.tisinaOd
			if t.mrakOd and j == 6 then kraj = t.mrakOd end
			ok(kraj - t.koraci[j].od >= K.NAJKRACI_KORAK, `{ime}: boja {j} traje {kraj - t.koraci[j].od} s (najviše 3 promene u sekundi)`)
		end
		ok(t.pukne > t.tisinaOd and t.karta > t.pukne, ime .. ": redosled")
		-- iskren nagoveštaj: boja nikad ne ide naniže (osim mraka) ni preko prave
		local najvise = 0
		for x = 0, t.pukne, 0.01 do
			local b = T.boja(t, x)
			ok(b <= i and (b == 0 or b >= najvise), ime .. ": iskrena lestvica")
			najvise = math.max(najvise, b)
		end
		ok(najvise == i, ime .. ": prava boja se vidi")
		ok((t.mrakOd ~= nil) == (r == "Secret"), ime .. ": mrak samo Secret")
		if not brzo then
			ok(t.karta > prosli, ime .. ": ređe traje duže")
			prosli = t.karta
		end
	end
end
-- dok lestvica ne prođe pravu boju, sve retkosti izgledaju isto
local a, b = T.tok("Epic"), T.tok("Mythic")
for x = 0, a.koraci[4].od, 0.01 do ok(T.boja(a, x) == T.boja(b, x), "tempo ne odaje ishod") end

ok(T.brojLampica(1) == 16 and T.brojLampica(3) > T.brojLampica(2) and T.brojLampica(20) == 34, "broj lampica")
for _, br in { 1, 16, 21, 34 } do
	local l = T.izaberiLampice(34, br)
	ok(#l == br and l[1] == 1 and (br == 1 or l[br] == 34), "izbor lampica " .. br)
	for i = 2, br do ok(l[i] > l[i - 1], "lampice se ne ponavljaju") end
end
for _, biom in { "Sever", "Istok", "Jug", "Zapad" } do
	ok(#M.LAMPICE[biom] == 34, biom .. ": 34 mesta")
	for _, d in { "Deblo", "Iglice", "Sjaj" } do ok(M.KUTIJE[`Telo_{biom}_{d}`] ~= nil, biom .. " " .. d) end
	for _, k in K.KOMADI[biom] do ok(M.KUTIJE["Otv_" .. k] ~= nil, "komad " .. k) end
end
for _, k in K.KOMADI.svuda do ok(M.KUTIJE["Otv_" .. k] ~= nil, "komad " .. k) end
for i = 1, 36 do
	local k = T.komad(i, 36, 77)
	for t = 0, 6, 0.1 do
		local x, y, z, u = T.putanja(k, t, 3, 0.08)
		ok(y >= 0.08 - 1e-6 and x == x and z == z and u == u and math.abs(x) < 25 and math.abs(z) < 25, "komad ostaje na čistini")
	end
end
for t = 0, 5, 0.05 do ok(math.abs(T.sum(t, 3)) <= 1.0001, "šum -1..1") end
for t = -0.1, 4, 0.01 do ok(math.abs(T.trzaj(t)) <= 1.1, "trzaj -1..1") end; ok(T.trzaj(0) == 0 and math.abs(T.trzaj(1.2)) < 0.01, "trzaj se smiri")
for id in K.NAGRADA_SJAJ do ok(M.KUTIJE["Nag_" .. id] ~= nil and M.KUTIJE["Nag_" .. id .. "_Sjaj"] ~= nil and M.KUTIJE["Nag_" .. id .. "_Obris"] ~= nil, "model nagrade " .. id) end
local pr = -1
for t = 0, 4, 0.02 do local v = T.usporeno(t, 0.9); ok(v > pr and v <= t + 1e-9, "usporeno raste"); pr = v end
for ime, r in K.REGIJE do ok(r[2] > r[1] and r[2] < 31.5, "zvuk " .. ime) end
print(`{n - lose}/{n} prošlo`)
if lose > 0 then error("testovi nisu prošli") end
