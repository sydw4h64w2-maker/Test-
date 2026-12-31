--!strict
-- Steuert die eigene Angel-Runde am See: Power-Bar starten, Klick melden, Wurf zeigen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)
local Boss = require(script.Parent.Boss)
local CastVisuals = require(script.Parent.CastVisuals)
local Hotbar = require(script.Parent.Hotbar)
local Sfx = require(script.Parent.Sfx)
local UpgradeSigns = require(script.Parent.UpgradeSigns)
local UI = script.Parent.UI
local Hud = require(UI.Hud)
local Panels = require(UI.Panels)
local PowerBar = require(UI.PowerBar)
local Reveal = require(UI.Reveal)
local Freeze = require(script.Parent.Freeze)
local Training = require(script.Parent.Training)

local FishingController = {}

local player = Players.LocalPlayer
-- Idle -> Requesting -> Aiming -> Casting -> Idle
local phase = "Idle"
local round: any = nil
local retryAt = 0
local lastError = ""

-- Steht die Figur am Ufer des Sees?
local function atShore(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return root ~= nil and humanoid ~= nil and humanoid.Health > 0 and Config.Map.InShore(root.Position)
end

local function blocked(): boolean
	return Reveal.Active or Panels.IsOpen()
end

local function requestRound()
	phase = "Requesting"
	local ok, result = Net.Functions.StartBar:InvokeServer()
	if ok and atShore() and not blocked() and not Boss.InFight() then
		round = result
		lastError = ""
		phase = "Aiming"
		PowerBar.Show(round.Center)
	else
		if not ok and result ~= lastError then
			lastError = result
			Hud.Toast(result, "Info")
		end
		retryAt = os.clock() + (if ok then 0.3 else 1)
		phase = "Idle"
	end
end

local function cancel()
	if phase == "Aiming" then
		phase = "Idle"
		round = nil
		PowerBar.Hide()
	end
end

-- Kamera folgt dem eigenen Köder und kehrt mit dem Ei zurück
local function cameraFollower(): ((Vector3, string) -> (), () -> ())
	local camera = Workspace.CurrentCamera :: Camera
	local active = false
	local function follow(position: Vector3, stage: string)
		if stage == "Windup" or Reveal.Active then
			return
		end
		if not active then
			active = true
			camera.CameraType = Enum.CameraType.Scriptable
		end
		local offset = if stage == "Reel" then Vector3.new(0, 9, -20) else Vector3.new(0, 11, -22)
		local goal = CFrame.lookAt(position + offset, position + Vector3.new(0, 0, 6))
		camera.CFrame = camera.CFrame:Lerp(goal, 0.14)
	end
	local function restore()
		if active and not Reveal.Active then
			camera.CameraType = Enum.CameraType.Custom
		end
	end
	return follow, restore
end

local function throw()
	if phase ~= "Aiming" or not round then
		return
	end
	phase = "Casting"
	Freeze.Set("Cast", true) -- bis das Ei da ist, bleibt die Figur stehen
	local clicked = Workspace:GetServerTimeNow()
	local current = round
	round = nil
	-- nur zur Anzeige; massgeblich ist die Rechnung des Servers
	PowerBar.SetPointer(Formulas.BarPosition(clicked - current.Start, current.Period))
	Sfx.Play("Stop")
	local ok, result: any = Net.Functions.StopBar:InvokeServer(current.Id, clicked)
	if not ok then
		Hud.Toast(tostring(result), "Error")
		PowerBar.Hide()
		retryAt = os.clock() + 0.5
		phase = "Idle"
		Freeze.Set("Cast", false)
		return
	end
	PowerBar.SetPointer(result.Pointer)
	PowerBar.ShowResult(result.Rating, `{math.floor(result.Distance)} m`)
	if result.Rating == "Perfect" then
		Sfx.Play("Perfect")
	end
	task.delay(0.45, PowerBar.Hide)

	local follow, restore = cameraFollower()
	-- auch nach einem Fehler in der Animation darf die Figur nie festhängen
	local shown, err = (pcall :: any)(CastVisuals.Play, result, if Config.Game.Cast.CameraFollow then follow else nil)
	if not shown then
		warn("[Fishing]", err)
	end
	restore()
	Freeze.Set("Cast", false)
	retryAt = os.clock() + 0.35
	phase = "Idle"
end

-- Der grosse Knopf unten: am Ufer werfen oder am Boss ziehen, am Teich trainieren, sonst zum See reisen
function FishingController.Action()
	if phase ~= "Casting" and Boss.InFight() and atShore() then
		Boss.Pull()
	elseif phase == "Aiming" then
		throw()
	elseif phase == "Idle" and (Training.IsOn() or Training.IsNear()) then
		Training.Set(not Training.IsOn())
	elseif phase == "Idle" and not atShore() then
		Hud.Call("Teleport", "Lake")
	end
end

-- Klick in die Welt: auf ein Upgrade-Schild oder Wurf
local function click(ray: Ray)
	local sign = if blocked() then nil else UpgradeSigns.Hits(ray)
	if sign then
		UpgradeSigns.Upgrade(sign)
	elseif phase ~= "Casting" and Boss.InFight() then
		if atShore() and not blocked() then
			Boss.Pull()
		end
	else
		throw()
	end
end

function FishingController.Start()
	PowerBar.Start()

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			click((Workspace.CurrentCamera :: Camera):ScreenPointToRay(input.Position.X, input.Position.Y))
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			if Boss.InFight() and atShore() then
				FishingController.Action()
			else
				throw()
			end
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(position, processed)
		if not processed then
			click((Workspace.CurrentCamera :: Camera):ViewportPointToRay(position.X, position.Y))
		end
	end)

	-- Würfe anderer Spieler
	Net.Events.CastStarted.OnClientEvent:Connect(function(cast)
		if cast.UserId ~= player.UserId then
			CastVisuals.Play(cast)
		end
	end)

	RunService.RenderStepped:Connect(function()
		if phase == "Casting" then
			Hud.SetAction(nil)
		elseif atShore() then
			Hud.SetAction(if Boss.InFight() then "ZIEHEN!" else "WERFEN!")
		elseif Training.IsOn() then
			Hud.SetAction("AUFHÖREN")
		elseif Training.IsNear() then
			Hud.SetAction("TRAINIEREN!")
		elseif Hotbar.IsHolding() then -- Pet oder Ei in der Hand: der Klick in die Welt zählt
			Hud.SetAction(nil)
		else
			Hud.SetAction(if Boss.InFight() then "ZUM BOSS!" else "ANGELN!")
		end
		if phase == "Idle" then
			if os.clock() >= retryAt and not blocked() and atShore() and not Boss.InFight() then
				task.spawn(requestRound)
			end
		elseif phase == "Aiming" then
			if blocked() or not atShore() or Boss.InFight() then
				cancel()
			else
				PowerBar.SetPointer(Formulas.BarPosition(Workspace:GetServerTimeNow() - round.Start, round.Period))
			end
		end
	end)
end

return FishingController
