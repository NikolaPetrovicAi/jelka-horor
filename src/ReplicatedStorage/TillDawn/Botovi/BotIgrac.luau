--!strict
--[[
	BOT IGRAC  (ModuleScript "BotIgrac" u ReplicatedStorage.TillDawn.Botovi)

	Bot nije pravi Player. omotaj(model) vraća tabelu koja GLUMI Player, da Runda, Buka, Skrivanje i Cuvar rade
	isto za oba: Character, Parent, UserId (< 0), Name, DisplayName, GetAttribute, SetAttribute,
	GetAttributeChangedSignal, IsA, IsDescendantOf, CharacterAdded, CharacterRemoving.
	Atributi (TD_Uloga, TD_Stanje, TD_Cucanj ...) žive na modelu, pa ih vidi i klijent.
	Isti model uvek daje istu tabelu (sme kao ključ).

	  BotIgrac.omotaj(model) -> Player      BotIgrac.jeBot(v) -> boolean
	  BotIgrac.model(bot) -> Model?         (za slanje preko remote-a: tabela ne sme, model sme)
]]

local RS = game:GetService("ReplicatedStorage")
local Signal = require(RS:WaitForChild("TillDawn"):WaitForChild("Osnova"):WaitForChild("Signal"))

local M = {}

local poModelu: { [Model]: any } = setmetatable({}, { __mode = "kv" }) :: any
local meta = {}

local metode = {}
function metode.GetAttribute(self: any, ime: string): any
	return self._model:GetAttribute(ime)
end
function metode.SetAttribute(self: any, ime: string, v: any)
	self._model:SetAttribute(ime, v)
end
function metode.GetAttributeChangedSignal(self: any, ime: string): RBXScriptSignal
	return self._model:GetAttributeChangedSignal(ime)
end
function metode.IsA(_: any, klasa: string): boolean
	return klasa == "Player"
end
function metode.IsDescendantOf(self: any, roditelj: Instance): boolean
	return self._model:IsDescendantOf(roditelj)
end

function meta.__index(self: any, ime: string): any
	local model = rawget(self, "_model") :: Model
	if ime == "Character" then
		return if model.Parent then model else nil
	elseif ime == "Parent" then
		return model.Parent
	elseif ime == "UserId" then
		return model:GetAttribute("TD_BotId") or -1
	elseif ime == "Name" or ime == "DisplayName" then
		return model:GetAttribute("TD_BotIme") or model.Name
	end
	return (metode :: any)[ime]
end

function M.omotaj(model: Model): Player
	local b = poModelu[model]
	if not b then
		b = setmetatable({
			_model = model,
			CharacterAdded = Signal.novi(),
			CharacterRemoving = Signal.novi(),
		}, meta)
		poModelu[model] = b
	end
	return b
end

function M.jeBot(v: any): boolean
	return type(v) == "table" and getmetatable(v) == meta
end

function M.model(v: any): Model?
	return if M.jeBot(v) then rawget(v, "_model") else nil
end

return M
