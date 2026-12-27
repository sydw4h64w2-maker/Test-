--!strict
-- Dauerhafte Boni für entdeckte Pets, in jeder Welt dieselben Stufen. Die Boni aller Welten werden zusammengezählt.
-- Need = so viele verschiedene Pets der Welt, Bonus als Anteil (0.05 = +5 %). Möglich: Money, Strength, Luck.
export type Step = { Need: number, Bonus: { [string]: number }, Text: string }

local Steps: { Step } = {
	{ Need = 3, Bonus = { Money = 0.05 }, Text = "+5 % Geld" },
	{ Need = 4, Bonus = { Strength = 0.05 }, Text = "+5 % Kraft" },
	{ Need = 5, Bonus = { Luck = 0.05 }, Text = "+5 % Glück" },
	{ Need = 6, Bonus = { Money = 0.2, Strength = 0.2 }, Text = "+20 % Geld & Kraft" },
}

return Steps
