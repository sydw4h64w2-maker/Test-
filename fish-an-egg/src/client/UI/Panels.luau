--!strict
-- Alle Fenster: Shop, Verkauf, Eier, Pets, Index, Rebirth, Rewards, Daily, Store.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local AdminPanel = require(script.Parent.AdminPanel)
local Hud = require(script.Parent.Hud)
local MarketPanel = require(script.Parent.MarketPanel)
local TradePanel = require(script.Parent.TradePanel)
local Hotbar = require(script.Parent.Parent.Hotbar)
local Sfx = require(script.Parent.Parent.Sfx)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)
local Thumb = require(script.Parent.Thumb)

-- Wide: grosser Shop ohne Rahmen mit eigener Kopfleiste. Fixed: Render teilt die Fläche selbst auf, sonst wird gescrollt.
-- Leave: läuft, wenn das Fenster zugeht.
-- Tilt: leicht schräges Fenster (nur ohne Liste, gedrehte Listen schneiden in Roblox nichts ab)
type PanelInfo = { Title: string, Color: Color3, Keys: { string }, Render: (any) -> (), Wide: boolean?, Fixed: boolean?, Size: Vector2?, Tilt: number?, Leave: (() -> ())? }

local Panels = {}

local LEFT = Enum.TextXAlignment.Left
local DETAIL = Color3.fromRGB(84, 58, 150) -- lila Karte rechts neben den Fächern
local MAX_CARDS = 60 -- 3D-Vorschauen sind teuer, deshalb begrenzen

local gui: ScreenGui
local dim: Frame
local blur: BlurEffect
local holder: Frame
local window: Frame
local stage: Frame -- Inhalt des offenen Fensters
local header: Frame? -- Schilder neben dem Titel
local wallet: TextLabel? -- Geld in der Kopfleiste des Shops
local scroll: ScrollingFrame?
local current: string? = nil
local rodAtStand: string? = nil -- Angel, an deren Podest man steht
local tab: { [string]: string } = {} -- gewählter Reiter je Fenster
local priced: { { Button: TextButton, Cost: number, Color: Color3 } } = {}
local live: { () -> () } = {} -- Anzeigen, die sich jede Sekunde ändern
local definitions: { [string]: PanelInfo } = {}
local renderQueued = false
local openPanel: (string) -> ()
local closePanel: () -> ()

----------------------------------------------------------------- Bausteine

local function list(parent: Instance, padding: number)
	Theme.New("UIListLayout", { Padding = UDim.new(0, padding), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = parent })
end

local function scroller(parent: Instance, size: UDim2, position: UDim2): ScrollingFrame
	local frame = Theme.New("ScrollingFrame", {
		Size = size, Position = position, BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 8, ScrollBarImageColor3 = Theme.Yellow, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = parent,
	}, { Theme.New("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 14) }) })
	scroll = frame
	return frame
end

-- Violettes Schild neben dem Fenstertitel
local function pill(text: string, order: number?)
	if header then
		Theme.Pill(text, Theme.Purple, { Size = UDim2.fromOffset(math.max(96, utf8.len(text) :: number * 11 + 26), 32), LayoutOrder = order or 1, Parent = header })
	end
end

local function render()
	renderQueued = false
	if not current then
		return
	end
	local position = scroll and scroll.CanvasPosition
	scroll = nil -- nicht jede Seite hat eine Liste
	stage:ClearAllChildren()
	if header then
		for _, child in header:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end
	priced = {}
	live = {}
	local info = definitions[current]
	info.Render(if info.Fixed then stage else scroller(stage, UDim2.fromScale(1, 1), UDim2.new()))
	if scroll and position then
		(scroll :: ScrollingFrame).CanvasPosition = position
	end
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
	return Theme.Text({ Text = text, Size = UDim2.new(1, -30, 0, height or 26), LayoutOrder = order, Outline = 2.5, Parent = parent })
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

-- Farbe einer Seltenheit, satt genug für glänzende Karten
local function rarityColor(rarityId: string): Color3
	return if rarityId == "Common" then Theme.Gray:Lerp(Theme.White, 0.25) else Config.Rarities[rarityId].Color
end

-- Farbe eines Gegenstands: goldene und Regenbogen-Pets fallen auf
local function itemColor(item: any, rarityId: string): Color3
	return if item.Grade then Formulas.Grade(item).Color else rarityColor(rarityId)
end

-- Karte mit 3D-Vorschau vor dunklem Feld, Name und Seltenheitsfarbe
local function card(parent: Instance, kind: string, id: string, name: string, rarityId: string, order: number, hidden: boolean?): Frame
	local frame = Theme.Box(rarityColor(rarityId), { LayoutOrder = order, Parent = parent }, 16, 3)
	Theme.New("Frame", { Size = UDim2.new(1, -16, 0, 90), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = Theme.Dark(rarityColor(rarityId)), BackgroundTransparency = 0.45, Parent = frame }, { Theme.Corner(12) })
	Thumb.New(kind, id, { Size = UDim2.new(1, -8, 0, 98), Position = UDim2.fromOffset(4, 4), ZIndex = 2, Parent = frame }, hidden)
	Theme.Text({ Text = if hidden then "???" else name, Size = UDim2.new(1, -10, 0, 22), Position = UDim2.fromOffset(5, 100), Outline = 2.5, ZIndex = 3, Parent = frame })
	return frame
end

-- Dunkle Leiste mit limettengrüner Füllung
local function progressBar(parent: Instance, size: UDim2, position: UDim2, progress: number, text: string)
	local bar = Theme.New("Frame", { Size = size, Position = position, BackgroundColor3 = Theme.Navy, Parent = parent }, { Theme.Corner(20), Theme.Stroke(3) })
	if progress > 0 then
		Theme.Box(Theme.Green, { Size = UDim2.new(math.max(progress, 0.06), -6, 1, -6), Position = UDim2.fromOffset(3, 3), Parent = bar }, 20, 0)
	end
	Theme.Text({ Text = text, Size = UDim2.fromScale(0.9, 0.66), Position = UDim2.fromScale(0.05, 0.17), ZIndex = 3, Parent = bar })
end

-- Lange Leiste mit Reitern: der gewählte leuchtet grün. Einträge: { Name, Art, Bild }
local function capsule(parent: Instance, panel: string, entries: { { string } }, width: number, props: { [string]: any })
	props.Size, props.Parent = UDim2.fromOffset(width, 56), parent
	local bar = Theme.Box(Theme.Deep, props, 28, 4)
	local step = (width - 10) / #entries
	for index, entry in entries do
		local active = entry[1] == tab[panel]
		local item = Theme.Button({
			Text = entry[1], Color = if active then Theme.Green else Theme.Deep, Radius = 23, Size = UDim2.fromOffset(step - 4, 46), Position = UDim2.fromOffset(7 + (index - 1) * step, 5), ZIndex = 2, Parent = bar,
			OnClick = function()
				tab[panel] = entry[1]
				scroll = nil
				queueRender()
			end,
		})
		if not active then
			item.BackgroundTransparency = 1;
			(item:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled = false
			for _, name in { "Gloss", "Rim" } do
				(item:FindFirstChild(name) :: Frame):Destroy()
			end
		end
		local left = (step - 134) / 2
		local label = item:FindFirstChild("Label") :: TextLabel
		label.Size, label.Position, label.TextXAlignment = UDim2.fromOffset(78, 25), UDim2.fromOffset(left + 50, 10), LEFT
		Thumb.New(entry[2], entry[3], { Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(left + 4, 0), ZIndex = 3, Parent = item })
	end
end

-- Kopf der grossen Fenster: Titel, Reiter und Geld
local function topBar(parent: Instance, title: string, panel: string, entries: { { string } }, onPlus: () -> ())
	Theme.Title({ Text = title, Size = UDim2.fromOffset(148, 54), Position = UDim2.fromOffset(2, 0), TextXAlignment = LEFT, Outline = 5, Parent = parent })
	capsule(parent, panel, entries, 560, { Position = UDim2.fromOffset(158, 1) })
	local purse = Theme.Box(Theme.Deep, { Size = UDim2.fromOffset(196, 56), Position = UDim2.fromOffset(732, 1), Parent = parent }, 28, 4)
	Thumb.New("Icon", "Money", { Size = UDim2.fromOffset(60, 60), Position = UDim2.fromOffset(2, -3), ZIndex = 2, Parent = purse })
	wallet = Theme.Text({ Text = Format.Money(State.Data.Money), Size = UDim2.fromOffset(82, 27), Position = UDim2.fromOffset(62, 14), TextXAlignment = LEFT, ZIndex = 2, Parent = purse })
	Theme.Button({ Text = "+", Color = Theme.Green, Radius = 21, TextInset = 0, Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(148, 7), ZIndex = 2, Parent = purse, OnClick = onPlus })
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
		local x, y = Formulas.PetIncome(a.Item), Formulas.PetIncome(b.Item)
		return if x ~= y then x > y else a.Uid < b.Uid
	end)
end

----------------------------------------------------------------- Shop

-- Knopf einer Angel: ausgerüstet, ausrüsten, gesperrt oder kaufen
local function rodButton(parent: Instance, index: number, size: UDim2, position: UDim2)
	local data, rod = State.Data, Config.Rods[index]
	if data.EquippedRod == rod.Id then
		button(parent, "Aktiv", Theme.Gray, size, position, function() end)
	elseif data.Rods[rod.Id] then
		button(parent, "Anlegen", Theme.Blue, size, position, function()
			Hud.Call("EquipRod", rod.Id)
		end)
	elseif index > 1 and not data.Rods[Config.Rods[index - 1].Id] then
		button(parent, "Gesperrt", Theme.Gray, size, position, function()
			Hud.Toast("Kaufe zuerst: " .. Config.Rods[index - 1].Name, "Error")
		end)
	else
		priceButton(parent, "Kaufen", rod.Price, size, position, function()
			buy("BuyRod", rod.Id)
		end)
	end
end

local function robuxButton(parent: Instance, info: any, isPass: boolean, size: UDim2, position: UDim2)
	local rod = if info.Key == "ShopRod" then Config.ShopRod.Id else nil
	if rod and State.Data.Rods[rod] then -- gekauft: gleich hier anlegen
		local active = State.Data.EquippedRod == rod
		button(parent, if active then "Aktiv" else "Anlegen", if active then Theme.Gray else Theme.Blue, size, position, function()
			if not active then
				Hud.Call("EquipRod", rod)
			end
		end)
		return
	elseif info.Egg and State.Data.Passes.NoPaidEggs then
		button(parent, "Gesperrt", Theme.Gray, size, position, function()
			Hud.Toast("Dieses Ei kann man in deinem Land nicht kaufen", "Info")
		end)
		return
	end
	local owned = isPass and State.Data.Passes[info.Key] == true
	local ready = info.Id ~= 0 and not owned
	button(parent, if owned then "Gekauft" elseif ready then "Kaufen" else "Bald!", if owned then Theme.Gray else Theme.Green, size, position, function()
		if ready and isPass then
			MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, info.Id)
		elseif ready then
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, info.Id)
		elseif not owned then
			Hud.Toast("Das gibt es bald!", "Info")
		end
	end)
end

local function ribbon(parent: Instance, text: string, color: Color3, position: UDim2, width: number)
	local band = Theme.Box(color, { Size = UDim2.fromOffset(width, 30), Position = position, Rotation = -7, ZIndex = 6, Parent = parent }, 9, 3)
	Theme.Text({ Text = text, Size = UDim2.new(1, -12, 0.7, 0), Position = UDim2.new(0, 6, 0.15, 0), Outline = 2.5, ZIndex = 7, Parent = band })
end


local bannerPage = 1

-- Öffnet eine andere Seite des Shops
local function shopTab(name: string)
	tab.Shop = name
	queueRender()
end

local function banner(parent: Instance, size: UDim2, position: UDim2, colors: { Color3 }): Frame
	local frame = Theme.New("Frame", { Size = size, Position = position, BackgroundColor3 = Theme.White, Parent = parent }, { Theme.Corner(20), Theme.Stroke(4), Theme.Sweep(colors, 0) })
	Theme.Rim(frame, 20)
	Theme.Shine(frame, 20)
	return frame
end

-- Oben links: grosses Banner zum Blättern
local function renderBanner(parent: Instance)
	local pages = Config.Store.Shop.Banner
	local page = pages[bannerPage]
	local frame = banner(parent, UDim2.fromOffset(668, 210), UDim2.fromOffset(0, 76), page.Colors)
	Theme.Dots(frame, 44, Theme.White, 0.45)
	Theme.Rays(frame, 204, UDim2.new(1, -176, 0.5, 0), Theme.White, 0.86)
	Thumb.New(page.Kind, page.Id, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(300, 300), Position = UDim2.new(1, -176, 0.5, -14), ZIndex = 3, Parent = frame })
	Theme.Pill(page.Badge, Theme.Yellow, { Size = UDim2.fromOffset(136, 28), Position = UDim2.fromOffset(20, 14), Parent = frame })
	Theme.Title({ Text = page.Title, Size = UDim2.fromOffset(350, 58), Position = UDim2.fromOffset(20, 44), TextXAlignment = LEFT, Outline = 5, ZIndex = 4, Parent = frame })
	Theme.Text({ Text = page.Text, Size = UDim2.fromOffset(350, 23), Position = UDim2.fromOffset(22, 106), TextXAlignment = LEFT, ZIndex = 4, Parent = frame })
	robuxButton(frame, page.Item, page.Pass, UDim2.fromOffset(150, 56), UDim2.fromOffset(18, 138))
	button(frame, "Ansehen", Theme.Orange, UDim2.fromOffset(124, 46), UDim2.fromOffset(180, 146), function()
		shopTab(page.Tab)
	end)
	-- Blättern
	local pager = Theme.New("Frame", { Size = UDim2.fromOffset(144, 40), Position = UDim2.new(1, -156, 1, -50), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.4, ZIndex = 5, Parent = frame }, { Theme.Corner(20) })
	local x = 72 - (#pages * 16 + 10) / 2
	for index = 1, #pages do
		local wide = if index == bannerPage then 26 else 10
		Theme.New("Frame", { Size = UDim2.fromOffset(wide, 10), Position = UDim2.fromOffset(x, 15), BackgroundColor3 = Theme.White, BackgroundTransparency = if index == bannerPage then 0 else 0.5, ZIndex = 6, Parent = pager }, { Theme.Corner(5) })
		x += wide + 6
	end
	for side, text in { "<", ">" } do
		Theme.Button({ Text = text, Color = Theme.Blue, Radius = 17, TextInset = 0.08, Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(if side == 1 then 3 else 107, 3), ZIndex = 6, Parent = pager, OnClick = function()
			bannerPage = (bannerPage - 1 + (if side == 1 then -1 else 1)) % #pages + 1
			queueRender()
		end })
	end
end

-- Breite Karte: Ei links, mögliche Pets in der Mitte, Kaufliste rechts
local function renderLimited(parent: Instance, y: number, eggId: string)
	local limited = Config.Store.Shop.Eggs[eggId]
	local egg = Config.Eggs[eggId]
	local brown = limited.Dark
	local offers = {}
	for _, pack in Config.Store.EggPacks do
		if pack.Egg == eggId then
			table.insert(offers, pack)
		end
	end
	local card = banner(parent, UDim2.fromOffset(1000, 256), UDim2.fromOffset(0, y), limited.Colors)
	Theme.Dots(card, 44, Theme.White, 0.45)
	local showcase = Theme.Box(brown, { Size = UDim2.fromOffset(218, 234), Position = UDim2.fromOffset(11, 11), Parent = card }, 16, 3)
	Theme.Rays(showcase, 206, UDim2.fromOffset(109, 100), Theme.Yellow, 0.84)
	Thumb.New("Egg", eggId, { Size = UDim2.fromOffset(214, 214), Position = UDim2.fromOffset(2, -8), ZIndex = 2, Parent = showcase })
	Theme.Pill(`Brütet {egg.HatchTime} s`, brown, { Size = UDim2.fromOffset(184, 32), Position = UDim2.fromOffset(17, 192), ZIndex = 3, Parent = showcase })
	ribbon(card, limited.Ribbon, Theme.Pink, UDim2.fromOffset(2, 8), 116)

	local width = math.min(260, utf8.len(egg.Name) :: number * 25)
	Theme.Title({ Text = egg.Name, Size = UDim2.fromOffset(width, 54), Position = UDim2.fromOffset(246, 8), TextXAlignment = LEFT, Outline = 5, Parent = card })
	local pillX = 246 + width + 12
	local exclusive = Theme.Box(Theme.Purple, { Size = UDim2.fromOffset(138, 38), Position = UDim2.fromOffset(pillX, 18), Parent = card }, 12, 3)
	Theme.Text({ Text = "EXKLUSIV", Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 8), Parent = exclusive })
	Theme.Text({ Text = limited.Text, Size = UDim2.fromOffset(470, 22), Position = UDim2.fromOffset(248, 66), TextXAlignment = LEFT, Parent = card })
	-- die Pets werden von links nach rechts grösser und seltener; darunter die echte Chance mit eigenem Glück
	local chances = Formulas.Chances(egg.Pets, Formulas.PetLuck(State.Data.Rebirths, State.Data.Passes))
	local x = 238
	for index, entry in chances do
		local pet = Config.Pets[entry.Id]
		local size = 72 + index * 12
		Theme.New("Frame", { Size = UDim2.fromOffset(size * 0.7, 12), Position = UDim2.fromOffset(x + size * 0.15, 198), BackgroundColor3 = brown, BackgroundTransparency = 0.7, Parent = card }, { Theme.Corner(6) })
		Thumb.New("Pet", entry.Id, { Size = UDim2.fromOffset(size + 6, size + 6), Position = UDim2.fromOffset(x - 3, 206 - size), ZIndex = 2, Parent = card })
		Theme.Text({ Text = pet.Name, Size = UDim2.fromOffset(size - 15, 18), Position = UDim2.fromOffset(x + 7, 210), Outline = 2, ZIndex = 3, Parent = card })
		Theme.Text({ Text = if entry.Chance > 0.1 then `{math.floor(entry.Chance * 100)} %` else Format.Odds(entry.Chance), TextColor3 = Config.Rarities[pet.Rarity].Color:Lerp(Theme.White, 0.25), Size = UDim2.fromOffset(size, 17), Position = UDim2.fromOffset(x, 229), Outline = 2, ZIndex = 3, Parent = card })
		x += size - 9
	end

	local eggs: { string } = {}
	for uid, item in State.Data.Eggs do
		if item.Id == eggId and not item.Nest then
			table.insert(eggs, uid)
		end
	end
	local have = Theme.Box(brown, { Size = UDim2.fromOffset(236, 52), Position = UDim2.fromOffset(752, 11), Parent = card }, 14, 3)
	Theme.Text({ Text = `Du hast {#eggs}`, Size = UDim2.fromOffset(104, 24), Position = UDim2.fromOffset(12, 14), TextXAlignment = LEFT, Parent = have })
	button(have, "Ausbrüten", if #eggs > 0 then Theme.Cyan else Theme.Gray, UDim2.fromOffset(106, 38), UDim2.fromOffset(124, 7), function()
		if #eggs == 0 then
			Hud.Toast(`Du hast gerade kein {egg.Name}`, "Info")
		elseif Hud.Call("PlaceEgg", eggs[1]) then
			Hud.Toast("Liegt am Brutplatz!", "Success")
		end
	end)
	for index, offer in offers do
		local line = Theme.New("Frame", { Size = UDim2.fromOffset(236, 53), Position = UDim2.fromOffset(752, 11 + index * 60), BackgroundColor3 = Theme.White, Parent = card }, { Theme.Corner(14), Theme.Stroke(3) })
		Theme.Text({ Text = offer.Name, Size = UDim2.fromOffset(104, 25), Position = UDim2.fromOffset(14, 14), TextXAlignment = LEFT, TextColor3 = Theme.Ink, Outline = false, Parent = line })
		robuxButton(line, offer, false, UDim2.fromOffset(104, 40), UDim2.fromOffset(124, 6))
		if index == #offers then
			Theme.Pill("BESTER PREIS", Theme.Yellow, { Size = UDim2.fromOffset(112, 22), Position = UDim2.fromOffset(8, -13), ZIndex = 4, Parent = line })
		end
	end
end

-- Karte für Pässe, Geld und Eier. info = nil ist ein freier Platz für später
local function offerCard(parent: Instance, index: number, y: number, info: any?, isPass: boolean, color: Color3)
	local size, position = UDim2.fromOffset(322, 232), UDim2.fromOffset((index - 1) % 3 * 339, y + (index - 1) // 3 * 248)
	if not info then
		local slot = Theme.New("Frame", { Size = size, Position = position, BackgroundColor3 = Theme.Navy, BackgroundTransparency = 0.35, Parent = parent }, { Theme.Corner(22), Theme.Stroke(4) })
		Theme.Dots(slot, 16, Theme.White, 0.85)
		Theme.Title({ Text = "?", Size = UDim2.new(1, 0, 0, 100), Position = UDim2.fromOffset(0, 40), Outline = 6, Parent = slot })
		Theme.Text({ Text = "Bald mehr", Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 156), Parent = slot })
		return
	end
	local frame = Theme.Box(color, { Size = size, Position = position, Parent = parent }, 22, 4)
	Theme.Dots(frame, 16, Theme.White, 0.55)
	Theme.Rays(frame, 130, UDim2.fromOffset(161, 68), Theme.White, 0.8)
	local picture = { Size = UDim2.fromOffset(168, 168), Position = UDim2.fromOffset(77, -18), ZIndex = 2, Parent = frame }
	if info.Kind then
		Thumb.New(info.Kind, info.Picture, picture)
	else
		rewardThumb(info, picture)
	end
	Theme.Title({ Text = info.Name, Size = UDim2.new(1, -24, 0, 38), Position = UDim2.fromOffset(12, 114), Outline = 4, ZIndex = 3, Parent = frame })
	Theme.Text({ Text = info.Text, Size = UDim2.new(1, -24, 0, 21), Position = UDim2.fromOffset(12, 154), ZIndex = 3, Parent = frame })
	robuxButton(frame, info, isPass, UDim2.fromOffset(200, 44), UDim2.fromOffset(61, 180))
end

tab.Shop = "Deals"
definitions.Shop = {
	Title = "Shop", Color = Theme.Teal, Keys = { "Passes", "Eggs", "Rods", "EquippedRod", "Rebirths" }, Wide = true, Fixed = true,
	Render = function(parent)
		local store = Config.Store
		topBar(parent, "Shop", "Shop", { { "Deals", "Icon", "Store" }, { "Eier", "Icon", "Eggs" }, { "Pässe", "Icon", "Star" }, { "Geld", "Icon", "Money" } }, function()
			shopTab("Geld")
		end)

		if tab.Shop == "Deals" then
			renderBanner(parent)
			-- rechts oben: zwei kleine Angebote
			for index, side in store.Shop.Side do
				local frame = banner(parent, UDim2.fromOffset(316, 97), UDim2.fromOffset(684, 76 + (index - 1) * 113), side.Colors)
				Theme.Dots(frame, 18, Theme.White, 0.5)
				if index == 2 then -- Bild im leuchtenden Ring
					Theme.New("Frame", { Size = UDim2.fromOffset(80, 80), Position = UDim2.fromOffset(12, 9), BackgroundColor3 = Theme.Navy, Parent = frame }, { Theme.Corner(40), Theme.Stroke(4, Theme.Cyan) })
				end
				Thumb.New(side.Kind, side.Id, { Size = UDim2.fromOffset(112, 112), Position = UDim2.fromOffset(-4, -9), ZIndex = 2, Parent = frame })
				Theme.Text({ Text = side.Title, TextColor3 = side.TextColor, Size = UDim2.fromOffset(200, 32), Position = UDim2.fromOffset(106, 5), TextXAlignment = LEFT, Outline = 4, Parent = frame })
				Theme.Text({ Text = side.Text, Size = UDim2.fromOffset(200, 18), Position = UDim2.fromOffset(106, 38), TextXAlignment = LEFT, Outline = 2, Parent = frame })
				robuxButton(frame, side.Item, side.Pass, UDim2.fromOffset(104, 32), UDim2.fromOffset(106, 58))
				if side.Ribbon then
					ribbon(frame, side.Ribbon, Theme.Red, UDim2.fromOffset(-14, -10), 74)
				end
			end
			renderLimited(parent, 302, store.Shop.Limited)
			-- Banner blättert von selbst weiter
			local ticks = 0
			table.insert(live, function()
				ticks += 1
				if ticks == 14 then
					bannerPage = bannerPage % #store.Shop.Banner + 1
					queueRender()
				end
			end)
			return
		end

		local items: { any }, isPass, colors = {}, false, { Theme.Cyan, Theme.Pink, Theme.Mint, Theme.Yellow, Theme.Orange, Theme.Purple }
		if tab.Shop == "Eier" then
			renderLimited(parent, 76, "LuckyEgg")
			renderLimited(parent, 344, "PirateEgg")
			return
		elseif tab.Shop == "Pässe" then
			local rod = store.ShopRod
			items = { { Key = rod.Key, Id = rod.Id, Name = rod.Name, Text = rod.Text, Kind = "Rod", Picture = rod.Rod }, store.Passes[1], store.Passes[2] }
			isPass, colors = true, { Theme.Purple, Theme.Mint, Theme.Orange, Theme.Cyan, Theme.Pink, Theme.Yellow }
		else
			items, colors = store.Products, { Theme.Yellow, Theme.Cyan, Theme.Mint, Theme.Pink, Theme.Orange, Theme.Purple }
		end
		for index = 1, 6 do
			offerCard(parent, index, 76, items[index], isPass, colors[index])
		end
	end,
}

----------------------------------------------------------------- Eier und Pets

local picked: { [string]: string } = {} -- markierter Gegenstand je Fenster

-- Rucksack: Fächer links, markierter Gegenstand gross rechts, Knöpfe darunter
local function inventory(parent: Frame, kind: string, items: { any }, actions: { { any } }, emptyText: string, detail: (Frame, any) -> ())
	for index, action in actions do
		local width = 720 / #actions
		button(parent, action[1], action[2], UDim2.fromOffset(width - 12, 54), UDim2.new(0, 6 + (index - 1) * width, 1, -58), action[3])
	end
	local cells = grid(scroller(parent, UDim2.new(0, 470, 1, -70), UDim2.new()), 1, 78, 78)
	local side = Theme.Box(DETAIL, { Size = UDim2.new(0, 242, 1, -72), Position = UDim2.fromOffset(478, 2), Parent = parent }, 20, 3)
	Theme.Dots(side, 16, Theme.White, 0.85)
	local content = Theme.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2, Parent = side })

	local strokes: { [string]: UIStroke } = {}
	local fixed = #live
	local function show(entry: any)
		for uid, stroke in strokes do
			stroke.Color = if uid == entry.Uid then Theme.White else Theme.Ink
			stroke.Thickness = if uid == entry.Uid then 4 else 3
		end
		picked[kind] = entry.Uid
		content:ClearAllChildren()
		while #live > fixed do -- Uhr des vorher gezeigten Eis
			table.remove(live)
		end
		detail(content, entry)
	end

	local selected: any = nil
	for index, entry in items do
		if index > MAX_CARDS then
			break
		end
		local info: any = (Config :: any)[kind .. "s"][entry.Item.Id]
		local used = entry.Item.Slot or entry.Item.Nest
		local box = Theme.Button({ Color = itemColor(entry.Item, info.Rarity), Radius = 16, LayoutOrder = index, Parent = cells, OnClick = function()
			show(entry)
		end })
		strokes[entry.Uid] = box:FindFirstChildOfClass("UIStroke") :: UIStroke
		Thumb.New(kind, if kind == "Pet" then Formulas.PetKey(entry.Item) else entry.Item.Id, { Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 2), ZIndex = 2, Parent = box })
		if kind == "Pet" then
			Theme.Text({ Text = Format.Money(Formulas.PetIncome(entry.Item)), Size = UDim2.fromOffset(66, 17), Position = UDim2.new(1, -70, 1, -20), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = box })
		end
		if entry.Item.Size then
			local size = Formulas.Size(entry.Item)
			Theme.Text({ Text = size.Name, Size = UDim2.fromOffset(60, 18), Position = UDim2.fromOffset(5, 3), TextColor3 = size.Color, TextXAlignment = LEFT, ZIndex = 4, Parent = box })
		end
		if used then -- grüner Haken: steht im Gehege
			local mark = Theme.Box(Theme.Green, { Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, -20, 0, -6), ZIndex = 5, Parent = box }, 13, 2.5)
			Thumb.New("Icon", "Check", { Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = mark })
		end
		if entry.Uid == picked[kind] or (not selected and not used) then
			selected = entry
		end
	end
	for index = #items + 1, 20 do -- leere Fächer
		Theme.New("Frame", { LayoutOrder = index, BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.65, Parent = cells }, { Theme.Corner(16) })
	end
	selected = selected or items[1]
	if selected then
		show(selected)
	else
		Theme.Text({ Text = emptyText, Size = UDim2.new(1, -30, 0, 110), Position = UDim2.new(0, 15, 0.3, 0), Parent = content })
	end
end

-- Grosses Bild mit Strahlen, Name und Seltenheit
local function portrait(parent: Frame, kind: string, id: string, info: any, height: number, title: string?)
	local color = rarityColor(info.Rarity)
	local box = Theme.Box(Theme.Dark(color), { Size = UDim2.new(1, -28, 0, height), Position = UDim2.fromOffset(14, 14), Parent = parent }, 16, 3)
	Theme.Rays(box, height - 8, UDim2.fromScale(0.5, 0.5), color, 0.75)
	Thumb.New(kind, id, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(height, height), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2, Parent = box })
	Theme.Text({ Text = title or info.Name, Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, height + 20), Outline = 3.5, Parent = parent })
	Theme.Pill(Config.Rarities[info.Rarity].Name, color, { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(130, 26), Position = UDim2.new(0.5, 0, 0, height + 54), Parent = parent })
end

definitions.Eier = {
	Title = "Eier", Color = Theme.Pink, Keys = { "Eggs", "HatchLevel" }, Fixed = true,
	Render = function(parent)
		local data = State.Data
		local eggs = sortedEggs()
		pill(`{#eggs} Eier`)
		pill(`Nester {count(data.Eggs, "Nest")}/{Config.Hatchery[data.HatchLevel].Nests}`, 2)
		inventory(parent, "Egg", eggs, {
			{ "Zum Brutplatz", Theme.Green, function()
				closePanel()
				Hud.Call("Teleport", "Eggs")
			end },
			{ "Verkaufen", Theme.Red, function()
				tab.Sell = "Eier"
				openPanel("Sell")
			end },
		}, "Noch keine Eier. Ab ans Ufer und Angel auswerfen!", function(side, entry)
			local egg = Config.Eggs[entry.Item.Id]
			portrait(side, "Egg", entry.Item.Id, egg, 126)
			-- was drin sein kann
			local index = 0
			local chances = table.clone(Formulas.Chances(egg.Pets, Formulas.PetLuck(data.Rebirths, data.Passes)))
			table.sort(chances, function(a, b)
				return a.Chance > b.Chance
			end)
			for _, chance in chances do
				if chance.Chance > 0 and index < 6 then
					local pet = Config.Pets[chance.Id]
					local cell = Theme.Box(rarityColor(pet.Rarity), { Size = UDim2.fromOffset(66, 42), Position = UDim2.fromOffset(16 + index % 3 * 72, 214 + index // 3 * 47), Parent = side }, 10, 2)
					Thumb.New("Pet", chance.Id, { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(16, -2), ZIndex = 2, Parent = cell }, data.Index[chance.Id] == nil)
					Theme.Text({ Text = Format.Odds(chance.Chance), Size = UDim2.new(1, -4, 0, 14), Position = UDim2.new(0, 2, 1, -15), Outline = 2, ZIndex = 3, Parent = cell })
					index += 1
				end
			end
			local size, position = UDim2.new(1, -28, 0, 46), UDim2.new(0, 14, 1, -58)
			if entry.Item.Nest then
				local action = button(side, "", Theme.Green, size, position, function()
					if os.time() >= entry.Item.ReadyAt then
						closePanel()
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
				button(side, "Auswählen", Theme.Green, size, position, function()
					closePanel()
					Hotbar.Select("Egg", entry.Item)
				end)
			end
		end)
	end,
}

definitions.Pets = {
	Title = "Pets", Color = Theme.Yellow, Keys = { "Pets", "PenLevel", "Rebirths", "Passes" }, Fixed = true,
	Render = function(parent)
		local data = State.Data
		local pets = sortedPets()
		pill(`Im Gehege {count(data.Pets, "Slot")}/{Config.Pen[data.PenLevel].Slots}`)
		pill(`{#pets} Pets`, 2)
		inventory(parent, "Pet", pets, {
			{ "Best Pets", Theme.Green, function()
				if Hud.Call("PlaceBestPets") then
					Hud.Toast("Deine besten Pets sind im Gehege!", "Success")
				end
			end },
			{ "Verkaufen", Theme.Red, function()
				tab.Sell = "Pets"
				openPanel("Sell")
			end },
		}, "Noch keine Pets. Lege ein Ei auf den Brutplatz und lass es schlüpfen!", function(side, entry)
			local pet = Config.Pets[entry.Item.Id]
			portrait(side, "Pet", Formulas.PetKey(entry.Item), pet, 150, Formulas.PetName(entry.Item))
			local line = Theme.New("Frame", { Size = UDim2.new(1, -28, 0, 44), Position = UDim2.fromOffset(14, 246), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.45, Parent = side }, { Theme.Corner(12) })
			Thumb.New("Icon", "Money", { Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(6, -2), Parent = line })
			Theme.Text({ Text = Format.Money(Formulas.PetIncome(entry.Item)) .. "/s", Size = UDim2.new(1, -66, 0, 26), Position = UDim2.fromOffset(56, 9), TextColor3 = Theme.Money, TextXAlignment = LEFT, Parent = line })
			if Config.Boss.ByPet[entry.Item.Id] then -- der Bonus wirkt nur im Gehege
				Theme.Text({ Text = `Gehege +{Formulas.Percent(1 + Config.Boss.PetBonus)} % Geld`, Size = UDim2.new(1, -28, 0, 22), Position = UDim2.fromOffset(14, 294), TextColor3 = Theme.Yellow, Outline = 2.5, Parent = side })
			end
			local placed = entry.Item.Slot ~= nil
			button(side, if placed then "Einpacken" else "Auswählen", if placed then Theme.Orange else Theme.Green, UDim2.new(1, -28, 0, 50), UDim2.new(0, 14, 1, -62), function()
				if placed then
					Hud.Call("StorePet", entry.Uid)
				else
					closePanel()
					Hotbar.Select("Pet", entry.Item)
				end
			end)
		end)
	end,
}

----------------------------------------------------------------- Fusions-Reaktor

local fusionPick: string? = nil

definitions.Fusion = {
	Title = "Pet-Fusion", Color = Theme.Purple, Keys = { "Pets" }, Fixed = true,
	Render = function(parent)
		local need = Config.Fusion.Need
		-- gleiche Pets zusammenfassen; was im Gehege steht, zählt nur als Hinweis
		local stacks: { [string]: any } = {}
		for _, pet in State.Data.Pets do
			local key = Formulas.PetStack(pet)
			local stack = stacks[key] or { Item = pet, Count = 0, Placed = 0 }
			stacks[key] = stack
			if pet.Slot then
				stack.Placed += 1
			else
				stack.Count += 1
			end
		end
		local items = sorted(stacks, function(a, b)
			local x, y = a.Item.Count >= need, b.Item.Count >= need
			local top = #Config.Fusion.List
			x, y = x and Formulas.Grade(a.Item.Item).Order < top, y and Formulas.Grade(b.Item.Item).Order < top
			if x ~= y then
				return x
			elseif a.Item.Count ~= b.Item.Count then
				return a.Item.Count > b.Item.Count
			end
			local first, second = Formulas.PetIncome(a.Item.Item), Formulas.PetIncome(b.Item.Item)
			return if first ~= second then first > second else a.Uid < b.Uid
		end)
		pill(`{need} gleiche = 1 besseres`)

		local cells = grid(scroller(parent, UDim2.new(0, 352, 1, 0), UDim2.new()), 1, 98, 112)
		local side = Theme.Box(DETAIL, { Size = UDim2.new(0, 360, 1, -4), Position = UDim2.fromOffset(360, 2), Parent = parent }, 20, 3)
		Theme.Dots(side, 20, Theme.White, 0.85)
		if #items == 0 then
			Theme.Text({ Text = "Du hast noch keine Pets. Lass erst ein paar Eier schlüpfen!", Size = UDim2.new(1, -40, 0, 110), Position = UDim2.new(0, 20, 0.35, 0), Parent = side })
			return
		end
		local chosen = items[1]
		for _, entry in items do
			if entry.Uid == fusionPick then
				chosen = entry
			end
		end
		for index, entry in items do
			if index > MAX_CARDS then
				break
			end
			local stack = entry.Item
			local box = Theme.Button({ Color = itemColor(stack.Item, Config.Pets[stack.Item.Id].Rarity), Radius = 16, LayoutOrder = index, Parent = cells, OnClick = function()
				fusionPick = entry.Uid
				queueRender()
			end })
			box.Name = "Stack"
			if entry == chosen then
				local stroke = box:FindFirstChildOfClass("UIStroke") :: UIStroke
				stroke.Color, stroke.Thickness = Theme.White, 4
			end
			Thumb.New("Pet", Formulas.PetKey(stack.Item), { Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(7, 2), ZIndex = 2, Parent = box })
			local size = Formulas.Size(stack.Item)
			if size.Order > 1 then
				Theme.Text({ Text = size.Name, Size = UDim2.fromOffset(60, 18), Position = UDim2.fromOffset(5, 3), TextColor3 = size.Color, TextXAlignment = LEFT, ZIndex = 4, Parent = box })
			end
			local done = Formulas.Grade(stack.Item).Order == #Config.Fusion.List
			progressBar(box, UDim2.fromOffset(86, 22), UDim2.fromOffset(6, 85), if done then 1 else math.min(stack.Count / need, 1), if done then "MAX" else `{stack.Count}/{need}`)
		end

		-- rechts: aus fünf wird eins
		local stack = chosen.Item
		local item = stack.Item
		local nextGrade = Config.Fusion.List[Formulas.Grade(item).Order + 1]
		local function picture(pet: any, x: number, size: number, y: number)
			local frame = Theme.Box(Theme.Dark(itemColor(pet, Config.Pets[pet.Id].Rarity)), { Size = UDim2.fromOffset(size, size), Position = UDim2.fromOffset(x, y), Parent = side }, 18, 3)
			Theme.Rays(frame, size - 8, UDim2.fromScale(0.5, 0.5), Formulas.Grade(pet).Color, 0.7)
			Thumb.New("Pet", Formulas.PetKey(pet), { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = frame })
			return frame
		end
		if not nextGrade then
			picture(item, 85, 190, 22)
			Theme.Text({ Text = Formulas.PetName(item), Size = UDim2.new(1, -30, 0, 36), Position = UDim2.fromOffset(15, 226), Outline = 3.5, Parent = side })
			Theme.Text({ Text = "Besser geht es nicht!", Size = UDim2.new(1, -30, 0, 26), Position = UDim2.fromOffset(15, 270), TextColor3 = Theme.Yellow, Parent = side })
			return
		end
		local result = { Id = item.Id, Size = item.Size, Grade = nextGrade.Id }
		local from = picture(item, 14, 112, 66)
		Theme.Pill(`{need}x`, Theme.Red, { Size = UDim2.fromOffset(56, 30), Position = UDim2.fromOffset(-6, -12), ZIndex = 4, Parent = from })
		Theme.Text({ Text = ">", Size = UDim2.fromOffset(34, 60), Position = UDim2.fromOffset(131, 92), TextColor3 = Theme.Yellow, Outline = 4, Parent = side })
		picture(result, 168, 178, 20)
		Theme.Text({ Text = Formulas.PetName(result), Size = UDim2.new(1, -30, 0, 34), Position = UDim2.fromOffset(15, 208), TextColor3 = nextGrade.Color, Outline = 3.5, Parent = side })
		Theme.Text({ Text = `{Format.Money(Formulas.PetIncome(item))}/s  >  {Format.Money(Formulas.PetIncome(result))}/s`, Size = UDim2.new(1, -40, 0, 28), Position = UDim2.fromOffset(20, 246), TextColor3 = Theme.Money, Parent = side })
		progressBar(side, UDim2.new(1, -40, 0, 34), UDim2.fromOffset(20, 286), math.min(stack.Count / need, 1), `{stack.Count}/{need} im Rucksack`)
		if stack.Placed > 0 and stack.Count < need then
			Theme.Text({ Text = `{stack.Placed} weitere im Gehege. Packe sie ein, dann zählen sie mit.`, Size = UDim2.new(1, -40, 0, 20), Position = UDim2.fromOffset(20, 326), Outline = 2, Parent = side })
		end

		local times = stack.Count // need
		local function fuse(count: number)
			local ok = Hud.Call("Fuse", chosen.Uid, count)
			if ok then
				closePanel()
			end
		end
		if times < 1 then
			button(side, `Noch {need - stack.Count} sammeln`, Theme.Gray, UDim2.new(1, -40, 0, 58), UDim2.new(0, 20, 1, -72), function()
				Hud.Toast(`Du brauchst {need} gleiche Pets im Rucksack`, "Error")
			end)
		elseif times == 1 then
			button(side, "VERSCHMELZEN!", Theme.Green, UDim2.new(1, -40, 0, 58), UDim2.new(0, 20, 1, -72), function()
				fuse(1)
			end)
		else
			button(side, "VERSCHMELZEN!", Theme.Green, UDim2.new(1, -150, 0, 58), UDim2.new(0, 20, 1, -72), function()
				fuse(1)
			end)
			button(side, `Alle x{times}`, Theme.Orange, UDim2.fromOffset(102, 58), UDim2.new(1, -122, 1, -72), function()
				fuse(times)
			end)
		end
	end,
}

----------------------------------------------------------------- Angelstand

tab.Angeln = "Alle"
definitions.Angeln = {
	Title = "Angelstand", Color = Theme.Cyan, Keys = { "Rods", "EquippedRod" }, Wide = true, Fixed = true,
	Render = function(parent)
		local data = State.Data
		local WIDTH, GAP = 300, 14
		local reopened = scroll ~= nil
		if rodAtStand then
			tab.Angeln = "Alle"
		end
		topBar(parent, "Angeln", "Angeln", { { "Alle", "Rod", "Gold" }, { "Meine", "Icon", "Check" }, { "Fehlen", "Icon", "Star" } }, function()
			tab.Shop = "Geld"
			openPanel("Shop")
		end)

		-- Kraft je Durchgang am eigenen Teich ohne den Anteil der Angel
		local perRod = Formulas.StrengthMultiplier(data, data.Passes) / Formulas.RodPower(data)
		local shown: { number }, owned, nextRod = {}, 0, 0
		for index, rod in Config.Rods do
			local has = data.Rods[rod.Id] ~= nil
			owned += if has then 1 else 0
			nextRod = if not has and nextRod == 0 then index else nextRod
			if tab.Angeln == "Alle" or (tab.Angeln == "Meine") == has then
				table.insert(shown, index)
			end
		end

		local cards = Theme.New("ScrollingFrame", {
			Size = UDim2.fromOffset(1000, 420), Position = UDim2.fromOffset(0, 70), BackgroundTransparency = 1, CanvasSize = UDim2.fromOffset(#shown * (WIDTH + GAP) + 2, 0),
			ScrollBarThickness = 8, ScrollBarImageColor3 = Theme.Green, ScrollingDirection = Enum.ScrollingDirection.X, Parent = parent,
		})
		local target = 1
		for place, index in shown do
			local rod = Config.Rods[index]
			if rod.Id == rodAtStand or (not rodAtStand and index == nextRod) then
				target = place
			end
			local color = rarityColor(rod.Rarity)
			local frame = Theme.Box(color, { Name = rod.Id, Size = UDim2.fromOffset(WIDTH, 390), Position = UDim2.fromOffset(6 + (place - 1) * (WIDTH + GAP), 14), Parent = cards }, 22, 4)
			Theme.Dots(frame, 20, Theme.White, 0.5)
			-- dunkles Schaufenster mit der Angel
			local box = Theme.Box(Theme.Dark(color), { Size = UDim2.fromOffset(276, 214), Position = UDim2.fromOffset(12, 12), Parent = frame }, 16, 3)
			Theme.Rays(box, 204, UDim2.fromScale(0.5, 0.5), color, 0.72)
			Thumb.New("Rod", rod.Id, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(234, 234), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2, Parent = box })
			Theme.Pill(Config.Rarities[rod.Rarity].Name, color, { Size = UDim2.fromOffset(108, 28), Position = UDim2.new(1, -118, 1, -38), ZIndex = 4, Parent = box })
			if data.EquippedRod == rod.Id then
				ribbon(frame, "AUSGERÜSTET", Theme.Mint, UDim2.fromOffset(2, 4), 136)
			elseif index == nextRod then
				ribbon(frame, "ALS NÄCHSTES!", Theme.Red, UDim2.fromOffset(2, 4), 146)
				Theme.Shine(frame, 22)
			end
			Theme.Title({ Text = rod.Name, Size = UDim2.fromOffset(276, 42), Position = UDim2.fromOffset(12, 230), Outline = 5, Parent = frame })
			Theme.Text({ Text = `+{Format.Short(Formulas.TrainStrength(data.PondLevel, perRod * rod.Multiplier))} Kraft / {Config.Game.Training.Seconds} s`, Size = UDim2.fromOffset(276, 26), Position = UDim2.fromOffset(12, 279), Parent = frame })
			-- weisse Kaufzeile: links Preis, rechts Knopf
			local line = Theme.New("Frame", { Size = UDim2.fromOffset(276, 60), Position = UDim2.fromOffset(12, 316), BackgroundColor3 = Theme.White, Parent = frame }, { Theme.Corner(16), Theme.Stroke(3) })
			Theme.Text({ Text = if data.Rods[rod.Id] then "Gehört dir" elseif rod.Price == 0 then "Gratis" else Format.Money(rod.Price), Size = UDim2.fromOffset(118, 28), Position = UDim2.fromOffset(14, 16), TextXAlignment = LEFT, TextColor3 = Theme.Ink, Outline = false, Parent = line })
			rodButton(line, index, UDim2.fromOffset(130, 46), UDim2.fromOffset(139, 7))
		end
		if #shown == 0 then
			Theme.Title({ Text = "Du hast schon alle Angeln!", Size = UDim2.fromOffset(600, 60), Position = UDim2.fromOffset(200, 230), Outline = 5, Parent = parent })
		end

		progressBar(parent, UDim2.fromOffset(420, 44), UDim2.fromOffset(6, 508), owned / #Config.Rods, `{owned} / {#Config.Rods} Angeln gesammelt`)

		-- Blättern wie im Shop: Pfeile und Punkte
		local step = (WIDTH + GAP) * (holder:FindFirstChild("ScreenScale") :: UIScale).Scale -- Scrollwerte sind echte Pixel
		local pages = math.max(1, #shown - 2)
		local width = 88 + pages * 16 + 22
		local pager = Theme.New("Frame", { Size = UDim2.fromOffset(width, 48), Position = UDim2.fromOffset(994 - width, 506), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.35, Parent = parent }, { Theme.Corner(24), Theme.Stroke(3) })
		local dots: { Frame } = {}
		for index = 1, pages do
			dots[index] = Theme.New("Frame", { Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Theme.White, Parent = pager }, { Theme.Corner(5) })
		end
		local function update()
			local page = math.clamp(math.floor(cards.CanvasPosition.X / step + 0.5) + 1, 1, pages)
			local x = 50
			for index, dot in dots do
				local size = if index == page then 26 else 10
				dot.Size, dot.Position = UDim2.fromOffset(size, 10), UDim2.fromOffset(x, 19)
				dot.BackgroundTransparency = if index == page then 0 else 0.5
				x += size + 6
			end
			return page
		end
		for side = -1, 1, 2 do
			Theme.Button({ Text = if side < 0 then "<" else ">", Color = Theme.Blue, Radius = 20, TextInset = 0.08, Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(if side < 0 then 4 else width - 44, 4), ZIndex = 2, Parent = pager, OnClick = function()
				local page = math.clamp(update() + side, 1, pages)
				Theme.Tween(cards, 0.3, { CanvasPosition = Vector2.new((page - 1) * step, 0) })
			end })
		end
		-- beim Öffnen gleich zur Angel vom Podest oder zur nächsten kaufbaren
		cards.CanvasPosition = if reopened then (scroll :: ScrollingFrame).CanvasPosition else Vector2.new(math.max(0, target - 2) * step, 0)
		rodAtStand = nil
		scroll = cards
		update()
		cards:GetPropertyChangedSignal("CanvasPosition"):Connect(update)
	end,
}

----------------------------------------------------------------- Verkauf

tab.Sell = "Eier"
definitions.Sell = {
	Title = "Verkaufen", Color = Theme.Red, Keys = { "Eggs", "Pets" },
	Render = function(parent)
		list(parent, 10)
		capsule(parent, "Sell", { { "Eier", "Icon", "Eggs" }, { "Pets", "Pet", "Penguin" } }, 340, { LayoutOrder = 1 })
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
			local value = (if kind == "Egg" then Formulas.EggValue(entry.Item.Id) else Formulas.PetValue(entry.Item)) * multiplier
			local frame = card(cards, kind, if kind == "Pet" then Formulas.PetKey(entry.Item) else entry.Item.Id, if kind == "Pet" then Formulas.PetName(entry.Item) else info.Name, info.Rarity, index)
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
local BOSS_TAB = "Boss"
-- Boss-Pets: kein Ei, sondern der Kampf im See
local function bossIndex(parent: Instance, data: any)
	local info = Config.Boss
	local bonus = Formulas.Percent(1 + info.PetBonus)
	local box = Theme.Box(Theme.Red, { Name = "BossInfo", Size = UDim2.fromOffset(672, 104), LayoutOrder = 3, Parent = parent }, 20, 4)
	Theme.Dots(box, 14, Theme.White, 0.75)
	Theme.Text({ Text = `Nur im Kampf: 1 zu {info.PetOneIn} bei jedem Sieg`, Size = UDim2.new(1, -32, 0, 30), Position = UDim2.fromOffset(16, 10), TextXAlignment = LEFT, Outline = 3.5, ZIndex = 3, Parent = box })
	Theme.Text({ Text = `Spätestens nach {info.PetSure - data.BossWins} weiteren Siegen ist eins sicher`, Size = UDim2.new(1, -32, 0, 22), Position = UDim2.fromOffset(16, 44), TextXAlignment = LEFT, TextColor3 = Theme.Yellow, Outline = 2.5, ZIndex = 3, Parent = box })
	Theme.Text({ Text = `Jedes andere Boss-Pet im Gehege: +{bonus} % Geld für alle Pets`, Size = UDim2.new(1, -32, 0, 20), Position = UDim2.fromOffset(16, 71), TextXAlignment = LEFT, Outline = 2.5, ZIndex = 3, Parent = box })
	local cards = grid(parent, 4, 216, 192)
	for index, boss in info.List do
		local pet = Config.Pets[boss.Pet]
		local frame = card(cards, "Pet", boss.Pet, pet.Name, pet.Rarity, index, data.Index[boss.Pet] == nil)
		Theme.Text({ Text = `{Config.Rarities[pet.Rarity].Name} · {Format.Money(pet.Income)}/s`, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 123), Outline = 1.5, Parent = frame })
		Theme.Text({ Text = boss.Name, Size = UDim2.new(1, -10, 0, 19), Position = UDim2.fromOffset(5, 143), Outline = 1.5, Parent = frame })
		Theme.Text({ Text = `Gehege +{bonus} % Geld`, Size = UDim2.new(1, -10, 0, 19), Position = UDim2.fromOffset(5, 164), TextColor3 = Theme.Yellow, Outline = 1.5, Parent = frame })
	end
end

-- Pets aus einem Shop-Ei
local function shopIndex(parent: Instance, data: any, eggId: string)
	local egg = Config.Eggs[eggId]
	local box = Theme.Box(Theme.Purple, { Name = "ShopInfo", Size = UDim2.fromOffset(672, 84), LayoutOrder = 3, Parent = parent }, 20, 4)
	Theme.Dots(box, 14, Theme.White, 0.75)
	Theme.Text({ Text = `Nur aus dem {egg.Name} im Shop`, Size = UDim2.fromOffset(480, 30), Position = UDim2.fromOffset(16, 12), TextXAlignment = LEFT, Outline = 3.5, ZIndex = 3, Parent = box })
	Theme.Text({ Text = "Die Chancen gelten mit deinem Glück", Size = UDim2.fromOffset(480, 21), Position = UDim2.fromOffset(16, 47), TextXAlignment = LEFT, TextColor3 = Theme.Yellow, Outline = 2.5, ZIndex = 3, Parent = box })
	button(box, "Zum Shop", Theme.Green, UDim2.fromOffset(136, 50), UDim2.fromOffset(522, 16), function()
		tab.Shop = "Eier"
		openPanel("Shop")
	end)
	local cards = grid(parent, 4, 216, 192)
	for index, entry in Formulas.Chances(egg.Pets, Formulas.PetLuck(data.Rebirths, data.Passes)) do
		local pet = Config.Pets[entry.Id]
		local frame = card(cards, "Pet", entry.Id, pet.Name, pet.Rarity, index, data.Index[entry.Id] == nil)
		Theme.Text({ Text = `{Config.Rarities[pet.Rarity].Name} · {Format.Money(pet.Income)}/s`, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 123), Outline = 1.5, Parent = frame })
		Theme.Text({ Text = "Chance: " .. Format.Odds(entry.Chance), Size = UDim2.new(1, -10, 0, 20), Position = UDim2.fromOffset(5, 150), TextColor3 = Theme.Yellow, Outline = 1.5, Parent = frame })
	end
end

definitions.Index = {
	Title = "Index", Color = Theme.Blue, Keys = { "Index", "IndexRewards", "Rebirths", "Passes", "BossWins" },
	Render = function(parent)
		list(parent, 10)
		local data = State.Data
		local found, total = 0, 0
		for id in Config.Pets do
			total += 1
			found += if data.Index[id] then 1 else 0
		end
		pill(`{found} / {total}`)
		pill(`Glück x{Format.Short(Formulas.PetLuck(data.Rebirths, data.Passes))}`, 2)
		local selector = grid(parent, 2, 116, 36)
		for index, zone in Config.Zones do
			local item = Theme.Button({
				Text = zone.Name, Color = if tab.Index == zone.Name then Theme.Green else Theme.Navy, Radius = 18, LayoutOrder = index, Parent = selector,
				OnClick = function()
					tab.Index = zone.Name
					queueRender()
				end,
			})
			if Formulas.IndexReady(data, zone.Id) then -- hier gibt es etwas abzuholen
				Theme.Pill("!", Theme.Red, { Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, -17, 0, -8), ZIndex = 6, Parent = item })
			end
		end
		local special: any = nil
		for index, extra in { { BOSS_TAB, Theme.Red, bossIndex }, { Config.Extra.Pirate.Name, Theme.Purple, shopIndex, "PirateEgg" }, { Config.Extra.Lucky.Name, Theme.Purple, shopIndex, "LuckyEgg" } } :: { { any } } do
			Theme.Button({
				Text = extra[1], Color = if tab.Index == extra[1] then Theme.Green else extra[2], Radius = 18, LayoutOrder = #Config.Zones + index, Parent = selector,
				OnClick = function()
					tab.Index = extra[1]
					queueRender()
				end,
			})
			special = if tab.Index == extra[1] then extra else special
		end
		if special then
			special[3](parent, data, special[4])
			return
		end
		local zoneId = ""
		for _, zone in Config.Zones do
			if zone.Name == tab.Index then
				zoneId = zone.Id
			end
		end
		-- Chancen aus dem normalen und dem goldenen Ei der Zone, inklusive eigenem Glück
		local luck = Formulas.PetLuck(data.Rebirths, data.Passes)
		local odds: { [string]: { string } } = {}
		for index, eggId in { zoneId .. "Egg", zoneId .. "RareEgg" } do
			for _, entry in Formulas.Chances(Config.Eggs[eggId].Pets, luck) do
				odds[entry.Id] = odds[entry.Id] or { "–", "–" }
				odds[entry.Id][index] = Format.Odds(entry.Chance)
			end
		end
		-- Belohnungen dieser Welt
		local count = Formulas.IndexCount(data, zoneId)
		local boost = Formulas.IndexBoost(data)
		local function percent(kind: string): string
			return `+{Formulas.Percent(boost[kind])} %`
		end
		local rewards = Theme.Box(Theme.Yellow, { Name = "Rewards", Size = UDim2.fromOffset(672, 132), LayoutOrder = 3, Parent = parent }, 20, 4)
		Theme.Dots(rewards, 14, Theme.White, 0.65)
		Theme.Text({ Text = `{tab.Index}: {count} Pets entdeckt`, Size = UDim2.fromOffset(330, 28), Position = UDim2.fromOffset(16, 8), TextXAlignment = LEFT, Outline = 3.5, ZIndex = 3, Parent = rewards })
		Theme.Text({
			Text = `Dein Bonus: Geld {percent("Money")} · Kraft {percent("Strength")} · Glück {percent("Luck")}`, Size = UDim2.fromOffset(300, 20), Position = UDim2.fromOffset(356, 12),
			TextXAlignment = Enum.TextXAlignment.Right, Outline = 2.5, ZIndex = 3, Parent = rewards,
		})
		for index, step in Config.IndexRewards do
			local claimed = data.IndexRewards[Formulas.IndexKey(zoneId, step.Need)]
			local ready = count >= step.Need and not claimed
			local item = button(rewards, step.Text, if claimed then Theme.Teal elseif ready then Theme.Green else Theme.Gray, UDim2.fromOffset(153, 76), UDim2.fromOffset(14 + (index - 1) * 163.5, 44), function()
				if ready then
					local ok, text = Hud.Call("ClaimIndex", zoneId, step.Need)
					if ok then
						Sfx.Play("Reveal")
						Hud.Toast(`Für immer {text}!`, "Success")
					end
				end
			end)
			item.Name = "Step" .. step.Need
			local label = item:FindFirstChild("Label") :: TextLabel
			label.Size, label.Position = UDim2.new(1, -14, 0, 28), UDim2.fromOffset(7, 9)
			Theme.Text({ Text = if claimed then "Abgeholt" elseif ready then "Abholen!" else `{count} / {step.Need} Pets`, Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, 44), TextColor3 = if ready then Theme.Yellow else Theme.White, Outline = 2.5, ZIndex = 4, Parent = item })
		end
		local cards = grid(parent, 4, 216, 192)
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
	Title = "Rebirth", Color = Theme.Orange, Tilt = -1.6, Keys = { "Rebirths", "Strength" }, Fixed = true,
	Render = function(parent)
		local data, info = State.Data, Config.Game.Rebirth
		local required = Formulas.RebirthRequirement(data.Rebirths)
		pill(`Rebirth {data.Rebirths}`)
		-- links jetzt, rechts nach dem Rebirth
		for side = 0, 1 do
			local level = data.Rebirths + side
			local frame = Theme.Box(if side == 0 then Theme.Blue else Theme.Yellow, { Size = UDim2.fromOffset(310, 250), Position = UDim2.fromOffset(6 + side * 398, 6), Parent = parent }, 22, 4)
			Theme.Dots(frame, 18, Theme.White, 0.7)
			Theme.Title({ Text = if side == 0 then "Jetzt" else "Danach", Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 8), Parent = frame })
			Theme.Title({ Text = "x" .. Format.Short(1 + info.MoneyBonus * level), Size = UDim2.new(1, -20, 0, 88), Position = UDim2.fromOffset(10, 48), Outline = 7, Parent = frame })
			Thumb.New("Icon", "Money", { Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(74, 136), Parent = frame })
			Theme.Text({ Text = "Geld", Size = UDim2.fromOffset(100, 30), Position = UDim2.fromOffset(132, 147), TextXAlignment = LEFT, Outline = 3, Parent = frame })
			local bar = Theme.New("Frame", { Size = UDim2.new(1, -28, 0, 46), Position = UDim2.new(0, 14, 1, -58), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.55, Parent = frame }, { Theme.Corner(14) })
			Theme.Text({ Text = `Training x{Format.Short(1 + info.StrengthBonus * level)}  ·  Glück x{Format.Short(Formulas.PetLuck(level))}`, Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 12), Parent = bar })
		end
		Theme.Title({ Text = ">", Size = UDim2.fromOffset(76, 90), Position = UDim2.fromOffset(322, 84), Outline = 6, Parent = parent })
		local progress = math.clamp(data.Strength / required, 0, 1)
		Theme.Text({ Text = "Kosten", Size = UDim2.fromOffset(120, 24), Position = UDim2.fromOffset(60, 266), TextXAlignment = LEFT, Parent = parent })
		progressBar(parent, UDim2.fromOffset(654, 38), UDim2.fromOffset(58, 294), progress, `{Format.Short(data.Strength)} / {Format.Short(required)} Kraft`)
		Thumb.New("Icon", "Strength", { Size = UDim2.fromOffset(72, 72), Position = UDim2.fromOffset(0, 274), ZIndex = 4, Parent = parent })
		note(parent, 1, "Setzt Geld, Kraft und Angeln zurück. Pets, Eier, Gehege, Teich und Index bleiben!", 24).Position = UDim2.fromOffset(15, 342)
		button(parent, "Rebirth!", if progress >= 1 then Theme.Green else Theme.Gray, UDim2.fromOffset(300, 58), UDim2.new(0.5, -150, 0, 374), function()
			if Hud.Call("Rebirth") then
				Sfx.Play("Reveal")
				Hud.Toast("Rebirth geschafft! Du startest stärker neu.", "Success")
			end
		end)
	end,
}

----------------------------------------------------------------- Rewards & Daily

local RAINBOW = { Theme.Green, Theme.Cyan, Theme.Blue, Theme.Purple, Theme.Pink, Theme.Orange, Theme.Yellow }

-- Bunte Belohnungskarte: Titel, Bild vor Strahlen, Name
local function rewardCard(parent: Instance, index: number, title: string, reward: any, done: any, size: Vector2, position: UDim2): Frame
	local color = RAINBOW[index]
	if size.X > 300 then -- grosse Karte: Bild links, Text rechts
		local wide = Theme.Box(color, { Size = UDim2.fromOffset(size.X, size.Y), Position = position, Parent = parent }, 20, 4)
		Theme.Dots(wide, 16, Theme.White, 0.6)
		local left = Theme.Box(Theme.Dark(color):Lerp(color, 0.55), { Size = UDim2.fromOffset(160, size.Y - 28), Position = UDim2.fromOffset(14, 14), Parent = wide }, 16, 3)
		Theme.Rays(left, 152, UDim2.fromScale(0.5, 0.5), Theme.White, 0.8)
		rewardThumb(reward, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(188, 188), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 2, Parent = left })
		Theme.Title({ Text = title, Size = UDim2.fromOffset(150, 38), Position = UDim2.fromOffset(186, 18), Outline = 4, Parent = wide })
		Theme.Text({ Text = reward.Label, Size = UDim2.fromOffset(150, 56), Position = UDim2.fromOffset(186, 72), Outline = 3, Parent = wide })
		return wide
	end
	local frame = Theme.Box(color, { Size = UDim2.fromOffset(size.X, size.Y), Position = position, Parent = parent }, 20, 4)
	Theme.Dots(frame, 9, Theme.White, 0.68)
	Theme.Title({ Text = title, Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, 6), Outline = 3, Parent = frame })
	local height = size.Y - 118
	local box = Theme.Box(Theme.Dark(color):Lerp(color, 0.35), { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(math.min(size.X - 40, height * 1.5), height), Position = UDim2.new(0.5, 0, 0, 38), Parent = frame }, 14, 3)
	Theme.Rays(box, height - 6, UDim2.fromScale(0.5, 0.5), Theme.White, 0.82)
	local picture = { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(height * 1.15, height * 1.15), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 2, Parent = box }
	if done then
		Thumb.New("Icon", "Check", picture)
	else
		rewardThumb(reward, picture)
	end
	Theme.Text({ Text = reward.Label, Size = UDim2.new(1, -10, 0, 22), Position = UDim2.new(0, 5, 1, -76), ZIndex = 3, Parent = frame })
	return frame
end

definitions.Rewards = {
	Title = "Belohnung", Color = Theme.Teal, Tilt = -1.6, Keys = {}, Fixed = true,
	Render = function(parent)
		pill("Jeden Tag neu")
		for index, entry in Config.Rewards.Playtime do
			local claimed = State.Data.Playtime.Claimed[tostring(index)]
			local frame = rewardCard(parent, index, `{entry.Minutes} Minuten`, entry.Reward, claimed, Vector2.new(228, 208), UDim2.fromOffset(6 + (index - 1) % 3 * 240, 4 + (index - 1) // 3 * 220))
			local action = button(frame, "", Theme.Green, UDim2.new(1, -24, 0, 40), UDim2.new(0, 12, 1, -50), function()
				local ok, label = Hud.Call("ClaimPlaytime", index)
				if ok then
					Sfx.Play("Reveal")
					Hud.Toast(`Erhalten: {label}`, "Success")
					queueRender()
				end
			end)
			local function update()
				local left = entry.Minutes * 60 - State.Data.Playtime.Seconds
				local taken = State.Data.Playtime.Claimed[tostring(index)]
				Theme.SetText(action, if taken then "Abgeholt" elseif left > 0 then Format.Time(left) else "Abholen!")
				Theme.Paint(action, if taken or left > 0 then Theme.Gray else Theme.Green)
			end
			table.insert(live, update)
			update()
		end
	end,
}

definitions.Quests = {
	Title = "Aufgaben", Color = Theme.Orange, Keys = { "Quests" }, Fixed = true,
	Render = function(parent)
		local quests = State.Data.Quests
		if #quests.List == 0 then
			note(parent, 1, "Deine Aufgaben laden noch ...")
			return
		end
		local clock = Theme.Pill("", Theme.Purple, { Size = UDim2.fromOffset(220, 32), LayoutOrder = 1, Parent = header })
		local function update()
			local label = clock:FindFirstChildWhichIsA("TextLabel", true) :: TextLabel
			label.Text = "Neue in " .. Format.Time((Formulas.Day(os.time()) + 1) * 86400 - os.time())
		end
		table.insert(live, update)
		update()
		local function claim(which: any)
			local ok, label = Hud.Call("ClaimQuest", which)
			if ok then
				Sfx.Play("Reveal")
				Hud.Toast(`Erhalten: {label}`, "Success")
			end
		end
		-- Knopf rechts: abholen, abgeholt oder noch offen
		local function action(row: Instance, done: boolean, claimed: any, which: any)
			button(row, if claimed then "Abgeholt" elseif done then "Abholen!" else "Offen", if done and not claimed then Theme.Green else Theme.Gray, UDim2.fromOffset(136, 48), UDim2.new(1, -150, 0.5, -24), function()
				if done and not claimed then
					claim(which)
				end
			end)
		end
		local finished = 0
		for index, entry in quests.List do
			local quest = Config.Quests.ById[entry.Id]
			local done = entry.Have >= entry.Goal
			finished += if done then 1 else 0
			local row = Theme.Box(quest.Color, { Name = "Quest" .. index, Size = UDim2.fromOffset(708, 78), Position = UDim2.fromOffset(6, 2 + (index - 1) * 86), Parent = parent }, 18, 4)
			Theme.Dots(row, 12, Theme.White, 0.75)
			local box = Theme.Box(Theme.Dark(quest.Color):Lerp(quest.Color, 0.4), { Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(9, 8), Parent = row }, 14, 3)
			local picture = { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(74, 74), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 2, Parent = box }
			if entry.Claimed then
				Thumb.New("Icon", "Check", picture)
			else
				Thumb.New(quest.Thumb[1], quest.Thumb[2], picture)
			end
			Theme.Text({ Text = Formulas.QuestText(entry), Size = UDim2.fromOffset(330, 30), Position = UDim2.fromOffset(86, 8), TextXAlignment = LEFT, Outline = 3.5, ZIndex = 3, Parent = row })
			progressBar(row, UDim2.fromOffset(330, 24), UDim2.fromOffset(86, 44), entry.Have / entry.Goal, `{entry.Have} / {entry.Goal}{if entry.Id == "Distance" then " m" else ""}`)
			rewardThumb(quest.Reward, { Size = UDim2.fromOffset(50, 50), Position = UDim2.fromOffset(464, 0), ZIndex = 3, Parent = row })
			Theme.Text({ Text = Formulas.RewardText(quest.Reward, State.Data, State.Data.Passes), Size = UDim2.fromOffset(124, 22), Position = UDim2.fromOffset(427, 50), Outline = 3, ZIndex = 3, Parent = row })
			action(row, done, entry.Claimed, index)
		end
		local total = #quests.List
		local bonus = Theme.Box(Theme.Yellow, { Name = "Bonus", Size = UDim2.fromOffset(708, 84), Position = UDim2.fromOffset(6, 348), Parent = parent }, 18, 4)
		Theme.Dots(bonus, 14, Theme.White, 0.6)
		Theme.Rays(bonus, 80, UDim2.fromOffset(42, 42), Theme.White, 0.6)
		Thumb.New("Egg", quests.Egg, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(92, 92), Position = UDim2.fromOffset(42, 40), ZIndex = 3, Parent = bonus })
		Theme.Text({ Text = `Alle geschafft: {Config.Eggs[quests.Egg].Name}!`, Size = UDim2.fromOffset(440, 32), Position = UDim2.fromOffset(92, 8), TextXAlignment = LEFT, Outline = 4, ZIndex = 3, Parent = bonus })
		progressBar(bonus, UDim2.fromOffset(440, 26), UDim2.fromOffset(92, 46), finished / total, `{finished} / {total} Aufgaben`)
		action(bonus, finished == total, quests.Bonus, "Bonus")
	end,
}

local codeText = ""
local codeGift: any = nil -- zuletzt eingelöstes Geschenk

definitions.Codes = {
	Title = "Codes", Color = Theme.Green, Tilt = -1.6, Keys = {}, Fixed = true, Size = Vector2.new(600, 430),
	Render = function(parent)
		pill("Geschenke für dich")
		local field = Theme.Box(Theme.Navy, { Size = UDim2.fromOffset(344, 64), Position = UDim2.fromOffset(4, 4), Parent = parent }, 18, 4)
		local box: TextBox = Theme.New("TextBox", {
			Name = "Code", Text = codeText, PlaceholderText = "Code eingeben", ClearTextOnFocus = false, BackgroundTransparency = 1, TextColor3 = Theme.Yellow, PlaceholderColor3 = Theme.Gray,
			FontFace = require(ReplicatedStorage.Shared.TextFont), TextSize = 30, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3,
			Size = UDim2.new(1, -28, 1, 0), Position = UDim2.fromOffset(14, 0), Parent = field,
		})
		box:GetPropertyChangedSignal("Text"):Connect(function()
			codeText = box.Text
		end)
		local waiting = false
		local function submit()
			codeText = box.Text
			if waiting or codeText:gsub("%s", "") == "" then
				return
			end
			waiting = true
			local ok, gift = Hud.Call("RedeemCode", codeText)
			waiting = false
			if ok then
				codeText, codeGift = "", gift
				Sfx.Play("Reveal")
				if current == "Codes" then
					queueRender()
				else
					Hud.Toast(`Erhalten: {(gift :: any).Label}`, "Success")
				end
			end
		end
		button(parent, "Einlösen", Theme.Orange, UDim2.fromOffset(176, 64), UDim2.fromOffset(360, 4), submit)
		box.FocusLost:Connect(function(enter)
			if enter then
				submit()
			end
		end)
		local card = Theme.Box(if codeGift then Theme.Yellow else Theme.Teal, { Name = "Gift", Size = UDim2.fromOffset(532, 218), Position = UDim2.fromOffset(4, 84), Parent = parent }, 22, 4)
		Theme.Dots(card, 18, Theme.White, 0.65)
		Theme.Rays(card, 206, UDim2.fromOffset(116, 109), Theme.White, 0.7)
		local picture = { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(212, 212), Position = UDim2.fromOffset(116, 105), ZIndex = 2, Parent = card }
		if codeGift and codeGift.Id then
			Thumb.New(codeGift.Kind, codeGift.Id, picture)
		else
			Thumb.New("Icon", if codeGift then codeGift.Kind else "Ticket", picture)
		end
		Theme.Title({ Text = if codeGift then "Erhalten!" else "Hast du einen Code?", Size = UDim2.fromOffset(276, 46), Position = UDim2.fromOffset(236, 46), Outline = 4, Parent = card })
		Theme.Text({
			Text = if codeGift then codeGift.Label else "Gib ihn oben ein und hol dir dein Geschenk! Jeder Code geht einmal.", TextWrapped = codeGift == nil,
			Size = UDim2.fromOffset(276, 72), Position = UDim2.fromOffset(236, 104), Outline = 3, Parent = card,
		})
	end,
}

definitions.Daily = {
	Title = "Tägliche Belohnung", Color = Theme.Purple, Tilt = -1.6, Keys = { "Daily" }, Fixed = true,
	Render = function(parent)
		local daily = State.Data.Daily
		local today = Formulas.Day(os.time())
		local available = daily.Day < today
		-- Serie reisst, wenn ein Tag ausgelassen wurde
		local streak = if daily.Day >= today - 1 then daily.Streak else 0
		local rewards = Config.Rewards.Daily
		local nextIndex = streak % #rewards + 1
		pill(`Serie: {streak} {if streak == 1 then "Tag" else "Tage"}`)
		for index, reward in rewards do
			local done = if available then index < nextIndex else streak > 0 and index <= (streak - 1) % #rewards + 1
			local isNext = available and index == nextIndex
			local size = Vector2.new(if index == 7 then 350 else 169, 208)
			local frame = rewardCard(parent, index, `Tag {index}`, reward, done, size, UDim2.fromOffset(5 + (index - 1) % 4 * 181, 4 + (index - 1) // 4 * 220))
			button(frame, if done then "Abgeholt" elseif isNext then "Abholen!" else "Gesperrt", if isNext then Theme.Green else Theme.Gray, if index == 7 then UDim2.fromOffset(150, 46) else UDim2.new(1, -24, 0, 40), if index == 7 then UDim2.fromOffset(186, 146) else UDim2.new(0, 12, 1, -50), function()
				if not isNext then
					return
				end
				local ok, label = Hud.Call("ClaimDaily")
				if ok then
					Sfx.Play("Reveal")
					Hud.Toast(`Erhalten: {label}`, "Success")
				end
			end)
		end
	end,
}

----------------------------------------------------------------- Eiermarkt und Tauschen

tab.Market = "Händler"
definitions.Market = {
	Title = "Eiermarkt", Color = Theme.Pink, Keys = { "Eggs", "Market", "MarketShop", "Passes", "PenLevel" },
	Render = function(parent)
		list(parent, 10)
		capsule(parent, "Market", { { "Händler", "Egg", "MeadowEgg" }, { "Spieler", "Icon", "Market" }, { "Anbieten", "Icon", "Money" } }, 560, { LayoutOrder = 1 })
		MarketPanel.Render(parent, tab.Market, {
			Grid = grid, Card = card, Note = note, PriceButton = priceButton, SortedEggs = sortedEggs, Refresh = queueRender,
			Top = function() -- neu zeichnen und nach oben springen
				scroll = nil
				queueRender()
			end,
			Live = function(update: () -> ())
				table.insert(live, update)
			end,
		})
	end,
}

definitions.Friends = {
	Title = "Freunde", Color = Theme.Teal, Keys = { "Passes" }, Fixed = true, Size = Vector2.new(640, 470),
	Render = function(parent)
		local info = Config.Friends
		local state = State.Data.Passes.Friends or { List = {} }
		pill(`{#state.List} auf diesem Server`)
		for index, entry in { { "Geld", "Money", Theme.Green }, { "Glück", "Luck", Theme.Purple } } :: { { any } } do
			local box = Theme.Box(entry[3], { Name = entry[2], Size = UDim2.fromOffset(280, 96), Position = UDim2.fromOffset(4 + (index - 1) * 292, 4), Parent = parent }, 20, 4)
			Theme.Dots(box, 8, Theme.White, 0.7)
			Theme.Text({ Text = `+{Formulas.Percent(state[entry[2]] or 1)} % {entry[1]}`, Size = UDim2.new(1, -24, 0, 42), Position = UDim2.fromOffset(12, 12), Outline = 4, ZIndex = 3, Parent = box })
			Theme.Text({ Text = `+{Formulas.Percent(1 + info.Bonus[entry[2]])} % je Freund`, Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 60), Outline = 2.5, ZIndex = 3, Parent = box })
		end
		-- ein Platz je Freund, freie Plätze laden ein
		for index = 1, info.Max do
			local friend = state.List[index]
			local slot = Theme.Box(if friend then Theme.Yellow else Theme.Navy, { Name = "Slot" .. index, Size = UDim2.fromOffset(106, 136), Position = UDim2.fromOffset(4 + (index - 1) * 116.5, 118), Parent = parent }, 20, 4)
			if friend then
				Theme.New("ImageLabel", {
					Image = `rbxthumb://type=AvatarHeadShot&id={friend.Id}&w=100&h=100`, Size = UDim2.fromOffset(82, 82), Position = UDim2.fromOffset(12, 12), BackgroundColor3 = Theme.Navy, ZIndex = 3, Parent = slot,
				}, { Theme.Corner(16), Theme.Stroke(3) })
			else
				Theme.Text({ Text = "?", Size = UDim2.fromOffset(82, 74), Position = UDim2.fromOffset(12, 16), TextTransparency = 0.5, Outline = false, ZIndex = 3, Parent = slot })
			end
			Theme.Text({ Text = if friend then friend.Name else "frei", Size = UDim2.new(1, -12, 0, 22), Position = UDim2.new(0, 6, 1, -34), Outline = 2.5, ZIndex = 3, Parent = slot })
		end
		button(parent, "Freunde einladen", Theme.Orange, UDim2.fromOffset(572, 68), UDim2.fromOffset(4, 270), function()
			local player = Players.LocalPlayer
			local ok, allowed = pcall(function()
				return SocialService:CanSendGameInviteAsync(player)
			end)
			if ok and allowed then
				ok = pcall(function()
					SocialService:PromptGameInvite(player)
				end)
			end
			if not ok or not allowed then
				Hud.Toast("Einladen geht hier gerade nicht", "Error")
			end
		end)
	end,
}

definitions.Trade = {
	Title = "Tauschen", Color = Theme.Blue, Keys = { "Pets", "Eggs" }, Fixed = true, Leave = TradePanel.Leave,
	Render = function(parent)
		TradePanel.Render(parent, {
			Scroller = scroller, Pill = pill, Refresh = queueRender,
			Live = function(update: () -> ())
				table.insert(live, update)
			end,
		})
	end,
}

----------------------------------------------------------------- Admin

tab.Admin = "Spieler"
definitions.Admin = {
	Title = "Admin", Color = Theme.Red, Keys = { "Passes" }, Fixed = true, Size = Vector2.new(1000, 580),
	Render = function(parent)
		if not State.Data.Passes.Admin then
			return -- der Server lehnt Fremde ohnehin ab
		end
		pill("Taste " .. Config.Admin.Key.Name)
		AdminPanel.Render(parent, tab.Admin, {
			Scroller = scroller,
			Refresh = queueRender,
			Close = closePanel,
			Open = function(page: string)
				tab.Admin = page
				scroll = nil
				queueRender()
			end,
			Live = function(update: () -> ())
				table.insert(live, update)
			end,
		})
	end,
}

----------------------------------------------------------------- Fenster

-- Zeichnet das Fenster neu, falls es gerade offen ist
function Panels.Refresh(name: string)
	if current == name then
		queueRender()
	end
end

function Panels.Show(name: string)
	if current ~= name then
		openPanel(name)
	end
end

function Panels.IsOpen(): boolean
	return current ~= nil
end

function Panels.Close()
	if current then
		local leave = definitions[current].Leave
		current = nil
		if leave then
			leave()
		end
		-- fällt nach unten aus dem Bild
		local old = window
		Theme.Tween(old, 0.22, { Position = UDim2.fromScale(0.5, 1.9), Rotation = 7 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.24, function()
			old:Destroy()
		end)
		dim.Visible = false
		blur.Enabled = false
		Hud.Cover(false)
	end
end

closePanel = Panels.Close

local function closeButton(position: UDim2)
	Theme.Button({ Text = "X", Color = Theme.Red, Radius = 16, Size = UDim2.fromOffset(58, 58), Position = position, TextInset = 0.16, Rotation = 4, ZIndex = 8, OnClick = Panels.Close, Parent = window })
end

-- Shop: kein Rahmen, nur Titel und Geld über den Angeboten
local function buildShop()
	closeButton(UDim2.fromOffset(940, 0))
	stage = Theme.New("Frame", { Size = UDim2.fromOffset(1000, 562), BackgroundTransparency = 1, Parent = window })
end

-- Alle anderen Fenster: leuchtender Rahmen, dunkle Innenfläche
local function buildWindow(info: PanelInfo)
	local frame = Theme.Box(info.Color, { Size = UDim2.fromScale(1, 1), Parent = window }, 28, 5)
	Theme.New("Frame", { Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10), BackgroundTransparency = 1, Parent = frame }, { Theme.Corner(24), Theme.Stroke(2.5, info.Color:Lerp(Theme.White, 0.4)) })
	local top = Theme.New("Frame", { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 66), BackgroundTransparency = 1, Parent = frame })
	Theme.Polka(top, (if info.Size then info.Size.X else 780) - 24)
	local inner = Theme.Box(Theme.Dark(info.Color), { Position = UDim2.fromOffset(16, 78), Size = UDim2.new(1, -32, 1, -94), Parent = frame }, 20, 4)
	Theme.Dots(inner, 34, info.Color, 0.6)
	local width = math.min(330, utf8.len(info.Title) :: number * 25)
	Theme.Title({ Text = info.Title, Size = UDim2.fromOffset(width, 52), Position = UDim2.fromOffset(28, 14), TextXAlignment = LEFT, Outline = 5, OutlineColor = Theme.Dark(info.Color):Lerp(Theme.Ink, 0.35), ZIndex = 4, Parent = window })
	header = Theme.New("Frame", { Position = UDim2.fromOffset(width + 48, 26), Size = UDim2.new(1, -width - 130, 0, 32), BackgroundTransparency = 1, ZIndex = 4, Parent = window }, {
		Theme.New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	closeButton(UDim2.new(1, -64, 0, -4))
	stage = Theme.New("Frame", { Position = UDim2.fromOffset(30, 92), Size = UDim2.new(1, -60, 1, -122), BackgroundTransparency = 1, ZIndex = 3, Parent = window })
end

-- Karten ploppen beim Öffnen nacheinander auf
local function popIn(parent: Instance, order: number): number
	for _, child in parent:GetChildren() do
		if order > 24 then
			break
		elseif child:IsA("ScrollingFrame") or child:FindFirstChildOfClass("UIGridLayout") then
			order = popIn(child, order)
		elseif child:IsA("Frame") or child:IsA("TextButton") then
			Theme.Center(child)
			local scale: UIScale = child:FindFirstChildOfClass("UIScale") or Theme.New("UIScale", { Parent = child })
			scale.Scale = 0.2
			TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.12 + order * 0.03), { Scale = 1 }):Play()
			order += 1
		end
	end
	return order
end

-- item: gleich markierte Angel, wenn man an ihrem Podest steht
function Panels.Open(name: string, item: string?)
	local info = definitions[name]
	if not info then
		return
	end
	if current == name then
		Panels.Close()
		return
	end
	if item then
		rodAtStand = item
	end
	local leave = if current then definitions[current].Leave else nil
	if leave then
		leave()
	end
	codeGift = nil
	current = name
	header, wallet, scroll = nil, nil, nil
	window:Destroy()
	window = Theme.New("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 1.5), Rotation = 7,
		Size = if info.Size then UDim2.fromOffset(info.Size.X, info.Size.Y) elseif info.Wide then UDim2.fromOffset(1000, 562) else UDim2.fromOffset(780, 560), BackgroundTransparency = 1, Active = true, Parent = holder,
	})
	if info.Wide then
		buildShop()
	else
		buildWindow(info)
	end
	dim.Visible = true
	Hud.Cover(true)
	render()
	blur.Enabled = true
	Theme.Tween(window, 0.42, { Position = UDim2.fromScale(0.5, 0.5), Rotation = info.Tilt or 0 }, Enum.EasingStyle.Back)
	popIn(stage, 0)
end

openPanel = Panels.Open

function Panels.Start()
	gui = Theme.New("ScreenGui", {
		Name = "Panels", ResetOnSpawn = false, DisplayOrder = 5, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	-- dunkelt die Welt ab, solange ein Fenster offen ist
	dim = Theme.New("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(20, 40, 84), BackgroundTransparency = 0.3, Active = true, Visible = false, Parent = gui })
	blur = Theme.New("BlurEffect", { Name = "MenuBlur", Size = 16, Enabled = false, Parent = Workspace.CurrentCamera })
	holder = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1000, 560), BackgroundTransparency = 1, Parent = gui,
	})
	Theme.AutoScale(holder)
	window = Theme.New("Frame", { Name = "Window", Visible = false, Parent = holder })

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
			if wallet then
				wallet.Text = Format.Money(State.Data.Money)
			end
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
