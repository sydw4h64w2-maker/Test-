--!strict
-- Robux-Shop. Id = 0 bedeutet "noch nicht eingerichtet" und wird als "Bald" angezeigt.
-- IDs bekommst du im Creator Dashboard unter Monetization > Passes / Developer Products.
export type Item = { Key: string, Id: number, Name: string, Text: string, Icon: string }

local Store: { Passes: { Item }, Products: { { Key: string, Id: number, Name: string, Text: string, Icon: string, Seconds: number, Min: number } } } = {
	Passes = {
		{ Key = "DoubleMoney", Id = 0, Name = "2x Geld", Text = "Verdoppelt dein Einkommen dauerhaft", Icon = "💸" },
		{ Key = "DoubleStrength", Id = 0, Name = "2x Kraft", Text = "Verdoppelt jeden Trainingsgewinn", Icon = "🏋️" },
	},
	Products = {
		{ Key = "CashSmall", Id = 0, Name = "Geldsack", Text = "30 Minuten Einkommen", Icon = "💰", Seconds = 1_800, Min = 2_500 },
		{ Key = "CashBig", Id = 0, Name = "Schatztruhe", Text = "4 Stunden Einkommen", Icon = "👑", Seconds = 14_400, Min = 25_000 },
	},
}

return Store
