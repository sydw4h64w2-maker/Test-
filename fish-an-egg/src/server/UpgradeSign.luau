--!strict
-- Upgrade-Schild neben Gehege und Teich: was als Nächstes kommt, darunter der grüne Knopf mit dem Preis.
-- Den Klick wertet client/UpgradeSigns.luau aus, geprüft und bezahlt wird im jeweiligen Service.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local PlotParts = require(script.Parent.PlotParts)

export type Content = {
	Kind: string, -- "Pond" oder "Pen"
	Title: string,
	Name: string, -- nächste Stufe
	Stats: { string }, -- Werte nebeneinander
	Price: number?, -- nil = Maximalstufe
	Wood: Color3, Board: Color3,
}

local YELLOW = Color3.fromRGB(255, 222, 60)

return function(parent: Instance, at: CFrame, content: Content)
	local width, height = Config.Map.Sign.Width, Config.Map.Sign.Height
	for _, x in { -width / 2 + 0.5, width / 2 - 0.5 } do
		PlotParts.Part(parent, Vector3.new(0.9, 3, 0.9), at * CFrame.new(x, -height / 2, 0.4), content.Wood)
	end
	PlotParts.Part(parent, Vector3.new(width, height, 0.6), at * CFrame.new(0, 0, 0.35), content.Wood)
	local board = PlotParts.Part(parent, Vector3.new(width - 0.6, height - 0.6, 0.6), at, content.Board)
	board.Name = content.Kind .. "Sign"
	local gui = PlotParts.Surface(board, Enum.NormalId.Front)
	PlotParts.Text(gui, "Title", content.Title, Color3.fromRGB(255, 226, 90), UDim2.fromScale(0.92, 0.17), UDim2.fromScale(0.04, 0.03))
	PlotParts.Text(gui, "Next", content.Name, Color3.new(1, 1, 1), UDim2.fromScale(0.92, 0.2), UDim2.fromScale(0.04, 0.21))
	for index, line in content.Stats do
		local share = 0.92 / #content.Stats
		PlotParts.Text(gui, "Stats" .. index, line, Color3.fromRGB(140, 255, 130), UDim2.fromScale(share - 0.02, 0.18), UDim2.fromScale(0.05 + (index - 1) * share, 0.43))
	end

	local green, dark = Color3.fromRGB(80, 210, 50), Color3.fromRGB(38, 122, 30)
	if not content.Price then
		green, dark = Color3.fromRGB(112, 118, 142), Color3.fromRGB(70, 74, 96)
	end
	PlotParts.Part(parent, Vector3.new(width - 1.2, 2, 0.6), at * CFrame.new(0, -height / 2 + 1.5, -0.3), dark)
	local button = PlotParts.Part(parent, Vector3.new(width - 1.6, 1.6, 0.6), at * CFrame.new(0, -height / 2 + 1.55, -0.6), green)
	button.Name = "Button"
	PlotParts.Text(PlotParts.Surface(button, Enum.NormalId.Front), "Price", if content.Price then Format.Money(content.Price) else "MAX", Color3.new(1, 1, 1), UDim2.fromScale(0.9, 0.8), UDim2.fromScale(0.05, 0.1))
	if not content.Price then
		return
	end
	button:SetAttribute("Price", content.Price) -- der Client färbt den Knopf grau, solange das Geld fehlt
	-- Leuchtpfeil über der Tafel
	for step = 0, 4 do
		PlotParts.Part(parent, Vector3.new(3.4 - step * 0.7, 0.36, 0.5), at * CFrame.new(0, height / 2 + 1.8 + step * 0.35, 0), YELLOW, true)
	end
	PlotParts.Part(parent, Vector3.new(1.1, 1.3, 0.5), at * CFrame.new(0, height / 2 + 1, 0), YELLOW, true)

	for _, part in { board, button } do -- Hand-Zeiger über der Tafel
		local click = Instance.new("ClickDetector")
		click.MaxActivationDistance = 40
		click.Parent = part
	end
	-- E-Taste und Gamepad
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Upgrade kaufen"
	prompt.ObjectText = content.Name
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Upgrade", content.Kind)
	prompt.Parent = board
end
