--!strict
-- Puppenspieler (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(24, 10, 20) -- Kontur
local GLUTROT = RGB(255, 70, 60) -- Kontur, wenn der Harlekin im Rampenlicht steht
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
	haube = 0.03, horn1 = 0.03, horn2 = 0.03, horn3 = 0.03, antlitz = 0.022, rumpf = 0.03, rock = 0.04, aermel1 = 0.010, aermel2 = 0.008, handflaeche = 0.020, handflaeche_l = 0.020, glied = 0.020, kuppe = 0.020,
	kreuz = 0.022, klinge = 0.006, scherengriff = 0.010, lampe = 0.035, schellen = 0.014,
}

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
type Form = (cf: CFrame, s: Vector3, tr: number, hitze: number?) -> ()
local function form(name: string, textur: string?, farbe: Color3?, ohneRand: boolean?, randFarbe: Color3?): Form
	local teile: { { any } } = {}
	local function dazu(v: Vorlage, f: Color3, art: string): MeshPart
		local p = v.p:Clone() :: MeshPart
		p.Color = f
		p.Material = if art ~= "rand" and textur then GLATT else NEON
		if art ~= "rand" and textur then
			p.TextureContent = bilder[textur].inhalt
			p.Reflectance = if textur == "gold" then 0.14 elseif textur == "stahl" then 0.12 else 0 -- Metall spiegelt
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
	return function(cf: CFrame, s: Vector3, tr: number, hitze: number?)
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
			end
		end
		alteHitze = h
	end
end

local function eins(x: number): Vector3
	return V(x, x, x)
end
local function setze(p: BasePart, cf: CFrame, s: Vector3, tr: number)
	if tr >= 0.99 then
		if p.Transparency ~= 1 then
			p.Transparency = 1
		end
		return
	end
	p.CFrame = cf
	p.Size = s
	p.Transparency = tr
end
local function richte(a: Vector3, b: Vector3): CFrame
	local d = (b - a).Unit
	return CFrame.lookAt((a + b) / 2, b, if math.abs(d.Y) > 0.99 then V(1, 0, 0) else V(0, 1, 0))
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
local SCHNIPP: number, ZU: number = CFG.ERSTARREN, CFG.EINSCHLAG
local AUF = 2.5 -- der Vorhang reißt auf
local FADEN, ZUG = 4.35, 4.95 -- Fäden fallen herab, Ruck
local AUGEN, SPOT = 7.05, 7.95 -- Augen im Dunkeln, dann alle Scheinwerfer
local TOTALE = 8.5 -- die Kamera springt in die Totale
local TANZ, TAKT = 9.3, 0.42
local HEB, SCHNITT = 11.45, 12.5
local HUB = 13.0 -- die Hebebühne fährt das Buch hoch
local KLAPP = 13.72 -- das Buch beginnt sich zu schließen
local FLUG, FANG = 15.2, 15.92 -- das Buch schrumpft in die Hand
local AUS = 18.3 -- das Licht geht aus
local FERN = -CFG.ENTFERNUNG
local HK = 29 -- Größe des Harlekins (halbe Kopfbreite)
local HH = 27 -- Größe seiner Hände
local BB, BT = 180, 100 -- Buchseite: Breite und Tiefe

-- Posen: Winkel in Grad (x,y,z). Arm: x=90 zeigt nach vorne, x=180 nach oben, z zur Seite.
type Pose = { [string]: { number } }
local STEHEN: Pose = {
	root = { 0, 0, 0 }, ra = { 0, 0, 0 }, la = { 0, 0, 0 }, rb = { 0, 0, 0 }, lb = { 0, 0, 0 },
	kopf = { 0, 0, 0 }, re = { 0, 0, 0 }, le = { 0, 0, 0 }, tief = { 0 }, vor = { 0 },
}
local function pose(werte: Pose): Pose
	local p = table.clone(STEHEN)
	for k, v in werte do
		p[k] = v
	end
	return p
end
local RUHE = pose({ ra = { 4, 0, 6 }, la = { -4, 0, -6 }, rb = { 0, 0, 4 }, lb = { 0, 0, -4 }, kopf = { -16, 0, 0 } })
local HEBEN = pose({ root = { 2, -8, 0 }, ra = { 138, 0, 16 }, la = { -14, 0, -10 }, rb = { 3, 0, 5 }, lb = { -4, 0, -5 }, kopf = { 4, 8, 0 }, re = { 30, 0, 0 } })
local SCHNIPS = pose({ root = { 4, -14, 0 }, ra = { 152, 0, 20 }, la = { -22, 0, -14 }, rb = { 5, 0, 6 }, lb = { -6, 0, -6 }, kopf = { 8, 12, 0 }, re = { 6, 0, 0 } })
local GEKREUZT = pose({ root = { -4, 0, 0 }, ra = { 96, 0, -46 }, la = { 96, 0, 46 }, rb = { 6, 0, 4 }, lb = { -8, 0, -4 }, kopf = { -4, 0, 0 }, tief = { 0.05 } })
local OFFEN = pose({ root = { 8, 0, 0 }, ra = { 40, 0, 100 }, la = { 40, 0, -100 }, rb = { 8, 0, 8 }, lb = { -10, 0, -8 }, kopf = { 12, 0, 0 } })
local PUPPE1 = pose({ root = { 4, 6, 3 }, ra = { 128, 0, 22 }, la = { 82, 0, -20 }, rb = { 5, 0, 8 }, lb = { -5, 0, -6 }, kopf = { 12, -6, -5 } })
local PUPPE2 = pose({ root = { 4, -6, -3 }, ra = { 82, 0, 20 }, la = { 128, 0, -22 }, rb = { -5, 0, 6 }, lb = { 5, 0, -8 }, kopf = { 12, 6, 5 } })
local ZIEHEN = pose({ root = { 8, 0, 0 }, ra = { 168, 0, 14 }, la = { 168, 0, -14 }, rb = { 6, 0, 6 }, lb = { -8, 0, -6 }, kopf = { 18, 0, 0 } })
local WEIT = pose({ root = { 6, 0, 0 }, ra = { 26, 0, 92 }, la = { 26, 0, -92 }, rb = { 10, 0, 12 }, lb = { -10, 0, -12 }, kopf = { 2, 0, 0 }, tief = { 0.1 } })
local KLATSCH = pose({ root = { -12, 0, 0 }, ra = { 84, 0, -28 }, la = { 84, 0, 28 }, rb = { 22, 0, 10 }, lb = { -22, 0, -10 }, kopf = { -4, 0, 0 }, tief = { 0.25 }, vor = { 0.2 } })
local FANGEN = pose({ root = { 0, 0, 0 }, ra = { 96, 0, 6 }, la = { 60, 0, -4 }, rb = { 4, 0, 5 }, lb = { -6, 0, -5 }, kopf = { 8, 0, 0 } })
local HALTEN = pose({ root = { 0, 90, 0 }, ra = { 40, 0, 4 }, la = { 66, 0, 32 }, rb = { 6, 0, 5 }, lb = { -6, 0, -5 }, kopf = { 0, 20, 0 } })
local VORNE = pose({ root = { 0, 180, 0 }, ra = { 6, 0, 10 }, la = { 66, 0, 34 }, rb = { 0, 0, 5 }, lb = { 0, 0, -5 }, kopf = { 0, 0, 0 } })
local ARMRAUS = pose({ root = { -4, 180, 0 }, ra = { 20, 0, 104 }, la = { 66, 0, 34 }, rb = { 0, 0, 6 }, lb = { -4, 0, -6 }, kopf = { 4, 0, 0 } })
local BEUGEN = pose({ root = { 46, 180, 0 }, ra = { -16, 0, 62 }, la = { 66, 0, 34 }, rb = { 50, 0, 5 }, lb = { 40, 0, -5 }, kopf = { -12, 0, 0 }, tief = { 0.12 }, vor = { 0.55 } })
local POSEN: { { any } } = {
	{ 0, RUHE }, { 0.35, RUHE }, { 0.9, HEBEN }, { 1.17, HEBEN }, { SCHNIPP, SCHNIPS }, { 1.8, SCHNIPS }, { 2.3, GEKREUZT }, { AUF, GEKREUZT }, { AUF + 0.28, OFFEN }, { 3.7, OFFEN }, { 4.5, PUPPE1 }, { ZUG - 0.08, PUPPE1 }, { ZUG + 0.06, ZIEHEN }, { 7.4, ZIEHEN }, { 8.2, OFFEN }, { TANZ - 0.2, OFFEN },
}
for i = 0, 4 do -- er dirigiert im Takt
	table.insert(POSEN, { TANZ + i * TAKT, if i % 2 == 0 then PUPPE1 else PUPPE2 })
end
local SPAETER: { { any } } = { { HEB, PUPPE2 }, { 12.0, ZIEHEN }, { 12.75, ZIEHEN }, { 13.25, WEIT }, { KLAPP, WEIT }, { ZU - 0.04, KLATSCH }, { 15.0, KLATSCH }, { 15.5, FANGEN }, { FANG, FANGEN }, { 16.15, HALTEN }, { 16.4, VORNE }, { 16.62, ARMRAUS }, { 16.75, ARMRAUS }, { 17.15, BEUGEN }, { 17.65, BEUGEN }, { 18.1, VORNE }, { 99, VORNE } }
for _, p in SPAETER do
	table.insert(POSEN, p)
end

local function posiere(gelenke: { Gelenk }, t: number)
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
			pos += V(0, -mix(pa.tief[1], pb.tief[1], x), -mix(pa.vor[1], pb.vor[1], x))
		end
		g.setzen(C(pos) * dreh * g.basis.Rotation)
	end
end

local function zwischen(liste: { { any } }, t: number): (any, any, number)
	local i = 1
	while liste[i + 1][1] <= t do
		i += 1
	end
	local a, b = liste[i], liste[i + 1]
	local q = rampe(t, a[1], b[1])
	return a, b, if b[1] - a[1] < 0.13 then q else weich(q)
end
-- Lage eines Armteils: hängt von a nach b, Y zeigt zurück zu a
local function glied(a: Vector3, b: Vector3, vorne: Vector3): CFrame
	local y = (a - b).Unit
	local x = y:Cross(vorne).Unit
	return CFrame.fromMatrix(a, x, y, x:Cross(y))
end
-- Ellbogen aus Schulter, Handgelenk und Richtung
local function ellbogen(a: Vector3, b: Vector3, l1: number, l2: number, pol: Vector3): (Vector3, Vector3)
	local d = b - a
	local l = math.min(d.Magnitude, (l1 + l2) * 0.995)
	local r = d.Unit
	local x = (l1 * l1 - l2 * l2 + l * l) / (2 * l)
	local h = math.sqrt(math.max(l1 * l1 - x * x, 0))
	return a + r * x + (pol - r * pol:Dot(r)).Unit * h, a + r * l
end
local function schwung(x: number): number -- schnappt über das Ziel hinaus und federt zurück
	local c = 1.9
	return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2
end

-- Der Harlekin: {Zeit, Ort des Rumpfs, Neigung nach vorne, Rolle, Kopf nicken, Kopf drehen, Kopf kippen}
local KOERPER: { { any } } = {
	{ 0, V(0, -110, -142), 0, 0, 0, 0, 0 }, { 4.8, V(0, 76, -142), 0, 0, 0, 0, 0 }, { 6.6, V(0, 72, -142), 0, 0, 10, 0, 0 }, { 7.1, V(0, 84, -142), 4, 0, 8, 0, 0 }, { 7.85, V(0, 104, -142), 4, 0, 4, 0, 14 },
	{ 8.1, V(0, 110, -140), 0, 0, -4, 0, 0 }, { 8.45, V(0, 108, -140), 2, 0, 0, 0, 0 }, { 9.2, V(0, 98, -128), 16, 0, 0, 0, -8 }, { 9.6, V(0, 98, -126), 18, 0, 0, 0, 8 }, { 11.4, V(0, 98, -126), 18, 0, 0, 0, -8 }, { 12.0, V(8, 104, -128), 16, -4, 10, -14, 10 }, { 12.55, V(8, 104, -128), 16, -4, 10, -14, 10 },
	{ 12.85, V(0, 110, -140), -10, 0, -16, 0, 0 }, { 13.4, V(0, 112, -138), 4, 0, 6, 0, 0 }, { KLAPP, V(0, 114, -140), 0, 0, 0, 0, 0 }, { ZU, V(0, 84, -108), 36, 0, 10, 0, 0 }, { 14.5, V(0, 88, -112), 30, 0, 4, 0, 0 }, { 15.3, V(0, 60, -140), 4, 0, 2, 0, 0 },
	{ 16.2, V(0, 32, -140), 0, 0, 0, 0, 0 }, { 16.72, V(0, 34, -140), -4, 0, 0, 0, 0 }, { 17.2, V(0, 26, -134), 38, 0, 24, 0, 0 }, { 17.7, V(0, 26, -134), 38, 0, 24, 0, 0 }, { 18.1, V(0, 30, -110), 0, 0, -4, 0, 8 }, { 99, V(0, 30, -110), 0, 0, -4, 0, 8 },
}

-- Kamera: {Start, Ende, von, bis, Blick von, Blick bis, FOV von, FOV bis, {hochkant: Abstand, Seite}?}
local KAMERA: { { any } } = {
	{ 0, SCHNIPP + 0.03, V(-3.6, 2.4, -9.6), V(-2.2, 3.4, -6.6), V(0.3, 3.7, 0), V(0.9, 4.6, 0), 52, 46, { 1.05, 0.7 } },
	{ SCHNIPP + 0.03, AUF, V(0.6, 2.6, 27), V(0, 3.4, 21), V(0, 20, -30), V(0, 27, -30), 72, 70, { 1.1, 1 } },
	{ AUF, 3.95, V(0, 3.8, 20), V(0, 33, 4), V(0, 24, -40), V(0, 36, -112), 72, 78, { 1.0, 1 } },
	{ 3.95, ZUG + 0.12, V(-23, 2.2, -36), V(-18, 2.0, -41), V(3, 13, -66), V(2, 15, -64), 66, 62, { 1.1, 0.8 } },
	{ ZUG + 0.12, 6.62, V(-15, 5, -34), V(-9, 68, -26), V(0, 17, -62), V(5, 118, -78), 64, 66, { 1.1, 1 } },
	{ 6.62, TOTALE, V(12, 112, -30), V(3, 128, -52), V(0, 142, -140), V(0, 172, -140), 70, 68, { 1.05, 1 } },
	{ TOTALE, TANZ, V(-25, 4.5, -18), V(-15, 6, -10), V(0, 70, -106), V(0, 72, -106), 88, 86, { 1.2, 0.8 } },
	{ TANZ, TANZ + 2 * TAKT, V(5, 3.6, -14), V(8, 4.4, -20), V(0, 58, -92), V(0, 58, -92), 86, 86, { 1.25, 1 } },
	{ TANZ + 2 * TAKT, TANZ + 4 * TAKT, V(17, 3.4, -38), V(12, 4.2, -36), V(-1, 8, -62), V(-1, 8, -62), 54, 50, { 1.5, 0.8 } },
	{ TANZ + 4 * TAKT, HEB + 0.12, V(-3.2, 2.2, -8.2), V(-2.4, 2.4, -7.6), V(0, 4.4, 0), V(0, 4.6, 0), 62, 58, { 1.1, 0.8 } },
	{ HEB + 0.12, 12.1, V(-46, 16, -10), V(-42, 26, -16), V(8, 34, -64), V(12, 60, -64), 74, 70, { 1.2, 0.6 } },
	{ 12.1, 12.78, V(-26, 52, -8), V(-20, 54, -14), V(6, 64, -62), V(3, 66, -62), 66, 58, { 1.25, 0.7 } },
	{ 12.78, HUB + 0.2, V(15, 2.0, -38), V(12, 2.4, -41), V(0, 23, -62), V(0, 5, -62), 72, 62, { 1.2, 0.8 } },
	{ HUB + 0.2, KLAPP, V(0, 3.0, -8.6), V(0, 3.4, -7.4), V(0, 4.2, 0), V(0, 4.1, 0), 64, 58, { 1.15, 1 } },
	{ KLAPP, ZU + 0.22, V(-164, 30, 6), V(-156, 24, -2), V(6, 54, -84), V(6, 40, -78), 70, 68, { 1.35, 1 } },
	{ ZU + 0.22, FLUG, V(0, 60, 40), V(0, 92, 24), V(0, 10, -46), V(0, 2, -56), 72, 68, { 1.3, 1 } },
	{ FLUG, 16.12, V(7.4, 2.4, 9.4), V(6.0, 3.0, 8.6), V(-1.5, 22, -24), V(0, 9, -12), 72, 60, { 1.05, 0.7 } },
	{ 16.12, 99, V(0, 2.4, 13), V(0, 2.8, 20), V(0, 16, -30), V(0, 21, -30), 70, 72, { 1.1, 1 } },
}
local STOESSE = { { SCHNIPP, 0.5, 6 }, { AUF, 0.8, 4 }, { ZUG, 1.1, 5 }, { SPOT, 1.8, 4 }, { SCHNITT, 2.0, 9 }, { ZU, 4.2, 5 } }

local function kamera(t: number, hoch: boolean): (CFrame, number)
	local k = KAMERA[#KAMERA]
	for _, s in KAMERA do
		if t >= s[1] and t < s[2] then
			k = s
			break
		end
	end
	local x = weich(rampe(t, k[1], math.min(k[2], AUS + 0.3)))
	local auge: Vector3 = (k[3] :: Vector3):Lerp(k[4], x)
	local blick: Vector3 = (k[5] :: Vector3):Lerp(k[6], x)
	local fov: number = mix(k[7], k[8], x)
	if hoch then -- hochkant weiter weg und mittiger
		auge = blick + (auge - blick) * V(k[9][2], 1, 1) * k[9][1]
		auge = V(auge.X, math.max(auge.Y, 1.2), auge.Z)
		fov = math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * 1.38)), 100)
	end
	local cf = CFrame.lookAt(auge, blick)
	local w = 0.5 * rampe(t, HUB, HUB + 0.1) * (1 - rampe(t, HUB + 0.4, HUB + 0.5))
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
	{ SCHNIPP, KLICK_TON, 0.7, 2 }, { SCHNIPP + 0.1, KLICK_TON, 0.4, 1 }, { AUF, WUSCH_TON, 0.8, 1.2 }, { FADEN, WUSCH_TON, 1.8, 0.7 }, { ZUG, KNALL_TON, 1.5, 0.6 }, { SPOT, KNALL_TON, 0.6, 1.4 }, { TANZ, KLICK_TON, 0.5, 1 }, { TANZ + TAKT, KLICK_TON, 0.6, 1 }, { TANZ + 2 * TAKT, KLICK_TON, 0.5, 1 }, { TANZ + 3 * TAKT, KLICK_TON, 0.6, 1 },
	{ 11.6, WUSCH_TON, 0.6, 1 }, { SCHNITT, "rbxasset://sounds/unsheath.wav", 0.7, 2 }, { KLAPP, WUSCH_TON, 0.5, 1.4 }, { ZU, KNALL_TON, 0.4, 2 }, { FLUG, WUSCH_TON, 1.2, 0.8 }, { FANG, KLICK_TON, 0.8, 1 }, { AUS, KLICK_TON, 0.4, 2 },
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
	meine.Name = "PuppenspielerEffekte"
	buehne = meine
	local ziel = basis * V(0, zielHoehe, FERN)
	local welt = basis * C(0, zielHoehe, 0) -- alles, was mit dem Buch zu tun hat, steht auf der Höhe der Gegner

	-- Harlekin: im Dunkeln nur schwarzer Umriss, im Scheinwerfer in Farbe ---------------------
	local imDunkeln = true
	local SCHWARZ = RGB(7, 4, 9)
	local function doppelform(name: string, textur: string): Form
		local hell = form(name, textur)
		local dunkel = form(name, nil, SCHWARZ, true)
		return function(cf: CFrame, s: Vector3, tr: number)
			hell(cf, s, if imDunkeln then 1 else tr)
			dunkel(cf, s, if imDunkeln then tr else 1)
		end
	end
	local H: { [string]: Form } = {}
	local STOFFE: { [string]: string } = { haube = "stoffdunkel", horn1 = "stoffrot", horn2 = "stoffgruen", horn3 = "stoffdunkel", schellen = "gold", krause = "spitze", rumpf = "rauten", rock = "rauten", antlitz = "antlitz" }
	for name, textur in STOFFE do
		H[name] = doppelform(name, textur)
	end
	local zaehne, zaehneNeon = form("zaehne", "zahn"), form("zaehne", nil, RGB(255, 236, 190), true)
	local augen = {}
	for i = 1, 2 do
		augen[i] = { kern = form("linse", nil, RGB(255, 214, 96), true), schlitz = form("kugel", nil, RGB(30, 6, 8), true), schein = sprite("schein", RGB(255, 170, 60), 2), strich = sprite("glanz", RGB(255, 210, 120), 2.4) }
	end
	local hintergrund, funkeln = sprite("schein", RGB(150, 24, 52), 1.2), sprite("funkel", RGB(255, 236, 180), 1.6)
	-- Hände: 1, 2 halten die Spielkreuze, 3, 4 greifen über die Papierkante; ungerade = links im Bild
	type Hand = { s: number, flaeche: Form, naht: Form, glieder: { Form }, kuppen: { Form }, ober: Form, unter: Form, manschette: Form, knopf: Form }
	local haende: { Hand } = {}
	for i = 1, 4 do
		local s = if i % 2 == 1 then -1 else 1
		local g: { Form }, k: { Form } = {}, {}
		for j = 1, 9 do
			g[j] = form("glied", "handschuh")
		end
		for j = 1, 5 do
			k[j] = form("kuppe", "handschuh")
		end
		haende[i] = {
			s = s, flaeche = form(if s == 1 then "handflaeche" else "handflaeche_l", "handschuh"), naht = form("naht", "stoffdunkel"), glieder = g, kuppen = k,
			ober = doppelform("aermel1", if i <= 2 then (if s == 1 then "stoffgruen" else "stoffrot") else "rauten"), unter = doppelform("aermel2", if i <= 2 then (if s == 1 then "stoffrot" else "stoffgruen") else "stoffdunkel"),
			manschette = form("manschette", "spitze"), knopf = doppelform("kugel", "gold"),
		}
	end
	local kreuze = { form("kreuz", "holz"), form("kreuz", "holz") }
	local klingen = { form("klinge", "stahl"), form("klinge", "stahl") }
	local griffe = { form("scherengriff", "gold"), form("scherengriff", "gold") }
	local blitz, blitz2, scherFunkel = sprite("glanz", RGB(255, 244, 220), 3), sprite("strahlen", RGB(255, 90, 70), 2), sprite("funkel", WEISS, 2)

	-- Papierwelt: {Modell, Ort, Höhe, Drehung, Klappzeit, Kippwinkel nach dem Schnitt, Kippzeit}
	local papier = {}
	for i, d in {
		{ "schloss", V(0, 0, -107), 62, 0, 2.86, 16, 12.75 }, { "wald", V(-56, 0, -100), 34, 0, 2.98, -10, 12.9 }, { "wald", V(57, 0, -98), 30, 0, 3.02, 40, 12.8 },
		{ "welle2", V(-62, 0, -91), 14, 0, 3.12, 70, 12.66 }, { "welle2", V(0, 0, -91.4), 14, 0, 3.16, 30, 12.78 }, { "welle2", V(62, 0, -91), 14, 0, 3.2, 76, 12.7 },
		{ "schiff", V(32, 1, -87), 25, 0, 3.32, 64, 12.7 }, { "welle1", V(-58, 0, -83), 12, 0, 3.26, 78, 12.62 }, { "welle1", V(-3, 0, -83.4), 12, 0, 3.3, 40, 12.72 }, { "welle1", V(52, 0, -83), 12, 0, 3.34, 80, 12.66 },
		{ "baum", V(-71, 0, -50), 46, 22, 3.4, 58, 12.64 }, { "baum", V(74, 0, -54), 42, -24, 3.45, -50, 12.7 },
	} :: { { any } } do
		papier[i] = { f = form(d[1], d[1]), name = d[1] :: string, ort = d[2] :: Vector3, h = d[3] :: number, w = d[4] :: number, t0 = d[5] :: number, kipp = d[6] :: number, t1 = d[7] :: number, p = i * 1.3 }
	end
	-- an Schnüren: Mond, Wolken, Sterne
	local haengend = {}
	local function haenge(name: string, textur: string, ort: Vector3, g: number, t0: number, r: number)
		table.insert(haengend, { f = form(name, textur), faden = teil(BLOCK, V(0.1, 1, 0.1), RGB(214, 190, 160)), ort = ort, g = g, t0 = t0, p = zufall(0, 6.28), r = r, stern = name == "goldstern", fall = zufall(0, 0.22) })
	end
	haenge("mond", "mond", V(50, 60, -101), 28, 3.1, 0)
	for i, d in { { -52, 66, -98, 15 }, { -22, 80, -103, 12 }, { 20, 84, -100, 11 }, { 74, 48, -95, 13 }, { -78, 44, -92, 12 } } do
		haenge("wolke", "wolke", V(d[1], d[2], d[3]), d[4], 3.05 + i * 0.05, 0)
	end
	for i = 1, 26 do
		local x = -84 + 168 * ((i * 0.618034) % 1)
		haenge("goldstern", "gold", V(x, zufall(38, 88), zufall(-98, -78)), zufall(3, 6.2), 3.2 + zufall(0, 0.5), 1)
	end

	-- Buch --------------------------------------------------------------------------------------
	local B = {
		boden = form("deckelplatte", "bodenseite"), himmel = form("deckelplatte", "himmelseite"), block1 = form("seiten", "schnitt"), block2 = form("seiten", "schnitt"),
		deckel1 = form("quader", "leder"), deckel2 = form("quader", "leder"), titel = form("deckelplatte", "einband"), ruecken = form("quader", "leder"), ecken1 = form("ecken", "gold"), ecken2 = form("ecken", "gold"),
	}
	local buchFunkel, buchSchein = sprite("funkel", RGB(255, 236, 180), 2), bodenbild("schein", RGB(255, 190, 90), 1.6)

	-- Bühne -------------------------------------------------------------------------------------
	local saal, dielen, vorhang, schabracke, lampen = nil :: Form?, nil :: Form?, {}, nil :: Form?, {}
	local raenge, rangLicht, reihen = {}, {}, {}
	local decke: Form? = nil
	local kegel, kegel2 = {}, {}
	for i = 1, 3 do
		kegel[i] = form("lichtkegel", nil, RGB(255, 236, 196), true)
	end
	local fleck, fleckSchein = bodenbild("lichtfleck", RGB(255, 232, 184), 1.2), bodenbild("schein", RGB(255, 200, 120), 1)
	for i = 1, 4 do
		kegel2[i] = form("lichtkegel", nil, if i % 2 == 0 then RGB(255, 206, 130) else RGB(255, 120, 110), true)
	end
	if mitBuehne then
		decke = form("quader", nil, RGB(4, 2, 5), true)
		saal, dielen, schabracke = form("saal", "saalwand"), form("dielen", "dielen"), form("schabracke", "samt")
		for i = 1, 2 do
			vorhang[i] = form("vorhang", "samt")
		end
		for i = 1, 4 do
			raenge[i] = form("rang", "rang")
		end
		for i = 1, 30 do -- Lämpchen an den Rängen
			local w = ((i - 1) % 15 - 7) * 15.5 + (if i > 15 then 7 else 0)
			local h = if i <= 15 then 77 else 152
			rangLicht[i] = { kern = form("kugel", nil, RGB(255, 226, 160), true), schein = sprite("schein", RGB(255, 170, 70), 1.4), ort = V(math.sin(math.rad(w)) * 300, h, -60 + math.cos(math.rad(w)) * 300) }
		end
		for i = 1, 15 do -- leere Sitzreihen
			local zeile, spalte = (i - 1) // 3, (i - 1) % 3 - 1
			local w = spalte * 34
			local r = 78 + zeile * 13
			reihen[i] = { f = form("reihe", "sitz"), ort = V(math.sin(math.rad(w)) * r, zeile * 1.6 - 4, math.cos(math.rad(w)) * r - 36), w = w, g = 2.9 + zeile * 0.45 }
		end
		for i = 1, 17 do
			lampen[i] = { f = form("lampe", "gold"), kern = form("kugel", nil, RGB(255, 236, 180), true), schein = sprite("schein", RGB(255, 196, 96), 1.8), x = (i - 9) * 8.2, t0 = SCHNIPP + 0.10 + math.abs(i - 9) * 0.075 }
		end
	end
	local lichter = {}
	for i = 1, 4 do -- echte Lampen: Figur, Rampe links, Mitte, rechts
		local a = teil(BLOCK, V(0.05, 0.05, 0.05), WEISS)
		local l = Instance.new("PointLight")
		l.Color = if i == 1 then RGB(255, 232, 196) else RGB(255, 186, 110)
		l.Range = if i == 1 then 16 else 60
		l.Brightness = 0
		l.Enabled = false
		l.Parent = a
		lichter[i] = { a = a, l = l }
	end
	local function licht(i: number, ort: Vector3, hell: number)
		lichter[i].a.CFrame = C(ort)
		lichter[i].l.Brightness = hell
		lichter[i].l.Enabled = hell > 0.02
	end

	-- Konfetti, Staub, Fadenkreis -------------------------------------------------------------
	local FARBEN = { RGB(214, 44, 60), RGB(255, 206, 96), RGB(40, 150, 156), RGB(255, 246, 224), RGB(128, 84, 176), RGB(255, 132, 80) }
	local konfetti = {}
	for i = 1, 150 do
		local art = if i <= 50 then 1 else 2 -- 1: rieselt im Rampenlicht, 2: schießt aus dem zuschlagenden Buch
		local seite = i % 3
		local ort, v = V(0, 0, 0), V(0, 0, 0)
		if art == 1 then
			ort, v = V(zufall(-80, 80), zufall(20, 150), zufall(-105, -20)), V(zufall(-3, 3), zufall(-13, -7), zufall(-3, 3))
		elseif seite == 0 then
			ort, v = V(zufall(-88, 88), 6, -13), V(zufall(-26, 26), zufall(10, 62), zufall(14, 60))
		else
			local s = if seite == 1 then -1 else 1
			ort, v = V(s * 91, 6, zufall(-108, -16)), V(s * zufall(16, 66), zufall(10, 60), zufall(-10, 30))
		end
		local flug = v :: any
		konfetti[i] = { f = form(if i % 9 == 0 then "goldstern" else "zettel", if i % 9 == 0 then "gold" else nil, FARBEN[i % 6 + 1], true), art = art, ort = ort, v = flug, d = V(zufall(-9, 9), zufall(-9, 9), zufall(-9, 9)), g = if i % 9 == 0 then zufall(1.6, 3) else zufall(1.3, 2.8), t0 = if art == 1 then zufall(0, 6) else zufall(0, 0.05) }
	end
	local staub = {}
	for i = 1, 26 do
		local w = i / 26 * 2 * math.pi + 0.1
		local rx, rz = math.sin(w), math.cos(w)
		local m = math.max(math.abs(rx) / 1.8, math.abs(rz)) -- Rand des Buchs
		local art = "ballen" .. (i % 2 + 1)
		staub[i] = { ort = V(rx / m * 52, 0, FERN + rz / m * 52), aus = V(rx, 0, rz), g = zufall(9, 15), p = zufall(0, 6), teile = { form(art .. "_hell", nil, RGB(255, 236, 206), true), form(art .. "_mittel", nil, RGB(222, 184, 150), true), form(art .. "_dunkel", nil, RGB(158, 112, 104), true) } }
	end
	local ringe = {}
	for i = 1, 3 do
		ringe[i] = bodenbild("ring", if i == 1 then RGB(255, 244, 214) else RGB(255, 190, 90), 1.8)
	end
	local fadenkreis, kreisSchein = bodenbild("fadenkreis", RGB(255, 214, 130), 1.8), bodenbild("schein", RGB(255, 150, 60), 1.2)
	local schnippFunkel, schnippRing = sprite("funkel", RGB(255, 240, 200), 2.2), sprite("ring", RGB(255, 226, 160), 1.6)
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
		b2.Intensity = 0.8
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
	local karte: { any } = {}
	if mitBuehne then
		local wahl = OverlapParams.new()
		wahl.FilterType = Enum.RaycastFilterType.Exclude
		wahl.FilterDescendantsInstances = { char, meine }
		wahl.MaxParts = 6000
		for _, p in workspace:GetPartBoundsInBox(basis, V(1300, 700, 1300), wahl) do
			if not istFigur[p] and not p:IsA("Terrain") then
				table.insert(karte, p)
				for _, kind in p:GetChildren() do
					if kind:IsA("Decal") then
						table.insert(karte, kind)
					end
				end
			end
		end
		for _, p in karte do
			p.LocalTransparencyModifier = 1
		end
	end

	-- Gegner: für den Angreifer tanzen Nachbildungen als Marionetten
	type Puppe = { wurzel: BasePart, teile: { { any } }, n: number, start: CFrame?, gelenk: { [string]: Vector3 }, ende: { [string]: Vector3 }, faeden: { Part }, reste: { Part }, schein: Sprite }
	local puppen: { Puppe } = {}
	local ROLLEN = { "ra", "la", "rb", "lb", "kopf" }
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #puppen < 12 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1, gelenk = {}, ende = {}, faeden = {}, reste = {}, schein = sprite("schein", RGB(255, 196, 110), 1.3) }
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
							table.insert(k.teile, { p, q, "rumpf", CFrame.identity })
						end
					end
					for i = 1, 5 do
						k.faeden[i] = teil(BLOCK, V(0.1, 1, 0.1), RGB(255, 236, 190))
						k.reste[i] = teil(BLOCK, V(0.1, 1, 0.1), RGB(255, 236, 190))
					end
					table.insert(puppen, k)
				end
			end
		end
	end
	-- merkt sich die Haltung im Moment des Fingerschnippens und teilt die Figur in Glieder auf
	local function vermesse(k: Puppe)
		local start = k.wurzel.CFrame
		k.start = start
		local lo: { [string]: Vector3 }, hi: { [string]: Vector3 } = {}, {}
		for _, p in k.teile do
			local rel = start:Inverse() * (p[1] :: BasePart).CFrame
			local name: string = p[1].Name
			local rechts = rel.Position.X > 0
			local rolle = "rumpf"
			if string.find(name, "Arm") or string.find(name, "Hand") then
				rolle = if rechts then "ra" else "la"
			elseif string.find(name, "Leg") or string.find(name, "Foot") then
				rolle = if rechts then "rb" else "lb"
			end
			p[3], p[4] = rolle, rel
			local halb = (p[1] :: BasePart).Size / 2
			local a, b = rel.Position - halb, rel.Position + halb
			lo[rolle] = if lo[rolle] then V(math.min(lo[rolle].X, a.X), math.min(lo[rolle].Y, a.Y), math.min(lo[rolle].Z, a.Z)) else a
			hi[rolle] = if hi[rolle] then V(math.max(hi[rolle].X, b.X), math.max(hi[rolle].Y, b.Y), math.max(hi[rolle].Z, b.Z)) else b
		end
		for _, r in { "ra", "la", "rb", "lb" } do
			local a, b = lo[r] or V(-0.5, -1, -0.5), hi[r] or V(0.5, 1, 0.5)
			local m = (a + b) / 2
			k.gelenk[r] = V(m.X, b.Y - 0.35, m.Z)
			k.ende[r] = V(m.X, a.Y + 0.3, m.Z)
		end
		k.gelenk.kopf = V(0, 0, 0)
		k.ende.kopf = V(0, (hi.rumpf or V(0, 2.4, 0)).Y - 0.2, 0)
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
			Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.1, 0.12
		end)
	end

	-- Gemeinsame Verläufe -------------------------------------------------------------------------
	local function hebung(t: number): number -- Hebebühne
		return 5.6 * schwung(rampe(t, HUB, HUB + 0.42)) * (if t > HUB then 1 else 0)
	end
	local function winkel(t: number): number -- Öffnung des Buchs: 90 = Himmel steht, 180 = zu
		local x = rampe(t, KLAPP, ZU)
		return 90 + 90 * x ^ 2.4 - 3 * math.sin(math.pi * rampe(t, HUB + 0.35, KLAPP))
	end
	local function nurFigur(t: number): boolean -- Einstellungen, in denen nur die Figur im Bild ist
		return (t >= TANZ + 4 * TAKT and t < HEB + 0.12) or (t >= HUB + 0.2 and t < KLAPP)
	end
	local function helligkeit(t: number): number
		if t < SCHNIPP then
			return 0.16
		elseif t < 3.9 then
			return 0.16 + 0.34 * rampe(t, SCHNIPP + 0.1, 2.0) + 0.55 * weich(rampe(t, AUF, 3.2))
		elseif t < SPOT then
			return 1.05 - 0.55 * weich(rampe(t, 3.95, FADEN)) - 0.30 * weich(rampe(t, 5.4, 6.6))
		elseif t < ZU then
			return if nurFigur(t) then 0.40 else 1.05
		end
		return 1.05 - 0.2 * rampe(t, 14.6, 16.2) - 0.35 * weich(rampe(t, 16.9, 17.8)) - 0.45 * (if t >= AUS then 1 else 0)
	end

	-- Bühne ------------------------------------------------------------------------------------------
	local function zeichneBuehne(t: number)
		local lampeAn = t < AUS
		if mitBuehne and saal and dielen and schabracke then
			saal(basis * C(0, -3, -60), V(330, 900, 330), 0)
			if decke then
				decke(basis * C(0, 306, -60), V(700, 1, 700), 0)
			end
			for i, f in raenge do
				f(basis * C(0, 60 + (i - 1) * 75, -60), V(326, 190, 326), 0)
			end
			for i, l in rangLicht do
				local an = rampe(t, SCHNIPP + 0.35 + 0.02 * i, SCHNIPP + 0.45 + 0.02 * i) * (if lampeAn then 1 else 0)
				l.kern(basis * C(l.ort), eins(2.2), if an > 0.5 then 0 else 1)
				l.schein(basis * l.ort, 26, if an > 0.5 then 0.42 else 1, 0)
			end
			for _, f in reihen do
				f.f(basis * C(f.ort) * grad(0, f.w, 0), eins(f.g), 0)
			end
			dielen(basis * C(0, -1, -60), V(300, 1, 300), 0)
			local zu = raus(rampe(t, 16.95, 17.75))
			local offen = raus(rampe(t, AUF, AUF + 0.75)) * (1 - zu)
			local da = t < 4.2 or (t > 16.85 and t < AUS)
			local breite = mix(113, 13, offen)
			local wehen = 1 + 0.10 * math.sin(t * 5) * (rampe(t, AUF, AUF + 0.1) * (1 - rampe(t, 3.4, 4)) + zu * (1 - rampe(t, 17.6, 18.2)))
			vorhang[1](basis * C(-112, 92, -11.5), V(breite, 92, mix(3.4, 6.5, offen) * wehen), if da then 0 else 1)
			vorhang[2](basis * C(112, 92, -11.5) * grad(0, 180, 0), V(breite, 92, mix(3.4, 6.5, offen) * wehen), if da then 0 else 1)
			schabracke(basis * C(0, 98, -7), V(236, 26, 9), if da then 0 else 1)
			for _, l in lampen do
				local an = rampe(t, l.t0, l.t0 + 0.05) * (if lampeAn then 1 else 0)
				local ueber = 1 + 1.6 * math.exp(-math.max(t - l.t0, 0) * 9)
				local sicht = (t > SCHNIPP + 0.03 and t < 4.2) or t > ZU + 0.22
				l.f(basis * C(l.x, 0, -8.4), eins(2.1), if sicht then 0 else 1)
				l.kern(basis * C(l.x, 1.05, -8.9), eins(0.62), if sicht and an > 0.5 then 0 else 1)
				l.schein(basis * V(l.x, 2.0, -9.6), 7.5 * ueber, if sicht and an > 0.5 then 0.45 else 1, 0)
			end
		end
		-- Lichtkegel auf die Figur
		local figur = nurFigur(t)
		local an = (if t < 3.0 or figur or (t > 16.2 and t < AUS) then 1 else 0) * (if t < 0.12 then (if t > 0.04 then 0.6 else 0) else 1)
		if t > 2.5 and t < 3 then
			an = 1 - rampe(t, 2.5, 3)
		elseif t > 16.2 then
			an *= rampe(t, 16.2, 16.6)
		end
		local von = if t < 8 then V(-20, 74, 26) else V(16, 74, 30)
		local r = 6.2
		-- der Kegel steht von der Kamera aus gesehen hinter der Figur, so bleibt sie klar
		local weg = basis:VectorToObjectSpace(basis.Position - cam.CFrame.Position)
		weg = V(weg.X, 0, weg.Z).Unit * 5.5
		local hin = basis * glied(von + weg, V(0, -1, 0) + weg, V(0, 0, 1))
		local auge = hin:Inverse() * cam.CFrame.Position
		local innen = V(auge.X, 0, auge.Z).Magnitude < r * 1.35 -- Kamera im Kegel: weglassen
		for i, f in kegel do
			local q = r * (1.12 - 0.26 * i)
			f(hin, V(q, (von - V(0, -1, 0)).Magnitude, q), if an > 0.02 and mitBuehne and not innen then 1 - 0.015 * an else 1)
		end
		fleck(basis * C(0, 0.09, 0), 15, if an > 0.02 then 1 - 0.55 * an else 1)
		fleckSchein(basis * C(0, 0.11, 0), 30, if an > 0.02 then 1 - 0.3 * an else 1)
		licht(1, basis * V(if t < 8 then -3 else 3, 8.5, if t < SCHNIPP + 0.03 or figur then -5 else 4.5), if an > 0 then (if figur then 3.6 else 2.8) * an else (if t > FLUG and t < 16.2 then 1.8 else 0))
		-- Rampenlicht: warm von unten
		local rampen = rampe(t, SCHNIPP + 0.1, 2.0) * (if t < 3.9 then 1 elseif t < SPOT then 0 elseif t < ZU then 1.4 elseif t < AUS then 0.9 else 0)
		if t < 3.9 or t > 16.8 then
			licht(2, basis * V(-46, 7, -5), 2.2 * rampen)
			licht(3, basis * V(0, 26, -4), 1.0 * rampen)
			licht(4, basis * V(46, 7, -5), 2.2 * rampen)
		else -- im Theater strahlen sie den Harlekin an
			for i = 2, 4 do
				lichter[i].l.Brightness = 3.4 * rampen -- wandert in zeichneHarlekin mit dem Gesicht mit
				lichter[i].l.Enabled = rampen > 0.02
			end
		end
		-- vier große Scheinwerfer schlagen an
		for i, k in kegel2 do
			local x = rampe(t, SPOT + (i - 1) * 0.045, SPOT + 0.02 + (i - 1) * 0.045) * (1 - rampe(t, 12.9, 13.2))
			local s = if i % 2 == 0 then 1 else -1
			local start = V(s * (if i <= 2 then 128 else 92), if i <= 2 then 2 else 210, if i <= 2 then -30 else -40)
			local aufs = V(s * 10 * math.sin(t * 1.3 + i), 150 + 8 * math.sin(t * 1.7 + i * 2), -176)
			local ende = start + (aufs - start) * 1.7
			local rr = if i <= 2 then 40 else 34
			k(welt * glied(start, ende, V(0, 0, 1)), V(rr, (ende - start).Magnitude, rr), if x > 0.02 and mitBuehne then 1 - 0.026 * x else 1)
		end
	end

	-- Papierwelt ----------------------------------------------------------------------------------
	local function zeichnePapier(t: number, alpha: number)
		local hub = 0.35 + hebung(t)
		local da = t > 2.7 and t < ZU
		local grenze = alpha - 90 -- so weit drückt der Himmel alles nach vorne
		for _, p in papier do
			local x = rampe(t, p.t0, p.t0 + 0.42)
			local a = -90 * (1 - schwung(x)) -- klappt aus der Seite hoch
			local k = rampe(t, p.t1, p.t1 + 0.55)
			local rueck = if k > 0.72 then 1 - 0.10 * math.sin((k - 0.72) / 0.28 * math.pi) else (k / 0.72) ^ 2
			a += p.kipp * (if k > 0 then rueck else 0)
			a = math.max(a, math.min(grenze, 88))
			local ort, roll = p.ort, 0
			local leben = x * (1 - rampe(t, 12.4, 12.6))
			if p.name == "welle1" then
				ort += V(2.6 * math.sin(t * 2.2 + p.p * 0.05), 0.5 * math.sin(t * 4.4), 0) * leben
			elseif p.name == "welle2" then
				ort += V(-2.6 * math.sin(t * 2.2 + 0.8), 0.5 * math.cos(t * 4.4), 0) * leben
			elseif p.name == "schiff" then
				ort += V(3 * math.sin(t * 1.1), 0.9 * math.sin(t * 2.2 + 1), 0) * leben
				roll = 7 * math.sin(t * 2.2) * leben
			elseif p.name == "baum" then
				roll = 1.6 * math.sin(t * 1.9 + p.p) * leben
			end
			p.f(welt * C(ort + V(0, hub, 0)) * grad(a, 0, 0) * grad(0, p.w, roll), V(p.h, p.h, p.h * 0.8), if da and x > 0 then 0 else 1)
		end
		for _, q in haengend do
			local x = schwung(rampe(t, q.t0, q.t0 + 0.5))
			local fall = math.max(t - (12.56 + q.fall), 0)
			local y = q.ort.Y + 110 * (1 - x) - 85 * fall * fall
			local boden = hub + q.g * 0.1
			local liegt = y < boden
			y = math.max(y, boden)
			local pend = 5 * math.sin(t * 1.7 + q.p)
			local lage = welt * C(q.ort.X + 0.6 * math.sin(t * 1.7 + q.p), y, q.ort.Z)
			local zeigen = da and t > q.t0 and alpha < 128
			local dreh = if liegt then grad(-86, 0, q.p * 50) else grad(-140 * math.min(fall * 1.2, 0.6), if q.stern then 34 * math.sin(t * 1.5 + q.p) else 0, pend + 200 * fall)
			q.f(lage * dreh, eins(q.g), if zeigen then 0 else 1)
			local o, u = welt * V(q.ort.X, 236, q.ort.Z), lage.Position + V(0, q.g * (if q.stern then 0.4 else 0.86), 0)
			setze(q.faden, richte(u, o), V(0.12, 0.12, (o - u).Magnitude), if zeigen and fall == 0 then 0.35 else 1)
		end
	end

	-- Buch: cf = Mitte der unteren Seite, k = Maßstab, alpha = Öffnung in Grad
	local function zeichneBuch(cf: CFrame, k: number, alpha: number, offen: boolean)
		local angel = cf * C(0, 0, -BT / 2 * k)
		local o = angel * grad(alpha, 0, 0)
		B.boden(cf * C(0, -0.15 * k, 0), V(BB, 0.3, BT) * k, 0)
		B.block1(cf * C(0, -2.5 * k, 0), V(BB - 3, 4.4, BT - 2) * k, 0)
		B.deckel1(cf * C(0, -5.3 * k, 0), V(BB + 6, 1.3, BT + 5) * k, 0)
		B.ecken1(cf * C(0, -5.3 * k, 0), V(BB + 6.6, 1.7, BT + 5.6) * k, 0)
		B.himmel(o * C(0, -0.15 * k, -BT / 2 * k), V(BB, 0.3, BT) * k, 0)
		B.block2(o * C(0, -2.5 * k, -BT / 2 * k), V(BB - 3, 4.4, BT - 2) * k, 0)
		B.deckel2(o * C(0, -5.3 * k, -BT / 2 * k), V(BB + 6, 1.3, BT + 5) * k, 0)
		B.titel(o * C(0, -6.0 * k, -BT / 2 * k) * grad(180, 0, 0), V(BB + 5, 0.3, BT + 4) * k, 0)
		B.ecken2(o * C(0, -5.4 * k, -BT / 2 * k), V(BB + 6.6, 1.9, BT + 5.6) * k, 0)
		B.ruecken(angel * grad((alpha - 180) / 2, 0, 0) * C(0, 0, -2.4 * k), V(BB + 6, 11.6, 1.6) * k, if not offen or alpha > 150 then 0 else 1)
	end

	-- Hand mit gekrümmten Fingern: cf am Handgelenk, Finger nach -Y, Handfläche nach +Z ---------------
	local LAENGE = { 0.92, 1.06, 1.0, 0.8 }
	local function zeichneHand(h: Hand, cf: CFrame, krumm: number, spreiz: number, tr: number, spiel: number)
		h.flaeche(cf, eins(HH), tr)
		h.naht(cf, eins(HH), tr)
		for i = 1, 4 do
			local k = math.clamp(krumm + 0.16 * math.sin(spiel + i * 0.9), 0, 1)
			local f = cf * C(V((-0.285 + 0.19 * (i - 1)) * h.s, -0.84 + 0.03 * math.abs(i - 2.4), -0.02) * HH) * grad(0, 0, (i - 2.5) * spreiz * h.s) * grad(-(4 + 66 * k), 0, 0)
			local l = LAENGE[i] * HH
			h.glieder[i * 2 - 1](f, V(0.70 * HH, 0.40 * l, 0.70 * HH), tr)
			f = f * C(0, -0.40 * l, 0) * grad(-(5 + 84 * k), 0, 0)
			h.glieder[i * 2](f, V(0.66 * HH, 0.31 * l, 0.66 * HH), tr)
			f = f * C(0, -0.31 * l, 0) * grad(-(3 + 58 * k), 0, 0)
			h.kuppen[i](f, V(0.62 * HH, 0.21 * l, 0.62 * HH), tr)
		end
		local d = cf * C(V(0.30 * h.s, -0.24, 0.08) * HH) * grad(-(18 + 30 * krumm), 0, (46 - 24 * krumm) * h.s)
		h.glieder[9](d, V(0.80 * HH, 0.40 * HH, 0.80 * HH), tr)
		h.kuppen[5](d * C(0, -0.40 * HH, 0) * grad(-(8 + 34 * krumm), 0, 0), V(0.72 * HH, 0.26 * HH, 0.72 * HH), tr)
	end
	local function handlage(ort: Vector3, finger: Vector3, innen: Vector3): CFrame
		local y = -finger.Unit
		local x = y:Cross(innen).Unit
		return CFrame.fromMatrix(ort, x, y, x:Cross(y))
	end

	-- Spielkreuze: Lage in der Welt des Buchs ------------------------------------------------------
	local function kreuzlage(i: number, t: number): CFrame
		local s = if i == 1 then -1 else 1
		local b = (t - TANZ) / TAKT
		local tanz = rampe(t, TANZ - 0.1, TANZ + 0.1) * (1 - rampe(t, HEB - 0.1, HEB + 0.1))
		local w = math.sin(b * math.pi + (if s == 1 then 0 else math.pi))
		local y = 140 - 40 * weich(rampe(t, 5.0, 6.0)) + 3 * math.sin(t * 1.4 + i) + 9 * w * tanz + 26 * weich(rampe(t, HEB, 12.1)) - 2 * rampe(t, ZUG - 0.2, ZUG - 0.02) + 6 * raus(rampe(t, ZUG, ZUG + 0.12)) + 10 * math.exp(-math.max(t - SCHNITT, 0) * 8) * math.min(math.max(t - SCHNITT, 0) * 40, 1)
		local weg = weich(rampe(t, 12.85, 13.5))
		local ort = V(s * (30 + 24 * rampe(t, 7.2, SPOT) - 20 * weich(rampe(t, HEB, 12.1)) + 42 * weg), y + 30 * weg, -64 - 40 * weg)
		return C(ort) * grad(8 * math.sin(t * 1.3 + i) + 16 * w * tanz, s * 14, 10 * math.sin(t * 1.1 + i * 2) + 20 * math.cos(b * math.pi) * tanz * s)
	end

	local AUGEN_A, AUGEN_B = V(0.13, 0.165, -0.97), V(0.45, 0.325, -0.74)
	local scherLage, scherWinkel = basis, 0
	local function zeichneHarlekin(t: number, alpha: number)
		imDunkeln = t < SPOT or (t >= AUS and mitBuehne)
		local schluss = t >= AUS and mitBuehne
		local da = t > 4.9 and t < DAUER - 0.12
		local tr = if da and not schluss then 0 else 1
		local a, b, x = zwischen(KOERPER, t)
		if t > KLAPP and t < ZU then
			x = rampe(t, KLAPP, ZU) ^ 2
		end
		local beat = (t - TANZ) / TAKT
		local tanz = rampe(t, TANZ - 0.1, TANZ + 0.1) * (1 - rampe(t, HEB - 0.1, HEB + 0.1))
		local lach = rampe(t, SPOT + 0.25, SPOT + 0.35) * (1 - rampe(t, 9.0, 9.2)) + rampe(t, 12.7, 12.8) * (1 - rampe(t, 13.2, 13.4))
		local ort = (a[2] :: Vector3):Lerp(b[2], x) + V(0, 1.2 * math.sin(t * 1.5) + 2.2 * math.sin(t * 26) * lach + 3 * math.abs(math.sin(beat * math.pi)) * tanz, 0)
		local k = welt * C(ort) * grad(mix(a[3], b[3], x), 0, mix(a[4], b[4], x) + 5 * math.sin(beat * math.pi) * tanz) * grad(0, 180, 0)
		local s = eins(HK)
		H.rumpf(k, s, tr)
		H.rock(k * C(0, -1.0 * HK, 0.1 * HK) * grad(mix(a[3], b[3], x) * 0.8, 0, 0), s, tr)
		H.krause(k * C(0, 1.02 * HK, 0.05 * HK) * grad(-6, 0, 0), eins(HK * 0.92), tr)
		local kopf = k * C(0, 1.25 * HK, 0) * grad(mix(a[5], b[5], x) + 3 * math.sin(t * 26) * lach, mix(a[6], b[6], x) + 4 * math.sin(t * 0.9), mix(a[7], b[7], x) + 9 * math.sin(beat * math.pi + 0.6) * tanz) * C(0, 0.98 * HK, -0.05 * HK)
		H.antlitz(kopf, s, tr)
		if t >= 3.9 and t <= 16.8 then
			for i, v in { V(-1.1, -0.5, -1.7), V(0.2, -1.4, -1.5), V(1.2, 0.5, -1.6) } do
				lichter[i + 1].a.CFrame = C(kopf * (v * HK))
			end
		end
		H.haube(kopf, s, tr)
		-- Zipfel der Narrenkappe schwingen nach
		local schwing = 5 * math.sin(t * 2.3) + 9 * math.sin(beat * math.pi - 0.8) * tanz + 4 * math.sin(t * 26 - 1) * lach
		H.horn1(kopf * grad(0, 0, schwing * 0.6), s, tr)
		H.horn2(kopf * grad(0, 0, schwing * 0.6), s, tr)
		H.horn3(kopf * grad(schwing * 0.5, 0, schwing * 0.5), s, tr)
		H.schellen(kopf * grad(0, 0, schwing * 0.6), s, if imDunkeln then 1 else tr)
		-- Zähne und Augen leuchten schon im Dunkeln
		local auf = schwung(rampe(t, AUGEN, AUGEN + 0.16))
		local mund = rampe(t, AUGEN + 0.32, AUGEN + 0.5)
		zaehne(kopf, s, if imDunkeln then 1 else tr)
		zaehneNeon(kopf, s, if da and imDunkeln and mund > 0.05 then 1 - mund else 1)
		local zwinkern = 1 - math.sin(math.pi * rampe(t, 8.2, 8.4)) * 0.92 - math.sin(math.pi * rampe(t, 18.5, 18.7)) * 0.92
		local glut = if imDunkeln then auf else 0.45 + 0.45 * math.exp(-(t - SPOT) * 3) + (if t > SCHNITT and t < ZU then 0.3 else 0)
		for i, q in augen do
			local sp = V(if i == 1 then -1 else 1, 1, 1)
			local p1, p2 = kopf * (AUGEN_A * sp * HK), kopf * (AUGEN_B * sp * HK)
			local m = (p1 + p2) / 2
			local offenAuge = (if i == 1 then zwinkern else 1) * math.max(auf, 0.02)
			local sicht = da and auf > 0.02
			q.kern(CFrame.lookAt(m, p2, kopf.YVector) * grad(0, 0, 90), V(0.42 * offenAuge, 0.5, 0.42) * HK, if sicht then 0 else 1)
			local vorn = -kopf.ZVector
			q.schlitz(kopf.Rotation + m + vorn * (0.045 * HK), V(0.026, 0.085 * offenAuge, 0.02) * HK, if sicht then 0 else 1)
			q.schein(m + vorn * (0.1 * HK), HK * (0.62 + 0.4 * glut), if sicht then 1 - 0.55 * math.min(glut, 1) else 1, 0)
			q.strich(m + vorn * (0.12 * HK), HK * 1.5 * glut + 0.1, if sicht and (t < SPOT + 0.5 or schluss) then 1 - 0.5 * math.min(glut, 1) else 1, if i == 1 then 24 else -24, HK * 0.22)
		end
		hintergrund(welt * V(0, 150, -215), 250, if t > 6 and t < SPOT then 1 - 0.34 * weich(rampe(t, 6.3, 7.4)) else 1, 0)
		local fz = rampe(t, SPOT + 0.55, SPOT + 0.95)
		funkeln(kopf * (V(0.22, -0.60, -1.0) * HK), 26 * math.sin(math.pi * fz) + 0.1, if fz > 0 and fz < 1 then 0 else 1, 60 * fz)

		-- Schere
		local herein = raus(rampe(t, 11.62, 12.05))
		local fort = weich(rampe(t, 12.72, 13.1))
		local gier = rampe(t, 12.1, 12.42)
		scherWinkel = mix(4, 25, rampe(t, 11.8, 12.1)) + 4 * gier
		if t > SCHNITT - 0.035 then
			scherWinkel = mix(29, -3.4, rampe(t, SCHNITT - 0.035, SCHNITT + 0.012))
		end
		local kl = 74
		scherLage = welt * C(mix(150, 44, herein) + 130 * fort, 66 + 30 * (1 - herein) + 70 * fort, -61 - 20 * fort) * grad(-52, 0, 0) * grad(0, 0, 90) * grad(0, 90, 0)
		local mitSchere = t > 11.55 and t < 13.12
		for i = 1, 2 do
			local q = scherLage * grad(0, if i == 1 then 0 else 180, -scherWinkel)
			local l2 = q * C(0, 0, -0.012 * kl)
			klingen[i](l2, V(kl, kl, kl), if mitSchere then 0 else 1)
			griffe[i](l2, V(kl, kl, kl) * 0.96, if mitSchere then 0 else 1)
		end
		local sf = rampe(t, 12.06, 12.4)
		scherFunkel(scherLage * V(0.06 * kl, (0.15 + 0.8 * sf) * kl, -4), 22 * math.sin(math.pi * sf) + 0.1, if sf > 0 and sf < 1 then 0 else 1, 90 * sf)

		-- Hände ------------------------------------------------------------------------------------------
		local u = V(0, math.sin(math.rad(alpha)), -math.cos(math.rad(alpha))) -- Richtung der Himmelsseite
		local n = V(0, math.cos(math.rad(alpha)), math.sin(math.rad(alpha))) -- ihre Vorderseite
		local hub = hebung(t)
		local angel = V(0, 0.35 + hub, FERN - BT / 2)
		local bogen = weich(rampe(t, 16.62, 17.15)) * (1 - weich(rampe(t, 17.7, 18.15)))
		for i, h in haende do
			local lage: CFrame
			local krumm, spreiz, spiel = 0.6, 4, t * 1.5 + i
			if i <= 2 then
				local kreuz = kreuzlage(i, t)
				kreuze[i](welt * kreuz, eins(21), if da and t < FLUG then 0 else 1)
				local f = kreuz:VectorToWorldSpace(V(0, -0.12, 1)).Unit
				local innen = kreuz:VectorToWorldSpace(V(0, -1, -0.12)).Unit
				lage = handlage(kreuz.Position - f * (0.62 * HH) - innen * (0.24 * HH), f, innen)
				krumm, spreiz = 0.66, 5
				if t > FLUG then -- er verbeugt sich mit
					local brust = welt:Inverse() * (k * (V(-h.s * 0.75, 0.05, -1.15) * HK))
					local seite = V(h.s * mix(66, 92, bogen), mix(46, 62, bogen), -108)
					local ruhe = kreuz.Position:Lerp(seite, weich(rampe(t, FLUG, 16.2)))
					local dahin = weich(rampe(t, 16.3, 16.7))
					if h.s == 1 then
						lage = handlage(ruhe, V(0.8, 0.25, 0.5), V(-0.2, 1, 0.2))
						krumm = mix(0.6, 0.12, dahin)
					else
						lage = handlage(ruhe:Lerp(brust, dahin), V(0.95, 0.15, 0.2):Lerp(V(0.9, 0.3, 0.35), bogen), V(0, 0.1, -1))
						krumm = 0.2
					end
				end
			else
				local hoch = weich(rampe(t, 5.3, 5.9))
				local x0 = h.s * 64
				local gipfel = angel + u * (BT + 0.2)
				lage = handlage(V(x0, 0, 0) + gipfel - u * (0.86 * HH + 46 * (1 - hoch)) - n * (0.20 * HH + 5.5), u, n)
				krumm = mix(0.15, 0.82, rampe(t, 5.85, 6.15))
				spreiz = 7
				spiel = t * 2.4 + i
				if h.s == 1 and t > 11.3 and t < 13.7 then -- holt die Schere
					local griff = scherLage * V(0, -0.60 * kl, 0)
					local gl = welt:Inverse() * griff
					local flaeche = welt:Inverse().Rotation * scherLage.Rotation * V(0, 0, 1)
					local greift = handlage(gl + V(19, 0, 0) - flaeche * 7, V(-1, 0, 0), flaeche)
					local q = weich(rampe(t, 11.3, 11.66)) * (1 - weich(rampe(t, 13.1, 13.6)))
					lage = lage:Lerp(greift, q)
					krumm = mix(0.82, 0.74, q)
				elseif t > 14.35 then -- lässt das geschlossene Buch los
					local q = weich(rampe(t, 14.35, FLUG))
					lage = lage:Lerp(handlage(V(h.s * 78, 26, -122), V(h.s * 0.5, -0.8, 0.4), V(-h.s, -0.3, 0.2)), q)
					krumm = mix(0.82, 0.3, q)
				end
			end
			local l = if i <= 2 then 57 else 60
			local schulter = welt:Inverse() * (k * (V(-h.s * 1.32, if i <= 2 then 0.50 else -0.35, 0.12) * HK))
			local e, hg = ellbogen(schulter, lage.Position, l, l, V(h.s, if i <= 2 then -0.55 else -0.9, -0.35))
			lage = lage - lage.Position + hg
			local w = welt
			zeichneHand(h, w * lage, krumm, spreiz, tr, spiel)
			h.ober(w * glied(schulter, e, V(0, 0.2, 1)), V(46, l, 46), tr)
			h.unter(w * glied(e, hg, V(0, 0.2, 1)), V(46, l, 46), tr)
			h.knopf(w * C(schulter), eins(9.5), 1)
			h.manschette(w * glied(hg, hg + (e - hg), V(0, 0.2, 1)) * grad(180, 0, 0) * C(0, 2.5, 0), eins(36), tr)
		end
	end

	-- Gegner als Marionetten ------------------------------------------------------------------------
	local KREUZPUNKT: { [string]: Vector3 } = { ra = V(0.9, -0.1, 0), la = V(-0.9, -0.1, 0), rb = V(0.5, -0.1, -0.55), lb = V(-0.5, -0.1, -0.55), kopf = V(0, -0.1, 0.8) }
	local function zeichnePuppen(t: number, alpha: number)
		local n = #puppen
		for _, k in puppen do
			if not k.start and t >= SCHNIPP then
				vermesse(k)
			end
			local da = t >= SCHNIPP and t < ZU - 0.012
			if not k.start then
				continue
			end
			local start: CFrame = welt:Inverse() * k.start
			local stand = start.Position.Y -- Höhe der Hüfte über dem Boden
			local reihe = k.n - (n + 1) / 2
			local platz = V(reihe * math.min(9, 42 / math.max(n, 1)), 0, FERN + (if k.n % 2 == 0 then 4 else -2))
			local hin = weich(rampe(t, ZUG + 0.2, 6.4))
			local b = (t - TANZ) / TAKT + (if k.n % 2 == 0 then 1 else 0)
			local tanz = rampe(t, TANZ - 0.15, TANZ + 0.1) * (1 - rampe(t, HEB - 0.1, HEB + 0.15))
			local an = raus(rampe(t, ZUG, ZUG + 0.13)) -- hängt an den Fäden
			local huepf = math.abs(math.sin(b * math.pi))
			local y = 2.4 * an + 0.5 * math.sin(t * 2.6 + k.n) * an + 3.2 * huepf * tanz + 27 * weich(rampe(t, HEB, 12.1))
			-- nach dem Schnitt fallen alle
			local f = math.max(t - SCHNITT - 0.03 - 0.02 * (k.n % 3), 0)
			local lose = math.min(f * 6, 1)
			y -= 92 * f * f
			local liegt = 0
			local tief = -stand + 0.9
			if y < tief then
				y = tief
			end
			if f > 0 then
				liegt = weich(rampe(f, 0.18, 0.54))
			end
			local ort = V(mix(start.Position.X, platz.X, hin), stand + y + 0.35 + hebung(t), mix(start.Position.Z, platz.Z, hin))
			local sway = 15 * math.sin(b * math.pi) * tanz
			local dreh = start.Rotation:Lerp(grad(0, 180, 0), hin * 0.999)
			local cf = welt * C(ort) * grad(-84 * liegt * (if k.n % 2 == 0 then 1 else -1), (k.n * 47 % 60 - 30) * liegt, sway) * dreh
			-- Glieder
			local p = k.n * 1.7
			local arm = an * (1 - lose)
			local w: { [string]: CFrame } = {
				ra = grad(18 * arm + 40 * math.sin(b * math.pi) * tanz, 0, (118 + 6 * math.sin(t * 3 + p) + 46 * math.sin(b * math.pi) * tanz) * arm + 30 * lose * (1 - liegt) + 70 * liegt),
				la = grad(18 * arm - 40 * math.sin(b * math.pi) * tanz, 0, -(118 + 6 * math.sin(t * 3 + p + 1) - 46 * math.sin(b * math.pi) * tanz) * arm - 30 * lose * (1 - liegt) - 86 * liegt),
				rb = grad(8 * math.sin(t * 2.3 + p) * arm + (22 + 50 * math.sin(b * math.pi)) * tanz + 26 * lose * (1 - liegt), 0, 5 * an + 14 * liegt),
				lb = grad(-8 * math.sin(t * 2.3 + p) * arm + (22 - 50 * math.sin(b * math.pi)) * tanz - 20 * lose * (1 - liegt), 0, -5 * an - 20 * liegt),
			}
			for _, q in k.teile do
				local kopie: BasePart = q[2]
				kopie.Transparency = if da then (q[1] :: BasePart).Transparency else 1
				if da then
					local d = w[q[3]]
					local g = k.gelenk[q[3]]
					kopie.CFrame = if d then cf * C(g) * d * C(-g) * q[4] else cf * q[4]
				end
			end
			-- warmer Schein im Rücken, damit sich die dunklen Figuren von der Kulisse abheben
			local sicht = rampe(t, ZUG, ZUG + 0.3) * (1 - rampe(t, 13.0, 13.3))
			k.schein(cf.Position + (cf.Position - cam.CFrame.Position).Unit * 4, 17, if da then 1 - 0.62 * sicht else 1, 0)
			-- fünf Fäden je Figur
			for i, r in ROLLEN do
				local unten2: Vector3
				local d = w[r]
				if d then
					local g = k.gelenk[r]
					unten2 = cf * (C(g) * d * (k.ende[r] - g))
				else
					unten2 = cf * k.ende[r]
				end
				local kreuz = welt * kreuzlage(if platz.X < 0 or (n == 1 and i % 2 == 0) then 1 else 2, t)
				local oben2 = kreuz * (KREUZPUNKT[r] * 20 + V(reihe * 0.5, 0, 0))
				local fallen = rein(rampe(t, FADEN + 0.02 * i + 0.03 * k.n, FADEN + 0.24 + 0.02 * i + 0.03 * k.n))
				local puls = if t < ZUG + 0.8 then 0.09 + 0.16 * math.exp(-math.max(t - FADEN - 0.25, 0) * 5) else 0.09
				local nah = math.clamp((cam.CFrame.Position - unten2).Magnitude / 60, 0.8, 2.0)
				local dicke = puls * nah
				if t < SCHNITT then
					local spitze = oben2:Lerp(unten2, math.max(fallen, 0.01))
					setze(k.faeden[i], richte(spitze, oben2), V(dicke, dicke, (oben2 - spitze).Magnitude), if fallen > 0 and da then 0 else 1)
					setze(k.reste[i], CFrame.identity, V(1, 1, 1), 1)
				else
					local e = t - SCHNITT
					local x = raus(math.min(e * 2.4, 1))
					local schnitt = math.clamp((66 - (welt:Inverse() * unten2).Y) / math.max((oben2 - unten2).Y, 1), 0.2, 0.8)
					local mitte = oben2:Lerp(unten2, 1 - schnitt)
					local zuck = V(math.sin(e * 30 + i * 2 + p) * 5, 0, math.cos(e * 27 + i + p) * 5) * x
					local rest = oben2:Lerp(mitte, 1 - 0.55 * x) + basis:VectorToWorldSpace(zuck)
					setze(k.faeden[i], richte(rest, oben2), V(dicke, dicke, (oben2 - rest).Magnitude), if t < 13.2 then rampe(t, 12.9, 13.2) else 1)
					local los = unten2:Lerp(V(mitte.X, unten2.Y + 30 * (1 - x) + 2, mitte.Z), 1 - 0.55 * x) + basis:VectorToWorldSpace(zuck * 0.7)
					setze(k.reste[i], richte(unten2, los), V(dicke, dicke, math.max((los - unten2).Magnitude, 0.05)), if t < 13.2 and da then rampe(t, 12.9, 13.2) else 1)
				end
			end
		end
		-- Zauberkreis unter den Gegnern
		local kr = raus(rampe(t, FADEN - 0.25, FADEN + 0.3)) * (1 - rampe(t, SCHNITT, SCHNITT + 0.12))
		fadenkreis(welt * C(0, 0.55 + hebung(t), FERN) * CFrame.Angles(0, t * 0.7, 0), 44 * kr + 0.2, if kr > 0.02 then 0.12 else 1)
		kreisSchein(welt * C(0, 0.5 + hebung(t), FERN), 64 * kr + 0.2, if kr > 0.02 then 0.6 else 1)
	end

	local function zeichneEffekte(t: number)
		-- Fingerschnippen
		local s = rampe(t, SCHNIPP, SCHNIPP + 0.3)
		local arm = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
		local faust = basis * V(1.6, 6, -0.6)
		if arm and arm:IsA("BasePart") then
			faust = arm.CFrame * V(0, if arm.Name == "Right Arm" then -1.15 else -0.2, 0)
		end
		schnippFunkel(faust, 3.4 * math.sin(math.pi * math.sqrt(s)) + 0.1, if s > 0 and s < 1 then 0 else 1, 70 * s)
		schnippRing(faust, 7 * raus(s) + 0.1, if s > 0 and s < 1 then 0.2 + 0.8 * s else 1, 0)

		-- Schnitt
		local e = t - SCHNITT
		local linie = welt * V(4, 66, -58)
		blitz(linie, 120 * math.min(math.max(e, 0) * 30, 1) + 0.1, if e > 0 and e < 0.16 then e / 0.16 else 1, -4, 13 * (1 - math.clamp(e / 0.16, 0, 1)) + 0.1)
		blitz2(linie, 90 + 130 * math.max(e, 0), if e > 0 and e < 0.22 then 0.15 + 0.85 * e / 0.22 else 1, 20)

		-- Konfetti
		for _, q in konfetti do
			local p = V(0, 0, 0)
			local an = false
			if q.art == 1 then
				local a = t - SPOT
				an = a > 0 and t < 13.2
				p = q.ort + q.v * (a + q.t0) + V(math.sin(a * 2.4 + q.t0 * 5) * 3, 0, math.cos(a * 2 + q.t0 * 3) * 3)
				p = V(p.X, p.Y % 150 + 2, p.Z)
			else
				local a = t - ZU - q.t0
				an = a > 0 and t < 17.4
				local x = (1 - math.exp(-math.max(a, 0) * 2.2)) / 2.2
				p = q.ort + V(q.v.X, q.v.Y, q.v.Z) * x * 2.0 + V(math.sin(a * 3 + q.g * 9), 0, math.cos(a * 2.6 + q.g * 7)) * (1.6 * math.min(math.max(a, 0), 1))
				local y = p.Y - 9 * math.max(a, 0) ^ 1.6
				if y < 0.3 then
					y = 0.3
				end
				p = V(p.X, y, p.Z)
			end
			local ort = welt * p
			local nah = (ort - cam.CFrame.Position).Magnitude
			local dr = q.d * (if p.Y <= 0.31 then 0 else t)
			q.f(C(ort) * CFrame.Angles(dr.X, dr.Y, dr.Z), eins(q.g * math.clamp(nah / 26, 0.25, 1)), if an and nah > 5 then 0 else 1)
		end

		-- Staub und Wellen beim Zuschlagen
		local a = t - ZU
		for _, q in staub do
			local x = raus(rampe(a, 0, 1.5))
			local g = q.g * (0.35 + 0.65 * raus(rampe(a, 0, 0.3))) * (1 - weich(rampe(a, 0.55, 1.5)))
			local p = welt * (q.ort + q.aus * (6 + 40 * x) + V(0, 2 + 7 * x, 0))
			local nah = (p - cam.CFrame.Position).Magnitude
			for _, f in q.teile do
				f(C(p) * CFrame.Angles(0, q.p + a * 0.6, 0), eins(g * math.clamp((nah - 8) / 30, 0, 1)), if a > 0 and g > 0.3 and nah > 14 then 0 else 1)
			end
		end
		for i, r in ringe do
			local x = rampe(a, (i - 1) * 0.07, 0.8 + (i - 1) * 0.12)
			r(welt * C(0, 0.3 + i * 0.12, FERN), (150 + 170 * raus(x)) * (if i == 1 then 1.1 else 0.9), if x > 0 and x < 1 then 0.2 + 0.8 * x else 1)
		end
	end

	local function zeichne(t: number)
		local alpha = winkel(t)
		if eigene then
			local lage, fov = kamera(t, cam.ViewportSize.X < cam.ViewportSize.Y)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < SCHNIPP)
		end
		zeichneBuehne(t)
		zeichnePapier(t, alpha)
		zeichneHarlekin(t, alpha)
		zeichnePuppen(t, alpha)
		zeichneEffekte(t)
		posiere(gelenke, t)

		-- Buch: erst die Bühne selbst, dann schrumpft es in die Hand
		local gross = welt * C(0, 0.35 + hebung(t), FERN)
		if t < FLUG then
			zeichneBuch(gross, 1, alpha, t < KLAPP)
		else
			local rumpf = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")) :: BasePart
			local fang = basis * C(1.3, 3.6, -2.3) * grad(52, 0, 0)
			local trage = rumpf.CFrame * CFrame.fromMatrix(V(-0.35, 0.10, -0.86), V(-1, 0, 0), V(0, 0, -1), V(0, -1, 0))
			local x = rampe(t, FLUG, FANG)
			local k = math.exp(mix(0, math.log(0.0125), weich(x)))
			local ort = gross:Lerp(fang, weich(x) ^ 0.7)
			local bogenY = math.sin(math.pi * weich(x)) * 16
			local lage = C(V(0, bogenY, 0)) * ort * CFrame.Angles(0, 2 * math.pi * weich(x), 0)
			if t > FANG then
				lage = fang:Lerp(trage, weich(rampe(t, FANG + 0.05, 16.3)))
			end
			zeichneBuch(lage, k, 180, false)
		end
		local bf = rampe(t, FANG - 0.04, FANG + 0.36)
		buchFunkel(basis * V(1.3, 3.9, -2.3), 5.5 * math.sin(math.pi * bf) + 0.1, if bf > 0 and bf < 1 then 0 else 1, 60 * bf)
		buchSchein(welt * C(0, 0.2, FERN), 270, if t > ZU and t < FLUG + 0.3 then 0.35 + 0.65 * rampe(t, 14.4, FLUG + 0.3) else 1)

		if eigene and cc then
			local h = helligkeit(t)
			if mitBuehne then
				local nacht = rampe(t, 4, FADEN) * (if t < SPOT then 1 else 0)
				Lighting.Brightness = 0.05 + 1.75 * h
				Lighting.ColorShift_Top = RGB(26, 13, 2):Lerp(RGB(0, 10, 40), nacht)
				Lighting.Ambient = RGB(3, 2, 5):Lerp(RGB(92, 80, 88):Lerp(RGB(90, 100, 150), nacht), math.min(h, 1))
				Lighting.OutdoorAmbient = RGB(4, 3, 7):Lerp(RGB(120, 104, 110):Lerp(RGB(108, 122, 184), nacht), math.min(h, 1))
			end
			local hell, kontrast, satt = 0, 0.16, 0.12
			local ton = Color3.new(1, 1, 1)
			for _, b in { { SCHNIPP, 0.16, 12 }, { FADEN + 0.24, 0.14, 8 }, { SPOT, 0.55, 9 }, { ZUG, 0.08, 9 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			local e = t - SCHNITT
			if t > 12.12 and e < 0 then -- vor dem Schnitt hält alles den Atem an
				satt -= 0.55 * rampe(t, 12.12, 12.42)
				hell -= 0.05 * rampe(t, 12.12, 12.42)
			end
			if e >= 0 and e < 0.016 then
				hell, kontrast, satt = 0.8, 0, -1
			elseif e >= 0.016 and e < 0.055 then -- zwei Farben
				hell, kontrast, satt, ton = 0.04, 3.4, -1, RGB(255, 84, 74)
			elseif e >= 0.055 then
				hell += 0.18 * math.exp(-(e - 0.055) * 20)
			end
			local n = t - ZU
			if n >= 0 and n < 0.018 then
				hell, kontrast, satt = 0.85, 0, -1
			elseif n >= 0.018 and n < 0.07 then
				hell, kontrast, satt, ton = 0.05, 3.2, -1, RGB(255, 210, 120)
			elseif n >= 0.07 then
				hell += 0.22 * math.exp(-(n - 0.07) * 9)
			end
			if t >= AUS then
				hell -= 0.7 * rampe(t, AUS + 0.35, AUS + 0.5)
			end
			cc.Brightness = hell
			cc.Contrast = kontrast
			cc.Saturation = satt
			cc.TintColor = ton
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			local bh = (if hochkant then 0 else 0.08) * weich(rampe(t, 0, 0.5)) * (if t > AUS + 0.4 then 0 else 1)
			if oben and unten then
				oben.Size = UDim2.fromScale(1, bh)
				unten.Size = UDim2.fromScale(1, bh)
			end
		end
	end

	local start = os.clock()
	local name = "Puppenspieler" .. tostring(start)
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
		for _, p in karte do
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
			warn("Puppenspieler:", fehler)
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
		warn("Puppenspieler konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L1) und Knopf auf dem Handy
ContextActionService:BindAction("Puppenspieler", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.ButtonL1)
ContextActionService:SetTitle("Puppenspieler", "Puppe")
