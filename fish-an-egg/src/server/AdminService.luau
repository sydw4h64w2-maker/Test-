--!strict
-- Admin-Panel, Server-Seite: prüft bei JEDER Aktion, ob der Absender Admin ist, und führt sie aus.
-- Der Client schickt nur Wünsche; wer kein Admin ist, bekommt immer eine Absage.
local CollectionService = game:GetService("CollectionService")
local GroupService = game:GetService("GroupService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)
local EggBuilder = require(Shared.Builders.EggBuilder)
local Creature = require(Shared.Builders.Creature)
local IconShapes = require(Shared.Builders.IconShapes)
local Sculpt = require(Shared.Builders.Sculpt)
local TextFont = require(Shared.TextFont)
local CharacterService = require(script.Parent.CharacterService)
local CodeService = require(script.Parent.CodeService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FishingService = require(script.Parent.FishingService)
local BossService = require(script.Parent.BossService)
local IndexService = require(script.Parent.IndexService)
local Loot = require(script.Parent.Loot)
local PenService = require(script.Parent.PenService)
local PondService = require(script.Parent.PondService)
local RankService = require(script.Parent.RankService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile
type Action = (admin: Profile, target: Profile, ...any) -> (boolean, any?)

local AdminService = {}

local MAX_VALUE = 1e300
local random = Random.new()
local events: { [string]: { Factor: number, Ends: number } } = {}
local history: { string } = {} -- letzte Aktionen, neueste zuerst
local titlePerks: { [string]: { [string]: any } } = {} -- im Panel eingestellte Boni je Titel
local perksDirty = false -- noch nicht gespeichert
local defaultPerks: { [string]: { [string]: any } } = { [Config.Admin.OwnTitle] = {} }
for _, title in Config.Admin.Titles do
	defaultPerks[title.Name] = title.Perks
end
local rain: { { Model: Model, Give: (Profile) -> boolean, Position: Vector3, From: number, Until: number } } = {}

local function checkAdmin(player: Player): boolean
	if RunService:IsStudio() or table.find(Config.Admin.UserIds, player.UserId) then
		return true
	end
	if game.CreatorType == Enum.CreatorType.Group then
		local ok, group: any = pcall(function()
			return GroupService:GetGroupInfoAsync(game.CreatorId)
		end)
		return ok and group.Owner ~= nil and group.Owner.Id == player.UserId
	end
	return player.UserId == game.CreatorId
end

local function count(map: any): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

local function amountOf(value: any): number?
	return if type(value) == "number" and value == value and value >= 0 then math.min(value, MAX_VALUE) else nil
end

-- Ganze Zahl von 1 bis MaxGift
local function giftOf(value: any): number
	return math.clamp(math.floor(amountOf(value) or 1), 1, Config.Admin.MaxGift)
end

local NO_FILTER = "Roblox konnte den Text nicht prüfen, versuche es nochmal"

-- Text von Spielern darf nur gefiltert an andere gehen
local function filter(admin: Profile, text: string): string?
	local ok, clean = pcall(function()
		return TextService:FilterStringAsync(text, admin.Player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then clean else nil
end

local function goldEgg(zoneId: string): string
	for eggId, egg in Config.Eggs do
		if egg.Zone == zoneId and egg.Rarity ~= "Common" then
			return eggId
		end
	end
	return "MeadowRareEgg"
end

local function rootOf(profile: Profile): BasePart?
	local character = profile.Player.Character
	return character and character.PrimaryPart
end

local function refresh(profile: Profile)
	PenService.Render(profile)
	PondService.Render(profile)
end

----------------------------------------------------------------- Aktionen für einen Spieler oder alle

local actions: { [string]: Action } = {}

local LIMITS = { Money = MAX_VALUE, Strength = MAX_VALUE, Rebirths = 200 }

-- mode "Set" ersetzt den Wert, sonst kommt er dazu
function actions.Value(_, target, field: any, value: any, mode: any)
	local limit = if type(field) == "string" then (LIMITS :: any)[field] else nil
	local amount = amountOf(value)
	if not limit or not amount then
		return false, "Ungültige Zahl"
	end
	if field == "Rebirths" then
		amount = math.floor(amount)
		if amount > limit then
			return false, `Höchstens {limit} Rebirths, schreibe links eine kleinere Zahl`
		end
	end
	local data = target.Data
	data[field] = math.min(if mode == "Set" then amount else data[field] + amount, limit)
	DataService.Mark(target, field)
	refresh(target)
	return true, (if mode == "Set" then "Gesetzt: " else "+") .. Format.Short(amount)
end

local LEVELS = { PenLevel = Config.Pen :: any, HatchLevel = Config.Hatchery :: any, PondLevel = Config.Ponds :: any }

local function maxLevel(target: Profile, field: string)
	target.Data[field] = #LEVELS[field]
	DataService.Mark(target, field)
end

local function allRods(target: Profile)
	local data = target.Data
	for _, rod in Config.Rods do
		data.Rods[rod.Id] = true
	end
	data.EquippedRod = Config.Rods[#Config.Rods].Id
	DataService.Mark(target, "Rods", "EquippedRod")
end

function actions.Max(_, target, what: any)
	if what == "Rods" then
		allRods(target)
	elseif what == "ShopRod" then
		target.Data.Rods[Config.ShopRod.Id] = true
		target.Data.EquippedRod = Config.ShopRod.Id
		DataService.Mark(target, "Rods", "EquippedRod")
	elseif what == "All" then
		allRods(target)
		for field in LEVELS do
			maxLevel(target, field :: any)
		end
	elseif type(what) == "string" and LEVELS[what] then
		maxLevel(target, what)
	else
		return false, "Unbekannt"
	end
	refresh(target)
	return true, "Fertig ausgebaut"
end

function actions.FinishEggs(_, target)
	local changed = false
	for _, egg in target.Data.Eggs do
		if egg.Nest and egg.ReadyAt > os.time() then
			egg.ReadyAt = os.time()
			changed = true
		end
	end
	if not changed then
		return false, "Dort brütet gerade kein Ei"
	end
	DataService.Mark(target, "Eggs")
	PenService.RefreshEggs(target)
	return true, "Eier sind fertig"
end

function actions.GiveEgg(_, target, eggId: any, amount: any)
	if type(eggId) ~= "string" or not Config.Eggs[eggId] then
		return false, "Unbekanntes Ei"
	end
	local free = Config.Game.Limits.MaxEggs - count(target.Data.Eggs)
	if free <= 0 then
		return false, "Eier-Rucksack ist voll"
	end
	local total = math.min(giftOf(amount), free)
	for _ = 1, total do
		FishingService.GiveEgg(target, eggId)
	end
	return true, `{total}x {Config.Eggs[eggId].Name}`
end

-- Ei, aus dem dieses Pet am ehesten schlüpft, und seine Chance darin; Boss-Pets haben kein Ei
local function sourceOf(petId: string): (string?, number)
	if Config.Boss.ByPet[petId] then
		return nil, 1 / Config.Boss.PetOneIn
	end
	local bestEgg, best = "", 0
	for eggId, egg in Config.Eggs do
		for _, entry in Formulas.Chances(egg.Pets, 1) do
			if entry.Id == petId and entry.Chance > best then
				bestEgg, best = eggId, entry.Chance
			end
		end
	end
	return bestEgg, best
end

-- show: mit Schlupf-Animation (dann genau ein Pet)
function actions.GivePet(_, target, petId: any, sizeId: any, amount: any, show: any)
	local size = if type(sizeId) == "string" then Config.Sizes.ById[sizeId] else nil
	if type(petId) ~= "string" or not Config.Pets[petId] or not size then
		return false, "Unbekanntes Pet"
	end
	local data = target.Data
	local free = Config.Game.Limits.MaxPets - count(data.Pets)
	if free <= 0 then
		return false, "Zu viele Pets"
	end
	local total = if show == true then 1 else math.min(giftOf(amount), free)
	local isNew = not data.Index[petId]
	for _ = 1, total do
		data.Pets[DataService.NewUid(target)] = { Id = petId, Size = if size.Order > 1 then size.Id else nil }
	end
	data.Index[petId] = (data.Index[petId] or 0) + total
	DataService.Mark(target, "Pets", "Index")
	if show == true then
		local eggId, petChance = sourceOf(petId)
		local sizeChance = 1
		for _, entry in Formulas.Chances(Config.Sizes.List :: any, 1) do
			sizeChance = if entry.Id == size.Id then entry.Chance else sizeChance
		end
		local luckyMax = Config.Game.Reveal.LuckyMax
		Net.Events.PetHatched:FireClient(target.Player, {
			Egg = eggId, Pet = petId, Size = size.Id, New = isNew, Placed = false, Chance = petChance * sizeChance,
			Lucky = luckyMax - math.floor(random:NextNumber() * math.min(petChance, 1) * luckyMax),
		})
	end
	return true, `{total}x {Formulas.PetName({ Id = petId, Size = size.Id })}`
end

function actions.Save(_, target)
	if not DataService.SaveNow(target) then
		return false, "Speichern hat nicht geklappt"
	end
	return true, "Gespeichert"
end

----------------------------------------------------------------- Spass mit Figuren

local NO_BODY = "Gerade keine Figur da"

function actions.Scale(_, target, scale: any)
	local character = target.Player.Character
	for _, entry in Config.Admin.Scales do
		if entry.Scale == scale and character then
			character:ScaleTo(scale)
			return true, `Grösse: {entry.Name}`
		end
	end
	return false, NO_BODY
end

local function showTitle(profile: Profile)
	local character = profile.Player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("AdminTitle")
	if old then
		old:Destroy()
	end
	local name = profile.Data.Title
	if name ~= "" then
		local title = Config.Admin.TitleOf(name)
		local gui = Instance.new("BillboardGui")
		gui.Name = "AdminTitle"
		gui.Size = UDim2.fromScale(8, 1.5)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
		gui.MaxDistance = 120
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.FontFace = TextFont
		label.TextScaled = true
		label.Text = `{title.Icon} {name}`
		label.TextColor3 = Color3.new(1, 1, 1)
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(title.Color, title.Fade)
		gradient.Rotation = 90
		gradient.Parent = label
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Parent = label
		label.Parent = gui
		gui.Parent = head
	end
	RankService.ShowTags(profile) -- rücken über den Titel
end

function actions.Speed(_, target, factor: any)
	local character = target.Player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	for _, entry in Config.Admin.Speeds do
		if entry.Factor == factor and humanoid then
			humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed * factor * (target.Passes.Perks and target.Passes.Perks.Speed or 1)
			return true, `Tempo: {entry.Name}`
		end
	end
	return false, NO_BODY
end

-- Kleines Zufallsgeschenk
function actions.Surprise(_, target)
	local kind = random:NextInteger(1, 3)
	local text
	if kind == 1 then
		local amount = math.max(5000, EconomyService.Income(target) * 300)
		EconomyService.AddMoney(target, amount)
		text = Format.Money(amount)
	elseif kind == 2 then
		local amount = math.max(200, target.Data.Strength * 0.1)
		EconomyService.AddStrength(target, amount)
		text = `{Format.Short(amount)} Kraft`
	else
		if count(target.Data.Eggs) >= Config.Game.Limits.MaxEggs then
			return false, "Eier-Rucksack ist voll"
		end
		-- Gold-Ei aus der weitesten Welt, die der Spieler erreicht
		local zone = Formulas.ZoneAt(Formulas.ThrowDistance(target.Data.Strength, Config.Game.Throw.PerfectFactor))
		local eggId = goldEgg(zone.Id)
		FishingService.GiveEgg(target, eggId)
		text = Config.Eggs[eggId].Name
	end
	Net.Events.Body:FireClient(target.Player, "Confetti")
	Remotes.Notify(target.Player, `Überraschung: {text}!`, "Success")
	return true, `Überraschung: {text}`
end

local EFFECTS: { [string]: (Model, BasePart) -> Instance } = {
	Fire = function(_, root)
		local fire = Instance.new("Fire")
		fire.Size, fire.Heat = 7, 8
		fire.Parent = root
		return fire
	end,
	Sparkles = function(_, root)
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 220, 90)
		sparkles.Parent = root
		return sparkles
	end,
	Rainbow = function(character)
		local glow = Instance.new("Highlight")
		glow.FillTransparency = 0.45
		glow.OutlineColor = Color3.new(1, 1, 1)
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Parent = character
		CollectionService:AddTag(glow, "RainbowFx") -- die Farbe wechselt client/ShowFx.luau
		return glow
	end,
	Light = function(_, root)
		local light = Instance.new("PointLight")
		light.Range, light.Brightness = 26, 5
		light.Color = Color3.fromRGB(255, 235, 170)
		light.Parent = root
		return light
	end,
}

----------------------------------------------------------------- Boni der Titel

local function validPerk(kind: any, value: any): boolean
	if kind == "Effect" then
		return value == "" or type(value) == "string" and EFFECTS[value] ~= nil
	end
	for _, perk in Config.Admin.Perks do
		if perk.Id == kind then
			return table.find(Config.Admin.PerkFactors, value) ~= nil
		end
	end
	return false
end

-- Name, unter dem die Boni eines Titels stehen
local function perkKey(title: string): string
	return if defaultPerks[title] then title else Config.Admin.OwnTitle
end

local function perksOf(title: string): { [string]: any }
	local key = perkKey(title)
	return titlePerks[key] or defaultPerks[key]
end

-- Tempo, Sprung und Effekt der Figur; Geld, Kraft, Glück und Brüten rechnet Formulas.Boost
local function applyBody(profile: Profile)
	local perks = profile.Passes.Perks or {}
	local character, root = profile.Player.Character, rootOf(profile)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not humanoid then
		return
	end
	humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed * (perks.Speed or 1)
	humanoid.JumpHeight = StarterPlayer.CharacterJumpHeight * (perks.Jump or 1)
	humanoid.JumpPower = StarterPlayer.CharacterJumpPower * math.sqrt(perks.Jump or 1)
	for _, item in character:GetDescendants() do
		if item:GetAttribute("TitleEffect") then
			item:Destroy()
		end
	end
	local effect = EFFECTS[perks.Effect or ""]
	if effect then
		effect(character, root):SetAttribute("TitleEffect", true)
	end
end

local function applyPerks(profile: Profile)
	local title = profile.Data.Title
	profile.Passes.Perks = if title ~= "" then table.clone(perksOf(title)) else nil
	DataService.Mark(profile, "Passes")
	applyBody(profile)
	PenService.Render(profile) -- Einkommen auf dem Tor-Schild
end

-- Admins sehen im Panel die Boni aller Titel
local function sharePerks()
	local all = {}
	for name in defaultPerks do
		all[name] = table.clone(perksOf(name))
	end
	for _, profile in DataService.All() do
		if profile.Passes.Admin then
			profile.Passes.TitlePerks = all
			DataService.Mark(profile, "Passes")
		end
	end
end

-- "2x Geld, 1,5x Tempo"
local function describe(title: string): string
	local perks, parts = perksOf(title), {}
	for _, perk in Config.Admin.Perks do
		if (perks[perk.Id] or 1) ~= 1 then
			table.insert(parts, `{Format.Short(perks[perk.Id])}x {perk.Name}`)
		end
	end
	return table.concat(parts, ", ")
end

local function setTitle(profile: Profile, name: string)
	profile.Data.Title = name
	profile.Player:SetAttribute("Title", if name ~= "" then name else nil) -- für Chat und Spielerliste
	DataService.Mark(profile, "Title")
	showTitle(profile)
	applyPerks(profile)
end

local function giveTitle(profile: Profile, name: string)
	setTitle(profile, name)
	local bonus = describe(name)
	Remotes.Notify(profile.Player, `Neuer Titel: {Config.Admin.TitleOf(name).Icon} {name}{if bonus ~= "" then ` ({bonus})` else ""}`, "Success")
end

-- Liest, was andere Server oder frühere Besuche eingestellt haben
local function loadPerks()
	local ok, saved = DataService.ReadShared("TitlePerks")
	if not ok or type(saved) ~= "table" or perksDirty then
		return
	end
	local clean = {}
	for name, perks in saved do
		if defaultPerks[name] and type(perks) == "table" then
			clean[name] = {}
			for kind, value in perks do
				if validPerk(kind, value) then
					clean[name][kind] = value
				end
			end
		end
	end
	titlePerks = clean
	sharePerks()
	for _, profile in DataService.All() do
		if profile.Data.Title ~= "" then
			applyPerks(profile)
		end
	end
end

-- Bleibt im Spielstand gespeichert; "" nimmt den Titel weg
function actions.Title(_, target, name: any)
	if name == "" then
		setTitle(target, "")
		return true, "Titel entfernt"
	end
	for _, entry in Config.Admin.Titles do
		if entry.Name == name then
			giveTitle(target, name)
			return true, `Titel: {entry.Icon} {name}`
		end
	end
	return false, "Unbekannter Titel"
end

-- Selbst geschriebener Titel, muss durch den Textfilter
function actions.OwnTitle(admin, target, text: any)
	if type(text) ~= "string" or not text:find("%S") or (utf8.len(text) or 99) > Config.Admin.MaxTitle then
		return false, `Schreibe einen Titel (höchstens {Config.Admin.MaxTitle} Zeichen)`
	end
	local clean = filter(admin, text)
	if not clean then
		return false, NO_FILTER
	elseif clean:find("##") then
		return false, "Diesen Titel erlaubt Roblox nicht"
	end
	giveTitle(target, clean)
	return true, `Titel: {clean}`
end

-- Nochmal gedrückt geht der Effekt wieder aus; "None" entfernt alle
function actions.Effect(_, target, name: any)
	local character, root = target.Player.Character, rootOf(target)
	if not character or not root then
		return false, NO_BODY
	end
	if type(name) ~= "string" or name ~= "None" and not EFFECTS[name] then
		return false, "Unbekannter Effekt"
	end
	local had = false
	for _, item in character:GetDescendants() do
		local effect = item:GetAttribute("AdminEffect")
		if effect and (name == "None" or effect == name) then
			had = true
			item:Destroy()
		end
	end
	if name ~= "None" and not had then
		EFFECTS[name](character, root):SetAttribute("AdminEffect", name)
		return true, "Effekt an"
	end
	return true, "Effekt aus"
end

local BODY = { Fling = "Guten Flug!", Spin = "Drehwurm!", Dance = "Es wird getanzt" }

function actions.Body(_, target, name: any)
	local text = if type(name) == "string" then (BODY :: any)[name] else nil
	if not text or not rootOf(target) then
		return false, NO_BODY
	end
	Net.Events.Body:FireClient(target.Player, name)
	return true, text
end

function actions.Blast(_, target)
	local root = rootOf(target)
	if not root then
		return false, NO_BODY
	end
	local blast = Instance.new("Explosion")
	blast.BlastPressure = 0 -- nur Optik, niemand wird verletzt
	blast.DestroyJointRadiusPercent = 0
	blast.Position = root.Position
	blast.Parent = Workspace
	Net.Events.Body:FireClient(target.Player, "Fling")
	return true, "BUMM!"
end

function actions.Freeze(admin, target, on: any)
	local root = rootOf(target)
	if admin == target then
		return false, "Dich selbst frierst du besser nicht ein"
	end
	if not root then
		return false, NO_BODY
	end
	root.Anchored = on == true
	return true, if on == true then "Eingefroren" else "Aufgetaut"
end

-- Bringt Spieler an einen Ort oder ans Ufer einer Welt
function actions.Place(_, target, place: any)
	local character = target.Player.Character
	local goal = CharacterService.Destination(target, place)
	for _, zone in Config.Zones do
		if zone.Id == place then
			local z = (zone.From + zone.To) / 2
			goal = CFrame.lookAt(Vector3.new(Config.Map.LakeHalfWidth + 5, 7, z), Vector3.new(0, 7, z + 12))
		end
	end
	if not character or not rootOf(target) or not goal then
		return false, "Ziel nicht verfügbar"
	end
	character:PivotTo(goal)
	return true, "Angekommen"
end

----------------------------------------------------------------- Aktionen nur für einen einzelnen Spieler

local single: { [string]: Action } = {}

local function moveTo(who: Profile, goal: Profile): (boolean, any?)
	local character, root = who.Player.Character, rootOf(goal)
	if who == goal then
		return false, "Wähle links einen anderen Spieler"
	end
	if not character or not rootOf(who) or not root then
		return false, "Gerade keine Figur da"
	end
	character:PivotTo(root.CFrame * CFrame.new(0, 1, 5))
	return true, "Teleportiert"
end

function single.Goto(admin, target)
	return moveTo(admin, target)
end

function single.Bring(admin, target)
	return moveTo(target, admin)
end

function single.Kick(admin, target)
	if admin == target then
		return false, "Dich selbst kannst du nicht rauswerfen"
	end
	target.Player:Kick("Ein Admin hat dich von diesem Server entfernt.")
	return true, "Rausgeworfen"
end

function single.Reset(_, target)
	DataService.Reset(target)
	IndexService.Refresh(target)
	refresh(target)
	return true, "Spielstand zurückgesetzt"
end

-- Werte für die Seite "Infos": { Name, Wert }
function single.Info(_, target)
	local data = target.Data
	local rod = Formulas.Rod(data.EquippedRod)
	local best: any, bestIncome = nil, -1
	for _, pet in data.Pets do
		if Formulas.PetIncome(pet) > bestIncome then
			best, bestIncome = pet, Formulas.PetIncome(pet)
		end
	end
	return true, {
		{ "Geld", Format.Money(data.Money) }, { "Verdienst", Format.Money(EconomyService.Income(target)) .. "/s" },
		{ "Kraft", Format.Short(data.Strength) }, { "Rebirths", tostring(data.Rebirths) },
		{ "Angel", if rod then rod.Name else "-" }, { "Bestes Pet", if best then Formulas.PetName(best) else "-" },
		{ "Pets", tostring(count(data.Pets)) }, { "Eier", tostring(count(data.Eggs)) },
		{ "Gehege", `Stufe {data.PenLevel} von {#Config.Pen}` }, { "Brutplatz", `Stufe {data.HatchLevel} von {#Config.Hatchery}` },
		{ "Teich", `Stufe {data.PondLevel} von {#Config.Ponds}` }, { "Titel", if data.Title ~= "" then data.Title else "-" },
		{ "Würfe", Format.Grouped(data.Stats.Casts) }, { "Geschlüpft", Format.Grouped(data.Stats.Hatched) },
	}
end

-- Eigener Schalter: jeder Wurf landet in der goldenen Zone
function single.Perfect(admin, _, on: any)
	admin.Passes.Perfect = on == true or nil
	DataService.Mark(admin, "Passes")
	return true, if on == true then "Jeder Wurf ist perfekt" else "Würfe wieder normal"
end

-- Blendet die Figur für alle aus oder wieder ein
function single.Invisible(admin, _, on: any)
	local character = admin.Player.Character
	if not character then
		return false, "Gerade keine Figur da"
	end
	for _, item: any in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			if on == true and item:GetAttribute("Shown") == nil then
				item:SetAttribute("Shown", item.Transparency)
				item.Transparency = 1
			elseif on ~= true and item:GetAttribute("Shown") ~= nil then
				item.Transparency = item:GetAttribute("Shown")
				item:SetAttribute("Shown", nil)
			end
		elseif item:IsA("ParticleEmitter") or item:IsA("Light") or item:IsA("Trail") then
			item.Enabled = on ~= true
		elseif item:IsA("BillboardGui") then
			item.Enabled = on ~= true -- Titel und Tags verraten sonst, wo man steht
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = if on == true then Enum.HumanoidDisplayDistanceType.None else Enum.HumanoidDisplayDistanceType.Viewer
	end
	return true, if on == true then "Du bist unsichtbar" else "Du bist wieder sichtbar"
end

----------------------------------------------------------------- Aktionen für den ganzen Server

local global: { [string]: (admin: Profile, ...any) -> (boolean, any?) } = {}

local function shareEvents()
	for _, profile in DataService.All() do
		profile.Passes.Events = events
		DataService.Mark(profile, "Passes")
		PenService.Render(profile) -- Einkommen auf dem Tor-Schild
	end
end

-- factor 0 beendet das Event
function global.Event(_, id: any, factor: any, minutes: any)
	local info = nil
	for _, entry in Config.Admin.Events do
		info = if entry.Id == id then entry else info
	end
	if not info then
		return false, "Unbekanntes Event"
	end
	if factor == 0 then
		events[info.Id] = nil
		shareEvents()
		return true, `{info.Name}-Event beendet`
	end
	if not table.find(Config.Admin.Factors, factor) or not table.find(Config.Admin.Minutes, minutes) then
		return false, "Ungültiges Event"
	end
	events[info.Id] = { Factor = factor, Ends = os.time() + minutes * 60 }
	shareEvents()
	Net.Events.Banner:FireAllClients(`{factor}x {info.Name}!`, `{minutes} Minuten lang für alle`, info.Color)
	return true, `{factor}x {info.Name} läuft`
end

function global.Say(admin, text: any)
	if type(text) ~= "string" or not text:find("%S") or #text > 200 then
		return false, "Schreibe zuerst einen Text (höchstens 200 Zeichen)"
	end
	local clean = filter(admin, text)
	if not clean then
		return false, NO_FILTER
	end
	Net.Events.Banner:FireAllClients(clean, `Nachricht von {admin.Player.DisplayName}`, Color3.fromRGB(44, 170, 255))
	return true, "Gesendet"
end

-- Lässt einen Schauer vom Himmel fallen; give läuft für den, der das Stück einsammelt
local function startRain(title: string, make: (reach: number) -> (Model, (Profile) -> boolean)): (boolean, any?)
	local info = Config.Admin.Rain
	if #rain > 0 then
		return false, "Es regnet schon"
	end
	-- nur Welten, die der stärkste Spieler schon erreicht
	local reach = 1
	for _, profile in DataService.All() do
		local _, zone = Formulas.ZoneAt(Formulas.ThrowDistance(profile.Data.Strength, Config.Game.Throw.PerfectFactor))
		reach = math.max(reach, zone)
	end
	local now = os.clock()
	for index = 1, info.Eggs do
		local model, give = make(reach)
		local position = Vector3.new(random:NextNumber(-13, 13), 0.6, -16 - 150 * (index - random:NextNumber()) / info.Eggs)
		local wait = random:NextNumber(0, 5)
		-- der Server stellt es in den Himmel, fallen lässt es jeder Client selbst (client/EventFx.luau)
		model:PivotTo(CFrame.new(position + Vector3.new(0, info.Height, 0)))
		model:SetAttribute("Falls", Workspace:GetServerTimeNow() + wait)
		model.Parent = Workspace
		CollectionService:AddTag(model, "RainEgg")
		table.insert(rain, { Model = model, Give = give, Position = position, From = now + wait + info.Fall, Until = now + wait + info.Seconds })
	end
	Net.Events.Banner:FireAllClients(title, "Lauf zum Weg und sammle alles ein", Color3.fromRGB(255, 78, 176))
	return true, title
end

local function eggDrop(eggId: string): (Model, (Profile) -> boolean)
	return EggBuilder.Build(eggId, 0.9), function(profile)
		if count(profile.Data.Eggs) >= Config.Game.Limits.MaxEggs then
			return false
		end
		FishingService.GiveEgg(profile, eggId)
		Remotes.Notify(profile.Player, `{Config.Eggs[eggId].Name} gefangen!`, "Success")
		return true
	end
end

-- Geldbündel aus dem Symbol der Anzeige
local function moneyDrop(): (Model, (Profile) -> boolean)
	local figure = Sculpt.new()
	IconShapes.Money(figure)
	local model = Creature.Assemble("MoneyDrop", figure, function(section)
		local parts: { BasePart } = {}
		for _, piece in section.Pieces do
			table.insert(parts, Creature.Block(piece))
		end
		return parts
	end)
	return model, function(profile)
		local info = Config.Admin.MoneyDrop
		local amount = math.max(info.Min, EconomyService.Income(profile) * info.Seconds)
		EconomyService.AddMoney(profile, amount)
		Remotes.Notify(profile.Player, `+{Format.Money(amount)}`, "Success")
		return true
	end
end

function global.Rain(_, kind: any)
	if kind == "Money" then
		return startRain("GELD-REGEN!", moneyDrop)
	end
	return startRain(if kind == "Gold" then "GOLD-EIER-REGEN!" else "EIER-REGEN!", function(reach)
		local zone = Config.Zones[random:NextInteger(1, reach)]
		if kind == "Gold" then
			return eggDrop(goldEgg(zone.Id))
		end
		return eggDrop((Loot.Roll(zone.Eggs, 1)))
	end)
end

-- Stellt einen Bonus für alle ein, die diesen Titel tragen
function global.Perk(_, title: any, kind: any, value: any)
	if type(title) ~= "string" or not defaultPerks[title] or not validPerk(kind, value) then
		return false, "Ungültiger Bonus"
	end
	local perks = table.clone(perksOf(title))
	perks[kind] = if value ~= 1 and value ~= "" then value else nil
	titlePerks[title] = perks
	perksDirty = true
	sharePerks()
	for _, profile in DataService.All() do
		if profile.Data.Title ~= "" and perkKey(profile.Data.Title) == title then
			applyPerks(profile)
		end
	end
	local bonus = describe(title)
	return true, `{title}: {if bonus ~= "" then bonus else "keine Zahlen-Boni"}`
end

-- Codes gelten auf allen Servern, siehe CodeService
function global.MakeCode(_, name: any, reward: any, hours: any, max: any)
	return CodeService.Create(name, reward, hours, max)
end

function global.DropCode(_, name: any)
	return CodeService.Remove(name)
end

function global.Codes()
	return true, CodeService.List()
end

function global.Log()
	return true, history
end

function global.Boss()
	return BossService.Spawn()
end

function global.Show(_, name: any)
	if name ~= "Fireworks" and name ~= "Meteors" then
		return false, "Unbekannte Show"
	end
	Net.Events.Show:FireAllClients(name)
	return true, "Schau nach oben!"
end

function global.Weather(_, id: any)
	for _, entry in Config.Admin.Weather do
		if entry.Id == id then
			Workspace:SetAttribute("Weather", if id ~= "" then id else nil)
			return true, `Wetter: {entry.Name}`
		end
	end
	return false, "Unbekanntes Wetter"
end

function global.Disco(_, on: any)
	Workspace:SetAttribute("Disco", on == true or nil)
	return true, if on == true then "Disco läuft" else "Disco aus"
end

function global.Time(_, clock: any)
	for _, entry in Config.Admin.Times do
		if entry.Clock == clock then
			Workspace:SetAttribute("DayTime", clock)
			return true, entry.Name
		end
	end
	Workspace:SetAttribute("DayTime", nil)
	return true, "Tageszeit normal"
end

local normalGravity = 196.2
function global.Moon(_, on: any)
	Workspace.Gravity = if on == true then Config.Admin.MoonGravity else normalGravity
	return true, if on == true then "Mond-Schwerkraft" else "Schwerkraft normal"
end

-- Wer nah genug an einem gelandeten Ei steht, bekommt es
local function collectRain()
	local now = os.clock()
	for index = #rain, 1, -1 do
		local drop = rain[index]
		local taken = now > drop.Until
		if not taken and now > drop.From then
			for _, profile in DataService.All() do
				local root = rootOf(profile)
				if root and (root.Position - drop.Position).Magnitude < Config.Admin.Rain.Reach and drop.Give(profile) then
					taken = true
					break
				end
			end
		end
		if taken then
			drop.Model:Destroy()
			table.remove(rain, index)
		end
	end
end

local function endEvents()
	local changed = false
	for id, event in events do
		if os.time() >= event.Ends then
			events[id] = nil
			changed = true
		end
	end
	if changed then
		shareEvents()
	end
end

----------------------------------------------------------------- Verteiler

-- target: UserId, "All" oder "Others" (alle ausser dem Admin selbst)
local function run(admin: Profile, name: any, target: any, ...: any): (boolean, any?)
	if admin.Passes.Admin ~= true then
		return false, "Das dürfen nur Admins"
	end
	if type(name) ~= "string" then
		return false, "Unbekannte Aktion"
	end
	if global[name] then
		return global[name](admin, ...)
	end
	local action = actions[name]
	if target == "All" or target == "Others" then
		if not action then
			return false, "Wähle dafür links einen einzelnen Spieler"
		end
		local done, lastText: any = 0, "Niemand da"
		for _, profile in table.clone(DataService.All()) :: any do
			if target == "Others" and profile == admin then
				continue
			end
			local ok, text = action(admin, profile, ...)
			done += if ok then 1 else 0
			lastText = text
		end
		return done > 0, if done > 0 then `{lastText} (für {done} Spieler)` else lastText
	end
	action = action or single[name]
	if not action then
		return false, "Unbekannte Aktion"
	end
	for _, profile in DataService.All() do
		if profile.Player.UserId == target then
			return action(admin, profile, ...)
		end
	end
	return false, "Dieser Spieler ist nicht mehr da"
end

local SILENT = { Info = true, Log = true, Codes = true } -- nur Nachsehen, kein Eintrag im Protokoll

local function handle(admin: Profile, name: any, target: any, ...: any): (boolean, any?)
	local ok, result = run(admin, name, target, ...)
	if ok and not SILENT[name] then
		local who = if global[name] then "" elseif target == "All" then " > Alle" elseif target == "Others" then " > Alle anderen" else ""
		for _, profile in DataService.All() do
			if not global[name] and profile.Player.UserId == target then
				who = ` > {profile.Player.DisplayName}`
			end
		end
		local line = `{admin.Player.DisplayName}{who}: {result}`
		print("[Admin]", line)
		table.insert(history, 1, `{os.date("!%H:%M", os.time())}  {line}`)
		history[31] = nil
	end
	return ok, result
end

function AdminService.Start()
	normalGravity = Workspace.Gravity
	Remotes.Handle("Admin", 0.1, handle)
	DataService.OnLoaded(function(profile)
		profile.Passes.Events = events
		profile.Passes.Admin = checkAdmin(profile.Player) or nil
		local spawned = profile.Player.CharacterAppearanceLoaded:Connect(function()
			showTitle(profile)
		end)
		setTitle(profile, profile.Data.Title)
		sharePerks()
		table.insert(profile.OnRelease, function()
			spawned:Disconnect()
		end)
		DataService.Mark(profile, "Passes") -- damit erscheint der Admin-Knopf
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			collectRain()
			endEvents()
		end
	end)
	-- Boni laden, Änderungen gebündelt speichern und alle 2 Minuten nachsehen, ob ein anderer Server etwas geändert hat
	task.spawn(function()
		loadPerks()
		local waited = 0
		while true do
			task.wait(5)
			waited += 5
			if perksDirty then
				perksDirty = false
				if not DataService.WriteShared("TitlePerks", titlePerks) then
					perksDirty = true
				end
				waited = 0
			elseif waited >= 120 then
				waited = 0
				loadPerks()
			end
		end
	end)
end

-- Spieler, deren Admin-Rechte schon feststehen, z. B. für eigene Erweiterungen
function AdminService.IsAdmin(player: Player): boolean
	local profile = DataService.Get(player)
	return profile ~= nil and profile.Passes.Admin == true
end

return AdminService
