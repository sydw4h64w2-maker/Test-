--!strict
-- Upgrade-Schild neben Gehege, Teich und Brutplatz: was als Nächstes kommt, darunter der grüne Knopf mit dem Preis.
-- Den Klick wertet client/UpgradeSigns.luau aus, geprüft und bezahlt wird im jeweiligen Service.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local PlotParts = require(script.Parent.PlotParts)

export type Content = {
	Kind: string, -- "Pond", "Pen" oder "Hatchery"
	Title: string,
	Name: string, -- nächste Stufe
	Stats: { string }, -- Werte nebeneinander
	Price: number?, -- nil = Maximalstufe
	Wood: Color3, Board: Color3,
}

local YELLOW = Color3.fromRGB(255, 222, 60)

return function(parent: Instance, at: CFrame, content: Content)
	local width, height = Config.Map.Sign.Width, Config.Map.Sign.Height
	local k = height / 6.6 -- alle Masse unten gelten für eine 6,6 hohe Tafel
	local function block(size: Vector3, x: number, y: number, z: number, color: Color3, neon: boolean?): Part
		return PlotParts.Part(parent, size * k, at * CFrame.new(x * k, y * k, z * k), color, neon)
	end
	local w = width / k
	for side = -1, 1, 2 do
		block(Vector3.new(0.9, 3, 0.9), side * (w / 2 - 0.5), -3.3, 0.4, content.Wood)
	end
	block(Vector3.new(w, 6.6, 0.6), 0, 0, 0.35, content.Wood)
	local board = block(Vector3.new(w - 0.6, 6, 0.6), 0, 0, 0, content.Board)
	board.Name = content.Kind .. "Sign"
	local gui = PlotParts.Surface(board, Enum.NormalId.Front, 40 / k)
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
	block(Vector3.new(w - 1.2, 2, 0.6), 0, -1.8, -0.3, dark)
	local button = block(Vector3.new(w - 1.6, 1.6, 0.6), 0, -1.75, -0.6, green)
	button.Name = "Button"
	PlotParts.Text(PlotParts.Surface(button, Enum.NormalId.Front, 40 / k), "Price", if content.Price then Format.Money(content.Price) else "MAX", Color3.new(1, 1, 1), UDim2.fromScale(0.9, 0.8), UDim2.fromScale(0.05, 0.1))
	if not content.Price then
		return
	end
	button:SetAttribute("Price", content.Price) -- der Client färbt den Knopf grau, solange das Geld fehlt
	-- Leuchtpfeil über der Tafel
	for step = 0, 4 do
		block(Vector3.new(3.4 - step * 0.7, 0.36, 0.5), 0, 5.1 + step * 0.35, 0, YELLOW, true)
	end
	block(Vector3.new(1.1, 1.3, 0.5), 0, 4.3, 0, YELLOW, true)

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
