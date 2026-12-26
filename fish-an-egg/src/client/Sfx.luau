--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)

local Sfx = {}

function Sfx.Play(name: string, speed: number?)
	local info = Config.Sounds[name]
	if not info or info.Id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = info.Id
	sound.Volume = info.Volume
	sound.PlaybackSpeed = info.Speed * (speed or 1)
	sound.Parent = SoundService
	sound:Play()
	task.delay(6, function()
		sound:Destroy()
	end)
end

return Sfx
