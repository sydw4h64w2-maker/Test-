--!strict
-- Der Eiermarkt: eine Henne verkauft Eier aus Nestern, auf dem Dach thront das goldene Riesenei.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Creature = require(ReplicatedStorage.Shared.Builders.Creature)
local EggBuilder = require(ReplicatedStorage.Shared.Builders.EggBuilder)
local RodStand = require(script.Parent.RodStand)
local Scenery = require(script.Parent.Scenery)

local MarketStand = {}

local rgb, vec, cf = Color3.fromRGB, Vector3.new, CFrame.new
local WHITE, INK, GOLD = rgb(255, 250, 238), rgb(26, 22, 48), rgb(255, 200, 52)
local WOOD, PLANK, BARK, STRAW = rgb(164, 104, 58), rgb(200, 136, 80), rgb(98, 60, 36), rgb(240, 196, 92)
local PINK, PLUM, RED, LEAF = rgb(255, 96, 170), rgb(120, 52, 150), rgb(232, 60, 60), rgb(110, 200, 70)
local GHOST = { Ghost = true, Shadow = false }
local GLOW = { Ghost = true, Shadow = false, Neon = true }

-- Nester von links nach rechts: x, z, Höhe, Ei
local NESTS: { { any } } = {
	{ -12.6, -0.6, 3.2, "MeadowEgg" }, { -9.6, 2.6, 1.6, "CandyEgg" }, { -6.6, -0.6, 3.2, "SakuraRareEgg" },
	{ 6.6, -0.6, 3.2, "ReefEgg" }, { 9.6, 2.6, 1.6, "VolcanoRareEgg" }, { 12.6, -0.6, 3.2, "CosmosEgg" },
}

local parent: Instance? = nil
local eggs: { [string]: { Model: Model, At: CFrame, Scale: number } } = {}

-- Bis die feine Vorlage fertig ist, liegt ein schlichtes Ei im Nest (spart hunderte Teile)
local function plainEgg(id: string, at: CFrame): Model
	local egg = Config.Eggs[id]
	local model = Instance.new("Model")
	for index, layer in { { 1.5, 0.6 }, { 2, 0.8 }, { 1.8, 0.6 }, { 1.2, 0.5 } } do
		Scenery.Box(model, vec(layer[1], layer[2], layer[1]), at * cf(0, ({ 0.3, 0.95, 1.6, 2.1 })[index], 0), if index == 2 then egg.Pattern else egg.Base, GHOST)
	end
	return model
end

local function showEgg(id: string, at: CFrame, scale: number)
	local fine = Creature.IsFine(id)
	local model = if fine then EggBuilder.Build(id, scale) else plainEgg(id, at)
	model.Name = "MarketEgg"
	if fine then
		model:PivotTo(at)
	end
	model.Parent = parent
	eggs[id] = { Model = model, At = at, Scale = scale }
end

-- Tauscht ein grobes Ei gegen das feine, sobald seine Vorlage fertig ist
function MarketStand.Refresh(id: string)
	local egg = eggs[id]
	if egg then
		egg.Model:Destroy()
		showEgg(id, egg.At, egg.Scale)
	end
end

function MarketStand.Build(map: Instance)
	parent = map
	eggs = {}
	local origin = Config.Map.Stands.Market
	local model = Instance.new("Model")
	model.Name = "Market"
	local function put(size: Vector3, at: CFrame | Vector3, color: Color3, options: any?): Part
		local spot = if typeof(at) == "Vector3" then cf(at) else at
		return Scenery.Box(model, size, origin * spot, color, options)
	end
	-- Nest aus Stroh: zwei Kränze schräger Halme
	local function nest(at: CFrame, radius: number, thick: number)
		put(vec(radius * 1.7, thick, radius * 1.7), at * cf(0, thick * 0.4, 0), STRAW:Lerp(BARK, 0.3), GHOST)
		for index = 0, 9 do
			put(vec(radius * 0.8, thick * (0.9 + index % 2 * 0.4), thick), at * CFrame.Angles(0, index * math.pi / 5, 0) * cf(0, thick * 0.8, -radius) * CFrame.Angles(0.2, 0, (index % 3 - 1) * 0.16),
				if index % 3 == 0 then STRAW:Lerp(WHITE, 0.25) elseif index % 3 == 1 then STRAW else STRAW:Lerp(BARK, 0.2), GHOST)
		end
	end

	-- Boden
	put(vec(31, 0.5, 12), vec(0, 0.25, 0.5), BARK)
	for index = 0, 14 do
		put(vec(1.9, 0.2, 11.6), vec(-14 + index * 2, 0.55, 0.5), if index % 2 == 0 then PLANK else WOOD)
	end

	-- Rückwand, Markisen und Lichterkette je Seite
	for _, side in { -1, 1 } do
		for index = 0, 4 do
			put(vec(2.05, 11 - index % 2 * 0.5, 0.7), vec(side * (5.9 + index * 2.05), 5.8, -4), if index % 2 == 0 then PLUM else PLUM:Lerp(PINK, 0.3))
		end
		for _, y in { 4.2, 9.6 } do
			put(vec(10.6, 0.5, 0.4), vec(side * 10, y, -3.55), WOOD, GHOST)
		end
		for _, x in { 5, 15.2 } do
			put(vec(1, 13, 1), vec(side * x, 6.5, -3.6), BARK)
			put(vec(1, 11.6, 1), vec(side * x, 5.8, 3.4), BARK)
			put(vec(1.3, 0.7, 1.3), vec(side * x, 1, 3.4), WHITE, GHOST)
		end
		for index = 0, 5 do
			local stripe = if index % 2 == 0 then PINK else WHITE
			local x = side * (5.6 + index * 1.86)
			put(vec(1.86, 0.5, 8.6), cf(x, 12.5, 0) * CFrame.Angles(math.rad(12), 0, 0), stripe)
			put(vec(1.86, 1, 0.4), vec(x, 11.2, 4.3), stripe, GHOST)
			put(vec(1.1, 0.5, 0.4), vec(x, 10.5, 4.3), stripe, GHOST)
		end
		for index = 0, 6 do
			put(vec(0.45, 0.6, 0.45), vec(side * (5.6 + index * 1.5), 9.9 - math.sin(index / 6 * math.pi) * 0.8, 4.2), ({ GOLD, rgb(120, 230, 255), PINK })[index % 3 + 1], GLOW)
		end
		-- Körbe voller Eier und ein Blumenkasten davor
		for step = 0, 2 do
			put(vec(2.2 + step * 0.35, 0.6, 1.8 + step * 0.3), vec(side * 3.6, 0.95 + step * 0.55, 5.2), if step == 1 then PLANK else WOOD)
		end
		for index = 0, 4 do
			put(vec(0.8, 1, 0.8), cf(side * 3.6 - 0.9 + index * 0.45, 2.7 + index % 2 * 0.25, 5.2 + (index % 2 - 0.5) * 0.7) * CFrame.Angles(0, index, 0.15), ({ WHITE, rgb(130, 210, 255), GOLD, rgb(255, 160, 200), LEAF })[index + 1], GHOST)
		end
		put(vec(6.4, 1.1, 1.3), vec(side * 11.6, 1.1, 5.7), WOOD)
		for index = 0, 5 do
			put(vec(0.9, 0.7, 0.9), vec(side * 11.6 - 2.5 + index, 1.9, 5.7), LEAF, GHOST)
			put(vec(0.55, 0.55, 0.55), vec(side * 11.6 - 2.5 + index, 2.5, 5.7), ({ RED, GOLD, PINK })[index % 3 + 1], GHOST)
		end
	end

	-- Podeste mit Nestern
	for index, spot in NESTS do
		local x, z, height = spot[1], spot[2], spot[3]
		put(vec(2.9, height, 2.9), vec(x, 0.6 + height / 2, z), if index % 2 == 0 then WOOD else PLANK)
		put(vec(3.3, 0.45, 3.3), vec(x, height + 0.75, z), GOLD)
		nest(cf(x, height + 0.95, z), 1.25, 0.5)
		showEgg(spot[4], origin * cf(x, height + 1.35, z) * CFrame.Angles(0, math.pi, 0), 0.72)
	end

	-- Tresen
	put(vec(8.4, 3.2, 2.2), vec(0, 2.2, 3), WOOD)
	for index = 0, 4 do
		put(vec(1.5, 2.7, 0.3), vec(-3.3 + index * 1.65, 2.2, 4.2), if index % 2 == 0 then PINK else WHITE, GHOST)
	end
	put(vec(9, 0.5, 2.9), vec(0, 4, 3), PLANK)
	put(vec(1.7, 0.9, 1.1), vec(2.9, 4.7, 3), GOLD, GHOST) -- Kasse
	put(vec(1.2, 0.5, 0.2), vec(2.9, 4.8, 3.6), rgb(150, 255, 170), GLOW)

	-- Die Henne mit Schürze und Häubchen
	put(vec(3.6, 3.4, 3), vec(0, 4.2, 0), WHITE)
	put(vec(3, 4, 2.5), vec(0, 4.3, 0), WHITE)
	put(vec(2.4, 2, 0.3), vec(0, 4.6, 1.55), PINK, GHOST)
	for _, side in { -1, 1 } do
		put(vec(0.6, 2.3, 2.2), cf(side * 2, 4.6, 0.1) * CFrame.Angles(0, 0, side * 0.22), rgb(236, 230, 222))
		put(vec(0.5, 0.9, 1.4), cf(side * 2.3, 3.5, 0.2) * CFrame.Angles(0, 0, side * 0.3), rgb(222, 214, 206), GHOST)
		put(vec(0.36, 0.62, 0.12), vec(side * 0.62, 7.6, 1.22), INK, GHOST)
		put(vec(0.16, 0.2, 0.14), vec(side * 0.62 + 0.06, 7.76, 1.26), WHITE, GHOST)
		put(vec(0.5, 0.3, 0.1), vec(side * 0.95, 7.1, 1.2), rgb(255, 170, 170), GHOST)
	end
	put(vec(2.4, 2.4, 2.3), vec(0, 7.4, 0), WHITE)
	put(vec(0.9, 0.5, 0.9), vec(0, 7.1, 1.5), rgb(255, 168, 40), GHOST)
	put(vec(0.7, 0.3, 0.6), vec(0, 6.75, 1.4), rgb(230, 130, 24), GHOST)
	put(vec(0.5, 0.8, 0.4), vec(0, 6.3, 1.25), RED, GHOST)
	for step = 0, 2 do
		put(vec(0.5, 0.9 + step % 2 * 0.5, 0.7), vec(0, 9 + step % 2 * 0.2, 0.7 - step * 0.7), RED, GHOST)
	end

	-- Mitte: Rückwand, Dach und Schild
	put(vec(9.6, 9.5, 0.6), vec(0, 5.6, -4), PLUM:Lerp(INK, 0.35))
	put(vec(14.4, 4, 0.7), vec(0, 13.2, 4.6), BARK)
	local board = put(vec(13.6, 3.2, 0.9), vec(0, 13.2, 4.7), PINK:Lerp(RED, 0.25))
	RodStand.Text(board, Enum.NormalId.Back, "EIERMARKT", 0.86, 0.06, WHITE)
	put(vec(12, 0.6, 9), vec(0, 15, 0), PLANK)
	put(vec(12.6, 0.4, 9.6), vec(0, 15.4, 0), PINK)

	-- Goldenes Riesenei im Nest
	nest(cf(0, 15.5, 0), 3.6, 1.3)
	for index, layer in { { 4, 1 }, { 5.2, 1.2 }, { 5.8, 1.5 }, { 5.6, 1.4 }, { 4.8, 1.2 }, { 3.6, 1 }, { 2, 0.7 } } do
		local y = ({ 16.6, 17.7, 19, 20.4, 21.7, 22.8, 23.6 })[index]
		local tone = if index % 3 == 0 then rgb(255, 232, 130) else GOLD
		put(vec(layer[1], layer[2], layer[1] * 0.8), vec(0, y, 0), tone)
		put(vec(layer[1] * 0.8, layer[2], layer[1]), vec(0, y, 0), tone:Lerp(WHITE, 0.08))
	end
	for index = 0, 7 do
		local around = CFrame.Angles(0, index * math.pi / 4, 0)
		put(vec(0.9, 0.9, 0.3), cf(0, 19 + index % 2 * 1.4, 0) * around * cf(0, 0, -2.85) * CFrame.Angles(0, 0, math.pi / 4), if index % 2 == 0 then PINK else rgb(110, 225, 255), GLOW)
	end

	local counter = put(vec(1, 1, 1), vec(0, 4.6, 4), WHITE, { Transparency = 1, Ghost = true })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Öffnen"
	prompt.ObjectText = "Eiermarkt"
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Panel", "Market")
	prompt.Parent = counter
	model.Parent = map
end

return MarketStand
