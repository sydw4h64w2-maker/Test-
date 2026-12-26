--!strict
local Config = require(script.Parent.Parent.Config)
local Voxel = require(script.Parent.Voxel)

local EggBuilder = {}

-- Breite jeder Voxel-Schicht von unten nach oben = Ei-Silhouette
local LAYERS = { 1.5, 2.05, 2.35, 2.4, 2.25, 1.95, 1.55, 1.05 }
local LAYER_HEIGHT = 0.44

-- Unterkante des Eis liegt auf y = 0
function EggBuilder.Build(eggId: string, scale: number?): Model
	local egg = Config.Eggs[eggId]
	local v = Voxel.new(eggId, scale)

	for index, width in LAYERS do
		local y = (index - 0.5) * LAYER_HEIGHT
		local band = index == 4
		local color = if band then egg.Pattern else egg.Base
		-- zwei gekreuzte Quader ergeben eine abgerundete Voxel-Schicht
		v:Box(Vector3.new(width, LAYER_HEIGHT, width * 0.66), Vector3.new(0, y, 0), color)
		v:Box(Vector3.new(width * 0.66, LAYER_HEIGHT, width), Vector3.new(0, y, 0), color)
	end

	-- Zickzack-Zähne über und unter dem Band + Punkte, auf allen vier Seiten
	for side = 0, 3 do
		local turn = CFrame.Angles(0, side * math.pi / 2, 0)
		local function face(x: number, layer: number, size: Vector3, color: Color3, neon: boolean)
			local depth = LAYERS[layer] / 2
			local position = turn * Vector3.new(x, (layer - 0.5) * LAYER_HEIGHT, -depth)
			v:Box(size, position, color, { Rotation = turn, Neon = neon })
		end
		for _, x in { -0.55, 0, 0.55 } do
			face(x, 4, Vector3.new(0.26, 0.26, 0.12), egg.Accent, egg.Neon)
		end
		face(-0.3, 5, Vector3.new(0.28, LAYER_HEIGHT, 0.1), egg.Pattern, false)
		face(0.3, 5, Vector3.new(0.28, LAYER_HEIGHT, 0.1), egg.Pattern, false)
		face(0, 3, Vector3.new(0.28, LAYER_HEIGHT, 0.1), egg.Pattern, false)
		face(0, 6, Vector3.new(0.3, 0.3, 0.1), egg.Accent, egg.Neon)
		face(if side % 2 == 0 then 0.3 else -0.3, 2, Vector3.new(0.3, 0.3, 0.1), egg.Accent, egg.Neon)
	end

	if egg.Neon then
		v:Sparkle(v.Root, egg.Base, 8)
		v:Glow(v.Root, egg.Base, 10, 1.5)
	end
	return v.Model
end

return EggBuilder
