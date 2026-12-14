--!strict
--[[
	SIGNAL  (ModuleScript "Signal" u ReplicatedStorage.TillDawn.Osnova)

	Mali signal za vezu između modula iste strane (server–server ili klijent–klijent).
	Ne ide preko mreže. Za mrežu koristi Remotes.

	local s = Signal.novi()
	local veza = s:Connect(function(a, b) ... end)
	s:Fire(a, b)          -- svaki slušalac u svom task.spawn (greška jednog ne ruši ostale)
	veza:Disconnect()
	s:Once(fn)            -- samo jednom
	s:Wait()              -- čeka sledeći Fire, vraća argumente
	s:DisconnectAll()
]]

export type Veza = { Connected: boolean, Disconnect: (self: Veza) -> () }
export type Signal = {
	Connect: (self: Signal, fn: (...any) -> ()) -> Veza,
	Once: (self: Signal, fn: (...any) -> ()) -> Veza,
	Wait: (self: Signal) -> ...any,
	Fire: (self: Signal, ...any) -> (),
	DisconnectAll: (self: Signal) -> (),
}

local Signal = {}

function Signal.novi(): Signal
	local slusaoci: { { fn: (...any) -> (), veza: Veza } } = {}
	local self = {} :: any

	local function napraviVezu(fn: (...any) -> (), jednom: boolean): Veza
		local veza = { Connected = true } :: any
		local unos = { fn = fn, veza = veza }
		function veza.Disconnect(v: Veza)
			if not v.Connected then
				return
			end
			v.Connected = false
			local i = table.find(slusaoci, unos)
			if i then
				table.remove(slusaoci, i)
			end
		end
		if jednom then
			unos.fn = function(...)
				veza:Disconnect()
				fn(...)
			end
		end
		table.insert(slusaoci, unos)
		return veza
	end

	function self.Connect(_: Signal, fn: (...any) -> ()): Veza
		return napraviVezu(fn, false)
	end
	function self.Once(_: Signal, fn: (...any) -> ()): Veza
		return napraviVezu(fn, true)
	end
	function self.Fire(_: Signal, ...: any)
		local kopija = table.clone(slusaoci)
		for _, u in kopija do
			if u.veza.Connected then
				task.spawn(u.fn, ...)
			end
		end
	end
	function self.Wait(s: Signal): ...any
		local co = coroutine.running()
		s:Once(function(...)
			task.spawn(co, ...)
		end)
		return coroutine.yield()
	end
	function self.DisconnectAll(_: Signal)
		for _, u in table.clone(slusaoci) do
			u.veza.Connected = false
		end
		table.clear(slusaoci)
	end
	return self :: Signal
end

return Signal
