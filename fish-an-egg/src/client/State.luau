--!strict
-- Lokale, nur lesbare Kopie des eigenen Spielstands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)

local State = { Data = {} :: any }

local observers: { (changes: { [string]: any }) -> () } = {}

-- `callback` läuft sofort einmal und danach bei jeder Änderung
function State.Observe(callback: (changes: { [string]: any }) -> ())
	table.insert(observers, callback)
	callback(State.Data)
end

function State.Income(): number
	return Formulas.Income(State.Data, State.Data.Passes)
end

function State.Start()
	local queued = {}
	local ready = false
	local function apply(changes: any)
		for field, value in changes do
			State.Data[field] = value
		end
		for _, callback in observers do
			task.spawn(callback, changes)
		end
	end
	Net.Events.StateChanged.OnClientEvent:Connect(function(changes)
		if ready then
			apply(changes)
		else
			table.insert(queued, changes)
		end
	end)
	local snapshot = nil
	while not snapshot do
		queued = {}
		snapshot = Net.Functions.GetState:InvokeServer()
		if not snapshot then
			task.wait(0.5)
		end
	end
	State.Data = snapshot
	ready = true
	for _, changes in queued do
		apply(changes)
	end
end

return State
