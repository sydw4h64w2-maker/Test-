--!strict
-- Upgrade-Tafel neben dem eigenen Teich: ein Klick darauf baut den Teich aus.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Hotbar = require(script.Parent.Hotbar)
local Sfx = require(script.Parent.Sfx)
local State = require(script.Parent.State)
local Hud = require(script.Parent.UI.Hud)

local PondSign = {}

local REACH = 45 -- so weit weg darf die Figur beim Klicken stehen
local GREEN, GRAY = Color3.fromRGB(80, 210, 50), Color3.fromRGB(150, 156, 176)
local busy = false

local function ownPond(): Instance?
	local folder = Workspace:FindFirstChild("Plots")
	for _, plot in if folder then folder:GetChildren() else {} do
		if plot:GetAttribute("OwnerId") == Players.LocalPlayer.UserId then
			return plot:FindFirstChild("Pond")
		end
	end
	return nil
end

function PondSign.IsOwn(part: Instance): boolean
	local pond = ownPond()
	return pond ~= nil and part:IsDescendantOf(pond)
end

function PondSign.Upgrade()
	if busy then
		return
	end
	busy = true
	local ok, level = Hud.Call("UpgradePond")
	if ok then
		Sfx.Play("Buy")
		Sfx.Play("Reveal")
		Hud.Toast(`Neuer Teich: {Config.Ponds[level :: number].Name}!`, "Success")
	end
	busy = false
end

-- Trifft der Strahl die eigene Tafel?
function PondSign.Hits(ray: Ray): boolean
	local plot = Hotbar.OwnPlot()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not plot or not root then
		return false
	end
	local sign = Config.Map.PondSign
	local board = Config.Map.PondCFrame(plot) * sign.Offset
	local from, direction = board:PointToObjectSpace(ray.Origin), board:VectorToObjectSpace(ray.Direction)
	if direction.Z <= 0.001 or from.Z >= 0 or (root.CFrame.Position - board.Position).Magnitude > REACH then
		return false -- von hinten oder zu weit weg
	end
	local spot = from - direction * (from.Z / direction.Z)
	return math.abs(spot.X) <= sign.Width / 2 and math.abs(spot.Y) <= sign.Height / 2
end

-- Preisknopf ist grün, sobald das Geld reicht
local function paint()
	local pond = ownPond()
	local button = pond and pond:FindFirstChild("Button") :: BasePart?
	local price = button and button:GetAttribute("PondPrice") :: number?
	if button and price then
		button.Color = if State.Data.Money >= price then GREEN else GRAY
	end
end

function PondSign.Start()
	State.Observe(function(changes)
		if changes.Money then
			paint()
		end
	end)
end

return PondSign
