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

-- Wide: grosser Shop ohne Rahmen mit Reitern. Fixed: Render teilt die Fläche selbst auf, sonst wird gescrollt
type PanelInfo = { Title: string, Color: Color3, Keys: { string }, Render: (any) -> (), Wide: boolean?, Fixed: boolean? }

local Panels = {}

local MAX_CARDS = 60 -- 3D-Vorschauen sind teuer, deshalb begrenzen

local gui: ScreenGui
local dim: Frame
local holder: Frame
local window: Frame
local stage: Frame -- Inhalt des offenen Fensters
local header: Frame? -- Schilder neben dem Titel
local wallet: TextLabel? -- Geld in der Kopfleiste des Shops
local scroll: ScrollingFrame?
local current: string? = nil
local tab: { [string]: string } = {} -- gewählter Reiter je Fenster
local priced: { { Button: TextButton, Cost: number, Color: Color3 } } = {}
local live: { () -> () } = {} -- Anzeigen, die sich jede Sekunde ändern
local definitions: { [string]: PanelInfo } = {}
local renderQueued = false
local openPanel: (string) -> ()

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
	local position = if scroll then scroll.CanvasPosition else Vector2.zero
	scroll = nil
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
	if scroll then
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
	button(parent, if owned then "Gekauft" elseif ready then "Kaufen" else "Bald da", if ready then Theme.Green else Theme.Gray, size, position, function()
		if ready and isPass then
			MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, info.Id)
		elseif ready then
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, info.Id)
		end
	end)
end

local function ribbon(parent: Instance, text: string, color: Color3, position: UDim2, width: number)
	local band = Theme.Box(color, { Size = UDim2.fromOffset(width, 30), Position = position, Rotation = -7, ZIndex = 6, Parent = parent }, 9, 3)
	Theme.Text({ Text = text, Size = UDim2.new(1, -12, 0.7, 0), Position = UDim2.new(0, 6, 0.15, 0), Outline = 2.5, ZIndex = 7, Parent = band })
end

local LEFT = Enum.TextXAlignment.Left
local bannerPage = 1

-- Grosses Banner mit drei Seiten: nächste Angel und beide Pässe
local function renderBanner(parent: Frame)
	parent:ClearAllChildren()
	local rgb = Color3.fromRGB
	local target = #Config.Rods
	for index, rod in Config.Rods do
		if not State.Data.Rods[rod.Id] then
			target = index
			break
		end
	end
	local rod, passes = Config.Rods[target], Config.Store.Passes
	local pages = {
		{ Badge = "NÄCHSTE ANGEL", Title = rod.Name .. "!", Text = `x{Format.Short(rod.Multiplier)} Kraft bei jedem Training`, Colors = { rgb(60, 130, 255), rgb(160, 60, 255), rgb(255, 60, 220) } },
		{ Badge = "FÜR IMMER", Title = passes[1].Name .. "!", Text = passes[1].Text, Colors = { rgb(30, 220, 120), rgb(40, 235, 130), rgb(20, 190, 150) } },
		{ Badge = "FÜR IMMER", Title = passes[2].Name .. "!", Text = passes[2].Text, Colors = { rgb(150, 60, 255), rgb(90, 40, 255), rgb(40, 60, 220) } },
	}
	local page = pages[bannerPage]
	local banner = Theme.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.White, Parent = parent }, { Theme.Corner(20), Theme.Stroke(4), Theme.Sweep(page.Colors, 0) })
	Theme.Dots(banner, 34, Theme.White, 0.55)
	Theme.Rays(banner, 198, UDim2.new(1, -170, 0.5, 0), Theme.White, 0.84)
	local function picture(kind: string, id: string, size: number, x: number, y: number, z: number)
		Thumb.New(kind, id, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), Position = UDim2.new(1, x, 0.5, y), ZIndex = z, Parent = banner })
	end
	if bannerPage == 1 then
		picture("Rod", rod.Id, 214, -170, -4, 3)
	else
		local icon = if bannerPage == 2 then "Money" else "Strength"
		picture("Icon", icon, 120, -262, 26, 2)
		picture("Icon", icon, 120, -78, 22, 2)
		picture("Icon", icon, 214, -170, -8, 3)
	end
	Theme.Pill(page.Badge, Theme.Yellow, { Size = UDim2.fromOffset(150, 28), Position = UDim2.fromOffset(20, 14), Parent = banner })
	Theme.Title({ Text = page.Title, Size = UDim2.fromOffset(330, 56), Position = UDim2.fromOffset(22, 46), TextXAlignment = LEFT, Outline = 5, ZIndex = 4, Parent = banner })
	Theme.Text({ Text = page.Text, Size = UDim2.fromOffset(330, 24), Position = UDim2.fromOffset(22, 108), TextXAlignment = LEFT, ZIndex = 4, Parent = banner })
	local size, position = UDim2.fromOffset(196, 54), UDim2.fromOffset(20, 140)
	if bannerPage == 1 then
		rodButton(banner, target, size, position)
	else
		robuxButton(banner, passes[bannerPage - 1], true, size, position)
	end
	-- Blättern
	local pager = Theme.New("Frame", { Size = UDim2.fromOffset(142, 38), Position = UDim2.new(1, -154, 1, -48), BackgroundColor3 = Theme.Ink, BackgroundTransparency = 0.35, ZIndex = 5, Parent = banner }, { Theme.Corner(19) })
	for index = 1, #pages do
		local wide = index == bannerPage
		Theme.New("Frame", { Size = UDim2.fromOffset(if wide then 20 else 9, 9), Position = UDim2.fromOffset(43 + index * 14 - (if wide then 6 else 0) + (if index > bannerPage then 5 else 0) - 8, 15), BackgroundColor3 = Theme.White, BackgroundTransparency = if wide then 0 else 0.5, ZIndex = 6, Parent = pager }, { Theme.Corner(5) })
	end
	for side, text in { "<", ">" } do
		Theme.Button({ Text = text, Color = Theme.Blue, Radius = 16, TextInset = 0.06, Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(if side == 1 then 3 else 107, 3), ZIndex = 6, Parent = pager, OnClick = function()
			bannerPage = (bannerPage - 1 + (if side == 1 then -1 else 1)) % #pages + 1
			task.defer(queueRender)
		end })
	end
end

definitions.Shop = {
	Title = "Shop", Color = Theme.Teal, Keys = { "Rods", "EquippedRod", "Strength", "TrainLevel", "Passes" }, Wide = true, Fixed = true,
	Render = function(parent)
		local data = State.Data
		renderBanner(Theme.New("Frame", { Size = UDim2.fromOffset(664, 208), BackgroundTransparency = 1, Parent = parent }))

		-- rechts oben: zwei Angebote
		for index, product in Config.Store.Products do
			local frame = Theme.Box(if index == 1 then Theme.Yellow else Theme.Purple, { Size = UDim2.fromOffset(320, 97), Position = UDim2.fromOffset(680, (index - 1) * 111), Parent = parent }, 18, 4)
			Theme.Dots(frame, 12, Theme.White, 0.65)
			Theme.Rays(frame, 88, UDim2.fromOffset(52, 48), Theme.White, 0.8)
			rewardThumb(product, { Size = UDim2.fromOffset(100, 100), Position = UDim2.fromOffset(2, -4), ZIndex = 2, Parent = frame })
			Theme.Text({ Text = product.Name, Size = UDim2.new(1, -116, 0, 30), Position = UDim2.fromOffset(104, 6), TextXAlignment = LEFT, Outline = 3.5, Parent = frame })
			Theme.Text({ Text = product.Text, Size = UDim2.new(1, -116, 0, 18), Position = UDim2.fromOffset(104, 37), TextXAlignment = LEFT, Outline = 2, Parent = frame })
			robuxButton(frame, product, false, UDim2.fromOffset(124, 32), UDim2.fromOffset(104, 58))
		end

		-- unten: Angel-Kollektion links, Training rechts
		local wide = Theme.New("Frame", { Size = UDim2.fromOffset(1000, 256), Position = UDim2.fromOffset(0, 224), BackgroundColor3 = Theme.White, Parent = parent }, {
			Theme.Corner(20), Theme.Stroke(4), Theme.Sweep({ Color3.fromRGB(255, 226, 48), Color3.fromRGB(255, 214, 36), Color3.fromRGB(255, 122, 20) }, 0),
		})
		Theme.Dots(wide, 40, Theme.White, 0.5)
		local brown = Color3.fromRGB(110, 56, 18)
		local equipped = Formulas.Rod(data.EquippedRod) :: any
		local showcase = Theme.Box(brown, { Size = UDim2.fromOffset(216, 236), Position = UDim2.fromOffset(10, 10), Parent = wide }, 16, 3)
		Theme.Rays(showcase, 196, UDim2.fromOffset(108, 100), Theme.Yellow, 0.86)
		Thumb.New("Rod", equipped.Id, { Size = UDim2.fromOffset(196, 196), Position = UDim2.fromOffset(10, 4), ZIndex = 2, Parent = showcase })
		Theme.Pill(equipped.Name, brown, { Size = UDim2.fromOffset(180, 32), Position = UDim2.fromOffset(18, 196), ZIndex = 3, Parent = showcase })
		ribbon(wide, "DEINE ANGEL", Theme.Pink, UDim2.fromOffset(2, 8), 126)

		Theme.Title({ Text = "Angeln", Size = UDim2.fromOffset(170, 48), Position = UDim2.fromOffset(246, 10), TextXAlignment = LEFT, Outline = 5, Parent = wide })
		Theme.Pill(`x{Format.Short(Formulas.StrengthMultiplier(data, data.Passes))} TRAINING`, Theme.Purple, { Size = UDim2.fromOffset(168, 34), Position = UDim2.fromOffset(420, 18), Parent = wide })
		Theme.Text({ Text = "Bessere Angeln machen jedes Training stärker", Size = UDim2.fromOffset(440, 21), Position = UDim2.fromOffset(246, 62), TextXAlignment = LEFT, Parent = wide })
		local owned = 0
		for index, rod in Config.Rods do
			if data.Rods[rod.Id] then
				owned = index
			end
		end
		local first = math.clamp(owned, 1, #Config.Rods - 4)
		for step = 0, 4 do
			local rod = Config.Rods[first + step]
			local slot = Theme.Button({ Color = rarityColor(rod.Rarity), Radius = 16, Size = UDim2.fromOffset(90, 150), Position = UDim2.fromOffset(244 + step * 99, 92), Parent = wide, OnClick = function()
				openPanel("Angeln")
			end })
			Theme.New("Frame", { Size = UDim2.new(1, -12, 0, 84), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = Theme.Dark(rarityColor(rod.Rarity)), BackgroundTransparency = 0.45, Parent = slot }, { Theme.Corner(12) })
			Thumb.New("Rod", rod.Id, { Size = UDim2.fromOffset(88, 88), Position = UDim2.fromOffset(1, 4), ZIndex = 2, Parent = slot })
			Theme.Text({ Text = rod.Name, Size = UDim2.new(1, -6, 0, 22), Position = UDim2.fromOffset(3, 94), ZIndex = 4, Parent = slot })
			Theme.Text({ Text = "x" .. Format.Short(rod.Multiplier), Size = UDim2.new(1, -6, 0, 24), Position = UDim2.fromOffset(3, 118), TextColor3 = Theme.Yellow, ZIndex = 4, Parent = slot })
		end

		local x = 748
		local have = Theme.Box(brown, { Size = UDim2.fromOffset(240, 52), Position = UDim2.fromOffset(x, 12), Parent = wide }, 14, 3)
		Theme.Text({ Text = Format.Short(data.Strength) .. " Kraft", Size = UDim2.fromOffset(134, 26), Position = UDim2.fromOffset(12, 13), TextXAlignment = LEFT, Parent = have })
		button(have, "Mehr", Theme.Cyan, UDim2.fromOffset(80, 36), UDim2.fromOffset(152, 8), function()
			openPanel("Training")
		end)
		for index, amount in { 1, 10, math.huge } do
			local line = Theme.Box(Theme.White, { Size = UDim2.fromOffset(240, 54), Position = UDim2.fromOffset(x, 14 + index * 60), Parent = wide }, 14, 3)
			local title = Theme.Text({ Size = UDim2.fromOffset(100, 22), Position = UDim2.fromOffset(12, 7), TextXAlignment = LEFT, TextColor3 = Theme.Ink, Outline = false, Parent = line })
			local bonus = Theme.Text({ Size = UDim2.fromOffset(100, 17), Position = UDim2.fromOffset(12, 30), TextXAlignment = LEFT, TextColor3 = Color3.fromRGB(110, 60, 200), Outline = false, Parent = line })
			trainButton(line, amount, UDim2.fromOffset(112, 40), UDim2.fromOffset(121, 7), function(done, gain)
				title.Text = `{if amount == math.huge then "Max" else "Kraft"} x{done}`
				bonus.Text = "+" .. Format.Short(gain)
			end)
		end

		-- Banner blättert von selbst weiter
		local ticks = 0
		table.insert(live, function()
			ticks += 1
			if ticks == 14 then
				bannerPage = bannerPage % 3 + 1
				queueRender()
			end
		end)
	end,
}

definitions.Angeln = {
	Title = "Shop", Color = Theme.Blue, Keys = { "Rods", "EquippedRod" }, Wide = true,
	Render = function(parent)
		list(parent, 10)
		local cards = grid(parent, 1, 180, 208)
		for index, rod in Config.Rods do
			local frame = card(cards, "Rod", rod.Id, rod.Name, rod.Rarity, index)
			Theme.Text({ Text = "x" .. Format.Short(rod.Multiplier) .. " Training", Size = UDim2.new(1, -10, 0, 21), Position = UDim2.fromOffset(5, 125), TextColor3 = Theme.Yellow, Parent = frame })
			rodButton(frame, index, UDim2.new(1, -20, 0, 42), UDim2.new(0, 10, 1, -52))
		end
	end,
}

----------------------------------------------------------------- Training

definitions.Training = {
	Title = "Shop", Color = Theme.Orange, Wide = true, Keys = { "TrainLevel", "Strength", "EquippedRod", "Rebirths", "Passes" },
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
		local cell = Theme.Button({ Color = rarityColor(info.Rarity), Radius = 16, LayoutOrder = index, Parent = cells, OnClick = function()
			show(entry)
		end })
		strokes[entry.Uid] = cell:FindFirstChildOfClass("UIStroke") :: UIStroke
		Thumb.New(kind, entry.Item.Id, { Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 2), ZIndex = 2, Parent = cell })
		if used then -- grüner Haken: steht im Gehege
			local mark = Theme.Box(Theme.Green, { Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, -20, 0, -6), ZIndex = 5, Parent = cell }, 13, 2.5)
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
				Panels.Close()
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
				button(side, "Auswählen", Theme.Green, size, position, function()
					Panels.Close()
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
					Panels.Close()
					Hotbar.Select("Pet", entry.Item.Id)
				end
			end)
		end)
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
	Title = "Rebirth", Color = Theme.Orange, Keys = { "Rebirths", "Strength" }, Fixed = true,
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
	Title = "Stunden-Belohnung", Color = Theme.Teal, Keys = {}, Fixed = true,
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
	Title = "Tägliche Belohnung", Color = Theme.Purple, Keys = { "Daily" }, Fixed = true,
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
			button(frame, if done then "Abgeholt" elseif isNext then "Abholen!" else "Gesperrt", if isNext then Theme.Green else Theme.Gray, UDim2.new(1, -24, 0, 40), UDim2.new(0, 12, 1, -50), function()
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

----------------------------------------------------------------- Robux-Store

definitions.Store = {
	Title = "Shop", Color = Theme.Yellow, Wide = true, Keys = { "Passes" },
	Render = function(parent)
		list(parent, 12)
		local cards = grid(parent, 1, 470, 160)
		local player = Players.LocalPlayer
		local function item(info: any, order: number, color: Color3, owned: boolean, prompt: () -> ())
			local frame = Theme.Box(color, { LayoutOrder = order, Parent = cards }, 22)
			Theme.Dots(frame, 14, Theme.White, 0.72)
			Theme.Rays(frame, 144, UDim2.fromOffset(84, 80), Theme.White, 0.84)
			rewardThumb(info, { Size = UDim2.fromOffset(144, 144), Position = UDim2.fromOffset(12, 4), Parent = frame })
			Theme.Text({ Text = info.Name, Size = UDim2.new(1, -184, 0, 44), Position = UDim2.fromOffset(168, 12), Outline = 4, Parent = frame })
			Theme.Text({ Text = info.Text, Size = UDim2.new(1, -184, 0, 24), Position = UDim2.fromOffset(168, 60), Outline = 2, Parent = frame })
			local ready = info.Id ~= 0 and not owned
			button(frame, if owned then "Gekauft" elseif info.Id == 0 then "Bald verfügbar" else "Kaufen", if ready then Theme.Green else Theme.Gray, UDim2.new(1, -200, 0, 50), UDim2.fromOffset(176, 94), function()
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
		dim.Visible = false
		Hud.Cover(false)
	end
end

local function closeButton(position: UDim2)
	Theme.Button({ Text = "X", Color = Theme.Red, Radius = 16, Size = UDim2.fromOffset(58, 58), Position = position, TextInset = 0.16, Rotation = 4, ZIndex = 8, OnClick = Panels.Close, Parent = window })
end

-- Shop: kein Rahmen, dafür Reiter und Geld in einer Leiste
local function buildShop(name: string)
	Theme.Title({ Text = "Shop", Size = UDim2.fromOffset(150, 54), Position = UDim2.fromOffset(2, 0), TextXAlignment = LEFT, Outline = 5, Parent = window })
	local bar = Theme.Box(Theme.Deep, { Size = UDim2.fromOffset(552, 54), Position = UDim2.fromOffset(158, 2), Parent = window }, 27, 4)
	for index, entry in { { "Shop", "Deals", "Daily" }, { "Angeln", "Angeln", "Shop" }, { "Training", "Kraft", "Strength" }, { "Store", "Extras", "Store" } } do
		local active = entry[1] == name
		local item = Theme.Button({
			Text = entry[2], Color = if active then Theme.Green else Theme.Deep, Radius = 22, Size = UDim2.fromOffset(130, 44), Position = UDim2.fromOffset(6 + (index - 1) * 136, 5), ZIndex = 2, Parent = bar,
			OnClick = function()
				if not active then
					Panels.Open(entry[1])
				end
			end,
		})
		if not active then
			(item:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled = false
			item.BackgroundTransparency = 1;
			(item:FindFirstChild("Gloss") :: Frame):Destroy()
		end
		local label = item:FindFirstChild("Label") :: TextLabel
		label.Size = UDim2.fromOffset(80, 24)
		label.Position = UDim2.fromOffset(44, 10)
		label.TextXAlignment = LEFT
		Thumb.New("Icon", entry[3], { Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(3, 0), ZIndex = 3, Parent = item })
	end
	local purse = Theme.Box(Theme.Deep, { Size = UDim2.fromOffset(200, 54), Position = UDim2.fromOffset(724, 2), Parent = window }, 27, 4)
	Thumb.New("Icon", "Money", { Size = UDim2.fromOffset(60, 60), Position = UDim2.fromOffset(2, -4), ZIndex = 2, Parent = purse })
	wallet = Theme.Text({ Text = Format.Money(State.Data.Money), Size = UDim2.fromOffset(88, 28), Position = UDim2.fromOffset(62, 13), TextXAlignment = LEFT, ZIndex = 2, Parent = purse })
	Theme.Button({ Text = "+", Color = Theme.Green, Radius = 20, TextInset = 0, Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -47, 0, 7), ZIndex = 2, Parent = purse, OnClick = function()
		if current ~= "Store" then
			Panels.Open("Store")
		end
	end })
	closeButton(UDim2.fromOffset(940, 0))
	stage = Theme.New("Frame", { Position = UDim2.fromOffset(0, 76), Size = UDim2.fromOffset(1000, 480), BackgroundTransparency = 1, Parent = window })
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
	Theme.Title({ Text = info.Title, Size = UDim2.fromOffset(width, 52), Position = UDim2.fromOffset(28, 14), TextXAlignment = LEFT, Outline = 5, ZIndex = 4, Parent = window })
	header = Theme.New("Frame", { Position = UDim2.fromOffset(width + 48, 26), Size = UDim2.new(1, -width - 130, 0, 32), BackgroundTransparency = 1, ZIndex = 4, Parent = window }, {
		Theme.New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	closeButton(UDim2.new(1, -64, 0, -4))
	stage = Theme.New("Frame", { Position = UDim2.fromOffset(30, 92), Size = UDim2.new(1, -60, 1, -122), BackgroundTransparency = 1, ZIndex = 3, Parent = window })
end

function Panels.Open(name: string)
	local info = definitions[name]
	if not info then
		return
	end
	if current == name then
		Panels.Close()
		return
	end
	local switching = current ~= nil and info.Wide and definitions[current :: string].Wide
	current = name
	header, wallet, scroll = nil, nil, nil
	window:Destroy()
	window = Theme.New("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = if info.Wide then UDim2.fromOffset(1000, 556) else UDim2.fromOffset(780, 560), BackgroundTransparency = 1, Active = true, Parent = holder,
	})
	if info.Wide then
		buildShop(name)
	else
		buildWindow(info)
	end
	dim.Visible = true
	Hud.Cover(true)
	render()
	if not switching then
		local scale = Theme.New("UIScale", { Scale = 0.7, Parent = window })
		Theme.Tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

openPanel = Panels.Open

function Panels.Start()
	gui = Theme.New("ScreenGui", {
		Name = "Panels", ResetOnSpawn = false, DisplayOrder = 5, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	-- dunkelt die Welt ab, solange ein Fenster offen ist
	dim = Theme.New("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(20, 40, 84), BackgroundTransparency = 0.3, Active = true, Visible = false, Parent = gui })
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
