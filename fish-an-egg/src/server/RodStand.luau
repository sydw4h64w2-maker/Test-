--!strict
-- Der Angelstand: Boot als Tresen, Riesenfisch auf dem Dach, alle Angeln zum Anschauen auf Podesten.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local TextFont = require(ReplicatedStorage.Shared.TextFont)
local Scenery = require(script.Parent.Scenery)

-- At = Oberkante des Podests, dort steht das untere Ende der Angel
export type Display = { At: CFrame, Scale: number }

local RodStand = {}

local rgb = Color3.fromRGB
local vec = Vector3.new
local cf = CFrame.new
local WHITE, INK, GOLD = rgb(255, 250, 238), rgb(26, 22, 48), rgb(255, 200, 52)
local WOOD, PLANK, BARK = rgb(150, 92, 50), rgb(188, 124, 70), rgb(92, 56, 34)
local SEA, DEEP, RED = rgb(36, 176, 190), rgb(22, 104, 140), rgb(232, 66, 56)
local GHOST = { Ghost = true, Shadow = false }
local GLOW = { Ghost = true, Shadow = false, Neon = true }

-- Podeste je Seite von innen nach aussen: x, z, Höhe. Hinten höher als vorn.
local SPOTS = { { 6.4, -1.4, 2.8 }, { 8.2, 2.6, 1.2 }, { 10, -1.4, 2.8 }, { 11.9, 2.6, 1.2 }, { 13.6, -1.4, 2.8 } }

function RodStand.Text(board: BasePart, face: Enum.NormalId, words: string, height: number, y: number, color: Color3)
	local gui: Instance? = board:FindFirstChildOfClass("SurfaceGui")
	if not gui then
		local surface = Instance.new("SurfaceGui")
		surface.Face = face
		surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		surface.PixelsPerStud = 60
		surface.Parent = board
		gui = surface
	end
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.92, height)
	label.Position = UDim2.fromScale(0.04, y)
	label.BackgroundTransparency = 1
	label.FontFace = TextFont
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = words
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = INK
	stroke.Parent = label
	label.Parent = gui
end

local function prompt(parent: BasePart, action: string, title: string, distance: number, item: string?)
	local result = Instance.new("ProximityPrompt")
	result.ActionText = action
	result.ObjectText = title
	result.MaxActivationDistance = distance
	result.RequiresLineOfSight = false
	result:SetAttribute("Panel", "Angeln")
	if item then
		result:SetAttribute("Item", item)
	end
	result.Parent = parent
end

function RodStand.Build(parent: Instance, origin: CFrame): { [string]: Display }
	local model = Instance.new("Model")
	model.Name = "Rods"
	local displays: { [string]: Display } = {}
	-- alles wird mit Blick nach +Z beschrieben und gleich an den Platz gesetzt
	local function put(size: Vector3, at: CFrame | Vector3, color: Color3, options: any?): Part
		local spot = if typeof(at) == "Vector3" then cf(at) else at
		return Scenery.Box(model, size, origin * spot, color, options)
	end

	-- Steg als Boden
	put(vec(31, 0.5, 11), vec(0, 0.25, 0.5), BARK)
	for index = 0, 14 do
		put(vec(1.9, 0.2, 10.6), vec(-14 + index * 2, 0.55, 0.5), if index % 2 == 0 then PLANK else WOOD)
	end
	for _, x in { -15.2, -5, 5, 15.2 } do -- Poller mit Tau
		put(vec(1.2, 2.2, 1.2), vec(x, 1.1, 6.1), BARK)
		put(vec(1.5, 0.4, 1.5), vec(x, 1.5, 6.1), WHITE, GHOST)
		put(vec(1.4, 0.5, 1.4), vec(x, 2.4, 6.1), GOLD, GHOST)
	end

	-- Rückwand aus Schiffsplanken, darüber je Seite ein Sonnensegel
	for _, side in { -1, 1 } do
		for index = 0, 4 do
			put(vec(2.05, 11.4 - index % 2 * 0.5, 0.7), vec(side * (5.9 + index * 2.05), 6, -4), if index % 2 == 0 then DEEP else SEA:Lerp(DEEP, 0.55))
		end
		for _, y in { 3.6, 9.8 } do
			put(vec(10.6, 0.5, 0.4), vec(side * 10, y, -3.55), WOOD, GHOST)
		end
		for _, x in { 5, 15.2 } do
			put(vec(0.9, 13, 0.9), vec(side * x, 6.5, -3.6), BARK)
		end
		for index = 0, 5 do
			local stripe = if index % 2 == 0 then SEA else WHITE
			local x = side * (5.6 + index * 1.86)
			put(vec(1.86, 0.45, 5), cf(x, 12.6, -1.6) * CFrame.Angles(math.rad(14), 0, 0), stripe)
			put(vec(1.86, 0.9, 0.35), vec(x, 11.7, 0.85), stripe, GHOST)
			put(vec(1.1, 0.5, 0.35), vec(x, 11.1, 0.85), stripe, GHOST)
		end
		-- Lichterkette unter dem Segel
		for index = 0, 6 do
			put(vec(0.4, 0.5, 0.4), vec(side * (5.4 + index * 1.55), 10.75 - math.sin(index / 6 * math.pi) * 0.7, 0.9), if index % 2 == 0 then GOLD else rgb(255, 140, 90), GLOW)
		end
		-- Rettungsring an der Aussenseite
		for step = 0, 11 do
			local around = CFrame.Angles(0, 0, step * math.pi / 6)
			put(vec(0.75, 0.62, 0.5), cf(side * 15.2, 8.6, -2.95) * around * cf(0, 1.15, 0), if step % 3 == 0 then RED else WHITE, GHOST)
		end
	end

	-- Podeste mit allen Angeln in Kauf-Reihenfolge, links nach rechts
	for index, rod in Config.Rods do
		local left = index <= #SPOTS
		local spot = SPOTS[if left then #SPOTS + 1 - index else index - #SPOTS]
		local x, z, height = (if left then -1 else 1) * spot[1], spot[2], spot[3]
		local color = Config.Rarities[rod.Rarity].Color
		put(vec(2.7, height, 2.7), vec(x, 0.6 + height / 2, z), WOOD)
		for _, edge in { -1.2, 1.2 } do
			put(vec(0.45, height, 2.85), vec(x + edge, 0.6 + height / 2, z), BARK, GHOST)
		end
		put(vec(3, 0.4, 3), vec(x, height + 0.75, z), color)
		put(vec(2.2, 0.15, 2.2), vec(x, height + 1, z), color:Lerp(WHITE, 0.45), GLOW)
		local tag = put(vec(2.9, 1.15, 0.25), cf(x, 0.6 + height * 0.52, z + 1.55) * CFrame.Angles(math.rad(-8), 0, 0), INK, GHOST)
		RodStand.Text(tag, Enum.NormalId.Back, rod.Name, 0.46, 0.04, WHITE)
		RodStand.Text(tag, Enum.NormalId.Back, if rod.Price == 0 then "Gratis" else Format.Money(rod.Price), 0.46, 0.5, rgb(158, 255, 84))
		prompt(tag, "Ansehen", rod.Name, 6, rod.Id)
		local scale = if rod.Id == "Solaris" then 0.6 else 0.78 -- breite Flügel
		displays[rod.Id] = { At = origin * cf(x, height + 1.1, z), Scale = scale }
	end

	-- Ruderboot als Tresen
	for step = 0, 4 do
		local width = 7 + step * 0.62
		local shade = if step == 4 then PLANK elseif step >= 2 then RED else WHITE
		put(vec(width, 0.75, 2.5 + step * 0.22), vec(0, 0.95 + step * 0.72, 3), shade)
		for _, side in { -1, 1 } do -- spitzer Bug und Heck
			put(vec(1.1, 0.75, 1.5 + step * 0.15), vec(side * (width / 2 + 0.4), 1.05 + step * 0.74, 3), shade)
		end
	end
	for _, side in { -1, 1 } do
		put(vec(0.35, 0.35, 6.5), cf(side * 3.3, 4.6, 3.4) * CFrame.Angles(0.35, side * 0.5, 0), PLANK, GHOST)
		-- Köderdosen und Eier auf dem Tresen
		put(vec(0.9, 0.9, 0.9), vec(side * 2.3, 4.65, 2.7), if side == 1 then GOLD else SEA, GHOST)
		put(vec(0.7, 1, 0.7), vec(side * 1.45, 4.7, 3.1), if side == 1 then rgb(255, 150, 190) else rgb(140, 220, 90), GHOST)
		put(vec(0.45, 0.3, 0.45), vec(side * 1.45, 5.3, 3.1), WHITE, GHOST)
	end
	-- Fischer mit gelbem Regenmantel, Hut und Bart
	local coat = rgb(255, 196, 36)
	put(vec(2.7, 3.4, 1.7), vec(0, 4, 0), coat)
	put(vec(0.3, 3.2, 0.2), vec(0, 4, 0.92), coat:Lerp(INK, 0.35), GHOST)
	for _, side in { -1, 1 } do
		put(vec(0.9, 2.6, 1), cf(side * 1.75, 4.3, 0.5) * CFrame.Angles(math.rad(-38), 0, side * 0.14), coat)
		put(vec(0.8, 0.8, 0.8), vec(side * 1.85, 3.6, 1.55), rgb(255, 206, 164), GHOST)
		put(vec(0.3, 0.45, 0.1), vec(side * 0.5, 6.9, 1.05), INK, GHOST)
	end
	put(vec(2.1, 2.1, 2), vec(0, 6.7, 0), rgb(255, 206, 164))
	put(vec(2.3, 1.1, 0.7), vec(0, 5.95, 0.85), WHITE, GHOST)
	put(vec(1.4, 0.6, 0.6), vec(0, 5.3, 0.8), WHITE, GHOST)
	put(vec(0.5, 0.45, 0.4), vec(0, 6.55, 1.15), rgb(240, 160, 130), GHOST)
	put(vec(3.6, 0.4, 3.6), vec(0, 7.75, 0), coat, GHOST)
	put(vec(2.3, 1, 2.3), vec(0, 8.3, 0), coat)
	put(vec(2.4, 0.35, 2.4), vec(0, 8, 0), RED, GHOST)

	-- Mittelteil: Masten, Namensschild und Dach
	for _, side in { -1, 1 } do
		put(vec(1, 13.4, 1), vec(side * 4.7, 6.7, 1.2), BARK)
		put(vec(1.1, 1.5, 1.1), vec(side * 4.7, 8.6, 2.2), rgb(255, 214, 110), GLOW)
		put(vec(1.5, 0.35, 1.5), vec(side * 4.7, 9.5, 2.2), INK, GHOST)
	end
	put(vec(9.6, 9.5, 0.6), vec(0, 5.6, -4), DEEP:Lerp(INK, 0.35))
	put(vec(13.2, 3.9, 0.7), vec(0, 12.2, 1.9), BARK)
	local board = put(vec(12.4, 3.1, 0.9), vec(0, 12.2, 2), RED)
	RodStand.Text(board, Enum.NormalId.Back, "ANGELN", 0.86, 0.06, WHITE)
	put(vec(12, 0.6, 7), vec(0, 14.2, -0.8), PLANK)
	put(vec(12.6, 0.4, 7.6), vec(0, 14.6, -0.8), SEA)

	-- Riesenfisch: Scheiben entlang der X-Achse, Maul rechts mit Ei
	local fish = cf(-0.6, 18.8, -0.6) * CFrame.Angles(0, math.rad(-14), math.rad(5))
	local slices = { { 1.6, 1.2 }, { 3, 2 }, { 4.6, 2.9 }, { 5.8, 3.6 }, { 6.4, 4 }, { 6.4, 4.1 }, { 5.9, 3.9 }, { 5, 3.4 }, { 3.8, 2.8 } }
	for index, slice in slices do
		local x, tall, deep = -5.4 + index * 1.25, slice[1], slice[2]
		local top = if index % 3 == 0 then rgb(255, 214, 70) else rgb(255, 132, 40)
		put(vec(1.3, tall * 0.62, deep), fish * cf(x, tall * 0.19, 0), top)
		put(vec(1.3, tall * 0.4, deep * 0.92), fish * cf(x, -tall * 0.31, 0), WHITE)
		put(vec(1.3, 0.35, deep * 0.6), fish * cf(x, tall * 0.5 + 0.1, 0), top:Lerp(RED, 0.4), GHOST)
	end
	for _, side in { -1, 1 } do
		put(vec(1.6, 1.7, 0.4), fish * cf(4.4, 1, side * 1.85), WHITE, GHOST) -- Augen
		put(vec(0.9, 1.1, 0.3), fish * cf(4.7, 1, side * 2.02), INK, GHOST)
		put(vec(0.35, 0.4, 0.2), fish * cf(4.9, 1.3, side * 2.14), WHITE, GHOST)
		for step = 0, 2 do -- Seitenflossen
			put(vec(1.7 - step * 0.35, 0.4, 1.3), fish * cf(0.6 - step * 0.6, -0.9 - step * 0.45, side * (2.3 + step * 0.8)) * CFrame.Angles(side * 0.45, 0, 0), rgb(255, 214, 70), GHOST)
		end
		for step = 0, 3 do -- Schwanz
			put(vec(1.1, 1.5 + step * 0.35, 0.7), fish * cf(-5 - step * 0.85, side * (0.6 + step * 0.95), 0), if step % 2 == 0 then RED else rgb(255, 214, 70))
		end
	end
	for step = 0, 4 do -- Rückenflosse
		put(vec(1.1, 1 + math.sin((step + 1) / 6 * math.pi) * 1.6, 0.6), fish * cf(-2.6 + step * 1.1, 3.8, 0) * CFrame.Angles(0, 0, 0.3), if step % 2 == 0 then RED else rgb(255, 214, 70), GHOST)
	end
	put(vec(0.9, 0.7, 2.6), fish * cf(6.4, 1.7, 0) * CFrame.Angles(0, 0, 0.35), rgb(255, 132, 40), GHOST) -- Lippen um das Ei
	put(vec(0.9, 0.7, 2.4), fish * cf(6.4, -2, 0) * CFrame.Angles(0, 0, -0.35), WHITE, GHOST)
	for index, layer in { { 1.9, 0.6 }, { 2.7, 1.1 }, { 2.8, 1 }, { 2.2, 0.8 }, { 1.3, 0.5 } } do
		local y = ({ -1.6, -0.8, 0.2, 1.1, 1.7 })[index]
		put(vec(layer[1], layer[2], layer[1]), fish * cf(8, y - 0.2, 0), if index % 2 == 1 then rgb(255, 110, 180) else rgb(120, 220, 255))
	end

	local counter = put(vec(1, 1, 1), vec(0, 4.4, 4), WHITE, { Transparency = 1, Ghost = true })
	prompt(counter, "Öffnen", "Angelstand", 11)
	model.Parent = parent
	return displays
end

return RodStand
