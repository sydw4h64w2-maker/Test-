--!strict
-- Freunde-Bonus: wer Roblox-Freunde auf dem Server hat, bekommt mehr Geld und Glück. Beide Seiten bekommen ihn.
-- Der Stand liegt in Passes.Friends = { Money, Luck, List = { { Id, Name } } }, Formulas.Boost rechnet ihn ein.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Formulas = require(ReplicatedStorage.Shared.Formulas)
local DataService = require(script.Parent.DataService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile

local FriendService = {}

local TRIES = 3

local friends: { [Profile]: { [Profile]: true } } = {}

local function refresh(profile: Profile)
	local list = {}
	for friend in friends[profile] do
		table.insert(list, { Id = friend.Player.UserId, Name = friend.Player.DisplayName })
	end
	table.sort(list, function(a, b)
		return a.Id < b.Id
	end)
	local state: any = Formulas.FriendBoost(#list)
	state.List = list
	profile.Passes.Friends = state
	DataService.Mark(profile, "Passes")
end

local function areFriends(a: Player, b: Player): boolean
	for try = 1, TRIES do
		local ok, result = pcall(function()
			return a:IsFriendsWithAsync(b.UserId)
		end)
		if ok then
			return result
		elseif try < TRIES then
			task.wait(try * 2)
		end
	end
	return false
end

local function check(a: Profile, b: Profile)
	if not areFriends(a.Player, b.Player) then
		return
	end
	-- die Abfrage dauert: vielleicht ist inzwischen jemand gegangen oder schon eingetragen
	local mine, theirs = friends[a], friends[b]
	if not mine or not theirs or mine[b] then
		return
	end
	mine[b], theirs[a] = true, true
	for _, pair in { { a, b }, { b, a } } do
		refresh(pair[1])
		Remotes.Notify(pair[1].Player, `{pair[2].Player.DisplayName} spielt mit dir: Freunde-Bonus!`, "Success")
	end
end

function FriendService.Start()
	DataService.OnLoaded(function(profile)
		friends[profile] = {}
		refresh(profile)
		table.insert(profile.OnRelease, function()
			local mine = friends[profile]
			friends[profile] = nil
			for friend in mine do
				if friends[friend] then
					friends[friend][profile] = nil
					refresh(friend)
				end
			end
		end)
		for other in friends do
			if other ~= profile then
				task.spawn(check, profile, other)
			end
		end
	end)
end

return FriendService
