--!strict
-- Admin-Panel. Admin ist automatisch, wem das Spiel gehört (bei Gruppen: wem die Gruppe gehört), und in Studio jeder Tester.
-- Weitere Admins hier mit ihrer UserId eintragen, zum Beispiel: UserIds = { 1234567, 7654321 }.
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
	MoonGravity = 45,
}
