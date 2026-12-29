--!strict
-- Weltenbogen (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(24, 22, 40) -- Kontur
local GLUTROT = RGB(130, 255, 190) -- Kontur, wenn etwas glüht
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
	baum1 = 0.03, baum2 = 0.03, steinkreis = 0.03, steinplatz = 0.03, tor = 0.035, bogengriff = 0.02, juwel = 0.02, ranke = 0.012, spitze = 0.018, federn = 0.015,
	bogen1 = 0.022, bogen2 = 0.022, bogen3 = 0.022, bogen4 = 0.02, bogen5 = 0.018, bogen6 = 0.016, kristall1 = 0.014, kristall2 = 0.014, kristall3 = 0.014, kristall4 = 0.012, kristall5 = 0.012, kristall6 = 0.012,
	nadel1 = 0.008, nadel2 = 0.008, wal = 0.03, brustflosse = 0.03, obelisk = 0.005, pyramide = 0.004, wurm = 0.010, eis1 = 0.010, eis2 = 0.010, vulkan = 0.004,
	vogel = 0.045, schwinge1 = 0.03, schwinge2 = 0.03, schwinge3 = 0.03, armschwinge = 0.03, schweif = 0.03, wbaum = 0.0035, waeste = 0.0035,
}
local GLANZ: { [string]: boolean } = { pilz = true, kristall1 = true, kristall2 = true, kristall3 = true, kristall4 = true, kristall5 = true, kristall6 = true, goldspitze = true, federn = true } -- einfarbig, aber beleuchtet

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
			p.Reflectance = if textur == "eis_t" then 0.16 elseif textur == "holz" then 0.10 elseif textur == "wal_t" then 0.05 else 0 -- Metall spiegelt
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
local SEHNE, ZIEHT, SCHUSS = 2.95, 3.35, 4.6 -- Sehne erscheint, spannen, Schuss
local HEIM, RISS = 10.55, 11.05 -- zurück im Wald, das Tor am Himmel
local BAUM = 13.62 -- der Weltenbaum bricht hervor
local RUHE, SCHLUSS = 15.8, 17.2
local FERN = -CFG.ENTFERNUNG
local TOR = V(0, 27, -50) -- hier öffnet sich das erste Tor
local SPITZE = V(0, 4.22, 0.82) -- Ende des Bogens, hier hängt die Sehne

-- Farben der Elemente: Feuer, Wasser, Eis, Sonne
local FARBEN = { RGB(255, 112, 36), RGB(48, 156, 255), RGB(150, 236, 255), RGB(255, 206, 84) }
type Welt = { t0: number, t1: number, himmel: Color3, horizont: Color3, naechste: Color3, hell: number, licht: Color3, ton: Color3 }
local WELTEN: { Welt } = {
	{ t0 = 5.10, t1 = 6.45, himmel = RGB(58, 12, 18), horizont = RGB(255, 96, 28), naechste = FARBEN[2], hell = 1.7, licht = RGB(158, 86, 66), ton = RGB(70, 18, 0) },
	{ t0 = 6.45, t1 = 7.95, himmel = RGB(10, 58, 112), horizont = RGB(64, 190, 214), naechste = FARBEN[3], hell = 1.9, licht = RGB(84, 142, 172), ton = RGB(0, 24, 40) },
	{ t0 = 7.95, t1 = 9.15, himmel = RGB(70, 54, 150), horizont = RGB(170, 220, 255), naechste = FARBEN[4], hell = 2.4, licht = RGB(136, 160, 214), ton = RGB(0, 10, 40) },
	{ t0 = 9.15, t1 = HEIM, himmel = RGB(52, 150, 190), horizont = RGB(255, 214, 140), naechste = RGB(150, 255, 190), hell = 3.0, licht = RGB(170, 140, 112), ton = RGB(60, 30, 0) },
}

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
local WARTEN = pose({ root = { 0, 0, 0 }, ra = { -4, 0, 8 }, la = { -4, 0, -8 }, rb = { 0, 0, 5 }, lb = { 0, 0, -5 }, kopf = { 8, 0, 0 } })
local HEBEN = pose({ root = { 0, -24, 0 }, ra = { 6, 0, 16 }, la = { 92, 0, -4 }, rb = { -6, 0, 6 }, lb = { 8, 0, -6 }, kopf = { -2, 20, 0 } })
local FASSEN = pose({ root = { 0, -52, 0 }, ra = { 88, 0, -46 }, la = { 96, 0, -50 }, rb = { -12, 0, 12 }, lb = { 12, 0, -12 }, kopf = { 6, 46, 0 }, tief = { 0.1 } })
local SPANNEN = pose({ root = { -4, -64, 8 }, ra = { 96, 0, 34 }, la = { 112, 0, -60 }, rb = { -14, 0, 18 }, lb = { 14, 0, -20 }, kopf = { 16, 58, 0 }, tief = { 0.35 } })
local GELOEST = pose({ root = { -4, -66, 6 }, ra = { 70, 0, 84 }, la = { 112, 0, -62 }, rb = { -14, 0, 18 }, lb = { 14, 0, -20 }, kopf = { 18, 58, 0 }, tief = { 0.3 } })
local SENKEN = pose({ root = { 0, -14, 0 }, ra = { 4, 0, 12 }, la = { 26, 0, -22 }, rb = { 0, 0, 7 }, lb = { 6, 0, -7 }, kopf = { 0, 12, 0 } })
local AUFSCHAUEN = pose({ root = { 6, -10, 0 }, ra = { 10, 0, 26 }, la = { 26, 0, -26 }, rb = { 6, 0, 8 }, lb = { -8, 0, -8 }, kopf = { 30, 8, 0 } })
local ZEIGEN = pose({ root = { -10, 14, 0 }, ra = { 94, 0, -8 }, la = { 20, 0, -30 }, rb = { 24, 0, 8 }, lb = { -22, 0, -8 }, kopf = { 4, -12, 0 }, tief = { 0.2 } })
local STEMMEN = pose({ root = { -14, 0, 0 }, ra = { 104, 0, -20 }, la = { 30, 0, -34 }, rb = { 30, 0, 10 }, lb = { -30, 0, -10 }, kopf = { 6, 0, 0 }, tief = { 0.35 } })
local STAUNEN = pose({ root = { 4, 0, 0 }, ra = { 2, 0, 12 }, la = { 22, 0, -20 }, rb = { 0, 0, 7 }, lb = { 0, 0, -7 }, kopf = { 32, 0, 0 } })
local HAND = pose({ root = { 0, 8, 0 }, ra = { 80, 0, -4 }, la = { 18, 0, -18 }, rb = { 0, 0, 6 }, lb = { 0, 0, -6 }, kopf = { -16, -10, 0 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.3, WARTEN }, { GRIFF - 0.05, HEBEN }, { SEHNE - 0.25, HEBEN }, { ZIEHT - 0.05, FASSEN }, { SCHUSS - 0.35, SPANNEN }, { SCHUSS, SPANNEN }, { SCHUSS + 0.10, GELOEST }, { WELTEN[1].t0, GELOEST },
	{ HEIM, SENKEN }, { RISS, SENKEN }, { RISS + 0.4, AUFSCHAUEN }, { 12.55, AUFSCHAUEN }, { 12.95, ZEIGEN }, { ZU - 0.05, ZEIGEN }, { ZU + 0.1, STEMMEN }, { 14.6, STEMMEN }, { RUHE, STAUNEN }, { SCHLUSS - 0.1, STAUNEN }, { SCHLUSS + 0.5, HAND }, { 99, HAND },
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
	{ 0, 1.05, V(40, 13, 52), V(17, 5, 25), V(-4, 16, -40), V(0, 6, -10), 74, 64, { 1.05, 1 } },
	{ 1.05, GRIFF + 0.05, V(4.4, 1.6, -9.6), V(1.6, 2.6, -8.6), V(-0.2, 3.6, 0), V(-0.6, 4.0, -0.5), 60, 56, { 1.25, 0.8 } },
	{ GRIFF + 0.05, SEHNE + 0.05, V(-8.5, 2.6, -7.6), V(-10.5, 4.6, -4.4), V(-0.8, 4.2, -1.8), V(-0.8, 4.8, -1.4), 58, 60, { 1.2, 1 } },
	{ SEHNE + 0.05, ZIEHT + 0.45, V(-2.6, 3.4, -13), V(-1.6, 4.2, -11.6), V(-0.4, 4.6, 0), V(-0.4, 4.9, 0), 58, 54, { 1.2, 0.8 } },
	{ ZIEHT + 0.45, SCHUSS - 0.03, V(4.6, 4.7, -7.6), V(3.3, 5.0, -5.8), V(-0.2, 4.7, -0.6), V(0.1, 4.7, -0.2), 52, 42, { 1.35, 0.8 } },
	{ SCHUSS - 0.03, 5.2, V(5.2, 5.6, 12.5), V(3.4, 8.2, 8), V(-0.4, 11, -26), V(0, 23, -50), 72, 84, { 1.1, 0.8 } },
	{ HEIM - 0.05, 11.3, V(10, 4.4, -93), V(6.5, 5.0, -88), V(0.5, 4.5, -30), V(0, 9, -30), 50, 54, { 1.1, 1 } },
	{ 11.3, 12.38, V(9, 2.6, 17), V(4, 1.8, 15), V(0, 62, -70), V(0, 30, -34), 86, 94, { 1.0, 1 } },
	{ 12.38, 13.06, V(4, 5, -30), V(2, 4, -26), V(2, 13, 6), V(-24, 58, 10), 84, 88, { 1.05, 1 } },
	{ 13.06, 13.42, V(31, 6, -18), V(29, 4.5, -14), V(-14, 52, -34), V(0, 14, -62), 80, 84, { 1.1, 1 } },
	{ 13.42, 14.75, V(29, 5, -10), V(44, 12, 24), V(0, 14, -62), V(0, 78, -62), 84, 92, { 1.1, 1 } },
	{ 14.75, RUHE, V(-150, 96, 60), V(-118, 128, 118), V(0, 82, -62), V(0, 90, -62), 78, 76, { 1.1, 1 } },
	{ RUHE, SCHLUSS, V(2.5, 1.8, 12), V(0, 3.6, 24), V(0, 34, -62), V(0, 62, -62), 86, 94, { 1.0, 1 } },
	{ SCHLUSS, 99, V(-7.6, 3.6, -8.2), V(-4.2, 5.0, -7.4), V(0.5, 3.9, -0.9), V(0.75, 4.05, -1.2), 56, 44, { 1.3, 0.8 } },
}
local STOESSE = { { SEHNE, 0.4, 8 }, { SCHUSS, 2.6, 5 }, { HEIM, 1.0, 5 }, { RISS, 1.6, 3 }, { 12.4, 2.2, 5 }, { ZU, 4.6, 3 }, { BAUM, 2.6, 1.6 } }

local function kamera(t: number, hoch: boolean): (CFrame, number)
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
	if hoch then -- hochkant weiter weg und mittiger
		auge = blick + (auge - blick) * V(k[9][2], 1, 1) * k[9][1]
		auge = V(auge.X, math.max(auge.Y, 1.2), auge.Z)
		fov = math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * 1.38)), 100)
	end
	local cf = CFrame.lookAt(auge, blick)
	local w = 0.35 * rampe(t, ZIEHT, SCHUSS) * (if t < SCHUSS then 1 else 0) + 0.5 * rampe(t, BAUM, BAUM + 0.2) * (1 - rampe(t, BAUM + 0.9, BAUM + 1.6))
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
	{ GRIFF, KLICK_TON, 1.2, 1.4 }, { GRIFF + 0.4, KLICK_TON, 1.4, 1 }, { GRIFF + 0.7, KLICK_TON, 1.6, 1 }, { SEHNE, WUSCH_TON, 1.8, 0.7 }, { ZIEHT, WUSCH_TON, 0.4, 0.7 }, { SCHUSS, KNALL_TON, 1.5, 1.4 }, { SCHUSS, WUSCH_TON, 1.3, 1.6 },
	{ WELTEN[1].t0, KNALL_TON, 0.7, 1.3 }, { WELTEN[2].t0, WUSCH_TON, 0.5, 1.5 }, { WELTEN[3].t0, KLICK_TON, 0.8, 1.8 }, { WELTEN[4].t0, WUSCH_TON, 0.8, 1.4 }, { HEIM, KNALL_TON, 1.6, 0.6 }, { RISS, KNALL_TON, 0.6, 1.3 },
	{ 12.35, WUSCH_TON, 0.8, 1.8 }, { 13.05, WUSCH_TON, 1.1, 1.6 }, { ZU, KNALL_TON, 0.45, 2 }, { BAUM, KNALL_TON, 0.55, 1.6 }, { BAUM + 0.8, WUSCH_TON, 0.7, 1.2 }, { SCHLUSS + 1.15, KLICK_TON, 0.7, 0.7 },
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
	meine.Name = "WeltenbogenEffekte"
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
	-- Der Wald
	type Fest = { f: Form, cf: CFrame, s: Vector3 }
	local fest: { Fest } = {}
	local function stell(liste: { Fest }, f: Form, cf: CFrame, s: Vector3)
		table.insert(liste, { f = f, cf = cf, s = s })
	end
	local himmel: Form? = nil
	local wolken: { { f: Sprite, ort: Vector3, g: number, d: number, a: number } } = {}
	local tagstern, sonnenhof = nil :: Sprite?, nil :: Sprite?
	local dunstring, wald, strahlen, fall, gischt, blaetterImWind, glimmer = {}, {}, {}, {}, {}, {}, {}
	if mitBuehne then
		himmel = form("himmel", nil, RGB(158, 214, 204), true)
		tagstern, sonnenhof = sprite("schein", RGB(255, 250, 214), 1.5), sprite("schein", RGB(255, 240, 176), 1.1)
		for i = 1, 15 do -- Wolkenhaufen: je sechs weiche Ballen
			local w = i / 15 * 6.283 + zufall(-0.12, 0.12)
			local h, k = zufall(150, 330), zufall(0.7, 1.4)
			for j = 1, 6 do
				local q = w + (j - 3.5) * 0.050 * k
				table.insert(wolken, { f = sprite("dunst", WEISS, 1), ort = V(math.sin(q) * 600, h + 26 * k * math.sin(j / 7 * math.pi) * (if j % 2 == 0 then 1 else 0.5), math.cos(q) * 600), g = k * (54 + 46 * math.sin(j / 7 * math.pi)), d = i * 40 + j * 67, a = 0.10 + 0.06 * (j % 3) })
			end
		end
		for i = 1, 10 do
			dunstring[i] = karte("verlauf", RGB(255, 250, 208))
		end
		for i = 1, 18 do
			wald[i] = karte(if i > 8 then "wald2" else "wald1", RGB(98, 164, 138))
		end
		for i = 1, 9 do
			strahlen[i] = { f = karte("lichtstrahl", RGB(255, 244, 190), 1.1), x = zufall(-60, 50), z = -20 - i * 13 + zufall(-8, 8), b = zufall(26, 50), p = zufall(0, 6.28) }
		end
		stell(fest, form("wiese", "gras", nil, true), C(0, -0.05, 0), eins(1))
		stell(fest, form("steinkreis", "stein"), C(0, 0.16, 0), eins(1))
		stell(fest, form("steinplatz", "stein"), C(0, 0.12, FERN), eins(1.12))
		stell(fest, form("tor", "stein"), C(0, -0.2, FERN - 40) * grad(0, 0, 0), eins(2.3))
		stell(fest, form("tor", "stein"), C(-46, -0.8, FERN + 6) * grad(0, 78, 0), eins(1.5))
		for i, d in { { -36, -20, 2.2 }, { 57, -40, 2.7 }, { -48, -98, 2.7 }, { 50, -108, 3.0 }, { 78, -62, 3.1 }, { -72, -52, 2.8 }, { -58, 24, 2.6 }, { 64, 22, 2.8 }, { 24, -146, 3.3 }, { -26, -152, 3.0 }, { -36, 62, 2.7 }, { 34, 76, 3.0 }, { 100, -124, 3.8 }, { -112, -108, 3.6 }, { 92, 4, 3.2 }, { -92, -4, 3.4 }, { 74, -140, 3.5 }, { -70, -128, 3.0 } } do
			local k = d[3]
			local sorte = i % 2 + 1
			local dreh = grad(0, i * 97, 0)
			stell(fest, form("baum" .. sorte, "rinde"), C(d[1], -0.6, d[2]) * dreh, eins(k))
			local hoch_ = if sorte == 1 then 17 else 20
			for j = 1, 4 do
				local w = j * 2.39996 + i
				local r = if j == 1 then 0 else 4.2 * k * 0.62
				local g = k * (if j == 1 then 4.6 else 3.5)
				stell(fest, form(if j % 2 == 0 then "laub1" else "laub2", if (i + j) % 5 == 0 then "laub_a" else "laub_g", nil, true), C(d[1] + r * math.sin(w), hoch_ * k * (if j == 1 then 1.0 else 0.80 + 0.04 * j), d[2] + r * math.cos(w)) * grad(0, w * 57, 0), V(g, g * 0.85, g))
			end
		end
		for i = 1, 90 do -- Gras, Farn, Blumen, Pilze
			local w = i * 2.39996
			local r = 8.6 + 8.2 * math.sqrt(i)
			local x, z = math.sin(w) * r, math.cos(w) * r - 14
			if V(x, 0, z - FERN).Magnitude > 26 and V(x, 0, z).Magnitude > 8.5 and not (math.abs(x) < 15 and z > 3) then
				local sorte = i % 4
				if sorte == 0 then
					stell(fest, form("farn", "laub_a", nil, true), C(x, 0, z) * grad(0, i * 70, 0), eins(zufall(1.3, 2.2)))
				elseif sorte == 1 and i % 8 == 1 then
					stell(fest, form("pilz", nil, RGB(140, 255, 214)), C(x, 0, z) * grad(0, i * 70, 0), eins(zufall(1.0, 1.9)))
				else
					stell(fest, form("gras", "laub_g", nil, true), C(x, 0, z) * grad(0, i * 70, 0), eins(zufall(1.1, 2.0)))
				end
			end
		end
		for i = 1, 60 do
			local w = i * 2.39996 + 1
			local r = 8.8 + 4.6 * math.sqrt(i)
			local g = zufall(0.35, 0.8)
			local x, z = math.sin(w) * r, math.cos(w) * r - 4
			if V(x, 0, z - FERN).Magnitude > 26 then
				stell(fest, form("bluete", if i % 3 == 0 then "laub_a" else "laub_p", nil, true), C(x, 0.3, z) * grad(zufall(-30, 10), i * 50, 0), eins(g))
			end
		end
		for i, d in { { -86, -160, 56, 0 }, { -112, -146, 44, 60 }, { -62, -168, 48, 140 } } do -- Felswand mit Wasserfall
			stell(fest, form("nadel" .. (i % 2 + 1), "stein"), C(d[1], -4, d[2]) * grad(0, d[4], 0), V(d[3], d[3] * 1.0, d[3] * 0.6))
		end
		fall[1], fall[2] = karte("wasserfall", RGB(236, 252, 255), 1.1), karte("wasserfall", RGB(140, 214, 230), 1)
		for i = 1, 8 do
			gischt[i] = sprite("dunst", RGB(240, 252, 255), 1)
		end
	end
	for i = 1, 60 do
		blaetterImWind[i] = { g = form("blatt", if i % 4 == 0 then "laub_p" else "laub_g", nil, true), r = form("blatt", "laub_p", nil, true), x = zufall(-34, 30), h = zufall(0, 34), z = zufall(-64, 26), v = zufall(1.6, 3.6), p = zufall(0, 6.28), d1 = zufall(1, 3), d2 = zufall(1, 3), s = zufall(0.7, 1.4) }
	end
	for i = 1, 34 do
		glimmer[i] = { f = sprite(if i % 3 == 0 then "funkel" else "schein", if i % 2 == 0 then RGB(255, 240, 150) else RGB(170, 255, 190), 1.6), x = zufall(-34, 34), y = zufall(1.5, 16), z = zufall(-70, 24), g = zufall(0.5, 1.3), p = zufall(0, 6.28) }
	end

	-- Bogen und Pfeil
	local griff, juwel = form("bogengriff", "rinde"), form("juwel", nil, RGB(120, 255, 190))
	local arme, bogenblueten, sehne, sehneSchein = {}, {}, {}, {}
	for s = 1, 2 do
		arme[s], bogenblueten[s] = {}, {}
		for i = 1, 6 do
			arme[s][i] = { h = form("bogen" .. i, "holz"), k = form("kristall" .. i, nil, RGB(110, 240, 180)), s = sprite("funkel", RGB(200, 255, 210), 1.8) }
		end
		for j = 1, 3 do
			bogenblueten[s][j] = form("bluete", "laub_p", nil, true)
		end
		sehne[s] = teil(BLOCK, V(0.035, 0.035, 1), RGB(226, 255, 236))
		sehne[s].Transparency = 1
		sehneSchein[s] = karte("aura", RGB(130, 255, 190), 1.4)
	end
	local pfeil = { schaft = form("schaft", nil, RGB(214, 255, 226)), spitze = form("spitze", nil, RGB(200, 255, 224)), federn = form("federn", nil, RGB(255, 196, 224)), glanz = sprite("funkel", RGB(226, 255, 236), 2), schein = sprite("schein", RGB(120, 255, 180), 1.6), spur = karte("aura", RGB(170, 255, 200), 1.6) }
	local kreisel = {}
	for i = 1, 4 do
		kreisel[i] = {}
		for j = 1, 9 do
			kreisel[i][j] = sprite("schein", if j == 1 then FARBEN[i]:Lerp(WEISS, 0.6) else FARBEN[i], 2)
		end
	end
	local sammeln, schussringe = {}, {}
	for i = 1, 22 do
		sammeln[i] = sprite("schein", if i % 3 == 0 then WEISS else RGB(140, 255, 180), 1.8)
	end
	for i = 1, 4 do
		schussringe[i] = karte("welle", if i % 2 == 0 then WEISS else RGB(150, 255, 196), 1.6)
	end
	local staub = bodenbild("ringwelle", RGB(214, 255, 210), 1.3)
	local tore = {}
	for i = 1, 3 do
		tore[i] = { r = form("ranke", "rinde"), b = form("rankenblatt", if i == 3 then "laub_p" else "laub_g", nil, true), s1 = karte("strudel", WEISS, 1.6), s2 = karte("strudel", WEISS, 1.8), g = sprite("schein", WEISS, 1.4) }
	end

	-- Vier Welten, durch die der Pfeil fliegt
	local reise = basis * C(0, 2600, 0)
	type Ort = { dom: Form, rand: { Karte }, fest: { Fest }, malen: (x: number, an: boolean, p: Vector3) -> (), war: boolean }
	local welten: { Ort } = {}
	local function neueWelt(hor: Color3): Ort
		local w: Ort = { dom = form("himmel", nil, WEISS, true), rand = {}, fest = {}, malen = function() end, war = true }
		for i = 1, 8 do
			w.rand[i] = karte("verlauf", hor)
		end
		table.insert(welten, w)
		return w
	end
	do -- 1: Lavaschlucht
		local w = neueWelt(WELTEN[1].horizont)
		for i = 1, 34 do
			local s = if i % 2 == 0 then 1 else -1
			local g = zufall(34, 66)
			stell(w.fest, form("nadel" .. (i % 2 + 1), "lavafels"), C(s * (g * 0.74 + zufall(18, 26)), -21, 24 - i * 9) * grad(0, i * 83, s * -8), V(g * 0.8, g, g * 0.8))
		end
		for i, d in { { 9, -96, 13 }, { -3, -178, 15 } } do -- Felstore quer über dem Fluss
			stell(w.fest, form("tor", "lavafels"), C(d[1], -20, d[2]) * grad(0, i * 14, 0), V(d[3] * 0.72, d[3] * 0.27, d[3] * 0.4))
		end
		stell(w.fest, form("vulkan", "vulkan_t"), C(-30, -24, -470), V(230, 210, 230))
		local fluss: { Karte } = {}
		for i = 1, 5 do
			fluss[i] = karte("lava", WEISS, 1.35)
		end
		local glut, wolke = sprite("schein", RGB(255, 150, 60), 2.4), {}
		for i = 1, 7 do
			wolke[i] = sprite("dunst", if i < 4 then RGB(255, 120, 60) else RGB(96, 52, 56), 1)
		end
		local spritzer, asche = {}, {}
		for i = 1, 9 do
			spritzer[i] = { a = form("fontaene", nil, RGB(255, 120, 26), true), b = form("fontaene", nil, RGB(255, 222, 110), true), z = 4 - i * 24, x = (if i % 2 == 0 then 1 else -1) * zufall(7, 15) }
		end
		for i = 1, 44 do
			asche[i] = { f = sprite("schein", if i % 3 == 0 then RGB(255, 226, 130) else RGB(255, 120, 40), 2), x = zufall(-26, 26), y = zufall(-16, 24), z = zufall(0, 70), g = zufall(0.3, 1.0) }
		end
		w.malen = function(x: number, an: boolean, p: Vector3)
			for i, f in fluss do
				f(reise * CFrame.lookAt(V(0, -20 + 0.6 * math.sin(x * 4 + i), 70 - i * 96), V(0, 100, 70 - i * 96), V(0, 0, -1)), 110, 96.3, if an then 0 else 1)
			end
			glut(reise * V(-30, 186, -470), 190 + 30 * math.sin(x * 9), if an then 0 else 1, 0)
			for i, f in wolke do
				f(reise * V(-30 + 26 * math.sin(i * 2.4), 200 + i * 22 + 14 * x, -470), 120 + 20 * i, if an then 0.25 else 1, i * 50 + x * 10)
			end
			for i, s in spritzer do
				local q = (p.Z - s.z - 42) / -60 -- bricht aus, kurz bevor der Pfeil da ist
				local h = if q > 0 and q < 1 then math.sin(math.pi * q ^ 0.6) else 0
				s.a(reise * C(s.x, -20, s.z) * grad(0, i * 50, 0), V(9, math.max(30 * h, 0.1), 9), if an and h > 0.02 then 0 else 1)
				s.b(reise * C(s.x, -20, s.z) * grad(0, i * 50 + 20, 0), V(5.4, math.max(33 * h, 0.1), 5.4), if an and h > 0.02 then 0 else 1)
			end
			for _, a in asche do
				local z = (a.z - p.Z) % 70 - 56
				a.f(reise * V(p.X * 0.5 + a.x + 2 * math.sin(x * 5 + a.y), a.y + 9 * x, p.Z + z), a.g, if an then 0.05 else 1, 0)
			end
		end
	end
	do -- 2: Tiefsee mit Wal
		local w = neueWelt(WELTEN[2].horizont)
		for i = 0, 2 do
			stell(w.fest, form("duene", "meergrund", nil, true), C(0, -34, -20 - i * 190), V(150, 16, 96))
		end
		for i = 1, 46 do
			local s = if i % 2 == 0 then 1 else -1
			local g = zufall(11, 22)
			local ab = zufall(11, 44)
			local cf = C(s * ab, -31, 26 - i * 6.6) * grad(0, i * 67, 0)
			if i % 3 == 0 then
				stell(w.fest, form("tang", if i % 2 == 0 then "laub_a" else "laub_g", nil, true), cf, V(g * 1.4, g * (if ab < 26 then 1.0 else 2.1), g * 1.4))
			else
				stell(w.fest, form("koralle" .. (i % 2 + 1), if i % 4 == 0 then "gefieder" elseif i % 5 == 0 then "laub_p" else "koralle_t", nil, true), cf, V(g, g * 0.95, g))
			end
		end
		local wal, auge = form("wal", "wal_t"), form("walauge", nil, RGB(10, 14, 26), true)
		local flossen = { form("brustflosse", "wal_t"), form("brustflosse", "wal_t") }
		local fische, blasen, licht_ = {}, {}, {}
		for i = 1, 44 do
			fische[i] = { f = form("fisch", "fisch_t", nil, true), w = zufall(0, 6.28), r = zufall(4, 13), y = zufall(-6, 6), z = zufall(-8, 8), s = zufall(1.6, 2.8) }
		end
		for i = 1, 40 do
			blasen[i] = { f = sprite("blase", RGB(214, 246, 255), 1.3), x = zufall(-20, 20), y = zufall(0, 40), z = zufall(0, 60), g = zufall(0.4, 1.8) }
		end
		for i = 1, 9 do
			licht_[i] = karte("lichtstrahl", RGB(150, 236, 255), 1.1)
		end
		w.malen = function(x: number, an: boolean, p: Vector3)
			local tr = if an then 0 else 1
			local lage = reise * C(44 - 10 * x, 25 + 5 * math.sin(x * 1.6), p.Z - 112 + 50 * x) * grad(5 * math.cos(x * 1.6), 14, 6 - 14 * x)
			local k = 9.5
			wal(lage, eins(k), tr)
			auge(lage, eins(k), tr)
			for s = 1, 2 do
				local seite = if s == 1 then 1 else -1
				flossen[s](lage * C(seite * 0.95 * k, -0.42 * k, -1.75 * k) * grad(0, 0, seite * (-14 + 20 * math.sin(x * 2.4))) * grad(0, 0, if s == 1 then 0 else 180), eins(k), tr)
			end
			for _, f in fische do
				local a = f.w - x * 2.2
				local ort = V(-13 + math.sin(a) * f.r, -3 + f.y + math.sin(a * 2) * 2, -92 + math.cos(a) * f.r + f.z - 20 * x)
				local vor = V(math.cos(a) * -1, 0.1, math.sin(a))
				f.f(reise * CFrame.lookAt(ort, ort + vor) * grad(0, 14 * math.sin(x * 22 + f.w), 0), eins(f.s), tr)
			end
			for i, b in blasen do
				b.f(reise * V(p.X * 0.6 + b.x + math.sin(x * 4 + i), (b.y + 14 * x) % 40 - 22, p.Z + (b.z - p.Z) % 60 - 48), b.g, if an then 0.15 else 1, 0)
			end
			for i, l in licht_ do
				local u, o = reise * V(-46 + i * 11, -32, -40 - i * 22), reise * V(-30 + i * 9, 66, -56 - i * 22)
				l(achse(u, o), 24, (o - u).Magnitude, if an then 0.55 + 0.12 * math.sin(x * 3 + i) else 1)
			end
		end
	end
	do -- 3: Kristallhöhle, sie wächst hinter dem Pfeil zu
		local w = neueWelt(WELTEN[3].horizont)
		local kristalle = {}
		for i = 1, 128 do
			local a = i * 2.39996
			local z = 34 - i * 2.0
			local g = if i % 3 == 0 then zufall(20, 27) else zufall(10, 17)
			local r = g * 1.3 + zufall(9, 13)
			kristalle[i] = { f = form("eis" .. (i % 2 + 1), "eis_t"), z = z, cf = C(math.sin(a) * r, math.cos(a) * r, z) * grad(0, 0, -math.deg(a) + 180) * grad(zufall(-24, 24), zufall(0, 360), 0), g = g }
		end
		local kern, funkeln = sprite("schein", RGB(200, 244, 255), 2), {}
		for i = 1, 40 do
			funkeln[i] = { f = sprite("funkel", if i % 4 == 0 then RGB(255, 214, 250) else RGB(220, 248, 255), 2), x = zufall(-13, 13), y = zufall(-13, 13), z = zufall(0, 60), g = zufall(0.6, 2.4) }
		end
		w.malen = function(x: number, an: boolean, p: Vector3)
			for _, k in kristalle do
				local q = rampe(p.Z - k.z, 88, 40) -- wächst, sobald der Pfeil naht
				local zu = rampe(k.z - p.Z, 3, 22) -- und schießt hinter ihm zu
				local h = k.g * (0.30 + 0.70 * math.max(schwung(q), 0)) * (1 + 0.7 * zu)
				k.f(reise * k.cf, V(k.g * 0.9, h, k.g * 0.9), if an then 0 else 1)
			end
			kern(reise * V(0, 0, -260), 120, if an then 0.05 else 1, 0)
			for i, f in funkeln do
				local z = (f.z - p.Z) % 60 - 52
				f.f(reise * V(f.x, f.y, p.Z + z), f.g * (0.6 + 0.6 * math.sin(x * 14 + i)), if an then 0.1 else 1, i * 20)
			end
		end
	end
	do -- 4: Wüste mit Sandwurm
		local w = neueWelt(WELTEN[4].horizont)
		for i = 0, 2 do
			stell(w.fest, form("duene", "sand", nil, true), C(0, -9, -10 - i * 220), V(210, 24, 112))
		end
		for i, d in { { -96, -330, 120 }, { 74, -380, 160 }, { 176, -300, 90 }, { -210, -420, 170 } } do
			stell(w.fest, form("pyramide", "sandstein"), C(d[1], -8, d[2]) * grad(0, 8 * i, 0), V(d[3] * 0.62, d[3] * 0.62, d[3] * 0.62))
			stell(w.fest, form("goldspitze", nil, RGB(255, 214, 90)), C(d[1], -8 + d[3] * 0.62 * 0.985, d[2]) * grad(0, 8 * i, 0), eins(d[3] * 0.62 * 0.52))
		end
		for i = 0, 9 do
			for s = -1, 1, 2 do
				stell(w.fest, form("obelisk", "hiero"), C(s * 21, -7, 14 - i * 23), eins(36))
				stell(w.fest, form("goldspitze", nil, RGB(255, 220, 110)), C(s * 21, 26.0, 14 - i * 23), V(15.6, 13, 15.6))
			end
		end
		local sonne, hof, glanz = sprite("scheibe", RGB(255, 250, 220), 2.4), sprite("schein", RGB(255, 220, 130), 1.8), sprite("strahlen", RGB(255, 236, 170), 1.2)
		local wurm, zahn = form("wurm", "wurm_t"), form("wurmzahn", nil, RGB(255, 240, 206), true)
		local sandstaub, koerner = {}, {}
		for i = 1, 22 do
			sandstaub[i] = { f = sprite("dunst", RGB(255, 214, 146), 1), w = i * 2.4, s = if i % 2 == 0 then 1 else -1, g = zufall(12, 26) }
		end
		for i = 1, 30 do
			koerner[i] = { f = sprite("schein", RGB(255, 232, 170), 1.4), x = zufall(-22, 22), y = zufall(-4, 26), z = zufall(0, 60), g = zufall(0.3, 0.9) }
		end
		w.malen = function(x: number, an: boolean, p: Vector3)
			local tr = if an then 0 else 1
			sonne(reise * V(-8, 60, -640), 110, tr, 0)
			hof(reise * V(-8, 60, -636), 420, if an then 0.15 else 1, 0)
			glanz(reise * V(-8, 60, -632), 380, if an then 0.45 else 1, x * 14)
			local h = raus(rampe(x, 0.10, 0.62))
			local lage = reise * C(-2, -34 + 27 * h, -158) * grad(0, 16, 0)
			wurm(lage, V(25, 29, 25), if an and h > 0 then 0 else 1)
			zahn(lage, V(25, 29, 25), if an and h > 0 then 0 else 1)
			for i, s in sandstaub do
				local q = (x * 1.3 + i * 0.137) % 1
				s.f(reise * V(-2 + s.s * 25 + 8 * math.sin(s.w), -7 + 20 * raus(q) * h, -158 + s.s * 6 + 8 * math.cos(s.w)), s.g * (0.5 + 0.8 * q), if an and h > 0.05 then 0.25 + 0.75 * q else 1, i * 40)
			end
			for i, k in koerner do
				local z = (k.z - p.Z) % 60 - 50
				k.f(reise * V(k.x + p.X * 0.5, k.y + math.sin(x * 6 + i), p.Z + z), k.g, if an then 0.2 else 1, 0)
			end
		end
	end
	local fahrtwind = {}
	for i = 1, 26 do
		local a = i * 2.39996
		local r = zufall(5, 13)
		fahrtwind[i] = { p = teil(BLOCK, V(0.05, 0.05, zufall(7, 16)), WEISS), x = math.sin(a) * r, y = math.cos(a) * r, z = zufall(0, 90) }
		fahrtwind[i].p.Transparency = 1
	end

	-- Elementvogel
	local vogel = { koerper = form("vogel", "gefieder"), auge = form("vogelauge", nil, WEISS), schweif = form("schweif", "gefieder"), schein = sprite("schein", RGB(255, 236, 190), 1.4), fluegel = {} }
	for s = 1, 2 do
		vogel.fluegel[s] = { form("schwinge1", "gefieder"), form("schwinge2", "gefieder"), form("schwinge3", "gefieder"), form("armschwinge", "gefieder") }
	end
	local bahnen = {}
	for i = 1, 4 do
		bahnen[i] = {}
		for j = 1, 34 do
			bahnen[i][j] = sprite("schein", FARBEN[i], 2)
		end
	end

	-- Einschlag, Weltenbaum, Blüten
	local blitz, strahlenE, saeule = sprite("schein", RGB(255, 246, 220), 2.4), sprite("strahlen", RGB(255, 246, 226), 2), karte("aura", RGB(255, 236, 200), 1.8)
	local druck, fontaenen, eiskranz = {}, {}, {}
	for i = 1, 4 do
		druck[i] = bodenbild("ringwelle", FARBEN[i], 1.7)
		fontaenen[i] = form("fontaene", nil, FARBEN[i], true)
	end
	for i = 1, 22 do
		eiskranz[i] = form(if i % 2 == 0 then "eis1" else "eis2", "eis_t")
	end
	local zauberkreis = bodenbild("kreis", RGB(255, 226, 150), 1.8)
	local wbaum, waeste = form("wbaum", "holz"), form("waeste", "holz")
	local krone, blumen, regen, vorhang = {}, {}, {}, {}
	for i, o in {V(0.338, 0.750, -0.034), V(0.221, 0.688, 0.019), V(-0.219, 0.774, 0.245), V(-0.170, 0.710, 0.132), V(-0.004, 0.798, -0.316), V(0.035, 0.731, -0.205), V(0.208, 0.822, 0.222), V(0.109, 0.752, 0.169), V(-0.292, 0.846, -0.022), V(-0.187, 0.774, -0.049), V(0.220, 0.870, -0.173), V(0.165, 0.795, -0.088), V(-0.043, 0.894, 0.265), V(-0.060, 0.817, 0.169), V(-0.140, 0.918, -0.215), V(-0.068, 0.838, -0.159), V(0.237, 0.942, 0.061), V(0.150, 0.860, 0.068), V(-0.205, 0.966, 0.110), V(-0.150, 0.882, 0.049), V(0.073, 0.990, -0.209), V(0.073, 0.903, -0.131), V(0.082, 1.014, 0.192), V(0.033, 0.925, 0.139), V(-0.180, 1.038, -0.081), V(-0.112, 0.947, -0.076)} do
		krone[i] = { f = form(if i % 2 == 0 then "laub1" else "laub2", if i % 7 == 0 then "laub_a" else "laub_p", nil, true), o = o + V(0, 0.03, 0), g = if i % 2 == 1 then zufall(27, 34) else zufall(20, 26) }
	end
	for i = 27, 34 do -- Mitte der Krone füllen
		local w = i * 2.39996
		krone[i] = { f = form("laub1", if i % 4 == 0 then "laub_a" else "laub_p", nil, true), o = V(0.10 * math.sin(w), 0.86 + 0.026 * (i - 27), 0.10 * math.cos(w)), g = zufall(28, 34) }
	end
	for i = 1, 74 do
		local w = i * 2.39996
		local r = 21 + 5.0 * math.sqrt(i)
		blumen[i] = { f = form("bluete", if i % 4 == 0 then "laub_a" elseif i % 7 == 0 then "gefieder" else "laub_p", nil, true), x = math.sin(w) * r, z = math.cos(w) * r, r = r, g = zufall(0.7, 1.7) }
	end
	for i = 1, 90 do
		regen[i] = { f = form("blatt", "laub_p", nil, true), x = zufall(-36, 36), h = zufall(0, 60), z = zufall(-80, 24), v = zufall(3, 7), p = zufall(0, 6.28), d1 = zufall(1, 3), d2 = zufall(1, 3), s = zufall(0.7, 1.7) }
	end
	for i = 1, 90 do
		vorhang[i] = { f = form(if i % 5 == 0 then "bluete" else "blatt", if i % 6 == 0 then "laub_a" else "laub_p", nil, true), w = i * 2.39996, r = 0.55 * math.sqrt(i), p = zufall(0, 1) }
	end
	local letzte, letzterSchein = form("bluete", "laub_p"), sprite("schein", RGB(255, 220, 236), 1.6)
	local schatten = bodenbild("schein", RGB(8, 30, 16), 1)
	local function blumensatz(): { Sprite }
		local l = {}
		for i = 1, 14 do
			l[i] = sprite("blatt_b", if i % 3 == 0 then WEISS elseif i % 3 == 1 then RGB(255, 150, 196) else RGB(170, 255, 200), 1.2)
		end
		return l
	end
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
		b2.Intensity = 0.6
		b2.Size = 20
		b2.Threshold = 1.4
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
	type Puppe = { wurzel: BasePart, teile: { { any } }, n: number, start: CFrame?, schatten: (CFrame, number, number) -> (), blumen: { Sprite } }
	local puppen: { Puppe } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #puppen < 12 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1, schatten = bodenbild("schein", RGB(8, 30, 16), 1), blumen = blumensatz() }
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
	local tag = { b = Lighting.Brightness, a = Lighting.Ambient, o = Lighting.OutdoorAmbient, f = Lighting.ColorShift_Top, z = Lighting.ClockTime, g = Lighting.GeographicLatitude, n = Lighting.FogEnd, ed = Lighting.EnvironmentDiffuseScale, es = Lighting.EnvironmentSpecularScale }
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
			Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.8, 0.35
		end)
	end

	-- Gemeinsame Verläufe -------------------------------------------------------------------------
	local function windzeit(t: number): number -- im Griff bleiben alle Blätter in der Luft stehen
		local a = if t < GRIFF then t else GRIFF + (1 - math.exp(-(t - GRIFF) * 8)) / 8
		return a + math.max(t - SCHUSS, 0)
	end
	local function schweif(p: Vector3, r: Vector3, x: number, n: number): Vector3 -- Schraubenbahn um eine Richtung
		local q = r:Cross(V(0.02, 1, 0.01)).Unit
		local o = q:Cross(r)
		local w = x * 9 + n * math.pi / 2
		return p + (q * math.sin(w) + o * math.cos(w))
	end

	-- Reise durch vier Welten: weit über der Map, damit nichts im Weg steht -----------------
	local function weltNr(t: number): number
		for i, w in WELTEN do
			if t >= w.t0 and t < w.t1 then
				return i
			end
		end
		return 0
	end
	local TEMPO = 175
	local function pfeilbahn(i: number, x: number): Vector3 -- x: Sekunden seit dem Eintritt
		local z = 26 - TEMPO * x
		if i == 1 then
			return V(9 * math.sin(x * 3.4), -2 + 5 * math.sin(x * 2.3 + 0.4), z)
		elseif i == 2 then
			return V(-9 * math.sin(x * 2.6), 2 + 3 * math.sin(x * 3), z)
		elseif i == 3 then
			return V(3.5 * math.sin(x * 5), 3.5 * math.cos(x * 4.4) - 1, z)
		end
		return V(7 * math.sin(x * 2.6), 9 - 5 * math.sin(math.min(x * 2.4, math.pi)), z)
	end
	-- Kamera hinter dem Pfeil: Abstand am Anfang, in der Mitte, am Ende
	local FAHRT = {
		{ V(1.2, 1.2, 7), V(6.5, 0.2, 7.5), V(1.0, 1.0, 5.5) },
		{ V(-1.0, 1.0, 6), V(-8.5, -1.2, 8.5), V(0.6, 0.8, 5.5) },
		{ V(0.8, 0.9, 6), V(-3.2, 2.0, 5.5), V(0.4, 0.6, 5) },
		{ V(1.0, 1.2, 6), V(6.5, -1.6, 9), V(0.4, 0.8, 5) },
	}
	local function fahrt(t: number, hoch: boolean): (CFrame, number)
		local i = weltNr(t)
		local w = WELTEN[i]
		local x = rampe(t, w.t0, w.t1)
		local f = FAHRT[i]
		local ab = if x < 0.5 then f[1]:Lerp(f[2], weich(x * 2)) else f[2]:Lerp(f[3], weich(x * 2 - 1))
		if hoch then
			ab = V(ab.X * 0.7, ab.Y, ab.Z * 1.15)
		end
		local p = pfeilbahn(i, t - w.t0)
		local vor = pfeilbahn(i, t - w.t0 + 0.16)
		local ruck = math.sin(math.pi * x)
		local cf = CFrame.lookAt(p + ab, vor + V(0, 1.2, 0)) * grad(0, 0, (vor.X - p.X) * 1.6)
		cf *= CFrame.Angles(math.sin(t * 71) * 0.006, math.sin(t * 59) * 0.006, 0)
		local fov = 82 + 14 * (1 - ruck)
		if hoch then
			fov = 104
		end
		return cf, fov
	end

	local function zeichneLichtung(t: number)
		local an = weltNr(t) == 0
		local gruen = weich(rampe(t, ZU + 0.3, BAUM + 1.0))
		if himmel then
			himmel(basis, eins(880), if an then 0 else 1, 0, RGB(158, 214, 204):Lerp(RGB(255, 204, 214), gruen))
		end
		if tagstern and sonnenhof then -- tief stehende Sonne hinter den Bäumen
			sonnenhof(basis * V(210, 250, -520), 520, if an then 0.35 else 1, 0)
			tagstern(basis * V(210, 250, -516), 130, if an then 0 else 1, 0)
		end
		for _, w in wolken do
			w.f(basis * (w.ort + V(windzeit(t) * 1.5, 0, 0)), w.g, if an then w.a else 1, w.d, nil, RGB(240, 255, 250):Lerp(RGB(255, 244, 236), gruen))
		end
		for i, d in dunstring do
			local w = (i - 0.5) / #dunstring * 2 * math.pi
			local ort = V(math.sin(w) * 520, 84, math.cos(w) * 520)
			d(basis * CFrame.lookAt(ort, V(0, ort.Y, 0)), 345, 190, if an then 0 else 1, 1, "x", RGB(255, 250, 208):Lerp(RGB(255, 236, 214), gruen))
		end
		for i, d in wald do
			local fern = i > 8
			local n = if fern then 10 else 8
			local w = (i + (if fern then 0.5 else 0)) / n * 2 * math.pi
			local r = if fern then 330 else 236
			local ort = V(math.sin(w) * r, if fern then 74 else 58, math.cos(w) * r)
			d(basis * CFrame.lookAt(ort, V(0, ort.Y, 0)), if fern then 217 else 198, if fern then 96 else 86, if an then (if fern then 0.45 else 0.12) else 1, 1, "x", (if fern then RGB(168, 216, 190) else RGB(98, 164, 138)):Lerp(if fern then RGB(248, 200, 206) else RGB(186, 134, 160), gruen * 0.8))
		end
		for _, s in strahlen do
			local a = (0.34 + 0.12 * math.sin(t * 0.8 + s.p)) * (if an then 1 else 0)
			local u = basis * V(s.x, -2, s.z)
			local o = basis * V(s.x + 26, 96, s.z - 34)
			s.f(achse(u, o), s.b, (o - u).Magnitude, 1 - a)
		end
		for _, f in fest do
			f.f(basis * f.cf, f.s, if an then 0 else 1)
		end
		for i, w in fall do
			w(basis * CFrame.lookAt(V(-86, 24, -148), V(0, 24, 0)) * C(0, 0, -1.5 - i), 15 + 3 * i, 58, if an and mitBuehne then 0.1 + 0.25 * (i - 1) else 1, 1, "x")
		end
		for i, g in gischt do
			local x = (t * 0.7 + i / #gischt) % 1
			g(basis * V(-86 + 14 * math.sin(i * 2.4), 1 + 7 * x, -143 + 8 * math.cos(i * 2.4)), 9 + 9 * x, if an and mitBuehne then 0.4 + 0.6 * x else 1, i * 50)
		end
		-- Blätter im Wind
		local wt = windzeit(t)
		local wende = t > ZU
		for _, b in blaetterImWind do
			local h = (b.h - wt * b.v) % 34
			local ort = V(b.x + 3 * math.sin(wt * 0.9 + b.p) + wt * 1.2, h - 1, b.z + 3 * math.cos(wt * 0.7 + b.p))
			local los = if t > SCHUSS and t < HEIM then rampe(t, SCHUSS, SCHUSS + 0.4) * 9 else 0
			ort += V(ort.X, 0, ort.Z).Unit * los
			local da = an and h > 0.6
			b.g(basis * C(ort) * CFrame.Angles(wt * b.d1 + b.p, wt * b.d2, b.p), eins(b.s), if da and not wende then 0 else 1)
			b.r(basis * C(ort) * CFrame.Angles(wt * b.d1 + b.p, wt * b.d2, b.p), eins(b.s * 1.25), if da and wende then 0 else 1)
		end
		for _, g in glimmer do
			local ort = V(g.x + 2 * math.sin(t * 0.6 + g.p), g.y + 1.4 * math.sin(t * 0.8 + g.p * 2), g.z + 2 * math.cos(t * 0.5 + g.p))
			g.f(basis * ort, g.g, if an then 0.35 + 0.3 * math.sin(t * 3 + g.p) else 1, 0)
		end
	end

	-- Bogen --------------------------------------------------------------------------------------
	local function zeichneBogen(t: number, links: Vector3, rechts: Vector3)
		local neig = grad(2, 0, -8):Lerp(grad(26, 0, 0), weich(rampe(t, SEHNE, SEHNE + 0.45)))
		neig = neig:Lerp(grad(26, 0, 6), raus(rampe(t, SCHUSS, SCHUSS + 0.12)))
		neig = neig:Lerp(grad(-10, 30, -24), weich(rampe(t, HEIM - 0.2, HEIM + 0.2)))
		local cf = C(links) * basis.Rotation * neig
		local welkt = rampe(t, SCHLUSS + 0.1, SCHLUSS + 0.95)
		local an = t >= GRIFF and weltNr(t) == 0
		local sch = if an then schwung(rampe(t, GRIFF, GRIFF + 0.28)) * (1 - rampe(welkt, 0.8, 1)) else 0
		griff(cf, eins(math.max(sch, 0.01)), if sch > 0.02 then 0 else 1)
		juwel(cf * C(0, 0, 0), eins(math.max(sch, 0.01)), if sch > 0.02 then 0 else 1, 0, RGB(120, 255, 190))
		local zug = weich(rampe(t, ZIEHT, SCHUSS - 0.35)) * (if t < SCHUSS then 1 else 0)
		local feder = if t >= SCHUSS then 0.10 * math.exp(-(t - SCHUSS) * 7) * math.cos((t - SCHUSS) * 60) else 0
		local beuge = 5.5 * zug + 40 * feder -- die Arme biegen sich mit
		local enden: { Vector3 } = {}
		for s = 1, 2 do
			local halb = cf * grad(0, 0, if s == 1 then 0 else 180) * grad(beuge, 0, 0)
			for i = 1, 6 do
				local ein = GRIFF + 0.12 + i * 0.12
				local x = rampe(t, ein, ein + 0.24) * (1 - rampe(welkt, (6 - i) * 0.13, (6 - i) * 0.13 + 0.2))
				local da = an and x > 0
				local k = 0.35 + 0.65 * schwung(x)
				arme[s][i].h(halb, V(k, 1, k), if da then 0 else 1)
				local y = rampe(t, ein + 0.12, ein + 0.40) * (1 - rampe(welkt, (6 - i) * 0.13, (6 - i) * 0.13 + 0.16))
				local ky = math.max(schwung(y), 0.01)
				arme[s][i].k(halb, V(ky, 0.75 + 0.25 * ky, ky), if an and y > 0 then 0 else 1, 0, RGB(70, 226, 150):Lerp(RGB(190, 255, 214), 0.5 * zug + 0.5 * math.max(0, 1 - math.abs(t - ein - 0.3) * 4)))
				local ort = halb * V(0, 0.75 * i, 0.2)
				arme[s][i].s(ort, 2.6, if da and x < 1 then 0.3 else 1, 0)
			end
			enden[s] = halb * SPITZE
			local by = rampe(t, SEHNE - 0.1, SEHNE + 0.25) * (1 - rampe(welkt, 0, 0.2))
			for j, b in bogenblueten[s] do
				local p = if j == 1 then SPITZE else V(0, if j == 2 then 2.4 else 1.0, if j == 2 then 0.1 else -0.35)
				b(halb * C(p) * grad(-50 + j * 30, j * 40, 0), eins(math.max(schwung(by), 0.01) * (0.42 - 0.07 * j)), if an and by > 0 then 0 else 1)
			end
		end
		-- Sehne aus Licht, Pfeil
		local da = an and t > SEHNE and welkt < 0.05
		local nocke = cf * V(0, 0, SPITZE.Z - 0.1 + 2.35 * zug + 3 * feder)
		local spann = raus(rampe(t, SEHNE, SEHNE + 0.2))
		for s = 1, 2 do
			local ziel = enden[s]:Lerp(nocke, spann)
			local l = (ziel - enden[s]).Magnitude
			sehne[s].Transparency = if da then 0 else 1
			sehneSchein[s](achse(enden[s], ziel + V(0, 0.001, 0)), 0.5 + 0.4 * zug, l, if da then 0.35 else 1)
			sehne[s].Size = V(0.035, 0.035, math.max(l, 0.05))
			if l > 0.01 then
				sehne[s].CFrame = CFrame.lookAt((enden[s] + ziel) / 2, ziel)
			end
		end
		local laed = rampe(t, SEHNE + 0.15, ZIEHT + 0.2)
		local bereit = da and laed > 0 and t < SCHUSS
		local pk = math.max(raus(laed), 0.01)
		local pcf = CFrame.lookAt(nocke, cf.Position + (cf.LookVector * 0.6))
		return pcf, V(1.15 * pk, 1.15 * pk, 1.35 * pk), bereit, zug
	end

	local function pfeilflug(t: number): (Vector3, Vector3) -- vom Bogen ins erste Tor, in der Welt
		local a = basis * V(-0.6, 5.2, -2.6)
		local b = basis * TOR
		local x = rampe(t, SCHUSS, WELTEN[1].t0)
		return a:Lerp(b, x), (b - a).Unit
	end

	local function zeichnePfeil(cf: CFrame, s: Vector3, da: boolean, kraft: number, t: number, elemente: number)
		local tr = if da then 0 else 1
		pfeil.schaft(cf, s, tr)
		pfeil.spitze(cf, s * (1 + 0.25 * kraft), tr, 0, RGB(200, 255, 224):Lerp(WEISS, kraft))
		pfeil.federn(cf, s, tr)
		local sp = cf * V(0, 0, -3.7 * s.Z)
		local flug = if kraft > 0.95 then 1 else 0.35
		pfeil.glanz(sp, 1.0 + 4.5 * kraft * flug + 0.4 * math.sin(t * 40) * kraft, if da then 0.25 else 1, t * 60)
		pfeil.schein(sp, 1.5 + 7 * kraft * flug, if da then 0.65 else 1, 0)
		-- die Elemente, die er gesammelt hat, kreisen um ihn
		for i, e in kreisel do
			local an = da and i <= elemente
			for j, q in e do
				local z = (j - 1) * 0.42
				local w = t * 11 + i * math.pi / 2 - z * 1.7
				local r = 0.75 + 0.10 * j
				q(cf * V(math.sin(w) * r, math.cos(w) * r, -2.4 + z), (1.5 - 0.11 * j), if an then 0.05 + 0.08 * j else 1, 0)
			end
		end
		pfeil.spur(achse(cf * V(0, 0, 5), cf * V(0, 0, -3.4)), 0.9 + 0.3 * elemente, 8.4, if da and kraft > 0.95 then 0.25 else 1, 1, "x", if elemente == 0 then RGB(170, 255, 200) else FARBEN[elemente])
	end

	-- Tore: 1 im Wald, 2 bis 5 Ausgänge der Welten, 6 am Himmel
	local function zeichneTor(i: number, cf: CFrame, gr: number, auf: number, t: number, farbe: Color3)
		local q = tore[i]
		local da = auf > 0.01
		q.r(cf * grad(0, 0, t * 40), V(gr, gr, gr) * math.max(schwung(auf), 0.01), if da then 0 else 1)
		q.b(cf * grad(0, 0, t * 40), V(gr, gr, gr) * math.max(schwung(auf), 0.01), if da then 0 else 1)
		q.s1(cf * grad(0, 0, -t * 200), gr * 2 * auf, gr * 2 * auf, if da then 0.05 else 1, 1, "x", farbe)
		q.s2(cf * C(0, 0, 0.3) * grad(0, 0, t * 130), gr * 1.7 * auf, gr * 1.7 * auf, if da then 0.25 else 1, 1, "x", farbe:Lerp(WEISS, 0.6))
		q.g(cf.Position, gr * 5 * auf, if da then 0.45 else 1, 0, nil, farbe)
	end

	local function zeichneReise(t: number)
		local nr = weltNr(t)
		for i, w in welten do
			local an = i == nr
			if not an and not w.war then
				continue
			end
			w.war = an
			local z = WELTEN[i]
			local x = t - z.t0
			local p = pfeilbahn(i, x)
			w.dom(reise, eins(900), if an then 0 else 1, 0, z.himmel)
			for j, d in w.rand do
				local a = (j - 0.5) / #w.rand * 2 * math.pi
				local ort = V(math.sin(a) * 620, 60, math.cos(a) * 620 - 120)
				d(reise * CFrame.lookAt(ort, V(0, ort.Y, -120)), 560, 260, if an then 0 else 1, 1, "x", z.horizont)
			end
			for _, f in w.fest do
				f.f(reise * f.cf, f.s, if an then 0 else 1)
			end
			w.malen(x, an, p)
		end
		local cf, da = CFrame.identity, false
		if nr > 0 then
			local z = WELTEN[nr]
			local x = t - z.t0
			local p = pfeilbahn(nr, x)
			cf = reise * CFrame.lookAt(p, pfeilbahn(nr, x + 0.02))
			da = true
			local ende_ = pfeilbahn(nr, z.t1 - z.t0 + 0.05)
			zeichneTor(2, reise * C(ende_), 13, rampe(x, 0.05, 0.4), t, z.naechste)
		else
			for i = 2, 2 do
				zeichneTor(i, reise, 1, 0, t, WEISS)
			end
		end
		-- Fahrtwind
		for _, s in fahrtwind do
			s.p.Transparency = if nr > 0 then 0.45 else 1
			if nr > 0 then
				local p = pfeilbahn(nr, t - WELTEN[nr].t0)
				local z = (s.z + t * 330) % 90 - 60
				s.p.CFrame = reise * C(p.X + s.x, p.Y + s.y, p.Z + z)
			end
		end
		return cf, da, nr
	end

	-- Vogel ------------------------------------------------------------------------------------------
	local BAHN: { { t: number, p: Vector3 } } = { { t = 11.25, p = V(0, 91, -84) }, { t = 11.7, p = V(5, 70, -58) }, { t = 12.1, p = V(7, 34, -28) }, { t = 12.42, p = V(3, 17, -4) }, { t = 12.75, p = V(-16, 40, 34) }, { t = 13.0, p = V(-30, 74, 4) }, { t = 13.18, p = V(-17, 60, -38) }, { t = ZU, p = V(0, 3, -62) }, { t = ZU + 0.3, p = V(8, -40, -78) } }
	local function vogelbahn(t: number): Vector3
		local i = 1
		while i < #BAHN - 1 and BAHN[i + 1].t <= t do
			i += 1
		end
		local a, b = BAHN[i], BAHN[i + 1]
		local p0, p3 = BAHN[math.max(i - 1, 1)], BAHN[math.min(i + 2, #BAHN)]
		local d = b.t - a.t
		local x = (t - a.t) / d
		local m0 = (b.p - p0.p) / math.max(b.t - p0.t, 0.01) * d
		local m1 = (p3.p - a.p) / math.max(p3.t - a.t, 0.01) * d
		local x2, x3 = x * x, x * x * x
		return a.p * (2 * x3 - 3 * x2 + 1) + m0 * (x3 - 2 * x2 + x) + b.p * (-2 * x3 + 3 * x2) + m1 * (x3 - x2)
	end
	local function zeichneVogel(t: number)
		local da = t > 11.25 and t < ZU + 0.02
		local p = vogelbahn(math.clamp(t, 11.25, ZU))
		local vor = vogelbahn(math.clamp(t, 11.25, ZU) + 0.03)
		local vor2 = vogelbahn(math.clamp(t, 11.25, ZU) + 0.16)
		local ri = if (vor - p).Magnitude > 0.001 then (vor - p).Unit else V(0, 0, -1)
		local kurve = (vor2 - vor).Unit:Cross(ri).Y
		local sturz = rampe(t, 13.08, 13.22)
		local k = 4.2 * (0.4 + 0.6 * raus(rampe(t, 11.25, 11.7)))
		local cf = basis * CFrame.lookAt(p, p + ri, V(0, 1, 0.03)) * grad(0, 0, math.clamp(-kurve * 150, -65, 65) * (1 - sturz) + 540 * rein(rampe(t, 13.1, ZU)))
		local tr = if da then 0 else 1
		vogel.koerper(cf, eins(k), tr, 0.4)
		vogel.auge(cf, eins(k), tr)
		vogel.schweif(cf * grad(6 * math.sin(t * 8), 0, 0), eins(k), tr, 0.4)
		local schlag = mix(8 + 34 * math.sin(t * 11), 62, sturz)
		for s = 1, 2 do
			local seite = if s == 1 then 1 else -1
			local an = cf * C(0.25 * seite * k, 0.2 * k, -0.35 * k) * grad(0, 0, seite * schlag) * grad(0, seite * -46 * sturz, 0) * grad(0, 0, if s == 1 then 0 else 180)
			for j, f in vogel.fluegel[s] do
				f(an * grad(0, 0, (if s == 1 then 1 else 1) * (j - 1) * 0.6 * math.sin(t * 11 - 0.6)), eins(k), tr, 0.4)
			end
		end
		vogel.schein(cf.Position, 34, if da then 0.72 else 1, 0)
		-- vier Lichtbahnen hinter ihm
		for i, e in bahnen do
			for j, q in e do
				local s = t - j * 0.0135
				local an = s > 11.28 and t < ZU + 0.35 and s < ZU
				if an then
					local o = vogelbahn(s)
					local r = (vogelbahn(s + 0.02) - o).Unit
					local v = schweif(o, r, s * 0.9, i) - o
					q(basis * (o + v * (1.6 + 0.09 * j)), (8.0 - 0.16 * j), 0.30 + 0.018 * j, 0)
				else
					q(cf.Position, 1, 1, 0)
				end
			end
		end
	end

	-- Einschlag und Weltenbaum ----------------------------------------------------------------------
	local function zeichneBaum(t: number)
		local e = t - ZU
		local mitte = welt * V(0, 0, FERN)
		blitz(mitte + V(0, 8, 0), 170, if e > 0 and e < 0.35 then 0.15 + 0.85 * e / 0.35 else 1, 0)
		strahlenE(mitte + V(0, 8, 0), 130 + 260 * e, if e > 0 and e < 0.5 then 0.1 + 0.9 * e / 0.5 else 1, 10)
		for i, d in druck do
			local q = rampe(e, (i - 1) * 0.09, 0.95 + (i - 1) * 0.09)
			d(welt * C(0, 0.25 + 0.06 * i, FERN) * grad(0, i * 80, 0), 8 + 170 * raus(q), if q > 0 and q < 1 then 0.05 + 0.95 * q else 1)
		end
		local kq = rampe(e, 0.15, 0.6)
		local kw = rampe(t, BAUM + 1.3, RUHE + 0.6)
		zauberkreis(welt * C(0, 0.55, FERN) * grad(0, t * 30, 0), 92 * raus(kq), if kq > 0 and kw < 1 then 0.1 + 0.9 * kw else 1)
		for i, f in fontaenen do
			local q = e - 0.03 * i
			local w = i * math.pi / 2 + 0.6
			local h = math.sin(math.pi * math.min(rampe(q, 0, 1.25) ^ 0.55, 1))
			f(welt * C(math.sin(w) * 13, -1, FERN + math.cos(w) * 13) * grad(0, i * 50, 0), V(30, math.max(46 * h, 0.1), 30), if q > 0 and q < 1.25 then 0.08 else 1)
		end
		for i, k in eiskranz do
			local w = i / #eiskranz * 2 * math.pi
			local q = rampe(e, 0.02 + (i % 4) * 0.03, 0.22 + (i % 4) * 0.03)
			local fort = rampe(t, BAUM + 0.2, BAUM + 0.6)
			local h = schwung(q) * (1 - fort)
			k(welt * C(math.sin(w) * 25, -0.5, FERN + math.cos(w) * 25) * grad(0, i * 70, 0) * grad(18, 0, 0), V(13, 15, 13) * math.max(h, 0.01), if h > 0.02 then 0 else 1)
		end
		local u, o = welt * V(0, -4, FERN), welt * V(0, 330, FERN)
		local sq = rampe(e, 0.7, 1.7)
		saeule(achse(u, o), 46 * raus(rampe(e, 0, 0.15)) * (1 - 0.7 * sq), 334, if e > 0 and sq < 1 then 0.1 + 0.9 * sq else 1)

		-- Baum: Stamm schießt hoch, Äste, Krone
		local g = rampe(t, BAUM, BAUM + 0.95)
		local hoch_ = if g > 0 then schwung(g) else 0
		local dick = 0.30 + 0.70 * weich(rampe(t, BAUM + 0.1, BAUM + 1.3))
		local wcf = welt * C(0, 0, FERN) * grad(0, 160 * (1 - raus(g)), 0)
		wbaum(wcf, V(165 * dick, math.max(165 * hoch_, 0.1), 165 * dick), if g > 0 then 0 else 1)
		local a = rampe(t, BAUM + 0.55, BAUM + 1.05)
		waeste(wcf, V(math.max(165 * schwung(a), 0.1), 165 * math.max(hoch_, 0.01), math.max(165 * schwung(a), 0.1)), if a > 0 then 0 else 1)
		for i, k in krone do
			local ein = BAUM + 0.80 + k.o.Y * 0.35 + (i % 5) * 0.05
			local q = rampe(t, ein, ein + 0.40)
			local s = schwung(q) * k.g * (1 + 0.012 * math.sin(t * 1.6 + i))
			k.f(welt * C(k.o * 165 + V(0, 0, FERN)) * grad(0, i * 77, 4 * math.sin(t * 1.1 + i)), eins(math.max(s, 0.01)), if q > 0 then 0 else 1)
		end
		-- Blumen laufen über die Wiese
		for i, b in blumen do
			local ein = BAUM + 0.25 + b.r / 62 * 1.1
			local q = rampe(t, ein, ein + 0.35)
			b.f(welt * C(b.x, 0.05 + 0.5 * b.g, FERN + b.z) * grad(12 * math.sin(t * 1.3 + i), b.r * 90, 10), eins(math.max(schwung(q) * b.g, 0.01)), if q > 0 then 0 else 1)
		end
		for i, b in regen do -- Blütenregen
			local s = t - RUHE + 1.5
			local h = (b.h - s * b.v) % 60
			local ort = V(b.x + 4 * math.sin(s * 0.8 + b.p), h, b.z + 3 * math.cos(s * 0.9 + b.p))
			b.f(basis * C(ort) * CFrame.Angles(s * b.d1, s * b.d2, b.p), eins(b.s), if s > 0 and h > 0.3 then 0 else 1)
		end
		-- eine Blüte landet in der Hand
		local bl = rampe(t, SCHLUSS + 0.2, SCHLUSS + 1.15)
		local hx = V(1.28, 4.22, -1.72) + V(1.6 * math.sin(bl * 5) * (1 - bl), 4.6 * (1 - raus(bl)), -0.8 * (1 - bl))
		letzte(basis * C(hx) * grad(14 * math.sin(t * 3) * (1 - bl), t * 70, 0), eins(0.72), if t > SCHLUSS + 0.1 then 0 else 1)
		letzterSchein(basis * hx, 2.6 + 0.4 * math.sin(t * 6), if bl > 0.9 then 0.45 else 1, 0)
		-- Blütenwirbel schließt das Bild
		for i, b in vorhang do
			local q = rampe(t, DAUER - 1.05 + b.p * 0.25, DAUER - 0.1)
			local w = b.w + q * 2.6
			local r = b.r * (1.5 - 1.1 * raus(q))
			b.f(cam.CFrame * C(math.sin(w) * r, math.cos(w) * r, -4.2 + b.p) * grad(90 + 25 * math.sin(i), 0, 0) * grad(0, i * 40 + 300 * q, 0), eins(0.62 * math.max(math.min(q * 4, 1), 0.01)), if q > 0 then 0 else 1)
		end
	end

	local function zeichnePuppen(t: number)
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
			local s: CFrame = welt:Inverse() * (k.start :: CFrame)
			local e = t - ZU
			local fern_ = V(s.X, 0, s.Z - FERN)
			local ri = if fern_.Magnitude > 0.5 then fern_.Unit else V(1, 0, 0)
			local fort = raus(rampe(e, 0, 0.9)) * 30
			local schau = 24 * weich(rampe(t, RISS, RISS + 0.4)) * (if t > HEIM then 1 else 0)
			local cf = welt * C(s.X + ri.X * fort, s.Y + 30 * math.sin(math.pi * 0.5 * rampe(e, 0, 0.8)), s.Z + ri.Z * fort) * s.Rotation * grad(schau + 260 * math.max(e, 0), 0, 140 * math.max(e, 0))
			local da = e < 0.62 and weltNr(t) == 0
			for _, q in k.teile do
				local kopie: BasePart = q[2]
				kopie.Transparency = if da then (q[1] :: BasePart).Transparency else 1
				if da then
					kopie.CFrame = cf * q[3]
				end
			end
			k.schatten(welt * C(s.X, 0.4, s.Z), 5, if e < 0 and weltNr(t) == 0 then 0.5 else 1)
			local x = rampe(e, 0.45, 1.7)
			for j, b in k.blumen do
				local w = j * 2.39996 + k.n
				local r = 2 + 11 * raus(x)
				b(cf.Position + V(math.sin(w) * r, 3 * math.sin(j * 1.7) + 5 * x - 14 * x * x, math.cos(w) * r), 2.4, if x > 0 and x < 1 then x * x else 1, j * 60 + 300 * x)
			end
		end
	end

	local function zeichne(t: number)
		local nr = weltNr(t)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			if nr > 0 then
				local lage, fov = fahrt(t, hochkant)
				cam.CFrame = reise * lage
				cam.FieldOfView = fov
			else
				local lage, fov = kamera(t, hochkant)
				cam.CFrame = basis * lage
				cam.FieldOfView = fov
			end
			zeigeGegner(t < GRIFF)
		end
		posiere(gelenke, t, V(0, 0, 0))
		zeichneLichtung(t)
		local function hand(seite: string): Vector3
			local h = (char:FindFirstChild(seite .. "Hand") or char:FindFirstChild(seite .. " Arm") or char:FindFirstChild("HumanoidRootPart")) :: BasePart
			return h.CFrame * V(0, if h.Name == seite .. " Arm" then -0.95 else -0.1, 0)
		end
		local lcf, ls, bereit, zug = zeichneBogen(t, hand("Left"), hand("Right"))
		local rcf, rda, rnr = zeichneReise(t)
		if rda then
			zeichnePfeil(rcf, V(1.15, 1.15, 1.35), true, 1, t, if t > WELTEN[rnr].t0 + 0.55 then rnr else rnr - 1)
		elseif t >= SCHUSS and t < WELTEN[1].t0 then
			local p, r = pfeilflug(t)
			zeichnePfeil(CFrame.lookAt(p, p + r), V(1.15, 1.15, 1.35), true, 1, t, 0)
		else
			zeichnePfeil(lcf, ls, bereit, zug * 0.8, t, 0)
		end
		-- Kraft sammelt sich beim Spannen
		for i, s in sammeln do
			local x = (t * 1.3 + i / #sammeln) % 1
			local w = i * 2.39996
			local ort = lcf * V(math.sin(w) * 5 * (1 - x), math.cos(w) * 5 * (1 - x), -4.4 - 3 * (1 - x))
			s(ort, 0.42 * (0.4 + x), if bereit and zug > 0.05 then 1 - 0.85 * x * zug else 1, 0)
		end
		local ab = rampe(t, SCHUSS, SCHUSS + 0.5)
		for i, r in schussringe do
			local p, d = pfeilflug(SCHUSS + 0.05 * i)
			r(CFrame.lookAt(p, p - d), 2 + (16 - 2 * i) * raus(ab), 2 + (16 - 2 * i) * raus(ab), if ab > 0 and ab < 1 then ab else 1)
		end
		staub(basis * C(0, 0.3, 0), 4 + 34 * raus(ab), if ab > 0 and ab < 1 then 0.2 + 0.8 * ab else 1)
		zeichneTor(1, basis * CFrame.lookAt(TOR, V(-0.6, 5.2, -2.6)), 9, rampe(t, SCHUSS - 0.55, SCHUSS - 0.1) * (1 - rampe(t, HEIM, HEIM + 0.1)) * (if nr == 0 and t < HEIM then 1 else 0), t, FARBEN[1])
		zeichneTor(3, basis * CFrame.lookAt(V(0, 92, -86), V(0, 6, 4)), 27, raus(rampe(t, RISS, RISS + 0.35)) * (1 - rampe(t, 12.9, 13.25)), t, RGB(255, 236, 170))
		zeichneVogel(t)
		zeichneBaum(t)
		zeichnePuppen(t)
		schatten(basis * C(0, 0.36, 0), 6, if nr == 0 then 0.5 else 1)

		if eigene and cc then
			local gruen = weich(rampe(t, ZU + 0.3, BAUM + 1.0))
			if mitBuehne then
				if nr > 0 then
					local z = WELTEN[nr]
					Lighting.Brightness = z.hell
					Lighting.Ambient = z.licht
					Lighting.OutdoorAmbient = z.licht
					Lighting.ColorShift_Top = z.ton
				else
					Lighting.Brightness = mix(2.5, 2.8, gruen)
					Lighting.Ambient = RGB(124, 142, 118):Lerp(RGB(158, 134, 142), gruen)
					Lighting.OutdoorAmbient = RGB(140, 160, 132):Lerp(RGB(176, 150, 158), gruen)
					Lighting.ColorShift_Top = RGB(34, 26, 0):Lerp(RGB(44, 18, 14), gruen)
				end
			end
			local hell, kontrast, satt = 0, 0.10, 0.16
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { SCHUSS, 0.22, 7 }, { ZU + 0.05, 0.24, 4 }, { RISS, 0.16, 6 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, w in WELTEN do -- heller Sprung durch jedes Tor
				hell += 0.75 * math.max(0, 1 - math.abs(t - w.t0) / 0.09)
			end
			hell += 0.75 * math.max(0, 1 - math.abs(t - HEIM) / 0.09)
			for _, b in { { SCHUSS, RGB(170, 255, 200) }, { ZU, RGB(255, 190, 220) } } :: { { any } } do
				local e = t - b[1]
				if e >= 0 and e < 0.02 then
					hell, kontrast, satt = -0.9, 3, -1
				elseif e >= 0.02 and e < 0.05 then
					hell, kontrast, satt, ton = 0.05, 3.0, -1, b[2]
				end
			end
			-- Atem anhalten vor dem Schuss
			local ruhe = weich(rampe(t, SCHUSS - 0.7, SCHUSS - 0.2)) * (if t < SCHUSS then 1 else 0)
			kontrast += 0.18 * ruhe
			hell -= 0.10 * ruhe
			hell += 0.9 * rein(rampe(t, DAUER - 0.22, DAUER - 0.02))
			cc.Brightness = hell
			cc.Contrast = kontrast
			cc.Saturation = satt
			cc.TintColor = ton
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			local bh = (if hochkant then 0 else 0.08) * weich(rampe(t, 0, 0.5))
			if oben and unten then
				oben.Size = UDim2.fromScale(1, bh)
				unten.Size = UDim2.fromScale(1, bh)
			end
		end
	end

	local start = os.clock()
	local name = "Weltenbogen" .. tostring(start)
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
			warn("Weltenbogen:", fehler)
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
		warn("Weltenbogen konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (Steuerkreuz hoch) und Knopf auf dem Handy
ContextActionService:BindAction("Weltenbogen", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.DPadUp)
ContextActionService:SetTitle("Weltenbogen", "Bogen")
