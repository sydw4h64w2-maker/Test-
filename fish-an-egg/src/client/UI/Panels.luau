--!strict
-- Alle Fenster: Shop, Verkauf, Eier, Pets, Training, Gehege, Index, Rebirth, Rewards, Daily, Store.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Hud = require(script.Parent.Hud)
local Hotbar = require(script.Parent.Parent.Hotbar)
local Sfx = require(script.Parent.Parent.Sfx)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)
local Thumb = require(script.Parent.Thumb)

type PanelInfo = { Title: string, Icon: string, Color: Color3, Keys: { string }, Render: (ScrollingFrame) -> () }

local Panels = {}

local MAX_CARDS = 60 -- 3D-Vorschauen sind teuer, deshalb begrenzen

local gui: ScreenGui
local window: Frame
local windowScale: UIScale
local titleBar: Frame
local titleLabel: TextLabel
local titleIcon: ViewportFrame?
local body: ScrollingFrame
local current: string? = nil
local tab: { [string]: string } = {} -- gewählter Reiter je Fenster
local priced: { { Button: TextButton, Cost: number, Color: Color3 } } = {}
local live: { () -> () } = {} -- Anzeigen, die sich jede Sekunde ändern
local definitions: { [string]: PanelInfo } = {}
local renderQueued = false

----------------------------------------------------------------- Bausteine

local function render()
	renderQueued = false
	if not current then
		return
	end
	local scroll = body.CanvasPosition
	for _, child in body:GetChildren() do
		if not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
	priced = {}
	live = {}
	definitions[current].Render(body)
	body.CanvasPosition = scroll
	Panels.RefreshPrices()
end

local function queueRender()
	if not renderQueued then
		renderQueued = true
		task.defer(render)
	end
end

function Panels.RefreshPrices()
	for _, entry in priced do
		Theme.Paint(entry.Button, if State.Data.Money >= entry.Cost then entry.Color else Theme.Gray)
	end
end

local function list(parent: Instance, padding: number)
	Theme.New("UIListLayout", { Padding = UDim.new(0, padding), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = parent })
end

local function grid(parent: Instance, order: number, width: number, height: number): Frame
	return Theme.New("Frame", {
		Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order, Parent = parent,
	}, {
		Theme.New("UIGridLayout", {
			CellSize = UDim2.fromOffset(width, height), CellPadding = UDim2.fromOffset(12, 14),
			HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Theme.New("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }),
	})
end

local function note(parent: Instance, order: number, text: string, height: number?)
	return Theme.Text({ Text = text, Size = UDim2.new(1, -30, 0, height or 26), LayoutOrder = order, TextColor3 = Theme.Bark, Outline = false, Parent = parent })
end

local function button(parent: Instance, text: string, color: Color3, size: UDim2, position: UDim2, onClick: () -> ()): TextButton
	return Theme.Button({ Text = text, Color = color, Size = size, Position = position, OnClick = onClick, Parent = parent })
end

local function priceButton(parent: Instance, text: string, cost: number, size: UDim2, position: UDim2, onClick: () -> ()): TextButton
	local result = button(parent, text, Theme.Green, size, position, onClick)
	table.insert(priced, { Button = result, Cost = cost, Color = Theme.Green })
	return result
end

local REWARD_ICONS = { ["💵"] = "Money", ["💸"] = "Money", ["💰"] = "Sell", ["💪"] = "Strength", ["🏋️"] = "Strength", ["👑"] = "Chest" }

-- 3D-Bild einer Belohnung: das echte Ei oder ein Symbol
local function rewardThumb(reward: any, props: { [string]: any })
	if reward.Egg then
		Thumb.New("Egg", reward.Egg, props)
	else
		Thumb.New("Icon", REWARD_ICONS[reward.Icon] or "Daily", props)
	end
end

-- Karte mit 3D-Vorschau, Name und Seltenheitsfarbe
local function card(parent: Instance, kind: string, id: string, name: string, rarityId: string, order: number, hidden: boolean?): Frame
	local rarity = Config.Rarities[rarityId]
	local frame = Theme.Box(rarity.Color, { LayoutOrder = order, Parent = parent }, 8, 3)
	Theme.New("Frame", { Size = UDim2.new(1, -12, 0, 92), Position = UDim2.fromOffset(6, 7), BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.35, Parent = frame })
	Thumb.New(kind, id, { Size = UDim2.new(1, -8, 0, 98), Position = UDim2.fromOffset(4, 4), Parent = frame }, hidden)
	Theme.Text({ Text = if hidden then "???" else name, Size = UDim2.new(1, -10, 0, 21), Position = UDim2.fromOffset(5, 100), Outline = 2, Parent = frame })
	return frame
end

local function tabs(parent: Instance, panel: string, order: number, names: { string })
	local row = Theme.New("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent }, {
		Theme.New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for index, name in names do
		Theme.Button({
			Text = name, Color = if tab[panel] == name then Theme.Blue else Theme.Gray, Size = UDim2.fromOffset(170, 40), LayoutOrder = index, Parent = row,
			OnClick = function()
				tab[panel] = name
				body.CanvasPosition = Vector2.zero
				queueRender()
			end,
		})
	end
end

local function row(parent: Instance, order: number, height: number, color: Color3): Frame
	return Theme.Box(color, { Size = UDim2.new(1, -16, 0, height), LayoutOrder = order, Parent = parent }, 8, 3)
end

local function sorted(items: any, compare: (any, any) -> boolean): { any }
	local result = {}
	for uid, item in items do
		table.insert(result, { Uid = uid, Item = item })
	end
	table.sort(result, compare)
	return result
end

local function count(items: any, field: string): number
	local total = 0
	for _, item in items do
		if item[field] then
			total += 1
		end
	end
	return total
end

local function buy(name: string, ...: any)
	if Hud.Call(name, ...) then
		Sfx.Play("Buy")
	end
end

local function sortedEggs(): { any }
	return sorted(State.Data.Eggs, function(a, b)
		local x, y = Config.Eggs[a.Item.Id].Order, Config.Eggs[b.Item.Id].Order
		return if x ~= y then x > y else a.Uid < b.Uid
	end)
end

local function sortedPets(): { any }
	return sorted(State.Data.Pets, function(a, b)
		if (a.Item.Slot ~= nil) ~= (b.Item.Slot ~= nil) then
			return a.Item.Slot == nil -- noch nicht platzierte zuerst
		end
		local x, y = Config.Pets[a.Item.Id].Income, Config.Pets[b.Item.Id].Income
		return if x ~= y then x > y else a.Uid < b.Uid
	end)
end

----------------------------------------------------------------- Angel-Shop

definitions.Shop = {
	Title = "Angel-Shop", Icon = "Shop", Color = Theme.Blue, Keys = { "Rods", "EquippedRod" },
	Render = function(parent)
		list(parent, 12)
		note(parent, 0, "Bessere Angeln vervielfachen jeden Trainingsgewinn.")
		local cards = grid(parent, 1, 160, 204)
		local data = State.Data
		for index, rod in Config.Rods do
			local frame = card(cards, "Rod", rod.Id, rod.Name, rod.Rarity, index)
			Theme.Text({ Text = "x" .. Format.Short(rod.Multiplier) .. " Training", Size = UDim2.new(1, -10, 0, 20), Position = UDim2.fromOffset(5, 123), TextColor3 = Theme.Yellow, Outline = 2, Parent = frame })
			local size, position = UDim2.new(1, -20, 0, 38), UDim2.new(0, 10, 1, -48)
			if data.EquippedRod == rod.Id then
				button(frame, "Ausgerüstet", Theme.Gray, size, position, function() end)
			elseif data.Rods[rod.Id] then
				button(frame, "Ausrüsten", Theme.Blue, size, position, function()
					Hud.Call("EquipRod", rod.Id)
				end)
			elseif index > 1 and not data.Rods[Config.Rods[index - 1].Id] then
				button(frame, "ab " .. Format.Money(rod.Price), Theme.Gray, size, position, function()
					Hud.Toast("Kaufe zuerst: " .. Config.Rods[index - 1].Name, "Error")
				end)
			else
				priceButton(frame, Format.Money(rod.Price), rod.Price, size, position, function()
					buy("BuyRod", rod.Id)
				end)
			end
		end
	end,
}

----------------------------------------------------------------- Training

definitions.Training = {
	Title = "Angelkraft trainieren", Icon = "Strength", Color = Theme.Orange, Keys = { "TrainLevel", "Strength", "EquippedRod", "Rebirths", "Passes" },
	Render = function(parent)
		list(parent, 14)
		local data = State.Data
		local multiplier = Formulas.StrengthMultiplier(data, data.Passes)
		local perfect = Formulas.ThrowDistance(data.Strength, Config.Game.Throw.PerfectFactor)
		local _, zoneIndex = Formulas.ZoneAt(perfect)

		local top = row(parent, 1, 128, Theme.Orange)
		Theme.Text({ Text = Format.Short(data.Strength) .. " Kraft", Size = UDim2.new(1, -20, 0, 52), Position = UDim2.fromOffset(10, 8), Outline = 3.5, Parent = top })
		local rod = Formulas.Rod(data.EquippedRod)
		Theme.Text({ Text = `{(rod :: any).Name}: x{Format.Short((rod :: any).Multiplier)}  ·  Gesamt: x{Format.Short(multiplier)}`, Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 62), Outline = 2, Parent = top })
		local nextZone = Config.Zones[zoneIndex + 1]
		Theme.Text({
			Text = `Perfekter Wurf: {math.floor(perfect)} m` .. (if nextZone then `  ·  {nextZone.Name} ab {nextZone.From} m` else "  ·  letzte Zone erreicht!"),
			Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 92), TextColor3 = Theme.Yellow, Outline = 2, Parent = top,
		})

		for index, amount in { 1, 10, math.huge } do
			local line = row(parent, index + 1, 72, Theme.Slate)
			local title = Theme.Text({ Size = UDim2.new(1, -240, 0, 40), Position = UDim2.fromOffset(18, 16), TextXAlignment = Enum.TextXAlignment.Left, Parent = line })
			local action = button(line, "", Theme.Green, UDim2.fromOffset(190, 50), UDim2.new(1, -204, 0, 11), function()
				buy("Train", if amount == math.huge then Config.Game.Training.MaxPerRequest else amount)
			end)
			local function update()
				local limit = if amount == math.huge then Config.Game.Training.MaxPerRequest else amount
				local done, cost, gain = Formulas.TrainBatch(data.TrainLevel, State.Data.Money, limit, multiplier)
				local affordable = done > 0
				if not affordable then
					-- Preis der kompletten Stufe zeigen, auch wenn das Geld nicht reicht
					done, cost, gain = Formulas.TrainBatch(data.TrainLevel, math.huge, if amount == math.huge then 1 else amount, multiplier)
				end
				title.Text = `{if amount == math.huge then "Max" else "Training"} x{done}   +{Format.Short(gain)} Kraft`
				Theme.SetText(action, Format.Money(cost))
				Theme.Paint(action, if affordable then Theme.Green else Theme.Gray)
			end
			table.insert(live, update)
			update()
		end
	end,
}

----------------------------------------------------------------- Gehege

definitions.Gehege = {
	Title = "Mein Gehege", Icon = "Gehege", Color = Theme.Green, Keys = { "PenLevel", "Pets", "Rebirths", "Passes" },
	Render = function(parent)
		list(parent, 14)
		local data = State.Data
		local level, nextLevel = Config.Pen[data.PenLevel], Config.Pen[data.PenLevel + 1]
		local top = row(parent, 1, 96, Theme.Green)
		Theme.Text({ Text = `{level.Name} (Stufe {data.PenLevel}/{#Config.Pen})  ·  +{Format.Money(State.Income())}/s`, Size = UDim2.new(1, -20, 0, 42), Position = UDim2.fromOffset(10, 10), Outline = 3, Parent = top })
		Theme.Text({ Text = `Pets im Gehege: {count(data.Pets, "Slot")} / {level.Slots}`, Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 58), Outline = 2, Parent = top })

		local lines = {
			{ "Fläche", `{level.Size} x {level.Size}`, nextLevel and `{nextLevel.Size} x {nextLevel.Size}` },
			{ "Pet-Plätze", tostring(level.Slots), nextLevel and tostring(nextLevel.Slots) },
			{ "Nester", tostring(level.Nests), nextLevel and tostring(nextLevel.Nests) },
			{ "Einkommen", "x" .. Format.Short(level.Boost), nextLevel and "x" .. Format.Short(nextLevel.Boost) },
		} :: { { any } }
		for index, line in lines do
			local frame = row(parent, index + 1, 48, Theme.Slate)
			Theme.Text({ Text = line[1], Size = UDim2.new(0.5, -20, 0, 28), Position = UDim2.fromOffset(16, 10), TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
			Theme.Text({ Text = if line[3] then `{line[2]}  ➜  {line[3]}` else line[2], Size = UDim2.new(0.5, -20, 0, 28), Position = UDim2.new(0.5, 4, 0, 10), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Theme.Yellow, Parent = frame })
		end
		-- Bild der nächsten Stufe, auf der letzten das eigene Gehege
		local shown = math.min(data.PenLevel + 1, #Config.Pen)
		local preview = row(parent, 8, 210, Theme.Slate)
		Thumb.New("Pen", tostring(shown), { Size = UDim2.new(1, -20, 1, -44), Position = UDim2.fromOffset(10, 38), Parent = preview })
		Theme.Text({ Text = (if nextLevel then "Nächste Stufe: " else "") .. Config.Pen[shown].Name, Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, 8), Outline = 2, TextColor3 = Theme.Yellow, Parent = preview })
		local actions = Theme.New("Frame", { Size = UDim2.new(1, -16, 0, 60), BackgroundTransparency = 1, LayoutOrder = 9, Parent = parent })
		button(actions, "Best Pets", Theme.Purple, UDim2.new(0.5, -8, 1, -4), UDim2.new(), function()
			Hud.Call("PlaceBestPets")
		end)
		if nextLevel then
			priceButton(actions, "Ausbauen  " .. Format.Money(nextLevel.Price), nextLevel.Price, UDim2.new(0.5, -8, 1, -4), UDim2.new(0.5, 8, 0, 0), function()
				buy("UpgradePen")
			end)
		else
			button(actions, "Maximalstufe!", Theme.Gray, UDim2.new(0.5, -8, 1, -4), UDim2.new(0.5, 8, 0, 0), function() end)
		end
	end,
}

----------------------------------------------------------------- Eier und Pets

-- Reihe breiter Knöpfe oben im Fenster
local function shortcuts(parent: Instance, order: number, items: { { any } })
	local line = Theme.New("Frame", { Size = UDim2.new(1, -16, 0, 54), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent })
	for index, item in items do
		button(line, item[1], item[2], UDim2.new(1 / #items, -12, 1, -6), UDim2.new((index - 1) / #items, 6, 0, 2), item[3])
	end
end

local function renderEggs(parent: ScrollingFrame)
	local data = State.Data
	local nests = Config.Pen[data.PenLevel].Nests
	shortcuts(parent, 1, {
		{ "Zum Gehege", Theme.Green, function()
			Panels.Close()
			Hud.Call("Teleport", "Base")
		end },
		{ "Verkaufen", Theme.Red, function()
			tab.Sell = "Eier"
			Panels.Open("Sell")
		end },
	})
	note(parent, 2, `Nester belegt: {count(data.Eggs, "Nest")} / {nests}`)
	local eggs = sortedEggs()
	if #eggs == 0 then
		note(parent, 3, "Noch keine Eier. Ab ans Ufer und Angel auswerfen!", 34)
		return
	end
	local cards = grid(parent, 3, 138, 176)
	for index, entry in eggs do
		if index > MAX_CARDS then
			note(parent, 4, `... und {#eggs - MAX_CARDS} weitere`)
			break
		end
		local egg = Config.Eggs[entry.Item.Id]
		local frame = card(cards, "Egg", entry.Item.Id, egg.Name, egg.Rarity, index)
		local size, position = UDim2.new(1, -16, 0, 38), UDim2.new(0, 8, 1, -46)
		if entry.Item.Nest then
			local action = button(frame, "", Theme.Green, size, position, function()
				if os.time() >= entry.Item.ReadyAt then
					Panels.Close()
				end
				Hud.Call("HatchEgg", entry.Uid)
			end)
			local function update()
				local left = entry.Item.ReadyAt - os.time()
				Theme.SetText(action, if left > 0 then Format.Time(left) else "Schlüpfen!")
				Theme.Paint(action, if left > 0 then Theme.Gray else Theme.Yellow)
			end
			table.insert(live, update)
			update()
		else
			button(frame, "Auswählen", Theme.Green, size, position, function()
				Panels.Close()
				Hotbar.Select("Egg", entry.Item.Id)
			end)
		end
	end
end

local function renderPets(parent: ScrollingFrame)
	local data = State.Data
	shortcuts(parent, 1, {
		{ "Best Pets", Theme.Purple, function()
			if Hud.Call("PlaceBestPets") then
				Hud.Toast("Deine besten Pets sind im Gehege!", "Success")
			end
		end },
		{ "Gehege ausbauen", Theme.Green, function()
			Panels.Open("Gehege")
		end },
		{ "Verkaufen", Theme.Red, function()
			tab.Sell = "Pets"
			Panels.Open("Sell")
		end },
	})
	note(parent, 2, `Im Gehege: {count(data.Pets, "Slot")} / {Config.Pen[data.PenLevel].Slots}`)
	local pets = sortedPets()
	if #pets == 0 then
		note(parent, 3, "Noch keine Pets. Lege ein Ei ins Nest und lass es schlüpfen!", 34)
		return
	end
	note(parent, 3, "Pet auswählen, dann ins Gehege klicken!")
	local cards = grid(parent, 5, 138, 196)
	for index, entry in pets do
		if index > MAX_CARDS then
			note(parent, 6, `... und {#pets - MAX_CARDS} weitere`)
			break
		end
		local pet = Config.Pets[entry.Item.Id]
		local frame = card(cards, "Pet", entry.Item.Id, pet.Name, pet.Rarity, index)
		Theme.Text({ Text = Format.Money(pet.Income) .. "/s", Size = UDim2.new(1, -10, 0, 20), Position = UDim2.fromOffset(5, 122), TextColor3 = Theme.Money, Outline = 2, Parent = frame })
		local placed = entry.Item.Slot ~= nil
		button(frame, if placed then "Einpacken" else "Auswählen", if placed then Theme.Orange else Theme.Green, UDim2.new(1, -16, 0, 38), UDim2.new(0, 8, 1, -46), function()
			if placed then
				Hud.Call("StorePet", entry.Uid)
			else
				Panels.Close()
				Hotbar.Select("Pet", entry.Item.Id)
			end
		end)
	end
end

definitions.Eier = {
	Title = "Meine Eier", Icon = "Eggs", Color = Theme.Orange, Keys = { "Eggs", "PenLevel" },
	Render = function(parent)
		list(parent, 10)
		renderEggs(parent)
	end,
}

definitions.Pets = {
	Title = "Meine Pets", Icon = "Pet", Color = Theme.Teal, Keys = { "Pets", "PenLevel" },
	Render = function(parent)
		list(parent, 10)
		renderPets(parent)
	end,
}

----------------------------------------------------------------- Verkauf

tab.Sell = "Eier"
definitions.Sell = {
	Title = "Verkaufen", Icon = "Sell", Color = Theme.Red, Keys = { "Eggs", "Pets" },
	Render = function(parent)
		list(parent, 10)
		tabs(parent, "Sell", 1, { "Eier", "Pets" })
		local kind = if tab.Sell == "Eier" then "Egg" else "Pet"
		local bulk = Theme.New("Frame", { Size = UDim2.new(1, -16, 0, 46), BackgroundTransparency = 1, LayoutOrder = 2, Parent = parent })
		local choices: { { string } } = if kind == "Egg"
			then { { "Alle normalen", "Common" }, { "Wirklich alle", "Secret" } }
			else { { "Alle bis Selten", "Rare" }, { "Alle bis Episch", "Epic" } }
		for index, choice in choices do
			button(bulk, choice[1], Theme.Red, UDim2.new(0.5, -8, 1, 0), UDim2.new((index - 1) / 2, if index == 1 then 0 else 8, 0, 0), function()
				local ok, value = Hud.Call("SellAll", kind, choice[2])
				if ok then
					Sfx.Play("Buy")
					Hud.Toast("Verkauft für " .. Format.Money(value :: any), "Success")
				end
			end)
		end
		note(parent, 3, "Platzierte Eier und Pets werden nie verkauft.")
		local cards = grid(parent, 4, 138, 176)
		local multiplier = Formulas.MoneyMultiplier(State.Data, State.Data.Passes)
		local shown = 0
		local items: { any } = if kind == "Egg" then sortedEggs() else sortedPets()
		for index, entry in items do
			if entry.Item.Nest or entry.Item.Slot then
				continue
			end
			shown += 1
			if shown > MAX_CARDS then
				break
			end
			local info: any = if kind == "Egg" then Config.Eggs[entry.Item.Id] else Config.Pets[entry.Item.Id]
			local value = (if kind == "Egg" then Formulas.EggValue(entry.Item.Id) else Formulas.PetValue(entry.Item.Id)) * multiplier
			local frame = card(cards, kind, entry.Item.Id, info.Name, info.Rarity, index)
			button(frame, Format.Money(value), Theme.Green, UDim2.new(1, -16, 0, 38), UDim2.new(0, 8, 1, -46), function()
				buy("SellItem", kind, entry.Uid)
			end)
		end
		if shown > MAX_CARDS then
			note(parent, 5, "Weitere erscheinen, sobald du Platz schaffst.")
		elseif shown == 0 then
			note(parent, 5, "Hier gibt es gerade nichts zu verkaufen.", 32)
		end
	end,
}

----------------------------------------------------------------- Index

tab.Index = Config.Zones[1].Name
definitions.Index = {
	Title = "Pet-Index", Icon = "Index", Color = Theme.Blue, Keys = { "Index", "Rebirths" },
	Render = function(parent)
		list(parent, 10)
		local data = State.Data
		local found, total = 0, 0
		for id in Config.Pets do
			total += 1
			found += if data.Index[id] then 1 else 0
		end
		note(parent, 1, `Entdeckt: {found} / {total}  ·  Pet-Glück: x{Format.Short(Formulas.PetLuck(data.Rebirths))}`)
		local selector = grid(parent, 2, 116, 36)
		for index, zone in Config.Zones do
			Theme.Button({
				Text = zone.Name, Color = if tab.Index == zone.Name then Theme.Blue else Theme.Gray, LayoutOrder = index, Parent = selector,
				OnClick = function()
					tab.Index = zone.Name
					queueRender()
				end,
			})
		end
		local zoneId = ""
		for _, zone in Config.Zones do
			if zone.Name == tab.Index then
				zoneId = zone.Id
			end
		end
		-- Chancen aus dem normalen und dem goldenen Ei der Zone, inklusive eigenem Glück
		local luck = Formulas.PetLuck(data.Rebirths)
		local odds: { [string]: { string } } = {}
		for index, eggId in { zoneId .. "Egg", zoneId .. "RareEgg" } do
			for _, entry in Formulas.Chances(Config.Eggs[eggId].Pets, luck) do
				odds[entry.Id] = odds[entry.Id] or { "–", "–" }
				odds[entry.Id][index] = Format.Odds(entry.Chance)
			end
		end
		local cards = grid(parent, 3, 216, 192)
		for id, pet in Config.Pets do
			if pet.Zone == zoneId then
				local known = data.Index[id] ~= nil
				local frame = card(cards, "Pet", id, pet.Name, pet.Rarity, pet.Order, not known)
				Theme.Text({ Text = `{Config.Rarities[pet.Rarity].Name} · {Format.Money(pet.Income)}/s`, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 123), Outline = 1.5, Parent = frame })
				Theme.Text({ Text = "Ei: " .. odds[id][1], Size = UDim2.new(1, -10, 0, 19), Position = UDim2.fromOffset(5, 143), Outline = 1.5, Parent = frame })
				Theme.Text({ Text = "Gold-Ei: " .. odds[id][2], Size = UDim2.new(1, -10, 0, 19), Position = UDim2.fromOffset(5, 164), TextColor3 = Theme.Yellow, Outline = 1.5, Parent = frame })
			end
		end
	end,
}

----------------------------------------------------------------- Rebirth

definitions.Rebirth = {
	Title = "Rebirth", Icon = "Rebirth", Color = Theme.Purple, Keys = { "Rebirths", "Strength" },
	Render = function(parent)
		list(parent, 14)
		local data, info = State.Data, Config.Game.Rebirth
		local required = Formulas.RebirthRequirement(data.Rebirths)
		local top = row(parent, 1, 96, Theme.Purple)
		Theme.Text({ Text = `Rebirths: {data.Rebirths}`, Size = UDim2.new(1, -20, 0, 46), Position = UDim2.fromOffset(10, 8), Outline = 3, Parent = top })
		Theme.Text({ Text = "Setzt Geld, Kraft und Angeln zurück. Pets, Eier, Gehege und Index bleiben!", Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 60), Outline = 2, Parent = top })
		for index, line in {
			{ "Geld", info.MoneyBonus }, { "Trainingsgewinn", info.StrengthBonus }, { "Pet-Glück", info.LuckBonus },
		} :: { { any } } do
			local frame = row(parent, index + 1, 48, Theme.Slate)
			local now, after = 1 + line[2] * data.Rebirths, 1 + line[2] * (data.Rebirths + 1)
			if index == 3 then
				now, after = Formulas.PetLuck(data.Rebirths), Formulas.PetLuck(data.Rebirths + 1)
			end
			Theme.Text({ Text = line[1], Size = UDim2.new(0.55, -20, 0, 28), Position = UDim2.fromOffset(16, 10), TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
			Theme.Text({ Text = `x{Format.Short(now)}  ➜  x{Format.Short(after)}`, Size = UDim2.new(0.45, -20, 0, 28), Position = UDim2.new(0.55, 4, 0, 10), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Theme.Yellow, Parent = frame })
		end
		local progress = math.clamp(data.Strength / required, 0, 1)
		local bar = Theme.New("Frame", { Size = UDim2.new(1, -16, 0, 40), LayoutOrder = 8, BackgroundColor3 = Theme.Bark, Parent = parent }, { Theme.Corner(8), Theme.Stroke(3) })
		Theme.New("Frame", { Size = UDim2.fromScale(math.max(progress, 0.04), 1), BackgroundColor3 = Theme.Orange, Parent = bar }, { Theme.Corner(8) })
		Theme.Text({ Text = `Kraft: {Format.Short(data.Strength)} / {Format.Short(required)}`, Size = UDim2.fromScale(0.9, 0.7), Position = UDim2.fromScale(0.05, 0.15), ZIndex = 3, Parent = bar })
		local holder = Theme.New("Frame", { Size = UDim2.fromOffset(280, 58), BackgroundTransparency = 1, LayoutOrder = 9, Parent = parent })
		button(holder, "REBIRTH!", if progress >= 1 then Theme.Purple else Theme.Gray, UDim2.fromScale(1, 1), UDim2.new(), function()
			if Hud.Call("Rebirth") then
				Sfx.Play("Reveal")
				Hud.Toast("Rebirth geschafft! Du startest stärker neu.", "Success")
			end
		end)
	end,
}

----------------------------------------------------------------- Rewards & Daily

definitions.Rewards = {
	Title = "Belohnungen für Spielzeit", Icon = "Rewards", Color = Theme.Red, Keys = {},
	Render = function(parent)
		list(parent, 10)
		note(parent, 1, "Bleib dabei und hol dir jeden Tag alle sechs Geschenke!")
		local cards = grid(parent, 2, 216, 168)
		for index, entry in Config.Rewards.Playtime do
			local frame = Theme.Box(Theme.Slate, { LayoutOrder = index, Parent = cards })
			rewardThumb(entry.Reward, { Size = UDim2.new(1, 0, 0, 72), Position = UDim2.fromOffset(0, 5), Parent = frame })
			Theme.Text({ Text = entry.Reward.Label, Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, 76), Parent = frame })
			local action = button(frame, "", Theme.Green, UDim2.new(1, -24, 0, 42), UDim2.new(0, 12, 1, -54), function()
				local ok, label = Hud.Call("ClaimPlaytime", index)
				if ok then
					Sfx.Play("Reveal")
					Hud.Toast(`Erhalten: {label}`, "Success")
				end
			end)
			local function update()
				local playtime = State.Data.Playtime
				local left = entry.Minutes * 60 - playtime.Seconds
				local claimed = playtime.Claimed[tostring(index)]
				Theme.SetText(action, if claimed then "Abgeholt" elseif left > 0 then Format.Time(left) else "Abholen!")
				Theme.Paint(action, if claimed or left > 0 then Theme.Gray else Theme.Green)
			end
			table.insert(live, update)
			update()
		end
	end,
}

definitions.Daily = {
	Title = "Tägliche Belohnung", Icon = "Daily", Color = Theme.Orange, Keys = { "Daily" },
	Render = function(parent)
		list(parent, 12)
		local daily = State.Data.Daily
		local today = Formulas.Day(os.time())
		local available = daily.Day < today
		-- Serie reisst, wenn ein Tag ausgelassen wurde
		local streak = if daily.Day >= today - 1 then daily.Streak else 0
		local rewards = Config.Rewards.Daily
		local nextIndex = streak % #rewards + 1
		note(parent, 1, `Aktuelle Serie: {streak} {if streak == 1 then "Tag" else "Tage"}`)
		local cards = grid(parent, 2, 158, 142)
		for index, reward in rewards do
			local done = if available then index < nextIndex else index <= (streak - 1) % #rewards + 1
			local isNext = available and index == nextIndex
			local frame = Theme.Box(if isNext then Theme.Yellow elseif done then Theme.Green else Theme.Slate, { LayoutOrder = index, Parent = cards })
			Theme.Text({ Text = `Tag {index}`, Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 8), Parent = frame })
			local props = { Size = UDim2.new(1, 0, 0, 68), Position = UDim2.fromOffset(0, 32), Parent = frame }
			if done then
				Thumb.New("Icon", "Check", props)
			else
				rewardThumb(reward, props)
			end
			Theme.Text({ Text = reward.Label, Size = UDim2.new(1, -12, 0, 24), Position = UDim2.fromOffset(6, 104), Outline = 2, Parent = frame })
		end
		local holder = Theme.New("Frame", { Size = UDim2.fromOffset(300, 56), BackgroundTransparency = 1, LayoutOrder = 3, Parent = parent })
		button(holder, if available then "Abholen!" else "Komm morgen wieder", if available then Theme.Green else Theme.Gray, UDim2.fromScale(1, 1), UDim2.new(), function()
			local ok, label = Hud.Call("ClaimDaily")
			if ok then
				Sfx.Play("Reveal")
				Hud.Toast(`Erhalten: {label}`, "Success")
			end
		end)
	end,
}

----------------------------------------------------------------- Robux-Store

definitions.Store = {
	Title = "Store", Icon = "Store", Color = Theme.Yellow, Keys = { "Passes" },
	Render = function(parent)
		list(parent, 12)
		local cards = grid(parent, 1, 330, 132)
		local player = Players.LocalPlayer
		local function item(info: any, order: number, color: Color3, owned: boolean, prompt: () -> ())
			local frame = Theme.Box(color, { LayoutOrder = order, Parent = cards }, 8)
			rewardThumb(info, { Size = UDim2.fromOffset(96, 96), Position = UDim2.fromOffset(6, 16), Parent = frame })
			Theme.Text({ Text = info.Name, Size = UDim2.new(1, -116, 0, 32), Position = UDim2.fromOffset(104, 10), Parent = frame })
			Theme.Text({ Text = info.Text, Size = UDim2.new(1, -116, 0, 32), Position = UDim2.fromOffset(104, 44), Outline = 1.5, Parent = frame })
			local ready = info.Id ~= 0 and not owned
			button(frame, if owned then "Gekauft" elseif info.Id == 0 then "Bald verfügbar" else "Kaufen", if ready then Theme.Green else Theme.Gray, UDim2.new(1, -128, 0, 40), UDim2.fromOffset(110, 82), function()
				if ready then
					prompt()
				end
			end)
		end
		for index, pass in Config.Store.Passes do
			item(pass, index, Theme.Purple, State.Data.Passes[pass.Key] == true, function()
				MarketplaceService:PromptGamePassPurchase(player, pass.Id)
			end)
		end
		for index, product in Config.Store.Products do
			item(product, 10 + index, Theme.Orange, false, function()
				MarketplaceService:PromptProductPurchase(player, product.Id)
			end)
		end
	end,
}

----------------------------------------------------------------- Fenster

function Panels.IsOpen(): boolean
	return current ~= nil
end

function Panels.Close()
	if current then
		current = nil
		window.Visible = false
	end
end

function Panels.Open(name: string)
	if not definitions[name] then
		return
	end
	if current == name then
		Panels.Close()
		return
	end
	current = name
	local info = definitions[name]
	titleLabel.Text = info.Title
	if titleIcon then
		titleIcon:Destroy()
	end
	local kind, id = "Icon", info.Icon
	if id == "Pet" then
		kind, id = "Pet", "Penguin"
	end
	titleIcon = Thumb.New(kind, id, { Size = UDim2.fromOffset(112, 112), Position = UDim2.fromOffset(-16, -44), ZIndex = 6, Parent = window })
	body.CanvasPosition = Vector2.zero
	window.Visible = true
	render()
	windowScale.Scale = 0.75
	Theme.Tween(windowScale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
end

function Panels.Start()
	gui = Theme.New("ScreenGui", {
		Name = "Panels", ResetOnSpawn = false, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local holder = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(760, 540), BackgroundTransparency = 1, Parent = gui,
	})
	Theme.AutoScale(holder)
	window = Theme.New("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Dirt, Visible = false, Active = true, Parent = holder,
	}, { Theme.Corner(5), Theme.Stroke(5) })
	windowScale = Theme.New("UIScale", { Parent = window })
	-- Titel: Erde mit Graskante wie der Rand der Insel, darunter helles Papier im Holzrahmen
	titleBar = Theme.New("Frame", { Size = UDim2.new(1, 0, 0, 66), BackgroundTransparency = 1, Parent = window })
	Theme.Specks(titleBar, 14, Theme.Ink, 9)
	Theme.Grass(titleBar, 26, 20, 8)
	Theme.New("Frame", { Position = UDim2.fromOffset(12, 68), Size = UDim2.new(1, -24, 1, -80), BackgroundColor3 = Theme.Panel, Parent = window }, { Theme.Stroke(4) })
	titleLabel = Theme.Text({ Size = UDim2.new(1, -190, 0, 40), Position = UDim2.fromOffset(100, 18), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Left, Outline = 4, Parent = titleBar })
	Theme.Button({ Text = "X", Color = Theme.Red, Size = UDim2.fromOffset(50, 50), Position = UDim2.new(1, -60, 0, 6), TextInset = 0.18, ZIndex = 6, OnClick = Panels.Close, Parent = window })
	body = Theme.New("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 1, -88), BackgroundTransparency = 1,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 10, ScrollBarImageColor3 = Theme.Bark,
		ScrollingDirection = Enum.ScrollingDirection.Y, Parent = window,
	}, { Theme.New("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 14) }) })

	State.Observe(function(changes)
		if not current then
			return
		end
		for _, key in definitions[current].Keys do
			if changes[key] ~= nil then
				queueRender()
				return
			end
		end
		if changes.Money then
			Panels.RefreshPrices()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if current then
				for _, update in live do
					update()
				end
			end
		end
	end)
end

return Panels
