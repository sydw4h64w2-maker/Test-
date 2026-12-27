--!strict
-- Bestenlisten am Tor hinter dem Startplatz. Die ersten drei jeder Tafel tragen einen Tag über dem Kopf und im Chat.
export type Rank = { Id: string, Title: string, Tag: string, Icon: string, Shape: string, Color: Color3, At: Vector3 }
local rgb = Color3.fromRGB

-- Shape = Symbol auf der Tafel (Builders/IconShapes), At = Mitte der Tafel. Gezählt wird in server/RankService.luau.
local List: { Rank } = {
	{ Id = "Strength", Title = "MEISTE KRAFT", Tag = "KRAFT", Icon = "💪", Shape = "Strength", Color = rgb(240, 66, 80), At = Vector3.new(-16.4, 8.4, -33.4) },
	{ Id = "Money", Title = "MEISTES GELD", Tag = "GELD", Icon = "💰", Shape = "Money", Color = rgb(74, 196, 62), At = Vector3.new(0, 18.4, -33.4) },
	{ Id = "Distance", Title = "WEITESTER WURF", Tag = "WURF", Icon = "🎣", Shape = "Fish", Color = rgb(44, 150, 246), At = Vector3.new(16.4, 8.4, -33.4) },
}

return {
	List = List,
	Size = Vector2.new(13, 13), -- Tafel in Studs
	Rows = 10,
	-- Gold, Silber, Bronze
	Medals = {
		{ Color = rgb(255, 238, 110), Fade = rgb(255, 160, 10) },
		{ Color = rgb(245, 250, 255), Fade = rgb(140, 164, 200) },
		{ Color = rgb(255, 190, 130), Fade = rgb(190, 96, 40) },
	},
	ShowAdmins = false, -- Admins stehen nicht auf den Tafeln und bekommen keinen Tag (nur beim Testen in Studio sieht man sie)
	RefreshSeconds = 60, -- Abgleich mit allen Servern
	LocalSeconds = 3, -- Werte der Spieler auf diesem Server
}
