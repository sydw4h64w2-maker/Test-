--!strict
-- Alle Fenster: Shop, Verkauf, Eier, Pets, Training, Gehege, Index, Rebirth, Rewards, Daily, Store.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Hud = require(script.Parent.Hud)
local Hotbar = require(script.Parent.Parent.Hotbar)
local Sfx = require(script.Parent.Parent.Sfx)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)
local Thumb = require(script.Parent.Thumb)

-- Wide: grosser Shop ohne Rahmen mit eigener Kopfleiste. Fixed: Render teilt die Fläche selbst auf, sonst wird gescrollt.
-- Tilt: leicht schräges Fenster (nur ohne Liste, gedrehte Listen schneiden in Roblox nichts ab)
type PanelInfo = { Title: string, Color: Color3, Keys: { string }, Render: (any) -> (), Wide: boolean?, Fixed: boolean?, Size: Vector2?, Tilt: number? }

local Panels = {}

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

local function tabs(parent: Instance, panel: string, order: number, names: { string })
	local row = Theme.New("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent }, {
		Theme.New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for index, name in names do
		Theme.Button({
			Text = name, Color = if tab[panel] == name then Theme.Green else Theme.Gray, Radius = 20, Size = UDim2.fromOffset(170, 40), LayoutOrder = index, Parent = row,
			OnClick = function()
				tab[panel] = name
				if scroll then
					scroll.CanvasPosition = Vector2.zero
				end
				queueRender()
			end,
		})
	end
end

local function row(parent: Instance, order: number, height: number, color: Color3): Frame
	return Theme.Box(color, { Size = UDim2.new(1, -16, 0, height), LayoutOrder = order, Parent = parent }, 18, 3)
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

----------------------------------------------------------------- Shop

-- Kaufknopf fürs Training. onUpdate bekommt Anzahl und Gewinn, sobald sich etwas ändert
local function trainButton(parent: Instance, amount: number, size: UDim2, position: UDim2, onUpdate: (number, number) -> ())
	local limit = if amount == math.huge then Config.Game.Training.MaxPerRequest else amount
	local action = button(parent, "", Theme.Green, size, position, function()
		buy("Train", limit)
	end)
	local function update()
		local data = State.Data
		local multiplier = Formulas.StrengthMultiplier(data, data.Passes)
		local done, cost, gain = Formulas.TrainBatch(data.TrainLevel, data.Money, limit, multiplier)
		local affordable = done > 0
		if not affordable then
			-- Preis der kompletten Stufe zeigen, auch wenn das Geld nicht reicht
			done, cost, gain = Formulas.TrainBatch(data.TrainLevel, math.huge, if amount == math.huge then 1 else amount, multiplier)
		end
		onUpdate(done, gain)
		Theme.SetText(action, Format.Money(cost))
		Theme.Paint(action, if affordable then Theme.Green else Theme.Gray)
	end
	table.insert(live, update)
	update()
end

-- Knopf einer Angel: ausgerüstet, ausrüsten, gesperrt oder kaufen
local function rodButton(parent: Instance, index: number, size: UDim2, position: UDim2)
	local data, rod = State.Data, Config.Rods[index]
	if data.EquippedRod == rod.Id then
		button(parent, "Ausgerüstet", Theme.Gray, size, position, function() end)
	elseif data.Rods[rod.Id] then
		button(parent, "Ausrüsten", Theme.Blue, size, position, function()
			Hud.Call("EquipRod", rod.Id)
		end)
	elseif index > 1 and not data.Rods[Config.Rods[index - 1].Id] then
		button(parent, "ab " .. Format.Money(rod.Price), Theme.Gray, size, position, function()
			Hud.Toast("Kaufe zuerst: " .. Config.Rods[index - 1].Name, "Error")
		end)
	else
		priceButton(parent, Format.Money(rod.Price), rod.Price, size, position, function()
			buy("BuyRod", rod.Id)
		end)
	end
end

local function robuxButton(parent: Instance, info: any, isPass: boolean, size: UDim2, position: UDim2)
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

local LEFT = Enum.TextXAlignment.Left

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
local function renderLimited(parent: Instance, y: number)
	local limited = Config.Store.Shop.Limited
	local brown = Color3.fromRGB(112, 58, 20)
	local card = banner(parent, UDim2.fromOffset(1000, 256), UDim2.fromOffset(0, y), { Color3.fromRGB(255, 232, 60), Color3.fromRGB(255, 216, 34), Color3.fromRGB(255, 186, 28), Color3.fromRGB(255, 112, 20) })
	Theme.Dots(card, 44, Theme.White, 0.45)
	local showcase = Theme.Box(brown, { Size = UDim2.fromOffset(218, 234), Position = UDim2.fromOffset(11, 11), Parent = card }, 16, 3)
	Theme.Rays(showcase, 206, UDim2.fromOffset(109, 100), Theme.Yellow, 0.84)
	Thumb.New(limited.Kind, limited.Id, { Size = UDim2.fromOffset(214, 214), Position = UDim2.fromOffset(2, -8), ZIndex = 2, Parent = showcase })
	Theme.Pill(limited.Timer, brown, { Size = UDim2.fromOffset(184, 32), Position = UDim2.fromOffset(17, 192), ZIndex = 3, Parent = showcase })
	ribbon(card, "LIMITIERT!", Theme.Pink, UDim2.fromOffset(2, 8), 116)

	local width = math.min(260, utf8.len(limited.Name) :: number * 25)
	Theme.Title({ Text = limited.Name, Size = UDim2.fromOffset(width, 54), Position = UDim2.fromOffset(246, 8), TextXAlignment = LEFT, Outline = 5, Parent = card })
	local pillX = 246 + width + 12
	local exclusive = Theme.Box(Theme.Purple, { Size = UDim2.fromOffset(138, 38), Position = UDim2.fromOffset(pillX, 18), Parent = card }, 12, 3)
	Theme.Text({ Text = "EXKLUSIV", Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 8), Parent = exclusive })
	Theme.Text({ Text = limited.Text, Size = UDim2.fromOffset(470, 22), Position = UDim2.fromOffset(248, 66), TextXAlignment = LEFT, Parent = card })
	-- die Pets werden von links nach rechts grösser und seltener
	local x = 238
	for index, pet in limited.Pets do
		local size = 72 + index * 12
		local known = not pet.Hidden
		Theme.New("Frame", { Size = UDim2.fromOffset(size * 0.7, 12), Position = UDim2.fromOffset(x + size * 0.15, 198), BackgroundColor3 = brown, BackgroundTransparency = 0.7, Parent = card }, { Theme.Corner(6) })
		Thumb.New("Pet", pet.Id, { Size = UDim2.fromOffset(size + 6, size + 6), Position = UDim2.fromOffset(x - 3, 206 - size), ZIndex = 2, Parent = card }, not known)
		Theme.Text({ Text = if known then Config.Pets[pet.Id].Name else "???", Size = UDim2.fromOffset(size, 18), Position = UDim2.fromOffset(x, 210), Outline = 2, ZIndex = 3, Parent = card })
		Theme.Text({ Text = Config.Rarities[pet.Rarity].Name, TextColor3 = Config.Rarities[pet.Rarity].Color:Lerp(Theme.White, 0.25), Size = UDim2.fromOffset(size, 17), Position = UDim2.fromOffset(x, 229), Outline = 2, ZIndex = 3, Parent = card })
		x += size - 9
	end

	local have = Theme.Box(brown, { Size = UDim2.fromOffset(236, 52), Position = UDim2.fromOffset(752, 11), Parent = card }, 14, 3)
	Theme.Text({ Text = "Du hast 0", Size = UDim2.fromOffset(112, 24), Position = UDim2.fromOffset(14, 14), TextXAlignment = LEFT, Parent = have })
	button(have, "Öffnen", Theme.Cyan, UDim2.fromOffset(94, 38), UDim2.fromOffset(134, 7), function()
		Hud.Toast("Dieses Ei gibt es bald!", "Info")
	end)
	for index, offer in limited.Offers do
		local line = Theme.New("Frame", { Size = UDim2.fromOffset(236, 53), Position = UDim2.fromOffset(752, 11 + index * 60), BackgroundColor3 = Theme.White, Parent = card }, { Theme.Corner(14), Theme.Stroke(3) })
		Theme.Text({ Text = offer.Name, Size = UDim2.fromOffset(104, 25), Position = UDim2.fromOffset(14, 14), TextXAlignment = LEFT, TextColor3 = Theme.Ink, Outline = false, Parent = line })
		robuxButton(line, offer, false, UDim2.fromOffset(104, 40), UDim2.fromOffset(124, 6))
		if index == #limited.Offers then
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
	Title = "Shop", Color = Theme.Teal, Keys = { "Passes" }, Wide = true, Fixed = true,
	Render = function(parent)
		local store = Config.Store
		-- Kopfleiste: Titel, Reiter, Geld
		Theme.Title({ Text = "Shop", Size = UDim2.fromOffset(140, 54), Position = UDim2.fromOffset(2, 0), TextXAlignment = LEFT, Outline = 5, Parent = parent })
		local bar = Theme.Box(Theme.Deep, { Size = UDim2.fromOffset(560, 56), Position = UDim2.fromOffset(158, 1), Parent = parent }, 28, 4)
		for index, entry in { { "Deals", "Store" }, { "Eier", "Eggs" }, { "Pässe", "Star" }, { "Geld", "Money" } } do
			local active = entry[1] == tab.Shop
			local item = Theme.Button({
				Text = entry[1], Color = if active then Theme.Green else Theme.Deep, Radius = 23, Size = UDim2.fromOffset(134, 46), Position = UDim2.fromOffset(5 + (index - 1) * 139, 5), ZIndex = 2, Parent = bar,
				OnClick = function()
					shopTab(entry[1])
				end,
			})
			if not active then
				item.BackgroundTransparency = 1;
				(item:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled = false
				for _, name in { "Gloss", "Rim" } do
					(item:FindFirstChild(name) :: Frame):Destroy()
				end
			end
			local label = item:FindFirstChild("Label") :: TextLabel
			label.Size, label.Position, label.TextXAlignment = UDim2.fromOffset(76, 25), UDim2.fromOffset(50, 10), LEFT
			Thumb.New("Icon", entry[2], { Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(4, 0), ZIndex = 3, Parent = item })
		end
		local purse = Theme.Box(Theme.Deep, { Size = UDim2.fromOffset(196, 56), Position = UDim2.fromOffset(732, 1), Parent = parent }, 28, 4)
		Thumb.New("Icon", "Money", { Size = UDim2.fromOffset(60, 60), Position = UDim2.fromOffset(2, -3), ZIndex = 2, Parent = purse })
		wallet = Theme.Text({ Text = Format.Money(State.Data.Money), Size = UDim2.fromOffset(82, 27), Position = UDim2.fromOffset(62, 14), TextXAlignment = LEFT, ZIndex = 2, Parent = purse })
		Theme.Button({ Text = "+", Color = Theme.Green, Radius = 21, TextInset = 0, Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(148, 7), ZIndex = 2, Parent = purse, OnClick = function()
			shopTab("Geld")
		end })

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
			renderLimited(parent, 302)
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
			renderLimited(parent, 76)
			items = store.Shop.Eggs
		elseif tab.Shop == "Pässe" then
			local rod = store.ShopRod
			items = { { Key = rod.Key, Id = rod.Id, Name = rod.Name, Text = rod.Text, Kind = if rod.Rod == "" then "Icon" else "Rod", Picture = if rod.Rod == "" then "Mystery" else rod.Rod }, store.Passes[1], store.Passes[2] }
			isPass, colors = true, { Theme.Purple, Theme.Mint, Theme.Orange, Theme.Cyan, Theme.Pink, Theme.Yellow }
		else
			items, colors = store.Products, { Theme.Yellow, Theme.Cyan, Theme.Mint, Theme.Pink, Theme.Orange, Theme.Purple }
		end
		for index = 1, if tab.Shop == "Eier" then 3 else 6 do
			offerCard(parent, index, if tab.Shop == "Eier" then 350 else 76, items[index], isPass, colors[index])
		end
	end,
}

----------------------------------------------------------------- Training

definitions.Training = {
	Title = "Training", Color = Theme.Orange, Keys = { "TrainLevel", "Strength", "EquippedRod", "Rebirths", "Passes" },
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
			local line = row(parent, index + 1, 76, ({ Theme.Blue, Theme.Purple, Theme.Pink })[index])
			Theme.Dots(line, 16, Theme.White, 0.75)
			local title = Theme.Text({ Size = UDim2.new(1, -260, 0, 40), Position = UDim2.fromOffset(24, 18), TextXAlignment = Enum.TextXAlignment.Left, Outline = 3.5, Parent = line })
			trainButton(line, amount, UDim2.fromOffset(200, 54), UDim2.new(1, -216, 0, 11), function(done, gain)
				title.Text = `{if amount == math.huge then "Max" else "Training"} x{done}   +{Format.Short(gain)} Kraft`
			end)
		end
	end,
}

----------------------------------------------------------------- Gehege

definitions.Gehege = {
	Title = "Mein Gehege", Color = Theme.Mint, Keys = { "PenLevel", "Pets", "Rebirths", "Passes" },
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
			local frame = row(parent, index + 1, 48, ({ Theme.Blue, Theme.Purple, Theme.Orange, Theme.Yellow })[index])
			Theme.Text({ Text = line[1], Size = UDim2.new(0.5, -20, 0, 28), Position = UDim2.fromOffset(16, 10), TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
			Theme.Text({ Text = if line[3] then `{line[2]}  ➜  {line[3]}` else line[2], Size = UDim2.new(0.5, -20, 0, 28), Position = UDim2.new(0.5, 4, 0, 10), TextXAlignment = Enum.TextXAlignment.Right, Outline = 3, Parent = frame })
		end
		-- Bild der nächsten Stufe, auf der letzten das eigene Gehege
		local shown = math.min(data.PenLevel + 1, #Config.Pen)
		local preview = row(parent, 8, 210, Theme.Cyan)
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

local picked: { [string]: string } = {} -- markierter Gegenstand je Fenster

-- Rucksack: Fächer links, markierter Gegenstand gross rechts, Knöpfe darunter
local function inventory(parent: Frame, kind: string, items: { any }, actions: { { any } }, emptyText: string, detail: (Frame, any) -> ())
	for index, action in actions do
		local width = 720 / #actions
		button(parent, action[1], action[2], UDim2.fromOffset(width - 12, 54), UDim2.new(0, 6 + (index - 1) * width, 1, -58), action[3])
	end
	local cells = grid(scroller(parent, UDim2.new(0, 470, 1, -70), UDim2.new()), 1, 78, 78)
	local side = Theme.Box(Color3.fromRGB(92, 74, 168), { Size = UDim2.new(0, 242, 1, -72), Position = UDim2.fromOffset(478, 2), Parent = parent }, 20, 3)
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
		local box = Theme.Button({ Color = rarityColor(info.Rarity), Radius = 16, LayoutOrder = index, Parent = cells, OnClick = function()
			show(entry)
		end })
		strokes[entry.Uid] = box:FindFirstChildOfClass("UIStroke") :: UIStroke
		Thumb.New(kind, entry.Item.Id, { Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 2), ZIndex = 2, Parent = box })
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
local function portrait(parent: Frame, kind: string, id: string, info: any, height: number)
	local color = rarityColor(info.Rarity)
	local box = Theme.Box(Theme.Dark(color), { Size = UDim2.new(1, -28, 0, height), Position = UDim2.fromOffset(14, 14), Parent = parent }, 16, 3)
	Theme.Rays(box, height - 8, UDim2.fromScale(0.5, 0.5), color, 0.75)
	Thumb.New(kind, id, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(height, height), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2, Parent = box })
	Theme.Text({ Text = info.Name, Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, height + 20), Outline = 3.5, Parent = parent })
	Theme.Pill(Config.Rarities[info.Rarity].Name, color, { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(130, 26), Position = UDim2.new(0.5, 0, 0, height + 54), Parent = parent })
end

definitions.Eier = {
	Title = "Eier", Color = Theme.Pink, Keys = { "Eggs", "PenLevel" }, Fixed = true,
	Render = function(parent)
		local data = State.Data
		local eggs = sortedEggs()
		pill(`{#eggs} Eier`)
		pill(`Nester {count(data.Eggs, "Nest")}/{Config.Pen[data.PenLevel].Nests}`, 2)
		inventory(parent, "Egg", eggs, {
			{ "Zum Gehege", Theme.Green, function()
				closePanel()
				Hud.Call("Teleport", "Base")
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
			local chances = table.clone(Formulas.Chances(egg.Pets, Formulas.PetLuck(data.Rebirths)))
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
					Hotbar.Select("Egg", entry.Item.Id)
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
			{ "Gehege ausbauen", Theme.Cyan, function()
				openPanel("Gehege")
			end },
			{ "Verkaufen", Theme.Red, function()
				tab.Sell = "Pets"
				openPanel("Sell")
			end },
		}, "Noch keine Pets. Lege ein Ei ins Nest und lass es schlüpfen!", function(side, entry)
			local pet = Config.Pets[entry.Item.Id]
			portrait(side, "Pet", entry.Item.Id, pet, 150)
			local line = Theme.New("Frame", { Size = UDim2.new(1, -28, 0, 44), Position = UDim2.fromOffset(14, 246), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.45, Parent = side }, { Theme.Corner(12) })
			Thumb.New("Icon", "Money", { Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(6, -2), Parent = line })
			Theme.Text({ Text = Format.Money(pet.Income) .. "/s", Size = UDim2.new(1, -66, 0, 26), Position = UDim2.fromOffset(56, 9), TextColor3 = Theme.Money, TextXAlignment = LEFT, Parent = line })
			local placed = entry.Item.Slot ~= nil
			button(side, if placed then "Einpacken" else "Auswählen", if placed then Theme.Orange else Theme.Green, UDim2.new(1, -28, 0, 50), UDim2.new(0, 14, 1, -62), function()
				if placed then
					Hud.Call("StorePet", entry.Uid)
				else
					closePanel()
					Hotbar.Select("Pet", entry.Item.Id)
				end
			end)
		end)
	end,
}

----------------------------------------------------------------- Angelstand

definitions.Angeln = {
	Title = "Angelstand", Color = Theme.Cyan, Keys = { "Rods", "EquippedRod" }, Fixed = true, Size = Vector2.new(1000, 560),
	Render = function(parent)
		local data = State.Data
		local WIDTH, GAP = 284, 14
		local reopened = scroll ~= nil
		local cards = Theme.New("ScrollingFrame", {
			Size = UDim2.new(1, 0, 0, 386), BackgroundTransparency = 1, CanvasSize = UDim2.fromOffset(#Config.Rods * (WIDTH + GAP) + 4, 0),
			ScrollBarThickness = 10, ScrollBarImageColor3 = Theme.Yellow, ScrollingDirection = Enum.ScrollingDirection.X, Parent = parent,
		})
		local owned, target = 0, #Config.Rods
		for index, rod in Config.Rods do
			local has = data.Rods[rod.Id] ~= nil
			if has then
				owned += 1
			else
				target = math.min(target, index)
			end
			local color = rarityColor(rod.Rarity)
			local frame = Theme.Box(color, { Name = rod.Id, Size = UDim2.fromOffset(WIDTH, 360), Position = UDim2.fromOffset(6 + (index - 1) * (WIDTH + GAP), 8), Parent = cards }, 24, 4)
			Theme.Dots(frame, 18, Theme.White, 0.6)
			local box = Theme.Box(Theme.Dark(color), { Size = UDim2.new(1, -28, 0, 206), Position = UDim2.fromOffset(14, 14), Parent = frame }, 18, 3)
			Theme.Rays(box, 196, UDim2.fromScale(0.5, 0.5), color, 0.7)
			Thumb.New("Rod", rod.Id, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(226, 226), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2, Parent = box })
			Theme.Pill(Config.Rarities[rod.Rarity].Name, color, { Size = UDim2.fromOffset(124, 28), Position = UDim2.fromOffset(10, 10), ZIndex = 4, Parent = box })
			if has then
				local mark = Theme.Box(Theme.Green, { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -50, 0, 10), ZIndex = 5, Parent = box }, 20, 3)
				Thumb.New("Icon", "Check", { Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = mark })
			end
			Theme.Title({ Text = rod.Name, Size = UDim2.new(1, -24, 0, 38), Position = UDim2.fromOffset(12, 224), Outline = 4, Parent = frame })
			Theme.Text({ Text = `x{Format.Short(rod.Multiplier)} Kraft`, Size = UDim2.new(1, -24, 0, 27), Position = UDim2.fromOffset(12, 264), TextColor3 = Theme.Yellow, Outline = 3, Parent = frame })
			rodButton(frame, index, UDim2.new(1, -32, 0, 50), UDim2.new(0, 16, 1, -62))
		end
		pill((Formulas.Rod(data.EquippedRod) :: any).Name)
		progressBar(parent, UDim2.new(1, -12, 0, 40), UDim2.fromOffset(6, 394), owned / #Config.Rods, `{owned} / {#Config.Rods} Angeln gesammelt`)
		-- Pfeile an den Seiten
		for side = -1, 1, 2 do
			Theme.Button({ Text = if side < 0 then "<" else ">", Color = Theme.Green, Radius = 28, TextInset = 0.1, Size = UDim2.fromOffset(56, 56), Position = if side < 0 then UDim2.fromOffset(-24, 150) else UDim2.new(1, -32, 0, 150), ZIndex = 8, Parent = parent, OnClick = function()
				local limit = cards.AbsoluteCanvasSize.X - cards.AbsoluteWindowSize.X
				Theme.Tween(cards, 0.3, { CanvasPosition = Vector2.new(math.clamp(cards.CanvasPosition.X + side * (WIDTH + GAP), 0, math.max(limit, 0)), 0) })
			end })
		end
		-- beim Öffnen gleich zur gewählten oder nächsten Angel
		if not reopened then
			for index, rod in Config.Rods do
				target = if rod.Id == rodAtStand then index else target
			end
			rodAtStand = nil
			cards.CanvasPosition = Vector2.new(math.max(0, (target - 2) * (WIDTH + GAP)), 0)
		else
			cards.CanvasPosition = (scroll :: ScrollingFrame).CanvasPosition
		end
		scroll = cards
	end,
}

----------------------------------------------------------------- Verkauf

tab.Sell = "Eier"
definitions.Sell = {
	Title = "Verkaufen", Color = Theme.Red, Keys = { "Eggs", "Pets" },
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
	Title = "Index", Color = Theme.Blue, Keys = { "Index", "Rebirths" },
	Render = function(parent)
		list(parent, 10)
		local data = State.Data
		local found, total = 0, 0
		for id in Config.Pets do
			total += 1
			found += if data.Index[id] then 1 else 0
		end
		pill(`{found} / {total}`)
		pill(`Glück x{Format.Short(Formulas.PetLuck(data.Rebirths))}`, 2)
		local selector = grid(parent, 2, 116, 36)
		for index, zone in Config.Zones do
			Theme.Button({
				Text = zone.Name, Color = if tab.Index == zone.Name then Theme.Green else Theme.Navy, Radius = 18, LayoutOrder = index, Parent = selector,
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
			for index, line in {
				{ "Money", "Geld", 1 + info.MoneyBonus * level }, { "Strength", "Training", 1 + info.StrengthBonus * level }, { "Star", "Pet-Glück", Formulas.PetLuck(level) },
			} :: { { any } } do
				local bar = Theme.New("Frame", { Size = UDim2.new(1, -28, 0, 56), Position = UDim2.fromOffset(14, 54 + (index - 1) * 63), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.62, Parent = frame }, { Theme.Corner(14) })
				Thumb.New("Icon", line[1], { Size = UDim2.fromOffset(58, 58), Position = UDim2.fromOffset(2, -2), Parent = bar })
				Theme.Text({ Text = line[2], Size = UDim2.fromOffset(110, 26), Position = UDim2.fromOffset(66, 15), TextXAlignment = LEFT, Parent = bar })
				Theme.Text({ Text = "x" .. Format.Short(line[3]), Size = UDim2.fromOffset(98, 40), Position = UDim2.new(1, -108, 0, 8), TextXAlignment = Enum.TextXAlignment.Right, Outline = 4, Parent = bar })
			end
		end
		Theme.Title({ Text = ">", Size = UDim2.fromOffset(76, 90), Position = UDim2.fromOffset(322, 84), Outline = 6, Parent = parent })
		local progress = math.clamp(data.Strength / required, 0, 1)
		progressBar(parent, UDim2.new(1, -12, 0, 42), UDim2.fromOffset(6, 274), progress, `{Format.Short(data.Strength)} / {Format.Short(required)} Kraft`)
		note(parent, 1, "Setzt Geld, Kraft und Angeln zurück. Pets, Eier, Gehege und Index bleiben!", 24).Position = UDim2.fromOffset(15, 328)
		button(parent, "Rebirth!", if progress >= 1 then Theme.Green else Theme.Gray, UDim2.fromOffset(300, 64), UDim2.new(0.5, -150, 0, 364), function()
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
	Title = "Stunden-Belohnung", Color = Theme.Teal, Tilt = -1.6, Keys = {}, Fixed = true,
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

----------------------------------------------------------------- Fenster

function Panels.IsOpen(): boolean
	return current ~= nil
end

function Panels.Close()
	if current then
		current = nil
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
	Theme.New("Frame", { Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10), BackgroundTransparency = 1, Parent = frame }, { Theme.Corner(24), Theme.Stroke(3, info.Color:Lerp(Theme.White, 0.55)) })
	local top = Theme.New("Frame", { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 66), BackgroundTransparency = 1, Parent = frame })
	Theme.Dots(top, 30, Theme.White, 0.6)
	local inner = Theme.Box(Theme.Dark(info.Color), { Position = UDim2.fromOffset(16, 78), Size = UDim2.new(1, -32, 1, -94), Parent = frame }, 20, 4)
	Theme.Dots(inner, 40, info.Color, 0.82)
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
