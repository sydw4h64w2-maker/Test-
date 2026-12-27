--!strict
-- Freunde-Bonus: gilt, solange Roblox-Freunde auf demselben Server spielen.
return {
	Max = 5, -- mehr Freunde bringen keinen weiteren Bonus
	Bonus = { Money = 0.1, Luck = 0.05 } :: { [string]: number }, -- je Freund (0.1 = +10 %)
}
