--!strict
-- Gehege-Stufen. Slots = Pet-Plätze, Nests = gleichzeitig brütende Eier.
-- Size = Kantenlänge in Studs (höchstens 60, sonst berührt es den Teich daneben), Columns = Pets nebeneinander.
-- Das Aussehen steht unter derselben Id in Builders/PenShapes.luau.
export type Level = {
	Id: string, Name: string, Icon: string,
	Price: number, Slots: number, Nests: number, Boost: number,
	Size: number, Columns: number,
	Wood: Color3, Board: Color3, -- Schilder: Rahmen und Fläche
}

local rgb = Color3.fromRGB

local Levels: { Level } = {
	{ Id = "Farm", Name = "Bauernhof", Icon = "🌾", Price = 0, Slots = 4, Nests = 2, Boost = 1, Size = 36, Columns = 2, Wood = rgb(134, 82, 40), Board = rgb(248, 226, 176) },
	{ Id = "Garden", Name = "Blumengarten", Icon = "🌷", Price = 1_000, Slots = 6, Nests = 3, Boost = 1.15, Size = 38, Columns = 3, Wood = rgb(245, 245, 250), Board = rgb(255, 214, 232) },
	{ Id = "Pirate", Name = "Piratenbucht", Icon = "🏴‍☠️", Price = 15_000, Slots = 8, Nests = 3, Boost = 1.35, Size = 40, Columns = 4, Wood = rgb(96, 60, 38), Board = rgb(226, 190, 128) },
	{ Id = "Circus", Name = "Zirkus", Icon = "🎪", Price = 200_000, Slots = 10, Nests = 4, Boost = 1.6, Size = 43, Columns = 5, Wood = rgb(255, 196, 50), Board = rgb(214, 40, 56) },
	{ Id = "Castle", Name = "Ritterburg", Icon = "🏰", Price = 3_000_000, Slots = 12, Nests = 5, Boost = 1.9, Size = 46, Columns = 4, Wood = rgb(92, 98, 116), Board = rgb(46, 88, 190) },
	{ Id = "Temple", Name = "Dschungeltempel", Icon = "🗿", Price = 60_000_000, Slots = 15, Nests = 6, Boost = 2.3, Size = 49, Columns = 5, Wood = rgb(84, 104, 74), Board = rgb(52, 120, 70) },
	{ Id = "Ice", Name = "Eispalast", Icon = "❄️", Price = 1_200_000_000, Slots = 18, Nests = 7, Boost = 2.8, Size = 52, Columns = 6, Wood = rgb(150, 215, 255), Board = rgb(40, 110, 200) },
	{ Id = "Dragon", Name = "Drachenschmiede", Icon = "🐲", Price = 25_000_000_000, Slots = 20, Nests = 8, Boost = 3.4, Size = 55, Columns = 5, Wood = rgb(62, 50, 62), Board = rgb(150, 34, 24) },
	{ Id = "Sky", Name = "Himmelstempel", Icon = "☁️", Price = 500_000_000_000, Slots = 24, Nests = 9, Boost = 4.2, Size = 58, Columns = 6, Wood = rgb(255, 200, 70), Board = rgb(110, 180, 255) },
	{ Id = "Galaxy", Name = "Galaxie-Station", Icon = "🚀", Price = 10_000_000_000_000, Slots = 28, Nests = 10, Boost = 5.5, Size = 60, Columns = 7, Wood = rgb(60, 235, 215), Board = rgb(36, 26, 92) },
}

return Levels
