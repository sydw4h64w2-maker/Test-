--!strict
-- Werkzeuge für die eigene Figur des Admins: Tempo, Sprung, Fliegen und durch Wände gehen. Dazu die Taste fürs Panel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Freeze = require(script.Parent.Freeze)
local State = require(script.Parent.State)

local FLY_SPEED = 60

local AdminTools = {
	Speed = 1, -- Faktor auf das normale Tempo
	Jump = 1,
	Fly = false,
	Ghost = false,
	Invisible = false, -- macht der Server
	Perfect = false, -- ebenso
	Zoom = false,
	Watch = nil :: Player?, -- diesem Spieler schaut die Kamera zu
}

local character: Model? = nil
local touched = false -- Tempo oder Sprung dieser Figur verändert
local flight: { any }? = nil
local solid: { [BasePart]: boolean } = {} -- Teile, die der Geist durchlässig gemacht hat

local function stopFlying(humanoid: Humanoid?)
	if flight then
		for _, item in flight do
			item:Destroy()
		end
		flight = nil
		if humanoid then
			humanoid.PlatformStand = false
		end
	end
end

local function fly(root: BasePart, humanoid: Humanoid)
	if not flight then
		local attachment = Instance.new("Attachment")
		attachment.Parent = root
		local velocity = Instance.new("LinearVelocity")
		velocity.Attachment0 = attachment
		velocity.MaxForce = math.huge
		velocity.RelativeTo = Enum.ActuatorRelativeTo.World
		velocity.Parent = root
		local turn = Instance.new("AlignOrientation")
		turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
		turn.Attachment0 = attachment
		turn.MaxTorque = math.huge
		turn.Responsiveness = 40
		turn.Parent = root
		flight = { velocity :: any, turn, attachment }
	end
	humanoid.PlatformStand = true
	local view = (Workspace.CurrentCamera :: Camera).CFrame
	local move = Freeze.MoveVector()
	local direction = view.LookVector * -move.Z + view.RightVector * move.X
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) and not Freeze.IsOn() then
		direction += Vector3.yAxis
	end
	local parts = flight :: { any }
	parts[1].VectorVelocity = direction * FLY_SPEED * AdminTools.Speed
	local flat = Vector3.new(view.LookVector.X, 0, view.LookVector.Z)
	if flat.Magnitude > 0.05 then
		parts[2].CFrame = CFrame.lookAt(Vector3.zero, flat)
	end
end

local watching = false

-- Kamera hinter einen anderen Spieler hängen, bis man es ausschaltet oder er geht
local function watch()
	local target = AdminTools.Watch
	if target and target.Parent == nil then
		AdminTools.Watch, target = nil, nil
	end
	if not target and not watching then
		return
	end
	local character = (target or Players.LocalPlayer).Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local camera = Workspace.CurrentCamera :: Camera
	if humanoid and camera.CameraSubject ~= humanoid then
		camera.CameraSubject = humanoid
	end
	watching = target ~= nil
end

local function step()
	local current = Players.LocalPlayer.Character
	local humanoid = current and current:FindFirstChildOfClass("Humanoid")
	local root = current and current:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not current or not humanoid or not root then
		return
	end
	if current ~= character then -- neue Figur: Sichtbarkeit beginnt von vorn
		character = current
		touched, flight, solid = false, nil, {}
		AdminTools.Invisible = false
	end
	if touched or AdminTools.Speed ~= 1 or AdminTools.Jump ~= 1 then
		touched = AdminTools.Speed ~= 1 or AdminTools.Jump ~= 1
		local perks = State.Data.Passes.Perks or {} -- Bonus des eigenen Titels
		local jump = AdminTools.Jump * (perks.Jump or 1)
		humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed * (perks.Speed or 1) * AdminTools.Speed
		humanoid.JumpPower = StarterPlayer.CharacterJumpPower * math.sqrt(jump)
		humanoid.JumpHeight = StarterPlayer.CharacterJumpHeight * jump
	end
	if AdminTools.Fly and humanoid.Health > 0 then
		fly(root, humanoid)
	else
		stopFlying(humanoid)
	end
	if AdminTools.Ghost then
		for _, part in current:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				solid[part] = true
				part.CanCollide = false
			end
		end
	elseif next(solid) then
		for part in solid do
			part.CanCollide = true
		end
		solid = {}
	end
end

function AdminTools.Start(open: (string) -> ())
	RunService.PreSimulation:Connect(function()
		if State.Data.Passes.Admin then
			step()
			watch()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Config.Admin.Key and State.Data.Passes.Admin and not UserInputService:GetFocusedTextBox() then
			open("Admin")
		end
	end)
end

return AdminTools
