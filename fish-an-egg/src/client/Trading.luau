--!strict
-- Stand des eigenen Tauschs und der Angebote am Eiermarkt. Fragt nach, wenn jemand tauschen möchte.
-- Die Fenster dazu: UI/TradePanel.luau und UI/MarketPanel.luau
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local Sfx = require(script.Parent.Sfx)
local Hud = require(script.Parent.UI.Hud)
local Theme = require(script.Parent.UI.Theme)

local Trading = {
	Session = nil :: any, -- wie von TradeService geschickt
	Offers = {} :: { any }, -- Angebote aller Spieler auf diesem Server
}

local gui: ScreenGui
local card: Frame? = nil

local function dismiss()
	if card then
		card:Destroy()
		card = nil
	end
end

local function ask(userId: number, name: string, untilTime: number)
	dismiss()
	local frame = Theme.Box(Theme.Purple, { Name = "Ask", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 110), Size = UDim2.fromOffset(430, 138), Parent = gui }, 24, 4)
	card = frame
	Theme.AutoScale(frame)
	Theme.Dots(frame, 16, Theme.White, 0.65)
	Theme.Text({ Text = `{name} möchte tauschen!`, Size = UDim2.new(1, -36, 0, 34), Position = UDim2.fromOffset(18, 14), Outline = 3.5, ZIndex = 3, Parent = frame })
	local function choice(text: string, color: Color3, x: number, yes: boolean)
		Theme.Button({
			Name = if yes then "Yes" else "No", Text = text, Color = color, Radius = 18, Size = UDim2.fromOffset(188, 56), Position = UDim2.fromOffset(x, 64), ZIndex = 3, Parent = frame,
			OnClick = function()
				dismiss()
				Hud.Call("Trade", "Answer", userId, yes)
			end,
		})
	end
	choice("Annehmen", Theme.Green, 18, true)
	choice("Nein", Theme.Red, 224, false)
	Sfx.Play("Catch", 1.2)
	task.delay(untilTime - Workspace:GetServerTimeNow(), function()
		if card == frame then
			dismiss()
		end
	end)
end

-- show: öffnet das Tausch-Fenster, refresh: zeichnet das Fenster dieses Namens neu, falls es offen ist
function Trading.Start(show: () -> (), refresh: (name: string) -> ())
	gui = Theme.New("ScreenGui", {
		Name = "Trading", ResetOnSpawn = false, DisplayOrder = 7, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	Net.Events.TradeAsked.OnClientEvent:Connect(ask)
	Net.Events.TradeChanged.OnClientEvent:Connect(function(session: any)
		local before = Trading.Session
		Trading.Session = session
		if session then
			dismiss()
			if not before then
				Sfx.Play("Reveal", 1.2)
				show()
			elseif session.Confirm and not before.Confirm then
				Sfx.Play("Perfect")
			end
		end
		refresh("Trade")
	end)
	Net.Events.MarketChanged.OnClientEvent:Connect(function(offers: any)
		Trading.Offers = offers
		refresh("Market")
	end)
	task.spawn(function()
		local ok, offers = Net.Functions.Market:InvokeServer("List")
		if ok then
			Trading.Offers = offers :: any
		end
	end)
end

return Trading
