--!strict
-- Die zwölf Filme: je Welt einer, einer für goldene Eier und einer für Boss-Pets. Aufbau eines Films: siehe Kit.Film.
local Kit = require(script.Kit)

local Films = { Kit = Kit }

local LIST: { [string]: (kit: Kit.Kit) -> Kit.Film } = {
	Meadow = require(script.Meadow), Sakura = require(script.Sakura), Desert = require(script.Desert),
	Candy = require(script.Candy), Snow = require(script.Snow), Reef = require(script.Reef),
	Mushroom = require(script.Mushroom), Crystal = require(script.Crystal), Golden = require(script.Golden),
	Volcano = require(script.Volcano), Cosmos = require(script.Cosmos), Boss = require(script.Boss),
}
Films.List = LIST

function Films.Play(name: string, kit: Kit.Kit): Kit.Film
	return (LIST[name] or LIST.Volcano)(kit)
end

return Films
