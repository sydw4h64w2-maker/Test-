--!strict
-- Admin-Panel. Admin ist automatisch, wem das Spiel gehört (bei Gruppen: wem die Gruppe gehört), und in Studio jeder Tester.
-- Weitere Admins hier mit ihrer UserId eintragen, zum Beispiel: UserIds = { 1234567, 7654321 }.
export type Title = { Name: string, Icon: string, Color: Color3, Fade: Color3 }
local rgb = Color3.fromRGB

-- Titel über dem Kopf und im Chat, von oben (Color) nach unten (Fade) gefärbt. Neue Zeile = neuer Titel.
local Titles: { Title } = {
	{ Name = "OG", Icon = "🔥", Color = rgb(255, 170, 50), Fade = rgb(255, 60, 40) },
	{ Name = "VIP", Icon = "👑", Color = rgb(255, 236, 110), Fade = rgb(255, 170, 20) },
	{ Name = "STREAMER", Icon = "🎥", Color = rgb(200, 130, 255), Fade = rgb(120, 60, 255) },
	{ Name = "LEGENDE", Icon = "⚡", Color = rgb(120, 255, 235), Fade = rgb(20, 150, 255) },
	{ Name = "MILLIONÄR", Icon = "💰", Color = rgb(190, 255, 110), Fade = rgb(40, 190, 70) },
	{ Name = "GLÜCKSPILZ", Icon = "🍀", Color = rgb(255, 150, 215), Fade = rgb(255, 60, 150) },
	{ Name = "ADMIN", Icon = "🛡️", Color = rgb(255, 120, 130), Fade = rgb(230, 30, 60) },
	{ Name = "KÖNIG", Icon = "🏰", Color = rgb(225, 165, 255), Fade = rgb(160, 60, 220) },
	{ Name = "PRO", Icon = "🎯", Color = rgb(130, 220, 255), Fade = rgb(40, 130, 255) },
}

-- Aussehen eines Titels; selbst geschriebene bekommen Sterne und Silber
local function titleOf(name: string): Title
	for _, title in Titles do
		if title.Name == name then
			return title
		end
	end
	return { Name = name, Icon = "⭐", Color = rgb(255, 255, 255), Fade = rgb(170, 190, 225) }
end

return {
	UserIds = {} :: { number },
	Key = Enum.KeyCode.P, -- öffnet das Panel am PC

	MaxGift = 50, -- so viele Eier oder Pets auf einmal
	Factors = { 2, 5, 10, 100 },
	Minutes = { 5, 15, 60 },
	-- Gelten für alle auf diesem Server. Die Werte rechnet Formulas.Event ein.
	Events = {
		{ Id = "Money", Name = "Geld", Icon = "Money", Color = Color3.fromRGB(110, 214, 60) },
		{ Id = "Strength", Name = "Kraft", Icon = "Strength", Color = Color3.fromRGB(255, 170, 40) },
		{ Id = "Luck", Name = "Glück", Icon = "Star", Color = Color3.fromRGB(168, 84, 255) },
		{ Id = "Hatch", Name = "Brüten", Icon = "Eggs", Color = Color3.fromRGB(255, 78, 176) },
	},
	Rain = { Eggs = 30, Seconds = 60, Fall = 2.2, Height = 90, Reach = 6 }, -- Eier-Regen auf dem Weg
	Times = { { Name = "Morgen", Clock = 7 }, { Name = "Mittag", Clock = 14 }, { Name = "Abend", Clock = 17.8 }, { Name = "Nacht", Clock = 0 } },
	Weather = { { Name = "Normal", Id = "" }, { Name = "Regen", Id = "Rain" }, { Name = "Schnee", Id = "Snow" }, { Name = "Goldstaub", Id = "Gold" } },
	Scales = { { Name = "Mini", Scale = 0.4 }, { Name = "Normal", Scale = 1 }, { Name = "Gross", Scale = 2 }, { Name = "Riesig", Scale = 4 }, { Name = "TITAN", Scale = 7 } },
	Titles = Titles,
	TitleOf = titleOf,
	MaxTitle = 16, -- Zeichen eines selbst geschriebenen Titels
	Speeds = { { Name = "Schnecke", Factor = 0.3 }, { Name = "Normal", Factor = 1 }, { Name = "2x", Factor = 2 }, { Name = "4x", Factor = 4 }, { Name = "8x", Factor = 8 } },
	MoneyDrop = { Seconds = 30, Min = 500 }, -- ein Geldpaket aus dem Geld-Regen: so viele Sekunden Einkommen
	MoonGravity = 45,
}
