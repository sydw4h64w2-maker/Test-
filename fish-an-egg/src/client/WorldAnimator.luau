--!strict
-- Belebt die Welt lokal (kostet kein Netzwerk): Pets, Nest-Eier und Angel-Effekte.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Theme = require(script.Parent.UI.Theme)

local WorldAnimator = {}

local MAX_DISTANCE = 170

type Joint = { Weld: Weld, Base: CFrame, Name: string, Spin: number, Axis: string }
type Entry = { Model: Model, Root: BasePart, Home: CFrame, Joints: { Joint }, Phase: number, Label: TextLabel?, Prompt: ProximityPrompt? }

local pets: { [Instance]: Entry } = {}
local eggs: { [Instance]: Entry } = {}
local rods: { [Instance]: Entry } = {} -- Angeln und Gehege: hier drehen sich nur einzelne Teile

local function makeEntry(model: Instance): Entry?
	local root = (model :: Model).PrimaryPart
	if not root then
		return nil
	end
	local joints: { Joint } = {}
	for _, weld in model:GetDescendants() do
		if weld:IsA("Weld") and weld.Name == "Joint" and weld.Parent then
			table.insert(joints, {
				Weld = weld, Base = weld.C0, Name = weld.Parent.Name,
				Spin = weld.Parent:GetAttribute("Spin") :: number? or 0,
				Axis = weld.Parent:GetAttribute("Axis") :: string? or "Y",
			})
		end
	end
	return { Model = model :: Model, Root = root, Home = root.CFrame, Joints = joints, Phase = math.random() * 10 }
end

local function track(tag: string, store: { [Instance]: Entry }, setup: ((Entry) -> ())?)
	local function add(instance: Instance)
		-- Modelle kommen in Teilen an; einen Moment warten, bis alles da ist
		task.wait(0.1)
		local entry = instance.Parent and makeEntry(instance)
		if entry then
			if setup then
				setup(entry)
			end
			store[instance] = entry
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
		store[instance] = nil
	end)
	for _, instance in CollectionService:GetTagged(tag) do
		task.spawn(add, instance)
	end
end

local function setupEgg(entry: Entry)
	local gui = Theme.New("BillboardGui", {
		Name = "Timer", Size = UDim2.fromScale(5, 1.5), StudsOffsetWorldSpace = Vector3.new(0, if Config.Eggs[entry.Model:GetAttribute("EggId") :: string].Neon then 8.2 else 6.6, 0), MaxDistance = 60, LightInfluence = 0, Parent = entry.Root,
	})
	entry.Label = Theme.Text({ Size = UDim2.fromScale(1, 1), Text = "", Parent = gui })
	entry.Prompt = entry.Root:FindFirstChild("HatchPrompt") :: ProximityPrompt?
end

local function spinJoints(entry: Entry, time: number)
	for _, joint in entry.Joints do
		if joint.Spin ~= 0 then
			local angle = time * joint.Spin * 2 * math.pi
			joint.Weld.C0 = joint.Base * (if joint.Axis == "Z" then CFrame.Angles(0, 0, angle) else CFrame.Angles(0, angle, 0))
		end
	end
end

local function animatePet(entry: Entry, time: number)
	local t = time + entry.Phase
	-- alle paar Sekunden ein kleiner Hüpfer, sonst ruhiges Umsehen
	local cycle = t % 6
	local hop = if cycle < 0.9 then math.abs(math.sin(cycle / 0.45 * math.pi)) * 0.9 else 0
	entry.Root.CFrame = entry.Home * CFrame.new(math.sin(t * 0.5) * 0.6, hop, math.cos(t * 0.4) * 0.5) * CFrame.Angles(0, math.sin(t * 0.45) * 0.6, 0)
	local step = if cycle < 0.9 then 0.6 else 0.06
	for _, joint in entry.Joints do
		local name, offset = joint.Name, nil
		local part, leg = name:sub(1, 4), name:sub(1, 5) -- "LegFL2" bewegt sich wie "LegFL"
		if joint.Spin ~= 0 then
			offset = CFrame.Angles(0, time * joint.Spin * 2 * math.pi, 0)
		end
		if name == "WingL" or name == "WingR" then
			local side = if name == "WingL" then -1 else 1
			offset = CFrame.Angles(0, 0, side * (math.sin(t * 5) * 0.35 + 0.1))
		elseif name == "Tail" then
			offset = CFrame.Angles(math.sin(t * 2.1) * 0.1, math.sin(t * 4) * 0.3, 0)
		elseif part == "Head" then -- Zerberus: Head, Head2, Head3
			offset = CFrame.Angles(math.sin(t * 1.7) * 0.09, math.sin(t * 0.8 + #name) * 0.25, 0)
		elseif part == "ArmL" or part == "ArmR" then
			offset = CFrame.Angles(math.sin(t * 2 + (if part == "ArmL" then 0 else math.pi)) * 0.12, 0, 0)
		elseif leg == "LegFL" or leg == "LegBR" then
			offset = CFrame.Angles(math.sin(t * 9) * step, 0, 0)
		elseif leg == "LegFR" or leg == "LegBL" then
			offset = CFrame.Angles(-math.sin(t * 9) * step, 0, 0)
		end
		if offset then
			joint.Weld.C0 = joint.Base * offset
		end
	end
end

local function animateEgg(entry: Entry, time: number)
	local ready = os.time() >= (entry.Model:GetAttribute("ReadyAt") :: number? or 0)
	spinJoints(entry, time) -- Ringe goldener Eier
	if ready then
		-- fertiges Ei wackelt ungeduldig
		local pulse = math.max(0, math.sin(time * 2 + entry.Phase))
		local tilt = math.sin(time * 26) * 0.14 * pulse
		entry.Root.CFrame = entry.Home * CFrame.Angles(0, 0, tilt)
	end
end

local function updateEggText(entry: Entry)
	local left = (entry.Model:GetAttribute("ReadyAt") :: number? or 0) - os.time()
	local own = entry.Model:GetAttribute("OwnerId") == Players.LocalPlayer.UserId
	if entry.Label then
		entry.Label.Text = if left > 0 then "⏳ " .. Format.Time(left) else "Bereit!"
		entry.Label.TextColor3 = if left > 0 then Theme.White else Theme.Yellow
	end
	if entry.Prompt then
		entry.Prompt.Enabled = own and left <= 0
	end
end

function WorldAnimator.Start()
	track("PenPet", pets)
	track("NestEgg", eggs, setupEgg)
	track("FishingRod", rods)
	track("PenModel", rods)

	RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera :: Camera
		local eye = camera.CFrame.Position
		local time = os.clock()
		local function each(store: { [Instance]: Entry }, animate: (Entry, number) -> ())
			for _, entry in store do
				if (entry.Root.Position - eye).Magnitude < MAX_DISTANCE then
					animate(entry, time)
				end
			end
		end
		each(pets, animatePet)
		each(eggs, animateEgg)
		each(rods, spinJoints)
	end)
	task.spawn(function()
		while true do
			for _, entry in eggs do
				updateEggText(entry)
			end
			task.wait(0.5)
		end
	end)
end

return WorldAnimator
