--!strict
-- Hält die eigene Figur fest, solange mindestens ein Grund besteht (Wurf, Training, Schlüpfen).
local Players = game:GetService("Players")

local Freeze = {}

local reasons: { [string]: boolean } = {}
local controls: any = nil

-- Steuerung aus den Standard-Skripten von Roblox (Tastatur, Handy und Gamepad)
local function getControls(): any
	if not controls then
		local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module then
			local ok, result = pcall(function()
				return (require :: any)(module):GetControls()
			end)
			controls = if ok then result else nil
		end
	end
	return controls
end

local function apply()
	local current = getControls()
	if not current then
		return
	end
	if next(reasons) then
		current:Disable()
	else
		current:Enable()
	end
end

function Freeze.Set(reason: string, on: boolean)
	if (reasons[reason] == true) ~= on then
		if on then
			reasons[reason] = true
		else
			reasons[reason] = nil
		end
		apply()
	end
end

-- Laufrichtung aus Tastatur, Handy-Stick oder Gamepad: X = rechts, Z = zurück
function Freeze.MoveVector(): Vector3
	local current = getControls()
	return if current and not next(reasons) then current:GetMoveVector() else Vector3.zero
end

function Freeze.IsOn(): boolean
	return next(reasons) ~= nil
end

function Freeze.Start()
	Players.LocalPlayer.CharacterAdded:Connect(function()
		task.wait(0.2) -- die Standard-Skripte richten sich erst auf die neue Figur ein
		if next(reasons) then
			apply()
		end
	end)
end

return Freeze
