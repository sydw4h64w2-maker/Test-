--!strict
-- Tuschedrache (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(12, 12, 16) -- Kontur
local GLUTROT = RGB(255, 206, 90) -- Kontur, wenn der Drache erwacht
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
	kopf = 0.026, kiefer = 0.026, geweih = 0.020, maehne = 0.020, bart = 0.014, braue = 0.016, leib = 0.055, kamm = 0.05, quaste = 0.05, bein = 0.04, bein_l = 0.04, krallen = 0.022, krallen_l = 0.022, beinhaar = 0.03, beinhaar_l = 0.03,
	stiel = 0.02, borsten = 0.02, zwinge = 0.016, krone1 = 0.007, krone2 = 0.007, schaum1 = 0.004, schaum2 = 0.004,
}
local GLANZ: { [string]: boolean } = { schaum1 = true, schaum2 = true, tropfen = true } -- einfarbig, aber beleuchtet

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
			p.Reflectance = if textur == "gold" then 0.14 elseif textur == "lack" then 0.08 else 0 -- Metall spiegelt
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
local TROPF: number, ZU: number = CFG.ERSTARREN, CFG.EINSCHLAG
local MALEN = 2.5 -- die Welt wird gemalt
local STEMPEL = 4.35 -- die rote Sonne
local KREIS, GEBURT = 4.9, 6.0 -- der Tuschekreis, der Drache kommt heraus
local BLIND = 8.2 -- Auge in Auge mit dem blinden Drachen
local SPRUNG, PUNKT = 9.5, 10.5 -- Sprung, der letzte Punkt im Auge
local BRUELL = 11.15
local STEIG, STURZ = 12.2, 13.1 -- er schraubt sich hoch und stürzt herab
local FLUG = 15.0 -- Rundflug über der bunten Welt
local SIEGEL = 16.85 -- der rote Stempel
local ROLLE, ROLLZU = 17.3, 18.05 -- alles war ein Rollbild, es rollt sich ein
local FERN = -CFG.ENTFERNUNG
local HK = 10.5 -- Größe des Drachenkopfs
local GLIEDER, ABST, DICK = 54, 4.8, 6.4 -- Leib: Stücke, Abstand, Radius
local ENSO = V(0, 54, -100)

-- Posen: Winkel in Grad (x,y,z). Arm: x=90 zeigt nach vorne, x=180 nach oben, z zur Seite. pin: Pinsel gegen den Arm.
type Pose = { [string]: { number } }
local STEHEN: Pose = {
	root = { 0, 0, 0 }, ra = { 0, 0, 0 }, la = { 0, 0, 0 }, rb = { 0, 0, 0 }, lb = { 0, 0, 0 },
	kopf = { 0, 0, 0 }, re = { 0, 0, 0 }, le = { 0, 0, 0 }, tief = { 0 }, vor = { 0 }, pin = { -40, 0, 0 },
}
local function pose(werte: Pose): Pose
	local p = table.clone(STEHEN)
	for k, v in werte do
		p[k] = v
	end
	return p
end
local TRAEUFEL = pose({ root = { 2, -14, 0 }, ra = { 146, 0, 4 }, la = { 8, 0, -8 }, rb = { 4, 0, 5 }, lb = { -6, 0, -5 }, kopf = { -4, 10, 0 }, pin = { -148, 0, 0 } })
local SENKEN = pose({ root = { -8, -10, 0 }, ra = { 70, 0, 6 }, la = { 14, 0, -14 }, rb = { 14, 0, 6 }, lb = { -16, 0, -6 }, kopf = { -18, 6, 0 }, tief = { 0.12 }, pin = { -76, 0, 0 } })
local HOLAUS = pose({ root = { 4, -62, 0 }, ra = { 60, 0, 62 }, la = { 50, 0, -30 }, rb = { 18, 0, 12 }, lb = { -20, 0, -12 }, kopf = { 6, 50, 0 }, tief = { 0.3 }, pin = { -20, 0, 0 } })
local ZUG1 = pose({ root = { -4, 58, 0 }, ra = { 104, 0, -30 }, la = { -30, 0, -30 }, rb = { -20, 0, 14 }, lb = { 24, 0, -12 }, kopf = { 8, -44, 0 }, tief = { 0.3 }, pin = { -14, 0, 0 } })
local ZUG2 = pose({ root = { 8, -30, 0 }, ra = { 168, 0, 34 }, la = { -20, 0, -24 }, rb = { 12, 0, 8 }, lb = { -14, 0, -8 }, kopf = { 16, 20, 0 }, pin = { -16, 0, 0 } })
local STOSS = pose({ root = { -14, 16, 0 }, ra = { 96, 0, -4 }, la = { -50, 0, -10 }, rb = { 34, 0, 6 }, lb = { -36, 0, -6 }, kopf = { 12, -10, 0 }, tief = { 0.35 }, vor = { 0.6 }, pin = { -4, 0, 0 } })
local UNTEN = pose({ root = { -10, 30, 0 }, ra = { 40, 0, -20 }, la = { 30, 0, -40 }, rb = { 10, 0, 10 }, lb = { -14, 0, -10 }, kopf = { 6, -20, 0 }, tief = { 0.2 }, pin = { -10, 0, 0 } })
local OBEN = pose({ root = { 10, 0, 0 }, ra = { 176, 0, 6 }, la = { 26, 0, -52 }, rb = { 8, 0, 8 }, lb = { -10, 0, -8 }, kopf = { 26, 0, 0 }, pin = { -6, 0, 0 } })
local STAUNEN = pose({ root = { 6, 0, 0 }, ra = { 14, 0, 14 }, la = { 14, 0, -24 }, rb = { 6, 0, 6 }, lb = { -8, 0, -6 }, kopf = { 30, 0, 0 }, pin = { -50, 0, 0 } })
local BLICK = pose({ root = { 0, 0, 0 }, ra = { 4, 0, 12 }, la = { -4, 0, -10 }, rb = { 0, 0, 5 }, lb = { 0, 0, -5 }, kopf = { 26, 0, 0 }, pin = { -56, 0, 0 } })
local DUCKEN = pose({ root = { -24, 20, 0 }, ra = { -40, 0, 20 }, la = { 30, 0, -20 }, rb = { 60, 0, 8 }, lb = { 20, 0, -8 }, kopf = { 34, -10, 0 }, tief = { 0.9 }, pin = { -30, 0, 0 } })
local FLIEGEN = pose({ root = { -10, 74, 0 }, ra = { 150, 0, 30 }, la = { -40, 0, -40 }, rb = { 40, 0, 8 }, lb = { -30, 0, -6 }, kopf = { 14, 0, 0 }, pin = { -30, 0, 0 } })
local TUPFEN = pose({ root = { -16, 90, 0 }, ra = { 104, 0, -4 }, la = { -56, 0, -26 }, rb = { 28, 0, 8 }, lb = { -42, 0, -6 }, kopf = { 12, 0, 0 }, pin = { -4, 0, 0 } })
local LANDEN = pose({ root = { -26, 0, 0 }, ra = { 30, 0, 50 }, la = { 60, 0, -20 }, rb = { 66, 0, 10 }, lb = { -10, 0, -10 }, kopf = { 26, 0, 0 }, tief = { 0.95 }, pin = { -20, 0, 0 } })
local BEFEHL = pose({ root = { -8, 10, 0 }, ra = { 88, 0, 0 }, la = { -30, 0, -20 }, rb = { 24, 0, 8 }, lb = { -28, 0, -8 }, kopf = { 6, -8, 0 }, tief = { 0.25 }, pin = { 0, 0, 0 } })
local VORNE = pose({ root = { 0, 180, 0 }, ra = { 10, 0, 12 }, la = { 0, 0, -8 }, rb = { 0, 0, 5 }, lb = { 0, 0, -5 }, kopf = { 2, 0, 0 }, pin = { -40, 0, 0 } })
local RUFEN = pose({ root = { 0, 168, 0 }, ra = { 10, 0, 12 }, la = { 118, 0, -34 }, rb = { 0, 0, 6 }, lb = { 0, 0, -6 }, kopf = { 14, -14, 0 }, pin = { -40, 0, 0 } })
local SCHULTER = pose({ root = { -4, 172, 0 }, ra = { 14, 0, 14 }, la = { 104, 0, -22 }, rb = { 6, 0, 5 }, lb = { -6, 0, -5 }, kopf = { 0, 4, 0 }, tief = { 0.08 }, pin = { -44, 0, 0 } })
local POSEN: { { any } } = {
	{ 0, TRAEUFEL }, { 1.3, TRAEUFEL }, { 1.7, SENKEN }, { 2.35, SENKEN }, { 2.62, HOLAUS }, { 2.84, ZUG1 }, { 3.12, ZUG1 }, { 3.3, HOLAUS }, { 3.5, ZUG2 }, { 3.72, HOLAUS }, { 3.92, ZUG1 }, { 4.08, UNTEN }, { 4.26, HOLAUS }, { STEMPEL, STOSS }, { 4.7, STOSS },
	{ KREIS, UNTEN }, { 5.2, ZUG2 }, { 5.45, OBEN }, { 5.7, UNTEN }, { 6.0, STAUNEN }, { 8.1, STAUNEN }, { 8.4, BLICK }, { 9.2, BLICK }, { SPRUNG - 0.02, DUCKEN }, { SPRUNG + 0.2, OBEN }, { 10.1, FLIEGEN }, { PUNKT - 0.02, TUPFEN }, { 10.72, TUPFEN }, { 11.0, FLIEGEN },
	{ 11.5, LANDEN }, { 12.0, LANDEN }, { 12.35, OBEN }, { 13.45, OBEN }, { 13.72, BEFEHL }, { 14.4, BEFEHL }, { 15.0, STAUNEN }, { 16.5, STAUNEN }, { 16.72, OBEN }, { SIEGEL, STOSS }, { 17.2, STOSS }, { ROLLE, VORNE }, { 17.8, VORNE }, { 18.0, RUFEN }, { 18.6, RUFEN }, { 18.72, SCHULTER }, { 99, SCHULTER },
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


-- Flugbahnen des Drachen --------------------------------------------------------
type Bahn = { p: { Vector3 }, l: { number }, n: number }
local function bahn(k: { Vector3 }): Bahn
	local p, l, s = {}, {}, 0
	local alt: Vector3? = nil
	for i = 1, #k - 1 do
		local a, b, c, d = k[math.max(i - 1, 1)], k[i], k[i + 1], k[math.min(i + 2, #k)]
		for j = 0, 23 do
			local x = j / 24
			local q = 0.5 * (2 * b + (c - a) * x + (2 * a - 5 * b + 4 * c - d) * x * x + (3 * b - 3 * c + d - a) * x * x * x)
			if alt then
				s += (q - alt).Magnitude
			end
			table.insert(p, q)
			table.insert(l, s)
			alt = q
		end
	end
	return { p = p, l = l, n = #p }
end
local function auf(b: Bahn, s: number): Vector3
	if s <= 0 then
		return b.p[1] + (b.p[1] - b.p[2]).Unit * -s
	elseif s >= b.l[b.n] then
		return b.p[b.n] + (b.p[b.n] - b.p[b.n - 1]).Unit * (s - b.l[b.n])
	end
	local lo, hi = 1, b.n
	while hi - lo > 1 do
		local m = (lo + hi) // 2
		if b.l[m] <= s then
			lo = m
		else
			hi = m
		end
	end
	return b.p[lo]:Lerp(b.p[hi], (s - b.l[lo]) / math.max(b.l[hi] - b.l[lo], 1e-4))
end
local wendel = {} -- schraubt sich über den Gegnern hoch und stürzt in der Mitte herab
for i = 0, 26 do
	local w = i / 26 * 2.4 * 2 * math.pi - 0.6
	table.insert(wendel, V(math.sin(w) * (46 - i * 0.55), 8 + i * 5.6, FERN + math.cos(w) * (46 - i * 0.55)))
end
for _, q in { V(-14, 184, FERN - 22), V(2, 200, FERN - 8), V(4, 186, FERN + 2), V(1, 150, FERN), V(0, 90, FERN), V(0, 0, FERN), V(0, -60, FERN), V(0, -260, FERN) } do
	table.insert(wendel, q)
end
-- {von, bis, Bahn, {{Zeit, Weg des Kopfs}}, Schlängeln, oben am Kopf}
local FLUEGE: { { any } } = {
	{ GEBURT - 0.1, BLIND, bahn({ V(0, 50, -460), V(0, 54, -300), ENSO, V(0, 50, -66), V(-20, 40, -22), V(-46, 44, 14), V(-44, 62, 46), V(-6, 74, 52), V(38, 74, 26), V(50, 78, -18), V(24, 88, -58), V(-24, 98, -72), V(-66, 104, -50), V(-80, 112, 0), V(-50, 120, 60) }),
		{ { GEBURT, 350 }, { 6.9, 440 }, { BLIND, 700 } }, 2.2, V(0, 1, 0) },
	{ BLIND, STEIG, bahn({ V(130, 150, -260), V(20, 168, -230), V(-86, 140, -200), V(-104, 96, -160), V(-60, 62, -128), V(10, 60, -122), V(66, 70, -118), V(84, 60, -98), V(62, 38, -86), V(26, 22, -78), V(4, 16.5, -62), V(0, 16, -44), V(0, 16, -10) }),
		{ { BLIND, 606 }, { 8.8, 636 }, { 9.4, 641 }, { 10.6, 641 }, { 11.0, 633 }, { BRUELL + 0.1, 648 }, { STEIG, 645 } }, 3.4, V(0, 1, 0) },
	{ STEIG, 14.9, bahn(wendel), { { STEIG, 120 }, { STURZ, 610 }, { 13.45, 700 }, { ZU, 893 }, { 14.9, 1190 } }, 1.2, V(0, 1, 0) },
	{ 14.9, ROLLE, bahn({ V(-208, -52, -140), V(-159, 10, -140), V(-109, 61, -131), V(-57, 76, -119), V(-10, 58, -109), V(35, 45, -103), V(69, 61, -106), V(68, 94, -117), V(31, 113, -122), V(-16, 102, -117), V(-47, 83, -106), V(-36, 65, -91), V(0, 61, -84), V(46, 72, -87), V(95, 103, -103) }),
		{ { 14.9, 60 }, { 15.6, 215 }, { 16.6, 370 }, { ROLLE, 420 } }, 3.0, V(0, 1, 0) },
}

-- Kamera: {Start, Ende, von, bis, Blick von, Blick bis, FOV von, FOV bis, {hochkant: Abstand, Seite}?}
local KAMERA: { { any } } = {
	{ 0, TROPF + 0.05, V(7.4, 3.6, -10.4), V(5.6, 1.9, -8.2), V(0.6, 3.9, -1.4), V(1.0, 2.0, -2.4), 52, 44, { 1.1, 0.9 } },
	{ TROPF + 0.05, MALEN, V(5, 15, -8), V(-6, 58, -14), V(1, 0, -4), V(0, 0, -14), 62, 66, { 1.1, 1 } },
	{ MALEN, 3.72, V(-3, 3.2, 13), V(0, 5.0, 20), V(0, 11, -40), V(0, 22, -60), 70, 74, { 1.0, 1 } },
	{ 3.72, KREIS, V(12, 1.7, 9), V(7, 2.4, 13), V(-4, 20, -60), V(-10, 34, -90), 76, 74, { 1.1, 1 } },
	{ KREIS, GEBURT, V(-9, 2.0, 5), V(-3, 3.0, 12), V(0, 30, -90), V(0, 38, -96), 74, 78, { 1.15, 1 } },
	{ GEBURT, 6.92, V(12, 12, -34), V(15, 20, -28), V(0, 52, -100), V(-8, 50, -66), 72, 84, { 1.1, 1 } },
	{ 6.92, BLIND, V(5, 1.6, 9), V(-3, 1.4, 10), V(-14, 44, -10), V(6, 66, -30), 92, 96, { 1.0, 1 } },
	{ BLIND, SPRUNG, V(34, 5, 2), V(29, 6, -2), V(-2, 14, -27), V(0, 13, -25), 66, 58, { 1.5, 1.05 } },
	{ SPRUNG, 10.16, V(3, 1.8, 11), V(8, 5, 6), V(2, 12, -20), V(6, 21, -30), 74, 70, { 1.1, 1 } },
	{ 10.16, 10.78, V(19, 24, -21), V(15, 22.5, -23), V(7, 19.2, -35), V(6.4, 19.2, -36), 52, 34, { 1.1, 0.9 } },
	{ 10.78, 11.55, V(13, 11, -4), V(17, 12, 0), V(1, 17, -36), V(0, 18, -36), 62, 72, { 1.2, 0.8 } },
	{ 11.55, STEIG, V(-34, 9, 22), V(-42, 14, 30), V(4, 44, -70), V(0, 52, -80), 74, 78, { 1.15, 0.8 } },
	{ STEIG, STURZ, V(16, 2.2, -34), V(10, 1.6, -40), V(0, 34, -66), V(0, 130, -62), 84, 92, { 1.0, 1 } },
	{ STURZ, 13.62, V(24, 232, -30), V(15, 196, -46), V(-2, 178, -70), V(0, 60, -63), 74, 84, { 1.15, 1 } },
	{ 13.62, 14.22, V(-30, 3.4, 10), V(-35, 4.6, 17), V(-4, 36, -62), V(-4, 28, -62), 78, 84, { 1.35, 1 } },
	{ 14.22, FLUG, V(0, 5, 26), V(0, 10, 42), V(0, 26, -62), V(0, 40, -90), 74, 80, { 1.05, 1 } },
	{ FLUG, ROLLE, V(-18, 4.4, 17), V(-7, 5.6, 23), V(4, 52, -150), V(2, 56, -150), 78, 74, { 1.05, 1 } },
	{ ROLLE, 99, V(2, 3.6, 22), V(-2.5, 3.3, 10.5), V(1, 12.4, -10), V(-0.6, 4.2, 0), 62, 50, { 1.3, 1 } },
}
local STOESSE = { { TROPF, 0.35, 7 }, { 2.84, 0.5, 7 }, { 3.5, 0.5, 7 }, { 3.92, 0.5, 7 }, { STEMPEL, 1.3, 6 }, { GEBURT, 1.2, 3 }, { PUNKT, 0.6, 9 }, { BRUELL, 2.6, 2.2 }, { ZU, 4.6, 4 }, { SIEGEL, 2.0, 7 } }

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
	local w = 0.25 * rampe(t, STEIG, STURZ) * (if t < ZU then 1 else 0)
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
	{ TROPF, "rbxasset://sounds/impact_water.mp3", 1.2, 1 }, { 2.75, WUSCH_TON, 1.4, 1 }, { 3.4, WUSCH_TON, 1.2, 1 }, { 3.85, WUSCH_TON, 1.5, 1 }, { STEMPEL, KNALL_TON, 1.3, 0.8 }, { KREIS, WUSCH_TON, 0.8, 1.2 }, { GEBURT, KNALL_TON, 0.6, 1.2 }, { 7.0, WUSCH_TON, 0.6, 1 },
	{ SPRUNG, WUSCH_TON, 1.6, 0.6 }, { PUNKT, KLICK_TON, 0.5, 2 }, { BRUELL, KNALL_TON, 0.5, 1.6 }, { STEIG, WUSCH_TON, 0.7, 1 }, { STURZ, WUSCH_TON, 0.5, 1.4 }, { ZU, KNALL_TON, 0.4, 2 }, { SIEGEL, KNALL_TON, 1.6, 0.8 }, { ROLLZU, WUSCH_TON, 1.4, 0.6 },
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
	meine.Name = "TuschedracheEffekte"
	buehne = meine
	local ziel = basis * V(0, zielHoehe, FERN)
	local welt = basis * C(0, zielHoehe, 0) -- der Drache und die Welt richten sich nach der Höhe der Gegner

	-- Farben: erst Tusche, dann bunt ---------------------------------------------------------------
	local TINTE, PAPIER = RGB(17, 17, 22), RGB(222, 213, 194)
	local himmel: Form? = nil

	-- Drache: jedes Teil einmal in Tusche und einmal in Farbe
	type Doppel = (cf: CFrame, s: Vector3, tr: number, bunt: boolean, hitze: number?) -> ()
	local function doppel(name: string, tusche: string, farbig: string): Doppel
		local a, b = form(name, tusche), form(name, farbig)
		return function(cf: CFrame, s: Vector3, tr: number, bunt: boolean, hitze: number?)
			a(cf, s, if bunt then 1 else tr)
			b(cf, s, if bunt then tr else 1, hitze)
		end
	end
	local leib: { Doppel }, kamm: { Doppel } = {}, {}
	for i = 1, GLIEDER do
		leib[i], kamm[i] = doppel("leib", "leib_t", "leib_f"), doppel("kamm", "haar_t", "haar_f")
	end
	local D: { [string]: Doppel } = {
		kopf = doppel("kopf", "kopf_t", "kopf_f"), kiefer = doppel("kiefer", "kopf_t", "kopf_f"), geweih = doppel("geweih", "horn_t", "horn_f"), maehne = doppel("maehne", "haar_t", "haar_f"), bart = doppel("bart", "haar_t", "haar_f"),
		braue = doppel("braue", "haar_t", "haar_f"), zunge = doppel("zunge", "fleisch_t", "fleisch"), gaumen = doppel("kugel", "fleisch_t", "fleisch"), boden = doppel("kugel", "fleisch_t", "fleisch"), schlund = doppel("kugel", "fleisch_t", "fleisch"), quaste = doppel("quaste", "haar_t", "haar_f"),
	}
	local zaehneO, zaehneU, augapfel = form("zaehne_o", "zahn"), form("zaehne_u", "zahn"), {}
	for i = 1, 2 do
		augapfel[i] = { hoehle = form("kugel", nil, RGB(9, 8, 11), true), ring = form("kugel", nil, RGB(206, 200, 188), true), weiss = form("kugel", nil, RGB(238, 232, 218), true), glut = form("kugel", nil, RGB(255, 196, 70), true), punkt = form("kugel", nil, RGB(8, 6, 8), true), schein = sprite("schein", RGB(255, 178, 60), 1.8), strahl = sprite("funkel", RGB(255, 226, 150), 1.8) }
	end
	local beine: { any } = {}
	for i, d in { { 11, 1 }, { 11, -1 }, { 32, 1 }, { 32, -1 } } do
		local l = if d[2] == 1 then "" else "_l"
		beine[i] = { an = d[1], s = d[2], bein = doppel("bein" .. l, "leib_t", "leib_f"), kr = doppel("krallen" .. l, "horn_t", "horn_f"), haar = doppel("beinhaar" .. l, "haar_t", "haar_f"), p = i * 1.7 }
	end
	local baerte: { any } = {} -- zwei lange Barthaare aus kurzen Stücken
	for s = 1, 2 do
		baerte[s] = {}
		for i = 1, 14 do
			baerte[s][i] = doppel("walze", "haar_t", "haar_f")
		end
	end
	local perlen = {} -- Tusche tropft vom Leib
	for i = 1, 26 do
		perlen[i] = { f = form("tropfen", nil, RGB(16, 16, 20)), i = math.floor(zufall(2, GLIEDER - 4)), p = zufall(0, 1), g = zufall(0.7, 1.7), d = V(zufall(-5, 5), 0, zufall(-5, 5)) }
	end
	local wellenglut = sprite("schein", RGB(255, 214, 110), 2)

	-- Enso: 40 Stücke, die der Reihe nach erscheinen
	local enso: { Form } = {}
	for i = 1, 40 do
		if netze["enso" .. i] then
			enso[i] = form("enso" .. i, nil, TINTE, true)
		end
	end
	local schlund, schlundRand = karte("flut", TINTE), karte("schein", TINTE)

	-- Pinsel in der Hand
	local PI = { stiel = form("stiel", "lack"), zwinge = form("zwinge", "gold"), borsten = form("borsten", "borste"), knauf = form("knauf", "lack") }
	local tropfen, tropfenHaengt = form("tropfen", nil, RGB(12, 12, 16)), form("tropfen", nil, RGB(12, 12, 16))
	local augenpunkt = sprite("klecks1", RGB(8, 6, 8), 1)

	-- Kulisse: {Bild, Ort der Unterkante, Breite, Höhe, Zeit, Dauer, Seite, Durchsicht Tusche, Farbe, Durchsicht Farbe, dreht sich mit}
	local kulisse: { any } = {}
	if mitBuehne then
		himmel = form("himmel", nil, PAPIER, true)
		for i, d in {
			{ "berg3", V(-70, -26, -470), 760, 250, 2.78, 0.5, "x", 0.45, RGB(128, 156, 214), 0.1 }, { "berg3", V(330, -26, -430), 620, 200, 2.95, 0.4, "x", 0.5, RGB(150, 150, 220), 0.15 }, { "berg2", V(-230, -16, -380), 520, 240, 2.86, 0.45, "x", 0.15, RGB(40, 104, 168), 0 },
			{ "berg1", V(210, -16, -360), 540, 236, 3.40, 0.4, "x", 0.12, RGB(28, 110, 150), 0 }, { "nebel", V(0, -30, -330), 1100, 90, 3.0, 0.5, "x", 0.25, RGB(255, 226, 200), 0.35 }, { "nadel", V(-160, -10, -250), 118, 236, 3.42, 0.35, "y", 0, RGB(20, 92, 116), 0 },
			{ "nadel", V(172, -10, -270), 100, 190, 3.52, 0.35, "y", 0.08, RGB(26, 84, 134), 0 }, { "nebel", V(-30, -16, -215), 700, 52, 3.6, 0.4, "x", 0.2, RGB(255, 232, 214), 0.3 }, { "pagode", V(-86, -1, -172), 54, 81, 3.50, 0.35, "y", 0, RGB(176, 34, 42), 0 },
			{ "tor", V(78, -1, -150), 50, 50, 3.86, 0.25, "x", 0, RGB(222, 52, 40), 0 }, { "schilf", V(-34, -0.6, -118), 84, 16, 3.9, 0.3, "x", 0, RGB(34, 126, 84), 0 }, { "schilf", V(44, -0.6, -112), 76, 14, 3.96, 0.3, "x", 0.05, RGB(48, 140, 84), 0 },
			{ "kiefer", V(-64, -1.5, -88), 66, 55, 3.94, 0.3, "x", 0, RGB(18, 86, 70), 0, 1 }, { "kirsche", V(62, -1, -86), 66, 66, 3.90, 0.3, "y", 0, RGB(78, 38, 44), 0, 1 }, { "bluetenmeer", V(62, -1, -85.4), 66, 66, 4.06, 0.3, "x", 0.25, RGB(255, 122, 164), 0, 1 },
			{ "bambus", V(-60, -2, -34), 27, 72, 3.94, 0.32, "y", 0, RGB(44, 130, 62), 0, 1 }, { "bambus", V(58, -2, -36), 25, 66, 4.0, 0.32, "y", 0.05, RGB(58, 142, 60), 0, 1 },
			{ "wolke1", V(-120, 96, -240), 120, 50, 3.7, 0.4, "x", 0.1, RGB(255, 246, 236), 0 }, { "wolke2", V(110, 128, -250), 130, 54, 3.8, 0.4, "x", 0.15, RGB(255, 236, 224), 0 }, { "kranich", V(-44, 82, -180), 15, 11, 4.1, 0.15, "x", 0, RGB(255, 252, 250), 0 }, { "kranich", V(-28, 90, -186), 11, 8, 4.15, 0.15, "x", 0.1, RGB(255, 252, 250), 0 },
			-- hinter der Figur, für den Blick zurück
			{ "berg1", V(120, -16, 330), 520, 216, 2.9, 0.4, "x", 0.2, RGB(46, 110, 164), 0 }, { "berg2", V(-260, -16, 320), 480, 210, 2.9, 0.4, "x", 0.25, RGB(66, 100, 170), 0 }, { "berg3", V(-420, -20, -40), 560, 190, 2.9, 0.4, "x", 0.3, RGB(96, 130, 196), 0 }, { "berg3", V(420, -20, 20), 560, 190, 2.9, 0.4, "x", 0.3, RGB(96, 130, 196), 0 },
			{ "kiefer", V(-74, -1.5, 70), 70, 58, 3.0, 0.3, "x", 0.05, RGB(18, 86, 70), 0, 1 }, { "kirsche", V(80, -1, 60), 60, 60, 3.0, 0.3, "y", 0, RGB(78, 38, 44), 0, 1 }, { "bluetenmeer", V(80, -1, 59.4), 60, 60, 3.1, 0.3, "x", 0.25, RGB(255, 122, 164), 0, 1 },
		} :: { { any } } do
			table.insert(kulisse, { f = karte(d[1], TINTE), ort = d[2], b = d[3], h = d[4], t0 = d[5], d = d[6], s = d[7], tr1 = d[8], farbe = d[9], tr2 = d[10], mit = d[11] == 1, vogel = d[1] == "kranich", wolke = string.find(d[1], "wolke") ~= nil, p = i, voll = if string.find(d[1], "berg") or d[1] == "nadel" then { karte(d[1], d[9]), karte(d[1], d[9]) } else {} })
		end
	end
	local sonne, sonnenschein = karte("sonne", RGB(206, 38, 34), 1), sprite("schein", RGB(255, 120, 60), 1.2)
	local sonnenklecks = karte("klecks2", RGB(206, 38, 34))
	local glut = {} -- Morgenrot am Horizont
	if mitBuehne then
		for i = 1, 8 do
			glut[i] = karte("verlauf", RGB(255, 168, 120))
		end
	end

	-- Pinselzüge in der Luft: {Zeit, Mitte, Breite, Höhe, Drehung, Farbe}
	local zuege = {}
	for i, d in { { 2.74, V(-2, 9, -26), 62, 13, 4, TINTE }, { 3.42, V(4, 24, -44), 62, 12, 62, TINTE }, { 3.86, V(0, 13, -34), 70, 14, -6, TINTE } } :: { { any } } do
		zuege[i] = { f = karte("strich", d[6]), t0 = d[1], ort = d[2], b = d[3], h = d[4], w = d[5] }
	end

	-- Kleckse am Boden, Farbflut, Spritzer
	local fleck1, fleck2, tropfRing = bodenbild("klecks1", TINTE, 1), bodenbild("klecks2", TINTE, 1), {}
	for i = 1, 4 do
		tropfRing[i] = bodenbild("ringtusche", TINTE, 1)
	end
	local fluten = {}
	for i, f in { RGB(24, 150, 170), RGB(250, 120, 150), RGB(255, 196, 84), RGB(40, 90, 190), RGB(96, 200, 150) } do
		fluten[i] = { f = bodenbild("flut", f, 1), t = (i - 1) * 0.07, r = ({ 1500, 300, 210, 460, 130 })[i], x = ({ 0, 34, -30, -14, 12 })[i], z = ({ 0, 16, 22, -34, -6 })[i], h = ({ 0, 3, 4, 1, 5 })[i], w = i * 70 }
	end
	local kronen = {}
	for i, f in { RGB(20, 168, 176), RGB(255, 96, 140), RGB(255, 190, 60), RGB(44, 84, 214), RGB(120, 220, 160) } do
		kronen[i] = { f = form(if i % 2 == 0 then "krone2" else "krone1", "welle" .. i, nil, false, f:Lerp(DUNKEL, 0.75)), s = form(if i % 2 == 0 then "schaum2" else "schaum1", nil, f:Lerp(WEISS, 0.82), false, f:Lerp(DUNKEL, 0.5)), t = ({ 0.02, 0.09, 0.15, 0.0, 0.2 })[i], r = ({ 26, 17, 10, 38, 6 })[i], h = ({ 44, 66, 96, 27, 128 })[i], w = i * 0.9 }
	end
	local PALETTE = { RGB(20, 168, 176), RGB(255, 96, 140), RGB(255, 190, 60), RGB(44, 84, 214), RGB(120, 220, 160), RGB(232, 60, 48) }
	local spritzer = {}
	for i = 1, 110 do
		local w, h = zufall(0, 2 * math.pi), zufall(40, 150)
		local r = zufall(14, 74)
		spritzer[i] = { f = form("tropfen", nil, PALETTE[i % 6 + 1]), v = V(math.sin(w) * r, h, math.cos(w) * r), g = zufall(0.8, 3.4), t0 = zufall(0, 0.12) }
	end
	local einschlagStrahl, einschlagBlitz = sprite("strahlen", WEISS, 2), sprite("schein", WEISS, 2.4)
	local blueten = {}
	for i = 1, 70 do
		blueten[i] = { f = sprite("bluete", if i % 3 == 0 then RGB(255, 214, 226) else RGB(255, 150, 184), 1), ort = V(zufall(-70, 70), zufall(0, 60), zufall(-100, 34)), p = zufall(0, 6.28), g = zufall(0.7, 1.7), v = zufall(4, 9) }
	end
	local schatten = {}
	for i = 1, 3 do
		schatten[i] = bodenbild("schein", RGB(30, 28, 40), 1)
	end

	-- Stempel und Rollbild
	local siegel, siegelKlecks = karte("siegel", RGB(206, 30, 30)), karte("klecks2", RGB(206, 30, 30))
	local R = { bild = karte("gemaelde", WEISS), stoff = form("quader", "brokat"), stab1 = form("walze", "lack"), stab2 = form("walze", "lack"), rolle = form("walze", "brokat"), siegel = karte("siegel", RGB(206, 30, 30)), schnur = teil(BLOCK, V(0.2, 0.2, 0.2), RGB(150, 24, 30)) }
	local knaeufe = {}
	for i = 1, 4 do
		knaeufe[i] = form("knauf", "gold")
	end
	local schlusspunkt = karte("klecks1", TINTE)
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

	-- Gegner: für den Angreifer wirbeln Nachbildungen durch die Luft
	type Puppe = { wurzel: BasePart, teile: { { any } }, n: number, start: CFrame?, klecks: Karte, schatten: (CFrame, number, number) -> () }
	local puppen: { Puppe } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #puppen < 12 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1, klecks = karte("klecks1", TINTE), schatten = bodenbild("schein", RGB(30, 28, 40), 1) }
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
	local function buntAb(t: number, ort: Vector3): number -- die Farbe breitet sich vom Einschlag her aus
		local d = (ort - V(0, 0, FERN)).Magnitude
		return weich(rampe(t, ZU + 0.05 + d / 520, ZU + 0.45 + d / 520))
	end
	local function blaettern(t: number): boolean -- ab hier ist alles nur noch ein Bild
		return t >= ROLLE
	end

	-- Drache ----------------------------------------------------------------------------------------
	local lagen: { CFrame } = {}
	local kopfLage = CFrame.identity
	local function weg(liste: { { number } }, t: number): number
		local i = 1
		while i < #liste - 1 and liste[i + 1][1] <= t do
			i += 1
		end
		local a, b = liste[i], liste[i + 1]
		return mix(a[2], b[2], rampe(t, a[1], b[1]))
	end
	-- berechnet die Lage aller Glieder; liefert false, wenn der Drache gerade nicht da ist
	local function fliege(t: number): boolean
		local flug: { any }? = nil
		for _, f in FLUEGE do
			if t >= f[1] and t < f[2] then
				flug = f
			end
		end
		if not flug then
			return false
		end
		local b: Bahn = flug[3]
		local s = weg(flug[4], t)
		local punkte: { Vector3 } = {}
		local amp: number = flug[5]
		for i = 0, GLIEDER do
			local q = auf(b, s - i * ABST)
			local v = (auf(b, s - i * ABST + 2) - q).Unit
			local quer = v:Cross(V(0, 1, 0))
			quer = if quer.Magnitude > 0.05 then quer.Unit else V(1, 0, 0)
			local a = amp * math.min(i / 9, 1)
			punkte[i + 1] = q + quer * (math.sin(i * 0.30 - t * 3.4) * a) + quer:Cross(v) * (math.cos(i * 0.23 - t * 2.7) * a * 0.7)
		end
		local oben: Vector3 = flug[6]
		for i = 1, GLIEDER do
			local vor = (punkte[i] - punkte[i + 1]).Unit
			oben = oben - vor * oben:Dot(vor)
			oben = if oben.Magnitude > 0.02 then oben.Unit else V(0, 0, 1)
			-- richtet sich langsam wieder auf, damit der Rücken oben bleibt
			local soll = V(0, 1, 0) - vor * vor.Y
			oben = (oben + soll * 0.10).Unit
			oben = (oben - vor * oben:Dot(vor)).Unit
			lagen[i] = CFrame.fromMatrix((punkte[i] + punkte[i + 1]) / 2, oben:Cross(-vor), oben, -vor)
		end
		-- Kopf: Nicken und Drehen je nach Moment
		local nick, dreh, kipp = 0, 0, 0
		if t >= BLIND and t < STEIG then
			local lausch = weich(rampe(t, 8.5, 9.1)) * (1 - weich(rampe(t, 9.6, 10.2)))
			kipp = 14 * lausch
			nick = -8 * weich(rampe(t, BLIND, 8.7)) - 3 * math.sin(t * 1.7) + 34 * raus(rampe(t, BRUELL - 0.05, BRUELL + 0.2)) * (1 - weich(rampe(t, 11.8, STEIG)))
			dreh = -10 * weich(rampe(t, 9.6, 10.3)) * (1 - weich(rampe(t, 10.8, 11.1)))
			nick -= 14 * weich(rampe(t, 10.8, BRUELL - 0.05)) * (1 - rampe(t, BRUELL - 0.05, BRUELL + 0.05))
		elseif t < BLIND then
			nick = -4 + 5 * math.sin(t * 3)
		end
		local hals = lagen[1]
		kopfLage = hals * C(0, 0, -ABST / 2) * grad(nick, dreh, kipp) * C(0, -0.03 * HK, -0.50 * HK)
		return true
	end
	local AUGE = V(-0.56, 0.27, -0.16)
	-- wo die Figur schwebt, wenn sie den Punkt setzt
	fliege(PUNKT)
	local augeWelt = kopfLage * (AUGE * HK)
	local TUPF = augeWelt + V(6.5, -0.7, 0.4) - V(0, 3, 0)
	local function figurOrt(t: number): Vector3
		if t < SPRUNG or t > 11.45 then
			return V(0, 0, 0)
		elseif t < PUNKT then
			local x = rampe(t, SPRUNG, PUNKT - 0.02)
			local y = weich(x)
			return V(TUPF.X * y + 5 * math.sin(math.pi * x), TUPF.Y * raus(x) + 2.5 * math.sin(math.pi * x), TUPF.Z * y)
		elseif t < 10.72 then
			return TUPF
		end
		local x = rampe(t, 10.72, 11.45)
		return V(TUPF.X * (1 - weich(x)), TUPF.Y * (1 - x * x) + 3 * math.sin(math.pi * x), TUPF.Z * (1 - weich(x)))
	end

	local function zeichneDrache(t: number)
		local da = fliege(t) and not blaettern(t)
		local geburt = t < BLIND
		local tauch = t >= STURZ and t < 14.9
		local function sichtbarBei(p: Vector3): boolean
			if not da then
				return false
			elseif geburt then
				return p.Z > ENSO.Z - 3 or p.Y > 90 -- was noch hinter dem Kreis liegt, ist noch nicht gemalt
			elseif tauch or t >= 14.9 then
				return p.Y > -5
			end
			return true
		end
		local welle = -99
		for i = 1, GLIEDER do
			local cf = lagen[i] or CFrame.identity
			local x = i / GLIEDER
			local r = DICK * (0.74 + 0.26 * weich(rampe(i, 1, 9))) * (1 - 0.80 * rampe(x, 0.52, 1) ^ 1.25)
			r *= 1 + 0.02 * math.sin(i * 0.6 - t * 4)
			local bunt = t >= PUNKT + 0.34 + i * 0.021
			if bunt and i < GLIEDER then
				welle = i
			end
			local glut = if bunt then math.exp(-(t - (PUNKT + 0.34 + i * 0.021)) * 5) else 0
			local tr = if sichtbarBei(cf.Position) then 0 else 1
			local lage = welt * cf
			leib[i](lage, V(r, r, ABST * (1 + 0.10 * glut)), tr, bunt, glut)
			kamm[i](lage, V(r * 0.80, r * (0.86 + 0.10 * math.sin(i * 0.9 - t * 7)), ABST * 1.55), tr, bunt, glut)
		end
		-- Wellenfront der Farbe
		local laeuft = t > PUNKT + 0.3 and welle > 0 and welle < GLIEDER - 1 and da
		wellenglut(welt * (lagen[math.max(welle, 1)] or CFrame.identity).Position, 46, if laeuft then 0.25 else 1, 0)

		local bunt = t >= PUNKT + 0.22
		local ktr = if sichtbarBei(kopfLage.Position) then 0 else 1
		local kopf = welt * kopfLage
		local s = V(HK, HK, HK)
		local kglut = if bunt then math.exp(-(t - PUNKT - 0.22) * 4) else 0
		local maul = 6 + 4 * math.sin(t * 2.1)
		if geburt then
			maul = 30 * weich(rampe(t, GEBURT, 6.4)) + 4 * math.sin(t * 5) + 4
		elseif t >= BLIND and t < STEIG then
			maul = 5 + 2.5 * math.sin(t * 1.9) + 42 * raus(rampe(t, BRUELL - 0.04, BRUELL + 0.12)) * (1 - weich(rampe(t, 11.75, STEIG)))
		elseif t >= STURZ then
			maul = 34 * rampe(t, STURZ, STURZ + 0.3) * (if t < 14.9 then 1 else 0.3)
		end
		D.kopf(kopf, s, ktr, bunt, kglut)
		local weht = grad(2 * math.sin(t * 4), 3 * math.sin(t * 3.1), 0)
		D.maehne(kopf * C(0, 0, 0.12 * HK) * weht, s * 1.04, ktr, bunt, kglut)
		D.geweih(kopf, s, ktr, bunt, kglut)
		D.braue(kopf, s, ktr, bunt, kglut)
		local kiefer = kopf * C(V(0, -0.27, 0.22) * HK) * grad(-maul, 0, 0)
		D.kiefer(kiefer, s, ktr, bunt, kglut)
		D.zunge(kiefer * C(0, 0.04 * HK, 0) * grad(8 * math.sin(t * 6) - 2 + maul * 0.25, 0, 0), s * 0.92, ktr, bunt)
		-- Rachen: dunkelrotes Fleisch an Gaumen und Unterkiefer
		D.gaumen(kopf * C(V(0, -0.23, -0.52) * HK) * grad(3, 0, 0), V(0.40, 0.05, 0.84) * HK, ktr, bunt)
		D.boden(kiefer * C(V(0, 0.045, -0.72) * HK), V(0.32, 0.045, 0.78) * HK, ktr, bunt)
		D.schlund(kopf * C(V(0, -0.24, 0.10) * HK), V(0.38, 0.26, 0.26) * HK, ktr, bunt)
		D.bart(kiefer * grad(3 * math.sin(t * 3.3), 0, 3 * math.sin(t * 2.7)), s, ktr, bunt, kglut)
		zaehneO(kopf, s, ktr)
		zaehneU(kiefer, s, ktr)

		-- Augen: blind weiß, dann der Punkt, dann Glut
		for i, a in augapfel do
			local seite = if i == 1 then -1 else 1
			local auge = V(-AUGE.X * seite, AUGE.Y, AUGE.Z) * V(-1, 1, 1)
			auge = V(0.56 * seite, 0.27, -0.16)
			local ort = kopf * C(auge * HK)
			local g = 0.185 * HK
			local wach = t >= PUNKT + (if i == 1 then 0.17 else 0.22)
			local raus_ = V(0.86 * seite, 0.16, -0.48).Unit
			a.hoehle(ort * CFrame.lookAt(raus_ * (g * -0.06), raus_ * 9), V(g * 1.20, g * 1.14, g * 0.72), ktr)
			a.weiss(ort, eins(g), if wach then 1 else ktr)
			a.glut(ort, eins(g), if wach then ktr else 1)
			local aus = V(0.86 * seite, 0.16, -0.48).Unit
			local wachs = if i == 1 then raus(rampe(t, PUNKT, PUNKT + 0.13)) else rampe(t, PUNKT + 0.16, PUNKT + 0.24)
			local schmal = if wach then 0.40 + 0.06 * math.sin(t * 3) else 1
			local function kappe(rho: number): CFrame -- Kugelkappe, die knapp aus dem Augapfel ragt
				return CFrame.lookAt((ort * C(aus * g * (1.07 - rho))).Position, (ort * C(aus * g * 9)).Position, kopf.UpVector)
			end
			a.ring(kappe(0.80) * C(0, 0, 0.02 * g), eins(g * 0.80), if wach then 1 else ktr)
			local rho = 0.70 * math.max(wachs, 0.01)
			a.punkt(kappe(rho), V(g * rho * schmal, g * rho, g * rho), if wachs > 0.02 then ktr else 1)
			local funk = if wach then 1 else 0
			local blitz = if wach then math.exp(-(t - PUNKT - 0.17) * 9) else 0
			local vorn = (ort * C(aus * g * 2.2)).Position
			local sieht = (ort:VectorToWorldSpace(aus)):Dot((cam.CFrame.Position - ort.Position).Unit)
			a.schein(vorn, 8 + 7 * blitz, if funk > 0 and ktr < 1 and sieht > 0.05 then 0.55 - 0.15 * blitz else 1, 0)
			a.strahl(vorn, 11 + 24 * blitz, if funk > 0 and ktr < 1 and sieht > 0.05 then 0.45 - 0.35 * blitz else 1, 12 + t * 20)
		end

		-- lange Barthaare: folgen dem Kopf mit Verzug
		for k, haar in baerte do
			local seite = if k == 1 then -1 else 1
			local p = kopf * (V(0.30 * seite, -0.02, -1.42) * HK)
			local ri = kopf:VectorToWorldSpace(V(0.72 * seite, 0.45, -0.35).Unit)
			local zurueck = kopf:VectorToWorldSpace(V(0.30 * seite, 0.05, 1).Unit)
			for i, f in haar do
				local x = i / #haar
				ri = (ri + zurueck * 0.17 + kopf:VectorToWorldSpace(V(math.sin(t * 4 - i * 0.55 + k) * 0.16, math.cos(t * 3.4 - i * 0.6) * 0.20, 0))).Unit
				local q = p + ri * (0.20 * HK)
				local d = 0.034 * HK * (1 - 0.82 * x)
				f(CFrame.lookAt((p + q) / 2, q, kopf.UpVector) * grad(90, 0, 0), V(d * 2, 0.215 * HK, d * 2), ktr, bunt, kglut)
				p = q
			end
		end

		-- Beine und Schwanzquaste
		for _, b in beine do
			local cf = lagen[b.an] or CFrame.identity
			local bu = t >= PUNKT + 0.34 + b.an * 0.021
			local tr = if sichtbarBei(cf.Position) then 0 else 1
			local lage = welt * cf * C(V(0.62 * b.s, -0.45, 0) * DICK) * grad(-30 + 16 * math.sin(t * 3.2 + b.p), 0, 16 * b.s + 6 * math.sin(t * 2.3 + b.p))
			local g = eins(DICK * 1.08)
			b.bein(lage, g, tr, bu)
			b.kr(lage, g, tr, bu)
			b.haar(lage, g, tr, bu)
		end
		local e = lagen[GLIEDER] or CFrame.identity
		D.quaste(welt * e * C(0, 0, ABST * 0.4) * grad(0, 0, t * 20), eins(DICK * 0.95), if sichtbarBei(e.Position) then 0 else 1, t >= PUNKT + 0.34 + GLIEDER * 0.021)

		-- Tusche tropft vom Leib, solange er noch nicht bunt ist
		for _, q in perlen do
			local x = (t * 0.9 + q.p) % 1
			local von = (lagen[q.i] or CFrame.identity).Position
			local ort = von + q.d + V(0, -4 - 60 * x * x, 0)
			local an = da and t < PUNKT + 0.3 and sichtbarBei(von) and ort.Y > 0.2
			q.f(welt * C(ort), V(1, 1 + 1.4 * x, 1) * (q.g * math.min(x * 5, 1)), if an then 0 else 1)
		end
	end

	-- Welt --------------------------------------------------------------------------------------------
	local function zurKamera(ort: Vector3, aufrecht: boolean): CFrame
		local auge = cam.CFrame.Position
		return CFrame.lookAt(ort, if aufrecht then V(auge.X, ort.Y, auge.Z) else auge)
	end
	local function zeichneWelt(t: number)
		local weg2 = blaettern(t)
		local h = if weg2 then 0 else buntAb(t, V(0, 0, FERN + 60))
		if himmel then
			himmel(basis, eins(900), 0, 0, PAPIER:Lerp(RGB(74, 158, 176), h))
		end
		for i, g in glut do
			local w = (i - 0.5) / 8 * 2 * math.pi
			local ort = V(math.sin(w) * 640, 190, math.cos(w) * 640)
			g(basis * CFrame.lookAt(ort, V(0, 190, 0)), 534, 520, if h > 0.01 then 1 - 0.98 * h else 1, 1, "x", RGB(255, 186, 120))
		end
		for _, k in kulisse do
			local x = raus(rampe(t, k.t0, k.t0 + k.d))
			local ort: Vector3 = k.ort
			local f = if weg2 then 0 else buntAb(t, ort)
			if k.vogel then
				local a = t - k.t0
				ort += V(a * 5.5, 2.2 * math.sin(a * 2.2 + k.p), 0)
			elseif k.wolke then
				ort += V(1.6 * (t - k.t0), 0, 0)
			end
			local mitte = basis * (ort + V(0, k.h / 2, 0))
			local lage: CFrame
			if k.mit then
				lage = zurKamera(mitte, true) * grad(0, 0, 0.8 * math.sin(t * 1.3 + k.p))
			else
				lage = CFrame.lookAt(mitte, basis * V(0, ort.Y + k.h / 2, 0))
			end
			local farbe = TINTE:Lerp(k.farbe, f)
			local stoss = math.sin(math.pi * f) * 0.05
			k.f(lage, k.b * (1 + stoss), k.h * (1 + stoss), if weg2 then 1 else mix(k.tr1, k.tr2, f), x, k.s, farbe)
			for j, f2 in k.voll do -- im bunten Bild werden die Berge kräftiger
				f2(lage + (lage.LookVector * 0.4 * j), k.b, k.h, if weg2 then 1 else 1 - (1 - k.tr2) * f, 1, "x")
			end
		end
		-- rote Sonne: mit einem Stoß hingesetzt
		local so = basis * V(72, 128, -395)
		local sx = rampe(t, STEMPEL, STEMPEL + 0.16)
		local sf = if weg2 then 0 else buntAb(t, V(72, 60, -300))
		local sg = 112 * (if sx > 0 then 1.35 - 0.35 * raus(sx) else 0.01) * (1 + 0.12 * sf)
		local zeig = if t >= STEMPEL and not weg2 and mitBuehne then 0 else 1
		sonne(CFrame.lookAt(so, basis * V(0, 40, 0)), sg, sg, zeig, 1, "x", RGB(206, 38, 34):Lerp(RGB(255, 92, 52), sf))
		sonnenschein(so + basis:VectorToWorldSpace(V(-4, -4, 24)), 330, if zeig == 0 and sf > 0.02 then 1 - 0.45 * sf else 1, 0)
		local kx = rampe(t, STEMPEL, STEMPEL + 0.12)
		sonnenklecks(CFrame.lookAt(so + basis:VectorToWorldSpace(V(0, 0, 1)), basis * V(0, 40, 0)) * grad(0, 0, 40), 215 * raus(kx), 215 * raus(kx), if zeig == 0 and kx > 0 and t < 5.4 then 0.05 + 0.95 * rampe(t, 4.8, 5.4) else 1)

		-- Pinselzüge, die durch die Luft gehen und verwehen
		for _, z in zuege do
			local a = t - z.t0
			local x = raus(rampe(a, 0, 0.22))
			z.f(basis * C(z.ort) * CFrame.Angles(0, math.pi, 0) * grad(0, 0, -z.w), z.b, z.h * (1 - 0.5 * rampe(a, 0.25, 0.62)), if a > 0 and a < 0.62 then rein(rampe(a, 0.22, 0.62)) else 1, x, "x")
		end

		-- Enso
		local kreisWeg = rampe(t, BRUELL, BRUELL + 0.35)
		local eg = ENSO + V(0, 0, 0)
		local bau = rampe(t, KREIS + 0.12, KREIS + 0.80)
		for i, f in enso do
			local an = bau * 40 >= i - 0.5 and not weg2
			local frisch = math.clamp(bau * 40 - i, 0, 3) / 3
			local gr = 55 * (1 + 0.5 * raus(kreisWeg)) * (1 + 0.012 * math.sin(t * 2))
			f(welt * C(eg) * grad(0, 0, 0), V(gr, gr, 14) * (0.92 + 0.08 * frisch), if an and kreisWeg < 1 then kreisWeg else 1)
		end
		-- im Kreis läuft die Tusche zusammen, daraus kommt der Drache
		local sr = weich(rampe(t, 5.62, GEBURT)) * (1 - weich(rampe(t, 7.5, 8.1)))
		schlund(welt * CFrame.lookAt(eg + V(0, 0, 0.6), eg + V(0, 0, 9)) * grad(0, 0, t * 90), 86 * sr, 86 * sr, if sr > 0.01 then 0 else 1)
		schlundRand(welt * CFrame.lookAt(eg + V(0, 0, 1.2), eg + V(0, 0, 9)), 116 * sr, 116 * sr, if sr > 0.01 then 0.35 else 1)
	end

	local function zeichneEffekte(t: number, handCF: CFrame)
		local weg2 = blaettern(t)
		-- Pinsel
		local pg = 1.5
		local pinsel = handCF * C(0, -0.6 * pg + 0.8 * (1 - weich(rampe(t, 1.3, 1.7))), 0)
		PI.stiel(pinsel, eins(pg), 0)
		PI.zwinge(pinsel, eins(pg), 0)
		PI.knauf(pinsel * C(0, 2.05 * pg, 0), eins(pg * 0.8), 0)
		PI.borsten(pinsel, eins(pg), 0)
		local spitze = (pinsel * C(0, -2.55 * pg, 0)).Position

		-- der erste Tropfen
		local haengt = weich(rampe(t, 0.15, 0.85))
		local los = 0.92
		tropfenHaengt(C(spitze + V(0, -0.2 * haengt, 0)), eins(0.55 * haengt), if t > 0.15 and t < los then 0 else 1)
		local unten = basis * V(0, 0.06, 0)
		local fall = rampe(t, los, TROPF)
		local fx = V(spitze.X, mix(spitze.Y - 0.2, unten.Y, fall * fall), spitze.Z)
		tropfen(C(fx), V(0.5, 0.55 + 0.4 * fall, 0.5), if t >= los and t < TROPF then 0 else 1)
		-- Klecks breitet sich aus, Ringe laufen über das Blatt
		local a = t - TROPF
		local mitte = V(1.9, 0, -3.4)
		local kl = 3.4 * raus(rampe(a, 0, 0.12)) + 30 * weich(rampe(a, 0.1, 1.2))
		local ktr = if a > 0 and not weg2 then math.max(rampe(t, 2.6, 3.4) * (1 - 0), 0) else 1
		fleck1(basis * C(mitte + V(0, 0.05, 0)) * grad(0, 40, 0), kl, ktr)
		fleck2(basis * C(mitte + V(-3, 0.09, -9)) * grad(0, 130, 0), 26 * raus(rampe(a, 0.25, 0.9)), if a > 0.25 then ktr else 1)
		for i, r in tropfRing do
			local x = rampe(a, (i - 1) * 0.16, 1.2 + (i - 1) * 0.16)
			r(basis * C(mitte + V(0, 0.12 + i * 0.02, 0)) * grad(0, i * 50, 0), 5 + 105 * raus(x), if x > 0 and x < 1 and not weg2 then 0.05 + 0.95 * x else 1)
		end

		-- Schatten unter der Figur und dem Drachenkopf
		local fig = figurOrt(t)
		schatten[1](basis * C(fig.X, 0.04, fig.Z), 7, 0.45 + 0.5 * math.clamp(fig.Y / 14, 0, 1))
		schatten[2](welt * C(kopfLage.X, 0.05, kopfLage.Z), 46, if t >= BLIND and t < STEIG then 0.62 else 1)
		schatten[3](welt * C(0, 0.05, FERN), 90, if t >= STEIG and t < ZU then 0.75 - 0.35 * rampe(t, STURZ, ZU) else 1)

		-- der Punkt im Auge
		local p = t - PUNKT
		augenpunkt((welt * CFrame.new(augeWelt + V(2.6, 0.1, 0.3))).Position, 4.4 * raus(rampe(p, 0, 0.05)), if p > 0 and p < 0.13 then 0.3 + 0.7 * rampe(p, 0.02, 0.13) else 1, 30)

		-- Einschlag: Farbe spritzt auf und überflutet das Blatt
		local e = t - ZU
		for _, f in fluten do
			local x = raus(rampe(e, f.t, f.t + 1.1))
			f.f(welt * C(f.x, 0.10 + f.h * 0.03, FERN + f.z) * grad(0, f.w, 0), f.r * x, if e > f.t and not weg2 then 0.12 + 0.18 * rampe(e, 0.6, 2) else 1)
		end
		for _, k in kronen do
			local q = e - k.t
			local x = raus(rampe(q, 0, 0.42))
			local y = math.sin(math.pi * math.min(rampe(q, 0, 1.25) ^ 0.62, 1))
			local lage, mass = welt * C(0, -1, FERN) * grad(0, k.w * 57 + q * 14, 0), V(k.r * (0.5 + 0.9 * x), math.max(k.h * y, 0.1), k.r * (0.5 + 0.9 * x))
			local tr = if q > 0 and q < 1.25 and not weg2 then 0 else 1
			k.f(lage, mass, tr)
			k.s(lage, mass, tr)
		end
		for _, s in spritzer do
			local q = e - s.t0
			local v: Vector3 = s.v
			local ort = V(0, 2, FERN) + v * q + V(0, -78 * q * q, 0)
			local ri = v + V(0, -156 * q, 0)
			local an = q > 0 and ort.Y > 0 and not weg2
			local wo = welt * ort
			local nah = (wo - cam.CFrame.Position).Magnitude
			s.f(CFrame.lookAt(wo, wo + basis:VectorToWorldSpace(ri), V(0.01, 0, 1)) * grad(-90, 0, 0), V(1, 1.3, 1) * (s.g * math.clamp((nah - 6) / 30, 0.05, 1)), if an and nah > 7 then 0 else 1)
		end
		local mitteE = welt * V(0, 12, FERN)
		einschlagStrahl(mitteE, 130 + 260 * e, if e > 0 and e < 0.3 then 0.25 + 0.75 * e / 0.3 else 1, 15)
		einschlagBlitz(mitteE, 150, if e > 0 and e < 0.24 then 0.25 + 0.75 * e / 0.24 else 1, 0)

		-- Kirschblüten im Wind
		for _, b in blueten do
			local q = t - 14.7
			local ort: Vector3 = b.ort + V(q * b.v, -q * b.v * 0.55 + 1.5 * math.sin(t * 1.8 + b.p), 2 * math.cos(t * 1.4 + b.p))
			ort = V((ort.X + 70) % 140 - 70, ort.Y % 60, ort.Z)
			local wo = basis * ort
			local nah = (wo - cam.CFrame.Position).Magnitude
			b.f(wo, b.g * (1.2 + 0.5 * math.sin(t * 3 + b.p)), if q > 0 and not weg2 and nah > 8 then 1 - 0.95 * math.min(q * 2, 1) else 1, (t * 80 + b.p * 57) % 360, b.g * 1.5)
		end

		-- roter Stempel, unten rechts im Bild
		local z = t - SIEGEL
		local cf = cam.CFrame
		local fov = math.tan(math.rad(cam.FieldOfView / 2))
		local schmal = math.min(cam.ViewportSize.X / cam.ViewportSize.Y, 1.6)
		local st = 0.62 * fov * 10 * (if z > 0 then 1 + 1.4 * (1 - raus(rampe(z, 0, 0.09))) else 1) * math.min(schmal, 1)
		local so = cf * C(fov * 10 * schmal * 0.60, -fov * 10 * 0.46, -10) * CFrame.Angles(0, math.pi, 0)
		siegel(so * grad(0, 0, 5), st, st, if z > 0 and not weg2 then 0 else 1)
		siegelKlecks(so * C(0, 0, 0.05), st * 1.9, st * 1.9, if z > 0.05 and not weg2 then 0.58 else 1)

		-- Rollbild
		local r = t - ROLLE
		local zeig = r >= 0
		local rollt = weich(rampe(t, ROLLE + 0.42, ROLLZU))
		local flug = weich(rampe(t, ROLLZU + 0.08, 18.62))
		local k = mix(1, 0.17, flug)
		local links = (char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm") or char:FindFirstChild("HumanoidRootPart")) :: BasePart
		local ziel2 = links.CFrame * C(0, if links.Name == "Left Arm" then -1.15 else -0.25, 0) * grad(90, 0, 0) -- landet in der linken Hand
		local anker = (basis * C(0, 26.5 + 0.25 * math.sin(t * 2), -11)):Lerp(ziel2, flug)
		local bogen: Vector3 = basis:VectorToWorldSpace(V(3.5, 4, 0) * math.sin(math.pi * flug))
		anker += bogen
		local H, B = 27 * (1 - rollt), 17
		local ztr = if zeig then 0 else 1
		local roll = 0.55 + 0.75 * math.sqrt(rollt)
		R.stab1(anker * grad(0, 0, 90), V(1.1, B + 1.6, 1.1) * k, ztr)
		R.stoff(anker * C(0, -H / 2 * k, 0), V(B, math.max(H, 0.05), 0.12) * k, if zeig and rollt < 0.995 then 0 else 1)
		local bh = 21.4 -- Bildfeld
		local oben = 2.8
		local frei = math.clamp((H - oben) / bh, 0, 1)
		R.bild(anker * C(0, -(oben + bh / 2) * k, 0.10 * k) * CFrame.Angles(0, math.pi, 0), 14.6 * k, bh * k, if zeig and frei > 0.002 then 0 else 1, frei, "o")
		R.siegel(anker * C(5.4 * k, -(oben + bh - 2.4) * k, 0.16 * k) * CFrame.Angles(0, math.pi, 0), 2.6 * k, 2.6 * k, if zeig and H > oben + bh - 0.6 then 0 else 1)
		local ust = anker * C(0, -H * k, 0.05 * k)
		R.stab2(ust * grad(0, 0, 90), V(1.1, B + 1.6, 1.1) * k, ztr)
		R.rolle(ust * grad(H * 40, 0, 0) * grad(0, 0, 90), V(roll * 2, B, roll * 2) * k, ztr)
		for i, f in knaeufe do
			local seite = if i % 2 == 0 then 1 else -1
			f((if i <= 2 then anker else ust) * C((B / 2 + 0.3) * seite * k, 0, 0) * grad(0, 0, -90 * seite), eins(1.7 * k), ztr)
		end

		-- letzter Tropfen: das Blatt wird schwarz
		local ende = rein(rampe(t, 19.0, 19.32))
		schlusspunkt(cf * CFrame.new(0, 0, -3) * CFrame.Angles(0, math.pi, 0) * grad(0, 0, 200 * ende), 40 * ende, 40 * ende, if ende > 0 then 0 else 1)
	end

	-- Gegner: der Wirbel des Drachen reißt sie hoch, beim Einschlag zerplatzen sie zu Tusche
	local function zeichnePuppen(t: number)
		for _, k in puppen do
			if not k.start and t >= TROPF then
				local lage: CFrame = k.wurzel.CFrame
				k.start = lage
				for _, q in k.teile do
					q[3] = lage:Inverse() * (q[1] :: BasePart).CFrame
				end
			end
			if not k.start then
				continue
			end
			local da = t < ZU - 0.012
			local s: CFrame = welt:Inverse() * (k.start :: CFrame)
			local x = weich(rampe(t, STEIG + 0.1 + k.n * 0.03, STURZ + 0.3))
			local w = math.atan2(s.X, s.Z - FERN) + 5.2 * x * x
			local r = mix(V(s.X, 0, s.Z - FERN).Magnitude, 13, x)
			local hoch = 26 * x + k.n * 1.6 * x - 24 * rein(rampe(t, 13.5, ZU))
			local bebt = 0.12 * math.sin(t * 40 + k.n) * rampe(t, GEBURT, 6.4) * (1 - x)
			local ort = V(math.sin(w) * r + bebt, s.Y + hoch, FERN + math.cos(w) * r)
			local schau = 16 * weich(rampe(t, 6.2, 7.2)) * (1 - x)
			local cf = welt * C(ort) * s.Rotation * grad(schau + 200 * x * x, 80 * x, 120 * x * x)
			for _, q in k.teile do
				local kopie: BasePart = q[2]
				kopie.Transparency = if da then (q[1] :: BasePart).Transparency else 1
				if da then
					kopie.CFrame = cf * q[3]
				end
			end
			k.schatten(welt * C(ort.X, 0.05, ort.Z), 6, if da then 0.5 + 0.4 * x else 1)
			local e = t - ZU
			local g = 20 * raus(rampe(e, 0, 0.12))
			k.klecks(zurKamera(welt * V(ort.X * 1.6, 9 + k.n * 2, ort.Z), false) * grad(0, 0, k.n * 50), g, g, if e > 0 and e < 0.55 then rampe(e, 0.1, 0.55) else 1)
		end
	end

	local function zeichne(t: number)
		if eigene then
			local lage, fov = kamera(t, cam.ViewportSize.X < cam.ViewportSize.Y)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < TROPF)
		end
		local pin = posiere(gelenke, t, figurOrt(t))
		zeichneWelt(t)
		zeichneDrache(t)
		zeichnePuppen(t)
		local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")) :: BasePart
		zeichneEffekte(t, hand.CFrame * C(0, if hand.Name == "Right Arm" then -0.95 else -0.1, 0) * pin)

		if eigene and cc then
			if mitBuehne then
				local h = if blaettern(t) then 0 else buntAb(t, V(0, 0, FERN + 60))
				Lighting.Brightness = 2.0 + 0.5 * h
				Lighting.ColorShift_Top = RGB(8, 6, 2):Lerp(RGB(34, 16, 0), h)
				Lighting.Ambient = RGB(120, 118, 114):Lerp(RGB(126, 112, 128), h)
				Lighting.OutdoorAmbient = RGB(150, 147, 142):Lerp(RGB(150, 136, 156), h)
			end
			local hell, kontrast, satt = 0, 0.10, 0.10
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { STEMPEL, 0.10, 12 }, { GEBURT, 0.10, 7 }, { PUNKT + 0.17, 0.10, 9 }, { SIEGEL, 0.12, 12 }, { ROLLE, 0.35, 7 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			-- Standbilder in Schwarz, Weiß und Rot
			for _, b in { { STEMPEL, RGB(255, 255, 255) }, { BRUELL, RGB(255, 196, 90) }, { ZU, RGB(255, 70, 60) } } :: { { any } } do
				local e = t - b[1]
				if e >= 0 and e < 0.02 then
					hell, kontrast, satt = -0.9, 3, -1
				elseif e >= 0.02 and e < 0.06 then
					hell, kontrast, satt, ton = 0.05, 3.0, -1, b[2]
				elseif e >= 0.06 and e < 0.075 then
					hell, kontrast, satt = 0.7, 0, -1
				end
			end
			local spann = rampe(t, 13.2, ZU) * (if t < ZU then 1 else 0)
			kontrast += 0.25 * spann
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
	local name = "Tuschedrache" .. tostring(start)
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
			warn("Tuschedrache:", fehler)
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
		warn("Tuschedrache konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L2) und Knopf auf dem Handy
ContextActionService:BindAction("Tuschedrache", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.ButtonL2)
ContextActionService:SetTitle("Tuschedrache", "Drache")
