--!strict
-- Zufallswürfe. Liegt absichtlich nur auf dem Server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Formulas = require(ReplicatedStorage.Shared.Formulas)

local Loot = {}

local random = Random.new()

-- Zieht einen Eintrag. Gibt Id, die tatsächlich verwendete Wahrscheinlichkeit und den Wurf (0 bis 1, klein = selten) zurück.
function Loot.Roll(entries: any, luck: number, value: number?): (string, number, number)
	local chances = Formulas.Chances(entries, luck)
	-- seltene zuerst, damit winzige Chancen nicht in Rundungsfehlern verschwinden
	table.sort(chances, function(a, b)
		return a.Chance < b.Chance
	end)
	local roll = value or random:NextNumber()
	local sum = 0
	for _, entry in chances do
		sum += entry.Chance
		if roll < sum then
			return entry.Id, entry.Chance, roll
		end
	end
	local last = chances[#chances]
	return last.Id, last.Chance, roll
end

return Loot
