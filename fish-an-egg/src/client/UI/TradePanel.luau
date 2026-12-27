--!strict
-- Fenster "Tauschen": ohne Tausch die Spieler auf dem Server, sonst beide Seiten und der eigene Rucksack.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Trading = require(script.Parent.Parent.Trading)
local State = require(script.Parent.Parent.State)
local Hud = require(script.Parent.Hud)
local Theme = require(script.Parent.Theme)
local Thumb = require(script.Parent.Thumb)

local TradePanel = {}

local LEFT = Enum.TextXAlignment.Left
local MAX_CELLS = 60
local shelf = "Pet" -- gezeigter Teil des Rucksacks

local function button(parent: Instance, name: string, text: string, color: Color3, size: UDim2, position: UDim2, onClick: () -> ()): TextButton
	return Theme.Button({ Name = name, Text = text, Color = color, Size = size, Position = position, OnClick = onClick, Parent = parent })
end

-- Fach mit Bild, Grösse und Einkommen
local function cell(parent: Instance, kind: string, item: any, props: { [string]: any }, onClick: (() -> ())?): TextButton
	local config: any = if kind == "Pet" then Config.Pets[item.Id] else Config.Eggs[item.Id]
	props.Color = if item.Grade then Formulas.Grade(item).Color elseif config.Rarity == "Common" then Theme.Gray:Lerp(Theme.White, 0.25) else Config.Rarities[config.Rarity].Color
	props.Radius, props.OnClick, props.Parent = 14, onClick, parent
	local box = Theme.Button(props)
	Thumb.New(kind, if kind == "Pet" then Formulas.PetKey(item) else item.Id, { Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 1), ZIndex = 2, Parent = box })
	if kind == "Pet" then
		Theme.Text({ Text = Format.Money(Formulas.PetIncome(item)), Size = UDim2.new(1, -8, 0, 15), Position = UDim2.new(0, 4, 1, -17), Outline = 2, ZIndex = 4, Parent = box })
		if item.Size then
			local size = Formulas.Size(item)
			Theme.Text({ Text = size.Name, Size = UDim2.new(1, -8, 0, 15), Position = UDim2.fromOffset(4, 2), TextColor3 = size.Color, TextXAlignment = LEFT, Outline = 2, ZIndex = 4, Parent = box })
		end
	end
	return box
end

local function renderPlayers(parent: Instance, kit: any)
	kit.Pill("Wähle einen Spieler")
	local allowed = Players.LocalPlayer:GetAttribute("NoTrade") ~= true
	local head = Theme.Box(Theme.Teal, { Size = UDim2.fromOffset(712, 72), Position = UDim2.fromOffset(4, 2), Parent = parent }, 20, 4)
	Thumb.New("Icon", "Trade", { Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(8, -8), ZIndex = 3, Parent = head })
	Theme.Text({ Text = "Tausche Pets und Eier. Es passiert erst etwas, wenn ihr beide zweimal zustimmt!", Size = UDim2.fromOffset(390, 46), Position = UDim2.fromOffset(100, 13), TextXAlignment = LEFT, Outline = 2.5, ZIndex = 3, Parent = head })
	local toggle = button(head, "Allow", if allowed then "Anfragen: AN" else "Anfragen: AUS", if allowed then Theme.Green else Theme.Gray, UDim2.fromOffset(186, 48), UDim2.fromOffset(512, 12), function()
		if Hud.Call("Trade", "Allow", not allowed) then
			task.wait(0.1) -- das Attribut kommt vom Server
			kit.Refresh()
		end
	end)
	toggle.ZIndex = 3
	local list = kit.Scroller(parent, UDim2.new(1, 0, 1, -84), UDim2.fromOffset(0, 84))
	local shown = 0
	for _, player in Players:GetPlayers() do
		if player ~= Players.LocalPlayer then
			local row = Theme.Box(Theme.Blue, { Name = "Player" .. player.UserId, Size = UDim2.fromOffset(690, 74), Position = UDim2.fromOffset(2, 4 + shown * 86), Parent = list }, 20, 4)
			local face = Theme.New("ImageLabel", {
				Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=100&h=100`, Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(12, 9), BackgroundColor3 = Theme.Navy, ZIndex = 3, Parent = row,
			}, { Theme.Corner(16), Theme.Stroke(3) })
			face.Name = "Face"
			Theme.Text({ Text = player.DisplayName, Size = UDim2.fromOffset(370, 34), Position = UDim2.fromOffset(84, 20), TextXAlignment = LEFT, Outline = 3.5, ZIndex = 3, Parent = row })
			local closed = player:GetAttribute("NoTrade") == true
			local ask = button(row, "Ask", if closed then "Will nicht" else "Anfragen", if closed then Theme.Gray else Theme.Green, UDim2.fromOffset(180, 50), UDim2.fromOffset(494, 12), function()
				if Hud.Call("Trade", "Ask", player.UserId) and not Trading.Session then
					Hud.Toast(`Anfrage an {player.DisplayName} geschickt`, "Success")
				end
			end)
			ask.ZIndex = 3
			shown += 1
		end
	end
	if shown == 0 then
		Theme.Text({ Text = "Gerade ist niemand sonst auf dem Server.", Size = UDim2.fromOffset(600, 36), Position = UDim2.fromOffset(50, 120), Outline = 3, Parent = list })
	end
end

local function renderSide(parent: Instance, name: string, title: string, items: { any }, ready: boolean, x: number, onRemove: ((any) -> ())?)
	local frame = Theme.Box(if ready then Theme.Green else Theme.Purple, { Name = name, Size = UDim2.fromOffset(352, 186), Position = UDim2.fromOffset(x, 0), Parent = parent }, 20, 4)
	Theme.Text({ Text = title, Size = UDim2.fromOffset(210, 28), Position = UDim2.fromOffset(16, 7), TextXAlignment = LEFT, Outline = 3.5, ZIndex = 3, Parent = frame })
	Theme.Text({ Text = if ready then "BEREIT!" else "überlegt ...", Size = UDim2.fromOffset(106, 22), Position = UDim2.fromOffset(232, 10), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = if ready then Theme.Yellow else Theme.White, Outline = 3, ZIndex = 3, Parent = frame })
	for index = 1, Config.Market.Trade.MaxItems do
		local size, position = UDim2.fromOffset(76, 66), UDim2.fromOffset(14 + (index - 1) % 4 * 83, 40 + (index - 1) // 4 * 71)
		local entry = items[index]
		if entry then
			cell(frame, entry.Kind, entry.Item, { Name = "Item" .. index, Size = size, Position = position, ZIndex = 3 }, if onRemove then function()
				onRemove(entry)
			end else nil)
		else
			Theme.New("Frame", { Size = size, Position = position, BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.65, ZIndex = 2, Parent = frame }, { Theme.Corner(14) })
		end
	end
end

local function renderSession(parent: Instance, kit: any, session: any)
	kit.Pill(if session.Confirm then "Letzte Bestätigung!" else `mit {session.Partner}`)
	renderSide(parent, "Mine", "Du gibst", session.Mine, session.Ready, 2, function(entry)
		Hud.Call("Trade", "Put", entry.Kind, entry.Uid, false)
	end)
	renderSide(parent, "Theirs", `{session.Partner} gibt`, session.Theirs, session.TheirReady, 366)

	-- eigener Rucksack: nur was frei liegt und noch nicht im Tausch ist
	for index, entry in { { "Pet", "Pets" }, { "Egg", "Eier" } } do
		button(parent, "Shelf" .. entry[1], entry[2], if shelf == entry[1] then Theme.Green else Theme.Navy, UDim2.fromOffset(88, 44), UDim2.fromOffset(4, 200 + (index - 1) * 52), function()
			shelf = entry[1]
			kit.Refresh()
		end)
	end
	local used: { [string]: boolean } = {}
	for _, entry in session.Mine do
		used[entry.Kind .. entry.Uid] = true
	end
	local items = {}
	for uid, item in (if shelf == "Pet" then State.Data.Pets else State.Data.Eggs) :: any do
		if not item.Slot and not item.Nest and not used[shelf .. uid] then
			table.insert(items, { Uid = uid, Item = item, Value = if shelf == "Pet" then Formulas.PetIncome(item) else Formulas.EggValue(item.Id) })
		end
	end
	table.sort(items, function(a, b)
		return if a.Value ~= b.Value then a.Value > b.Value else a.Uid < b.Uid
	end)
	local list = kit.Scroller(parent, UDim2.fromOffset(618, 178), UDim2.fromOffset(100, 194))
	list.Name = "Shelf"
	Theme.New("UIGridLayout", { CellSize = UDim2.fromOffset(76, 72), CellPadding = UDim2.fromOffset(9, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	for index, entry in items do
		if index > MAX_CELLS then
			break
		end
		cell(list, shelf, entry.Item, { Name = "Own" .. index, LayoutOrder = index }, function()
			Hud.Call("Trade", "Put", shelf, entry.Uid, true)
		end)
	end
	if #items == 0 then
		Theme.Text({ Text = "Hier liegt nichts frei im Rucksack.", Size = UDim2.fromOffset(400, 28), Position = UDim2.fromOffset(200, 262), Outline = 3, Parent = parent })
	end

	button(parent, "Cancel", "Abbrechen", Theme.Red, UDim2.fromOffset(186, 54), UDim2.fromOffset(4, 380), function()
		Hud.Call("Trade", "Cancel")
	end)
	Theme.Text({
		Text = if session.Confirm then "Schau genau hin! Danach gibt es kein Zurück." else "Beide drücken Bereit, dann noch einmal bestätigen.",
		Size = UDim2.fromOffset(268, 44), Position = UDim2.fromOffset(202, 385), TextColor3 = if session.Confirm then Theme.Yellow else Theme.White, Outline = 2.5, Parent = parent,
	})
	local action = button(parent, "Ready", "", Theme.Green, UDim2.fromOffset(234, 54), UDim2.fromOffset(482, 380), function()
		if not session.Ready then
			Hud.Call("Trade", "Ready", session.Version)
		end
	end)
	local function update()
		local left = math.ceil(session.Unlock - Workspace:GetServerTimeNow())
		local open = left <= 0 and not session.Ready and #session.Mine + #session.Theirs > 0
		Theme.SetText(action, if session.Ready then "Warte ..." elseif left > 0 then `Moment ... {left}` elseif session.Confirm then "TAUSCHEN!" else "Bereit")
		Theme.Paint(action, if not open then Theme.Gray elseif session.Confirm then Theme.Orange else Theme.Green)
	end
	kit.Live(update)
	update()
end

function TradePanel.Render(parent: Instance, kit: any)
	if Trading.Session then
		renderSession(parent, kit, Trading.Session)
	else
		renderPlayers(parent, kit)
	end
end

-- Fenster zu = Tausch abbrechen
function TradePanel.Leave()
	if Trading.Session then
		Trading.Session = nil
		task.spawn(Hud.Call, "Trade", "Cancel")
	end
end

return TradePanel
