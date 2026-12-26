--!strict
-- Pet von Hand ins Gehege setzen: Blick von oben, das Pet folgt Maus oder Finger, Klick setzt es ab.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local PetPath = require(ReplicatedStorage.Shared.PetPath)
local PetBuilder = require(ReplicatedStorage.Shared.Builders.PetBuilder)
local Sfx = require(script.Parent.Sfx)
local State = require(script.Parent.State)
local Hud = require(script.Parent.UI.Hud)
local Theme = require(script.Parent.UI.Theme)

local Placement = { Active = false }

local GOOD, BAD = Color3.fromRGB(90, 235, 100), Color3.fromRGB(255, 70, 70)

local gui: ScreenGui
local title: TextLabel
local hint: TextLabel
local confirm: TextButton
local ghost: Model?
local ring: Part?
local uid = ""
local level, radius = 1, 2
local origin = CFrame.identity
local spot = Vector3.zero -- Stelle unter dem Zeiger, vom Eingang aus gemessen
local busy = false

local function ownPlot(): number?
	local folder = Workspace:FindFirstChild("Plots")
	for _, plot in if folder then folder:GetChildren() else {} do
		if plot:GetAttribute("OwnerId") == Players.LocalPlayer.UserId then
			return plot:GetAttribute("Index") :: number?
		end
	end
	return nil
end

local function valid(): boolean
	return PetPath.Free(level, spot.X, spot.Z, radius)
end

local function point(position: Vector3)
	local ray = (Workspace.CurrentCamera :: Camera):ScreenPointToRay(position.X, position.Y)
	if ray.Direction.Y < -0.01 then
		local hit = ray.Origin + ray.Direction * ((PetPath.Floor - ray.Origin.Y) / ray.Direction.Y)
		spot = origin:PointToObjectSpace(hit) * Vector3.new(1, 0, 1)
	end
end

local function update()
	if not Placement.Active or not ghost or not ring then
		return
	end
	local camera = Workspace.CurrentCamera :: Camera
	local size, view = Config.Pen[level].Size, camera.ViewportSize
	local height = size * 0.95 * math.max(1, 1.3 * view.Y / math.max(view.X, 1))
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt((origin * CFrame.new(0, height, size * 0.12)).Position, (origin * CFrame.new(0, 0, size * 0.48)).Position)
	local bob = 0.5 + math.sin(os.clock() * 5) * 0.25
	ghost:PivotTo(origin * CFrame.new(spot.X, PetPath.Floor + bob, spot.Z))
	ring.CFrame = origin * CFrame.new(spot.X, PetPath.Floor + 0.1, spot.Z) * CFrame.Angles(0, 0, math.pi / 2)
	local ok = valid()
	ring.Color = if ok then GOOD else BAD
	hint.Text = if ok then "Klicke oder tippe auf eine Stelle" else "Hier steht etwas im Weg"
	hint.TextColor3 = if ok then Theme.White else BAD
end

function Placement.Cancel()
	if not Placement.Active then
		return
	end
	Placement.Active = false
	gui.Enabled = false
	if ghost then
		ghost:Destroy()
	end
	if ring then
		ring:Destroy()
	end
	ghost, ring = nil, nil
	;(Workspace.CurrentCamera :: Camera).CameraType = Enum.CameraType.Custom
	Hud.SetVisible(true)
end

function Placement.Confirm()
	if not Placement.Active or busy then
		return
	end
	if not valid() then
		Sfx.Play("Error")
		return
	end
	busy = true
	local pet = State.Data.Pets[uid]
	local ok = Hud.Call("PlacePet", uid, spot.X, spot.Z)
	busy = false
	if ok then
		Placement.Cancel()
		if pet then
			Hud.Toast(`🐾 {Config.Pets[pet.Id].Name} läuft jetzt frei herum!`, "Success")
		end
	end
end

function Placement.Start(petUid: string)
	local pet, plot = State.Data.Pets[petUid], ownPlot()
	if Placement.Active or not pet then
		return
	end
	if not plot then
		Hud.Toast("Du hast auf diesem Server kein Gehege", "Error")
		return
	end
	level = State.Data.PenLevel
	if not pet.Slot then
		local used = 0
		for _, other in State.Data.Pets do
			used += if other.Slot then 1 else 0
		end
		if used >= Config.Pen[level].Slots then
			Hud.Toast("Dein Gehege ist voll", "Error")
			return
		end
	end
	uid, radius, origin = petUid, PetPath.Radius(pet.Id), Config.Map.PlotCFrame(plot)
	spot = PetPath.Nearest(level, 0, Config.Pen[level].Size * 0.45, radius)
	title.Text = `Wohin mit {Config.Pets[pet.Id].Name}?`

	local model = PetBuilder.Build(pet.Id)
	model.Name = "PlacementGhost"
	model.Parent = Workspace
	local disc = Instance.new("Part")
	disc.Name = "PlacementRing"
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.16, radius * 2.4, radius * 2.4)
	disc.Material = Enum.Material.Neon
	disc.Transparency = 0.35
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.Parent = Workspace
	ghost, ring = model, disc
	Hud.SetVisible(false)
	gui.Enabled = true
	confirm.Visible = UserInputService.TouchEnabled
	Placement.Active = true
	update()
end

function Placement.Init()
	gui = Theme.New("ScreenGui", {
		Name = "Placement", ResetOnSpawn = false, DisplayOrder = 4, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local top = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(560, 90), BackgroundTransparency = 1, Parent = gui,
	})
	Theme.AutoScale(top)
	title = Theme.Text({ Text = "", Size = UDim2.new(1, 0, 0, 46), Outline = 4, Parent = top })
	hint = Theme.Text({ Text = "", Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 52), Parent = top })
	local bottom = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(440, 62), BackgroundTransparency = 1, Parent = gui,
	}, {
		Theme.New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 16),
			HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Theme.AutoScale(bottom)
	Theme.Button({ Text = "Abbrechen", Color = Theme.Red, Size = UDim2.fromOffset(200, 58), LayoutOrder = 1, OnClick = Placement.Cancel, Parent = bottom })
	confirm = Theme.Button({ Text = "Hier hin!", Color = Theme.Green, Size = UDim2.fromOffset(200, 58), LayoutOrder = 2, OnClick = Placement.Confirm, Parent = bottom })

	local function moved(input: InputObject, processed: boolean)
		local kind = input.UserInputType
		if Placement.Active and not busy and not processed and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch) then
			point(input.Position)
		end
	end
	UserInputService.InputChanged:Connect(moved)
	UserInputService.InputBegan:Connect(function(input, processed)
		moved(input, processed)
		-- mit der Maus setzt der Klick sofort ab, mit dem Finger erst der Knopf
		if Placement.Active and not busy and not processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
			point(input.Position)
			Placement.Confirm()
		end
	end)
	RunService.RenderStepped:Connect(update)
end

return Placement
