--!strict
-- Robux-Shop. Id = 0 bedeutet "noch nicht eingerichtet" und wird als "Bald" angezeigt.
-- IDs bekommst du im Creator Dashboard unter Monetization > Passes / Developer Products.
export type Item = { Key: string, Id: number, Name: string, Text: string, Icon: string }

-- Die eine besondere Angel im Shop (Form und Kraft: Config/ShopRod.luau)
export type ShopRod = Item & { Rod: string }
-- Eier als Developer Products. Jeder Kauf legt Count Eier in den Rucksack.
export type EggPack = Item & { Egg: string, Count: number }

local Store: { ShopRod: ShopRod, EggPacks: { EggPack }, Passes: { Item }, Products: { { Key: string, Id: number, Name: string, Text: string, Icon: string, Seconds: number, Min: number } } } = {
	ShopRod = { Key = "ShopRod", Id = 0, Rod = "Chronos", Name = "Zeitwandler", Text = "1,5x stärker als deine beste Angel", Icon = "" },
	EggPacks = {
		{ Key = "Pirate1", Id = 0, Name = "1 Ei", Text = "", Icon = "", Egg = "PirateEgg", Count = 1 },
		{ Key = "Pirate3", Id = 0, Name = "3 Eier", Text = "", Icon = "", Egg = "PirateEgg", Count = 3 },
		{ Key = "Pirate10", Id = 0, Name = "10 Eier", Text = "", Icon = "", Egg = "PirateEgg", Count = 10 },
	},
	Passes = {
		{ Key = "DoubleMoney", Id = 0, Name = "2x Geld", Text = "Für immer doppeltes Geld", Icon = "💸" },
		{ Key = "DoubleStrength", Id = 0, Name = "2x Kraft", Text = "Für immer doppelte Kraft", Icon = "🏋️" },
	},
	Products = {
		{ Key = "CashSmall", Id = 0, Name = "Geldsack", Text = "30 Minuten Einkommen", Icon = "💰", Seconds = 1_800, Min = 2_500 },
		{ Key = "CashBig", Id = 0, Name = "Schatztruhe", Text = "4 Stunden Einkommen", Icon = "👑", Seconds = 14_400, Min = 25_000 },
	},
}

-- Inhalt der Shop-Seiten. Alles hier ist austauschbar:
--   Kind/Id: "Icon" (Builders/IconShapes), "Egg", "Pet" oder "Rod"; Item: der Robux-Artikel (Id = 0 zeigt "Bald")
--   Limited.Egg: dieses Ei samt Pets und Chancen steht auf der grossen Karte
local rgb = Color3.fromRGB
local function soon(name: string): Item
	return { Key = "Soon", Id = 0, Name = name, Text = "", Icon = "" }
end

local Shop = {
	Banner = {
		{ Badge = "TOP-ANGEBOT", Title = "Glücks-Eier!", Text = "Bunter, glänzender, seltener", Kind = "Icon", Id = "LuckyEggs", Tab = "Eier", Pass = false, Item = soon("Glücks-Eier"),
			Colors = { rgb(56, 140, 255), rgb(140, 60, 255), rgb(236, 50, 255), rgb(255, 60, 196) } },
		{ Badge = "NUR IM SHOP", Title = "Zeitwandler!", Text = "Die gibt es an keinem Stand", Kind = "Rod", Id = "Chronos", Tab = "Pässe", Pass = true, Item = Store.ShopRod :: Item,
			Colors = { rgb(20, 200, 130), rgb(36, 236, 130), rgb(60, 255, 150) } },
		{ Badge = "FÜR IMMER", Title = "2x Geld!", Text = "Deine Pets verdienen doppelt", Kind = "Icon", Id = "Money", Tab = "Pässe", Pass = true, Item = Store.Passes[1],
			Colors = { rgb(150, 60, 255), rgb(90, 40, 255), rgb(50, 60, 240) } },
	},
	Side = {
		{ Title = "Piraten-Ei", Text = "5 eigene Pets", Kind = "Egg", Id = "PirateEgg", Pass = false, Item = Store.EggPacks[1] :: Item, TextColor = rgb(255, 255, 255), Ribbon = nil :: string?,
			Colors = { rgb(255, 232, 60), rgb(255, 206, 30) } },
		{ Title = "2x Kraft!", Text = "Doppelt so stark trainieren", Kind = "Icon", Id = "Strength", Pass = true, Item = Store.Passes[2], TextColor = rgb(80, 240, 250), Ribbon = "NEU!" :: string?,
			Colors = { rgb(70, 30, 190), rgb(50, 20, 140) } },
	},
	Limited = {
		Egg = "PirateEgg", Text = "Diese Pets gibt es nur aus diesem Ei", Offers = Store.EggPacks,
	},
	Eggs = {
		{ Key = "Soon", Id = 0, Name = "Glücks-Eier", Text = "Bunter, glänzender, seltener", Icon = "", Kind = "Icon", Picture = "LuckyEggs" },
	},
}

return { ShopRod = Store.ShopRod, EggPacks = Store.EggPacks, Passes = Store.Passes, Products = Store.Products, Shop = Shop }
