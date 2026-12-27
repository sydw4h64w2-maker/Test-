--!strict
-- Belebt die Welt lokal (kostet kein Netzwerk): Pets, Nest-Eier und Angel-Effekte.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local PetBuilder = require(ReplicatedStorage.Shared.Builders.PetBuilder)
local PetPath = require(ReplicatedStorage.Shared.PetPath)
local Theme = require(script.Parent.UI.Theme)

local WorldAnimator = {}

local MAX_DISTANCE = 170

-- Pets in der Nähe sind voll ausgebaut, die übrigen bestehen aus wenigen Teilen und bewegen sich seltener neu
local TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local NEAR_COUNT, NEAR_DISTANCE = if TOUCH then 4 else 10, 45
local FAR_COUNT = if TOUCH then 30 else 60
local FAR_FRAMES = if TOUCH then 3 else 2 -- ferne Pets nur in jedem wievielten Bild bewegen

type Joint = { Weld: Weld, Base: CFrame, Name: string, Spin: number, Axis: string }
type Pet = {
	Walk: PetPath.Walk, Leg: PetPath.Leg?, Gait: typeof(Config.Movement.Gaits.Walk), Plot: number, Origin: CFrame,
	Yaw: number, -- Blickrichtung
	Skin: Model?, Look: string?, -- sichtbare Figur: "Near", "Far" oder keine
	Skip: number, -- Zeit seit der letzten Bewegung
	Spot: Vector3, Push: Vector3, -- aktuelle Stelle und Ausweichen vor anderen Pets
}
type Entry = { Model: Model, Root: BasePart, Home: CFrame, Joints: { Joint }, Phase: number, Label: TextLabel?, Prompt: ProximityPrompt?, Pet: Pet? }

local pets: { [Instance]: Entry } = {}
local eggs: { [Instance]: Entry } = {}
local rods: { [Instance]: Entry } = {} -- Angeln und Gehege: hier drehen sich nur einzelne Teile

local function findJoints(model: Instance): { Joint }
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
	return joints
end

local function makeEntry(model: Instance): Entry?
	local root = (model :: Model).PrimaryPart
	if not root then
		return nil
	end
	return { Model = model :: Model, Root = root, Home = root.CFrame, Joints = findJoints(model), Phase = math.random() * 10 }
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

local function spinJoints(entry: Entry, time: number, _: number?)
	for _, joint in entry.Joints do
		if joint.Spin ~= 0 then
			local angle = time * joint.Spin * 2 * math.pi
			joint.Weld.C0 = joint.Base * (if joint.Axis == "Z" then CFrame.Angles(0, 0, angle) else CFrame.Angles(0, angle, 0))
		end
	end
end

-- Liest aus den Attributen des Servers, wo und wie das Pet läuft
local function setupPet(entry: Entry)
	local model = entry.Model
	local function get(name: string): any
		return model:GetAttribute(name)
	end
	if not get("Since") then
		return
	end
	local movement = Config.Movement
	local gait = movement.Gaits[movement.Pets[get("PetId")] or "Walk"]
	entry.Pet = {
		Walk = { Level = get("Level"), Radius = PetPath.Radius({ Id = get("PetId"), Size = get("Size") }), Seed = get("Seed"), X = get("X"), Z = get("Z"), Since = get("Since"), Speed = gait.Speed },
		Gait = gait, Plot = get("Plot"), Origin = Config.Map.PlotCFrame(get("Plot")),
		Yaw = 0, Skip = math.random() * 0.03, Spot = Vector3.new(get("X"), 0, get("Z")), Push = Vector3.zero,
	}
end

-- Zieht einem Pet die Figur für die gewünschte Entfernung an; true = es wurde etwas gebaut
local function dress(entry: Entry, look: string?): boolean
	local pet = entry.Pet
	if not pet or pet.Look == look then
		return false
	end
	pet.Look = look
	local old = pet.Skin
	pet.Skin, entry.Joints = nil, {}
	if look then
		local skin = PetBuilder.Build(entry.Model:GetAttribute("Key") :: string, entry.Model:GetAttribute("Scale") :: number, look == "Far")
		entry.Joints = findJoints(skin);
		(skin.PrimaryPart :: BasePart).CFrame = entry.Root.CFrame
		skin.Parent = entry.Model -- verschwindet zusammen mit dem Pet
		pet.Skin = skin
	end
	if old then
		old:Destroy()
	end
	return look ~= nil
end

-- Verteilt die Fassungen: die nächsten Pets voll, dann die einfachen, ganz weit weg nichts
local function dressAll(eye: Vector3)
	local list: { { Entry: Entry, Distance: number } } = {}
	for _, entry in pets do
		if entry.Pet then
			table.insert(list, { Entry = entry, Distance = (entry.Root.CFrame.Position - eye).Magnitude })
		end
	end
	table.sort(list, function(a, b)
		return a.Distance < b.Distance
	end)
	for rank, item in list do
		-- wer schon voll ausgebaut ist, bleibt es etwas länger, sonst flackert es an der Grenze
		local spare = if (item.Entry.Pet :: Pet).Look == "Near" then 1 else 0
		local look = if rank <= NEAR_COUNT + spare * 2 and item.Distance < NEAR_DISTANCE + spare * 10 then "Near"
			elseif rank <= FAR_COUNT and item.Distance < MAX_DISTANCE then "Far"
			else nil
		if item.Entry.Model.Parent and dress(item.Entry, look) then
			task.wait() -- höchstens eine neue Figur je Bild
		end
	end
end

-- Pets weichen einander aus, statt durcheinander hindurch zu laufen
local function separate(entry: Entry, pet: Pet, position: Vector3, delta: number)
	local push = Vector3.zero
	for _, otherEntry in pets do
		local other = otherEntry.Pet
		if other and other ~= pet and other.Plot == pet.Plot then
			local away = pet.Spot - other.Spot
			local room, distance = (pet.Walk.Radius + other.Walk.Radius) * 1.3, away.Magnitude
			if distance < room then
				local direction = if distance > 0.05 then away.Unit else Vector3.new(math.cos(entry.Phase), 0, math.sin(entry.Phase))
				push += direction * (room - distance)
			end
		end
	end
	local wish = pet.Push * math.exp(-delta * 0.8) + push * math.min(1, delta * 4)
	if wish.Magnitude > 4 then
		wish = wish.Unit * 4
	end
	-- an Hindernissen nicht weiter ausweichen, sondern sanft auf den Weg zurück
	local spot = position + wish
	pet.Push = if PetPath.Free(pet.Walk.Level, spot.X, spot.Z, pet.Walk.Radius) then wish else pet.Push * math.exp(-delta * 6)
end

local function turn(from: number, to: number, share: number): number
	return from + ((to - from + math.pi) % (2 * math.pi) - math.pi) * share
end

local function animatePet(entry: Entry, time: number, delta: number)
	local pet = entry.Pet
	if not pet then
		return
	end
	pet.Skip += delta
	if pet.Look ~= "Near" and pet.Skip < delta * (FAR_FRAMES - 0.5) then
		return
	end
	delta, pet.Skip = math.min(pet.Skip, 0.1), 0
	local t, gait = time + entry.Phase, pet.Gait
	local now = Workspace:GetServerTimeNow()
	local index = PetPath.LegIndex(pet.Walk, now)
	local leg = pet.Leg
	if not leg or leg.Index ~= index then
		leg = PetPath.Leg(pet.Walk, index)
		pet.Leg = leg
	end
	local state = PetPath.At(pet.Walk, leg :: PetPath.Leg, now)
	separate(entry, pet, state.Position, delta)
	pet.Spot = state.Position + pet.Push

	local pace, sway, pitch, spin = state.Pace, 0, 0, 0
	local lift = gait.Lift + (if gait.Lift > 0 then math.sin(t * 2) * 0.3 else 0)
	local goal = pet.Yaw
	if pace > 0 then
		goal = math.atan2(-state.Direction.X, -state.Direction.Z) + (if gait.Sideways then math.pi / 2 else 0)
		lift += math.abs(math.sin(t * gait.Steps * 0.5)) * gait.Hop * pace
		sway = math.sin(t * gait.Steps * 0.5) * math.rad(gait.Sway) * pace
		pitch = if gait.Lift > 0 then math.rad(-6) * pace else 0
	else
		local player = Players.LocalPlayer.Character
		local root = player and player.PrimaryPart
		local toPlayer = root and pet.Origin:PointToObjectSpace(root.CFrame.Position) - pet.Spot
		if toPlayer and toPlayer.Magnitude < 10 and Vector2.new(toPlayer.X, toPlayer.Z).Magnitude > 1 then
			-- Spieler in der Nähe: hinschauen und sich freuen
			goal = math.atan2(-toPlayer.X, -toPlayer.Z)
			lift += math.max(0, math.sin(t * 7)) * 0.5
		else
			local mood, rest = PetPath.Hash(pet.Walk.Seed, state.Leg, 5), state.Rest
			if mood < 0.3 then -- zwei Freudensprünge
				lift += if rest > 0.8 and rest < 2 then math.abs(math.sin((rest - 0.8) / 0.6 * math.pi)) * 1.1 else 0
			elseif mood < 0.5 then -- Drehung im Sprung
				local share = math.clamp((rest - 0.8) / 0.8, 0, 1)
				spin, lift = share * 2 * math.pi, lift + math.sin(share * math.pi) * 1.2
			elseif mood < 0.75 then -- am Boden schnuppern
				pitch = if rest > 0.6 and rest < 4 then math.rad(-7) + math.sin(rest * 6) * 0.05 else 0
			end
			spin += math.sin(t * 0.45) * 0.35 * math.min(1, rest)
		end
	end
	pet.Yaw = turn(pet.Yaw, goal, 1 - math.exp(-delta * 7))
	entry.Root.CFrame = pet.Origin * CFrame.new(pet.Spot.X, PetPath.Floor + lift, pet.Spot.Z) * CFrame.Angles(0, pet.Yaw + spin, 0) * CFrame.Angles(pitch, 0, sway)
	if pet.Skin then
		(pet.Skin.PrimaryPart :: BasePart).CFrame = entry.Root.CFrame
	end

	local step = 0.06 + pace * 0.55
	local swing = t * gait.Steps
	local flap = if gait.Lift > 1 then 9 else 5
	for _, joint in entry.Joints do
		local name, offset = joint.Name, nil
		local part, limb = name:sub(1, 4), name:sub(1, 5) -- "LegFL2" bewegt sich wie "LegFL"
		if joint.Spin ~= 0 then
			offset = CFrame.Angles(0, time * joint.Spin * 2 * math.pi, 0)
		end
		if name == "WingL" or name == "WingR" then
			local side = if name == "WingL" then -1 else 1
			offset = CFrame.Angles(0, 0, side * (math.sin(t * flap) * 0.35 + 0.1))
		elseif name == "Tail" then
			offset = CFrame.Angles(math.sin(t * 2.1) * 0.1, math.sin(t * 4) * 0.3, 0)
		elseif part == "Head" then -- Zerberus: Head, Head2, Head3
			offset = CFrame.Angles(math.sin(t * 1.7) * 0.09, math.sin(t * 0.8 + #name) * 0.25, 0)
		elseif part == "ArmL" or part == "ArmR" then
			offset = CFrame.Angles(math.sin(t * 2 + (if part == "ArmL" then 0 else math.pi)) * 0.12 + math.sin(swing + (if part == "ArmL" then math.pi else 0)) * 0.35 * pace, 0, 0)
		elseif limb == "LegFL" or limb == "LegBR" then
			offset = CFrame.Angles(math.sin(swing) * step, 0, 0)
		elseif limb == "LegFR" or limb == "LegBL" then
			offset = CFrame.Angles(-math.sin(swing) * step, 0, 0)
		end
		if offset then
			joint.Weld.C0 = joint.Base * offset
		end
	end
end

local function animateEgg(entry: Entry, time: number, _: number)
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
	track("PenPet", pets, setupPet)
	track("NestEgg", eggs, setupEgg)
	track("FishingRod", rods)
	track("PenModel", rods)

	RunService.RenderStepped:Connect(function(delta: number)
		local camera = Workspace.CurrentCamera :: Camera
		local eye = camera.CFrame.Position
		local time = os.clock()
		local function each(store: { [Instance]: Entry }, animate: (Entry, number, number) -> ())
			for _, entry in store do
				if (entry.Root.CFrame.Position - eye).Magnitude < MAX_DISTANCE then
					animate(entry, time, math.min(delta, 0.1))
				end
			end
		end
		each(pets, animatePet)
		each(eggs, animateEgg)
		each(rods, spinJoints)
	end)
	task.spawn(function()
		while true do
			dressAll((Workspace.CurrentCamera :: Camera).CFrame.Position)
			task.wait(0.3)
		end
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
