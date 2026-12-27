--!strict
-- Inhalt des Admin-Fensters. Links die Spieler, rechts je Reiter die Aktionen.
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

type Kit = { Scroller: (Instance, UDim2, UDim2) -> ScrollingFrame, Refresh: () -> (), Live: (() -> ()) -> () }

local AdminPanel = {}

local LEFT = Enum.TextXAlignment.Left
local WIDTH = 724 -- rechte Seite

-- Auswahl bleibt beim Umschalten und Schliessen erhalten
local chosen: any = nil -- UserId oder "All"
local amountText, sayText = "1M", ""
local mode = "Add"
local gift, sizeId, show = 1, "Normal", false
local minutes = 15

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

----------------------------------------------------------------- Spielerliste

local function playerList(parent: Instance, kit: Kit)
	local frame = Theme.Box(Theme.Navy, { Size = UDim2.fromOffset(200, 456), Parent = parent }, 18, 3)
	local area = kit.Scroller(frame, UDim2.new(1, -8, 1, -12), UDim2.fromOffset(4, 6))
	Theme.New("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = area })
	local rows = Players:GetPlayers()
	table.sort(rows, function(a, b)
		return a == Players.LocalPlayer or b ~= Players.LocalPlayer and a.Name:lower() < b.Name:lower()
	end)
	local present = chosen == "All"
	for _, player in rows do
		present = present or player.UserId == chosen
	end
	if not present then
		chosen = Players.LocalPlayer.UserId
	end
	local function row(order: number, id: any, title: string, live: (() -> string)?)
		local item = Theme.Button({
			Text = title, Color = if chosen == id then Theme.Green else Theme.Purple, Size = UDim2.fromOffset(166, 58), LayoutOrder = order, Parent = area,
			OnClick = function()
				chosen = id
				kit.Refresh()
			end,
		})
		item.Name = "Player" .. tostring(id)
		if live then
			local label = item:FindFirstChild("Label") :: TextLabel
			label.Size, label.Position = UDim2.fromScale(0.9, 0.42), UDim2.fromScale(0.05, 0.1)
			local info = Theme.Text({ Text = live(), Size = UDim2.fromScale(0.9, 0.3), Position = UDim2.fromScale(0.05, 0.58), Outline = 2, ZIndex = 4, Parent = item })
			kit.Live(function()
				info.Text = live()
			end)
		end
	end
	row(1, "All", "Alle Spieler")
	for index, player in rows do
		row(index + 1, player.UserId, if player == Players.LocalPlayer then "Ich" else player.DisplayName, function()
			local stats: any = player:FindFirstChild("leaderstats")
			return if stats then `{stats.Geld.Value}  ·  {stats.Kraft.Value}` else "lädt ..."
		end)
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
	for index, entry in { { "ALLES MAX", "All" }, { "Alle Angeln", "Rods" }, { "Gehege", "PenLevel" }, { "Brutplatz", "HatchLevel" }, { "Teich", "PondLevel" } } do
		button(page, entry[1], if index == 1 then Theme.Pink else Theme.Teal, (index - 1) * 146, 170, 138, 50, function()
			send("Max", entry[2])
		end)
	end

	heading(page, "Aktionen", 0, 240, 300)
	button(page, "Eier fertig brüten", Theme.Green, 0, 270, 236, 50, function()
		send("FinishEggs")
	end)
	button(page, "Hingehen", Theme.Blue, 244, 270, 236, 50, function()
		send("Goto")
	end)
	button(page, "Herholen", Theme.Blue, 488, 270, 236, 50, function()
		send("Bring")
	end)
	button(page, "Jetzt speichern", Theme.Green, 0, 332, 236, 50, function()
		send("Save")
	end)
	sureButton(page, "Rauswerfen", 244, 332, 236, 50, function()
		send("Kick")
	end)
	sureButton(page, "Spielstand auf null", 488, 332, 236, 50, function()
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

function tabs.Welt(page, kit)
	heading(page, "Tempo", 0, 9, 110)
	choices(kit, page, { { "Normal", 1 :: any }, { "2x", 2 }, { "4x", 4 }, { "8x", 8 } }, AdminTools.Speed, 124, 0, 600, 42, function(value)
		AdminTools.Speed = value
	end)
	heading(page, "Sprung", 0, 63, 110)
	choices(kit, page, { { "Normal", 1 :: any }, { "2x", 2 }, { "5x", 5 }, { "12x", 12 } }, AdminTools.Jump, 124, 54, 600, 42, function(value)
		AdminTools.Jump = value
	end)
	local function toggle(text: string, on: boolean, x: number, onClick: () -> ())
		button(page, text .. (if on then ": AN" else ": AUS"), if on then Theme.Green else Theme.Gray, x, 114, 236, 54, function()
			onClick()
			kit.Refresh()
		end)
	end
	toggle("Fliegen", AdminTools.Fly, 0, function()
		AdminTools.Fly = not AdminTools.Fly
	end)
	toggle("Durch Wände", AdminTools.Ghost, 244, function()
		AdminTools.Ghost = not AdminTools.Ghost
	end)
	toggle("Unsichtbar", AdminTools.Invisible, 488, function()
		local ok, text = Hud.Call("Admin", "Invisible", Players.LocalPlayer.UserId, not AdminTools.Invisible)
		if ok then
			AdminTools.Invisible = not AdminTools.Invisible
			Hud.Toast(tostring(text), "Success")
		end
	end)

	heading(page, "Tageszeit für alle", 0, 190, 300)
	local times: { { any } } = { { "Normal" :: any, -1 } }
	for _, entry in Config.Admin.Times do
		table.insert(times, { entry.Name :: any, entry.Clock })
	end
	choices(kit, page, times, Workspace:GetAttribute("DayTime") or -1, 0, 220, WIDTH, 48, function(value)
		send("Time", value)
		task.wait(0.15) -- der neue Wert kommt einen Moment später an
	end)
	heading(page, "Schwerkraft für alle", 0, 290, 300)
	choices(kit, page, { { "Normal", false :: any }, { "Mond", true } }, Workspace.Gravity == Config.Admin.MoonGravity, 0, 320, 480, 48, function(value)
		send("Moon", value)
		task.wait(0.15)
	end)
end

function AdminPanel.Render(parent: Instance, tab: string, kit: Kit)
	playerList(parent, kit)
	local page = Theme.New("Frame", { Name = "Page", Size = UDim2.fromOffset(WIDTH, 386), Position = UDim2.fromOffset(214, 70), BackgroundTransparency = 1, Parent = parent })
	tabs[tab](page, kit)
end

return AdminPanel
