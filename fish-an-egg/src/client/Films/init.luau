--!strict
-- Die vierzehn Filme: je Welt einer, dazu goldene Eier, Boss-Pets und die zwei Shop-Eier. Aufbau eines Films: siehe Kit.Film.
local Kit = require(script.Kit)

local Films = { Kit = Kit }

local LIST: { [string]: (kit: Kit.Kit) -> Kit.Film } = {
	Meadow = require(script.Meadow), Sakura = require(script.Sakura), Desert = require(script.Desert),
	Candy = require(script.Candy), Snow = require(script.Snow), Reef = require(script.Reef),
	Mushroom = require(script.Mushroom), Crystal = require(script.Crystal), Golden = require(script.Golden),
	Volcano = require(script.Volcano), Cosmos = require(script.Cosmos), Boss = require(script.Boss),
	Pirate = require(script.Pirate), Lucky = require(script.Lucky),
}
Films.List = LIST

function Films.Play(name: string, kit: Kit.Kit): Kit.Film
	return (LIST[name] or LIST.Volcano)(kit)
end

return Films
