--!strict
-- Upgrade-Schilder neben Gehege, Teich und Brutplatz: ein Klick darauf baut aus. Es gibt dafür kein Fenster.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Sfx = require(script.Parent.Sfx)
local State = require(script.Parent.State)
local Hud = require(script.Parent.UI.Hud)

local UpgradeSigns = {}

local REACH = 45 -- so weit weg darf die Figur beim Klicken stehen
local GREEN, GRAY = Color3.fromRGB(80, 210, 50), Color3.fromRGB(150, 156, 176)
-- Ordner im eigenen Grundstück, Server-Aktion und Meldung
type Kind = { Folder: string, Action: string, Text: (number) -> string }
local KINDS: { [string]: Kind } = {
	Pond = {
		Folder = "Pond", Action = "UpgradePond",
		Text = function(level: number): string
			return `Neuer Teich: {Config.Ponds[level].Name}!`
		end,
	},
	Pen = {
		Folder = "Structure", Action = "UpgradePen",
		Text = function(level: number): string
			return `Neues Gehege: {Config.Pen[level].Name}!`
		end,
	},
	Hatchery = {
		Folder = "Hatchery", Action = "UpgradeHatchery",
		Text = function(level: number): string
			return `Neuer Brutplatz: {Config.Hatchery[level].Name}!`
		end,
	},
}
local busy = false

function UpgradeSigns.OwnFolder(): Instance?
	local folder = Workspace:FindFirstChild("Plots")
	for _, plot in if folder then folder:GetChildren() else {} do
		if plot:GetAttribute("OwnerId") == Players.LocalPlayer.UserId then
			return plot
		end
	end
	return nil
end

-- Nummer des eigenen Geheges
function UpgradeSigns.OwnPlot(): number?
	local plot = UpgradeSigns.OwnFolder()
	return if plot then plot:GetAttribute("Index") :: number? else nil
end

function UpgradeSigns.IsOwn(part: Instance): boolean
	local plot = UpgradeSigns.OwnFolder()
	return plot ~= nil and part:IsDescendantOf(plot)
end

function UpgradeSigns.Upgrade(kind: string)
	local info = KINDS[kind]
	if busy or not info then
		return
	end
	busy = true
	local ok, level = Hud.Call(info.Action)
	if ok then
		Sfx.Play("Buy")
		Sfx.Play("Reveal")
		Hud.Toast(info.Text(level :: number), "Success")
	end
	busy = false
end

-- Welches eigene Schild trifft der Strahl? "Pond", "Pen", "Hatchery" oder nil
function UpgradeSigns.Hits(ray: Ray): string?
	local plot = UpgradeSigns.OwnPlot()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not plot or not root then
		return nil
	end
	local sign = Config.Map.Sign
	local best: string?, nearest = nil, math.huge
	for kind in KINDS do
		local board = Config.Map.SignCFrame(kind, plot)
		local from, direction = board:PointToObjectSpace(ray.Origin), board:VectorToObjectSpace(ray.Direction)
		-- nur von vorne und nicht zu weit weg
		if direction.Z > 0.001 and from.Z < 0 and (root.CFrame.Position - board.Position).Magnitude <= REACH then
			local distance = -from.Z / direction.Z
			local spot = from + direction * distance
			if math.abs(spot.X) <= sign.Width / 2 and math.abs(spot.Y) <= sign.Height / 2 and distance < nearest then
				best, nearest = kind, distance
			end
		end
	end
	return best
end

-- Preisknopf ist grün, sobald das Geld reicht. Am Teich steht die Kraft mit der eigenen Angel.
local function paint()
	local plot = UpgradeSigns.OwnFolder()
	for _, info in KINDS do
		local folder = plot and plot:FindFirstChild(info.Folder)
		local button = folder and folder:FindFirstChild("Button") :: BasePart?
		local price = button and button:GetAttribute("Price") :: number?
		if button and price then
			button.Color = if State.Data.Money >= price then GREEN else GRAY
		end
	end
	local pond = plot and plot:FindFirstChild("Pond")
	local stats = pond and pond:FindFirstChild("Stats1", true) :: TextLabel?
	if stats then
		local data = State.Data
		local function rate(level: number): string
			return `+{Format.Short(Formulas.TrainStrength(level, Formulas.StrengthMultiplier(data, data.Passes)))}`
		end
		stats.Text = if Config.Ponds[data.PondLevel + 1] then `💪 {rate(data.PondLevel)} > {rate(data.PondLevel + 1)}` else `💪 {rate(data.PondLevel)}`
	end
end

function UpgradeSigns.Start()
	State.Observe(function(changes)
		if changes.Money or changes.EquippedRod or changes.PondLevel or changes.Rebirths or changes.Passes then
			paint()
		end
	end)
end

return UpgradeSigns
