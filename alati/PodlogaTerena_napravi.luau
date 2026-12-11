-- Alat (Studio, Edit, komandna linija / execute_luau): pravi mapu podloge za
-- ReplicatedStorage.DetaljiOkoIgraca.PodlogaTerena iz vidljivih mesheva workspace.Mapa.Teren.
-- Pokreni ponovo kad god se teren zameni. Traje ~6 min (640 delova); radi u pozadini,
-- napredak je u _G.PODLOGA_PROG ("GOTOVO ..." kad završi). Posle toga sačuvaj mesto.
--
-- Svaki MeshPart sa atributom G_Mat se rasterizuje na mrežu 2x2 studa; u ćeliji ostaje
-- materijal najvišeg dela (kamen na snegu pobeđuje sneg). Podaci idu u PodlogaTerena.Podaci
-- (StringValue Redovi_NN, atribut PrviRed): red po red, run-length "slovo materijala + dužina",
-- slovo = string.char(65 + indeks), indeks 0 = nema terena. Redosled imena je atribut
-- Materijali na modulu (postojeća imena zadržavaju indeks, nova idu na kraj) i u
-- src/ReplicatedStorage/DetaljiOkoIgraca/PodlogaTerena/init.meta.json: ako se spisak promeni,
-- prepiši ga i tamo, inače Rojo vrati stari.
-- Podaci nisu u repou (init.meta.json: ignoreUnknownInstances): generisan sadržaj mesta, kao i teren.

_G.PODLOGA_PROG = "start"
task.spawn(function()
	local AS = game:GetService("AssetService")
	local modul = game.ReplicatedStorage.DetaljiOkoIgraca:WaitForChild("PodlogaTerena")
	local C, O, N = 2, -1660, 1660
	local top = buffer.create(N * N * 4)
	local mat = buffer.create(N * N)
	for i = 0, N * N - 1 do
		buffer.writef32(top, i * 4, -1e6)
	end

	local names, idx = {}, {}
	local stara = modul:GetAttribute("Materijali")
	if stara and stara ~= "" then
		for _, ime in ipairs(string.split(stara, ",")) do
			names[#names + 1] = ime
			idx[ime] = #names
		end
	end
	local parts = {}
	for _, d in workspace.Mapa.Teren:GetDescendants() do
		local m = d:GetAttribute("G_Mat")
		if m and d:IsA("MeshPart") then
			if not idx[m] then
				names[#names + 1] = m
				idx[m] = #names
			end
			parts[#parts + 1] = d
		end
	end
	assert(#names < 26, "previše materijala za jedno slovo")

	local t0 = os.clock()
	local fails = {}
	for pi, p in parts do
		local ok, em = pcall(function()
			return AS:CreateEditableMeshAsync(Content.fromUri(p.MeshId))
		end)
		if not ok then
			fails[#fails + 1] = p.Name
		else
			local sc = p.Size / p.MeshSize
			local cf = p.CFrame
			local mi = idx[p:GetAttribute("G_Mat")]
			local W = {}
			for _, v in em:GetVertices() do
				W[v] = cf:PointToWorldSpace(em:GetPosition(v) * sc)
			end
			for _, f in em:GetFaces() do
				local vv = em:GetFaceVertices(f)
				local a, b, c = W[vv[1]], W[vv[2]], W[vv[3]]
				local ax, az, bx, bz, cx, cz = a.X, a.Z, b.X, b.Z, c.X, c.Z
				local den = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
				if math.abs(den) > 1e-6 then
					local i0 = math.max(0, math.ceil((math.min(ax, bx, cx) - O) / C - 0.5))
					local i1 = math.min(N - 1, math.floor((math.max(ax, bx, cx) - O) / C - 0.5))
					local j0 = math.max(0, math.ceil((math.min(az, bz, cz) - O) / C - 0.5))
					local j1 = math.min(N - 1, math.floor((math.max(az, bz, cz) - O) / C - 0.5))
					for j = j0, j1 do
						local z = O + (j + 0.5) * C
						for i = i0, i1 do
							local x = O + (i + 0.5) * C
							local l1 = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / den
							local l2 = ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / den
							local l3 = 1 - l1 - l2
							if l1 >= -1e-4 and l2 >= -1e-4 and l3 >= -1e-4 then
								local y = l1 * a.Y + l2 * b.Y + l3 * c.Y
								local k = j * N + i
								if y > buffer.readf32(top, k * 4) then
									buffer.writef32(top, k * 4, y)
									buffer.writeu8(mat, k, mi)
								end
							end
						end
					end
				end
			end
			em:Destroy()
		end
		_G.PODLOGA_PROG = string.format("%d/%d %.0fs", pi, #parts, os.clock() - t0)
		task.wait()
	end

	-- run-length po redovima
	local rows = {}
	for j = 0, N - 1 do
		local t = {}
		local base = j * N
		local cur, len = buffer.readu8(mat, base), 1
		for i = 1, N - 1 do
			local m = buffer.readu8(mat, base + i)
			if m == cur then
				len += 1
			else
				t[#t + 1] = string.char(65 + cur) .. len
				cur, len = m, 1
			end
		end
		t[#t + 1] = string.char(65 + cur) .. len
		rows[j + 1] = table.concat(t)
	end

	local stari = modul:FindFirstChild("Podaci")
	if stari then
		stari:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Podaci"
	local start, buf, len, n = 0, {}, 0, 0
	local function flush(kraj)
		n += 1
		local s = Instance.new("StringValue")
		s.Name = string.format("Redovi_%02d", n)
		s.Value = table.concat(buf, "\n")
		s:SetAttribute("PrviRed", start)
		s.Parent = f
		buf, len, start = {}, 0, kraj
	end
	for j = 1, #rows do
		buf[#buf + 1] = rows[j]
		len += #rows[j] + 1
		if len > 90000 then
			flush(j)
		end
	end
	if #buf > 0 then
		flush(#rows)
	end
	modul:SetAttribute("Celija", C)
	modul:SetAttribute("Pocetak", O)
	modul:SetAttribute("N", N)
	modul:SetAttribute("Materijali", table.concat(names, ","))
	f.Parent = modul
	_G.PODLOGA_PROG = string.format("GOTOVO %.0fs, greške %d %s | Materijali=%s",
		os.clock() - t0, #fails, table.concat(fails, ","), table.concat(names, ","))
end)
return "pokrenuto, prati _G.PODLOGA_PROG"
