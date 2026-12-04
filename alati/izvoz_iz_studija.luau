-- Jednokratni alat: salje sve skripte iz Studija u src/ (preko alati/prijem_skripti.ps1).
-- Pokrece se u Studiju (Edit) dok prijem_skripti.ps1 radi.
local HttpService = game:GetService("HttpService")
local PORT = 34999
local servisi = { "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterPlayer" }

local function ekstenzija(s: LuaSourceContainer): string
	if s:IsA("LocalScript") then
		return ".client.luau"
	elseif s:IsA("Script") then
		if (s :: Script).RunContext == Enum.RunContext.Client then
			return ".client.luau"
		end
		return ".server.luau"
	end
	return ".luau"
end

local function posalji(putanja: string, telo: string)
	local r = HttpService:RequestAsync({
		Url = "http://localhost:" .. PORT .. "/f",
		Method = "POST",
		Headers = { ["X-Putanja"] = putanja, ["Content-Type"] = "text/plain; charset=utf-8" },
		Body = telo,
	})
	assert(r.Success, putanja .. ": " .. r.StatusCode)
end

local poslato, folderi = {}, {}
for _, ime in servisi do
	for _, s in game:GetService(ime):GetDescendants() do
		if s:IsA("LuaSourceContainer") then
			local delovi = {}
			local x: Instance? = s.Parent
			while x and x ~= game do
				table.insert(delovi, 1, x.Name)
				if x.Parent ~= game and x:IsA("Folder") then
					folderi[table.concat(delovi, "/")] = true
				end
				x = x.Parent
			end
			-- skripta sa decom-skriptama bi trazila init fajl; za sada ih nema
			local putanja = "src/" .. table.concat(delovi, "/") .. "/" .. s.Name .. ekstenzija(s)
			posalji(putanja, (s :: any).Source)
			table.insert(poslato, putanja)
		end
	end
end
for f in folderi do
	posalji("src/" .. f .. "/init.meta.json", '{ "ignoreUnknownInstances": true }\n')
end
HttpService:RequestAsync({ Url = "http://localhost:" .. PORT .. "/kraj", Method = "GET" })
return #poslato .. " skripti:\n" .. table.concat(poslato, "\n")
