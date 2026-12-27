--!strict
-- Einführung für neue Spieler, Schritt für Schritt. Wann ein Schritt geschafft ist, prüft server/TutorialService.luau,
-- wohin der Pfeil zeigt, steht in client/Tutorial.luau.
return {
	Steps = {
		{ Id = "Cast", Title = "Angle ein Ei!", Text = "Folge den Pfeilen zum Ufer und wirf deine Angel aus." },
		{ Id = "Place", Title = "Leg das Ei ins Nest!", Text = "Wähle es unten aus und klicke auf deinen Brutplatz." },
		{ Id = "Hatch", Title = "Lass es schlüpfen!", Text = "Warte beim Ei, bis es bereit ist, und öffne es." },
		{ Id = "Pen", Title = "Ab ins Gehege!", Text = "Wähle dein Pet unten aus und klicke in dein Gehege. Dort verdient es Geld." },
		{ Id = "Train", Title = "Werde stärker!", Text = "Trainiere an deinem Teich. Mehr Kraft = weiter werfen = bessere Eier." },
		{ Id = "Rods", Title = "Bessere Angeln", Text = "Schau am Angelstand vorbei. Bessere Angeln geben mehr Kraft." },
		{ Id = "Fusion", Title = "Der Fusions-Reaktor", Text = "Hier machst du aus 5 gleichen Pets ein goldenes!" },
	},
	Reward = 1_000, -- Geld am Ende
	Near = 17, -- so nah muss man bei "Rods" und "Fusion" herankommen (Studs)
}
