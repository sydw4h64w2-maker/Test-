--!strict
-- Kosmosfaust (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
-- Koordinaten: Figur steht bei (0,0,0) und schaut nach -Z.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local ContextActionService = game:GetService("ContextActionService")

local ordner = script.Parent :: Instance
local CFG = require(ordner:WaitForChild("Einstellungen") :: ModuleScript) :: any
local remote = ordner:WaitForChild("Ausloesen") :: RemoteEvent
local ich = Players.LocalPlayer

local V, C, RGB = Vector3.new, CFrame.new, Color3.fromRGB
local TREFFER: number, DAUER: number = CFG.EINSCHLAG, CFG.DAUER

local NACHT = RGB(84, 52, 176)
local NACHT2 = RGB(122, 82, 226)
local VIOLETT = RGB(150, 80, 255)
local GOLD = RGB(255, 190, 70)
local CYAN = RGB(110, 215, 255)
local PINK = RGB(255, 80, 190)
local WEISS = RGB(255, 250, 240)

-- Mathe --------------------------------------------------------------------
local function rampe(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function weich(x: number): number
	return x * x * (3 - 2 * x)
end
local function raus(x: number): number -- schnell los, sanft an
	return 1 - (1 - x) ^ 3
end
local function rein(x: number): number -- langsam los, hart an
	return x * x * x
end
local function mix(a: number, b: number, x: number): number
	return a + (b - a) * x
end
local function grad(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Bauteile -----------------------------------------------------------------
type Teil = { p: BasePart, cf: CFrame, s: Vector3 }

local buehne: Folder
local function teil(form: Enum.PartType, groesse: Vector3, farbe: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Shape = form
	p.Size = groesse
	p.Color = farbe
	p.Material = material or Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Transparency = 1
	p.Parent = buehne
	return p
end
local BLOCK, KUGEL, ZYL = Enum.PartType.Block, Enum.PartType.Ball, Enum.PartType.Cylinder
local GLATT = Enum.Material.SmoothPlastic

local function setze(p: BasePart, cf: CFrame, s: Vector3, tr: number)
	if tr >= 0.995 then
		if p.Transparency ~= 1 then
			p.Transparency = 1
		end
		return
	end
	p.CFrame = cf
	p.Size = s
	p.Transparency = tr
end

-- Balken von a nach b
local function balken(p: BasePart, a: Vector3, b: Vector3, dicke: number, tr: number)
	local d = b - a
	local l = d.Magnitude
	if l < 0.05 then
		setze(p, C(a), V(0.05, 0.05, 0.05), 1)
		return
	end
	local oben = if math.abs(d.Y / l) > 0.99 then V(1, 0, 0) else V(0, 1, 0)
	setze(p, CFrame.lookAt((a + b) / 2, b, oben), V(dicke, dicke, l), tr)
end

-- Ring aus Segmenten (liegt in der XZ-Ebene von cf)
local function neuerRing(n: number, farbe: Color3): (CFrame, number, number, number, number) -> ()
	local segs = {}
	for i = 1, n do
		segs[i] = teil(BLOCK, V(1, 1, 1), farbe)
	end
	return function(cf: CFrame, radius: number, breite: number, hoehe: number, tr: number)
		local laenge = 2 * math.pi * radius / n * 1.06
		for i, p in segs do
			local dreh = cf * CFrame.Angles(0, i / n * 2 * math.pi, 0) * C(0, 0, -radius)
			setze(p, dreh, V(laenge, hoehe, breite), tr)
		end
	end
end

-- Gelenke der Figur (R6, R15, alte und neue Gelenke) -------------------------
local GELENKE: { [string]: string } = {
	RootJoint = "root", Root = "root",
	["Right Shoulder"] = "ra", RightShoulder = "ra",
	["Left Shoulder"] = "la", LeftShoulder = "la",
	["Right Hip"] = "rb", RightHip = "rb",
	["Left Hip"] = "lb", LeftHip = "lb",
	Neck = "kopf", RightElbow = "re", LeftElbow = "le",
}
type Gelenk = { rolle: string, basis: CFrame, setzen: (CFrame) -> () }

local function findeGelenke(char: Model): { Gelenk }
	local liste: { Gelenk } = {}
	for _, d in char:GetDescendants() do
		local rolle = GELENKE[d.Name]
		if rolle and d:IsA("Motor6D") then
			local m = d :: Motor6D
			table.insert(liste, { rolle = rolle, basis = m.C0, setzen = function(cf) m.C0 = cf end })
		elseif rolle and d:IsA("AnimationConstraint") then
			local a = (d :: any).Attachment0 :: Attachment?
			if a then
				table.insert(liste, { rolle = rolle, basis = a.CFrame, setzen = function(cf) a.CFrame = cf end })
			end
		end
	end
	return liste
end

-- Posen: Winkel in Grad (x,y,z). Arm: x=90 zeigt nach vorne, x=180 nach oben.
type Pose = { [string]: { number } }
local STEHEN: Pose = {
	root = { 0, 0, 0 }, ra = { 0, 0, 0 }, la = { 0, 0, 0 }, rb = { 0, 0, 0 }, lb = { 0, 0, 0 },
	kopf = { 0, 0, 0 }, re = { 0, 0, 0 }, le = { 0, 0, 0 }, tief = { 0 },
}
local function pose(werte: Pose): Pose
	local p = table.clone(STEHEN)
	for k, v in werte do
		p[k] = v
	end
	return p
end
local SAMMELN = pose({ root = { -8, -25, 0 }, ra = { -38, 0, 18 }, la = { 62, 0, 18 }, rb = { -16, 0, 9 }, lb = { 22, 0, -9 }, kopf = { 4, 22, 0 }, re = { 95, 0, 0 }, le = { 40, 0, 0 }, tief = { 0.2 } })
local HEBEN = pose({ root = { 6, 0, 0 }, ra = { 168, 0, 12 }, la = { -14, 0, -22 }, rb = { -10, 0, 9 }, lb = { 10, 0, -9 }, kopf = { 18, 0, 0 }, tief = { 0.1 } })
local GREIF_L = pose({ root = { 4, 28, 0 }, ra = { 142, 0, -38 }, la = { -20, 0, -26 }, rb = { -14, 0, 10 }, lb = { 14, 0, -10 }, kopf = { 14, 10, 0 }, tief = { 0.15 } })
local GREIF_R = pose({ root = { 4, -30, 0 }, ra = { 140, 0, 46 }, la = { -20, 0, -26 }, rb = { -14, 0, 10 }, lb = { 14, 0, -10 }, kopf = { 14, -12, 0 }, tief = { 0.15 } })
local DRUECKEN = pose({ root = { -10, 0, 0 }, ra = { 104, 0, 8 }, la = { 96, 0, -8 }, rb = { -14, 0, 10 }, lb = { 14, 0, -10 }, kopf = { -10, 0, 0 }, re = { 70, 0, 0 }, le = { 70, 0, 0 }, tief = { 0.2 } })
local AUSHOLEN = pose({ root = { -6, -58, 0 }, ra = { -52, 0, 26 }, la = { 88, 0, 22 }, rb = { -24, 0, 12 }, lb = { 28, 0, -10 }, kopf = { 2, 52, 0 }, re = { 100, 0, 0 }, le = { 15, 0, 0 }, tief = { 0.3 } })
local SCHLAG = pose({ root = { -16, 48, 0 }, ra = { 98, 0, -34 }, la = { -46, 0, -14 }, rb = { -30, 0, 8 }, lb = { 34, 0, -8 }, kopf = { 6, -44, 0 }, tief = { 0.35 } })

local POSEN: { { any } } = {
	{ 0, STEHEN }, { 0.7, SAMMELN }, { 1.7, SAMMELN }, { 2.5, HEBEN }, { 3.7, HEBEN },
	{ 4.3, GREIF_L }, { 4.6, GREIF_L }, { 5.05, GREIF_R }, { 5.35, GREIF_R }, { 5.9, HEBEN }, { 6.9, HEBEN },
	{ 7.4, DRUECKEN }, { 8.4, DRUECKEN }, { 8.9, AUSHOLEN }, { 9.55, AUSHOLEN }, { 9.72, SCHLAG },
	{ 12.4, SCHLAG }, { 13.4, STEHEN }, { 99, STEHEN },
}

local function posiere(gelenke: { Gelenk }, t: number)
	local i = 1
	while POSEN[i + 1][1] <= t do
		i += 1
	end
	local a, b = POSEN[i], POSEN[i + 1]
	local x = weich(rampe(t, a[1], b[1]))
	local zittern = if t > 7.3 and t < 8.1 then math.sin(t * 90) * 2 * rampe(t, 7.3, 8.1) else 0
	local pa: Pose, pb: Pose = a[2], b[2]
	for _, g in gelenke do
		local wa, wb = pa[g.rolle], pb[g.rolle]
		local dreh = grad(wa[1], wa[2], wa[3]):Lerp(grad(wb[1], wb[2], wb[3]), x)
		if g.rolle == "ra" or g.rolle == "la" then
			dreh *= grad(zittern, 0, 0)
		end
		local pos = g.basis.Position
		if g.rolle == "root" then
			pos -= V(0, mix(pa.tief[1], pb.tief[1], x), 0)
		end
		g.setzen(C(pos) * dreh * g.basis.Rotation)
	end
end

-- Die Riesenhand -------------------------------------------------------------
-- Eigene Einheiten: Handgelenk bei 0, Finger nach +Y, Handfläche nach -Z, Daumen bei -X.
local S = 3.2
local GRIFF = V(0, 3.5, -2.3) * S -- hier hält sie die Planeten

local function baueHand(rng: Random)
	local fest: { Teil } = {}
	local function dazu(form: Enum.PartType, s: Vector3, cf: CFrame, farbe: Color3, mat: Enum.Material?): Part
		local p = teil(form, s * S, farbe, mat)
		table.insert(fest, { p = p, cf = C(cf.Position * S) * cf.Rotation, s = s * S })
		return p
	end
	local quer = grad(0, 0, 90) -- Zylinderachse X -> Y
	local leucht: { BasePart } = {} -- Linien, die beim Aufladen golden werden

	-- Handteller
	dazu(BLOCK, V(4, 3.7, 1.35), C(0, 2.15, 0), NACHT, GLATT)
	dazu(BLOCK, V(3.3, 1.2, 1.25), C(0, 0.1, 0), NACHT, GLATT)
	dazu(BLOCK, V(3.4, 2.9, 0.25), C(0, 2.3, 0.75), NACHT2, GLATT)
	for i = -1, 2 do
		table.insert(leucht, dazu(BLOCK, V(0.1, 2.5, 0.1), C(i - 0.5, 2.4, 0.9), VIOLETT))
	end
	-- Leuchtzeichen in der Handfläche
	local zeichenAb = #fest + 1
	for i = 0, 5 do
		local w = i / 6 * 2 * math.pi
		table.insert(leucht, dazu(BLOCK, V(1.0, 0.1, 0.08), C(math.cos(w) * 0.87, 2.2 + math.sin(w) * 0.87, -0.7) * grad(0, 0, math.deg(w) + 90), VIOLETT))
	end
	table.insert(leucht, dazu(ZYL, V(0.12, 0.6, 0.6), C(0, 2.2, -0.68) * grad(0, 90, 0), VIOLETT))
	local zeichenBis = #fest
	-- Unterarm mit goldenen Reifen
	dazu(ZYL, V(2.6, 2.7, 2.7), C(0, -1.4, 0) * quer, NACHT, GLATT)
	dazu(ZYL, V(3.2, 3.2, 3.2), C(0, -4, 0) * quer, NACHT, GLATT)
	dazu(ZYL, V(3.6, 3.6, 3.6), C(0, -7.2, 0) * quer, NACHT, GLATT)
	for i, y in { -0.75, -2.6, -5.6, -8.5 } do
		local d = ({ 3.0, 3.45, 3.85, 3.95 })[i]
		dazu(ZYL, V(0.3, d, d), C(0, y, 0) * quer, GOLD, GLATT)
		table.insert(leucht, dazu(ZYL, V(0.1, d + 0.08, d + 0.08), C(0, y, 0) * quer, GOLD))
	end
	-- Sternenstaub auf der Haut
	for _ = 1, 46 do
		local d = rng:NextNumber(0.05, 0.15)
		local farbe = if rng:NextNumber() < 0.6 then WEISS else CYAN
		if rng:NextNumber() < 0.45 then
			local seite = if rng:NextNumber() < 0.5 then 0.89 else -0.68
			dazu(KUGEL, V(d, d, d), C(rng:NextNumber(-1.6, 1.6), rng:NextNumber(0.9, 3.7), seite), farbe)
		else
			local y, w = rng:NextNumber(-8.7, -2.9), rng:NextNumber(0, 2 * math.pi)
			local r = if y > -5.5 then 1.6 else 1.8
			dazu(KUGEL, V(d, d, d), C(math.cos(w) * r, y, math.sin(w) * r), farbe)
		end
	end

	-- Finger: 3 Glieder, Gelenkkugeln, Leuchtlinie
	local finger = {}
	for i = 1, 4 do
		local f = { x = (i - 2.5) * 1.02, l = ({ 0.95, 1.08, 1.0, 0.8 })[i], glied = {}, kugel = {}, linie = {} }
		for k = 1, 3 do
			f.glied[k] = teil(BLOCK, V(1, 1, 1), if k == 2 then NACHT2 else NACHT, GLATT)
			f.kugel[k] = teil(KUGEL, V(1, 1, 1), if k == 1 then GOLD else NACHT2, GLATT)
			f.linie[k] = teil(BLOCK, V(1, 1, 1), VIOLETT)
			table.insert(leucht, f.linie[k])
		end
		finger[i] = f
	end
	local daumen, daumenKugel = {}, {}
	for k = 1, 3 do
		daumen[k] = teil(BLOCK, V(1, 1, 1), if k == 2 then NACHT2 else NACHT, GLATT)
		daumenKugel[k] = teil(KUGEL, V(1, 1, 1), NACHT2, GLATT)
	end
	local OFFEN = { V(-1.7, 0.7, -0.2), V(-3.0, 1.9, -0.7), V(-3.8, 3.1, -1.2), V(-4.2, 4.2, -1.7) }
	local ZU = { V(-1.8, 0.7, -0.5), V(-2.35, 1.5, -1.9), V(-1.5, 2.25, -3.0), V(0.2, 2.45, -3.05) }

	-- aufloesung 0..1 lässt die Hand zu Sternenstaub zerfallen
	return function(cf: CFrame, kralle: number, spreiz: number, glut: number, aufloesung: number)
		local tr = if aufloesung >= 1 then 1 else 0
		local nr = 0
		local function stelle(p: BasePart, lokal: CFrame, s: Vector3)
			nr += 1
			if aufloesung > 0 and tr == 0 then
				local x = math.clamp(aufloesung * 1.6 - (nr * 0.618 % 1) * 0.6, 0, 1)
				local w = nr * 2.4
				local welt = cf * lokal
				local flug = V(math.cos(w) * 14, 10 + (nr * 0.37 % 1) * 22, math.sin(w) * 14) * raus(x)
				setze(p, C(flug) * welt * CFrame.Angles(x * w, x * 3, 0), s * math.max((1 - x) ^ 2.5, 0.02), if x >= 1 then 1 else 0)
			else
				setze(p, cf * lokal, s, tr)
			end
		end
		for i, f in fest do
			local istZeichen = i >= zeichenAb and i <= zeichenBis
			-- Leuchtzeichen verschwindet, wenn sich die Faust schließt
			stelle(f.p, f.cf, if istZeichen then f.s * math.clamp((0.8 - kralle) * 4, 0.02, 1) else f.s)
		end
		for i, f in finger do
			local gelenk = C(f.x * S, 3.95 * S, 0) * grad(0, 0, -(i - 2.5) * 8 * spreiz)
			for k = 1, 3 do
				local winkel = ({ 84, 98, 62 })[k] * kralle + ({ 4, 8, 6 })[k] * (1 - kralle)
				local l = ({ 1.75, 1.25, 1.0 })[k] * f.l * S
				local d = ({ 0.94, 0.86, 0.76 })[k] * S
				gelenk *= grad(-winkel, 0, 0)
				local kg = d * (if k == 1 then 1.12 else 1.04)
				stelle(f.kugel[k], gelenk, V(kg, kg, kg))
				stelle(f.glied[k], gelenk * C(0, l / 2, 0), V(d, l, d))
				stelle(f.linie[k], gelenk * C(0, l / 2, d / 2 + 0.03 * S), V(0.1 * S, l * 0.7, 0.08 * S))
				gelenk *= C(0, l, 0)
			end
		end
		local x = weich(kralle)
		for k = 1, 3 do
			local a, b = OFFEN[k]:Lerp(ZU[k], x) * S, OFFEN[k + 1]:Lerp(ZU[k + 1], x) * S
			local d = ({ 1.15, 1.0, 0.85 })[k] * S
			stelle(daumen[k], CFrame.lookAt((a + b) / 2, b, V(0, 0, 1)), V(d, d, (b - a).Magnitude))
			stelle(daumenKugel[k], C(a), V(d, d, d) * 1.08)
		end
		for _, p in leucht do
			p.Color = VIOLETT:Lerp(GOLD, math.min(glut * 2, 1)):Lerp(WEISS, math.max(glut * 2 - 1, 0) * 0.6)
		end
	end
end

-- Planeten -------------------------------------------------------------------
type Planet = { ort: Vector3, r: number, greif: number, setzen: (CFrame, number, number) -> () }

local function bauePlanet(r: number, farbe: Color3, baender: { Color3 }, ring: Color3?, sonne: boolean?): (CFrame, number, number) -> ()
	local liste: { Teil } = {}
	local function dazu(form: Enum.PartType, s: Vector3, cf: CFrame, f: Color3, mat: Enum.Material?)
		table.insert(liste, { p = teil(form, s, f, mat), cf = cf, s = s })
	end
	dazu(KUGEL, V(2, 2, 2) * r, C(), farbe, if sonne then Enum.Material.Neon else GLATT)
	for i, f in baender do
		local h = r * (0.62 - (i - 1) * 1.24 / math.max(#baender - 1, 1))
		local d = 2 * math.sqrt(r * r - h * h) + r * 0.035
		dazu(ZYL, V(r * (0.14 + 0.07 * (i % 2)), d, d), C(0, h, 0) * grad(0, 0, 90), f, if sonne then Enum.Material.Neon else GLATT)
	end
	if ring then
		for lage = 1, 2 do
			local rr = r * (1.45 + lage * 0.27)
			for i = 1, 30 do
				local cf = CFrame.Angles(0, i / 30 * 2 * math.pi, 0) * C(0, 0, -rr)
				local s = V(2 * math.pi * rr / 30 * 1.05, r * 0.04, r * 0.2)
				dazu(BLOCK, s, cf, if lage == 1 then ring else ring:Lerp(WEISS, 0.5), if lage == 1 then Enum.Material.Neon else GLATT)
			end
		end
	end
	local schein = if sonne then teil(KUGEL, V(1, 1, 1), RGB(255, 130, 40)) else nil
	return function(cf: CFrame, k: number, tr: number)
		if k < 0.01 then
			tr = 1
		end
		for _, l in liste do
			setze(l.p, cf * C(l.cf.Position * k) * l.cf.Rotation, l.s * k, tr)
		end
		if schein then
			setze(schein, cf, V(1, 1, 1) * r * 2.35 * k, math.max(tr, 0.72))
		end
	end
end

-- Zeitplan der Hand: {t, Position, Drehung, Kralle, Spreizung}
local ORT_L, ORT_R, ORT_S = V(-34, 27, 12), V(35, 29, 14), V(0, 52, 20)
local FLACH = CFrame.identity
local function zuPlanet(ort: Vector3, dreh: CFrame): Vector3
	return ort - dreh * GRIFF
end
local DREH_L, DREH_R, DREH_S = grad(0, 14, 34), grad(0, -14, -34), grad(-8, 0, 0)
local HAND: { { any } } = {
	{ 1.7, V(0, -32, 24), FLACH, 0.75, 0 },
	{ 2.9, V(0, 5, 24), FLACH, 0.05, 1 },
	{ 3.8, V(0, 7, 24), FLACH, 0.1, 1.2 },
	{ 4.4, zuPlanet(ORT_L, DREH_L), DREH_L, 0.0, 1.2 },
	{ 4.6, zuPlanet(ORT_L, DREH_L), DREH_L, 0.42, 0.6 },
	{ 5.15, zuPlanet(ORT_R, DREH_R), DREH_R, 0.12, 1.2 },
	{ 5.35, zuPlanet(ORT_R, DREH_R), DREH_R, 0.42, 0.6 },
	{ 5.95, zuPlanet(ORT_S, DREH_S), DREH_S, 0.12, 1.2 },
	{ 6.15, zuPlanet(ORT_S, DREH_S), DREH_S, 0.4, 0.6 },
	{ 7.0, V(0, 12, 22), FLACH, 0.32, 0.8 },
	{ 7.35, V(0, 12, 22), FLACH, 0.45, 0.4 },
	{ 8.05, V(0, 12, 22), FLACH, 1, 0 },
	{ 8.45, V(0, 13, 22), FLACH, 1, 0 },
	{ 9.3, V(11, 17, 42), grad(-72, 0, 0), 1, 0 },
	{ 9.6, V(12, 17, 46), grad(-74, 0, 0), 1, 0 },
}

local function handLage(t: number, zielHoehe: number): (CFrame, number, number)
	if t >= 9.6 then
		-- Schlag: Bogen über den Kopf der Figur in den Boden
		local x = rein(rampe(t, 9.6, TREFFER)) * 0.7 + rampe(t, 9.6, TREFFER) * 0.3
		local dreh = grad(-115, 0, 0)
		local ende = V(0, zielHoehe, -CFG.ENTFERNUNG) - dreh * V(0, 14, 0)
		local start, mitte = V(12, 17, 46), V(5, 38, -8)
		local pos = start:Lerp(mitte, x):Lerp(mitte:Lerp(ende, x), x)
		return C(pos) * grad(-74, 0, 0):Lerp(dreh, weich(x)), 1, 0
	end
	local i = 1
	while i < #HAND - 1 and HAND[i + 1][1] <= t do
		i += 1
	end
	local a, b = HAND[i], HAND[i + 1]
	local x = weich(rampe(t, a[1], b[1]))
	local schweben = V(math.sin(t * 1.7) * 0.4, math.sin(t * 2.3) * 0.5, 0)
	local beben = if t > 7.35 and t < 8.05 then V(math.sin(t * 97), math.sin(t * 83), 0) * 0.35 * rampe(t, 7.35, 8.05) else V(0, 0, 0)
	return C((a[2] :: Vector3):Lerp(b[2], x) + schweben + beben) * (a[3] :: CFrame):Lerp(b[3], x), mix(a[4], b[4], x), mix(a[5], b[5], x)
end

-- Kamera: {Start, Ende, von, bis, Blick von, Blick bis, FOV von, FOV bis}
local z = -CFG.ENTFERNUNG
local KAMERA: { { any } } = {
	{ 0, 1.7, V(4.5, 2, -8), V(2.5, 2.6, -6.5), V(0, 3.2, 0), V(0, 3.3, 0), 55, 48 },
	{ 1.7, 3.7, V(-7, 2, -15), V(-15, 3.5, -42), V(0, 8, 8), V(0, 19, 12), 60, 62 },
	{ 3.7, 7.0, V(-19, 4, -47), V(17, 5, -50), V(0, 22, 10), V(0, 25, 10), 62, 68 },
	{ 7.0, 8.42, V(-15, 16, -22), V(-7, 19, -13), V(0, 24, 18), V(0, 25, 18), 62, 54 },
	{ 8.42, 9.6, V(-6, 1.6, -9), V(-4.2, 2, -7), V(1.5, 5, 2), V(1.5, 5, 2), 66, 58 },
	{ 9.6, 10.22, V(-38, 6, -8), V(-40, 9, -34), V(4, 20, 10), V(0, 11, -48), 74, 74 },
	{ 10.22, 12.5, V(-40, 13, -8), V(-54, 28, 14), V(0, 12, z), V(0, 16, z), 60, 64 },
	{ 12.5, 99, V(3.5, 3.6, 10), V(3, 5.5, 19), V(0, 4.5, -10), V(0, 6, -20), 58, 62 },
}

local function kamera(t: number): (CFrame, number)
	local k = KAMERA[#KAMERA]
	for _, s in KAMERA do
		if t >= s[1] and t < s[2] then
			k = s
			break
		end
	end
	local x = weich(rampe(t, k[1], math.min(k[2], DAUER)))
	local cf = CFrame.lookAt((k[3] :: Vector3):Lerp(k[4], x), (k[5] :: Vector3):Lerp(k[6], x))
	-- Wackeln
	local w = 0
	w += 0.25 * rampe(t, 1.7, 2.1) * (1 - rampe(t, 2.6, 3.2))
	for _, g in { 4.45, 5.2, 6.0 } do
		if t > g then
			w += 0.9 * math.exp(-(t - g) * 9)
		end
	end
	w += 0.35 * rampe(t, 7.2, 8.05) * (if t < 8.1 then 1 else math.exp(-(t - 8.1) * 6) * 2.5)
	if t > TREFFER then
		w += 3 * math.exp(-(t - TREFFER) * 2.6)
	end
	local schuettel = CFrame.Angles(math.sin(t * 71) * w * 0.012, math.sin(t * 59 + 1) * w * 0.012, math.sin(t * 47 + 2) * w * 0.01)
	return cf * schuettel * C(math.sin(t * 67) * w * 0.12, math.sin(t * 79) * w * 0.12, 0), mix(k[7], k[8], x)
end

-- Töne aus Studios eigenen Dateien; eigene IDs einfach hier eintragen
local TOENE: { { any } } = {
	{ 0.1, "rbxasset://sounds/Rocket whoosh 01.wav", 0.45, 0.6 },
	{ 1.75, "rbxasset://sounds/impact_explosion_03.mp3", 0.4, 0.6 },
	{ 4.42, "rbxasset://sounds/electronicpingshort.wav", 0.5, 0.7 },
	{ 5.17, "rbxasset://sounds/electronicpingshort.wav", 0.65, 0.7 },
	{ 5.97, "rbxasset://sounds/electronicpingshort.wav", 0.85, 0.7 },
	{ 8.08, "rbxasset://sounds/impact_explosion_03.mp3", 1.5, 0.7 },
	{ 9.6, "rbxasset://sounds/Rocket whoosh 01.wav", 0.8, 1 },
	{ TREFFER, "rbxasset://sounds/impact_explosion_03.mp3", 0.6, 1.5 },
}

-- Aufbau und Ablauf ------------------------------------------------------------
local stoppen: { [Model]: () -> () } = {}

local function abspielen(char: Model, basis: CFrame, zielHoehe: number)
	if stoppen[char] then
		stoppen[char]()
	end
	local rng = Random.new(7)
	local eigene = char == ich.Character and CFG.KAMERA
	buehne = Instance.new("Folder")
	buehne.Name = "KosmosfaustEffekte"
	local meine = buehne
	local handOrdner = Instance.new("Model")

	-- Hand (eigenes Model, damit die Leuchtkontur nur sie umrandet)
	buehne = handOrdner :: any
	local stelleHand = baueHand(rng)
	buehne = meine
	handOrdner.Parent = meine
	local kontur = Instance.new("Highlight")
	kontur.Adornee = handOrdner
	kontur.FillTransparency = 1
	kontur.OutlineColor = VIOLETT
	kontur.DepthMode = Enum.HighlightDepthMode.Occluded
	kontur.Parent = meine

	-- Planeten: greif = Zeitpunkt, an dem sie in der Hand landen
	local planeten: { Planet } = {
		{ ort = ORT_L, r = 6.5, greif = 4.5, setzen = bauePlanet(6.5, RGB(232, 150, 84), { RGB(255, 205, 140), RGB(190, 95, 60), RGB(255, 220, 170), RGB(205, 110, 70) }, GOLD) },
		{ ort = ORT_R, r = 6, greif = 5.25, setzen = bauePlanet(6, RGB(50, 120, 235), { RGB(120, 215, 255), RGB(35, 85, 190), RGB(150, 235, 255) }) },
		{ ort = ORT_S, r = 7, greif = 6.05, setzen = bauePlanet(7, RGB(255, 175, 50), {}, nil, true) },
		{ ort = V(-52, 48, 34), r = 5, greif = 6.5, setzen = bauePlanet(5, RGB(170, 80, 220), { RGB(230, 130, 255), RGB(120, 50, 180) }, CYAN) },
		{ ort = V(50, 54, 36), r = 4.5, greif = 6.6, setzen = bauePlanet(4.5, RGB(60, 200, 150), { RGB(150, 255, 210), RGB(30, 140, 110) }) },
		{ ort = V(-20, 60, 40), r = 3.2, greif = 6.7, setzen = bauePlanet(3.2, RGB(220, 70, 70), { RGB(255, 140, 110) }) },
		{ ort = V(24, 40, 38), r = 2.6, greif = 6.75, setzen = bauePlanet(2.6, RGB(205, 205, 220), { RGB(150, 150, 175) }) },
	}

	-- Sterne am Himmel; sie werden später eingesaugt
	local sterne = {}
	for i = 1, 150 do
		local w, h = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(0.06, 1.35)
		local d = rng:NextNumber(110, 210)
		local farbe = ({ WEISS, WEISS, CYAN, GOLD, PINK })[i % 5 + 1]
		sterne[i] = {
			p = teil(KUGEL, V(1, 1, 1), farbe),
			ort = V(math.cos(w) * math.cos(h), math.sin(h), math.sin(w) * math.cos(h)) * d,
			r = rng:NextNumber(0.4, 1.3),
			ab = rng:NextNumber(5.9, 6.7),
			phase = rng:NextNumber(0, 6),
			schweif = i % 2 == 0,
		}
	end

	-- Energie, die am Anfang um die Figur aufsteigt
	local funken = {}
	for i = 1, 44 do
		funken[i] = { p = teil(BLOCK, V(1, 1, 1), if i % 3 == 0 then GOLD else VIOLETT), w = rng:NextNumber(0, 6.28), r = rng:NextNumber(1.8, 7), t0 = rng:NextNumber(0.2, 1.6) }
	end

	local portal1, portal2 = neuerRing(48, VIOLETT), neuerRing(40, CYAN)
	local portalScheibe = teil(ZYL, V(1, 1, 1), RGB(16, 6, 40))
	local griffRinge = { neuerRing(28, GOLD), neuerRing(28, CYAN), neuerRing(28, WEISS) }
	local kern = teil(KUGEL, V(1, 1, 1), WEISS)
	local kernSchein = teil(KUGEL, V(1, 1, 1), GOLD)
	local strahlen = {}
	for i = 1, 18 do
		local d = V(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 0.3))
		strahlen[i] = { p = teil(BLOCK, V(1, 1, 1), if i % 2 == 0 then GOLD else WEISS), d = d.Unit, l = rng:NextNumber(14, 34) }
	end
	local bahnen = { neuerRing(44, GOLD), neuerRing(44, CYAN), neuerRing(44, PINK) }
	local monde = {}
	for i = 1, 3 do
		monde[i] = bauePlanet(1.5, ({ RGB(232, 150, 84), RGB(50, 120, 235), RGB(170, 80, 220) })[i], { WEISS })
	end
	local heldKern = teil(KUGEL, V(1, 1, 1), GOLD)
	local licht = Instance.new("PointLight")
	licht.Color = RGB(200, 170, 255)
	licht.Range = 26
	licht.Brightness = 0
	licht.Parent = heldKern
	local schlagLinien = {}
	for i = 1, 40 do
		schlagLinien[i] = { p = teil(BLOCK, V(1, 1, 1), if i % 3 == 0 then GOLD else WEISS), w = rng:NextNumber(0, 6.28), r = rng:NextNumber(11, 26), v = rng:NextNumber(0, 30), l = rng:NextNumber(10, 26) }
	end

	-- Einschlag
	local wellen = { neuerRing(56, WEISS), neuerRing(56, GOLD), neuerRing(56, VIOLETT) }
	local kuppel = teil(KUGEL, V(1, 1, 1), GOLD)
	local kuppel2 = teil(KUGEL, V(1, 1, 1), WEISS)
	local saeule = teil(ZYL, V(1, 1, 1), WEISS)
	local saeule2 = teil(ZYL, V(1, 1, 1), VIOLETT)
	local krater = teil(ZYL, V(1, 1, 1), RGB(26, 16, 48), GLATT)
	local risse = {}
	for i = 1, 14 do
		local punkte = { V(0, 0, 0) }
		local w = i / 14 * 2 * math.pi
		for k = 1, 4 do
			w += rng:NextNumber(-0.35, 0.35)
			punkte[k + 1] = punkte[k] + V(math.cos(w), 0, math.sin(w)) * rng:NextNumber(8, 14)
		end
		local ps = {}
		for k = 1, 4 do
			ps[k] = teil(BLOCK, V(1, 1, 1), if i % 2 == 0 then GOLD else VIOLETT)
		end
		risse[i] = { punkte = punkte, ps = ps }
	end
	local platten = {}
	for i = 1, 44 do
		local reihe = if i <= 18 then 1 else 2
		local n = if reihe == 1 then 18 else 26
		platten[i] = {
			p = teil(BLOCK, V(1, 1, 1), RGB(92, 94, 112):Lerp(RGB(50, 48, 68), rng:NextNumber()), Enum.Material.Slate),
			w = i / n * 2 * math.pi + rng:NextNumber(-0.08, 0.08),
			r = (if reihe == 1 then 17 else 27) + rng:NextNumber(-1.5, 1.5),
			s = V(rng:NextNumber(5, 8), rng:NextNumber(6, 13) / reihe ^ 0.5, rng:NextNumber(2, 3.5)),
			k = rng:NextNumber(18, 44),
		}
	end
	local brocken = {}
	for i = 1, 90 do
		local w = rng:NextNumber(0, 6.28)
		local stern = i % 2 == 0
		brocken[i] = {
			p = teil(if stern then KUGEL else BLOCK, V(1, 1, 1), if stern then ({ GOLD, CYAN, PINK, WEISS })[i % 4 + 1] else RGB(80, 78, 100), if stern then nil else Enum.Material.Slate),
			v = V(math.cos(w), 0, math.sin(w)) * rng:NextNumber(8, 42) + V(0, rng:NextNumber(30, 78), 0),
			s = rng:NextNumber(0.6, 2.4),
			dreh = rng:NextNumber(2, 8),
		}
	end
	-- Sternenregen zum Schluss
	local regen = {}
	for i = 1, 60 do
		regen[i] = { p = teil(BLOCK, V(1, 1, 1), ({ GOLD, WEISS, CYAN, VIOLETT })[i % 4 + 1]), ort = V(rng:NextNumber(-60, 60), 0, rng:NextNumber(-95, 0)), t0 = rng:NextNumber(11.2, 13.4), v = rng:NextNumber(22, 40) }
	end
	meine.Parent = workspace

	-- Figur
	local gelenke = findeGelenke(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator and char == ich.Character then
		for _, spur in animator:GetPlayingAnimationTracks() do
			spur:Stop(0.1)
		end
	end

	-- Töne
	local tonTraeger = teil(BLOCK, V(1, 1, 1), WEISS)
	tonTraeger.CFrame = basis
	local toene = {}
	for i, d in TOENE do
		local s = Instance.new("Sound")
		s.SoundId = d[2]
		s.PlaybackSpeed = d[3]
		s.Volume = d[4]
		s.RollOffMaxDistance = 400
		s.Parent = tonTraeger
		toene[i] = { t = d[1], s = s, lief = false }
	end

	-- Kamera, Licht und Balken: nur für den, der den Angriff macht
	local cam = workspace.CurrentCamera :: Camera
	local altTyp, altFov = cam.CameraType, cam.FieldOfView
	local cc, bloom, gui: ScreenGui?
	local atmosphaere = Lighting:FindFirstChildOfClass("Atmosphere")
	local alt = {
		zeit = Lighting.ClockTime, hell = Lighting.Brightness, amb = Lighting.Ambient, aussen = Lighting.OutdoorAmbient,
		dichte = if atmosphaere then atmosphaere.Density else 0,
	}
	local istNacht = false
	local function nacht(an: boolean)
		if an == istNacht then
			return
		end
		istNacht = an
		Lighting.ClockTime = if an then 0 else alt.zeit
		Lighting.Brightness = if an then 2 else alt.hell
		Lighting.Ambient = if an then RGB(95, 80, 145) else alt.amb
		Lighting.OutdoorAmbient = if an then RGB(105, 90, 160) else alt.aussen
		if atmosphaere then
			atmosphaere.Density = if an then 0 else alt.dichte
		end
	end
	local oben, unten: Frame
	if eigene then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Parent = Lighting
		bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.9
		bloom.Size = 28
		bloom.Threshold = 1.1
		bloom.Parent = Lighting
		local g = Instance.new("ScreenGui")
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = 50
		oben, unten = Instance.new("Frame"), Instance.new("Frame")
		for _, f in { oben, unten } do
			f.BackgroundColor3 = Color3.new(0, 0, 0)
			f.BorderSizePixel = 0
			f.Size = UDim2.fromScale(1, 0)
			f.Parent = g
		end
		unten.AnchorPoint = Vector2.new(0, 1)
		unten.Position = UDim2.fromScale(0, 1)
		g.Parent = ich:WaitForChild("PlayerGui")
		gui = g
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
		end)
	end

	local function zeichne(t: number)
		local handLokal, kralle, spreiz = handLage(t, zielHoehe)
		local hand = basis * handLokal
		local griff = hand * GRIFF
		local ziel = basis * V(0, zielHoehe, -CFG.ENTFERNUNG)
		local nachT = t - TREFFER

		-- Hand
		local glut = weich(rampe(t, 7.3, 8.1))
		local weg = if t < 1.7 then 1 else rampe(t, 11.0, 12.2)
		stelleHand(hand, kralle, spreiz, glut, weg)
		kontur.OutlineColor = VIOLETT:Lerp(GOLD, glut)
		kontur.Enabled = weg < 0.3

		-- Portal am Boden hinter der Figur
		local auf = raus(rampe(t, 1.0, 1.9)) * (1 - weich(rampe(t, 9.3, 9.7)))
		local pTr = if auf > 0.01 then 0 else 1
		local pm = basis * C(0, 0.12, 24)
		portal1(pm * CFrame.Angles(0, t * 0.8, 0), 17 * auf + 0.1, 0.8, 0.5, pTr)
		portal2(pm * C(0, 0.5 + math.sin(t * 3) * 0.3, 0) * CFrame.Angles(0, -t * 1.3, 0), 14.5 * auf + 0.1, 0.35, 0.3, pTr)
		setze(portalScheibe, pm * grad(0, 0, 90), V(0.15, 33 * auf + 0.1, 33 * auf + 0.1), pTr)

		-- Aufsteigende Energie
		for _, f in funken do
			local a = t - f.t0
			if a > 0 and a < 1.1 and t < 3 then
				local pos = basis * (CFrame.Angles(0, f.w + a * 2, 0) * V(f.r * (1 - a * 0.5), a * a * 9, 0))
				setze(f.p, C(pos), V(0.06, 0.8 * (1.1 - a), 0.06), 0)
			else
				setze(f.p, basis, V(1, 1, 1), 1)
			end
		end

		-- Sterne: funkeln, dann in Spiralen in die Hand
		for i, s in sterne do
			local da = raus(rampe(t, 1.7 + (i % 12) * 0.12, 2.3 + (i % 12) * 0.12))
			local zug = rein(rampe(t, s.ab, s.ab + 0.75))
			if t < 1.7 or zug >= 1 then
				setze(s.p, basis, V(1, 1, 1), 1)
			else
				local start = basis * s.ort
				local r = s.r * da * (0.8 + 0.3 * math.sin(t * 5 + s.phase))
				local pos = start:Lerp(griff, zug)
				if zug > 0.01 then
					local hinten = start:Lerp(griff, math.max(zug - 0.12, 0))
					balken(s.p, hinten, pos, r * 0.5, 0)
				else
					setze(s.p, C(pos), V(r, r, r), 0)
				end
			end
		end

		-- Planeten
		local drueck = rein(rampe(t, 7.2, 8.05))
		for i, p in planeten do
			local da = raus(rampe(t, 2.6 + i * 0.1, 3.5 + i * 0.1))
			if da <= 0 or t >= 8.06 then
				p.setzen(basis, 0, 1)
			else
				local frei = basis * (p.ort + V(math.sin(t * 0.9 + i) * 1.2, math.sin(t * 1.3 + i * 2) * 1.2, 0))
				local x = weich(rampe(t, p.greif - (if i <= 3 then 0.12 else 0.55), p.greif + 0.12))
				-- in der Hand kreisen alle um den Griffpunkt und werden zusammengedrückt
				local w = t * 5 + i * 2 * math.pi / 7
				local halt = hand * (GRIFF + V(math.cos(w) * 4.6, math.sin(w) * 4.2, math.sin(w * 1.3) * 1.6 - 1.5) * (1 - drueck))
				local klein = mix(1, 3.2 / p.r, weich(rampe(t, p.greif - 0.1, p.greif + 0.35))) * mix(1, 0.3, drueck)
				p.setzen(C(frei:Lerp(halt, x)) * basis.Rotation * grad(22, 0, 16) * CFrame.Angles(0, t * (1 + 3 * x), 0), da * klein, 0)
			end
		end

		-- Lichtring bei jedem Griff
		for i, ring in griffRinge do
			local x = rampe(t, planeten[i].greif, planeten[i].greif + 0.45)
			local tr = if x > 0 and x < 1 then x * x else 1
			ring(C(basis * planeten[i].ort) * basis.Rotation * grad(90, 0, 0), 4 + 20 * raus(x), 1.2 * (1 - x) + 0.05, 0.4, tr)
		end

		-- Kern: Licht quillt zwischen den Fingern heraus, zieht sich zusammen, blitzt
		local laden = rampe(t, 6.2, 8.05)
		local puls = 1 + 0.12 * math.sin(t * 40)
		local gr = if t < 6.2 or t > 8.3 then 0 elseif t < 8.05 then mix(1, 9, laden) * puls else 34 * raus(rampe(t, 8.08, 8.3))
		local ktr = if gr <= 0.1 then 1 elseif t < 8.05 then 0 else rampe(t, 8.08, 8.3)
		setze(kern, C(griff), V(gr, gr, gr) * 0.7, ktr)
		setze(kernSchein, C(griff), V(gr, gr, gr) * 1.25, math.max(ktr, 0.65))
		for i, s in strahlen do
			local x = rampe(t, 7.25 + i * 0.03, 8.0)
			local an = x > 0 and t < 8.06
			local d = hand:VectorToWorldSpace(CFrame.Angles(0, 0, t * 0.8) * s.d)
			local l = s.l * raus(x) * (0.85 + 0.15 * math.sin(t * 50 + i))
			balken(s.p, griff, griff + d * l, 0.2 + 0.5 * x, if an then 0.15 else 1)
		end

		-- Umlaufbahnen um die geladene Faust
		local faust = hand * C(0, 2.7 * S, -1 * S)
		local bahn = raus(rampe(t, 8.1, 8.5)) * (1 - rampe(t, TREFFER - 0.02, TREFFER))
		for i, ring in bahnen do
			local cf = faust * grad(i * 60, 0, 35) * CFrame.Angles(0, t * (2 + i), 0)
			local r = (12.5 + i * 1.4) * bahn + 0.1
			ring(cf, r, 0.3, 0.3, if bahn > 0.02 then 0 else 1)
			monde[i](cf * C(0, 0, -r), bahn, if bahn > 0.02 then 0 else 1)
		end

		-- Licht an der Figur
		local arm = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
		local faustPos = basis * V(1.5, 3, 0)
		if arm and arm:IsA("BasePart") then
			faustPos = arm.CFrame * V(0, if arm.Name == "Right Arm" then -0.9 else 0, 0)
		end
		local hk = 0.85 * raus(rampe(t, 0.5, 1.4)) * (1 - rampe(t, 12.6, 13.4)) + 0.5 * rampe(t, 8.1, 9.2) * (1 - rampe(t, 9.8, 10.4))
		hk *= 1 + 0.08 * math.sin(t * 30)
		setze(heldKern, C(faustPos), V(hk, hk, hk), if hk > 0.05 then 0.35 else 1)
		licht.Brightness = hk * 2.4

		-- Geschwindigkeitslinien beim Schlag
		local sx = rampe(t, 9.62, TREFFER)
		for _, l in schlagLinien do
			local an = sx > 0.05 and sx < 1
			local mitte = hand * V(0, -6 - l.v, 0)
			local quer = hand:VectorToWorldSpace(V(math.cos(l.w) * l.r, 0, math.sin(l.w) * l.r))
			local dir = hand:VectorToWorldSpace(V(0, 1, 0))
			balken(l.p, mitte + quer, mitte + quer + dir * l.l * math.max(sx, 0.1), 0.18, if an then 0.2 else 1)
		end

		-- Einschlag
		local an = nachT > 0
		for i, ring in wellen do
			local x = rampe(nachT, (i - 1) * 0.12, (i - 1) * 0.12 + 1.1)
			ring(C(ziel + V(0, 0.8 + i * 0.5, 0)), 6 + (95 - i * 14) * raus(x), 5 * (1 - x) + 0.1, 1.4 * (1 - x) + 0.1, if x > 0 and x < 1 then x * x else 1)
		end
		local kx = rampe(nachT, 0, 0.8)
		local kr = 74 * raus(kx) + 1
		setze(kuppel, C(ziel), V(kr, kr, kr), if an and kx < 1 then mix(0.45, 1, kx) else 1)
		setze(kuppel2, C(ziel), V(kr, kr, kr) * 0.6, if an and kx < 1 then mix(0.05, 1, math.min(kx * 1.6, 1)) else 1)
		local sb = 11 * (1 - weich(rampe(nachT, 0.35, 1.5))) * raus(rampe(nachT, 0.03, 0.2))
		local sTr = if an and sb > 0.1 then 0 else 1
		local hoch = 220 * raus(rampe(nachT, 0.03, 0.4)) + 1
		setze(saeule, C(ziel + V(0, hoch / 2, 0)) * grad(0, 0, 90), V(hoch, sb + 0.1, sb + 0.1), sTr)
		setze(saeule2, C(ziel + V(0, hoch / 2, 0)) * grad(0, 0, 90), V(hoch, sb * 1.8 + 0.1, sb * 1.8 + 0.1), math.max(sTr, 0.6))

		local ende = weich(rampe(t, 13.4, DAUER - 0.2)) -- Krater versinkt wieder
		local kd = 34 * raus(rampe(nachT, 0, 0.2)) * (1 - ende)
		setze(krater, C(ziel + V(0, 0.06, 0)) * grad(0, 0, 90), V(0.1, kd + 0.1, kd + 0.1), if an and kd > 0.1 then 0 else 1)
		for i, r in risse do
			local lauf = raus(rampe(nachT, 0, 0.35)) * 4
			local dick = (0.9 + 0.3 * math.sin(t * 9 + i)) * (1 - rampe(t, 12.6, 13.8))
			for k, p in r.ps do
				local x = math.clamp(lauf - (k - 1), 0, 1)
				local h = V(0, 0.15, 0)
				balken(p, ziel + r.punkte[k] + h, ziel + r.punkte[k]:Lerp(r.punkte[k + 1], x) + h, math.max(dick * (1.2 - k * 0.22), 0.05), if an and x > 0 and dick > 0.05 then 0 else 1)
			end
		end
		for _, p in platten do
			local x = raus(rampe(nachT, (p.r - 15) * 0.012, (p.r - 15) * 0.012 + 0.22)) * (1 - ende)
			local cf = C(ziel) * CFrame.Angles(0, p.w, 0) * C(0, p.s.Y * (x - 0.75), -p.r) * grad(-p.k, 0, 0)
			setze(p.p, cf, p.s, if an and x > 0.01 then 0 else 1)
		end
		for _, b in brocken do
			-- Zeitlupe kurz nach dem Treffer
			local a = nachT * mix(0.45, 1, rampe(nachT, 0.3, 1.2))
			local pos = b.v * a + V(0, -22 * a * a, 0)
			local s = b.s * (1 - rampe(nachT, 2.0, 2.6))
			local sichtbar = an and s > 0.05 and pos.Y > -2
			setze(b.p, C(ziel + pos) * CFrame.Angles(a * b.dreh, a * 3, 0), V(s, s, s), if sichtbar then 0 else 1)
		end

		-- Sternenregen
		for _, r in regen do
			local h = 46 - (t - r.t0) * r.v
			local sicht = t > r.t0 and h > 0 and t < DAUER - 0.1
			setze(r.p, C(basis * (r.ort + V(0, h, 0))), V(0.12, 2.4, 0.12), if sicht then 0.1 else 1)
		end

		posiere(gelenke, t)

		if eigene and cc then
			local lage, fov = kamera(t)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			nacht(t >= 1.7 and t < 13.0)

			-- Farbe: verdunkeln, Blitze, zwei Impact-Frames
			local hell, kontrast, satt = -0.12 * weich(rampe(t, 0.2, 1.6)) * (if t < 1.7 then 1 else 0), 0.08, 0.12
			for _, b in { { 1.7, 0.5, 6 }, { 4.5, 0.12, 9 }, { 5.25, 0.12, 9 }, { 6.05, 0.18, 9 }, { 8.08, 0.8, 7 }, { 13.0, 0.35, 3 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			if nachT >= 0 and nachT < 0.06 then
				hell, kontrast, satt = 0.9, 0, -1
			elseif nachT >= 0.06 and nachT < 0.12 then
				hell, kontrast, satt = -0.25, 2.5, -1
			elseif nachT >= 0.12 then
				hell += 0.45 * math.exp(-(nachT - 0.12) * 6)
			end
			cc.Brightness = hell
			cc.Contrast = kontrast
			cc.Saturation = satt
			cc.TintColor = Color3.new(1, 1, 1):Lerp(RGB(225, 210, 255), rampe(t, 0.5, 1.7) * (1 - rampe(t, 12.6, 13.4)))
			local bh = 0.09 * weich(rampe(t, 0, 0.5)) * (1 - weich(rampe(t, DAUER - 0.6, DAUER - 0.1)))
			if oben and unten then
				oben.Size = UDim2.fromScale(1, bh)
				unten.Size = UDim2.fromScale(1, bh)
			end
		end
	end

	-- Ablauf und sauberes Aufräumen
	local start = os.clock()
	local name = "Kosmosfaust" .. tostring(start)
	local fertig = false
	local function aufraeumen()
		if fertig then
			return
		end
		fertig = true
		stoppen[char] = nil
		RunService:UnbindFromRenderStep(name)
		for _, g in gelenke do
			g.setzen(g.basis)
		end
		if eigene then
			nacht(false)
			cam.CameraType = altTyp
			cam.FieldOfView = altFov
			if cc then cc:Destroy() end
			if bloom then bloom:Destroy() end
			if gui then gui:Destroy() end
			pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
			end)
		end
		meine:Destroy()
	end
	stoppen[char] = aufraeumen

	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
		local t = os.clock() - start
		if t >= DAUER or not char.Parent or (hum and hum.Health <= 0) then
			aufraeumen()
			return
		end
		for _, s in toene do
			if not s.lief and t >= s.t then
				s.lief = true
				s.s:Play()
			end
		end
		local ok, fehler = pcall(zeichne, t)
		if not ok then
			warn("Kosmosfaust:", fehler)
			aufraeumen() -- Kamera nie hängen lassen
		end
	end)
end

remote.OnClientEvent:Connect(abspielen)

-- Taste, Controller (Y) und Knopf auf dem Handy
ContextActionService:BindAction("Kosmosfaust", function(_, status)
	if status == Enum.UserInputState.Begin then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.ButtonY)
ContextActionService:SetTitle("Kosmosfaust", "Faust")
