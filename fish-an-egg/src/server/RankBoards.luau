--!strict
-- Das Tor mit den drei Bestenlisten. Welche Namen darauf stehen, bestimmt RankService.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Creature = require(ReplicatedStorage.Shared.Builders.Creature)
local IconShapes = require(ReplicatedStorage.Shared.Builders.IconShapes)
local Sculpt = require(ReplicatedStorage.Shared.Builders.Sculpt)
local PlotParts = require(script.Parent.PlotParts)
local Scenery = require(script.Parent.Scenery)

export type Row = { UserId: number, Name: string, Value: string }

local RankBoards = {}

local vec, cf, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local STONE, DARK, GOLD, WHITE = rgb(92, 100, 132), rgb(30, 28, 56), rgb(255, 206, 60), Color3.new(1, 1, 1)
local TURN = CFrame.Angles(0, math.pi, 0) -- Vorderseite (-Z) zeigt zum See
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local screens: { [string]: { SurfaceGui } } = {}

local function text(parent: Instance, name: string, x: number, width: number, height: number, align: Enum.TextXAlignment?)
	PlotParts.Text(parent, name, "", WHITE, UDim2.fromScale(width, height), UDim2.fromScale(x, (1 - height) / 2))
	local label = parent:FindFirstChild(name) :: TextLabel
	label.TextXAlignment = align or Enum.TextXAlignment.Center
	;(label:FindFirstChildOfClass("UIStroke") :: UIStroke).Thickness = 3
end

local function screen(board: BasePart, face: Enum.NormalId, rank: any): SurfaceGui
	local gui = PlotParts.Surface(board, face, 40)
	gui.LightInfluence = 0
	PlotParts.Text(gui, "Title", `{rank.Icon} {rank.Title}`, rgb(255, 236, 90), UDim2.fromScale(0.94, 0.1), UDim2.fromScale(0.03, 0.015))
	local y = 0.13
	for place = 1, Config.Ranks.Rows do
		local medal = Config.Ranks.Medals[place]
		local height = if medal then 0.128 else 0.056
		local row = Instance.new("Frame")
		row.Name = "Row" .. place
		row.Size = UDim2.fromScale(0.94, height)
		row.Position = UDim2.fromScale(0.03, y)
		row.BorderSizePixel = 0
		row.BackgroundColor3 = if medal then WHITE elseif place % 2 == 0 then rgb(58, 54, 100) else rgb(46, 43, 84)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, if medal then 14 else 8)
		corner.Parent = row
		if medal then
			local gradient = Instance.new("UIGradient")
			gradient.Color = ColorSequence.new(medal.Color, medal.Fade)
			gradient.Rotation = 90
			gradient.Parent = row
			local head = Instance.new("ImageLabel")
			head.Name = "Head"
			head.Size = UDim2.fromScale(0.12, 0.86)
			head.Position = UDim2.fromScale(0.145, 0.07)
			head.BackgroundColor3 = DARK
			head.BackgroundTransparency = 0.6
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = head
			head.Parent = row
		end
		text(row, "Place", 0.015, 0.115, if medal then 0.7 else 0.82)
		text(row, "Who", if medal then 0.285 else 0.145, if medal then 0.4 else 0.53, if medal then 0.56 else 0.82, LEFT)
		text(row, "Value", 0.7, 0.28, if medal then 0.56 else 0.82, RIGHT)
		row.Parent = gui
		y += height + (if medal then 0.012 else 0.006)
	end
	return gui
end

local function icon(parent: Instance, shape: string, at: CFrame)
	local figure = Sculpt.new()
	IconShapes[shape](figure)
	local model = Creature.Assemble("RankIcon", figure, function(section)
		local parts: { BasePart } = {}
		for _, piece in section.Pieces do
			table.insert(parts, Creature.Block(piece))
		end
		return parts
	end)
	local low = Creature.Extents(model)
	model:PivotTo(at * cf(0, model:GetPivot().Position.Y - low.Y, 0))
	model.Parent = parent
end

function RankBoards.Build(map: Instance)
	local model = Instance.new("Model")
	model.Name = "Ranks"
	local width, height = Config.Ranks.Size.X, Config.Ranks.Size.Y
	local z = Config.Ranks.List[1].At.Z
	-- vier Säulen; durch die mittleren führt der Weg
	for _, side in { -1, 1 } do
		for index, pillar in { { 8.7, 26 }, { 24.1, 16 } } do
			local x, top = side * pillar[1], pillar[2]
			Scenery.Box(model, vec(2.6, 1.4, 2.8), vec(x, 0.7, z), DARK)
			Scenery.Box(model, vec(1.7, top, 1.9), vec(x, top / 2, z), STONE)
			for step = 1, top // 5 do
				Scenery.Box(model, vec(1.95, 0.5, 2.15), vec(x, step * 5 - 1, z), if step % 2 == index % 2 then GOLD else rgb(120, 220, 255), { Neon = true, Ghost = true, Shadow = false })
			end
			Scenery.Box(model, vec(2.4, 0.9, 2.6), vec(x, top + 0.45, z), DARK)
			Scenery.Box(model, vec(1.5, 1.5, 1.5), cf(x, top + 1.8, z) * CFrame.Angles(math.rad(45), 0, math.rad(35)), GOLD, { Neon = true, Ghost = true, Shadow = false })
		end
	end
	for _, rank in Config.Ranks.List do
		local at = cf(rank.At) * TURN
		local function put(size: Vector3, x: number, y: number, depth: number, color: Color3, neon: boolean?): Part
			return Scenery.Box(model, size, at * cf(x, y, depth), color, { Neon = neon })
		end
		local board = put(vec(width, height, 1), 0, 0, 0, DARK)
		board.Name = rank.Id .. "Board"
		for _, side in { -1, 1 } do
			put(vec(width + 1.4, 0.7, 1.5), 0, side * (height / 2 + 0.35), 0, rank.Color)
			put(vec(0.7, height, 1.5), side * (width / 2 + 0.35), 0, 0, rank.Color)
			put(vec(width + 0.4, 0.2, 1.7), 0, side * (height / 2 + 0.35), 0, rank.Color:Lerp(WHITE, 0.5), true)
		end
		icon(model, rank.Shape, at * cf(0, height / 2 + 0.7, 0))
		screens[rank.Id] = { screen(board, Enum.NormalId.Front, rank), screen(board, Enum.NormalId.Back, rank) }
	end
	model.Parent = map
end

function RankBoards.Show(id: string, rows: { Row })
	local guis: { SurfaceGui } = screens[id] or {}
	for _, gui in guis do
		for place = 1, Config.Ranks.Rows do
			local row, frame = rows[place], gui:FindFirstChild("Row" .. place) :: any
			frame.Place.Text = if row or place <= 3 then "#" .. place else ""
			frame.Who.Text = if row then row.Name elseif place <= 3 then "Noch frei" else ""
			frame.Value.Text = if row then row.Value else ""
			local head = frame:FindFirstChild("Head") :: ImageLabel?
			if head then
				head.Image = if row and row.UserId > 0 then `rbxthumb://type=AvatarHeadShot&id={row.UserId}&w=150&h=150` else ""
			end
		end
	end
end

return RankBoards
