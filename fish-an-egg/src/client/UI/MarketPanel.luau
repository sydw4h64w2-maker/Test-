--!strict
-- Fenster "Eiermarkt": Händler mit wechselnder Ware, Angebote der Spieler und eigene Eier anbieten.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Sfx = require(script.Parent.Parent.Sfx)
local State = require(script.Parent.Parent.State)
local Trading = require(script.Parent.Parent.Trading)
local Hud = require(script.Parent.Hud)
local Theme = require(script.Parent.Theme)
local Thumb = require(script.Parent.Thumb)

local MarketPanel = {}

local MAX_CARDS = 60
local LEFT = Enum.TextXAlignment.Left

local chosen: { Uid: string, Price: number }? = nil -- Ei, dessen Preis man gerade einstellt

local function line(parent: Instance, text: string, y: number, color: Color3?)
	Theme.Text({ Text = text, Size = UDim2.new(1, -14, 0, 19), Position = UDim2.fromOffset(7, y), TextColor3 = color or Theme.White, Outline = 2, ZIndex = 3, Parent = parent })
end

local pages: { [string]: (Instance, any) -> () } = {}

pages["Händler"] = function(parent, kit)
	local data = State.Data
	local slot = Formulas.MarketSlot(os.time())
	local bar = Theme.Box(Theme.Yellow, { Size = UDim2.fromOffset(672, 44), LayoutOrder = 2, Parent = parent }, 20, 3)
	local clock = Theme.Text({ Text = "", Size = UDim2.new(1, -30, 0, 26), Position = UDim2.fromOffset(15, 9), Outline = 3, ZIndex = 3, Parent = bar })
	local function update()
		local now = os.time()
		if Formulas.MarketSlot(now) ~= slot then
			slot = Formulas.MarketSlot(now)
			kit.Refresh()
		end
		clock.Text = `Neue Ware in {Format.Time((slot + 1) * Config.Market.RestockSeconds - now)}`
	end
	kit.Live(update)
	update()
	local cards = kit.Grid(parent, 3, 216, 206)
	cards.Name = "Stock"
	for order, item in Formulas.MarketStock(slot, data) do
		local egg = Config.Eggs[item.Egg]
		local bought = if data.MarketShop.Slot == slot then data.MarketShop.Bought[tostring(item.Index)] or 0 else 0
		local left = item.Count - bought
		local frame = kit.Card(cards, "Egg", item.Egg, egg.Name, egg.Rarity, order)
		line(frame, if left > 0 then `Noch {left} da` else "Ausverkauft", 126, if left > 0 then Theme.White else Theme.Red)
		local size, position = UDim2.new(1, -16, 0, 44), UDim2.new(0, 8, 1, -52)
		if left > 0 then
			local price = Formulas.MarketPrice(item.Egg, data, data.Passes)
			kit.PriceButton(frame, Format.Money(price), price, size, position, function()
				if Hud.Call("Market", "Stock", slot, item.Index, item.Egg) then
					Sfx.Play("Buy")
				end
			end)
		else
			Theme.Button({ Text = "Weg!", Color = Theme.Gray, Size = size, Position = position, Parent = frame })
		end
	end
end

pages["Spieler"] = function(parent, kit)
	local own = Players.LocalPlayer.UserId
	local offers = {}
	for _, offer in Trading.Offers do
		if offer.Seller ~= own then
			table.insert(offers, offer)
		end
	end
	table.sort(offers, function(a, b)
		local x, y = Config.Eggs[a.Id].Order, Config.Eggs[b.Id].Order
		return if x ~= y then x > y elseif a.Price ~= b.Price then a.Price < b.Price else a.Uid < b.Uid
	end)
	kit.Note(parent, 2, if #offers > 0 then "Diese Eier verkaufen andere Spieler auf dem Server." else "Gerade bietet niemand etwas an. Sei der Erste!", 28)
	local cards = kit.Grid(parent, 3, 216, 206)
	cards.Name = "Offers"
	for order, offer in offers do
		if order > MAX_CARDS then
			break
		end
		local egg = Config.Eggs[offer.Id]
		local frame = kit.Card(cards, "Egg", offer.Id, egg.Name, egg.Rarity, order)
		line(frame, "von " .. offer.Name, 126, Theme.Yellow)
		kit.PriceButton(frame, Format.Money(offer.Price), offer.Price, UDim2.new(1, -16, 0, 44), UDim2.new(0, 8, 1, -52), function()
			if Hud.Call("Market", "Buy", offer.Seller, offer.Uid, offer.Price) then
				Sfx.Play("Buy")
				Hud.Toast(`{egg.Name} gekauft!`, "Success")
			end
		end)
	end
end

-- 1234567 -> 1230000, damit Preise schön aussehen
local function round(price: number): number
	price = math.clamp(price, 1, Config.Market.MaxPrice)
	local step = 10 ^ math.max(0, math.floor(math.log10(price)) - 2)
	return math.max(1, math.floor(price / step + 0.5) * step)
end

pages["Anbieten"] = function(parent, kit)
	local data = State.Data
	local multiplier = Formulas.MoneyMultiplier(data, data.Passes)
	local own = {}
	for uid, offer in data.Market do
		table.insert(own, { Uid = uid, Id = offer.Id, Price = offer.Price })
	end
	table.sort(own, function(a, b)
		return a.Uid < b.Uid
	end)
	local egg = if chosen then data.Eggs[chosen.Uid] else nil
	if chosen and egg and not egg.Nest then
		local pick = chosen
		local value = Formulas.EggValue(egg.Id) * multiplier
		local frame = Theme.Box(Theme.Teal, { Name = "Price", Size = UDim2.fromOffset(672, 176), LayoutOrder = 2, Parent = parent }, 22, 4)
		Theme.Dots(frame, 18, Theme.White, 0.7)
		Thumb.New("Egg", egg.Id, { Size = UDim2.fromOffset(150, 150), Position = UDim2.fromOffset(4, 8), ZIndex = 3, Parent = frame })
		Theme.Text({ Text = Config.Eggs[egg.Id].Name, Size = UDim2.fromOffset(280, 32), Position = UDim2.fromOffset(160, 10), TextXAlignment = LEFT, Outline = 3.5, ZIndex = 3, Parent = frame })
		Theme.Text({ Text = `Beim Verkäufer: {Format.Money(value)}`, Size = UDim2.fromOffset(210, 20), Position = UDim2.fromOffset(446, 16), TextXAlignment = Enum.TextXAlignment.Right, Outline = 2.5, ZIndex = 3, Parent = frame })
		local label = Theme.Text({ Text = "", Size = UDim2.fromOffset(496, 44), Position = UDim2.fromOffset(160, 44), TextColor3 = Theme.Money, Outline = 4, ZIndex = 3, Parent = frame })
		local function show()
			label.Text = "Preis: " .. Format.Money(pick.Price)
		end
		show()
		for index, step in { { "÷10", 0.1 }, { "-10 %", 0.9 }, { "+10 %", 1.1 }, { "x2", 2 }, { "x10", 10 } } :: { { any } } do
			Theme.Button({
				Name = "Step" .. index, Text = step[1], Color = Theme.Blue, Radius = 14, Size = UDim2.fromOffset(56, 48), Position = UDim2.fromOffset(160 + (index - 1) * 62, 112), ZIndex = 3, Parent = frame,
				OnClick = function()
					local price = round(pick.Price * step[2])
					if price == pick.Price then -- bei ganz kleinen Preisen
						price += if step[2] > 1 then 1 else 0
					end
					pick.Price = price
					show()
				end,
			})
		end
		Theme.Button({
			Name = "Offer", Text = "Anbieten!", Color = Theme.Green, Radius = 16, Size = UDim2.fromOffset(180, 48), Position = UDim2.fromOffset(476, 112), ZIndex = 3, Parent = frame,
			OnClick = function()
				if Hud.Call("Market", "Sell", pick.Uid, pick.Price) then
					chosen = nil
					Sfx.Play("Buy")
					Hud.Toast("Dein Ei steht jetzt auf dem Markt!", "Success")
				end
			end,
		})
	end
	kit.Note(parent, 3, if #own > 0 then `Deine Angebote: {#own} von {Config.Market.MaxOffers}` else "Tippe unten ein Ei an und wähle deinen Preis.", 26)
	if #own > 0 then
		local shown = kit.Grid(parent, 4, 138, 176)
		shown.Name = "Own"
		for order, offer in own do
			local frame = kit.Card(shown, "Egg", offer.Id, Format.Money(offer.Price), Config.Eggs[offer.Id].Rarity, order)
			Theme.Button({
				Name = "Back", Text = "Zurück", Color = Theme.Red, Size = UDim2.new(1, -16, 0, 38), Position = UDim2.new(0, 8, 1, -46), Parent = frame,
				OnClick = function()
					Hud.Call("Market", "Back", offer.Uid)
				end,
			})
		end
		kit.Note(parent, 5, "Deine Eier:", 24)
	end
	local cards = kit.Grid(parent, 6, 138, 176)
	cards.Name = "Eggs"
	local shown = 0
	for order, entry in kit.SortedEggs() do
		if entry.Item.Nest or Formulas.IsPaid("Egg", entry.Item.Id) then
			continue
		end
		shown += 1
		if shown > MAX_CARDS then
			break
		end
		local info = Config.Eggs[entry.Item.Id]
		local frame = kit.Card(cards, "Egg", entry.Item.Id, info.Name, info.Rarity, order)
		Theme.Button({
			Name = "Pick", Text = "Wählen", Color = if chosen and chosen.Uid == entry.Uid then Theme.Orange else Theme.Green, Size = UDim2.new(1, -16, 0, 38), Position = UDim2.new(0, 8, 1, -46), Parent = frame,
			OnClick = function()
				chosen = { Uid = entry.Uid, Price = round(Formulas.EggValue(entry.Item.Id) * multiplier * Config.Market.StartFactor) }
				kit.Top()
			end,
		})
	end
	if shown == 0 then
		kit.Note(parent, 7, "Du hast gerade keine freien Eier. Ab ans Ufer!", 30)
	end
end

function MarketPanel.Render(parent: Instance, page: string, kit: any)
	(pages[page] or pages["Händler"])(parent, kit)
end

return MarketPanel
