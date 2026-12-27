--!strict
-- Stimmung der Map (nur lokal): drehende Bauteile und Nachthimmel in den hinteren Welten.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Ambience = {}

local RANGE = 330 -- weiter weg wird nichts bewegt
-- Z-Bereich, in dem es dunkel wird: beim Übergang vom Vulkan zum Pilzwald
local NIGHT_FROM, NIGHT_TO = 330, 400
for _, zone in Config.Zones do
	if zone.Id == "Mushroom" then
		NIGHT_FROM, NIGHT_TO = zone.From - 35, zone.From + 20
	end
end
local DAY_CLOCK, NIGHT_CLOCK = 14, 23.5
local DAY_AMBIENT, NIGHT_AMBIENT = Color3.fromRGB(107, 117, 158), Color3.fromRGB(128, 96, 190)

type Spinner = { Model: Model, Home: CFrame, Axis: string, Speed: number, Bob: number, Phase: number }
local spinners: { [Instance]: Spinner } = {}

local function add(instance: Instance)
	task.wait(0.1) -- Modelle kommen in Teilen an
	local model = instance :: Model
	if model.Parent and model.PrimaryPart then
		spinners[instance] = {
			Model = model, Home = model:GetPivot(), Phase = math.random() * 6,
			Axis = model:GetAttribute("Axis") :: string? or "Y",
			Speed = model:GetAttribute("Speed") :: number? or 0,
			Bob = model:GetAttribute("Bob") :: number? or 0,
		}
	end
end

function Ambience.Start()
	CollectionService:GetInstanceAddedSignal("MapSpin"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("MapSpin"):Connect(function(instance)
		spinners[instance] = nil
	end)
	for _, instance in CollectionService:GetTagged("MapSpin") do
		task.spawn(add, instance)
	end

	local night, elapsed = 0, 0
	RunService.RenderStepped:Connect(function(delta: number?)
		elapsed += delta or 1 / 60
		if elapsed < 1 / 30 then
			return -- 30 Bilder pro Sekunde reichen hier
		end
		elapsed = 0
		local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
		local time = os.clock()
		for _, spinner in spinners do
			if (spinner.Home.Position - eye).Magnitude < RANGE then
				local angle = time * spinner.Speed * math.pi * 2
				local turn = if spinner.Axis == "Z" then CFrame.Angles(0, 0, angle) else CFrame.Angles(0, angle, 0)
				spinner.Model:PivotTo(CFrame.new(0, math.sin(time + spinner.Phase) * spinner.Bob, 0) * spinner.Home * turn)
			end
		end
		local goal = math.clamp((eye.Z - NIGHT_FROM) / (NIGHT_TO - NIGHT_FROM), 0, 1)
		local forced = Workspace:GetAttribute("DayTime") :: number? -- vom Admin-Panel festgelegt
		if forced then
			night = -1 -- danach blendet die normale Tageszeit neu ein
			Lighting.ClockTime = forced
			Lighting.OutdoorAmbient = if forced < 6 or forced > 18 then NIGHT_AMBIENT else DAY_AMBIENT
		elseif night < 0 then
			night = goal
			Lighting.ClockTime = DAY_CLOCK + (NIGHT_CLOCK - DAY_CLOCK) * night
			Lighting.OutdoorAmbient = DAY_AMBIENT:Lerp(NIGHT_AMBIENT, night)
		elseif math.abs(goal - night) > 0.001 then
			night += (goal - night) * 0.12
			Lighting.ClockTime = DAY_CLOCK + (NIGHT_CLOCK - DAY_CLOCK) * night
			Lighting.OutdoorAmbient = DAY_AMBIENT:Lerp(NIGHT_AMBIENT, night)
		end
	end)
end

return Ambience
