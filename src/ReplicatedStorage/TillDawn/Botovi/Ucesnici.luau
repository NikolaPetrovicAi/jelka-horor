--!strict
--[[
	UCESNICI  (ModuleScript "Ucesnici" u ReplicatedStorage.TillDawn.Botovi) – klijent i server

	Pravi igrači + botovi na jednom mestu. Bot je tabela koja glumi Player (BotIgrac).
	Ko obrađuje sve u rundi zove Ucesnici.svi() umesto Players:GetPlayers().

	  Ucesnici.svi() -> { Player }            pravi igrači, pa botovi
	  Ucesnici.botovi() -> { Player }
	  Ucesnici.jeBot(p) -> boolean            bot nema profil, plac ni ekran
	  Ucesnici.odVrednosti(v) -> Player?      Player, ili model bota (iz remote-a) -> bot
	  Ucesnici.zaSlanje(p) -> Instance        obrnuto: šta se šalje preko remote-a
	  Ucesnici.poId(userId) -> Player?
	  Signali: Ucesnici.BotDodat(bot), Ucesnici.BotUklonjen(bot)
	  Ucesnici.pratiBotove(fn(bot))           fn za postojeće i sve nove
	Na klijentu bot nestane i vrati se kad ga streaming izbaci i ponovo učita.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local TD = RS:WaitForChild("TillDawn")
local Signal = require(TD:WaitForChild("Osnova"):WaitForChild("Signal"))
local BotIgrac = require(script.Parent:WaitForChild("BotIgrac"))
local K = require(script.Parent:WaitForChild("KonfigBota"))

local M = {}
M.BotDodat = Signal.novi()
M.BotUklonjen = Signal.novi()

local lista: { Player } = {}

local function dodaj(inst: Instance)
	if not inst:IsA("Model") or not inst:IsDescendantOf(workspace) then
		return
	end
	local b = BotIgrac.omotaj(inst)
	if not table.find(lista, b) then
		table.insert(lista, b)
		M.BotDodat:Fire(b)
	end
end

local function ukloni(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local b = BotIgrac.omotaj(inst)
	local i = table.find(lista, b)
	if i then
		table.remove(lista, i)
		M.BotUklonjen:Fire(b)
	end
end

-- server ih zove odmah kad napravi ili obriše bota (signali oznake mogu da kasne)
M.prijavi = dodaj
M.odjavi = ukloni

CollectionService:GetInstanceAddedSignal(K.OZNAKA):Connect(dodaj)
CollectionService:GetInstanceRemovedSignal(K.OZNAKA):Connect(ukloni)
for _, inst in CollectionService:GetTagged(K.OZNAKA) do
	dodaj(inst)
end

function M.botovi(): { Player }
	return table.clone(lista)
end

function M.svi(): { Player }
	local t = Players:GetPlayers()
	for _, b in lista do
		table.insert(t, b)
	end
	return t
end

M.jeBot = BotIgrac.jeBot

function M.odVrednosti(v: any): Player?
	if BotIgrac.jeBot(v) then
		return v
	end
	if typeof(v) ~= "Instance" then
		return nil
	end
	local inst = v :: Instance
	if inst:IsA("Player") then
		return if inst.Parent then inst else nil
	end
	if inst:IsA("Model") and CollectionService:HasTag(inst, K.OZNAKA) and inst:IsDescendantOf(workspace) then
		return BotIgrac.omotaj(inst)
	end
	return nil
end

function M.zaSlanje(p: Player): Instance
	return BotIgrac.model(p) or p
end

function M.poId(userId: number): Player?
	if userId < 0 then
		for _, b in lista do
			if b.UserId == userId then
				return b
			end
		end
	end
	return Players:GetPlayerByUserId(userId)
end

function M.pratiBotove(fn: (Player) -> ())
	M.BotDodat:Connect(fn)
	for _, b in table.clone(lista) do
		task.spawn(fn, b)
	end
end

return M
