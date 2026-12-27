--!strict
-- Inhalt des Admin-Fensters. Links die Reiter, oben die Spieler, darunter die Aktionen.
-- Hier wird nur gefragt: Ob jemand Admin ist, entscheidet bei jeder Aktion der Server (server/AdminService.luau).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local AdminTools = require(script.Parent.Parent.AdminTools)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)
local Thumb = require(script.Parent.Thumb)

type Kit = { Scroller: (Instance, UDim2, UDim2) -> ScrollingFrame, Refresh: () -> (), Live: (() -> ()) -> (), Close: () -> (), Open: (string) -> () }

local AdminPanel = {}

local LEFT = Enum.TextXAlignment.Left
local WIDTH = 724 -- rechte Seite

-- Auswahl bleibt beim Umschalten und Schliessen erhalten
local chosen: any = nil -- UserId, "All" oder "Others"
local amountText, sayText, titleText = "1M", "", ""
local mode = "Add"
local gift, sizeId, show = 1, "Normal", false
local code = { Name = "", Kind = "Money", Amount = "1M", Egg = "MeadowRareEgg", Eggs = 1, Pet = "Fox", Size = "Normal", Hours = 168, Max = 0 }
local codeRows: { any } = {}
local picking = false -- Codes-Seite: gerade wird das Ei oder Pet ausgesucht
local minutes = 15
local editing = false -- Titel-Seite: Boni ändern statt vergeben
local perkTitle = Config.Admin.Titles[1].Name
local stripAt = Vector2.zero -- wie weit die Spielerleiste gescrollt ist

local function send(name: string, ...: any)
	local ok, text = Hud.Call("Admin", name, chosen, ...)
	if ok then
		Hud.Toast(tostring(text), "Success")
	end
	return ok
end

local function button(parent: Instance, text: string, color: Color3, x: number, y: number, width: number, height: number, onClick: () -> ()): TextButton
	return Theme.Button({ Text = text, Color = color, Size = UDim2.fromOffset(width, height), Position = UDim2.fromOffset(x, y), Parent = parent, OnClick = onClick })
end

-- Fragt nach: erst der zweite Klick innerhalb von 3 Sekunden zählt
local function sureButton(parent: Instance, text: string, x: number, y: number, width: number, height: number, onClick: () -> ())
	local armed = 0
	local item: TextButton
	item = button(parent, text, Theme.Red, x, y, width, height, function()
		if os.clock() < armed then
			armed = 0
			Theme.SetText(item, text)
			onClick()
			return
		end
		armed = os.clock() + 3
		Theme.SetText(item, "Wirklich?")
		task.delay(3, function()
			if item.Parent and os.clock() >= armed then
				Theme.SetText(item, text)
			end
		end)
	end)
end

local function heading(parent: Instance, text: string, x: number, y: number, width: number)
	Theme.Text({ Text = text, Size = UDim2.fromOffset(width, 24), Position = UDim2.fromOffset(x, y), TextXAlignment = LEFT, Outline = 3, Parent = parent })
end

local function input(parent: Instance, text: string, hint: string, x: number, y: number, width: number, height: number, onChange: (string) -> ())
	local frame = Theme.Box(Theme.Navy, { Size = UDim2.fromOffset(width, height), Position = UDim2.fromOffset(x, y), Parent = parent }, 14, 3)
	local box: TextBox = Theme.New("TextBox", {
		Text = text, PlaceholderText = hint, ClearTextOnFocus = false, BackgroundTransparency = 1, TextColor3 = Theme.White, PlaceholderColor3 = Theme.Gray,
		FontFace = require(ReplicatedStorage.Shared.TextFont), TextSize = 24, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = LEFT, ZIndex = 3,
		Size = UDim2.new(1, -28, 1, 0), Position = UDim2.fromOffset(14, 0), Parent = frame,
	})
	box:GetPropertyChangedSignal("Text"):Connect(function()
		onChange(box.Text)
	end)
end

-- Reihe zum Auswählen: der gewählte Eintrag leuchtet grün
local function choices(kit: Kit, parent: Instance, entries: { { any } }, current: any, x: number, y: number, width: number, height: number, onPick: (any) -> ())
	local step = (width + 8) / #entries
	for index, entry in entries do
		button(parent, entry[1], if entry[2] == current then Theme.Green else Theme.Blue, x + (index - 1) * step, y, step - 8, height, function()
			onPick(entry[2])
			kit.Refresh()
		end)
	end
end

----------------------------------------------------------------- Linke Leiste

local function chosenPlayer(): Player?
	return if type(chosen) == "number" then Players:GetPlayerByUserId(chosen) else nil
end

-- Oben: für wen die Aktionen gelten, seitlich scrollbar
local function playerStrip(parent: Instance, kit: Kit)
	local frame = Theme.Box(Theme.Navy, { Size = UDim2.fromOffset(WIDTH, 60), Position = UDim2.fromOffset(214, 0), Parent = parent }, 18, 3)
	local area = Theme.New("ScrollingFrame", {
		Name = "Players", Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollBarThickness = 5, ScrollBarImageColor3 = Theme.Yellow, ScrollingDirection = Enum.ScrollingDirection.X, ZIndex = 2, Parent = frame,
	}, {
		Theme.New("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 9) }),
		Theme.New("UIListLayout", { Padding = UDim.new(0, 10), FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local rows = Players:GetPlayers()
	table.sort(rows, function(a, b)
		return a == Players.LocalPlayer or b ~= Players.LocalPlayer and a.Name:lower() < b.Name:lower()
	end)
	local present = chosen == "All" or chosen == "Others"
	for _, player in rows do
		present = present or player.UserId == chosen
	end
	if not present then
		chosen = Players.LocalPlayer.UserId
	end
	local function chip(order: number, id: any, title: string, live: (() -> string)?)
		local item = Theme.Button({
			Text = title, Color = if chosen == id then Theme.Green else Theme.Purple, Size = UDim2.fromOffset(if live then 146 else 112, 42), LayoutOrder = order, Parent = area,
			OnClick = function()
				chosen = if id == "Random" then rows[math.random(#rows)].UserId else id
				kit.Refresh()
			end,
		})
		item.Name = "Player" .. tostring(id)
		if live then
			local label = item:FindFirstChild("Label") :: TextLabel
			label.Size, label.Position = UDim2.fromScale(0.9, 0.46), UDim2.fromScale(0.05, 0.08)
			local info = Theme.Text({ Text = live(), Size = UDim2.fromScale(0.9, 0.32), Position = UDim2.fromScale(0.05, 0.57), Outline = 2, ZIndex = 4, Parent = item })
			kit.Live(function()
				info.Text = live()
			end)
		end
	end
	chip(1, "All", "Alle Spieler")
	chip(2, "Others", "Alle anderen")
	chip(3, "Random", "Zufall")
	for index, player in rows do
		local title = player:GetAttribute("Title")
		local icon = if type(title) == "string" then Config.Admin.TitleOf(title).Icon .. " " else ""
		chip(index + 3, player.UserId, icon .. (if player == Players.LocalPlayer then "Ich" else player.DisplayName), function()
			local stats: any = player:FindFirstChild("leaderstats")
			return if stats then `{stats.Geld.Value}  ·  {stats.Kraft.Value}` else "lädt ..."
		end)
	end
	area.CanvasPosition = stripAt
	area:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		stripAt = area.CanvasPosition
	end)
end

local PAGES = {
	{ "Spieler", "Icon", "Crown" }, { "Titel", "Icon", "Star" }, { "Eier", "Icon", "Eggs" }, { "Pets", "Pet", "Penguin" }, { "Codes", "Icon", "Ticket" }, { "Events", "Icon", "Store" },
	{ "Spass", "Icon", "Daily" }, { "Ich", "Pet", "AstroMonkey" }, { "Welt", "Icon", "Rewards" }, { "Infos", "Icon", "Index" }, { "Protokoll", "Icon", "Check" },
}

-- Links: alle Reiter untereinander
local function navigation(parent: Instance, kit: Kit, tab: string)
	local frame = Theme.Box(Theme.Navy, { Size = UDim2.fromOffset(200, 456), Parent = parent }, 18, 3)
	for index, page in PAGES do
		local item = button(frame, page[1], if page[1] == tab then Theme.Green else Theme.Teal, 10, 9 + (index - 1) * 40, 180, 36, function()
			kit.Open(page[1])
		end)
		item.Name = "Tab" .. page[1]
		local label = item:FindFirstChild("Label") :: TextLabel
		label.Size, label.Position, label.TextXAlignment = UDim2.fromOffset(120, 23), UDim2.fromOffset(52, 6), LEFT
		Thumb.New(page[2], page[3], { Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(7, -2), ZIndex = 3, Parent = item })
	end
end

----------------------------------------------------------------- Reiter

local tabs: { [string]: (Frame, Kit) -> () } = {}

function tabs.Spieler(page, kit)
	-- Werte ändern
	input(page, amountText, "z. B. 5M", 0, 0, 200, 46, function(text)
		amountText = text
	end)
	choices(kit, page, { { "Dazu", "Add" }, { "Setzen", "Set" } }, mode, 212, 0, 200, 46, function(value)
		mode = value
	end)
	for index, text in { "1K", "1M", "1B", "1T", "1Qa" } do
		button(page, text, Theme.Purple, 424 + (index - 1) * 60, 0, 54, 46, function()
			amountText = text
			kit.Refresh()
		end)
	end
	for index, entry in { { "Geld", "Money", "Money" }, { "Kraft", "Strength", "Strength" }, { "Rebirths", "Rebirths", "Rebirth" } } do
		local item = button(page, entry[1], Theme.Orange, (index - 1) * 244, 60, 236, 62, function()
			local amount = Format.Parse(amountText)
			if amount then
				send("Value", entry[2], amount, mode)
			else
				Hud.Toast("Schreibe eine Zahl, zum Beispiel 500, 5K oder 1,5M", "Error")
			end
		end)
		Thumb.New("Icon", entry[3], { Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(6, -4), ZIndex = 3, Parent = item })
		local label = item:FindFirstChild("Label") :: TextLabel
		label.Size, label.Position = UDim2.fromOffset(146, 36), UDim2.fromOffset(78, 12)
	end

	heading(page, "Ausbauen", 0, 140, 300)
	for index, entry in { { "ALLES MAX", "All" }, { "Alle Angeln", "Rods" }, { "Shop-Angel", "ShopRod" }, { "Gehege", "PenLevel" }, { "Brutplatz", "HatchLevel" }, { "Teich", "PondLevel" } } do
		button(page, entry[1], if index == 1 then Theme.Pink else Theme.Teal, (index - 1) * 122, 170, 115, 50, function()
			send("Max", entry[2])
		end)
	end

	heading(page, "Aktionen", 0, 240, 300)
	button(page, "Eier fertig brüten", Theme.Green, 0, 270, 175, 50, function()
		send("FinishEggs")
	end)
	button(page, "Überraschung", Theme.Pink, 183, 270, 175, 50, function()
		send("Surprise")
	end)
	button(page, "Hingehen", Theme.Blue, 366, 270, 175, 50, function()
		send("Goto")
	end)
	button(page, "Herholen", Theme.Blue, 549, 270, 175, 50, function()
		send("Bring")
	end)
	button(page, "Jetzt speichern", Theme.Green, 0, 332, 175, 50, function()
		send("Save")
	end)
	button(page, if AdminTools.Watch then "Zuschauen: AN" else "Zuschauen", if AdminTools.Watch then Theme.Green else Theme.Purple, 183, 332, 175, 50, function()
		local target = chosenPlayer()
		if AdminTools.Watch then
			AdminTools.Watch = nil
			kit.Refresh()
		elseif target and target ~= Players.LocalPlayer then
			AdminTools.Watch = target
			Hud.Toast(`Du schaust {target.DisplayName} zu. Zum Beenden hier nochmal drücken.`, "Info")
			kit.Close()
		else
			Hud.Toast("Wähle oben einen anderen Spieler", "Error")
		end
	end)
	sureButton(page, "Rauswerfen", 366, 332, 175, 50, function()
		send("Kick")
	end)
	sureButton(page, "Spielstand auf null", 549, 332, 175, 50, function()
		send("Reset")
	end)
end

-- Fächer mit allen Eiern oder Pets
local function gallery(page: Frame, kit: Kit, kind: string, items: any, y: number, onPick: (string) -> ())
	local area = kit.Scroller(page, UDim2.fromOffset(WIDTH, 386 - y), UDim2.fromOffset(0, y))
	Theme.New("UIGridLayout", { CellSize = UDim2.fromOffset(106, 116), CellPadding = UDim2.fromOffset(10, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = area })
	for id, info in items do
		local rarity = Config.Rarities[info.Rarity]
		local item = Theme.Button({
			Text = info.Name, Color = if info.Rarity == "Common" then Theme.Gray else rarity.Color, LayoutOrder = info.Order, Parent = area,
			OnClick = function()
				onPick(id)
			end,
		})
		item.Name = id
		Thumb.New(kind, id, { Size = UDim2.fromOffset(88, 88), Position = UDim2.fromOffset(9, 2), ZIndex = 3, Parent = item })
		local label = item:FindFirstChild("Label") :: TextLabel
		label.Size, label.Position = UDim2.new(1, -8, 0, 20), UDim2.new(0, 4, 1, -27)
	end
end

local AMOUNTS: { { any } } = { { "1x", 1 }, { "5x", 5 }, { "10x", 10 }, { "50x", 50 } }

function tabs.Eier(page, kit)
	heading(page, "Ei anklicken und verschenken", 0, 9, 380)
	choices(kit, page, AMOUNTS, gift, 404, 0, 320, 42, function(value)
		gift = value
	end)
	gallery(page, kit, "Egg", Config.Eggs, 54, function(id)
		send("GiveEgg", id, gift)
	end)
end

function tabs.Pets(page, kit)
	local sizes = {}
	for _, size in Config.Sizes.List do
		table.insert(sizes, { if size.Name == "" then "Normal" else size.Name, size.Id })
	end
	choices(kit, page, sizes, sizeId, 0, 0, WIDTH, 40, function(value)
		sizeId = value
	end)
	button(page, if show then "Mit Schlupf-Animation: AN" else "Mit Schlupf-Animation: AUS", if show then Theme.Green else Theme.Gray, 0, 50, 392, 40, function()
		show = not show
		kit.Refresh()
	end)
	if show then
		heading(page, "Immer genau 1 Pet", 412, 58, 300)
	else
		choices(kit, page, AMOUNTS, gift, 404, 50, 320, 40, function(value)
			gift = value
		end)
	end
	gallery(page, kit, "Pet", Config.Pets, 102, function(id)
		send("GivePet", id, sizeId, gift, show)
	end)
end

-- Neuen Code anlegen, darunter alle vorhandenen
function tabs.Codes(page, kit)
	local rules = Config.Admin.Codes
	if picking and (code.Kind == "Egg" or code.Kind == "Pet") then
		heading(page, "Was soll der Code verschenken?", 0, 9, 500)
		button(page, "Zurück", Theme.Gray, 584, 0, 140, 42, function()
			picking = false
			kit.Refresh()
		end)
		gallery(page, kit, code.Kind, if code.Kind == "Egg" then Config.Eggs else Config.Pets, 54, function(id)
			(code :: any)[code.Kind] = id
			picking = false
			kit.Refresh()
		end)
		return
	end
	input(page, code.Name, "Code, z. B. FISCH100", 0, 0, 330, 44, function(text)
		code.Name = text
	end)
	button(page, "Zufall", Theme.Purple, 342, 0, 120, 44, function()
		local letters = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789" -- ohne leicht verwechselbare Zeichen
		local text = "EI"
		for _ = 1, 6 do
			local at = math.random(#letters)
			text ..= letters:sub(at, at)
		end
		code.Name = text
		kit.Refresh()
	end)
	button(page, "Code erstellen!", Theme.Green, 474, 0, 250, 44, function()
		local reward: any = { Kind = code.Kind }
		if code.Kind == "Egg" then
			reward.Id, reward.Amount = code.Egg, code.Eggs
		elseif code.Kind == "Pet" then
			reward.Id, reward.Size = code.Pet, code.Size
		else
			reward.Amount = Format.Parse(code.Amount)
		end
		if send("MakeCode", code.Name, reward, code.Hours, code.Max) then
			code.Name = ""
			kit.Refresh()
		end
	end)
	choices(kit, page, { { "Geld", "Money" }, { "Kraft", "Strength" }, { "Ei", "Egg" }, { "Pet", "Pet" } }, code.Kind, 0, 54, 330, 40, function(value)
		code.Kind = value
	end)
	if code.Kind == "Money" or code.Kind == "Strength" then
		input(page, code.Amount, "z. B. 5M", 342, 54, 382, 40, function(text)
			code.Amount = text
		end)
	else
		local info = if code.Kind == "Egg" then Config.Eggs[code.Egg] else Config.Pets[code.Pet]
		button(page, info.Name .. " (ändern)", Theme.Orange, 342, 54, 382, 40, function()
			picking = true
			kit.Refresh()
		end)
	end
	if code.Kind == "Egg" then
		heading(page, "Wie viele Eier?", 0, 110, 200)
		choices(kit, page, { { "1", 1 :: any }, { "3", 3 }, { "5", 5 }, { "10", 10 } }, code.Eggs, 212, 102, 512, 36, function(value)
			code.Eggs = value
		end)
	elseif code.Kind == "Pet" then
		local sizes = {}
		for _, size in Config.Sizes.List do
			table.insert(sizes, { if size.Name == "" then "Normal" else size.Name, size.Id })
		end
		choices(kit, page, sizes, code.Size, 0, 102, WIDTH, 36, function(value)
			code.Size = value
		end)
	end
	local top = if code.Kind == "Egg" or code.Kind == "Pet" then 146 else 104
	local times = {}
	for _, hours in rules.Hours do
		table.insert(times, { if hours == 0 then "Immer" elseif hours >= 168 then `{hours // 168} Woche` elseif hours >= 24 then `{hours // 24} Tag` else `{hours} Std.`, hours :: any })
	end
	choices(kit, page, times, code.Hours, 0, top, 356, 36, function(value)
		code.Hours = value
	end)
	local limits = {}
	for _, max in rules.Max do
		table.insert(limits, { if max == 0 then "Für alle" else `{Format.Grouped(max)}x`, max :: any })
	end
	choices(kit, page, limits, code.Max, 368, top, 356, 36, function(value)
		code.Max = value
	end)

	local area = kit.Scroller(page, UDim2.fromOffset(WIDTH, 386 - top - 44), UDim2.fromOffset(0, top + 44))
	Theme.New("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder, Parent = area })
	local function showRows()
		for _, child in area:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for index, row in codeRows do
			local over = row.Ends > 0 and os.time() >= row.Ends or row.Max > 0 and row.Used >= row.Max
			local item = Theme.Box(Theme.Deep, { Name = row.Name, Size = UDim2.fromOffset(696, 48), LayoutOrder = index, Parent = area }, 14, 3)
			Thumb.New(if row.Id then row.Kind else "Icon", row.Id or row.Kind, { Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(6, 1), ZIndex = 3, Parent = item })
			Theme.Text({ Text = row.Name, Size = UDim2.fromOffset(180, 26), Position = UDim2.fromOffset(60, 11), TextColor3 = if over then Theme.Gray else Theme.Yellow, TextXAlignment = LEFT, Outline = 3, ZIndex = 3, Parent = item })
			Theme.Text({ Text = row.Gift, Size = UDim2.fromOffset(176, 20), Position = UDim2.fromOffset(248, 14), TextXAlignment = LEFT, Outline = 2, ZIndex = 3, Parent = item })
			local left = row.Ends - os.time()
			local time = if over then "vorbei" elseif row.Ends == 0 then "immer" elseif left > 86400 then `noch {math.ceil(left / 86400)} Tage` else `noch {math.ceil(left / 3600)} Std.`
			local used = Format.Grouped(row.Used) .. (if row.Max > 0 then "/" .. Format.Grouped(row.Max) else "x")
			Theme.Text({ Text = `{used} · {time}`, Size = UDim2.fromOffset(150, 20), Position = UDim2.fromOffset(432, 14), TextXAlignment = LEFT, Outline = 2, ZIndex = 3, Parent = item })
			sureButton(item, "Löschen", 590, 7, 98, 34, function()
				if send("DropCode", row.Name) then
					kit.Refresh()
				end
			end)
		end
		if #codeRows == 0 then
			Theme.Text({ Text = "Noch keine Codes", Size = UDim2.fromOffset(400, 26), Parent = area })
		end
	end
	showRows()
	task.delay(0.15, function() -- nicht direkt nach dem Anlegen fragen, sonst bremst der Server
		if not page.Parent then
			return
		end
		local ok, rows = Hud.Call("Admin", "Codes", "All")
		if ok then
			codeRows = rows :: any
			if page.Parent then
				showRows()
			end
		end
	end)
end

function tabs.Events(page, kit)
	heading(page, "Dauer", 0, 8, 90)
	local lengths: { { any } } = {}
	for _, value in Config.Admin.Minutes do
		table.insert(lengths, { `{value} Min.` :: any, value })
	end
	choices(kit, page, lengths, minutes, 100, 0, 360, 40, function(value)
		minutes = value
	end)
	button(page, "EIER-REGEN!", Theme.Pink, 488, 0, 236, 40, function()
		send("Rain")
	end)
	for index, info in Config.Admin.Events do
		local row = Theme.Box(info.Color, { Size = UDim2.fromOffset(WIDTH, 58), Position = UDim2.fromOffset(0, 54 + (index - 1) * 68), Parent = page }, 18, 3)
		Thumb.New("Icon", info.Icon, { Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(8, -3), ZIndex = 3, Parent = row })
		Theme.Text({ Text = info.Name, Size = UDim2.fromOffset(110, 32), Position = UDim2.fromOffset(78, 13), TextXAlignment = LEFT, Outline = 3, ZIndex = 3, Parent = row })
		local function event(): any
			local running = State.Data.Passes.Events
			return running and running[info.Id]
		end
		for spot, factor in Config.Admin.Factors do
			local running = event()
			local item = button(row, factor .. "x", if running and running.Factor == factor then Theme.Green else Theme.Blue, 196 + (spot - 1) * 82, 8, 74, 42, function()
				send("Event", info.Id, factor, minutes)
			end)
			item.ZIndex = 3
		end
		if event() then
			local stop = button(row, "Stopp", Theme.Red, 532, 8, 180, 42, function()
				send("Event", info.Id, 0)
			end)
			stop.ZIndex = 3
			local function update()
				local running = event()
				if running then
					Theme.SetText(stop, `Stopp ({Format.Time(running.Ends - os.time())})`)
				end
			end
			update()
			kit.Live(update)
		end
	end
	input(page, sayText, "Nachricht an alle Spieler", 0, 334, 536, 50, function(text)
		sayText = text
	end)
	button(page, "Senden", Theme.Green, 548, 334, 176, 50, function()
		if send("Say", sayText) then
			sayText = ""
			kit.Refresh()
		end
	end)
end

-- Mehrere gleich breite Knöpfe nebeneinander: { Text, Farbe, Aktion, Angabe }
local function row(page: Instance, y: number, height: number, entries: { { any } })
	local step = (WIDTH + 8) / #entries
	for index, entry in entries do
		button(page, entry[1], entry[2], (index - 1) * step, y, step - 8, height, function()
			send(entry[3], entry[4])
		end)
	end
end

function tabs.Spass(page)
	heading(page, "Grösse", 0, 9, 100)
	heading(page, "Tempo", 0, 59, 100)
	heading(page, "Effekt", 0, 109, 100)
	local function line(y: number, entries: { { any } })
		local holder = Theme.New("Frame", { Size = UDim2.fromOffset(620, 42), Position = UDim2.fromOffset(104, y), BackgroundTransparency = 1, Parent = page })
		local step = 628 / #entries
		for index, entry in entries do
			button(holder, entry[1], entry[2], (index - 1) * step, 0, step - 8, 42, function()
				send(entry[3], entry[4])
			end)
		end
	end
	local scales: { { any } } = {}
	for _, entry in Config.Admin.Scales do
		table.insert(scales, { entry.Name :: any, Theme.Blue, "Scale", entry.Scale })
	end
	line(0, scales)
	local speeds: { { any } } = {}
	for _, entry in Config.Admin.Speeds do
		table.insert(speeds, { entry.Name :: any, Theme.Teal, "Speed", entry.Factor })
	end
	line(50, speeds)
	line(100, {
		{ "Aus" :: any, Theme.Gray, "Effect", "None" }, { "Feuer" :: any, Theme.Orange, "Effect", "Fire" }, { "Glitzer" :: any, Theme.Yellow, "Effect", "Sparkles" },
		{ "Regenbogen" :: any, Theme.Pink, "Effect", "Rainbow" }, { "Licht" :: any, Theme.Cyan, "Effect", "Light" },
	})
	heading(page, "Quatsch", 0, 158, 300)
	row(page, 186, 46, { { "Hochschleudern" :: any, Theme.Orange, "Body", "Fling" }, { "Drehwurm" :: any, Theme.Purple, "Body", "Spin" }, { "Tanzen" :: any, Theme.Pink, "Body", "Dance" } })
	row(page, 240, 46, { { "Explosion" :: any, Theme.Red, "Blast" }, { "Einfrieren" :: any, Theme.Cyan, "Freeze", true }, { "Auftauen" :: any, Theme.Green, "Freeze", false } })
	heading(page, "Hinbringen", 0, 300, 300)
	row(page, 328, 46, {
		{ "Gehege" :: any, Theme.Blue, "Place", "Base" }, { "Brutplatz" :: any, Theme.Blue, "Place", "Eggs" }, { "Teich" :: any, Theme.Blue, "Place", "Pond" },
		{ "See" :: any, Theme.Blue, "Place", "Lake" }, { "Angeln" :: any, Theme.Blue, "Place", "Rods" }, { "Verkauf" :: any, Theme.Blue, "Place", "Sell" },
	})
end

function tabs.Ich(page, kit)
	local me = Players.LocalPlayer
	heading(page, "Tempo", 0, 9, 110)
	choices(kit, page, { { "Normal", 1 :: any }, { "2x", 2 }, { "4x", 4 }, { "8x", 8 } }, AdminTools.Speed, 124, 0, 600, 42, function(value)
		AdminTools.Speed = value
	end)
	heading(page, "Sprung", 0, 59, 110)
	choices(kit, page, { { "Normal", 1 :: any }, { "2x", 2 }, { "5x", 5 }, { "12x", 12 } }, AdminTools.Jump, 124, 50, 600, 42, function(value)
		AdminTools.Jump = value
	end)
	local function toggle(text: string, on: boolean, x: number, y: number, onClick: () -> ())
		button(page, text .. (if on then ": AN" else ": AUS"), if on then Theme.Green else Theme.Gray, x, y, 236, 46, function()
			onClick()
			kit.Refresh()
		end)
	end
	-- Schalter, den der Server umlegt
	local function ask(name: string, on: boolean): boolean
		local ok, text = Hud.Call("Admin", name, me.UserId, on)
		if ok then
			Hud.Toast(tostring(text), "Success")
		end
		return ok
	end
	toggle("Fliegen", AdminTools.Fly, 0, 102, function()
		AdminTools.Fly = not AdminTools.Fly
	end)
	toggle("Durch Wände", AdminTools.Ghost, 244, 102, function()
		AdminTools.Ghost = not AdminTools.Ghost
	end)
	toggle("Unsichtbar", AdminTools.Invisible, 488, 102, function()
		if ask("Invisible", not AdminTools.Invisible) then
			AdminTools.Invisible = not AdminTools.Invisible
		end
	end)
	toggle("Goldener Wurf", AdminTools.Perfect, 0, 156, function()
		if ask("Perfect", not AdminTools.Perfect) then
			AdminTools.Perfect = not AdminTools.Perfect
		end
	end)
	toggle("Weite Kamera", AdminTools.Zoom, 244, 156, function()
		AdminTools.Zoom = not AdminTools.Zoom
		me.CameraMaxZoomDistance = if AdminTools.Zoom then 500 else 128
	end)
	button(page, "Video: 20 s ohne Knöpfe", Theme.Pink, 488, 156, 236, 46, function()
		kit.Close()
		Hud.SetVisible(false)
		task.delay(20, Hud.SetVisible, true)
	end)
	heading(page, "Reise in eine Welt", 0, 220, 400)
	button(page, "Einführung ansehen", Theme.Purple, 488, 210, 236, 36, function()
		if Hud.Call("Tutorial", "Restart") then
			kit.Close()
		end
	end)
	for index, zone in Config.Zones do
		local x, y = (index - 1) % 5 * 146.4, 250 + (index - 1) // 5 * 58
		button(page, zone.Name, zone.Water, x, y, 138, 48, function()
			local ok = Hud.Call("Admin", "Place", me.UserId, zone.Id)
			if ok then
				kit.Close()
			end
		end)
	end
end

function tabs.Welt(page, kit)
	heading(page, "Tageszeit", 0, 0, 300)
	local times: { { any } } = { { "Normal" :: any, -1 } }
	for _, entry in Config.Admin.Times do
		table.insert(times, { entry.Name :: any, entry.Clock })
	end
	choices(kit, page, times, Workspace:GetAttribute("DayTime") or -1, 0, 28, WIDTH, 46, function(value)
		send("Time", value)
		task.wait(0.15) -- der neue Wert kommt einen Moment später an
	end)
	heading(page, "Wetter", 0, 92, 300)
	local sky: { { any } } = {}
	for _, entry in Config.Admin.Weather do
		table.insert(sky, { entry.Name :: any, entry.Id })
	end
	choices(kit, page, sky, Workspace:GetAttribute("Weather") or "", 0, 120, WIDTH, 46, function(value)
		send("Weather", value)
		task.wait(0.15)
	end)
	heading(page, "Schwerkraft", 0, 184, 300)
	choices(kit, page, { { "Normal", false :: any }, { "Mond", true } }, Workspace.Gravity == Config.Admin.MoonGravity, 0, 212, 480, 46, function(value)
		send("Moon", value)
		task.wait(0.15)
	end)
	local disco = Workspace:GetAttribute("Disco") == true
	button(page, if disco then "Disco: AN" else "Disco: AUS", if disco then Theme.Green else Theme.Gray, 488, 212, 236, 46, function()
		send("Disco", not disco)
		task.wait(0.15)
		kit.Refresh()
	end)
	heading(page, "Shows für alle", 0, 276, 300)
	row(page, 306, 56, {
		{ "Feuerwerk" :: any, Theme.Purple, "Show", "Fireworks" }, { "Meteore" :: any, Theme.Orange, "Show", "Meteors" },
		{ "Gold-Eier-Regen" :: any, Theme.Yellow, "Rain", "Gold" }, { "Geld-Regen" :: any, Theme.Mint, "Rain", "Money" }, { "BOSS!" :: any, Theme.Red, "Boss" },
	})
end

local function perksOf(name: string): { [string]: any }
	local all = State.Data.Passes.TitlePerks
	return all and all[name] or Config.Admin.TitleOf(name).Perks
end

-- Seite "Boni ändern": oben der Titel, darunter je Bonus eine Reihe
local function perkEditor(page: Frame, kit: Kit)
	local names = {}
	for _, title in Config.Admin.Titles do
		table.insert(names, title.Name)
	end
	table.insert(names, Config.Admin.OwnTitle)
	for index, name in names do
		local title = Config.Admin.TitleOf(name)
		button(page, `{title.Icon} {name}`, if name == perkTitle then Theme.Green else Theme.Purple, (index - 1) % 5 * 146.4, 42 + (index - 1) // 5 * 37, 138, 32, function()
			perkTitle = name
			kit.Refresh()
		end)
	end
	local perks = perksOf(perkTitle)
	local function line(index: number, text: string, entries: { { any } }, current: any, kind: string)
		local holder = Theme.New("Frame", { Name = kind, Size = UDim2.fromOffset(WIDTH, 34), Position = UDim2.fromOffset(0, 122 + (index - 1) * 38), BackgroundTransparency = 1, Parent = page })
		heading(holder, text, 0, 5, 96)
		choices(kit, holder, entries, current, 104, 0, 620, 33, function(value)
			send("Perk", perkTitle, kind, value)
		end)
	end
	for index, perk in Config.Admin.Perks do
		local entries: { { any } } = {}
		for _, factor in Config.Admin.PerkFactors do
			table.insert(entries, { if factor == 1 then "Aus" else Format.Short(factor) .. "x" :: any, factor })
		end
		line(index, perk.Name, entries, perks[perk.Id] or 1, perk.Id)
	end
	local effects: { { any } } = {}
	for _, effect in Config.Admin.Effects do
		table.insert(effects, { effect.Name :: any, effect.Id })
	end
	line(#Config.Admin.Perks + 1, "Effekt", effects, perks.Effect or "", "Effect")
end

function tabs.Titel(page, kit)
	choices(kit, page, { { "Titel vergeben", false :: any }, { "Boni ändern", true } }, editing, 0, 0, WIDTH, 36, function(value)
		editing = value
	end)
	if editing then
		perkEditor(page, kit)
		return
	end
	local function give(name: string, ...: any)
		if send(name, ...) then
			task.wait(0.15) -- der neue Titel kommt einen Moment später an
			kit.Refresh()
		end
	end
	local target = chosenPlayer()
	local current = target and target:GetAttribute("Title") or ""
	local function card(index: number, title: any, name: string)
		local item = button(page, title.Name, if target and current == name then Theme.Green else title.Fade, (index - 1) % 5 * 146.4, 46 + (index - 1) // 5 * 122, 138, 114, function()
			give("Title", name)
		end)
		local label = item:FindFirstChild("Label") :: TextLabel
		label.Size, label.Position = UDim2.fromOffset(122, 24), UDim2.fromOffset(8, 54)
		local parts = {}
		local perks = if name ~= "" then perksOf(name) else {}
		for _, perk in Config.Admin.Perks do
			if (perks[perk.Id] or 1) ~= 1 then
				table.insert(parts, `{Format.Short(perks[perk.Id])}x {perk.Name}`)
			end
		end
		Theme.Text({ Text = table.concat(parts, "\n"), TextScaled = #parts > 2, TextSize = 14, Size = UDim2.fromOffset(126, 30), Position = UDim2.fromOffset(6, 79), Outline = 2, ZIndex = 4, Parent = item })
		Theme.Text({ Text = title.Icon, Size = UDim2.fromOffset(122, 44), Position = UDim2.fromOffset(8, 7), Outline = false, ZIndex = 4, Parent = item })
	end
	for index, title in Config.Admin.Titles do
		card(index, title, title.Name)
	end
	card(#Config.Admin.Titles + 1, { Name = "Keiner", Icon = "❌", Fade = Theme.Gray }, "")
	heading(page, "Eigener Titel (alle Titel bleiben gespeichert)", 0, 298, 600)
	input(page, titleText, `Höchstens {Config.Admin.MaxTitle} Zeichen`, 0, 332, 536, 50, function(text)
		titleText = text
	end)
	button(page, "Vergeben", Theme.Green, 548, 332, 176, 50, function()
		give("OwnTitle", titleText)
	end)
end

function tabs.Infos(page)
	local target = chosenPlayer()
	if not target then
		heading(page, "Wähle oben einen einzelnen Spieler", 0, 0, 500)
		return
	end
	heading(page, `Infos über {target.DisplayName}`, 0, 0, 500)
	task.spawn(function()
		local ok, values = Hud.Call("Admin", "Info", target.UserId)
		if not ok or not page.Parent then
			return
		end
		for index, entry in values :: any do
			local item = Theme.Box(Theme.Deep, { Size = UDim2.fromOffset(356, 42), Position = UDim2.fromOffset((index - 1) % 2 * 368, 34 + (index - 1) // 2 * 50), Parent = page }, 14, 3)
			Theme.Text({ Text = entry[1], Size = UDim2.fromOffset(130, 24), Position = UDim2.fromOffset(14, 9), TextXAlignment = LEFT, Outline = 2, TextColor3 = Theme.Yellow, ZIndex = 3, Parent = item })
			Theme.Text({ Text = entry[2], Size = UDim2.fromOffset(190, 24), Position = UDim2.fromOffset(152, 9), TextXAlignment = Enum.TextXAlignment.Right, Outline = 2, ZIndex = 3, Parent = item })
		end
	end)
end

function tabs.Protokoll(page, kit)
	heading(page, "Was Admins auf diesem Server gemacht haben (Weltzeit)", 0, 0, WIDTH)
	local area = kit.Scroller(page, UDim2.fromOffset(WIDTH, 350), UDim2.fromOffset(0, 34))
	Theme.New("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = area })
	task.spawn(function()
		local ok, lines = Hud.Call("Admin", "Log", "All")
		if not ok or not page.Parent then
			return
		end
		for index, text in lines :: any do
			local item = Theme.Box(Theme.Deep, { Size = UDim2.fromOffset(696, 34), LayoutOrder = index, Parent = area }, 12, 2)
			Theme.Text({ Text = text, Size = UDim2.fromOffset(668, 20), Position = UDim2.fromOffset(14, 7), TextXAlignment = LEFT, Outline = 2, ZIndex = 3, Parent = item })
		end
		if #(lines :: any) == 0 then
			Theme.Text({ Text = "Noch nichts passiert", Size = UDim2.fromOffset(400, 26), Parent = area })
		end
	end)
end

function AdminPanel.Render(parent: Instance, tab: string, kit: Kit)
	navigation(parent, kit, tab)
	playerStrip(parent, kit)
	local page = Theme.New("Frame", { Name = "Page", Size = UDim2.fromOffset(WIDTH, 386), Position = UDim2.fromOffset(214, 70), BackgroundTransparency = 1, Parent = parent })
	tabs[tab](page, kit)
end

return AdminPanel
