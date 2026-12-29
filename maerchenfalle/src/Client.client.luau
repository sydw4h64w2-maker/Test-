--!strict
-- Maerchenfalle (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
-- Koordinaten: Figur steht bei (0,0,0) und schaut nach -Z.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local AssetService = game:GetService("AssetService")
local StarterGui = game:GetService("StarterGui")
local ContextActionService = game:GetService("ContextActionService")

local ordner = script.Parent :: Instance
local CFG = require(ordner:WaitForChild("Einstellungen") :: ModuleScript) :: any
local DAUER: number = CFG.DAUER
local remote = ordner:WaitForChild("Ausloesen") :: RemoteEvent
local ich = Players.LocalPlayer

local V, C, RGB = Vector3.new, CFrame.new, Color3.fromRGB

local DUNKEL = RGB(26, 14, 24) -- Kontur
local GLUTROT = RGB(255, 190, 90) -- Kontur, wenn etwas glüht
local WEISS = RGB(255, 252, 246)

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

-- Modelle und Texturen aus src/daten -----------------------------------------
local BLOCK = Enum.PartType.Block
local NEON, GLATT = Enum.Material.Neon, Enum.Material.SmoothPlastic
local buehne: Instance

local function grund(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
end
local function teil(form: Enum.PartType, groesse: Vector3, farbe: Color3): Part
	local p = Instance.new("Part")
	p.Shape = form
	p.Size = groesse
	p.Color = farbe
	p.Material = NEON
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	grund(p)
	p.Parent = buehne
	return p
end

local function entpacke(text: string): buffer
	local wert = {}
	for i = 1, 64 do
		wert[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i)] = i - 1
	end
	local aus = buffer.create(#text // 4 * 3)
	local o = 0
	for i = 1, #text, 4 do
		local a, b, c, d = string.byte(text, i, i + 3)
		local v = wert[a] * 262144 + wert[b] * 4096 + (wert[c] or 0) * 64 + (wert[d] or 0)
		buffer.writeu8(aus, o, v // 65536)
		buffer.writeu8(aus, o + 1, v // 256 % 256)
		buffer.writeu8(aus, o + 2, v % 256)
		o += 3
	end
	return aus
end

type Netz = { ao: { Color3 }?, v: { Vector3 }, n: { Vector3 }, g: { Vector3 }, uv: { Vector2 }, t: { number } }
type Vorlage = { p: BasePart, mitte: Vector3, s: Vector3 }
type Bild = { bild: EditableImage, inhalt: Content, puffer: buffer, b: number, h: number }

local netze: { [string]: Netz } = {}
local bilder: { [string]: Bild } = {}
local vorlagen: { [string]: Vorlage } = {}

local function ladeNetz(d: any): Netz
	local roh = entpacke(d.d)
	local n: number, m: number = d.n, d.t
	local ohneBild = d.fl == 3 -- einfarbige Flächen brauchen keine Texturlage
	local ab = if ohneBild then n * 6 else n * 10
	local netz: Netz = {
		v = table.create(n) :: { Vector3 }, n = table.create(n) :: { Vector3 },
		uv = table.create(n) :: { Vector2 }, t = table.create(m * 3) :: { number }, g = table.create(n) :: { Vector3 },
	}
	local function zahl(o: number, lo: number, hi: number): number
		return lo + buffer.readu16(roh, o) / 65535 * (hi - lo)
	end
	for i = 0, n - 1 do
		netz.v[i + 1] = V(zahl(i * 6, d.lo[1], d.hi[1]), zahl(i * 6 + 2, d.lo[2], d.hi[2]), zahl(i * 6 + 4, d.lo[3], d.hi[3]))
		netz.uv[i + 1] = if ohneBild then Vector2.zero else Vector2.new(zahl(n * 6 + i * 4, d.ul[1], d.uh[1]), zahl(n * 6 + i * 4 + 2, d.ul[2], d.uh[2]))
		netz.n[i + 1] = V(0, 0, 0)
	end
	for i = 0, m * 3 - 1 do
		netz.t[i + 1] = buffer.readu16(roh, ab + i * 2) + 1
	end
	if d.ao == 1 then -- eingebackene Schatten als Punktfarbe
		local ao = table.create(n) :: { Color3 }
		for i = 0, n - 1 do
			local h = (buffer.readu8(roh, n * 10 + m * 6 + i) / 255)
			ao[i + 1] = Color3.new(h, h, h)
		end
		netz.ao = ao
	end
	-- Punkte an derselben Stelle teilen sich eine Normale, sonst sieht man Texturnähte
	local ort = table.create(n) :: { number }
	local summe: { [number]: Vector3 } = {}
	for i = 0, n - 1 do
		ort[i + 1] = buffer.readu16(roh, i * 6) + buffer.readu16(roh, i * 6 + 2) * 65536 + buffer.readu16(roh, i * 6 + 4) * 4294967296
	end
	for i = 1, m * 3, 3 do
		local a, b, c = netz.t[i], netz.t[i + 1], netz.t[i + 2]
		local k = (netz.v[b] - netz.v[a]):Cross(netz.v[c] - netz.v[a])
		for _, e in { a, b, c } do
			netz.n[e] += k
			summe[ort[e]] = (summe[ort[e]] or V(0, 0, 0)) + k
		end
	end
	local function eine(k: Vector3): Vector3
		return if k.Magnitude > 1e-9 then k.Unit else V(0, 1, 0)
	end
	for i = 1, n do
		local glatt = eine(summe[ort[i]] or V(0, 0, 0))
		netz.g[i] = glatt -- weiche Normale, auch für die Hülle
		netz.n[i] = if d.fl == 1 then eine(netz.n[i]) elseif d.fl == 2 then V(0, 1, 0) else glatt
	end
	return netz
end

-- rand > 0: umgestülpte, etwas größere Hülle. Sichtbar ist nur ihr Rand = Glutkontur.
local function vorlage(name: string, rand: number): Vorlage
	local key = name .. "|" .. rand
	if vorlagen[key] then
		return vorlagen[key]
	end
	local d = netze[name]
	local em = AssetService:CreateEditableMesh()
	assert(em, "Speicher für Modelle voll")
	local punkte = table.create(#d.v) :: { Vector3 }
	local lo, hi = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9)
	for i, v in d.v do
		local q = v + d.g[i] * rand
		punkte[i] = q
		lo = V(math.min(lo.X, q.X), math.min(lo.Y, q.Y), math.min(lo.Z, q.Z))
		hi = V(math.max(hi.X, q.X), math.max(hi.Y, q.Y), math.max(hi.Z, q.Z))
	end
	local mitte = (lo + hi) / 2
	local vi, ni, ui, ci = {}, {}, {}, {}
	local ao = if rand == 0 then d.ao else nil
	for i, q in punkte do
		vi[i] = em:AddVertex(q - mitte)
		ni[i] = em:AddNormal(d.n[i])
		ui[i] = em:AddUV(d.uv[i])
		if ao then
			ci[i] = em:AddColor(ao[i], 1)
		end
	end
	for i = 1, #d.t, 3 do
		local a, b, c = d.t[i], d.t[i + 1], d.t[i + 2]
		if rand > 0 then
			b, c = c, b
		end
		local f = em:AddTriangle(vi[a], vi[b], vi[c])
		em:SetFaceNormals(f, { ni[a], ni[b], ni[c] })
		em:SetFaceUVs(f, { ui[a], ui[b], ui[c] })
		if ao then
			em:SetFaceColors(f, { ci[a], ci[b], ci[c] })
		end
	end
	local p = AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
	grund(p)
	vorlagen[key] = { p = p, mitte = mitte, s = hi - lo }
	return vorlagen[key]
end

local function ladeBild(d: any): Bild
	local wert, pal = {}, {}
	for i = 1, 64 do
		wert[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i)] = i - 1
		pal[i - 1] = tonumber(string.sub(d.pal, i * 8 - 1, i * 8) .. string.sub(d.pal, i * 8 - 3, i * 8 - 2) .. string.sub(d.pal, i * 8 - 5, i * 8 - 4) .. string.sub(d.pal, i * 8 - 7, i * 8 - 6), 16)
	end
	local puffer = buffer.create(d.b * d.h * 4)
	for i = 0, d.b * d.h - 1 do
		buffer.writeu32(puffer, i * 4, pal[wert[string.byte(d.d, i + 1)]] :: number)
	end
	local bild = AssetService:CreateEditableImage({ Size = Vector2.new(d.b, d.h) })
	assert(bild, "Speicher für Texturen voll")
	bild:WritePixelsBuffer(Vector2.zero, Vector2.new(d.b, d.h), puffer)
	return { bild = bild, inhalt = Content.fromObject(bild), puffer = puffer, b = d.b, h = d.h }
end

-- Dicke der Kontur je Form
local RAND: { [string]: number } = {
	hut = 0.03, hut_gold = 0.02, stab = 0.016, stab_gold = 0.016, k_leib = 0.012, k_fluegel = 0.012,
	deckel = 0.10, ecken = 0.10, schliesse = 0.10, ruecken = 0.10, leiter = 0.08, stapel = 0.05, globus = 0.06, globusfuss = 0.05, leuchter = 0.03, fensterrahmen = 0.004,
}
local GLANZ: { [string]: boolean } = { luesterglas = true } -- einfarbig, aber beleuchtet

local zustand = "laedt"
local function ladeAlles()
	local alles: { [string]: any } = {}
	for _, m in (ordner:WaitForChild("Daten") :: Instance):GetChildren() do
		if m:IsA("ModuleScript") then
			for name, d in (require(m) :: any) do
				alles[name] = d
			end
		end
	end
	for name, d in alles do
		if d.art then
			local rest = { d.d } -- lange Daten liegen in mehreren Modulen
			for i = 2, d.st do
				rest[i] = alles[name .. "__" .. i].d
			end
			d.d = table.concat(rest)
			do
				if d.art == "netz" then
					netze[name] = ladeNetz(d)
				else
					bilder[string.sub(name, 6)] = ladeBild(d) -- ohne "bild_"
				end
				d.d = nil
				task.wait() -- Spiel ruckelt beim Laden nicht
			end
		end
	end
	for name in netze do
		vorlage(name, 0)
		task.wait()
		if RAND[name] then
			vorlage(name, RAND[name])
			task.wait()
		end
	end
end

-- Eine Form aus Körper und Kontur
type Form = (cf: CFrame, s: Vector3, tr: number, hitze: number?, neu: Color3?) -> ()
local function form(name: string, textur: string?, farbe: Color3?, ohneRand: boolean?, randFarbe: Color3?): Form
	local teile: { { any } } = {}
	local function dazu(v: Vorlage, f: Color3, art: string): MeshPart
		local p = v.p:Clone() :: MeshPart
		p.Color = f
		p.Material = if art ~= "rand" and (textur or GLANZ[name]) then GLATT else NEON
		if art ~= "rand" and textur then
			p.TextureContent = bilder[textur].inhalt
			p.Reflectance = if textur == "gold" then 0.18 elseif textur == "leder_t" or textur == "deckel_t" or textur == "deckel_leer" then 0.05 else 0 -- Metall spiegelt
			p.CastShadow = art == "koerper"
		end
		p.Parent = buehne
		table.insert(teile, { p, v.mitte, v.s, art })
		return p
	end
	local haut = if textur then (farbe or Color3.new(1, 1, 1)) else (farbe or WEISS)
	dazu(vorlage(name, 0), haut, "koerper")
	if RAND[name] and not ohneRand then
		dazu(vorlage(name, RAND[name]), randFarbe or DUNKEL, "rand")
	end
	local alteHitze = -1
	return function(cf: CFrame, s: Vector3, tr: number, hitze: number?, neu: Color3?)
		local h = hitze or 0
		for _, t in teile do
			local p: MeshPart = t[1]
			if tr >= 0.99 then
				if p.Transparency ~= 1 then
					p.Transparency = 1
				end
				continue
			end
			local gr: Vector3 = t[3] * s
			p.Size = V(math.max(gr.X, 0.05), math.max(gr.Y, 0.05), math.max(gr.Z, 0.05))
			p.CFrame = cf * C(t[2] * s)
			p.Transparency = if t[4] == "rand" and tr > 0.02 then 1 else tr
			if t[4] == "rand" and h ~= alteHitze then
				p.Color = (randFarbe or DUNKEL):Lerp(GLUTROT, h)
			elseif neu and t[4] ~= "rand" then
				p.Color = neu
			end
		end
		alteHitze = h
	end
end

local function eins(x: number): Vector3
	return V(x, x, x)
end
-- Bild, das immer zur Kamera schaut (Wolken, Staub, Schein)
type Sprite = (pos: Vector3, groesse: number, tr: number, dreh: number, hoehe: number?, neu: Color3?) -> ()
local function sprite(bildName: string, farbe: Color3, hell: number): Sprite
	local anker = teil(BLOCK, V(0.05, 0.05, 0.05), WEISS)
	local bg = Instance.new("BillboardGui")
	bg.Adornee = anker
	bg.LightInfluence = 0
	bg.Brightness = hell
	bg.MaxDistance = 0
	bg.ClipsDescendants = false
	bg.Enabled = false
	bg.Parent = anker
	local bild = Instance.new("ImageLabel")
	bild.BackgroundTransparency = 1
	bild.Size = UDim2.fromScale(1, 1)
	bild.ImageContent = bilder[bildName].inhalt
	bild.ImageColor3 = farbe
	bild.Parent = bg
	return function(pos: Vector3, groesse: number, tr: number, dreh: number, hoehe: number?, neu: Color3?)
		local an = tr < 0.99 and groesse > 0.05
		bg.Enabled = an
		if an then
			anker.CFrame = C(pos)
			bg.Size = UDim2.fromScale(groesse, hoehe or groesse)
			bild.ImageTransparency = tr
			bild.Rotation = dreh
			if neu then
				bild.ImageColor3 = neu
			end
		end
	end
end

-- Lichtfleck, der flach auf dem Boden liegt
local function bodenbild(bildName: string, farbe: Color3, hell: number, viertel: boolean?): (CFrame, number, number) -> ()
	local platte = teil(BLOCK, V(1, 0.05, 1), farbe)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.LightInfluence = 0
	sg.Brightness = hell
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(1024, 1024)
	sg.Enabled = false
	sg.Parent = platte
	local teile: { ImageLabel } = {}
	for i = 1, if viertel then 4 else 1 do
		local bild = Instance.new("ImageLabel")
		bild.BackgroundTransparency = 1
		bild.Size = if viertel then UDim2.fromScale(0.5, 0.5) else UDim2.fromScale(1, 1)
		bild.Position = UDim2.fromScale(if viertel and (i == 1 or i == 4) then 0.5 else 0, if viertel and i <= 2 then 0.5 else 0)
		bild.Rotation = (i - 1) * 90
		bild.ImageContent = bilder[bildName].inhalt
		bild.ImageColor3 = farbe
		bild.Parent = sg
		teile[i] = bild
	end
	return function(cf: CFrame, groesse: number, tr: number)
		local an = tr < 0.99 and groesse > 0.1
		sg.Enabled = an
		if an then
			platte.CFrame = cf
			platte.Size = V(groesse, 0.05, groesse)
			for _, bild in teile do
				bild.ImageTransparency = tr
			end
		end
	end
end

-- Aufrechte Bildtafel, die sich wie ein Pinselzug aufdecken lässt. Ihre Blickrichtung (-Z) zeigt zum Betrachter.
-- auf: sichtbarer Anteil 0..1; seite: "x" von links, "y" von unten, "o" von oben
type Karte = (cf: CFrame, b: number, h: number, tr: number, auf: number?, seite: string?, neu: Color3?) -> ()
local function karte(bildName: string, farbe: Color3, hell: number?): Karte
	local platte = teil(BLOCK, V(1, 1, 0.05), farbe)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.LightInfluence = 0
	sg.Brightness = hell or 1
	sg.MaxDistance = 5000
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(1024, 1024)
	sg.Enabled = false
	sg.Parent = platte
	local fenster = Instance.new("Frame")
	fenster.BackgroundTransparency = 1
	fenster.ClipsDescendants = true
	fenster.Size = UDim2.fromScale(1, 1)
	fenster.Parent = sg
	local bild = Instance.new("ImageLabel")
	bild.BackgroundTransparency = 1
	bild.Size = UDim2.fromScale(1, 1)
	bild.ImageContent = bilder[bildName].inhalt
	bild.ImageColor3 = farbe
	bild.Parent = fenster
	return function(cf: CFrame, b: number, h: number, tr: number, auf: number?, seite: string?, neu: Color3?)
		local a = auf or 1
		local an = tr < 0.99 and a > 0.002 and b > 0.05 and h > 0.05
		sg.Enabled = an
		if an then
			platte.CFrame = cf
			platte.Size = V(b, h, 0.05)
			bild.ImageTransparency = tr
			if neu then
				bild.ImageColor3 = neu
			end
			if seite == "y" then
				fenster.Position, fenster.Size = UDim2.fromScale(0, 1 - a), UDim2.fromScale(1, a)
				bild.Position, bild.Size = UDim2.fromScale(0, 1 - 1 / a), UDim2.fromScale(1, 1 / a)
			elseif seite == "o" then
				fenster.Position, fenster.Size = UDim2.fromScale(0, 0), UDim2.fromScale(1, a)
				bild.Position, bild.Size = UDim2.fromScale(0, 0), UDim2.fromScale(1, 1 / a)
			else
				fenster.Position, fenster.Size = UDim2.fromScale(0, 0), UDim2.fromScale(a, 1)
				bild.Position, bild.Size = UDim2.fromScale(0, 0), UDim2.fromScale(1 / a, 1)
			end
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
-- Zeitplan ---------------------------------------------------------------------
local GRIFF: number, ZU: number = CFG.ERSTARREN, CFG.EINSCHLAG
local WURF, LIEGT, AUF, PAPIER = 2.40, 3.00, 3.32, 3.95 -- das Buch fliegt, liegt da, springt auf, die Gegner landen als Papierfiguren
local WALD, WOLF, SCHNAPP = 4.18, 5.20, 5.95 -- erste Seite: der Wald klappt auf, der Wolf kommt
local BLATT, SCHLOSS = 6.55, 7.15 -- umblättern, zweite Seite
local KRAN, REITEN, WIRBEL = 8.35, 8.75, 9.55 -- die Kraniche falten sich, der Zauberer fliegt, der Wirbel
local ENDE = 10.75 -- das Buch klappt langsam zu
local KLEIN, HAND, BORD, SCHLUSS = 12.55, 13.35, 14.45, 15.75 -- es schrumpft, liegt in der Hand, steht im Bord
local FERN = -CFG.ENTFERNUNG
local SB = 58 -- Breite einer Seite

local GOLD_L, WARM = RGB(255, 206, 104), RGB(255, 176, 84)

-- Posen: Winkel in Grad (x,y,z). Arm: x=90 zeigt nach vorne, x=180 nach oben, z zur Seite.
type Pose = { [string]: { number } }
local STEHEN: Pose = {
	root = { 0, 0, 0 }, ra = { 0, 0, 0 }, la = { 0, 0, 0 }, rb = { 0, 0, 0 }, lb = { 0, 0, 0 },
	kopf = { 0, 0, 0 }, re = { 0, 0, 0 }, le = { 0, 0, 0 }, tief = { 0 }, vor = { 0 }, pin = { 0, 0, 0 },
}
local function pose(werte: Pose): Pose
	local p = table.clone(STEHEN)
	for k, v in werte do
		p[k] = v
	end
	return p
end
-- pin hält hier die Neigung des Zauberstabs (x vor/zurück, z zur Seite)
local WARTEN = pose({ root = { 0, 6, 0 }, ra = { 18, 0, 14 }, la = { 58, 0, 8 }, rb = { 3, 0, 5 }, lb = { -4, 0, -7 }, kopf = { -12, 12, 0 }, pin = { -40, 0, -10 } })
local HEBEN = pose({ root = { 6, -12, 0 }, ra = { 150, 0, 34 }, la = { 64, 0, 6 }, rb = { 8, 0, 8 }, lb = { -10, 0, -9 }, kopf = { 4, 8, 0 }, pin = { 24, 0, -34 } })
local TIPPEN = pose({ root = { -10, 18, 0 }, ra = { 74, 0, -26 }, la = { 60, 0, 4 }, rb = { 12, 0, 9 }, lb = { -14, 0, -11 }, kopf = { -10, 10, 0 }, tief = { 0.12 }, pin = { -50, 0, 52 } })
local AUSHOLEN = pose({ root = { 10, 34, 0 }, ra = { 40, 0, 50 }, la = { 120, 0, -40 }, rb = { -12, 0, 10 }, lb = { 22, 0, -10 }, kopf = { 0, -26, 0 }, pin = { -20, 0, -50 } })
local WERFEN = pose({ root = { -26, -30, 0 }, ra = { -20, 0, 40 }, la = { 88, 0, 10 }, rb = { 40, 0, 10 }, lb = { -34, 0, -10 }, kopf = { 18, 22, 0 }, tief = { 0.5 }, pin = { -30, 0, -40 } })
local ZEIGEN = pose({ root = { -8, 10, 0 }, ra = { 92, 0, 8 }, la = { -20, 0, -32 }, rb = { 14, 0, 9 }, lb = { -16, 0, -10 }, kopf = { 2, -4, 0 }, tief = { 0.1 }, pin = { -84, 0, 0 } })
local REITER = pose({ root = { -6, 0, 0 }, ra = { 132, 0, 30 }, la = { 62, 0, -56 }, rb = { 26, 0, 16 }, lb = { -26, 0, -16 }, kopf = { 0, 0, 0 }, tief = { 0.35 }, pin = { -20, 0, -20 } })
local RUEHREN = pose({ root = { -10, -14, 4 }, ra = { 98, 0, -14 }, la = { 80, 0, -70 }, rb = { 30, 0, 16 }, lb = { -30, 0, -16 }, kopf = { -8, 8, 0 }, tief = { 0.45 }, pin = { -70, 0, 20 } })
local OFFEN = pose({ root = { 8, 0, 0 }, ra = { 88, 0, 82 }, la = { 88, 0, -82 }, rb = { 18, 0, 14 }, lb = { -18, 0, -14 }, kopf = { 0, 0, 0 }, tief = { 0.2 }, pin = { -10, 0, -80 } })
local KLATSCH = pose({ root = { -16, 0, 0 }, ra = { 88, 0, -14 }, la = { 88, 0, 14 }, rb = { 26, 0, 14 }, lb = { -26, 0, -14 }, kopf = { -6, 0, 0 }, tief = { 0.4 }, pin = { 10, 0, 0 } })
local FANGEN = pose({ root = { 4, 14, 0 }, ra = { 24, 0, 18 }, la = { 84, 0, 4 }, rb = { 6, 0, 8 }, lb = { -8, 0, -10 }, kopf = { 4, 8, 0 }, pin = { -40, 0, -12 } })
local LESEN = pose({ root = { 2, 10, 0 }, ra = { 60, 0, -10 }, la = { 66, 0, 4 }, rb = { 4, 0, 7 }, lb = { -6, 0, -9 }, kopf = { -12, 10, 0 }, pin = { -30, 0, 30 } })
local HUT = pose({ root = { -6, 16, 0 }, ra = { 146, 0, 4 }, la = { -14, 0, -26 }, rb = { 8, 0, 10 }, lb = { -10, 0, -12 }, kopf = { -10, -8, 0 }, pin = { 60, 0, 30 } })
local STOLZ = pose({ root = { 4, 14, 0 }, ra = { 60, 0, 40 }, la = { 14, 0, -30 }, rb = { 5, 0, 9 }, lb = { -8, 0, -11 }, kopf = { 4, -6, 0 }, pin = { -10, 0, -26 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.25, WARTEN }, { 1.62, HEBEN }, { GRIFF - 0.10, HEBEN }, { GRIFF, TIPPEN }, { 2.02, TIPPEN }, { 2.24, AUSHOLEN }, { WURF - 0.06, AUSHOLEN }, { WURF + 0.06, WERFEN }, { 2.8, WERFEN }, { 3.1, ZEIGEN }, { 8.1, ZEIGEN },
	{ KRAN, HEBEN }, { REITEN, REITER }, { 9.5, REITER }, { 9.7, RUEHREN }, { 9.95, REITER }, { 10.2, RUEHREN }, { 10.45, REITER }, { ENDE, OFFEN }, { ZU - 0.12, OFFEN }, { ZU, KLATSCH }, { 12.4, KLATSCH }, { 12.8, STOLZ }, { HAND - 0.3, STOLZ },
	{ HAND, FANGEN }, { 13.8, FANGEN }, { 14.0, LESEN }, { BORD + 0.6, LESEN }, { BORD + 0.7, STOLZ }, { SCHLUSS + 0.15, STOLZ }, { SCHLUSS + 0.42, HUT }, { SCHLUSS + 0.80, HUT }, { SCHLUSS + 1.05, STOLZ }, { 99, STOLZ },
}

local function posiere(gelenke: { Gelenk }, t: number, ort: Vector3): CFrame
	local i = 1
	while POSEN[i + 1][1] <= t do
		i += 1
	end
	local a, b = POSEN[i], POSEN[i + 1]
	local q = rampe(t, a[1], b[1])
	local x = if b[1] - a[1] < 0.3 then raus(q) else weich(q) -- schnelle Bewegungen schnappen
	local pa: Pose, pb: Pose = a[2], b[2]
	local atem = math.sin(t * 2.2) * 1.2
	for _, g in gelenke do
		local wa, wb = pa[g.rolle], pb[g.rolle]
		local dreh = grad(wa[1], wa[2], wa[3]):Lerp(grad(wb[1], wb[2], wb[3]), x)
		if g.rolle == "ra" or g.rolle == "la" then
			dreh *= grad(atem, 0, 0)
		end
		local pos = g.basis.Position
		if g.rolle == "root" then
			pos += V(0, -mix(pa.tief[1], pb.tief[1], x), -mix(pa.vor[1], pb.vor[1], x)) + ort
		end
		g.setzen(C(pos) * dreh * g.basis.Rotation)
	end
	return grad(pa.pin[1], pa.pin[2], pa.pin[3]):Lerp(grad(pb.pin[1], pb.pin[2], pb.pin[3]), x)
end


local function schwung(x: number): number -- schnappt über das Ziel hinaus und federt zurück
	local c = 1.9
	return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2
end

-- Kamera: {Start, Ende, von, bis, Blick von, Blick bis, FOV von, FOV bis, {hochkant: Abstand, Seite}?}
local KAMERA: { { any } } = {
	{ 0, 1.12, V(34, 74, 62), V(10, 17, 27), V(0, 92, -160), V(-2, 14, -60), 74, 66, { 1.0, 0.8 } },
	{ 1.12, 2.06, V(-6.4, 4.6, -8.6), V(-4.4, 5.0, -7.4), V(-0.4, 4.9, -0.6), V(-0.6, 4.8, -0.8), 60, 54, { 1.3, 0.8 } },
	{ 2.06, WURF + 0.14, V(6.4, 6.8, 9.6), V(5.2, 5.6, 8.4), V(-3, 4, -24), V(-3, 4, -30), 66, 72, { 1.1, 0.8 } },
	{ WURF + 0.14, AUF - 0.02, V(9, 7.5, -80), V(4.5, 3.4, -73), V(0, 11, -30), V(0, 1.2, -61), 70, 60, { 1.05, 0.9 } }, -- hinter den Gegnern: das Buch kommt geflogen
	{ AUF - 0.02, WALD - 0.04, V(-34, 11, -14), V(-46, 26, 6), V(0, 14, -62), V(0, 9, -62), 80, 70, { 1.0, 0.9 } },
	{ WALD - 0.04, WOLF - 0.04, V(-15, 8.6, -30), V(-7, 7.4, -27), V(6, 8, -74), V(0, 17, -78), 76, 80, { 1.0, 0.8 } },
	{ WOLF - 0.04, SCHNAPP - 0.05, V(10, 5.6, -36), V(12, 5.0, -31), V(0, 10, -80), V(0, 27, -80), 78, 84, { 1.0, 0.8 } },
	{ SCHNAPP - 0.05, BLATT, V(-32, 15, -30), V(-37, 18, -26), V(0, 19, -68), V(0, 17, -68), 72, 76, { 1.0, 0.9 } },
	{ BLATT, SCHLOSS + 0.02, V(-6, 88, 16), V(4, 74, 14), V(0, 4, -62), V(0, 10, -64), 64, 66, { 1.0, 1 } },
	{ SCHLOSS + 0.02, 7.96, V(0, 7.5, -26), V(0, 10, -14), V(0, 18, -76), V(0, 38, -80), 84, 86, { 1.0, 1 } },
	{ 7.96, KRAN, V(-15, 28, -48), V(-10, 27, -51), V(3, 25, -71), V(2, 26, -71), 64, 58, { 1.05, 0.9 } },
	{ KRAN, REITEN, V(-5.0, 3.0, -8.2), V(-6.2, 2.8, -10.2), V(0, 5.0, 0), V(0, 5.4, 0), 62, 66, { 1.25, 0.8 } },
	{ REITEN, 9.02, V(-6.2, 2.8, -10.2), V(-13, 3, -19), V(0, 5.4, 0), V(-14, 15, 7), 66, 76, { 1.1, 1 } },
	{ 9.02, WIRBEL + 0.02, V(-11, 7.5, 15), V(-7, 5.5, 18), V(1.5, 1.5, -12), V(3, 0, -18), 74, 78, { 1.0, 0.8 } }, -- fliegt mit
	{ WIRBEL + 0.02, ENDE - 0.02, V(40, 26, -22), V(30, 34, -2), V(-3, 34, -62), V(-4, 45, -60), 76, 82, { 1.0, 0.9 } },
	{ ENDE - 0.02, 11.36, V(6, 7, 17), V(3.5, 5, 13), V(0, 3, -20), V(0, 1, -20), 80, 84, { 1.0, 0.9 } }, -- fliegt mit
	{ 11.36, KLEIN, V(-22, 6, 12), V(-30, 9, 30), V(0, 33, -50), V(0, 35, -56), 74, 78, { 1.0, 0.9 } },
	{ KLEIN, HAND + 0.12, V(-22, 8, -30), V(-7, 5.6, -11), V(0, 26, -62), V(-0.8, 5.0, -0.5), 72, 58, { 1.1, 0.8 } },
	{ HAND + 0.12, BORD, V(-3.0, 5.0, -8.2), V(-2.4, 4.9, -6.6), V(-1.0, 4.8, -1.2), V(-1.5, 4.7, -1.6), 56, 50, { 1.55, 1 } },
	{ BORD, SCHLUSS, V(-7, 18, 62), V(-3.6, 17.4, 57.6), V(0, 15.4, 40), V(0.3, 16.2, 40), 62, 53, { 1.1, 0.9 } },
	{ SCHLUSS, 99, V(4.6, 3.0, -11.4), V(3.0, 3.8, -10.2), V(0.2, 5.4, 0), V(0.2, 5.8, 0), 62, 58, { 1.25, 0.8 } },
}
local STOESSE = { { GRIFF, 0.8, 7 }, { LIEGT, 0.5, 8 }, { AUF + 0.05, 3.4, 3 }, { PAPIER, 0.8, 6 }, { WALD + 0.2, 0.8, 5 }, { WOLF + 0.25, 2.0, 3 }, { SCHNAPP + 0.12, 3.0, 4 }, { SCHLOSS, 1.4, 5 }, { SCHLOSS + 0.4, 1.2, 5 }, { REITEN, 1.2, 4 }, { ZU, 5.0, 2.6 }, { ZU + 0.55, 1.4, 6 }, { HAND, 0.6, 7 }, { BORD + 0.62, 0.7, 7 } }

local function kamera(t: number, hoch: boolean, mit: Vector3?): (CFrame, number)
	local k = KAMERA[#KAMERA]
	for _, s in KAMERA do
		if t >= s[1] and t < s[2] then
			k = s
			break
		end
	end
	local x = weich(rampe(t, k[1], math.min(k[2], DAUER)))
	local auge: Vector3 = (k[3] :: Vector3):Lerp(k[4], x)
	local blick: Vector3 = (k[5] :: Vector3):Lerp(k[6], x)
	local fov: number = mix(k[7], k[8], x)
	if mit then -- die Kamera fliegt mit
		auge += mit
		blick += mit
	end
	if hoch then -- hochkant weiter weg und mittiger
		auge = blick + (auge - blick) * V(k[9][2], 1, 1) * k[9][1]
		auge = V(auge.X, math.max(auge.Y, 1.2), auge.Z)
		fov = math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * 1.38)), 100)
	end
	local cf = CFrame.lookAt(auge, blick)
	local w = 0.4 * rampe(t, 11.0, ZU) * (if t < ZU then 1 else 0)
	for _, s in STOESSE do
		if t > s[1] then
			w += s[2] * math.exp(-(t - s[1]) * s[3])
		end
	end
	local schuettel = CFrame.Angles(math.sin(t * 71) * w * 0.011, math.sin(t * 59 + 1) * w * 0.011, math.sin(t * 47 + 2) * w * 0.009)
	return cf * schuettel * C(math.sin(t * 67) * w * 0.1, math.sin(t * 79) * w * 0.1, 0), fov
end

-- Töne aus Studios eigenen Dateien, falls kein eigener Soundtrack eingetragen ist
local KNALL_TON, WUSCH_TON, KLICK_TON = "rbxasset://sounds/impact_explosion_03.mp3", "rbxasset://sounds/Rocket whoosh 01.wav", "rbxasset://sounds/clickfast.wav"
local TOENE: { { any } } = {
	{ GRIFF, KLICK_TON, 1.4, 1.2 }, { WURF, WUSCH_TON, 1.2, 1 }, { LIEGT, KLICK_TON, 0.6, 1.4 }, { AUF, KNALL_TON, 0.8, 1.5 }, { PAPIER, KLICK_TON, 1.8, 1 }, { WALD, WUSCH_TON, 1.6, 1 }, { WALD + 0.3, KLICK_TON, 1.3, 1 }, { WOLF, KNALL_TON, 0.6, 1.4 }, { SCHNAPP + 0.1, KNALL_TON, 1.1, 1.6 },
	{ BLATT, WUSCH_TON, 0.6, 1.6 }, { SCHLOSS, KNALL_TON, 1.3, 1 }, { SCHLOSS + 0.4, KLICK_TON, 1, 1 }, { KRAN, WUSCH_TON, 1.8, 1.2 }, { REITEN, WUSCH_TON, 0.8, 1.4 }, { WIRBEL, WUSCH_TON, 0.6, 1.6 }, { ENDE, WUSCH_TON, 0.4, 1.8 }, { ZU, KNALL_TON, 0.4, 2 }, { ZU + 0.55, KLICK_TON, 0.8, 1.8 },
	{ KLEIN, WUSCH_TON, 1.3, 1 }, { HAND, KLICK_TON, 1, 1.2 }, { BORD + 0.6, KLICK_TON, 0.7, 1.4 },
}

-- Aufbau und Ablauf ------------------------------------------------------------
local stoppen: { [Model]: () -> () } = {}

local function abspielen(char: Model, basis: CFrame, zielHoehe: number)
	if stoppen[char] then
		stoppen[char]()
	end
	if zustand ~= "bereit" then
		return
	end
	local rng = Random.new(31)
	local function zufall(a: number, b: number): number
		return rng:NextNumber(a, b)
	end
	local eigene = char == ich.Character and CFG.KAMERA
	local mitBuehne = eigene and CFG.BUEHNE and math.abs(zielHoehe) < 1
	local meine = Instance.new("Folder")
	meine.Name = "MaerchenfalleEffekte"
	buehne = meine
	local ziel = basis * V(0, zielHoehe, FERN)
	local welt = basis * C(0, zielHoehe, 0) -- die Welt richtet sich nach der Höhe der Gegner

	local function achse(a: Vector3, b: Vector3): CFrame -- Tafel, um ihre Achse zur Kamera gedreht
		local hoch = (b - a).Unit
		local ri = (workspace.CurrentCamera :: Camera).CFrame.Position - a:Lerp(b, 0.4)
		ri = ri - hoch * ri:Dot(hoch)
		ri = if ri.Magnitude > 0.01 then ri.Unit else V(0, 0, 1)
		return CFrame.fromMatrix((a + b) / 2, ri:Cross(hoch), hoch, -ri)
	end
	-- Die alte Bibliothek
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local kerzen: { { w: Form, f: Form, l: Sprite, ort: Vector3, g: number, p: number } } = {}
	local staub: { { f: Sprite, x: number, y: number, z: number, g: number, p: number } } = {}
	local fenster: { Karte } = {}
	local strahlen: { { k: Karte, x: number, z: number, b: number } } = {}
	local fensterhof = sprite("schein", RGB(190, 230, 255), 1.0)
	local bordlicht = sprite("schein", RGB(255, 200, 120), 0.9)
	local function dazu(f: Form, cf: CFrame, s: Vector3?)
		table.insert(statisch, { f = f, cf = cf, s = s })
	end
	if mitBuehne then
		dazu(form("saal", "saal_t", nil, true), C(0, 0, -45), V(172, 128, 172))
		dazu(form("boden", "boden_t", nil, true), C(0, -0.06, -45), V(176, 1, 176))
		dazu(form("teppich", "teppich_t", nil, true), C(0, 0.06, -46), V(92, 1, 92))
		for i = 0, 15 do
			local a = (i + 0.5) / 16 * 6.283
			local ort = V(math.sin(a) * 148, 0, -45 + math.cos(a) * 148)
			local cf = CFrame.lookAt(ort, V(0, 0, -45)) * grad(0, 180, 0)
			for h = 0, 1 do
				if h == 0 or (i ~= 7 and i ~= 8) then
					local q = cf * C(0, 73.5 * h, 0)
					dazu(form("regal", "holz", nil, true), q)
					dazu(form(if (i + h) % 2 == 0 then "buecher1" else "buecher2", "buecher_t", nil, true), q)
				end
			end
			dazu(form("galerie", "holz", nil, true), cf * C(0, 72, 0))
			if i % 4 == 1 then
				dazu(form("leiter", "holz_hell"), cf * C(12, 0, 15))
			end
		end
		local rose = C(0, 118, -45 - 158)
		fenster = { karte("fenster", RGB(255, 255, 255), 1.15) }
		dazu(form("fensterrahmen", "gold"), rose, eins(35))
		for i = 1, 6 do
			strahlen[i] = { k = karte("lichtschacht", ({ RGB(200, 236, 255), RGB(255, 236, 190), RGB(190, 255, 226) })[i % 3 + 1], 0.9), x = -34 + 13 * i, z = -70 + 9 * (i % 3), b = 22 + 6 * (i % 2) }
		end
		for i = 1, 34 do -- schwebende Kerzen
			local a = i * 2.39996
			local r = 44 + 84 * math.sqrt(i / 34)
			kerzen[i] = { w = form("kerze", "wachs", nil, true), f = form("flamme", nil, RGB(255, 214, 120), true), l = sprite("schein", WARM, 1.3), ort = V(math.sin(a) * r, 26 + (i * 17) % 62, -50 + math.cos(a) * r), g = 1.6 + 0.5 * (i % 3), p = i * 1.7 }
		end
		for _, d in { { 40, 6, 20 }, { -44, -2, -30 }, { 74, -96, 60 }, { -78, -110, 10 }, { 60, 34, 80 }, { -58, 44, 140 } } do
			dazu(form("stapel", "buecher_t"), C(d[1], 0, d[2]) * grad(0, d[3], 0), eins(1.7))
		end
		dazu(form("globus", "globus_t"), C(-46, 0, 52) * grad(0, 40, 0), eins(1.7))
		dazu(form("globusfuss", "gold"), C(-46, 0, 52) * grad(0, 40, 0), eins(1.7))
		dazu(form("leuchter", "gold"), C(24, 0, 12), eins(2))
		dazu(form("leuchter", "gold"), C(-38, 0, 34), eins(2))
		for i, q in { V(24, 11.8, 12), V(-38, 11.8, 34) } do
			kerzen[34 + i] = { w = form("kerze", "wachs", nil, true), f = form("flamme", nil, RGB(255, 214, 120), true), l = sprite("schein", WARM, 1.3), ort = q, g = 2, p = -1 }
		end
		for i = 1, 50 do
			staub[i] = { f = sprite("schein", RGB(255, 226, 160), 1.2), x = zufall(0, 60), y = zufall(0, 40), z = zufall(0, 60), g = zufall(0.16, 0.42), p = zufall(0, 6) }
		end
	end
	local bord = { form("bord", "holz", nil, true), form("bordbuecher", "buecher_t", nil, true) }
	local fahne = form("fahne_p", "fahne_p")

	-- Hut und Zauberstab
	local hut, hutband, hutstern = form("hut", "hut_t"), form("hut_gold", "gold"), form("hutspitze", nil, RGB(255, 224, 130), true)
	local stab = { form("stab", "holz"), form("stab_gold", "gold") }
	local stabstern = form("stab_stern", nil, RGB(255, 236, 160), true)
	local stablicht, stabfunkel = sprite("schein", RGB(255, 214, 120), 1.5), sprite("strahlen", RGB(255, 236, 180), 1.7)
	local spur = {}
	for i = 1, 26 do
		spur[i] = { f = sprite(if i % 3 == 0 then "funkel" else "schein", if i % 2 == 0 then RGB(255, 236, 170) else RGB(140, 255, 214), 1.7), p = zufall(0, 1), a = i * 2.39996, r = zufall(0.2, 0.9) }
	end

	-- Das Zauberbuch
	local deckel = { voll = { form("deckel", "deckel_t"), form("deckel", "deckel_t") }, leer = { form("deckel", "deckel_leer"), form("deckel", "deckel_leer") } }
	local ruecken = form("ruecken", "leder_t")
	local ecken = { form("ecken", "gold"), form("ecken", "gold") }
	local schnitt = { form("schnitt", "schnitt_t"), form("schnitt", "schnitt_t") }
	local seiten = { { form("seite", "seite_r1", nil, true), form("seite", "seite_l1", nil, true) }, { form("seite", "seite_r2", nil, true), form("seite", "seite_l2", nil, true) } }
	local blatt: { Form } = {}
	for i = 1, 10 do
		blatt[i] = form("blatt" .. tostring(i - 1), "blatt_t", nil, true)
	end
	local schliessen = { form("schliesse", "gold"), form("schliesse", "gold") }
	local buchlicht, buchstrahl = sprite("schein", RGB(255, 206, 110), 1.3), sprite("strahlen", RGB(255, 232, 170), 1.5)
	local deckelaugen: { Sprite } = {}
	for i = 1, 10 do
		deckelaugen[i] = sprite("sonne", RGB(20, 30, 40), 1)
	end

	-- Was aus den Seiten klappt: Seite, Bild, Ort, Größe, Beginn, Schräge
	type Klapp = { f: Form, seite: number, x: number, z: number, g: number, t: number, w: number, art: string }
	local klappen: { Klapp } = {}
	local function klapp(seite: number, bild: string, x: number, z: number, g: number, z0: number, w: number?, art: string?)
		table.insert(klappen, { f = form(bild, bild), seite = seite, x = x, z = z, g = g, t = z0, w = w or 0, art = art or "klapp" })
	end
	do
		klapp(1, "w_huegel", 0, FERN - 35, 1.0, WALD + 0.02)
		klapp(1, "mond_p", -38, FERN - 33, 1.0, WALD + 0.46, 0, "stiel")
		klapp(1, "wolke_p2", 30, FERN - 33.5, 1.0, WALD + 0.52, 0, "stiel")
		klapp(1, "w_grusel", -30, FERN - 24, 0.95, WALD + 0.16, 8)
		klapp(1, "w_tanne1", 38, FERN - 25, 1.1, WALD + 0.12, -8)
		klapp(1, "w_tanne2", 20, FERN - 29, 1.0, WALD + 0.20)
		klapp(1, "w_tanne2", -15, FERN - 30, 1.05, WALD + 0.26)
		klapp(1, "w_huette", 36, FERN - 8, 0.95, WALD + 0.32, -14)
		klapp(1, "w_tanne1", -46, FERN - 9, 0.95, WALD + 0.36, 14)
		klapp(1, "w_tanne2", 50, FERN + 8, 0.75, WALD + 0.42, -18)
		klapp(1, "w_grusel", -48, FERN + 12, 0.6, WALD + 0.44, 18)
		klapp(1, "w_busch", 27, FERN + 16, 0.9, WALD + 0.48, -6)
		klapp(1, "w_busch", -25, FERN + 20, 1.0, WALD + 0.52, 6)
		klapp(2, "s_berge", 0, FERN - 35, 1.0, SCHLOSS + 0.02)
		klapp(2, "sonne_p", 38, FERN - 33.5, 1.0, SCHLOSS + 0.50, 0, "sonne")
		klapp(2, "wolke_p1", -40, FERN - 32.5, 1.0, SCHLOSS + 0.46, 0, "stiel")
		klapp(2, "wolke_p2", 14, FERN - 31.5, 0.8, SCHLOSS + 0.56, 0, "stiel")
		klapp(2, "s_turm1", 0, FERN - 26, 1.05, SCHLOSS + 0.22, 0, "turm")
		klapp(2, "s_turm2", -19, FERN - 22, 1.0, SCHLOSS + 0.30, 0, "turm")
		klapp(2, "s_turm2", 19, FERN - 22, 1.0, SCHLOSS + 0.36, 0, "turm")
		klapp(2, "s_turm3", -34, FERN - 16, 0.95, SCHLOSS + 0.42, 0, "turm")
		klapp(2, "s_turm3", 34, FERN - 16, 0.95, SCHLOSS + 0.48, 0, "turm")
		klapp(2, "s_mauer", 0, FERN - 7, 1.0, SCHLOSS + 0.10)
		klapp(2, "w_busch", 32, FERN + 6, 0.8, SCHLOSS + 0.44, -8)
		klapp(2, "w_busch", -32, FERN + 6, 0.8, SCHLOSS + 0.40, 8)
	end

	-- Der böse Wolf
	local wolf = { ruecken = form("wolf_ruecken", "wolf_ruecken"), kopf = form("wolf_kopf", "wolf_kopf"), kiefer = form("wolf_kiefer", "wolf_kiefer"), schnauze = form("wolf_schnauze", "wolf_schnauze"), tatzen = { form("wolf_tatze", "wolf_tatze"), form("wolf_tatze", "wolf_tatze") } }
	local wolfaugen = { sprite("schein", RGB(255, 220, 60), 1.5), sprite("schein", RGB(255, 220, 60), 1.5) }

	-- Kraniche aus Buntpapier
	local MUSTER = { "muster_a", "muster_b", "muster_c", "muster_d" }
	local kraniche = {}
	for i = 1, 40 do
		kraniche[i] = { v = form("k_ganz", MUSTER[i % 4 + 1]), q = form("k_quadrat", MUSTER[i % 4 + 1]), a = i * 2.39996, r = zufall(20, 58), h = zufall(12, 74), g = zufall(5.0, 8.6), p = zufall(0, 6), t = KRAN + 0.02 + 0.016 * i, w = zufall(1.0, 1.5) }
	end
	local tier = { leib = form("k_leib", "muster_a"), rechts = form("k_fluegel", "muster_a"), links = form("k_fluegel", "muster_a"), blatt = form("k_quadrat", "muster_a") }
	local freund = form("k_ganz", "muster_c")

	-- Schnipsel, Buchstaben, Staub
	local schnipsel = {}
	for i = 1, 60 do
		schnipsel[i] = { f = form("fetzen", if i % 5 == 0 then "papier" else MUSTER[i % 4 + 1]), a = i * 2.39996, v = zufall(0.5, 1.2), h = zufall(10, 46), d = zufall(200, 700), s = zufall(1.2, 3) }
	end
	local lettern = {}
	for i = 1, 40 do
		lettern[i] = { f = sprite("zeichen" .. tostring((i - 1) % 8 + 1), if i % 3 == 0 then RGB(150, 255, 220) else GOLD_L, 1.7), a = i * 2.39996, v = zufall(0.5, 1.2), h = zufall(-0.3, 1), p = zufall(0, 1), s = zufall(0.7, 1.4) }
	end
	local qualm = {}
	for i = 1, 44 do
		qualm[i] = { f = sprite(if i % 2 == 0 then "dunst" else "gischt", if i % 3 == 0 then RGB(255, 236, 196) else RGB(214, 190, 150), 1.0), a = i * 2.39996, v = zufall(0.6, 1.2), g = zufall(12, 26) }
	end
	local ringe = {}
	for i = 1, 4 do
		ringe[i] = bodenbild("ring", if i % 2 == 0 then RGB(150, 255, 220) else GOLD_L, 1.5)
	end
	local schatten = bodenbild("schein", RGB(20, 10, 16), 1)
	meine.Parent = workspace

	local gelenke = findeGelenke(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator and char == ich.Character then
		for _, sp in animator:GetPlayingAnimationTracks() do
			sp:Stop(0.1)
		end
	end
	-- Töne
	local tonAnker = teil(BLOCK, V(0.2, 0.2, 0.2), WEISS)
	tonAnker.CFrame = basis
	local toene = {}
	local liste: { { any } } = if CFG.SOUND_ID ~= "" then { { 0, CFG.SOUND_ID, 1, 1.5 } } else TOENE
	for i, d in liste do
		local s = Instance.new("Sound")
		s.SoundId = d[2]
		s.PlaybackSpeed = d[3]
		s.Volume = d[4]
		s.RollOffMaxDistance = 400
		s.Parent = tonAnker
		toene[i] = { t = d[1], s = s, lief = false }
	end

	-- Kamera, Farbe und Balken: nur für den, der den Angriff macht
	local cam = workspace.CurrentCamera :: Camera
	local altTyp, altFov = cam.CameraType, cam.FieldOfView
	local cc: ColorCorrectionEffect?, bloom: BloomEffect?, gui: ScreenGui?
	local oben: Frame?, unten: Frame?
	if eigene then
		local c2 = Instance.new("ColorCorrectionEffect")
		c2.Parent = Lighting
		cc = c2
		local b2 = Instance.new("BloomEffect")
		b2.Intensity = if mitBuehne then 0.6 else 0.2 -- helles Papier soll in fremdem Licht nicht überstrahlen
		b2.Size = 20
		b2.Threshold = if mitBuehne then 1.4 else 2.2
		b2.Parent = Lighting
		bloom = b2
		local g = Instance.new("ScreenGui")
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = 50
		local function balken(): Frame
			local f = Instance.new("Frame")
			f.BackgroundColor3 = Color3.new(0, 0, 0)
			f.BorderSizePixel = 0
			f.Size = UDim2.fromScale(1, 0)
			f.Parent = g
			return f
		end
		local o2, u2 = balken(), balken()
		u2.AnchorPoint = Vector2.new(0, 1)
		u2.Position = UDim2.fromScale(0, 1)
		oben, unten = o2, u2
		g.Parent = ich:WaitForChild("PlayerGui")
		gui = g
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
		end)
	end

	-- Nur beim Angreifer: andere Figuren sind unsichtbar (Nachbildungen spielen mit), die Map ist es während der ganzen Bühne
	local statisten: { BasePart } = {}
	local istFigur: { [Instance]: boolean } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent then
				for _, p in m.Parent:GetDescendants() do
					istFigur[p] = true
					if p:IsA("BasePart") and m.Parent ~= char then
						table.insert(statisten, p)
					end
				end
			end
		end
	end
	local landkarte: { any } = {}
	if mitBuehne then
		local wahl = OverlapParams.new()
		wahl.FilterType = Enum.RaycastFilterType.Exclude
		wahl.FilterDescendantsInstances = { char, meine }
		wahl.MaxParts = 6000
		for _, p in workspace:GetPartBoundsInBox(basis, V(1300, 700, 1300), wahl) do
			if not istFigur[p] and not p:IsA("Terrain") then
				table.insert(landkarte, p)
				for _, kind in p:GetChildren() do
					if kind:IsA("Decal") then
						table.insert(landkarte, kind)
					end
				end
			end
		end
		for _, p in landkarte do
			p.LocalTransparencyModifier = 1
		end
	end

	-- Gegner: für den Angreifer spielen Nachbildungen mit
	type Puppe = { wurzel: BasePart, teile: { { any } }, n: number, start: CFrame?, schatten: (CFrame, number, number) -> (), papier: { BasePart } }
	local puppen: { Puppe } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #puppen < 12 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1, schatten = bodenbild("schein", RGB(20, 10, 16), 1), papier = {} }
					for _, p in m.Parent:GetDescendants() do
						if p:IsA("BasePart") and p.Transparency < 0.9 then
							local q = p:Clone() :: BasePart
							for _, kind in q:GetDescendants() do
								if not kind:IsA("DataModelMesh") and not kind:IsA("SurfaceAppearance") and not kind:IsA("Decal") then
									kind:Destroy()
								end
							end
							q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch = true, false, false, false
							q.LocalTransparencyModifier = 0
							q.Parent = meine
							table.insert(k.teile, { p, q, CFrame.identity })
							local rand = q:Clone() -- cremefarbener Papierrand, erst als Papierfigur sichtbar
							rand.Color = RGB(252, 243, 220)
							rand.Material = Enum.Material.SmoothPlastic
							rand.Transparency = 1
							rand.Parent = meine
							table.insert(k.papier, rand)
						end
					end
					table.insert(puppen, k)
				end
			end
		end
	end
	local sichtbar = true
	local function zeigeGegner(an: boolean)
		if sichtbar ~= an then
			sichtbar = an
			for _, p in statisten do
				p.LocalTransparencyModifier = if an then 0 else 1
			end
		end
	end

	-- Tageslicht so drehen, dass es von schräg vorne oben auf die Bühne fällt
	local tag = { b = Lighting.Brightness, a = Lighting.Ambient, o = Lighting.OutdoorAmbient, f = Lighting.ColorShift_Top, z = Lighting.ClockTime, g = Lighting.GeographicLatitude, n = Lighting.FogEnd, luft = Lighting:FindFirstChildOfClass("Atmosphere"), ed = Lighting.EnvironmentDiffuseScale, es = Lighting.EnvironmentSpecularScale }
	if mitBuehne then
		pcall(function()
			local wunsch = basis:VectorToWorldSpace(V(-0.42, 0.72, 0.55).Unit)
			local beste, zeit, breite = -2, tag.z, tag.g
			for z = 8, 16 do
				for g = -60, 60, 15 do
					Lighting.ClockTime = z
					Lighting.GeographicLatitude = g
					local p = Lighting:GetSunDirection():Dot(wunsch)
					if p > beste then
						beste, zeit, breite = p, z, g
					end
				end
			end
			Lighting.ClockTime, Lighting.GeographicLatitude = zeit, breite
			Lighting.FogEnd = 100000
			if tag.luft then
				tag.luft.Parent = nil -- drinnen gibt es keinen Dunst
			end
			Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.8, 0.35
		end)
	end

	-- Marke
	local WEG = C(0, -600, 0)
	local gebaut = false
	local function buckel(t: number, a: number, b: number, rand: number): number -- weich an, weich aus
		return weich(rampe(t, a, a + rand)) * (1 - weich(rampe(t, b - rand, b)))
	end
	local function seitenhoehe(x: number): number -- Wölbung der Buchseiten, wie im Modell
		local q = math.abs(x)
		return 2.8 + 1.5 * math.exp(-((q - 7) / 9) ^ 2) * math.min(q / 3, 1)
	end
	-- Buch: Lage, Größe, Öffnung (1 = flach aufgeschlagen, 0 = zu)
	local HOCH = CFrame.fromMatrix(V(0, 0, 0), V(0, 0, -1), V(-1, 0, 0), V(0, 1, 0)) -- Titelbild aufrecht, zur Kamera
	local function reiter(t: number): Vector3
		if t < REITEN then
			return V(0, 0, 0)
		elseif t < ENDE then
			local x = rampe(t, REITEN, WIRBEL + 0.15)
			local y = weich(rampe(t, REITEN, REITEN + 0.75))
			return V(-24 * math.sin(x * math.pi) ^ 2 + 2 * math.sin(t * 2), 46 * y + 1.6 * math.sin(t * 5) * y, 26 * math.sin(x * 2.2) * (1 - x) - 6 * x)
		elseif t < 12.3 then
			local x = weich(rampe(t, ENDE, ENDE + 0.5))
			local auf = V(2 * math.sin(t * 2), 46 + 1.6 * math.sin(t * 5), -6)
			return auf:Lerp(V(0, 34 + 1.2 * math.sin(t * 5), 6), x)
		end
		local x = weich(rampe(t, 12.3, 13.0))
		return V(0, (34 + 1.2 * math.sin(t * 5)) * (1 - x), 6 * (1 - x))
	end
	local HANDORT = V(-3.1, 4.4, -2.0)
	local LESEORT = V(-1.55, 3.55, -2.5)
	local function buch(t: number): (CFrame, number, number)
		if t < 2.10 then -- schwebt aufgeschlagen vor dem Zauberer
			return C(LESEORT + V(0, 0.10 * math.sin(t * 2.6), 0)) * grad(26, -8, 0), 0.030, 0.94 - 0.05 * math.sin(t * 3)
		elseif t < WURF then
			local x = weich(rampe(t, 2.10, 2.30))
			return (C(LESEORT) * grad(26, -8, 0)):Lerp(C(-2.2, 7.4, 1.2) * grad(0, 40, 90), x), 0.030 + 0.006 * x, 0.94 * (1 - x)
		elseif t < LIEGT then
			local x = rampe(t, WURF, LIEGT)
			return C(mix(-2.2, 0, x), mix(7.4, 0.5, x) + 34 * x * (1 - x), mix(1.2, FERN, x)) * grad(0, 40 + 50 * x, 90 + 1080 * x), 0.036 + 0.014 * x, 0
		elseif t < AUF then
			local w = 6 * math.sin(t * 60) * rampe(t, AUF - 0.16, AUF)
			local p = math.sin(math.pi * rampe(t, LIEGT, LIEGT + 0.14)) * 0.8
			return C(0, 0.3 + p, FERN) * grad(0, 90 + w, 90), 0.05, 0
		elseif t < ENDE then
			local x = schwung(rampe(t, AUF, AUF + 0.30))
			local g = weich(rampe(t, AUF, AUF + 0.24))
			return (C(0, 0.5, FERN) * grad(0, 90 * (1 - g), 90 * (1 - g))):Lerp(C(0, 1.7, FERN), g), math.max(mix(0.05, 1, x), 0.05), weich(rampe(t, AUF + 0.05, AUF + 0.30))
		elseif t < KLEIN then
			local x = rampe(t, ENDE + 0.05, ZU)
			local o = 1 - (0.44 * weich(rampe(x, 0, 0.72)) + 0.56 * rampe(x, 0.72, 1) ^ 2.2)
			local h = 3.2 * math.sin(math.pi * rampe(t, ZU, ZU + 0.30)) * (if t > ZU then 1 else 0)
			return C(0, 1.7 + h, FERN) * grad(0, 0, 2.2 * math.sin((t - ZU) * 26) * math.exp(-math.max(t - ZU, 0) * 5) * (if t > ZU then 1 else 0)), 1, o
		elseif t < BORD then
			local x = weich(rampe(t, KLEIN, HAND))
			local a = C(0, 1.7, FERN)
			local b = C(HANDORT + V(0.98, -0.12 + 0.05 * math.sin(t * 3), -0.1)) * grad(0, mix(720, -12, x), 0) * HOCH
			local p = a.Position:Lerp(b.Position, x) + V(0, 16 * math.sin(math.pi * x), 0)
			return CFrame.new(p) * a.Rotation:Lerp(b.Rotation, x), mix(1, 0.036, 1 - (1 - x) ^ 2.4), 0
		end
		local x = raus(rampe(t, BORD + 0.10, BORD + 0.60))
		local z = mix(66, 42.6, x)
		return C(-0.02, 10.05 + 3.9 + 1.2 * (1 - x), z - 0.4) * grad(0, 180, 0) * CFrame.fromMatrix(V(0, 0, 0), V(1, 0, 0), V(0, 0, 1), V(0, -1, 0)) * grad(0, 0, 0), 0.10, 0
	end
	local function buchHaelfte(b: CFrame, s: number, o: number, links: boolean): CFrame
		return b * (if links then grad(0, 180, 0) else CFrame.identity) * C(2.75 * (1 - o) * s, 0, 0) * grad(0, 0, 90 * (1 - o))
	end

	local function zeichneWelt(t: number, camPos: Vector3)
		if mitBuehne then
			if not gebaut then
				gebaut = true
				for _, s in statisch do
					s.f(basis * s.cf, s.s or eins(1), 0)
				end
				fenster[1](basis * C(0, 118, -45 - 157.6) * grad(0, 180, 0), 66, 66, 0)
				fensterhof(basis * V(0, 118, -196), 150, 0.62, 0)
				for i, s in strahlen do
					local oben, unten = basis * V(s.x * 0.5, 118 + 10 * math.sin(i * 2), -196), basis * V(s.x * 1.6, -4, s.z + 60)
					s.k(achse(unten, oben), s.b, (oben - unten).Magnitude, 0.80)
				end
			end
			for _, k in kerzen do
				local still = k.p < 0
				local ort = k.ort + (if still then V(0, 0, 0) else V(0, 1.4 * math.sin(t * 1.3 + k.p), 0))
				local fl = 1 + 0.12 * math.sin(t * 13 + k.p * 3) + 0.06 * math.sin(t * 29 + k.p)
				k.w(basis * C(ort), V(1.5, 1.7, 1.5) * k.g, 0)
				k.f(basis * C(ort + V(0, 2.9 * (1 - fl) * k.g, 0)) * C(0, (1.7 - 1.45) * 2 * k.g, 0), V(1.7, 1.45 * fl, 1.7) * k.g, 0)
				k.l(basis * (ort + V(0, 4.3 * k.g, 0)), 9.5 * k.g * fl, 0.45, 0)
			end
			local cpos = basis:PointToObjectSpace(camPos)
			for i, f in staub do
				local x = cpos.X - 30 + (f.x + 2.2 * math.sin(t * 0.5 + f.p) - cpos.X) % 60
				local y = cpos.Y - 20 + (f.y + t * 0.8 - cpos.Y) % 40
				local z = cpos.Z - 30 + (f.z + 2 * math.cos(t * 0.4 + f.p) - cpos.Z) % 60
				f.f(basis * V(x, y, z), f.g, if y < 0.3 or (V(x, y, z) - cpos).Magnitude < 4 then 1 else 0.35 + 0.35 * math.sin(t * 2 + f.p), 0)
			end
		end
		-- Wandbord mit Lücke
		local da = t > BORD - 0.05 and t < SCHLUSS
		for _, f in bord do
			f(if da then basis * C(0, 10, 40) else WEG, eins(1), if da then 0 else 1)
		end
		bordlicht(basis * V(0, 16, 37.2), 40, if da then 0.72 else 1, 0)
		local fx = schwung(rampe(t, BORD + 0.84, BORD + 1.02))
		local fj = da and t > BORD + 0.84
		fahne(if fj then basis * C(-0.05, 10.05 + 5.0 + 1.8 * fx, 40.9) * grad(0, 0, 14 * math.sin((t - BORD) * 17)) else WEG, eins(0.42), if fj then 0 else 1)
	end

	local function zeichneZauberer(t: number, kopfCf: CFrame, hand: Vector3, pin: CFrame)
		local lupf = weich(rampe(t, SCHLUSS + 0.36, SCHLUSS + 0.52)) * (1 - weich(rampe(t, SCHLUSS + 0.82, SCHLUSS + 1.02)))
		local h = kopfCf * C(0, 0.04 + 0.75 * lupf, 0.05) * grad(-4 + 16 * lupf + 2.5 * math.sin(t * 3.1), 0, -5 - 14 * lupf)
		hut(h, eins(1), 0)
		hutband(h, eins(1), 0)
		hutstern(h, eins(1), 0)
		local cf = C(hand) * basis.Rotation * pin
		for _, f in stab do
			f(cf, eins(1.15), 0)
		end
		stabstern(cf, eins(1.15), 0)
		local spitze: Vector3 = cf * V(0.03, 2.36, 0)
		local g = 0.25
		for _, z in { GRIFF, AUF, WALD, SCHLOSS, KRAN, WIRBEL, ZU, BORD + 0.6 } do
			if t >= z - 0.1 then
				g += 1.1 * math.exp(-math.max(t - z, 0) * 3.5)
			end
		end
		g = math.min(g, 1.4)
		stablicht(spitze, 1.6 + 4 * g, 0.35, 0)
		stabfunkel(spitze + (cam.CFrame.Position - spitze).Unit * 0.3, 1.2 + 3.6 * g, math.clamp(1 - g, 0, 0.9), t * 120)
		for i, q in spur do
			local x = (t * 1.6 + q.p) % 1
			local r = q.r * (0.3 + 1.6 * x)
			q.f(spitze + V(math.sin(q.a + t * 3) * r, 0.6 * x - 2.4 * x * x, math.cos(q.a + t * 3) * r), 0.34 * (1 - x), if g > 0.3 then 0.1 + 0.9 * x else 0.4 + 0.6 * x, 200 * x)
		end
	end

	local function zeichneBuch(t: number)
		local lb, s, o = buch(t)
		local b = basis * lb
		local rechts, links = buchHaelfte(b, s, o, false), buchHaelfte(b, s, o, true)
		local neu = t >= SCHLOSS + 0.01
		local satz = if neu then 2 else 1
		local voll = t > ZU
		for i, h in { rechts, links } do
			deckel.voll[i](if voll then h else WEG, eins(s), if voll then 0 else 1)
			deckel.leer[i](if voll then WEG else h, eins(s), if voll then 1 else 0)
			ecken[i](h, eins(s), 0)
			schnitt[i](h, eins(s), 0)
			for j = 1, 2 do
				seiten[j][i](if j == satz then h else WEG, eins(s), if j == satz then 0 else 1)
			end
		end
		ruecken(b, V(1 + 1.75 * (1 - o), 1, 1) * s, 0)
		-- umblättern
		local x = rampe(t, BLATT + 0.04, SCHLOSS - 0.02)
		local bl = x > 0 and t < SCHLOSS + 0.02
		local p = basis * V(0, 1.7 + 2.5, FERN)
		for i, f in blatt do
			local v = (i - 1) / 9
			local w = 180 * weich(math.clamp(x * 1.5 - 0.5 * v ^ 1.2, 0, 1))
			local cf = CFrame.new(p) * basis.Rotation * grad(0, 0, w)
			f(if bl then cf else WEG, eins(1), if bl then 0 else 1)
			p = cf * V(SB / 10, 0, 0)
		end
		-- Schließen schnappen zu
		for i, f in schliessen do
			local z = ZU + 0.42 + 0.10 * i
			local y = rein(rampe(t, z - 0.16, z))
			local ja = t > z - 0.16 and t < BORD
			f(if ja then b * C(0, (SB + 1.6 + 22 * (1 - y)) * s, (if i == 1 then 19 else -19) * s) * grad(0, 0, 90) * grad(0, -90, 0) else WEG, eins(s * 1.0), if ja then 0 else 1)
		end
		local glueh = math.exp(-math.max(t - GRIFF, 0) * 3) * (if t > GRIFF - 0.02 then 1 else 0) + buckel(t, LIEGT + 0.1, AUF + 0.35, 0.12) + 0.9 * buckel(t, WURF, LIEGT, 0.08) + 0.8 * buckel(t, KLEIN + 0.1, HAND, 0.2)
		local m = b.Position + V(0, 1.5 * s, 0)
		if t > KLEIN then
			m = b * V(0, SB / 2 * s, 0)
		end
		local vor = (cam.CFrame.Position - m).Unit * 0.4
		buchlicht(m, 5 + 60 * s * glueh, if glueh > 0.03 then 1 - 0.7 * math.min(glueh, 1) else 1, 0)
		buchstrahl(m + vor, 3 + 70 * s * glueh, if glueh > 0.03 then 1 - 0.8 * math.min(glueh, 1) else 1, t * 40)
		-- Augen der Gegner auf dem Titelbild
		for i, f in deckelaugen do
			local k = (i - 1) // 2 + 1
			local fig: { number } = ({ { -112, 46, 21 }, { -60, 26, 24 }, { 0, 10, 29 }, { 60, 26, 24 }, { 112, 46, 21 } })[k]
			local px, py = 256 + fig[1] + (if i % 2 == 0 then 0.14 else -0.14) * fig[3], 680 * 0.56 + fig[2] + 22 - 0.72 * fig[3]
			local ort = rechts * (V(px / 512 * 61.2 - 1, -1.85, (0.5 - py / 680) * 81.6) * s)
			local auf = math.sin(t * 5 + k * 2.1) < 0.86
			f(ort, 0.17 * fig[3] * 61.2 / 512 * s, if t > HAND + 0.05 and t < BORD and auf then 0 else 1, 0)
		end
	end

	local function falte(t: number, seite: number, z: number): (number, boolean) -- Winkel einer Klappfigur
		local weg = if seite == 1 then BLATT - 0.14 else ZU - 0.42
		local x = rampe(t, z, z + 0.34)
		local u = 1 - rein(rampe(t, weg, weg + (if seite == 1 then 0.16 else 0.40)))
		local a = -90 * (1 - schwung(x) * u)
		return a, x > 0.01 and u > 0.01
	end
	local function zeichneKlappen(t: number)
		for i, k in klappen do
			local a, da = falte(t, k.seite, k.t)
			local y = seitenhoehe(k.x)
			local cf = basis * C(k.x, y, k.z)
			local s = eins(k.g)
			if k.art == "stiel" or k.art == "sonne" then
				local hoch = (if k.art == "sonne" then 34 else 36) * schwung(rampe(t, k.t, k.t + 0.4))
				cf = cf * C(3 * math.sin(t * 1.4 + i), hoch + math.sin(t * 2.1 + i), 0) * grad(a, 0, if k.art == "sonne" then 12 * math.sin(t * 2.6) else 5 * math.sin(t * 1.8 + i))
			elseif k.art == "turm" then
				cf = cf * grad(a * 0.35, 0, 1.6 * math.sin((t - k.t) * 14) * math.exp(-math.max(t - k.t, 0) * 2.6))
				s = V(k.g, k.g * math.max(1 + a / 90, 0.02), k.g)
			else
				cf = cf * grad(a, k.w, 1.2 * math.sin(t * 2.2 + i * 1.3))
			end
			k.f(if da then cf else WEG, s, if da then 0 else 1)
		end
		-- Wolf
		local a, da = falte(t, 1, WOLF)
		local biss = rampe(t, SCHNAPP - 0.02, SCHNAPP + 0.12)
		local zur = rampe(t, SCHNAPP + 0.30, SCHNAPP + 0.55)
		local vor = 19 * rein(biss) * (1 - zur)
		local offen = 1
		if t > SCHNAPP + 0.05 then
			offen = math.max(1 - rampe(t, SCHNAPP + 0.05, SCHNAPP + 0.13), 0.35 * math.abs(math.sin((t - SCHNAPP) * 22)) * rampe(t, SCHNAPP + 0.2, SCHNAPP + 0.3))
		else
			offen = 0.55 + 0.45 * rampe(t, WOLF + 0.2, WOLF + 0.5) + 0.10 * math.sin(t * 9)
		end
		local atem = 1 + 0.012 * math.sin(t * 7)
		local hub = basis * C(0, seitenhoehe(0) - 0.6, FERN - 17)
		local steh = hub * grad(a, 0, 0)
		wolf.ruecken(if da then steh else WEG, V(1.05, 1.05 * atem, 1), if da then 0 else 1)
		local kopfCf = steh * C(0, 8 + 1.2 * math.sin(t * 3) - 4 * rein(biss) * (1 - zur), 2.2 + vor) * grad(14 * rein(biss) * (1 - zur), 0, 3 * math.sin(t * 2.4) * (1 - biss))
		wolf.kopf(if da then kopfCf else WEG, eins(1), if da then 0 else 1)
		wolf.kiefer(if da then kopfCf * C(0, 6.2 - 9.5 * offen, 1.1) else WEG, eins(1), if da then 0 else 1)
		wolf.schnauze(if da then kopfCf * C(0, 9.0 + 1.6 * offen, 2.6) else WEG, eins(1.0), if da then 0 else 1)
		for i, f in wolf.tatzen do
			local q = if i == 1 then 1 else -1
			f(if da then hub * C(q * 28, 1.5 + 3 * math.max(math.sin(t * 6 + i * 3), 0), 6 + vor * 0.6) * grad(a, -8 * q, 0) else WEG, eins(0.95), if da then 0 else 1)
			wolfaugen[i](kopfCf * V(q * 8.6, 27.6, 0.9), 11, if da and a > -20 then 0.55 else 1, 0)
		end
	end

	local function zeichneKraniche(t: number)
		local raum = basis * C(0, 0, FERN - 14 + 16 * weich(rampe(t, WIRBEL - 0.2, WIRBEL + 0.4)))
		for i, k in kraniche do
			local e = t - k.t
			local ja = e > 0 and t < ZU + 0.9
			local x = rampe(e, 0, 0.75)
			local w = k.a + e * (1.5 + 1.6 * rampe(t, WIRBEL, ENDE)) * k.w
			local eng = weich(rampe(t, WIRBEL, WIRBEL + 0.5)) * (1 - weich(rampe(t, ENDE - 0.1, ENDE + 0.4)))
			local hr = 14 + 0.75 * k.h
			local r = mix(k.r, 7 + 0.42 * hr + 3 * math.sin(k.p), eng) * raus(x) -- Trichter: oben weit, unten eng
			local flucht = rein(rampe(t, ENDE, ZU))
			r += 40 * flucht
			local h = mix(4, mix(k.h, hr, eng), raus(x)) + 3 * math.sin(t * 2 + k.p) + 60 * flucht
			local ort = raum * V(math.sin(w) * r, h, math.cos(w) * r)
			local vorn = raum:VectorToWorldSpace(V(math.cos(w), 0.12, -math.sin(w)))
			local cf = CFrame.lookAt(ort, ort + vorn) * grad(0, 0, 16)
			local g = k.g * (1 - 0.7 * rampe(t, ZU + 0.3, ZU + 0.9))
			local fest = rampe(e, 0.30, 0.50) -- Blatt dreht sich, dann ist es ein Kranich
			k.q(if ja and fest < 0.5 then cf * grad(700 * e, 300 * e, 0) else WEG, V(g * 1.4 * (1 - fest), g, g * 1.4), if ja and fest < 0.5 then 0 else 1)
			local da = ja and fest >= 0.5
			k.v(if da then cf else WEG, V(g * (0.86 + 0.14 * math.cos(t * 15 + k.p)), g * (0.35 + 1.15 * math.sin(t * 15 + k.p) ^ 2) * 1.0, g) * mix(0.6, 1, schwung(rampe(e, 0.38, 0.6))), if da then 0 else 1)
		end
		-- der große Kranich unter dem Zauberer
		local da = t > KRAN + 0.12 and t < 13.2
		local w = schwung(rampe(t, KRAN + 0.12, REITEN - 0.02)) * (1 - rampe(t, 12.95, 13.2))
		local o = reiter(t)
		local v = reiter(t + 0.04) - reiter(t - 0.04)
		local g = 8.5
		local neig = math.clamp(v.Y * 6, -22, 26)
		local cf = basis * C(o + V(0, -1.25, 0.6)) * grad(neig, math.clamp(-v.X * 5, -25, 25), math.clamp(-v.X * 6, -24, 24))
		local gr = V(g * math.max(w, 0.03), g * math.max(w, 0.03), g)
		tier.leib(if da then cf * C(0, -1.4, 0) else WEG, gr, if da then 0 else 1)
		local schl = 26 * math.sin(t * 8.5) + 6
		tier.rechts(if da then cf * C(0, -1.4, 0) * grad(0, 0, schl) else WEG, gr, if da then 0 else 1)
		tier.links(if da then cf * C(0, -1.4, 0) * grad(0, 180, schl) else WEG, gr, if da then 0 else 1)
		local bx = rampe(t, KRAN, KRAN + 0.16)
		local bj = bx > 0 and bx < 1
		tier.blatt(if bj then basis * C(0, 0.5, 0) * grad(0, 90 * bx, 0) else WEG, V(g * 1.2 * bx + 0.1, 1, g * 1.2 * bx + 0.1), if bj then 0 else 1)
		-- ein kleiner Kranich bleibt und setzt sich auf den Hut
		local fx = rampe(t, SCHLUSS + 0.05, SCHLUSS + 1.12)
		local fj = t > SCHLUSS + 0.02
		local kopfT = (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")) :: BasePart
		local ziel: Vector3 = kopfT.CFrame * V(-1.45, -0.10, -0.15)
		local wa = 5.5 * (1 - fx)
		local ort = ziel + basis:VectorToWorldSpace(V(math.sin(wa) * 5 * (1 - fx), 2.6 * (1 - fx) + 0.3 * math.sin(t * 8) * (1 - fx), math.cos(wa) * 5 * (1 - fx)))
		local fl = if fx < 1 then 0.35 + 1.1 * math.sin(t * 16) ^ 2 else 0.85 + 0.1 * math.sin(t * 5)
		freund(if fj then CFrame.new(ort) * basis.Rotation * grad(0, 30 + 60 * (1 - fx), 0) else WEG, V(0.85, 0.85 * fl, 0.85), if fj then 0 else 1)
	end

	local function zeichneFunken(t: number)
		for i, q in lettern do -- goldene Buchstaben: beim Zaubern, beim Aufspringen, beim Schrumpfen
			local a, d, m, r, h = GRIFF, 0.9, LESEORT, 3.2, 3
			if t > AUF - 0.05 then
				a, d, m, r, h = AUF, 1.3, V(0, 4, FERN), 46, 52
			end
			if t > ZU - 0.02 then
				a, d, m, r, h = ZU, 1.2, V(0, 40, FERN), 60, 34
			end
			local x = rampe(t, a, a + d * (0.7 + 0.3 * q.v))
			local ja = x > 0 and x < 1
			local w = q.a + 2.4 * x
			if t > WIRBEL and t < ENDE + 0.4 then
				local e = rampe(t, WIRBEL, WIRBEL + 0.3) * (1 - rampe(t, ENDE, ENDE + 0.4))
				local hh = 8 + (i * 1.9 + (t - WIRBEL) * 30) % 72
				local rr, ww = 9 + 0.44 * hh, q.a + (t - WIRBEL) * 7.5
				q.f(basis * V(math.sin(ww) * rr, hh, FERN + 2 + math.cos(ww) * rr), q.s * 3.4, 1 - 0.9 * e, 30 * math.sin(q.a + t * 4))
				continue
			end
			local ort = basis * (m + V(math.sin(w) * r * raus(x) * q.v, h * (q.h * raus(x)), math.cos(w) * r * raus(x) * q.v))
			q.f(ort, q.s * r * 0.10 + 0.25, if ja then 0.05 + 0.95 * x ^ 2.5 else 1, 30 * math.sin(q.a + t * 4))
		end
		for i, q in schnipsel do
			local a, h = AUF, 30
			if t > ZU - 0.02 then
				a, h = ZU, 74
			end
			local x = rampe(t, a, a + 1.5)
			local ja = x > 0 and x < 1
			local r = (if a == ZU then 60 else 52) * raus(x) * q.v
			if t > WIRBEL and t < ENDE + 0.4 then -- im Wirbel
				local e = rampe(t, WIRBEL, WIRBEL + 0.4) * (1 - rampe(t, ENDE, ENDE + 0.4))
				local hh = 10 + (i * 1.13 + (t - WIRBEL) * 22) % 66
				local rr, ww = 6 + 0.42 * hh, q.a + (t - WIRBEL) * 6
				q.f(basis * C(math.sin(ww) * rr, hh, FERN + 2 + math.cos(ww) * rr) * grad(q.d * t, q.d * t * 0.6, 0), eins(q.s * 0.9 * e + 0.01), if e > 0.02 then 0 else 1)
				continue
			end
			local y = math.max((if a == ZU then 40 else 4) + h * q.v * 2.4 * x * (1 - x) - (if a == ZU then 30 else 0) * x * x + q.h * 0.3, 0.6)
			q.f(if ja then basis * C(math.sin(q.a) * r, y, FERN + math.cos(q.a) * r) * grad(q.d * x, q.d * x * 0.6, q.d * x * 0.3) else WEG, eins(q.s), if ja then rampe(x, 0.85, 1) else 1)
		end
		for i, q in qualm do
			local a, r, y0 = LIEGT, 5, 0.6
			local d = 0.6
			if t > AUF - 0.01 then
				a, r, y0, d = AUF, 70, 4, 1.1
			end
			if t > ZU - 0.01 then
				a, r, y0, d = ZU, 78, 5, 1.5
			end
			local x = rampe(t, a, a + d * q.v)
			local ja = x > 0 and x < 1
			local w = raus(x) * r * q.v
			q.f(basis * V(math.sin(q.a) * w, y0 + 10 * x * r / 70, FERN + math.cos(q.a) * w), q.g * (r / 70 + 0.05) * (0.5 + raus(x)), if ja then 0.45 + 0.55 * x else 1, 40 * i + 50 * x)
		end
		for i, f in ringe do
			local z = ({ GRIFF, AUF, ZU, ZU + 0.10 })[i]
			local x = rampe(t, z, z + 0.9)
			local ja = x > 0 and x < 1
			f(basis * C(0, 0.3, if i == 1 then 0 else FERN), (if i == 1 then 26 else 240) * raus(x) + 2, if ja then 0.1 + 0.9 * x else 1)
		end
	end

	local function zeichnePuppen(t: number)
		local zahl = 0
		for _, k in puppen do
			if not k.start and t >= GRIFF then
				local lage: CFrame = k.wurzel.CFrame
				k.start = lage
				for _, q in k.teile do
					q[3] = lage:Inverse() * (q[1] :: BasePart).CFrame
				end
			end
			if not k.start then
				continue
			end
			zahl += 1
			local s: CFrame = welt:Inverse() * (k.start :: CFrame)
			local n = k.n
			local cf: CFrame = k.start :: CFrame
			local da, flach = true, 1
			local x0 = s.X
			local hoehe = s.Y
			local auf = seitenhoehe(x0) + hoehe
			if t < AUF then
				local hops = if t > LIEGT + 0.05 then math.abs(math.sin((t - LIEGT) * 24 + n)) * 0.5 else 0
				cf = welt * C(0, hops, 0) * s
			elseif t < PAPIER then
				local x = rampe(t, AUF, PAPIER)
				local y = mix(hoehe, auf, x) + (22 + 3 * math.sin(n * 2)) * 4 * x * (1 - x)
				cf = welt * C(x0, y, s.Z) * s.Rotation * grad(360 * x * (if n % 2 == 0 then 1 else -1), 0, 25 * math.sin(x * math.pi))
				flach = mix(1, 0.07, rampe(x, 0.55, 0.95))
			elseif t < SCHNAPP + 0.07 then
				flach = 0.07
				local z = PAPIER + 0.03 * n
				local e = math.max(t - z, 0)
				local wackel = 26 * math.exp(-e * 4) * math.sin(e * 24)
				local angst = rampe(t, WOLF + 0.25, WOLF + 0.45)
				local huepf = math.abs(math.sin(t * 13 + n * 1.3)) * 1.7 * angst
				cf = welt * C(x0 + 0.5 * math.sin(t * 30 + n) * angst, auf + huepf, s.Z + 4 * angst * rampe(t, WOLF + 0.3, SCHNAPP)) * C(0, -hoehe, 0) * grad(wackel, 0, 7 * math.sin(t * 17 + n) * angst) * C(0, hoehe, 0) * s.Rotation
				local sog = rein(rampe(t, SCHNAPP - 0.02, SCHNAPP + 0.07))
				cf = cf:Lerp(welt * C(x0 * 0.25, seitenhoehe(0) + 11, FERN + 1) * s.Rotation, sog)
			elseif t < SCHLOSS + 0.50 then
				da = false -- im Wolf
			elseif t < WIRBEL then
				flach = 0.07
				local x = schwung(rampe(t, SCHLOSS + 0.50 + 0.05 * zahl, SCHLOSS + 0.74 + 0.05 * zahl))
				local wink = 9 * math.sin(t * 9 + n * 2)
				cf = welt * C((zahl - 3) * 8, seitenhoehe((zahl - 3) * 8) + 17.4 + hoehe - 9 * (1 - x) + 0.7 * math.abs(math.sin(t * 8 + n)), FERN - 8.2) * grad(0, 0, wink) * s.Rotation
				da = x > 0.02
			elseif t < ZU then
				flach = 0.07
				local x = weich(rampe(t, WIRBEL, WIRBEL + 0.35))
				local w = zahl * 1.257 + (t - WIRBEL) * 7.5
				local fall = rein(rampe(t, ENDE + 0.05, ZU - 0.06))
				local h = mix(28 + 4.5 * zahl + 12 * rampe(t, WIRBEL, ENDE) + 3 * math.sin(t * 3 + n), 9, fall)
				local r = mix(15 + 1.2 * zahl, 4, fall)
				local ziel_ = welt * C(math.sin(w) * r, h, FERN + 2 + math.cos(w) * r - 2 * fall) * grad(24 * math.sin(t * 5 + n), 200 * (t - WIRBEL) + 40 * n, 260 * (t - WIRBEL))
				cf = (welt * C((zahl - 3) * 8, seitenhoehe(8) + 17.4 + hoehe, FERN - 8.2) * s.Rotation):Lerp(ziel_, x)
			else
				da = false -- im Buch
			end
			local papier = da and flach < 0.5
			local hinten = if cf:PointToObjectSpace(cam.CFrame.Position).Z > 0 then -0.14 else 0.14 -- Rand auf der abgewandten Seite
			for i, q in k.teile do
				local kopie: BasePart, orig: BasePart, rel: CFrame = q[2], q[1], q[3]
				kopie.Transparency = if da then orig.Transparency else 1
				local rand = k.papier[i]
				rand.Transparency = if papier then 0 else 1
				if da then
					local ax, ay, az = math.abs(rel.RightVector.Z), math.abs(rel.UpVector.Z), math.abs(rel.LookVector.Z)
					local gr = 1 + 0.7 * weich(rampe(t, WIRBEL, WIRBEL + 0.3))
					local g: Vector3 = orig.Size * gr
					local m = V(if ax > ay and ax > az then flach else 1, if ay >= ax and ay > az then flach else 1, if az >= ax and az >= ay then flach else 1)
					kopie.Size = V(math.max(g.X * m.X, 0.05), math.max(g.Y * m.Y, 0.05), math.max(g.Z * m.Z, 0.05))
					local p = rel.Position * gr
					kopie.CFrame = cf * CFrame.new(p.X, p.Y, p.Z * flach) * rel.Rotation
					if papier then
						rand.Size = V(if m.X < 1 then 0.05 else g.X + 0.44, if m.Y < 1 then 0.05 else g.Y + 0.44, if m.Z < 1 then 0.05 else g.Z + 0.44)
						rand.CFrame = cf * CFrame.new(p.X, p.Y, hinten) * rel.Rotation
					end
				end
			end
			k.schatten(welt * C(s.X, if t > PAPIER - 0.1 then seitenhoehe(x0) + 0.15 else 0.3, s.Z), 5, if t > GRIFF and t < AUF or (t > PAPIER - 0.1 and t < SCHNAPP) then 0.5 else 1)
		end
	end

	local function zeichne(t: number)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local mit: Vector3? = if (t >= 9.02 and t < WIRBEL + 0.02) or (t >= ENDE - 0.02 and t < 11.36) then reiter(t) else nil
			local lage, fov = kamera(t, hochkant, mit)
			if t >= KLEIN and t < HAND + 0.12 then -- das schrumpfende Buch bleibt im Bild
				local lb, s = buch(t)
				local ziel = (lb * V(0, SB / 2 * s, 0) - lage.Position).Unit
				lage = CFrame.lookAt(lage.Position, lage.Position + lage.LookVector:Lerp(ziel, 0.8))
			end
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < GRIFF)
		end
		posiere(gelenke, t, reiter(t))
		local wurzel = char:FindFirstChild("HumanoidRootPart") :: BasePart
		local rechts = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or wurzel) :: BasePart
		local kopfT = (char:FindFirstChild("Head") or wurzel) :: BasePart
		local pin = posiere({}, t, V(0, 0, 0))
		zeichneWelt(t, cam.CFrame.Position)
		zeichneZauberer(t, kopfT.CFrame, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0), pin)
		zeichneBuch(t)
		zeichneKlappen(t)
		zeichneKraniche(t)
		zeichneFunken(t)
		zeichnePuppen(t)
		schatten(basis * C(0, 0.2, 0), 6, if t < REITEN or t > 12.9 then 0.45 else 1)

		if eigene and cc then
			if mitBuehne then
				local k = 0
				for _, z in { GRIFF, AUF, WOLF, SCHLOSS, ZU } do
					if t >= z then
						k += 0.8 * math.exp(-(t - z) * 3)
					end
				end
				local wald = buckel(t, WALD, BLATT, 0.4)
				Lighting.Brightness = 1.7 + 0.8 * math.min(k, 1) - 0.35 * wald
				Lighting.Ambient = RGB(150, 126, 112):Lerp(RGB(104, 122, 160), 0.7 * wald)
				Lighting.OutdoorAmbient = RGB(152, 130, 116):Lerp(RGB(104, 122, 160), 0.7 * wald)
				Lighting.ColorShift_Top = RGB(34, 20, 4)
				Lighting.FogEnd = 100000
			if tag.luft then
				tag.luft.Parent = nil -- drinnen gibt es keinen Dunst
			end
			end
			local hell, kontrast, satt = 0, 0.14, 0.14
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { GRIFF, 0.10, 7 }, { AUF, 0.22, 5 }, { SCHNAPP + 0.12, 0.12, 6 }, { SCHLOSS, 0.10, 5 }, { KRAN, 0.10, 5 }, { ZU, 0.20, 4 }, { HAND, 0.08, 6 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, b in { { GRIFF, RGB(255, 226, 150) }, { SCHNAPP + 0.11, RGB(255, 120, 110) }, { ZU, RGB(255, 236, 190) } } :: { { any } } do
				local e = t - b[1]
				if e >= 0 and e < 0.035 then
					kontrast, satt, ton = 1.6, -1, b[2]
				end
			end
			if t >= ZU + 0.035 and t < ZU + 0.055 then
				hell, kontrast, satt = -0.1, 2.0, -1
			end
			cc.Brightness = hell
			cc.Contrast = kontrast
			cc.Saturation = satt
			cc.TintColor = ton
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			local bh = (if hochkant then 0 else 0.08) * weich(rampe(t, 0, 0.5))
			bh = mix(bh, 0.5, rein(rampe(t, DAUER - 0.34, DAUER - 0.04)))
			if oben and unten then
				oben.Size = UDim2.fromScale(1, bh)
				unten.Size = UDim2.fromScale(1, bh)
			end
		end
	end

	local start = os.clock()
	local name = "Maerchenfalle" .. tostring(start)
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
		zeigeGegner(true)
		for _, p in landkarte do
			p.LocalTransparencyModifier = 0
		end
		if eigene then
			Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top = tag.b, tag.a, tag.o, tag.f
			Lighting.ClockTime, Lighting.GeographicLatitude, Lighting.FogEnd = tag.z, tag.g, tag.n
			Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = tag.ed, tag.es
			if tag.luft then
				tag.luft.Parent = Lighting
			end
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

	-- echte Zeit -> Animationszeit (mit Zeitlupen)
	local function spielzeit(r: number): number
		for _, z in CFG.ZEITLUPEN do
			if r <= z[1] then
				return r
			elseif r < z[1] + z[2] then
				return z[1] + (r - z[1]) * z[3]
			end
			r -= z[2] * (1 - z[3])
		end
		return r
	end

	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
		local t = spielzeit(os.clock() - start)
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
			warn("Maerchenfalle:", fehler)
			aufraeumen() -- Kamera nie hängen lassen
		end
	end)
end

remote.OnClientEvent:Connect(abspielen)

-- Modelle schon beim Start bauen, damit der Angriff sofort losgeht
task.spawn(function()
	local ok, fehler = pcall(ladeAlles)
	zustand = if ok then "bereit" else "fehler"
	if not ok then
		warn("Maerchenfalle konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L3) und Knopf auf dem Handy
ContextActionService:BindAction("Maerchenfalle", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE)
ContextActionService:SetTitle("Maerchenfalle", "Buch")
