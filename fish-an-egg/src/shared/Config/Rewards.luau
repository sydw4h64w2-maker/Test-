--!strict
-- Money = max(Min, Einkommen * Seconds). Strength = Anteil der aktuellen Kraft (mind. Min). Egg = Ei-Id.
export type Reward = { Kind: string, Min: number?, Seconds: number?, Percent: number?, Egg: string?, Icon: string, Label: string }

local Rewards: { Playtime: { { Minutes: number, Reward: Reward } }, Daily: { Reward } } = {
	Playtime = {
		{ Minutes = 2, Reward = { Kind = "Money", Min = 100, Seconds = 60, Icon = "💵", Label = "Geld" } },
		{ Minutes = 5, Reward = { Kind = "Strength", Min = 250, Percent = 0.1, Icon = "💪", Label = "+10 % Kraft" } },
		{ Minutes = 10, Reward = { Kind = "Money", Min = 500, Seconds = 180, Icon = "💰", Label = "Geldsack" } },
		{ Minutes = 20, Reward = { Kind = "Egg", Egg = "MeadowRareEgg", Icon = "🥚", Label = "Gold-Wiesen-Ei" } },
		{ Minutes = 35, Reward = { Kind = "Money", Min = 2_500, Seconds = 420, Icon = "💰", Label = "Großer Geldsack" } },
		{ Minutes = 60, Reward = { Kind = "Egg", Egg = "SakuraRareEgg", Icon = "🥚", Label = "Gold-Blüten-Ei" } },
	},
	Daily = {
		{ Kind = "Money", Min = 200, Seconds = 120, Icon = "💵", Label = "Geld" },
		{ Kind = "Strength", Min = 500, Percent = 0.1, Icon = "💪", Label = "+10 % Kraft" },
		{ Kind = "Egg", Egg = "MeadowRareEgg", Icon = "🥚", Label = "Gold-Wiesen-Ei" },
		{ Kind = "Money", Min = 2_000, Seconds = 600, Icon = "💰", Label = "Geldsack" },
		{ Kind = "Strength", Min = 2_500, Percent = 0.25, Icon = "💪", Label = "+25 % Kraft" },
		{ Kind = "Egg", Egg = "SakuraRareEgg", Icon = "🥚", Label = "Gold-Blüten-Ei" },
		{ Kind = "Egg", Egg = "SnowRareEgg", Icon = "🌟", Label = "Gold-Frost-Ei" },
	},
}

return Rewards
