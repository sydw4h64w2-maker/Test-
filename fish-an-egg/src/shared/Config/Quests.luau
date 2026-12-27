--!strict
-- Tägliche Aufgaben. Jeden Tag (Mitternacht Weltzeit) werden für jeden Spieler PerDay verschiedene ausgewürfelt.
-- Event = was server/QuestLog.luau zählt, Goals = mögliche Ziele (leer: aus der Kraft berechnet), Text: {n} wird zum Ziel.
-- Reward wie in Rewards.luau: Money = mindestens Min oder Einkommen für Seconds, Strength = mindestens Min oder Anteil der Kraft.
export type Quest = {
	Id: string, Event: string, Text: string, Goals: { number }, Thumb: { string }, Color: Color3,
	MinHatched: number?, -- erst ab so vielen geschlüpften Pets
	Reward: { Kind: string, Min: number, Seconds: number?, Percent: number?, Icon: string },
}
local rgb = Color3.fromRGB

local List: { Quest } = {
	{ Id = "Catch", Event = "Catch", Text = "Angle {n} Eier", Goals = { 10, 15, 20 }, Thumb = { "Icon", "Fish" }, Color = rgb(44, 150, 246), Reward = { Kind = "Money", Min = 300, Seconds = 240, Icon = "💵" } },
	{ Id = "Gold", Event = "Gold", Text = "Angle {n} Gold-Eier", Goals = { 2, 3 }, Thumb = { "Egg", "MeadowRareEgg" }, Color = rgb(255, 178, 30), Reward = { Kind = "Money", Min = 600, Seconds = 420, Icon = "💰" } },
	{ Id = "Hatch", Event = "Hatch", Text = "Lass {n} Eier schlüpfen", Goals = { 5, 8, 12 }, Thumb = { "Pet", "Penguin" }, Color = rgb(255, 132, 40), Reward = { Kind = "Money", Min = 400, Seconds = 300, Icon = "💵" } },
	{ Id = "Distance", Event = "Distance", Text = "Wirf {n} Meter weit", Goals = {}, Thumb = { "Rod", "Bamboo" }, Color = rgb(40, 190, 190), Reward = { Kind = "Strength", Min = 300, Percent = 0.08, Icon = "💪" } },
	{ Id = "Perfect", Event = "Perfect", Text = "Schaffe {n} goldene Würfe", Goals = { 3, 5, 8 }, Thumb = { "Icon", "Star" }, Color = rgb(150, 84, 240), Reward = { Kind = "Strength", Min = 300, Percent = 0.08, Icon = "💪" } },
	{ Id = "Train", Event = "Train", Text = "Fange {n} Fische am Teich", Goals = { 20, 30, 50 }, Thumb = { "Icon", "Strength" }, Color = rgb(240, 66, 80), Reward = { Kind = "Strength", Min = 400, Percent = 0.1, Icon = "💪" } },
	{ Id = "Sell", Event = "Sell", Text = "Verkaufe {n} Eier oder Pets", Goals = { 8, 12, 20 }, Thumb = { "Icon", "Sell" }, Color = rgb(74, 196, 62), Reward = { Kind = "Money", Min = 300, Seconds = 240, Icon = "💵" } },
	{ Id = "Fuse", Event = "Fuse", Text = "Verschmelze Pets im Reaktor", Goals = { 1 }, Thumb = { "Icon", "Store" }, Color = rgb(255, 90, 170), MinHatched = 20, Reward = { Kind = "Money", Min = 1_500, Seconds = 600, Icon = "💰" } },
}

local ById: { [string]: Quest } = {}
for _, quest in List do
	ById[quest.Id] = quest
end

return {
	List = List,
	ById = ById,
	PerDay = 4,
	Reach = 0.9, -- Ziel beim Weitwurf: Anteil der Weite eines goldenen Wurfs
	-- Wer alle schafft, bekommt dazu das Gold-Ei der weitesten Zone, die man am Morgen erreicht hat
}
