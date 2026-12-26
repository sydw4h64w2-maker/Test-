--!strict
-- Steuert die eigene Angel-Runde am See und am Trainings-Teich: Power-Bar starten, Klick melden, Wurf zeigen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)
local CastVisuals = require(script.Parent.CastVisuals)
local Hotbar = require(script.Parent.Hotbar)
local PondSign = require(script.Parent.PondSign)
local Sfx = require(script.Parent.Sfx)
local UI = script.Parent.UI
local Hud = require(UI.Hud)
local Panels = require(UI.Panels)
local PowerBar = require(UI.PowerBar)
local Reveal = require(UI.Reveal)

local FishingController = {}

local player = Players.LocalPlayer
-- Idle -> Requesting -> Aiming -> Casting -> Idle
local phase = "Idle"
local round: any = nil
local retryAt = 0
local lastError = ""

-- "Lake" am Ufer, "Pond" am eigenen Teich (ausser mit Pet oder Ei in der Hand), sonst nil
local function place(): string?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	elseif Config.Map.InShore(root.Position) then
		return "Lake"
	end
	local plot = Hotbar.OwnPlot()
	return if plot and not Hotbar.IsHolding() and Config.Map.InPond(plot, root.Position) then "Pond" else nil
end

local function blocked(): boolean
	return Reveal.Active or Panels.IsOpen()
end

local function requestRound()
	phase = "Requesting"
	local ok, result = Net.Functions.StartBar:InvokeServer()
	if ok and place() and not blocked() then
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
		return
	end
	PowerBar.SetPointer(result.Pointer)
	PowerBar.ShowResult(result.Rating, if result.Pond then `+{Format.Short(result.Strength)} Kraft` else `{math.floor(result.Distance)} m`)
	if result.Rating == "Perfect" then
		Sfx.Play("Perfect")
	end
	task.delay(0.45, PowerBar.Hide)

	local follow, restore = cameraFollower()
	CastVisuals.Play(result, if Config.Game.Cast.CameraFollow and not result.Pond then follow else nil)
	restore()
	retryAt = os.clock() + 0.35
	phase = "Idle"
end

-- Der grosse Knopf unten: am Ufer werfen, sonst zum See reisen
function FishingController.Action()
	if phase == "Aiming" then
		throw()
	elseif phase == "Idle" and not place() and Hotbar.IsHolding() then
		Hud.Call("Teleport", "Base")
	elseif phase == "Idle" and not place() then
		Hud.Call("Teleport", "Lake")
	end
end

-- Klick in die Welt: auf die Upgrade-Tafel oder Wurf
local function click(ray: Ray)
	if not blocked() and PondSign.Hits(ray) then
		PondSign.Upgrade()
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
			throw()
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
		elseif place() then
			Hud.SetAction("WERFEN!")
		elseif Hotbar.IsHolding() then -- Pet oder Ei in der Hand
			Hud.SetAction(if Hotbar.NeedsTravel() then "GEHEGE!" else nil)
		else
			Hud.SetAction("ANGELN!")
		end
		if phase == "Idle" then
			if os.clock() >= retryAt and not blocked() and place() then
				task.spawn(requestRound)
			end
		elseif phase == "Aiming" then
			if blocked() or not place() then
				cancel()
			else
				PowerBar.SetPointer(Formulas.BarPosition(Workspace:GetServerTimeNow() - round.Start, round.Period))
			end
		end
	end)
end

return FishingController
