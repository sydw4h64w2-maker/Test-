--!strict
-- Bestenlisten über alle Server und die Tags der ersten drei.
-- Jeder Wert liegt in einem OrderedDataStore. Der kennt nur ganze Zahlen, deshalb wird der Logarithmus gespeichert.
-- Für Spieler auf diesem Server gilt immer der aktuelle Wert, damit die Tafeln sofort stimmen.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local TextFont = require(ReplicatedStorage.Shared.TextFont)
local DataService = require(script.Parent.DataService)
local RankBoards = require(script.Parent.RankBoards)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile
type Entry = { UserId: number, Value: number }

local RankService = {}

local PRECISION = 1e12
local Ranks = Config.Ranks

local READ: { [string]: (any) -> number } = {
	Money = function(data)
		return data.Money
	end,
	Strength = function(data)
		return data.Strength
	end,
	Distance = function(data)
		return data.Stats.BestDistance
	end,
}
local SHOW: { [string]: (number) -> string } = {
	Money = Format.Money,
	Strength = Format.Short,
	Distance = function(value)
		return string.format("%.0f m", value)
	end,
}

local stores: { [string]: any } = {}
local saved: { [string]: { Entry } } = { Money = {}, Strength = {}, Distance = {} } -- letzter Stand aller Server
local written: { [Profile]: { [string]: number } } = {}
local places: { [Profile]: { [string]: number } } = {} -- nur Platz 1 bis 3
local names: { [number]: string } = {}
local warned = false

local function encode(value: number): number
	return math.floor(math.log10(1 + math.max(value, 0)) * PRECISION)
end

local function decode(value: number): number
	return (10 ^ (value / PRECISION) - 1) * (1 + 5e-12) -- gleicht das Abrunden aus
end

local function counts(profile: Profile): boolean
	return Ranks.ShowAdmins or not profile.Passes.Admin
end

local function try(action: () -> ()): boolean
	local ok, err: any = pcall(action :: any)
	if not ok and not warned then
		warned = true
		warn(`[RankService] Bestenliste nicht erreichbar, gezeigt werden nur Spieler dieses Servers: {err}`)
	end
	return ok
end

-- Schreibt geänderte Werte eines Spielers
local function write(profile: Profile)
	local last = written[profile] or {}
	written[profile] = last
	for id, store in stores do
		local value = if counts(profile) then encode(READ[id](profile.Data)) else 0
		if value ~= last[id] then
			local ok = try(function()
				local key = tostring(profile.Player.UserId)
				if value > 0 then
					store:SetAsync(key, value)
				else
					store:RemoveAsync(key)
				end
			end)
			if ok then
				last[id] = value
			end
		end
	end
end

local function read()
	for id, store in stores do
		try(function()
			local list = {}
			for _, item in store:GetSortedAsync(false, Ranks.Rows + 10):GetCurrentPage() do
				table.insert(list, { UserId = tonumber(item.key) or 0, Value = decode(item.value) })
			end
			saved[id] = list
		end)
	end
end

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player then
		return player.DisplayName
	end
	if not names[userId] then
		names[userId] = "..."
		task.spawn(function()
			local ok, name = pcall(function()
				return Players:GetNameFromUserIdAsync(userId)
			end)
			names[userId] = if ok then name else "Spieler"
		end)
	end
	return names[userId]
end

-- Gespeicherte Liste, für Anwesende mit dem aktuellen Wert
local function ranking(id: string): { Entry }
	local list: { Entry } = {}
	local here: { [number]: boolean } = {}
	for _, profile in DataService.All() do
		here[profile.Player.UserId] = true
		local value = READ[id](profile.Data)
		-- in Studio ist jeder Admin: dort anzeigen, aber nie für alle speichern
		if value > 0 and (counts(profile) or RunService:IsStudio()) then
			table.insert(list, { UserId = profile.Player.UserId, Value = value })
		end
	end
	for _, entry in saved[id] do
		if not here[entry.UserId] then
			table.insert(list, entry)
		end
	end
	table.sort(list, function(a, b)
		return if a.Value ~= b.Value then a.Value > b.Value else a.UserId < b.UserId
	end)
	return list
end

-- Tags eines Spielers, bester Platz zuerst
local function tagsOf(profile: Profile): { { Rank: any, Place: number } }
	local tags = {}
	for _, rank in Ranks.List do
		local place = (places[profile] or {})[rank.Id]
		if place then
			table.insert(tags, { Rank = rank, Place = place })
		end
	end
	table.sort(tags, function(a, b)
		return if a.Place ~= b.Place then a.Place < b.Place else a.Rank.Id < b.Rank.Id
	end)
	return tags
end

-- Zeichnet die Tags über dem Kopf neu, über einem Titel vom Admin-Panel. Ruft auch AdminService nach jedem Erscheinen auf.
function RankService.ShowTags(profile: Profile)
	local tags = tagsOf(profile)
	profile.Player:SetAttribute("Rank", if tags[1] then `{tags[1].Rank.Id}:{tags[1].Place}` else nil) -- für den Chat
	local character = profile.Player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("RankTags")
	if old then
		old:Destroy()
	end
	if #tags == 0 then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "RankTags"
	gui.Size = UDim2.fromScale(8, 1.3 * #tags)
	gui.StudsOffsetWorldSpace = Vector3.new(0, (if profile.Data.Title ~= "" then 4.3 else 2.7) + 0.65 * #tags, 0)
	gui.MaxDistance = 120
	gui.LightInfluence = 0
	for index, tag in tags do
		local medal = Ranks.Medals[tag.Place]
		local label = Instance.new("TextLabel")
		label.Name = tag.Rank.Id
		label.Size = UDim2.fromScale(1, 0.94 / #tags)
		label.Position = UDim2.fromScale(0, (index - 1) / #tags)
		label.BackgroundTransparency = 1
		label.FontFace = TextFont
		label.TextScaled = true
		label.Text = `{tag.Rank.Icon} #{tag.Place} {tag.Rank.Tag}`
		label.TextColor3 = Color3.new(1, 1, 1)
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(medal.Color, medal.Fade)
		gradient.Rotation = 90
		gradient.Parent = label
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Parent = label
		label.Parent = gui
	end
	gui.Parent = head
end

local function update()
	local now: { [Profile]: { [string]: number } } = {}
	local byId: { [number]: Profile } = {}
	for _, profile in DataService.All() do
		now[profile] = {}
		byId[profile.Player.UserId] = profile
	end
	for _, rank in Ranks.List do
		local rows = {}
		for place, entry in ranking(rank.Id) do
			if place > Ranks.Rows then
				break
			end
			rows[place] = { UserId = entry.UserId, Name = nameOf(entry.UserId), Value = SHOW[rank.Id](entry.Value) }
			local profile = byId[entry.UserId]
			if profile and Ranks.Medals[place] then
				now[profile][rank.Id] = place
			end
		end
		RankBoards.Show(rank.Id, rows)
	end
	for profile, new in now do
		local before = places[profile]
		places[profile] = new
		local changed = before == nil
		for _, rank in Ranks.List do
			local place, last = new[rank.Id], if before then before[rank.Id] else nil
			changed = changed or place ~= last
			if before and place and (not last or place < last) then
				Remotes.Notify(profile.Player, `{rank.Icon} Du bist jetzt Platz {place} bei {rank.Title}!`, "Success")
			end
		end
		if changed then
			RankService.ShowTags(profile)
		end
	end
end

function RankService.Start()
	try(function()
		for _, rank in Ranks.List do
			stores[rank.Id] = DataStoreService:GetOrderedDataStore(`{Config.Game.Data.StoreName}_Rank_{rank.Id}`)
		end
	end)
	DataService.OnLoaded(function(profile)
		table.insert(profile.OnRelease, function()
			task.spawn(function()
				write(profile)
				written[profile] = nil
			end)
			places[profile] = nil
		end)
	end)
	task.spawn(function()
		while true do
			for _, profile in table.clone(DataService.All()) :: any do
				if not profile.Released then
					write(profile)
				end
			end
			read()
			task.wait(Ranks.RefreshSeconds)
		end
	end)
	task.spawn(function()
		task.wait(1) -- erst die gespeicherte Liste, dann die Tags
		while true do
			update()
			task.wait(Ranks.LocalSeconds)
		end
	end)
end

return RankService
