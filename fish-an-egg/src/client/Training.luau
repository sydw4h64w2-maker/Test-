--!strict
-- Training am Teich: Wer davor auf "Trainieren" drückt, angelt von selbst weiter und bleibt dabei stehen, bis er aufhört.
-- Der Server zählt alle 5 Sekunden Kraft dazu und
-- setzt am Spieler das Attribut "Training" (Stufe des Teichs); hier entstehen daraus Angel-Bewegung, Fische und "+20".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local PondBuilder = require(ReplicatedStorage.Shared.Builders.PondBuilder)
local CastVisuals = require(script.Parent.CastVisuals)
local Freeze = require(script.Parent.Freeze)
local UpgradeSigns = require(script.Parent.UpgradeSigns)
local Hud = require(script.Parent.UI.Hud)
local Theme = require(script.Parent.UI.Theme)

local Training = {}

local CYCLE = Config.Game.Training.Seconds -- so oft beisst ein Fisch
local BITE = CYCLE - 0.8 -- dann springt der Fisch heraus
local NIBBLE = 1.6 -- so lange zuckt der Köder davor
local GOLD_EVERY = 6 -- jeder sechste Fisch ist golden (nur Optik)
local MAX_DISTANCE = 150

type Angler = {
	Level: number, Folder: Folder, Character: Model, Tip: Attachment?, Joint: any,
	Bobber: BasePart, Cap: BasePart, Fish: Model, Gold: Model, Water: Vector3, Started: number, Catch: number,
}

local anglers: { [Player]: Angler } = {}

local function stop(player: Player)
	local angler = anglers[player]
	if angler then
		anglers[player] = nil
		if angler.Joint then
			angler.Joint.Transform = CFrame.new()
		end
		angler.Fish:Destroy()
		angler.Gold:Destroy()
		angler.Folder:Destroy()
	end
end

local function plotOf(player: Player): number?
	local folder = Workspace:FindFirstChild("Plots")
	for _, plot in if folder then folder:GetChildren() else {} do
		if plot:GetAttribute("OwnerId") == player.UserId then
			return plot:GetAttribute("Index") :: number?
		end
	end
	return nil
end

local function start(player: Player, character: Model, level: number)
	local plot = plotOf(player)
	if not plot then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Training"
	folder.Parent = Workspace
	local tip = character:FindFirstChild("Tip", true)
	local bobber, cap = CastVisuals.Bobber(folder, if tip and tip:IsA("Attachment") then tip else nil)
	anglers[player] = {
		Level = level, Folder = folder, Character = character, Joint = CastVisuals.Shoulder(character),
		Tip = if tip and tip:IsA("Attachment") then tip else nil,
		Bobber = bobber, Cap = cap, Fish = PondBuilder.Catch(level, false), Gold = PondBuilder.Catch(level, true),
		Water = (Config.Map.PondCFrame(plot) * CFrame.new(0, PondBuilder.Info(level).Y + 0.2, -1.5)).Position,
		Started = os.clock(), Catch = -1,
	}
end

-- Startet und beendet die Anzeige passend zum Attribut des Servers
local function refresh(player: Player)
	local level = player:GetAttribute("Training") :: number?
	local character = player.Character
	local angler: Angler? = anglers[player]
	if angler and (angler.Level ~= level or angler.Character ~= character or (angler.Tip and not angler.Tip:IsDescendantOf(Workspace))) then
		stop(player)
		angler = nil
	end
	if level and character and not angler then
		start(player, character, level)
	end
end

local function animate(player: Player, angler: Angler)
	local time = os.clock() - angler.Started
	local catch, since = time // CYCLE, time % CYCLE
	local fish = if (catch + 1) % GOLD_EVERY == 0 then angler.Gold else angler.Fish
	if catch ~= angler.Catch then
		angler.Catch = catch
		angler.Fish.Parent = nil
		angler.Gold.Parent = nil
	end
	local dip = math.sin(since * 2.4) * 0.12
	if since > BITE - NIBBLE and since < BITE then
		local pull = (since - BITE + NIBBLE) / NIBBLE
		dip = -(0.25 + 0.6 * pull) * math.abs(math.sin(since * (9 + 9 * pull)))
	end
	angler.Bobber.CFrame = CFrame.new(angler.Water + Vector3.new(0, dip, 0))
	angler.Cap.CFrame = CFrame.new(angler.Water + Vector3.new(0, dip + 0.45, 0))
	if since < BITE then
		return
	end
	if not fish.Parent then
		fish.Parent = angler.Folder
		if player == Players.LocalPlayer then
			CastVisuals.Splash(angler.Folder, angler.Water, Config.Ponds[angler.Level].Water, 0.7)
		end
	end
	-- im Bogen zum Angler, kurz vor ihm wird der Fisch klein
	local alpha = (since - BITE) / (CYCLE - BITE)
	local at = CastVisuals.Arc(angler.Water, angler.Character:GetPivot().Position, 5, alpha)
	fish:PivotTo(CFrame.new(at) * CFrame.Angles(time * 6, time * 5, 0) * CFrame.new(0, -1.5, 0))
end

-- Wer steht, schaut von selbst aufs Wasser
local function face(angler: Angler, delta: number)
	local root = angler.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = angler.Character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.MoveDirection.Magnitude > 0.05 or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		return
	end
	local at = root.CFrame.Position
	local goal = Vector3.new(angler.Water.X, at.Y, angler.Water.Z)
	if (goal - at).Magnitude > 1 and root.CFrame.LookVector:Dot((goal - at).Unit) < 0.995 then
		root.CFrame = root.CFrame:Lerp(CFrame.lookAt(at, goal), 1 - math.exp(-delta * 9))
	end
end

-- "+20" steigt über der eigenen Figur auf
local function popup(amount: number)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local gui = Theme.New("BillboardGui", {
		Name = "Gain", Size = UDim2.fromScale(5, 1.6), StudsOffsetWorldSpace = Vector3.new(math.random(-12, 12) / 10, 3.4, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = root,
	})
	local label = Theme.Text({ Size = UDim2.fromScale(1, 1), Text = `+{Format.Short(amount)} 💪`, TextColor3 = Theme.Yellow, Outline = 3, Parent = gui })
	Theme.Tween(gui, 0.9, { StudsOffsetWorldSpace = gui.StudsOffsetWorldSpace + Vector3.new(0, 3, 0) })
	task.delay(0.55, function()
		Theme.Tween(label, 0.35, { TextTransparency = 1 })
	end)
	task.delay(0.95, function()
		gui:Destroy()
	end)
end

function Training.IsOn(): boolean
	return Players.LocalPlayer:GetAttribute("Training") ~= nil
end

-- Steht die eigene Figur vor ihrem Teich?
function Training.IsNear(): boolean
	local plot = UpgradeSigns.OwnPlot()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return plot ~= nil and root ~= nil and Config.Map.InPond(plot, root.CFrame.Position)
end

local busy = false
function Training.Set(on: boolean)
	if busy then
		return
	end
	busy = true
	pcall(Hud.Call, "SetTraining", on)
	busy = false
end

-- Beim Training steht die Figur fest, und der Hinweis mit der E-Taste verschwindet
local checked = 0
local function lock()
	local on = Training.IsOn()
	Freeze.Set("Training", on)
	if os.clock() - checked < 0.25 then
		return
	end
	checked = os.clock()
	local plot = UpgradeSigns.OwnFolder()
	local prompt = plot and plot:FindFirstChild("TrainPrompt", true) :: ProximityPrompt?
	if prompt then
		prompt.Enabled = not on
	end
end

function Training.Start()
	-- E, Leertaste oder B auf dem Gamepad hört wieder auf
	UserInputService.InputBegan:Connect(function(input)
		local key = input.KeyCode
		if Training.IsOn() and not UserInputService:GetFocusedTextBox() and (key == Enum.KeyCode.E or key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonB) then
			Training.Set(false)
		end
	end)
	Net.Events.Trained.OnClientEvent:Connect(popup)
	Players.PlayerRemoving:Connect(stop)
	RunService.RenderStepped:Connect(function(delta)
		lock()
		local camera = (Workspace.CurrentCamera :: Camera).CFrame.Position
		for _, player in Players:GetPlayers() do
			refresh(player)
			local angler = anglers[player]
			if angler and (angler.Water - camera).Magnitude < MAX_DISTANCE then
				animate(player, angler)
				if player == Players.LocalPlayer then
					face(angler, delta)
				end
			end
		end
	end)
	-- nach dem Animator überschreiben, damit die Armbewegung sichtbar bleibt
	RunService.PreSimulation:Connect(function()
		for _, angler in anglers do
			if angler.Joint then
				local since = (os.clock() - angler.Started) % CYCLE
				local pull = math.sin(math.pi * math.clamp((since - BITE + 0.1) / 0.6, 0, 1))
				angler.Joint.Transform = CFrame.Angles(math.rad(42 + 42 * pull), 0, 0)
			end
		end
	end)
end

return Training
