--!strict
-- Eier-Regen: Der Server hängt die Eier in den Himmel, hier fallen sie zur festgelegten Zeit herunter und hüpfen am Boden.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local EventFx = {}

local eggs: { [Model]: { Root: BasePart, Home: CFrame } } = {}

-- Höhe über dem Boden, `time` Sekunden nach dem Start
function EventFx.Height(time: number): number
	local info = Config.Admin.Rain
	if time <= 0 then
		return info.Height
	elseif time < info.Fall then
		return info.Height * (1 - (time / info.Fall) ^ 2)
	end
	local after = time - info.Fall
	return math.abs(math.sin(after * 5)) * (0.5 + 5 * math.exp(-after * 2.5))
end

function EventFx.Start()
	local function add(instance: Instance)
		task.wait(0.1) -- Modelle kommen in Teilen an
		local root = (instance :: Model).PrimaryPart
		if root then
			eggs[instance :: Model] = { Root = root, Home = root.CFrame - Vector3.new(0, Config.Admin.Rain.Height, 0) }
		end
	end
	CollectionService:GetInstanceAddedSignal("RainEgg"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("RainEgg"):Connect(function(instance)
		eggs[instance :: Model] = nil
	end)
	for _, instance in CollectionService:GetTagged("RainEgg") do
		task.spawn(add, instance)
	end
	RunService.RenderStepped:Connect(function()
		local now = Workspace:GetServerTimeNow()
		for model, egg in eggs do
			local time = now - (model:GetAttribute("Falls") :: number? or 0)
			egg.Root.CFrame = egg.Home * CFrame.new(0, EventFx.Height(time), 0) * CFrame.Angles(0, time * 2, 0)
		end
	end)
end

return EventFx
