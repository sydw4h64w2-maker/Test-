--!strict
-- Trainings-Teiche neben dem Gehege. Hier wird geangelt, um Kraft zu bekommen; das kostet nichts.
-- Catches = so viele Fänge schalten den Teich frei, Strength = Kraft pro Fang (mal Angel, Rebirth und Bewertung).
-- Das Aussehen steht unter derselben Id in Builders/PondShapes.luau.
export type Pond = {
	Id: string, Name: string, Icon: string,
	Catches: number, Strength: number,
	Water: Color3, -- Spritzer und Farbe der Trainingsfische
	Wood: Color3, Board: Color3, -- Schild: Rahmen und Fläche
}

local rgb = Color3.fromRGB

local Ponds: { Pond } = {
	{ Id = "Puddle", Name = "Regenpfütze", Icon = "🌧️", Catches = 0, Strength = 5, Water = rgb(92, 164, 214), Wood = rgb(120, 82, 50), Board = rgb(150, 112, 74) },
	{ Id = "Tub", Name = "Waschzuber", Icon = "🧼", Catches = 5, Strength = 8, Water = rgb(96, 196, 240), Wood = rgb(134, 82, 40), Board = rgb(206, 150, 90) },
	{ Id = "Lily", Name = "Seerosenteich", Icon = "🐸", Catches = 15, Strength = 13, Water = rgb(48, 160, 190), Wood = rgb(110, 116, 130), Board = rgb(70, 160, 80) },
	{ Id = "Well", Name = "Wunschbrunnen", Icon = "🪙", Catches = 30, Strength = 20, Water = rgb(40, 130, 220), Wood = rgb(110, 66, 40), Board = rgb(196, 70, 54) },
	{ Id = "Bath", Name = "Riesenbadewanne", Icon = "🛁", Catches = 55, Strength = 32, Water = rgb(120, 214, 250), Wood = rgb(255, 200, 70), Board = rgb(120, 190, 235) },
	{ Id = "Koi", Name = "Koi-Garten", Icon = "🎏", Catches = 90, Strength = 50, Water = rgb(40, 170, 190), Wood = rgb(60, 44, 50), Board = rgb(214, 48, 46) },
	{ Id = "Oasis", Name = "Wüstenoase", Icon = "🌴", Catches = 140, Strength = 80, Water = rgb(40, 200, 205), Wood = rgb(180, 120, 60), Board = rgb(236, 190, 104) },
	{ Id = "Pool", Name = "Planschbecken", Icon = "🏖️", Catches = 210, Strength = 125, Water = rgb(70, 205, 255), Wood = rgb(250, 250, 255), Board = rgb(255, 92, 110) },
	{ Id = "Wreck", Name = "Piratenwrack", Icon = "🏴‍☠️", Catches = 300, Strength = 200, Water = rgb(30, 126, 170), Wood = rgb(84, 52, 34), Board = rgb(44, 40, 52) },
	{ Id = "Choco", Name = "Schokobrunnen", Icon = "🍩", Catches = 420, Strength = 310, Water = rgb(120, 66, 36), Wood = rgb(110, 60, 34), Board = rgb(255, 130, 186) },
	{ Id = "Heart", Name = "Herzteich", Icon = "💖", Catches = 570, Strength = 480, Water = rgb(255, 126, 180), Wood = rgb(250, 250, 255), Board = rgb(236, 60, 110) },
	{ Id = "Ice", Name = "Eisloch", Icon = "🐧", Catches = 750, Strength = 750, Water = rgb(60, 150, 230), Wood = rgb(150, 215, 255), Board = rgb(50, 120, 210) },
	{ Id = "Shell", Name = "Riesenmuschel", Icon = "🐚", Catches = 970, Strength = 1_150, Water = rgb(60, 215, 215), Wood = rgb(255, 214, 190), Board = rgb(255, 140, 150) },
	{ Id = "Cauldron", Name = "Hexenkessel", Icon = "🧙", Catches = 1_230, Strength = 1_800, Water = rgb(110, 255, 60), Wood = rgb(50, 44, 58), Board = rgb(110, 50, 170) },
	{ Id = "Volcano", Name = "Vulkankrater", Icon = "🌋", Catches = 1_550, Strength = 2_800, Water = rgb(255, 120, 24), Wood = rgb(58, 46, 54), Board = rgb(190, 50, 20) },
	{ Id = "Marble", Name = "Götterbrunnen", Icon = "🔱", Catches = 1_950, Strength = 4_300, Water = rgb(60, 170, 250), Wood = rgb(255, 200, 70), Board = rgb(60, 110, 200) },
	{ Id = "Geode", Name = "Kristallgrotte", Icon = "💎", Catches = 2_450, Strength = 6_700, Water = rgb(150, 90, 255), Wood = rgb(92, 84, 112), Board = rgb(130, 70, 220) },
	{ Id = "Dragon", Name = "Drachenquelle", Icon = "🐉", Catches = 3_100, Strength = 10_500, Water = rgb(40, 226, 190), Wood = rgb(255, 196, 60), Board = rgb(26, 120, 90) },
	{ Id = "Sky", Name = "Regenbogenteich", Icon = "🌈", Catches = 4_000, Strength = 16_500, Water = rgb(130, 214, 255), Wood = rgb(255, 214, 90), Board = rgb(110, 180, 255) },
	{ Id = "Galaxy", Name = "Sternenstrudel", Icon = "🌌", Catches = 5_200, Strength = 26_000, Water = rgb(170, 70, 255), Wood = rgb(60, 235, 215), Board = rgb(36, 26, 92) },
}

return Ponds
