--!strict
-- Trainings-Teiche neben dem Gehege. Wer dort steht, angelt von selbst und bekommt jede Sekunde Kraft; ausgebaut wird mit Geld am Schild neben dem Teich.
-- Price = Kosten dieser Stufe, Strength = Kraft pro Sekunde mit der Holz-Angel (mal Angel und Rebirth).
-- Das Aussehen steht unter derselben Id in Builders/PondShapes.luau (Becken) und Builders/PondGuardians.luau (Figur dahinter).
export type Pond = {
	Id: string, Name: string, Icon: string,
	Price: number, Strength: number,
	Water: Color3, -- Spritzer und Farbe der Trainingsfische
	Wood: Color3, Board: Color3, -- Schild: Rahmen und Fläche
}

local rgb = Color3.fromRGB

local Ponds: { Pond } = {
	{ Id = "Puddle", Name = "Regenpfütze", Icon = "🌧️", Price = 0, Strength = 20, Water = rgb(92, 164, 214), Wood = rgb(120, 82, 50), Board = rgb(150, 112, 74) },
	{ Id = "Tub", Name = "Waschzuber", Icon = "🧼", Price = 650, Strength = 32, Water = rgb(96, 196, 240), Wood = rgb(134, 82, 40), Board = rgb(206, 150, 90) },
	{ Id = "Lily", Name = "Seerosenteich", Icon = "🐸", Price = 3_000, Strength = 52, Water = rgb(48, 160, 190), Wood = rgb(110, 116, 130), Board = rgb(70, 160, 80) },
	{ Id = "Well", Name = "Wunschbrunnen", Icon = "🪙", Price = 14_000, Strength = 80, Water = rgb(40, 130, 220), Wood = rgb(110, 66, 40), Board = rgb(196, 70, 54) },
	{ Id = "Bath", Name = "Riesenbadewanne", Icon = "🛁", Price = 65_000, Strength = 128, Water = rgb(120, 214, 250), Wood = rgb(255, 200, 70), Board = rgb(120, 190, 235) },
	{ Id = "Koi", Name = "Koi-Garten", Icon = "🎏", Price = 300_000, Strength = 200, Water = rgb(40, 170, 190), Wood = rgb(60, 44, 50), Board = rgb(214, 48, 46) },
	{ Id = "Oasis", Name = "Wüstenoase", Icon = "🌴", Price = 1_500_000, Strength = 320, Water = rgb(40, 200, 205), Wood = rgb(180, 120, 60), Board = rgb(236, 190, 104) },
	{ Id = "Pool", Name = "Planschbecken", Icon = "🏖️", Price = 6_500_000, Strength = 500, Water = rgb(70, 205, 255), Wood = rgb(250, 250, 255), Board = rgb(255, 92, 110) },
	{ Id = "Wreck", Name = "Piratenwrack", Icon = "🏴‍☠️", Price = 30_000_000, Strength = 800, Water = rgb(30, 126, 170), Wood = rgb(84, 52, 34), Board = rgb(44, 40, 52) },
	{ Id = "Choco", Name = "Schokobrunnen", Icon = "🍩", Price = 150_000_000, Strength = 1_240, Water = rgb(120, 66, 36), Wood = rgb(110, 60, 34), Board = rgb(255, 130, 186) },
	{ Id = "Heart", Name = "Herzteich", Icon = "💖", Price = 750_000_000, Strength = 1_920, Water = rgb(255, 126, 180), Wood = rgb(250, 250, 255), Board = rgb(236, 60, 110) },
	{ Id = "Ice", Name = "Eisloch", Icon = "🐧", Price = 3_500_000_000, Strength = 3_000, Water = rgb(60, 150, 230), Wood = rgb(150, 215, 255), Board = rgb(50, 120, 210) },
	{ Id = "Shell", Name = "Riesenmuschel", Icon = "🐚", Price = 16_000_000_000, Strength = 4_600, Water = rgb(60, 215, 215), Wood = rgb(255, 214, 190), Board = rgb(255, 140, 150) },
	{ Id = "Cauldron", Name = "Hexenkessel", Icon = "🧙", Price = 75_000_000_000, Strength = 7_200, Water = rgb(110, 255, 60), Wood = rgb(50, 44, 58), Board = rgb(110, 50, 170) },
	{ Id = "Volcano", Name = "Vulkankrater", Icon = "🌋", Price = 350_000_000_000, Strength = 11_200, Water = rgb(255, 120, 24), Wood = rgb(58, 46, 54), Board = rgb(190, 50, 20) },
	{ Id = "Marble", Name = "Götterbrunnen", Icon = "🔱", Price = 1_700_000_000_000, Strength = 17_200, Water = rgb(60, 170, 250), Wood = rgb(255, 200, 70), Board = rgb(60, 110, 200) },
	{ Id = "Geode", Name = "Kristallgrotte", Icon = "💎", Price = 8_000_000_000_000, Strength = 26_800, Water = rgb(150, 90, 255), Wood = rgb(92, 84, 112), Board = rgb(130, 70, 220) },
	{ Id = "Dragon", Name = "Drachenquelle", Icon = "🐉", Price = 40_000_000_000_000, Strength = 42_000, Water = rgb(40, 226, 190), Wood = rgb(255, 196, 60), Board = rgb(26, 120, 90) },
	{ Id = "Sky", Name = "Regenbogenteich", Icon = "🌈", Price = 190_000_000_000_000, Strength = 66_000, Water = rgb(130, 214, 255), Wood = rgb(255, 214, 90), Board = rgb(110, 180, 255) },
	{ Id = "Galaxy", Name = "Sternenstrudel", Icon = "🌌", Price = 850_000_000_000_000, Strength = 104_000, Water = rgb(170, 70, 255), Wood = rgb(60, 235, 215), Board = rgb(36, 26, 92) },
}

return Ponds
