--!strict
-- Pets und Eier ohne eigene Welt im See. IncomeBase ist ihr Grundwert wie bei den Welten in Config/Zones.luau.
-- Paid = für Robux gekaufte Zufallsware: nie am Markt, nie bei "Alles verkaufen", Tausch nur, wo Roblox es erlaubt.
local Extra: { [string]: { Name: string, IncomeBase: number, From: string, Paid: boolean? } } = {
	Boss = { Name = "Boss", IncomeBase = 35, From = "Boss-Kampf" }, -- dazu kommt ihr Gehege-Bonus (Config/Boss.luau)
	Pirate = { Name = "Piraten", IncomeBase = 550, From = "Nur im Shop", Paid = true }, -- nur aus dem Piraten-Ei im Shop
	Lucky = { Name = "Glück", IncomeBase = 2_000, From = "Nur im Shop", Paid = true }, -- nur aus dem Glücks-Ei im Shop
}

return Extra
