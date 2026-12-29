--!strict
-- Kettensturm (Server): prüft den Einsatz, hält die Figur fest, verteilt Schaden.
local Players = game:GetService("Players")

local ordner = script.Parent :: Instance
local CFG = require(ordner:WaitForChild("Einstellungen") :: ModuleScript) :: any
local remote = ordner:WaitForChild("Ausloesen") :: RemoteEvent

-- echte Dauer bis zu einem Zeitpunkt der Animation, Zeitlupen eingerechnet
local function echt(t: number): number
	local r = t
	for _, z in CFG.ZEITLUPEN do
		if t > z[1] then
			r += math.min(z[2], (t - z[1]) / z[3]) * (1 - z[3])
		end
	end
	return r
end
local EINSCHLAG: number, DAUER: number, ERSTARREN: number = echt(CFG.EINSCHLAG), echt(CFG.DAUER), echt(CFG.ERSTARREN)

local naechster: { [Player]: number } = {}

local function bodenUnter(punkt: Vector3, ignorieren: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignorieren
	local treffer = workspace:Raycast(punkt, Vector3.new(0, -150, 0), params)
	return if treffer then treffer.Position else nil
end

-- hält alle Gegner im Umkreis fest; die Rückgabe löst sie wieder
local function einfrieren(angreifer: Model, mitte: Vector3): () -> ()
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { angreifer }
	local fest: { BasePart } = {}
	for _, teil in workspace:GetPartBoundsInRadius(mitte, CFG.RADIUS, params) do
		local model = teil:FindFirstAncestorOfClass("Model")
		local hum = model and model:FindFirstChildOfClass("Humanoid")
		local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if model and hum and root and hum.Health > 0 and not root.Anchored and (CFG.SPIELER_TREFFEN or not Players:GetPlayerFromCharacter(model)) then
			root.Anchored = true
			table.insert(fest, root)
		end
	end
	return function()
		for _, root in fest do
			if root.Parent then
				root.Anchored = false
			end
		end
	end
end

local function einschlag(angreifer: Model, mitte: Vector3)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { angreifer }
	local schon: { [Model]: boolean } = {}

	for _, teil in workspace:GetPartBoundsInRadius(mitte, CFG.RADIUS, params) do
		local model = teil:FindFirstAncestorOfClass("Model")
		local hum = model and model:FindFirstChildOfClass("Humanoid")
		if model and hum and not schon[model] and hum.Health > 0 then
			schon[model] = true
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			local istSpieler = Players:GetPlayerFromCharacter(model) ~= nil
			if root and (CFG.SPIELER_TREFFEN or not istSpieler) then
				local weg = root.Position - mitte
				local flach = Vector3.new(weg.X, 0, weg.Z)
				local naehe = 1 - math.clamp(flach.Magnitude / CFG.RADIUS, 0, 1)
				local richtung = if flach.Magnitude > 0.1 then flach.Unit else Vector3.new(0, 0, -1)
				if not root.Anchored then
					hum.PlatformStand = true
					root.AssemblyLinearVelocity = richtung * (20 + 20 * naehe) + Vector3.new(0, 45, 0)
					root.AssemblyAngularVelocity = Vector3.new(6, 3, 8)
					task.delay(2.5, function()
						if hum.Parent and hum.Health > 0 then
							hum.PlatformStand = false
						end
					end)
				end
				hum:TakeDamage(CFG.SCHADEN * (0.5 + 0.5 * naehe))
			end
		end
	end
end

remote.OnServerEvent:Connect(function(spieler: Player)
	local jetzt = os.clock()
	if jetzt < (naechster[spieler] or 0) then
		return
	end
	local char = spieler.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (char and hum and root) or hum.Health <= 0 or root.Anchored then
		return
	end
	local boden = bodenUnter(root.Position, { char })
	if not boden or hum.FloorMaterial == Enum.Material.Air then
		return -- nur vom Boden aus
	end
	naechster[spieler] = jetzt + math.max(CFG.ABKLINGZEIT, DAUER + 0.5)

	-- Basis: Fußpunkt der Figur, Blickrichtung nur um die Hochachse
	local blick = root.CFrame.LookVector
	local flach = Vector3.new(blick.X, 0, blick.Z)
	flach = if flach.Magnitude > 0.01 then flach.Unit else Vector3.new(0, 0, -1)
	local basis = CFrame.lookAt(boden, boden + flach)
	local ziel = basis * Vector3.new(0, 0, -CFG.ENTFERNUNG)
	local zielBoden = bodenUnter(ziel + Vector3.new(0, 30, 0), { char }) or ziel
	local hoehe = math.clamp(zielBoden.Y - boden.Y, -25, 25)
	ziel += Vector3.new(0, hoehe, 0)

	hum:UnequipTools()
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	remote:FireAllClients(char, basis, hoehe)

	local loesen: (() -> ())?
	task.delay(ERSTARREN, function()
		if char.Parent and hum.Health > 0 then
			loesen = einfrieren(char, ziel)
		end
	end)
	task.delay(EINSCHLAG, function()
		if loesen then
			loesen() -- auch dann, wenn der Angreifer inzwischen besiegt wurde
		end
		if char.Parent and hum.Health > 0 then
			einschlag(char, ziel)
		end
	end)
	task.delay(DAUER, function()
		if root.Parent then
			root.Anchored = false
		end
	end)
end)

Players.PlayerRemoving:Connect(function(spieler)
	naechster[spieler] = nil
end)

-- Test-Gegner -------------------------------------------------------------
if CFG.TEST_GEGNER then
	local PLAETZE = { { 0, -62 }, { -16, -56 }, { 17, -58 }, { -9, -74 }, { 11, -76 } }

	local function stelleAuf(cf: CFrame)
		local aussehen = Instance.new("HumanoidDescription") -- dunkel und rot, damit man sie auf dem Schnee gut sieht
		aussehen.HeadColor = Color3.fromRGB(214, 168, 134)
		aussehen.TorsoColor = Color3.fromRGB(150, 32, 28)
		for _, k in { "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
			(aussehen :: any)[k] = Color3.fromRGB(52, 53, 62)
		end
		local ok, figur = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(
				aussehen,
				Enum.HumanoidRigType.R6
			)
		end)
		if not ok then
			warn("Kettensturm: Test-Gegner konnte nicht erstellt werden:", figur)
			return
		end
		figur.Name = "Testgegner"
		figur:PivotTo(cf)
		figur.Parent = workspace
		local hum = figur:FindFirstChildOfClass("Humanoid") :: Humanoid
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		local root = figur:FindFirstChild("HumanoidRootPart") :: BasePart
		root:SetNetworkOwner(nil)
		hum.Died:Once(function()
			task.wait(6)
			figur:Destroy()
			stelleAuf(cf)
		end)
	end

	task.spawn(function()
		local spieler = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
		local char = spieler.Character or spieler.CharacterAdded:Wait()
		local root = char:WaitForChild("HumanoidRootPart") :: BasePart
		task.wait(1.5)
		if workspace:FindFirstChild("Testgegner") then
			return -- eine andere Fähigkeit hat schon welche aufgestellt
		end
		local start = root.CFrame
		for _, p in PLAETZE do
			local ort = (start * CFrame.new(p[1], 0, p[2])).Position
			local boden = bodenUnter(ort + Vector3.new(0, 20, 0), {})
			if boden then
				local pos = boden + Vector3.new(0, 3.1, 0)
				stelleAuf(CFrame.lookAt(pos, Vector3.new(start.X, pos.Y, start.Z)))
			end
		end
	end)
end
