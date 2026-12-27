--!strict
-- Grössen der Pets. Beim Schlüpfen wird die Grösse getrennt vom Pet ausgelost: Chance = Pet-Chance mal Grössen-Chance.
-- Scale = Modellgrösse, Income = Geld-Multiplikator, OneIn = "1 zu X" (ohne OneIn: alles, was übrig bleibt).
export type Size = { Id: string, Name: string, Order: number, OneIn: number?, Weight: number?, Scale: number, Income: number, Color: Color3 }

local rgb = Color3.fromRGB

local List: { Size } = {
	{ Id = "Normal", Name = "", Order = 1, Weight = 1, Scale = 1, Income = 1, Color = rgb(255, 255, 255) },
	{ Id = "Big", Name = "GROSS", Order = 2, OneIn = 10, Scale = 1.25, Income = 2, Color = rgb(120, 235, 90) },
	{ Id = "Huge", Name = "HUGE", Order = 3, OneIn = 100, Scale = 1.6, Income = 6, Color = rgb(60, 180, 255) },
	{ Id = "Mega", Name = "MEGA", Order = 4, OneIn = 1_500, Scale = 2, Income = 25, Color = rgb(255, 70, 220) },
	{ Id = "Giga", Name = "GIGA", Order = 5, OneIn = 40_000, Scale = 2.4, Income = 150, Color = rgb(255, 130, 30) },
	{ Id = "Titan", Name = "TITAN", Order = 6, OneIn = 1_000_000, Scale = 2.9, Income = 1_500, Color = rgb(255, 40, 60) },
}

local ById: { [string]: Size } = {}
for _, size in List do
	ById[size.Id] = size
end

return { List = List, ById = ById }
