--!strict
-- Zeigt Würfe aller Spieler: Armbewegung, fliegender Köder, Platschen, Ei am Haken.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local EggBuilder = require(ReplicatedStorage.Shared.Builders.EggBuilder)
local Sfx = require(script.Parent.Sfx)

local CastVisuals = {}

local rgb = Color3.fromRGB

local function block(parent: Instance, size: Vector3, color: Color3, neon: boolean?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

-- Schultergelenk für R15 und R6 (Motor6D oder AnimationConstraint, beide haben Transform)
function CastVisuals.Shoulder(character: Model?): any
	if not character then
		return nil
	end
	local arm = character:FindFirstChild("RightUpperArm")
	local torso = character:FindFirstChild("Torso")
	return (arm and arm:FindFirstChild("RightShoulder")) or (torso and torso:FindFirstChild("Right Shoulder"))
end

local function armAngle(time: number, times: any): number
	if time < times.Windup then
		return 150 * (time / times.Windup) -- ausholen
	end
	local since = time - times.Windup
	if since < 0.16 then
		return 150 - 110 * (since / 0.16) -- durchziehen
	end
	local reelStart = times.Total - times.Reel
	if time > reelStart then
		return 55 + math.sin((time - reelStart) * 22) * 12 -- einholen
	end
	return 40
end

function CastVisuals.Splash(parent: Instance, position: Vector3, color: Color3, power: number)
	local started = os.clock()
	local ring = {}
	for index = 1, 12 do
		ring[index] = block(parent, Vector3.new(0.9, 0.35, 0.5), Color3.new(1, 1, 1), true)
	end
	local drops = {}
	for index = 1, 14 do
		local angle = index * 2.4
		drops[index] = {
			Part = block(parent, Vector3.new(0.45, 0.45, 0.45), color:Lerp(Color3.new(1, 1, 1), 0.4), true),
			Velocity = Vector3.new(math.cos(angle) * (4 + index % 4), 14 + index % 5 * 4 * power, math.sin(angle) * (4 + index % 4)),
		}
	end
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local time = os.clock() - started
		if time > 1 or not parent.Parent then
			connection:Disconnect()
			for _, part in ring do
				part:Destroy()
			end
			for _, drop in drops do
				drop.Part:Destroy()
			end
			return
		end
		for index, part in ring do
			local angle = CFrame.Angles(0, index / #ring * 2 * math.pi, 0)
			part.CFrame = CFrame.new(position) * angle * CFrame.new(0, 0.1, -(0.6 + time * 7 * power))
			part.Transparency = time
		end
		for _, drop in drops do
			drop.Part.CFrame = CFrame.new(position + drop.Velocity * time - Vector3.new(0, 45 * time * time, 0))
			drop.Part.Transparency = math.max(0, time * 2 - 1)
		end
	end)
end

function CastVisuals.Arc(from: Vector3, to: Vector3, height: number, alpha: number): Vector3
	return from:Lerp(to, alpha) + Vector3.new(0, 4 * height * alpha * (1 - alpha), 0)
end

-- Köder und Schnur zur Angelspitze
function CastVisuals.Bobber(folder: Instance, tip: Attachment?): (Part, Part)
	local bobber = block(folder, Vector3.new(0.9, 0.5, 0.9), rgb(255, 70, 70))
	local cap = block(folder, Vector3.new(0.7, 0.4, 0.7), Color3.new(1, 1, 1))
	local hook = Instance.new("Attachment")
	hook.Parent = bobber
	if tip then
		local line = Instance.new("Beam")
		line.Attachment0 = tip
		line.Attachment1 = hook
		line.Width0 = 0.07
		line.Width1 = 0.07
		line.FaceCamera = true
		line.LightEmission = 0.6
		line.Color = ColorSequence.new(Color3.new(1, 1, 1))
		line.Transparency = NumberSequence.new(0.15)
		line.Parent = folder
	end
	return bobber, cap
end

-- `onFrame` bekommt bei eigenen Würfen (Köderposition, Phase) für die Kamera
function CastVisuals.Play(cast: any, onFrame: ((Vector3, string) -> ())?)
	local player = Players:GetPlayerByUserId(cast.UserId)
	local character = player and player.Character
	if not character then
		return
	end
	local times = Formulas.CastTimes(cast.Distance, cast.Bite)
	local water = rgb(120, 200, 255)
	for _, zone in Config.Zones do
		if zone.Id == cast.Zone then
			water = zone.Water
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "Cast"
	folder.Parent = Workspace

	local tip = character:FindFirstChild("Tip", true)
	local bobber, cap = CastVisuals.Bobber(folder, if tip and tip:IsA("Attachment") then tip else nil)

	local joint = CastVisuals.Shoulder(character)
	local started = os.clock()
	local poseConnection = RunService.PreSimulation:Connect(function()
		if joint then
			-- nach dem Animator überschreiben, damit die Wurfbewegung sichtbar bleibt
			joint.Transform = CFrame.Angles(math.rad(armAngle(os.clock() - started, times)), 0, 0)
		end
	end)

	local ok, err = pcall(function()
		local function home(): Vector3
			if tip and tip:IsA("Attachment") and tip:IsDescendantOf(Workspace) then
				return tip.WorldPosition
			end
			return character:GetPivot().Position + Vector3.new(0, 4, 2)
		end
		local function place(position: Vector3, phase: string)
			bobber.CFrame = CFrame.new(position)
			cap.CFrame = CFrame.new(position + Vector3.new(0, 0.45, 0))
			if onFrame then
				onFrame(position, phase)
			end
			RunService.RenderStepped:Wait()
		end
		local function now(): number
			return os.clock() - started
		end

		while now() < times.Windup do
			place(home() - Vector3.new(0, 1.2, 0), "Windup")
		end
		Sfx.Play("Cast")
		local from = home()
		local landing: Vector3 = cast.Landing
		local flightEnd = times.Windup + times.Flight
		while now() < flightEnd do
			place(CastVisuals.Arc(from, landing, 7 + cast.Distance * 0.13, (now() - times.Windup) / times.Flight), "Flight")
		end
		Sfx.Play("Splash", 0.9)
		CastVisuals.Splash(folder, landing, water, 1)

		local biteEnd = flightEnd + times.Bite
		while now() < biteEnd do
			local left = biteEnd - now()
			-- kurz vor dem Biss zuckt der Köder unter Wasser
			local dip = if left < 0.3 then -0.9 * math.abs(math.sin(left * 21)) else math.sin(now() * 6) * 0.15
			place(landing + Vector3.new(0, dip, 0), "Bite")
		end

		Sfx.Play("Splash", 0.8)
		CastVisuals.Splash(folder, landing, water, 1.5)
		local egg = EggBuilder.Build(cast.Egg, 1.1)
		egg.Parent = folder
		while now() < times.Total do
			local alpha = (now() - biteEnd) / times.Reel
			local target = character:GetPivot().Position + Vector3.new(0, 1, 0)
			local position = CastVisuals.Arc(landing, target, 8 + cast.Distance * 0.07, alpha * alpha * (3 - 2 * alpha))
			local size = if alpha > 0.9 then (1 - alpha) * 10 else 1
			egg:PivotTo(CFrame.new(position - Vector3.new(0, 3.2, 0)) * CFrame.Angles(now() * 5, now() * 7, 0) * CFrame.new(0, -1.6 * size, 0))
			place(position, "Reel")
		end
	end)
	if not ok then
		warn("[CastVisuals]", err)
	end
	poseConnection:Disconnect()
	if joint then
		joint.Transform = CFrame.new()
	end
	folder:Destroy()
end

return CastVisuals
