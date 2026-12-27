--!strict
-- Alles, was das Admin-Panel sichtbar macht: Wetter, Disco, Feuerwerk, Meteore, Regenbogen-Spieler und Spass mit der eigenen Figur.
-- Nur Optik: Hier entsteht kein Geld und nichts, was der Server glauben müsste.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local Sfx = require(script.Parent.Sfx)
local Theme = require(script.Parent.UI.Theme)

local ShowFx = {}

local rgb = Color3.fromRGB
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local COLORS = { rgb(255, 80, 90), rgb(255, 210, 60), rgb(90, 230, 120), rgb(70, 180, 255), rgb(200, 100, 255), rgb(255, 120, 200) }
local random = Random.new()

local WEATHER: { [string]: { [string]: any } } = {
	Rain = { Color = ColorSequence.new(rgb(150, 200, 255)), Size = NumberSequence.new(0.45), Squash = NumberSequence.new(2.5), Speed = NumberRange.new(80, 95), Lifetime = NumberRange.new(0.6), Rate = 450, Orientation = Enum.ParticleOrientation.VelocityParallel },
	Snow = { Color = ColorSequence.new(rgb(255, 255, 255)), Size = NumberSequence.new(0.6), Speed = NumberRange.new(9, 15), Lifetime = NumberRange.new(4), Rate = 260, SpreadAngle = Vector2.new(25, 25) },
	Gold = { Color = ColorSequence.new(rgb(255, 205, 70)), Size = NumberSequence.new(0.8), Speed = NumberRange.new(6, 11), Lifetime = NumberRange.new(5), Rate = 170, SpreadAngle = Vector2.new(35, 35), LightEmission = 0.7 },
}

local cloud: BasePart? = nil
local weather: string? = nil
local tint: ColorCorrectionEffect? = nil

local function block(size: Vector3, position: Vector3, color: Color3, parent: Instance): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	part.CFrame = CFrame.new(position)
	part.Parent = parent
	return part
end

local function burst(part: BasePart, color: Color3, amount: number, speed: number)
	local sparks = Theme.New("ParticleEmitter", {
		Texture = SPARK, Color = ColorSequence.new(color, Theme.White), LightEmission = 1, Rate = 0, Lifetime = NumberRange.new(1, 1.9), Speed = NumberRange.new(speed * 0.5, speed),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -18, 0), Drag = 1.4,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.6), NumberSequenceKeypoint.new(1, 0) }), Parent = part,
	})
	sparks:Emit(amount)
end

local shows: { [string]: () -> () } = {}

function shows.Fireworks()
	for index = 1, 18 do
		task.delay(index * 0.45 + random:NextNumber(0, 0.3), function()
			local color = COLORS[random:NextInteger(1, #COLORS)]
			local from = Vector3.new(random:NextNumber(-40, 40), 1, random:NextNumber(-170, 10))
			local rocket = block(Vector3.new(0.7, 2.4, 0.7), from, color, Workspace)
			Theme.Tween(rocket, 1, { CFrame = CFrame.new(from + Vector3.new(0, random:NextNumber(45, 75), 0)) })
			task.wait(1)
			rocket.Transparency = 1
			burst(rocket, color, 90, 46)
			Sfx.Play("Flash", random:NextNumber(0.6, 1.1))
			task.wait(2)
			rocket:Destroy()
		end)
	end
end

function shows.Meteors()
	for index = 1, 14 do
		task.delay(index * 0.5, function()
			local goal = Vector3.new(random:NextNumber(-14, 14), 0.5, random:NextNumber(-170, -10))
			local rock = block(Vector3.one * random:NextNumber(3, 5.5), goal + Vector3.new(50, 130, 30), rgb(255, 120, 30), Workspace)
			Theme.New("Fire", { Size = 16, Heat = 12, Parent = rock })
			Theme.Tween(rock, 1.3, { CFrame = CFrame.new(goal) * CFrame.Angles(3, 5, 2) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.wait(1.3)
			burst(rock, rgb(255, 150, 40), 60, 40)
			Sfx.Play("Splash", 0.5)
			Theme.Tween(rock, 0.8, { Transparency = 1, Size = Vector3.one * 0.2 })
			task.wait(2)
			rock:Destroy()
		end)
	end
end

-- Der Server darf fremde Figuren nicht direkt bewegen, deshalb macht es der Client des Spielers selbst
local bodies: { [string]: (Model, BasePart, Humanoid) -> () } = {}

function bodies.Fling(_, root, humanoid)
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	root.AssemblyLinearVelocity = Vector3.new(random:NextNumber(-20, 20), 200, random:NextNumber(-20, 20))
end

function bodies.Spin(_, root)
	local attachment = Theme.New("Attachment", { Parent = root })
	local spin = Theme.New("AngularVelocity", {
		Attachment0 = attachment, AngularVelocity = Vector3.new(0, 28, 0), MaxTorque = math.huge, RelativeTo = Enum.ActuatorRelativeTo.World, Parent = root,
	})
	task.delay(4, function()
		spin:Destroy()
		attachment:Destroy()
	end)
end

function bodies.Confetti(_, root)
	local spot = block(Vector3.one, root.Position + Vector3.new(0, 5, 0), Theme.White, Workspace)
	spot.Transparency = 1
	for _, color in COLORS do
		burst(spot, color, 22, 30)
	end
	Sfx.Play("Reveal", 1.2)
	task.delay(3, function()
		spot:Destroy()
	end)
end

function bodies.Dance(character)
	-- Tänze aus dem Standard-Skript von Roblox
	local animate = character:FindFirstChild("Animate")
	local play: any = animate and animate:FindFirstChild("PlayEmote")
	if play then
		play:Invoke("dance" .. ({ "", "2", "3" })[random:NextInteger(1, 3)])
	end
end

local function setWeather(name: string?)
	weather = name
	if cloud then
		cloud:Destroy()
		cloud = nil
	end
	local info = if name then WEATHER[name] else nil
	if info then
		local part = block(Vector3.new(110, 1, 110), Vector3.zero, Theme.White, Workspace)
		part.Name = "Weather"
		part.Transparency = 1
		local emitter = Theme.New("ParticleEmitter", info)
		emitter.Texture = SPARK
		emitter.EmissionDirection = Enum.NormalId.Bottom
		emitter.Parent = part
		cloud = part
	end
end

function ShowFx.Start()
	Net.Events.Show.OnClientEvent:Connect(function(name: string)
		if shows[name] then
			shows[name]()
		end
	end)
	Net.Events.Body.OnClientEvent:Connect(function(name: string)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and root and humanoid and bodies[name] then
			bodies[name](character, root, humanoid)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local wanted = Workspace:GetAttribute("Weather") :: string?
		if wanted ~= weather then
			setWeather(wanted)
		end
		if cloud then
			cloud.CFrame = CFrame.new((Workspace.CurrentCamera :: Camera).CFrame.Position + Vector3.new(0, 32, 0))
		end
		local time = os.clock()
		if Workspace:GetAttribute("Disco") then
			tint = tint or Theme.New("ColorCorrectionEffect", { Name = "Disco", Parent = Lighting })
			-- langsamer Farbwechsel statt Blitzen, das vertragen alle Augen
			;(tint :: ColorCorrectionEffect).TintColor = Color3.fromHSV(time / 6 % 1, 0.45, 1)
		elseif tint then
			tint:Destroy()
			tint = nil
		end
		for _, glow in CollectionService:GetTagged("RainbowFx") do
			(glow :: Highlight).FillColor = Color3.fromHSV(time / 3 % 1, 0.8, 1)
		end
	end)
end

return ShowFx
