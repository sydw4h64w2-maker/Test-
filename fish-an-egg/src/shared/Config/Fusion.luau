--!strict
-- Pets verschmelzen am Fusions-Reaktor: `Need` gleiche Pets (gleiche Art, gleiche Grösse) werden zu einem der nächsten Stufe.
-- Income = Geld-Multiplikator gegenüber dem normalen Pet.
export type Grade = { Id: string, Name: string, Order: number, Income: number, Color: Color3 }

local rgb = Color3.fromRGB

local List: { Grade } = {
	{ Id = "Normal", Name = "", Order = 1, Income = 1, Color = rgb(255, 255, 255) },
	{ Id = "Gold", Name = "GOLD", Order = 2, Income = 6, Color = rgb(255, 200, 40) },
	{ Id = "Rainbow", Name = "REGENBOGEN", Order = 3, Income = 40, Color = rgb(255, 96, 214) },
}

local ById: { [string]: Grade } = {}
for _, grade in List do
	ById[grade.Id] = grade
end

return {
	Need = 5,
	Range = 26, -- so nah muss man am Gerät stehen (Studs)
	List = List,
	ById = ById,
	-- Ablauf der Animation in Sekunden: Kapseln füllen, aufladen, Ergebnis zeigen
	Show = { Load = 1.7, Charge = 2.6, Hold = 3 },
}
