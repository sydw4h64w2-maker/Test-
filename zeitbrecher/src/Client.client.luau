--!strict
-- Zeitbrecher (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(10, 12, 28) -- Kontur
local GLUTROT = RGB(120, 240, 255) -- Kontur, wenn der Zeitgott Kraft sammelt
local GOLD = RGB(255, 206, 110)
local CYAN = RGB(120, 236, 255)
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
local BLOCK, KUGEL = Enum.PartType.Block, Enum.PartType.Ball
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
	rad_a = 0.028, rad_b = 0.035, ringrad = 0.016, luenette = 0.012, zeiger_h = 0.008, zeiger_m = 0.008, rippen = 0.022, brustplatte = 0.028, schulter = 0.03, oberarm = 0.025, unterarm = 0.025, hand = 0.025,
	antlitz = 0.022, schaedel = 0.03, krone = 0.02, huefte = 0.028, mantel = 0.03, uhr = 0.03, deckel = 0.03, saeule = 0.03, stumpf = 0.03, insel = 0.012, fels = 0.04, brocken = 0.07, pendel = 0.02,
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

-- Eine Form aus Körper, Kontur und (über dem See) ihrem Spiegelbild
type Form = (cf: CFrame, s: Vector3, tr: number, hitze: number?) -> ()
local function form(name: string, textur: string?, farbe: Color3?, ohneRand: boolean?, randFarbe: Color3?): Form
	local teile: { { any } } = {}
	local function dazu(v: Vorlage, f: Color3, art: string): MeshPart
		local p = v.p:Clone() :: MeshPart
		p.Color = f
		p.Material = if art ~= "rand" and textur then GLATT else NEON
		if art ~= "rand" and textur then
			p.TextureContent = bilder[textur].inhalt
			p.Reflectance = if textur == "gold" then 0.14 elseif textur == "bronze" then 0.08 else 0 -- Metall spiegelt den Himmel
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
-- spitz zulaufender Lichtstrich von a nach b
local function strich(f: Form, a: Vector3, b: Vector3, dicke: number, tr: number)
	local l = (b - a).Magnitude
	if l < 0.05 or tr >= 0.99 then
		f(CFrame.identity, V(1, 1, 1), 1)
	else
		f(richte(a, b), V(dicke, dicke * 3, l), tr)
	end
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
local KLICK: number, SCHLAG: number = CFG.ERSTARREN, CFG.EINSCHLAG
local WURF = 8.95 -- der Zeigerspeer trifft zum ersten Mal
local BRUCH = SCHLAG + 0.42 -- die Wirklichkeit zerspringt
local ZU = 15.55 -- der Deckel der Taschenuhr klappt zu
local FERN = -CFG.ENTFERNUNG
local GS = 12 -- Größe des Zeitgottes
local KG = GS * 0.80 -- sein Kopf
local RIESE = V(0, 7, 42) -- seine Hüfte, hinter der Kante der Plattform
local HU, UR = V(0, 116, -430), 128 -- Himmelsuhr: Mitte und Radius
local PM, PR = V(0, 0, -31), 56 -- Plattform: Mitte und Radius
local SL = GS * 4.9 -- Länge des Zeigerspeers ab der Achse

-- Die Uhr des Kampfes: Animationszeit -> Zeit des Zeitgottes. Sie läuft vor, steht, läuft zurück.
local UHRWERK = {
	{ 0, 0 }, { 8.95, 8.95 }, { 9.22, 9.22 }, { 10.35, 9.30 }, { 10.95, 8.15 }, { 11.08, 8.15 }, { 11.36, 8.95 }, { 11.56, 9.22 }, { 11.90, 9.28 }, { 12.24, 8.15 }, { 12.25, 12.25 }, { 99, 99 },
}
local function uhrwerk(t: number): number
	local i = 1
	while UHRWERK[i + 1][1] <= t do
		i += 1
	end
	local a, b = UHRWERK[i], UHRWERK[i + 1]
	local x = rampe(t, a[1], b[1])
	return mix(a[2], b[2], if b[2] < a[2] then weich(x) else x)
end
-- Zeit der Umgebung: steht nach dem Klick still und bewegt sich nur bei den Einschlägen
local function weltzeit(t: number, z: number): number
	if t < KLICK then
		return t
	elseif t >= SCHLAG then
		return KLICK + (t - SCHLAG)
	end
	return KLICK + (if z < 12 then math.max(z - WURF, 0) else 0)
end

-- Posen: Winkel in Grad (x,y,z). Arm: x=90 zeigt nach vorne, x=180 nach oben.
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
local RUHE = pose({ la = { -8, 0, 5 }, ra = { 4, 0, 5 }, rb = { 0, 0, 4 }, lb = { 0, 0, -4 }, kopf = { -8, 0, 0 } })
local UHR = pose({ root = { 0, 10, 0 }, ra = { 68, 0, -22 }, la = { -8, 0, 6 }, rb = { 2, 0, 5 }, lb = { -4, 0, -5 }, kopf = { 18, -8, 0 }, re = { 30, 0, 0 } })
local DRUCK = pose({ root = { 2, 10, 0 }, ra = { 72, 0, -22 }, la = { -10, 0, 8 }, rb = { 2, 0, 5 }, lb = { -4, 0, -5 }, kopf = { 20, -8, 0 }, re = { 34, 0, 0 } })
local HALTEN = pose({ root = { 4, -14, 0 }, ra = { 104, 0, 14 }, la = { -26, 0, 12 }, rb = { 14, 0, 10 }, lb = { -16, 0, -10 }, kopf = { -6, 12, 0 }, re = { 6, 0, 0 }, tief = { 0.12 } })
local HOCH = pose({ root = { 8, -8, 0 }, ra = { 172, 0, 10 }, la = { -30, 0, 16 }, rb = { 8, 0, 12 }, lb = { -10, 0, -12 }, kopf = { -20, 6, 0 }, tief = { 0.1 } })
local AUSHOLEN = pose({ root = { 10, -30, 0 }, ra = { 104, 0, 22 }, la = { 150, 0, -10 }, rb = { -18, 0, 12 }, lb = { 26, 0, -12 }, kopf = { -4, 28, 0 }, tief = { 0.2 } })
local BEFEHL = pose({ root = { -14, 26, 0 }, ra = { 60, 0, 24 }, la = { 92, 0, 8 }, rb = { -30, 0, 10 }, lb = { 38, 0, -10 }, kopf = { 6, -24, 0 }, tief = { 0.45 }, vor = { 0.5 } })
local ALLE = pose({ root = { -18, 0, 0 }, ra = { 78, 0, 26 }, la = { 78, 0, -26 }, rb = { 40, 0, 10 }, lb = { -34, 0, -10 }, kopf = { 12, 0, 0 }, tief = { 0.5 }, vor = { 0.4 } })
local KLAPPE = pose({ root = { 0, 6, 0 }, ra = { 72, 0, -14 }, la = { -8, 0, 6 }, rb = { 2, 0, 5 }, lb = { -4, 0, -5 }, kopf = { 12, -6, 0 }, re = { 40, 0, 0 } })
local ENDE = pose({ la = { -8, 0, 6 }, ra = { 10, 0, 7 }, rb = { 3, 0, 5 }, lb = { -4, 0, -5 }, kopf = { 10, 0, 0 } })
local POSEN: { { any } } = {
	{ 0, RUHE }, { 0.8, RUHE }, { 1.7, UHR }, { 2.45, UHR }, { KLICK, DRUCK }, { 2.8, DRUCK }, { 3.3, HALTEN }, { 6.4, HALTEN }, { 7.2, HOCH }, { 7.7, HOCH }, { 8.3, AUSHOLEN }, { 8.76, AUSHOLEN }, { 8.90, BEFEHL }, { 10.35, BEFEHL }, { 10.95, AUSHOLEN },
	{ 11.18, AUSHOLEN }, { 11.32, BEFEHL }, { 11.90, BEFEHL }, { 12.3, HOCH }, { 12.80, HOCH }, { 12.92, ALLE }, { 14.4, ALLE }, { 15.0, KLAPPE }, { 15.9, KLAPPE }, { 16.6, ENDE }, { 99, ENDE },
}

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

-- Führung der Hände (Einheiten: Kopfgröße, Ursprung an der Hüfte, Y zeigt zur Spitze des Speers) ------
local function lanze(ort: Vector3, richtung: Vector3): CFrame
	local y = richtung.Unit
	local x = y:Cross(if math.abs(y.Y) > 0.8 then V(0, 0, 1) else V(0, 1, 0)).Unit
	return CFrame.fromMatrix(ort, x, y, x:Cross(y))
end
local AUSGEHOLT = lanze(V(2.75, 3.45, 1.5), V(-0.24, -0.20, -1))
local RECHTS: { { any } } = {
	{ 0, lanze(V(2.35, 0.2, -0.7), V(-1, 0, 0)) }, { 5.7, lanze(V(2.35, 0.2, -0.7), V(-1, 0, 0)) }, { 6.5, lanze(V(1.75, 3.5, -2.2), V(-1, 0.1, 0)) }, { 7.30, lanze(V(1.8, 3.6, -2.25), V(-1, 0.1, 0)) },
	{ 7.40, lanze(V(1.9, 3.3, -1.9), V(-0.15, 1, -0.1)) }, { 7.62, lanze(V(2.1, 3.0, -1.7), V(-0.1, 1, -0.15)) }, { 8.15, AUSGEHOLT }, { 8.70, lanze(V(2.8, 3.6, 1.75), V(-0.24, -0.22, -1)) },
	{ 8.80, lanze(V(1.5, 3.9, -1.7), V(-0.1, -0.3, -1)) }, { 8.92, lanze(V(0.3, 1.9, -2.6), V(-0.9, -0.4, -0.3)) }, { 9.4, lanze(V(-0.2, 1.4, -2.5), V(-0.9, -0.4, -0.3)) }, { 12.24, lanze(V(-0.2, 1.4, -2.5), V(-0.9, -0.4, -0.3)) },
	{ 12.25, AUSGEHOLT }, { 12.55, lanze(V(2.2, 4.7, -0.7), V(-1, 0, 0)) }, { 12.82, lanze(V(2.25, 4.8, -0.5), V(-1, 0, 0)) }, { 12.94, lanze(V(1.7, 1.5, -2.6), V(-1, 0, 0)) }, { 13.8, lanze(V(1.7, 1.4, -2.6), V(-1, 0, 0)) },
	{ 14.7, lanze(V(2.3, 0.3, -0.8), V(-1, 0, 0)) }, { 99, lanze(V(2.3, 0.3, -0.8), V(-1, 0, 0)) },
}
local LINKS: { { any } } = { { 0, V(-2.35, 0.5, -0.7) }, { 5.0, V(-2.35, 0.5, -0.7) }, { 5.6, V(-2.35, 1.1, -1.3) }, { 7.4, V(-2.45, 1.3, -1.2) }, { 8.2, V(-2.3, 2.1, -1.9) }, { 8.9, V(-2.7, 0.9, 0.1) }, { 12.24, V(-2.7, 0.9, 0.1) }, { 12.25, V(-2.3, 2.1, -1.9) }, { 12.55, V(-2.7, 3.3, -1.0) }, { 12.82, V(-2.7, 3.4, -0.9) }, { 12.94, V(-2.2, 1.4, -2.0) }, { 14.6, V(-2.35, 0.6, -0.8) }, { 99, V(-2.35, 0.6, -0.8) } }
local function zwischen(liste: { { any } }, t: number): any
	local i = 1
	while liste[i + 1][1] <= t do
		i += 1
	end
	local a, b = liste[i], liste[i + 1]
	local q = rampe(t, a[1], b[1])
	return a[2]:Lerp(b[2], if b[1] - a[1] < 0.13 then q else weich(q))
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

-- Kamera: {Start, Ende, von, bis, Blick von, Blick bis, FOV von, FOV bis, hochkant?} oder {Start, Ende, Funktion}
local ZIELBLICK = V(0, 9, FERN)
local function umkreisen(z: number): (Vector3, Vector3, number) -- einmal um die eingefrorene Explosion
	local x = 0.3 * rampe(z, 9.05, 9.22) + 0.7 * rampe(z, 9.22, 9.30)
	local w = math.rad(mix(-28, 150, x))
	local r = mix(50, 44, x)
	return ZIELBLICK + V(math.sin(w) * r, mix(-2, 13, x), math.cos(w) * r), ZIELBLICK + V(0, mix(4, 1, x), 0), mix(66, 62, x)
end
local KAMERA: { { any } } = {
	{ 0, 1.5, V(5.2, 1.9, 15), V(3.4, 2.7, 10.5), V(0, 56, -200), V(0, 64, -200), 66, 62, { 1.0, 0.4 } },
	{ 1.5, 2.2, V(-5.4, 3.1, -6.6), V(-4.4, 3.5, -5.2), V(0, 3.7, 0), V(0.2, 3.9, -0.3), 46, 42 },
	{ 2.2, 2.92, V(-0.75, 4.95, -0.95), V(-0.45, 4.75, -1.1), V(0.60, 3.72, -1.95), V(0.60, 3.74, -1.95), 56, 50 },
	{ 2.92, 5.1, V(-7, 1.6, -30), V(-3, 2.2, -38), V(0, 10, 20), V(0, 34, 40), 66, 74 },
	{ 5.1, 6.4, V(-22, 38, -8), V(-6, 47, 8), V(0, 53, 40), V(0, 52.5, 40), 56, 50 },
	{ 6.4, 7.55, V(35, 58, 62), V(31, 60, 55), V(12, 62, -200), V(14, 56, -60), 66, 62, { 1, 0.75 } },
	{ 7.55, 8.12, V(13, 1.5, -30), V(9, 1.8, -27), V(0, 23, 20), V(0, 25, 20), 76, 73, { 1.1, 0.6 } },
	{ 8.12, 8.74, V(72, 40, -8), V(60, 36, -18), V(12, 40, 30), V(13, 39, 28), 62, 56, { 1.1, 1 } },
	{ 8.74, 9.05, V(-24, 5, -98), V(-23.5, 6.6, -100), V(4, 24, 0), V(2, 14, -40), 70, 72 },
	{ 9.05, 10.95 },
	{ 10.95, 12.25, V(6.4, 3.6, 12), V(5.2, 4.2, 9.5), V(0, 13, -62), V(0, 16, -62), 60, 56, { 1, 0.45 } },
	{ 12.25, SCHLAG + 0.05, V(6, 92, -34), V(2, 82, -48), V(0, 8, -61), V(0, 6, -62), 66, 60, { 1.25, 1 } },
	{ SCHLAG + 0.05, 14.7, V(-104, 9, -24), V(-132, 20, -12), V(0, 26, -30), V(0, 30, -30), 68, 72, { 1.35, 1 } },
	{ 14.7, 16.35, V(-3.4, 1.7, -9.4), V(-2.6, 2.2, -8.0), V(0.4, 10.4, 6), V(0.3, 9.2, 6), 72, 68, { 1.05, 0.7 } },
	{ 16.35, 99, V(3.6, 2.6, 10), V(2.8, 6.5, 23), V(0, 50, -200), V(0, 64, -200), 62, 66, { 1.0, 0.45 } },
}
local STOESSE = { { KLICK, 0.9, 5 }, { 7.36, 1.6, 4 }, { SCHLAG, 3.0, 5 }, { BRUCH, 2.6, 4 } }

local function kamera(t: number, z: number, hoch: boolean): (CFrame, number)
	local k = KAMERA[#KAMERA]
	for _, s in KAMERA do
		if t >= s[1] and t < s[2] then
			k = s
			break
		end
	end
	local auge: Vector3, blick: Vector3, fov: number
	if #k == 2 then
		auge, blick, fov = umkreisen(z)
	else
		local x = weich(rampe(t, k[1], math.min(k[2], DAUER)))
		auge = (k[3] :: Vector3):Lerp(k[4], x)
		blick = (k[5] :: Vector3):Lerp(k[6], x)
		fov = mix(k[7], k[8], x)
	end
	if hoch then
		if k[9] then -- hochkant weiter weg und mittiger
			auge = blick + (auge - blick) * V(k[9][2], 1, 1) * k[9][1]
			auge = V(auge.X, math.max(auge.Y, 1.2), auge.Z)
		end
		fov = math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * 1.38)), 100)
	end
	local cf = CFrame.lookAt(auge, blick)
	local w = 0.3 * rampe(t, 3.0, 3.6) * (1 - rampe(t, 4.6, 5.1))
	for _, s in STOESSE do
		if t > s[1] then
			w += s[2] * math.exp(-(t - s[1]) * s[3])
		end
	end
	if z < 12 and z > WURF then -- läuft beim Zurückspulen mit zurück
		w += 2.6 * math.exp(-(z - WURF) * 12)
	end
	local schuettel = CFrame.Angles(math.sin(t * 71) * w * 0.011, math.sin(t * 59 + 1) * w * 0.011, math.sin(t * 47 + 2) * w * 0.009)
	return cf * schuettel * C(math.sin(t * 67) * w * 0.1, math.sin(t * 79) * w * 0.1, 0), fov
end

-- Töne aus Studios eigenen Dateien, falls kein eigener Soundtrack eingetragen ist
local KNALL_TON, WUSCH_TON, KLICK_TON = "rbxasset://sounds/impact_explosion_03.mp3", "rbxasset://sounds/Rocket whoosh 01.wav", "rbxasset://sounds/clickfast.wav"
local TOENE: { { any } } = {
	{ 0.4, KLICK_TON, 0.8, 0.6 }, { 0.9, KLICK_TON, 0.8, 0.6 }, { 1.4, KLICK_TON, 0.8, 0.6 }, { 1.9, KLICK_TON, 0.8, 0.6 }, { KLICK, KLICK_TON, 0.5, 2 }, { KLICK + 0.02, KNALL_TON, 0.35, 0.8 }, { 3.2, WUSCH_TON, 0.5, 0.8 }, { 4.9, KNALL_TON, 0.6, 0.7 },
	{ 6.8, WUSCH_TON, 0.6, 1 }, { 7.35, KNALL_TON, 1.2, 0.8 }, { WURF - 0.12, WUSCH_TON, 1.3, 1 }, { WURF, KNALL_TON, 0.6, 1.4 }, { 10.35, WUSCH_TON, 1.8, 0.9 }, { 11.36, KNALL_TON, 0.7, 1.3 }, { 11.9, WUSCH_TON, 2, 0.9 }, { SCHLAG, KNALL_TON, 0.4, 2 }, { BRUCH, "rbxasset://sounds/Glassbreak.wav", 0.8, 2 },
	{ ZU, KLICK_TON, 0.6, 2 },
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
	local rng = Random.new(23)
	local function zufall(a: number, b: number): number
		return rng:NextNumber(a, b)
	end
	local eigene = char == ich.Character and CFG.KAMERA
	local mitBuehne = eigene and CFG.BUEHNE and math.abs(zielHoehe) < 1
	local meine = Instance.new("Folder")
	meine.Name = "ZeitbrecherEffekte"
	buehne = meine
	local ziel = basis * V(0, zielHoehe, FERN)

	-- Zeitgott ----------------------------------------------------------------------
	local G: { [string]: Form } = {}
	local GT: { [string]: string } = { rippen = "bronze", brustplatte = "porzellan", kragen = "gold", sanduhr = "gold", schaedel = "bronze", antlitz = "antlitz", krone = "gold", huefte = "bronze", mantel = "mantel" }
	for name, textur in GT do
		G[name] = form(name, textur)
	end
	G.sand = form("kugel", nil, RGB(255, 206, 110), true)
	G.glas = form("glas", nil, CYAN, true)
	local arme = {}
	for i = 1, 2 do
		arme[i] = {
			schulter = form("schulter", "porzellan"), sgold = form("schultergold", "gold"), ober = form("oberarm", "bronze"), unter = form("unterarm", "porzellan"), agold = form("armgold", "gold"),
			hand = form(if i == 1 then "hand" else "hand_l", "bronze"), hgold = form("handgold", "gold"), offen = if i == 1 then form("hand_offen", "bronze") else nil, rad = form("rad_b", "gold"),
		}
	end
	-- Räder in Brust und Rücken: {Modell, Textur, Ort, Radius, Drehung je Sekunde}
	local raeder = {}
	for i, d in { { "rad_b", "gold", V(0.30, 1.30, -0.18), 0.42, 60 }, { "rad_b", "bronze", V(-0.36, 1.66, -0.22), 0.36, -70 }, { "rad_a", "gold", V(0.0, 2.10, 0.12), 0.56, 36 }, { "rad_b", "gold", V(-0.24, 0.84, -0.12), 0.32, 84 }, { "rad_a", "bronze", V(0.85, 1.75, 0.98), 0.95, -30 }, { "rad_a", "gold", V(-0.80, 1.35, 1.02), 0.80, 36 }, { "rad_b", "bronze", V(-0.15, 2.75, 1.05), 0.52, -54 } } do
		raeder[i] = { f = form(d[1] :: string, d[2] :: string), ort = d[3] :: Vector3, r = d[4] :: number, v = d[5] :: number }
	end
	local kranzRad, kranzAussen, kranzZahl = form("ringrad", "gold"), form("luenette", "gold"), {}
	local kranzSchein = {}
	for i = 1, 12 do
		kranzZahl[i] = form("z" .. i, nil, CYAN)
		kranzSchein[i] = sprite("schein", CYAN, 1.6)
	end
	local pendel, kette = form("pendel", "gold"), form("kette", "bronze")
	local augen = {}
	for i = 1, 2 do
		augen[i] = { blatt = sprite("zifferblatt", CYAN, 2.4), kern = teil(KUGEL, eins(1), RGB(210, 250, 255)), schein = sprite("schein", RGB(70, 200, 255), 2.4), strich = sprite("glanz", RGB(140, 235, 255), 2.6), zeiger = form("zeiger_m", nil, WEISS, true) }
	end
	local herzSchein, augenFunkel, kranzLicht = sprite("schein", RGB(255, 190, 90), 2), sprite("funkel", RGB(200, 250, 255), 1.3), sprite("schein", RGB(60, 150, 255), 1.3)
	-- Montage: jedes Teil fliegt aus den Wolken heran und rastet ein
	local montage: { [string]: { t0: number, von: Vector3, dreh: Vector3, f: Sprite, g: number } } = {}
	local ZEITEN: { [string]: number } = { huefte = 3.45, rippen = 3.6, raeder = 3.72, sanduhr = 3.8, kragen = 3.9, brustplatte = 4.02, mantel = 4.0, schulter1 = 4.12, schulter2 = 4.2, ober1 = 4.24, ober2 = 4.32, unter1 = 4.36, unter2 = 4.44, hand1 = 4.48, hand2 = 4.55, schaedel = 4.6, antlitz = 4.78, krone = 4.9, kranz = 4.95, aussen = 5.02, pendel = 4.7 }
	for name, t0 in ZEITEN do
		local w = zufall(0, 2 * math.pi)
		montage[name] = { t0 = t0, von = V(math.cos(w) * zufall(50, 120), zufall(-70, 50), zufall(-40, 60)), dreh = V(zufall(-4, 4), zufall(-4, 4), zufall(-4, 4)), f = sprite("funkel", RGB(255, 226, 160), 1.6), g = 9 }
	end
	montage.antlitz.von, montage.antlitz.g, montage.krone.g = V(6, 10, -46), 20, 16
	local fliegend = {} -- lose Zahnräder, die aus dem Wolkenmeer aufsteigen und um ihn kreisen
	for i = 1, 34 do
		fliegend[i] = { f = form(if i % 3 == 0 then "rad_a" elseif i % 3 == 1 then "rad_b" else "ringrad", if i % 2 == 0 then "gold" else "bronze"), w = i * 2.4, r = zufall(22, 60), h = zufall(-6, 78), g = zufall(2, 6.5) * (if i % 6 == 0 then 1.8 else 1), t0 = zufall(2.95, 3.9), v = zufall(0.5, 1.1), d = V(zufall(-2, 2), zufall(-2, 2), zufall(-3, 3)) }
	end

	-- Zeigerspeer: der abgerissene Stundenzeiger, dazu die zwölf Zeiger des letzten Schlags ----------
	local speer = form("zeiger_h", "gold")
	local speerSchein, spitzenFunkel, spur = sprite("schein", RGB(90, 210, 255), 2), sprite("funkel", WEISS, 2), {}
	for i = 1, 5 do
		spur[i] = form("linse", nil, if i % 2 == 0 then WEISS else CYAN, true)
	end
	local zwoelf = {}
	for i = 1, 12 do
		zwoelf[i] = { f = form("zeiger_h", "gold"), n = form("z" .. i, nil, RGB(255, 226, 150)), s = sprite("schein", RGB(255, 200, 110), 1.8), fk = sprite("funkel", RGB(255, 240, 200), 1.5), sp = form("linse", nil, if i % 2 == 0 then WEISS else GOLD, true), w = (i % 12) / 12 * 2 * math.pi, t0 = 12.27 + (i - 1) * 0.036 }
	end

	-- Taschenuhr des Spielers --------------------------------------------------------------
	local uhr = { form("uhr", "gold"), form("deckel", "gold"), form("scheibe", "emaille", nil, true), form("zeiger_h", nil, RGB(255, 226, 150), true), form("zeiger_m", nil, WEISS, true), form("kette", "gold", nil, true) }
	local uhrBlatt, uhrSchein, uhrFunkel = bodenbild("zifferblatt", RGB(255, 226, 160), 1.6), sprite("schein", RGB(90, 210, 255), 2), sprite("funkel", WEISS, 1.6)
	local stopKugel, stopKugel2, stopRinge = form("kugel", nil, CYAN, true), form("kugel", nil, WEISS, true), {}
	for i = 1, 4 do
		stopRinge[i] = bodenbild(if i % 2 == 0 then "ring" else "kreis", if i % 2 == 0 then WEISS else CYAN, 1.8)
	end
	local fussUhr, fussSchein = bodenbild("bodenuhr", CYAN, 1.8), bodenbild("schein", RGB(40, 150, 255), 1.6)
	local zielUhr, zielSchein = bodenbild("bodenuhr", RGB(255, 200, 110), 2), bodenbild("schein", RGB(255, 150, 70), 2)

	-- Himmel ----------------------------------------------------------------------------------
	local himmel: { Form } = if eigene then { form("himmel", "nacht", nil, true), form("himmel", "morgen", nil, true) } else {}
	local sterne = {}
	for i = 1, if eigene then 150 else 0 do
		local w, h = zufall(0, 2 * math.pi), math.asin(zufall(0.14, 0.97))
		sterne[i] = { f = form("stern", nil, ({ WEISS, RGB(190, 220, 255), RGB(255, 226, 180) })[i % 3 + 1], true), g = zufall(0.5, 1.5) * (if i % 9 == 0 then 1.9 else 1), p = zufall(0, 6), ort = V(math.cos(w) * math.cos(h), math.sin(h), math.sin(w) * math.cos(h)) * 620 }
	end
	local milch = {}
	for i = 1, if eigene then 5 else 0 do
		milch[i] = sprite("milch", if i % 2 == 0 then RGB(90, 170, 255) else RGB(150, 130, 255), 1)
	end
	local meer = {} -- Wolkenmeer
	for i = 1, if eigene then 112 else 0 do
		local ring = if i > 92 then 4 else i % 4 -- die letzten liegen tief unter der Plattform
		local r = ({ 130, 200, 300, 430, 90 })[ring + 1] + zufall(-25, 25)
		local w = i * 2.39996 + zufall(-0.1, 0.1)
		meer[i] = { f = sprite("wolke" .. (i % 2 + 1), WEISS, 1), ort = V(math.cos(w) * r, ({ -62, -54, -44, -34, -112 })[ring + 1] + zufall(-8, 6), math.sin(w) * r - 30), g = (if ring == 4 then 130 else r) * zufall(0.62, 0.9), p = zufall(0, 6), ton = zufall(0.75, 1) }
	end
	-- Himmelsuhr
	local H = { scheibe = form("scheibe", "emaille", nil, true), rand = form("luenette", "gold"), rad = form("ringrad", "bronze"), stunde = form("zeiger_h", "gold"), minute = form("zeiger_m", "gold"), s1 = sprite("schein", RGB(70, 150, 255), 1.3), s2 = sprite("schein", RGB(255, 206, 130), 1), fk = sprite("funkel", RGB(255, 236, 190), 1.6) }
	local uhrZahl, uhrRad = {}, {}
	for i = 1, if eigene then 12 else 0 do
		uhrZahl[i] = { f = form("z" .. i, nil, RGB(255, 222, 150)), s = sprite("schein", RGB(255, 200, 110), 1.6) }
	end
	for i, d in { { 1.18, 0.42, 0.50, 18 }, { -1.12, -0.52, 0.56, -16 }, { -1.20, 0.55, 0.38, 24 }, { 1.05, -0.72, 0.42, -22 }, { 0.30, 1.22, 0.36, 26 }, { 1.62, -0.10, 0.30, -30 }, { -1.60, 0.02, 0.30, 30 } } do
		uhrRad[i] = { f = form(if i % 2 == 0 then "rad_b" else "rad_a", if i % 3 == 0 then "gold" else "bronze"), ort = V(d[1], d[2], 0.10), r = d[3], v = d[4] }
	end

	-- Bühne: schwebende Uhrenplattform, Säulen, Felsen, Ruinen ------------------------------------
	local fest: { { any } } = {} -- {Form, Lage, Größe}: steht still
	local inseln, felsen, ruinen = {}, {}, {}
	if mitBuehne then
		local boden = C(PM) * grad(90, 0, 0) * grad(0, 0, 180) -- Zifferblatt: XII liegt vorne
		table.insert(fest, { form("platte", "pflaster", nil, true), C(PM), V(PR, 1, PR) })
		table.insert(fest, { form("insel", "fels"), C(PM + V(0, -0.12, 0)), V(PR + 1.5, 62, PR + 1.5) })
		table.insert(fest, { form("rand", "gold"), C(PM), V(PR + 2, 22, PR + 2) })
		table.insert(fest, { form("luenette", "gold", nil, true), boden, V(52, 52, 1.6) })
		table.insert(fest, { form("luenette", "gold", nil, true), boden, V(21, 21, 1.6) })
		for i = 1, 12 do
			local w = i / 12 * 2 * math.pi
			table.insert(fest, { form("z" .. i, "gold", nil, true), boden * C(-math.sin(w) * 40, math.cos(w) * 40, 0) * CFrame.Angles(0, 0, w), V(8.5, 8.5, 1.6) })
		end
		for i, d in { { 51, -30, 0, 3.2 }, { -51, -30, 1, 3.2 }, { 46, -8, 1, 3.2 }, { -46, -6, 0, 3.2 }, { 33, 13, 0, 3.4 }, { -33, 13, 1, 3.4 } } do
			table.insert(fest, { form(if d[3] == 0 then "saeule" else "stumpf", "marmor"), C(d[1], 0, d[2]) * grad(0, i * 67, 0), eins(d[4]) })
		end
		for i, d in { { -128, -12, -100, 19 }, { 118, -20, -96, 22 }, { -84, 16, -176, 15 }, { 92, 20, -190, 17 }, { -112, 22, 84, 18 }, { 104, 4, 92, 17 }, { 12, -26, -215, 24 } } do
			local g = d[4]
			inseln[i] = { fels = form("insel", "fels"), rand = form("rand", "gold", nil, true), a = form(if i % 2 == 0 then "saeule" else "stumpf", "marmor"), b = form("stumpf", "marmor"), rad = form(if i % 2 == 0 then "rad_a" else "rad_b", "bronze"), ort = V(d[1], d[2], d[3]), g = g, p = zufall(0, 6) }
		end
		for i = 1, 26 do
			local w = i * 2.4
			felsen[i] = { f = form(if i % 2 == 0 then "fels" else "brocken", "fels"), ort = V(math.cos(w) * zufall(66, 110), zufall(-24, 46), math.sin(w) * zufall(66, 120) - 31), g = zufall(1.2, 5), d = V(zufall(-0.3, 0.3), zufall(-0.4, 0.4), 0), p = zufall(0, 6) }
		end
		for i, d in { { -300, 28, -330, 190 }, { 318, 40, -300, 210 }, { -390, 36, 40, 200 }, { 400, 30, 60, 220 }, { -230, 20, 350, 190 }, { 240, 34, 340, 200 }, { 40, 24, 430, 170 }, { -210, 74, -430, 120 }, { 226, 92, -420, 110 } } do
			ruinen[i] = { f = sprite("ruine" .. (i % 2 + 1), WEISS, 1), ort = V(d[1], d[2], d[3]), g = d[4], p = zufall(0, 6) }
		end
	end
	-- Goldstaub in der Luft: bleibt beim Klick stehen
	local staubGold = {}
	for i = 1, 170 do
		staubGold[i] = { f = form("stern", nil, if i % 4 == 0 then CYAN elseif i % 4 == 1 then WEISS else GOLD, true), ort = V(zufall(0, 100), zufall(0, 40), zufall(0, 120)), v = V(zufall(1.5, 5), zufall(-2.6, 1.4), zufall(-2.5, 2.5)), p = zufall(0, 6), g = zufall(0.08, 0.2) }
	end

	-- Explosion: alles hängt nur von ihrer eigenen Zeit s ab, darum kann sie stehen und rückwärts laufen ------
	local brocken, qualm, strahl, glut = {}, {}, {}, {}
	-- Feuerball aus der Strömungssimulation: jede Stufe besteht aus bis zu sechs flachen Farbflächen
	local FLAECHEN: { [string]: Color3 } = { gelb = RGB(255, 236, 140), orange = RGB(255, 150, 36), rot = RGB(230, 62, 28), hell = RGB(132, 110, 146), mittel = RGB(92, 72, 110), dunkel = RGB(56, 42, 74) }
	local STUFEN = { { 0, 0.304 }, { 0.022, 0.386 }, { 0.042, 0.471 }, { 0.062, 0.556 }, { 0.085, 0.639 }, { 0.115, 0.85 }, { 0.155, 0.951 }, { 0.20, 1.02 }, { 0.255, 1.094 }, { 0.40, 1.122 }, { 0.62, 1.182 }, { 0.95, 1.27 }, { 1.9, 1.36 } } -- { ab wann, Größe }
	local ball: { { Form } } = {}
	for i = 1, #STUFEN - 1 do
		ball[i] = {}
		for name, farbe in FLAECHEN do
			if netze["ex" .. i .. "_" .. name] then
				table.insert(ball[i], form("ex" .. i .. "_" .. name, nil, farbe, true))
			end
		end
	end
	for i = 1, 72 do
		local w, h = zufall(0, 6.28), zufall(0.15, 1.35)
		local v = V(math.cos(w) * math.cos(h), math.sin(h), math.sin(w) * math.cos(h)) * zufall(70, 150)
		brocken[i] = { f = form(if i % 3 == 0 then "fels" else "brocken", if i % 4 == 0 then "marmor" else "fels"), v = v, g = zufall(0.5, 2.3) * (if i % 9 == 0 then 1.6 else 1), d = V(zufall(-14, 14), zufall(-14, 14), 0), o = V(math.cos(w) * 4, 0.5, math.sin(w) * 4) }
	end
	for i = 1, 22 do
		local w = i / 22 * 2 * math.pi + zufall(-0.1, 0.1)
		local art = "ballen" .. (i % 2 + 1)
		local warm = i % 3 == 0
		qualm[i] = {
			hell = form(art .. "_hell", nil, if warm then RGB(218, 156, 122) else RGB(146, 156, 200), true),
			mittel = form(art .. "_mittel", nil, if warm then RGB(164, 102, 100) else RGB(100, 108, 160), true),
			dunkel = form(art .. "_dunkel", nil, if warm then RGB(104, 64, 90) else RGB(62, 66, 116), true),
			v = V(math.cos(w), 0, math.sin(w)) * zufall(62, 92), g = zufall(3.4, 6.4),
		}
	end
	for i = 1, 56 do
		local w, h = zufall(0, 6.28), zufall(0.05, 1.4)
		strahl[i] = { f = form("linse", nil, if i % 3 == 0 then WEISS elseif i % 3 == 1 then GOLD else RGB(255, 140, 70), true), r = V(math.cos(w) * math.cos(h), math.sin(h), math.sin(w) * math.cos(h)), v = zufall(90, 190), l = zufall(5, 14), g = zufall(0.25, 0.7) }
	end
	for i = 1, 70 do
		local w, h = zufall(0, 6.28), zufall(0.1, 1.4)
		glut[i] = { f = form("stern", nil, if i % 2 == 0 then RGB(255, 190, 90) else RGB(255, 240, 200), true), r = V(math.cos(w) * math.cos(h), math.sin(h), math.sin(w) * math.cos(h)), v = zufall(40, 150), g = zufall(0.25, 0.8) }
	end
	local E = { kern = form("kugel", nil, RGB(255, 246, 214), true), huelle = form("kugel", nil, RGB(255, 170, 80), true), druck = form("kugel", nil, RGB(190, 236, 255), true), s1 = sprite("schein", RGB(255, 150, 70), 2), s2 = sprite("strahlen", RGB(255, 214, 150), 2), ring1 = bodenbild("ring", RGB(255, 220, 160), 2), ring2 = bodenbild("kreis", WEISS, 1.6), riss = bodenbild("riss", RGB(255, 170, 80), 2.2), boden = bodenbild("schein", RGB(255, 130, 50), 2) }
	local saeulen = {}
	for i = 1, 13 do
		saeulen[i] = form("linse", nil, if i % 2 == 0 then GOLD else WEISS, true)
	end
	-- Bruch der Wirklichkeit
	local rissBild, rissSchein, scherben = sprite("riss", RGB(236, 250, 255), 1.2), sprite("riss", RGB(120, 220, 255), 1), {}
	for i = 1, 84 do
		local w, r = i * 2.39996, (i / 84) ^ 0.5
		scherben[i] = { f = form("scherbe" .. (i % 3 + 1), "porzellan", ({ RGB(120, 170, 235), RGB(190, 220, 255), RGB(86, 120, 200) })[i % 3 + 1]), x = math.cos(w) * r, y = math.sin(w) * r, g = zufall(0.8, 1.5), d = V(zufall(-6, 6), zufall(-6, 6), zufall(-4, 4)), v = zufall(0.7, 1.4) }
	end
	local wellen = {}
	for i, d in { { SCHLAG, 130, 0.5 }, { SCHLAG + 0.06, 210, 0.8 }, { BRUCH, 300, 0.9 }, { BRUCH + 0.12, 380, 1.3 } } do
		wellen[i] = { f = bodenbild("ring", if i % 2 == 0 then WEISS else GOLD, 1), t0 = d[1], g = d[2], d = d[3] }
	end
	-- Der Zeitgott zerfällt zu Goldsand
	local sand = {}
	for i = 1, 300 do
		local h = zufall(-1.5, 5.4)
		local b = if h > 3.2 then 0.8 elseif h > 0 then 2.4 else 1.0
		sand[i] = { f = form("stern", nil, if i % 3 == 0 then WEISS elseif i % 3 == 1 then GOLD else RGB(255, 180, 80), true), o = RIESE + V(zufall(-b, b), h, zufall(-0.8, 0.8)) * GS, t0 = ZU + 0.05 + (5.4 - h) / 6.9 * 0.8 + zufall(0, 0.2), v = V(zufall(-10, 26), zufall(2, 20), zufall(-26, 6)), g = zufall(0.5, 1.5), p = zufall(0, 6) }
	end
	local lichtAnker = teil(BLOCK, V(0.2, 0.2, 0.2), WEISS)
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
	lichtAnker.CFrame = basis
	local toene = {}
	local liste: { { any } } = if CFG.SOUND_ID ~= "" then { { 0, CFG.SOUND_ID, 1, 1.5 } } else TOENE
	for i, d in liste do
		local s = Instance.new("Sound")
		s.SoundId = d[2]
		s.PlaybackSpeed = d[3]
		s.Volume = d[4]
		s.RollOffMaxDistance = 400
		s.Parent = lichtAnker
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

	-- Nur beim Angreifer: andere Figuren sind in den Nahaufnahmen unsichtbar, die Map ist es während der ganzen Bühne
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
	-- Gegner: für den Angreifer fliegen Nachbildungen, damit die Zeit auch rückwärts laufen kann
	local kopien: { { wurzel: BasePart, teile: { { BasePart } }, n: number } } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #kopien < 14 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k = { wurzel = w :: BasePart, teile = {}, n = #kopien + 1 }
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
							table.insert(k.teile, { p, q })
						end
					end
					table.insert(kopien, k)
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

	local tagHell, tagAmbient, tagAussen, tagTon = Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top

	-- Himmel, Himmelsuhr, Wolkenmeer, Bühne ----------------------------------------------------
	local UHRLAGE = basis * C(HU) * grad(0, 180, 0)
	local function zeichneBuehne(t: number, z: number, welt: number)
		local tag = if t >= BRUCH then 1 else 0
		if himmel[1] then
			himmel[1](basis, eins(900), tag)
			himmel[2](basis, eins(900), 1 - tag)
		end
		for _, s in sterne do
			s.f(C(basis * s.ort) * CFrame.Angles(0, 0, s.p + welt * 0.3), eins(s.g * (1 + 0.35 * math.sin(welt * 5 + s.p)) * 2), tag)
		end
		for i, m in milch do
			local w = (i - 3) * 0.55 - 1.2
			m(basis * (V(math.cos(w), 0.80 + 0.14 * math.sin(i * 1.3), math.sin(w)) * 560), 520, if tag == 1 then 1 else 0.55, 24, 300)
		end
		for _, w in meer do
			local ton = if tag == 1 then RGB(236, 204, 186) else RGB(176, 200, 246)
			w.f(basis * (w.ort + V(math.sin(welt * 0.12 + w.p) * 8, math.sin(welt * 0.3 + w.p) * 1.5, 0)), w.g, 0.02, math.sin(w.p) * 4, w.g * 0.5, Color3.new(ton.R * w.ton, ton.G * w.ton, ton.B * w.ton))
		end
		if eigene then
			-- Zeiger der Himmelsuhr: rasen auf zwölf, laufen beim Zurückspulen rückwärts
			local rasen = weich(rampe(t, 8.0, 8.7))
			local min = 60 + welt * 6 + 1020 * rasen + (z - 8.7) * 420 * (if z > 8.7 and z < 12 then 1 else 0)
			if t >= 12.25 then
				min = 330 * rampe(t, 12.27, 12.67) + (if t >= ZU then (t - ZU) * 6 else 0)
			end
			local ab = UHRLAGE * C(0, 0, 0.06 * UR)
			H.scheibe(ab, V(UR * 1.04, UR * 1.04, UR), 0)
			H.rand(UHRLAGE, V(UR * 1.05, UR * 1.05, UR * 1.6), 0)
			H.rad(UHRLAGE * C(0, 0, 0.13 * UR) * grad(0, 0, -welt * 9), V(UR * 1.24, UR * 1.24, UR * 1.4), 0)
			H.minute(UHRLAGE * C(0, 0, -0.05 * UR) * grad(0, 0, min), V(0.84, 0.84, 1.1) * UR, 0)
			local weg = t > 6.86 and t < 16.0
			local ruettel = math.sin(t * 90) * 3 * rampe(t, 6.45, 6.86)
			H.stunde(UHRLAGE * C(0, 0, -0.03 * UR) * grad(0, 0, -60 + ruettel + (if t > 16 then 60 else 0)), V(0.56, 0.60, 0.9) * UR, if weg then 1 else 0)
			local mitte = UHRLAGE.Position
			local her = -UHRLAGE.ZVector
			-- Leuchtscheine drehen sich zur Kamera: bei schrägem Blick weiter nach hinten, sonst schneiden sie durchs Zifferblatt
			local blick = (mitte - cam.CFrame.Position).Unit
			local schraeg = math.sqrt(math.max(1 - blick:Dot(her) ^ 2, 0)) * 1.7 * UR
			H.s1(mitte + blick * (0.3 * UR + schraeg), 4.6 * UR, if tag == 1 then 0.8 else 0.42, 0)
			H.s2(mitte + blick * (0.2 * UR + schraeg), 3.1 * UR, if tag == 1 then 0.6 else 0.66, 0)
			local x = rampe(t, 6.78, 7.12)
			H.fk(UHRLAGE * V(0, 0, -0.1 * UR), 1.5 * UR * math.sin(math.pi * x) + 0.1, if x > 0 and x < 1 then 0 else 1, 40 * x)
			for i, n in uhrZahl do
				local w = i / 12 * 2 * math.pi
				local lage = UHRLAGE * C(-math.sin(w) * 0.755 * UR, math.cos(w) * 0.755 * UR, -0.02 * UR)
				local an = math.exp(-math.max(t - (8.02 + i * 0.055), 0) * 5) * (if t > 8.02 + i * 0.055 then 1 else 0)
				if t >= 12.27 then
					an = math.max(math.exp(-math.max(t - (12.27 + (i % 12) * 0.036), 0) * 4) * (if t > 12.27 + (i % 12) * 0.036 then 1 else 0), 0)
				end
				n.f(lage, V(0.25, 0.25, 0.5) * UR * (1 + 0.15 * an), 0)
				n.s(lage.Position + her * 4, 0.7 * UR * (0.6 + an), 1 - 0.18 * (1 - tag) - 0.6 * an, 0)
			end
			for i, r in uhrRad do
				r.f(UHRLAGE * C(r.ort * UR) * grad(0, 0, r.v * welt + i * 11), V(r.r, r.r, r.r * 1.2) * UR, 0)
			end
		end
		for _, f in fest do
			f[1](basis * f[2], f[3], 0)
		end
		for i, n in inseln do
			local lage = basis * C(n.ort + V(0, math.sin(welt * 0.8 + n.p) * 1.2, 0)) * grad(0, i * 50, 0)
			n.fels(lage, V(1, 1.15, 1) * n.g, 0)
			n.rand(lage, V(1.02, 1.4, 1.02) * n.g, 0)
			n.a(lage * C(-0.35 * n.g, -0.02 * n.g, 0.1 * n.g), eins(n.g * 0.20), 0)
			n.b(lage * C(0.30 * n.g, -0.02 * n.g, 0.42 * n.g) * grad(0, 80, 0), eins(n.g * 0.20), 0)
			n.rad(lage * C(0.25 * n.g, 0.18 * n.g, -0.25 * n.g) * grad(8, 30, welt * 30), eins(n.g * 0.52), 0)
		end
		for _, f in felsen do
			f.f(C(basis * (f.ort + V(0, math.sin(welt * 0.9 + f.p) * 1.4, 0))) * CFrame.Angles(f.p + welt * f.d.X, f.p * 2 + welt * f.d.Y, f.p), eins(f.g), 0)
		end
		for _, r in ruinen do
			r.f(basis * (r.ort + V(0, math.sin(welt * 0.4 + r.p) * 2, 0)), r.g, 0, 0, r.g, if tag == 1 then RGB(255, 226, 206) else RGB(168, 190, 236))
		end
		for _, s in staubGold do
			local p = s.ort + s.v * (welt * 1.2) + V(math.sin(welt * 1.6 + s.p), math.cos(welt * 1.3 + s.p) * 0.6, 0)
			p = V(p.X % 100 - 50, p.Y % 40 + 0.3, p.Z % 120 - 92)
			local ort = basis * p
			local nah = (ort - cam.CFrame.Position).Magnitude
			s.f(C(ort), eins(s.g * (1.3 + 0.5 * math.sin(welt * 6 + s.p)) * math.clamp(nah / 16, 0.45, 1.5)), if nah > 9 then 0 else 1)
		end
	end

	-- Zeitgott --------------------------------------------------------------------------------------
	local speerHand = basis
	local function zeichneGott(t: number, z: number)
		local da = t > 2.95 and t < ZU + 1.1
		local function weg(h: number): number -- zerfällt von oben nach unten zu Sand
			return if da then rampe(t, ZU + 0.05 + 0.75 * h, ZU + 0.3 + 0.75 * h) else 1
		end
		local function baue(name: string, cf: CFrame, tr: number): (CFrame, number)
			local m = montage[name]
			local x = rampe(t, m.t0 - 0.6, m.t0)
			if x <= 0 then
				return cf, 1
			elseif x >= 1 then
				return cf, tr
			end
			local e = x * x * (1.8 - 0.8 * x)
			return C((basis:VectorToWorldSpace(m.von) + cf.Position):Lerp(cf.Position, e)) * cf.Rotation * CFrame.Angles(m.dreh.X * (1 - e), m.dreh.Y * (1 - e), m.dreh.Z * (1 - e)), tr
		end
		local spaet = t >= 12.25
		local aus = if spaet then 1 - weich(rampe(t, 12.25, 12.55)) else weich(rampe(z, 7.62, 8.15)) * (1 - raus(rampe(z, 8.70, 8.86)))
		local nach = if spaet then 0 else raus(rampe(z, 8.72, 8.92))
		local ritual = if spaet then weich(rampe(t, 12.25, 12.6)) * (1 - rampe(t, 12.82, 12.93)) else 0
		local hieb = raus(rampe(t, 12.82, 12.95)) * (1 - weich(rampe(t, 13.8, 14.8)))
		local macht = math.max(weich(rampe(t, 7.35, 8.4)) * (1 - rampe(t, 13.6, 14.4)), 0)
		local reckt = weich(rampe(t, 5.8, 6.5)) * (1 - weich(rampe(t, 7.4, 7.7)))
		local huefte = basis * C(RIESE + V(0, 1.1 * math.sin(t * 1.3), -7 * nach - 5 * hieb)) * grad(-4 * nach - 5 * hieb + 3 * aus, -12 * aus + 14 * nach, 0)
		local rumpf = huefte * C(0, 0.12 * GS, 0) * grad(8 * aus - 20 * nach - 22 * hieb + 8 * ritual + 1.6 * math.sin(t * 1.3), -20 * aus + 22 * nach - 10 * reckt, -3 * aus)
		local blickt = weich(rampe(t, 4.9, 5.4)) * (1 - weich(rampe(t, 6.2, 6.6)))
		local nick = 26 * (1 - raus(rampe(t, 5.28, 5.5))) -- der Kopf hebt sich, wenn die Augen angehen
		local schau = weich(rampe(t, 7.55, 8.1))
		local kopf = rumpf * C(V(0, 3.08, -0.02) * GS) * grad(-nick - 7 * blickt - 13 * schau * (1 - ritual) - 10 * nach + 14 * hieb + 1.5 * math.sin(t * 1.3 + 1), 14 * aus - 12 * nach + 6 * blickt, 4 * math.sin(t * 0.7)) * C(V(0, 0.72, -0.08) * GS)

		local function zeige(f: Form, name: string, cf: CFrame, s: Vector3, h: number, hitze: number?)
			local c2, tr = baue(name, cf, weg(h))
			f(c2, s, tr, hitze)
		end
		zeige(G.schaedel, "schaedel", kopf, eins(KG), 0.02)
		zeige(G.antlitz, "antlitz", kopf * C(0, 0, -0.10 * KG), eins(KG), 0, macht)
		zeige(G.krone, "krone", kopf * C(0, 0.06 * KG, 0.05 * KG), eins(KG), 0, macht)
		zeige(G.kragen, "kragen", rumpf, eins(GS), 0.15)
		zeige(G.brustplatte, "brustplatte", rumpf, eins(GS), 0.25, macht)
		zeige(G.rippen, "rippen", rumpf, eins(GS), 0.35, macht)
		zeige(G.huefte, "huefte", huefte, eins(GS), 0.7, macht)
		for _, r in raeder do
			zeige(r.f, "raeder", rumpf * C(r.ort * GS) * grad(0, 0, r.v * (t + 1.6 * macht * math.sin(t * 2))), eins(r.r * GS), 0.4)
		end
		local herz = rumpf * C(V(0, 1.46, -0.52) * GS)
		zeige(G.sanduhr, "sanduhr", herz, eins(0.72 * GS), 0.4)
		zeige(G.glas, "sanduhr", herz, eins(0.70 * GS), if weg(0.4) < 0.5 then 0 else 1)
		local hs = if t > 3.9 and weg(0.4) < 0.5 then 1 else 0
		G.glas(herz, eins(0.70 * GS), if hs == 1 then 0.72 else 1)
		G.sand(herz * C(0, -0.20 * GS, 0), V(0.17, 0.13, 0.17) * GS, if hs == 1 then 0 else 1)
		herzSchein(herz * V(0, 0, -0.3 * GS), (1.5 + 0.2 * math.sin(t * 6) + 0.9 * macht) * GS * hs + 0.1, if hs == 1 then 0.5 else 1, 0)
		do -- Mantel entfaltet sich
			local x = raus(rampe(t, 4.0, 4.9))
			G.mantel(huefte * C(V(0, 0.10, 0) * GS) * grad(6 * math.sin(t * 1.1), 0, 2 * math.sin(t * 0.9)), V(0.98 + 0.03 * math.sin(t * 1.7), math.max(x, 0.02), 0.98 + 0.04 * math.sin(t * 2.1)) * GS, if x > 0.02 then weg(0.8) else 1)
		end

		-- Arme
		local griff = zwischen(RECHTS, if spaet then t else z) :: CFrame
		griff = huefte * C(griff.Position * GS) * griff.Rotation
		speerHand = griff
		local offen = (t > 5.9 and t < 7.36) or (not spaet and z > 8.80) or (spaet and t > 12.34)
		local linksOrt = huefte * ((zwischen(LINKS, if spaet then t else z) :: Vector3) * GS)
		for i, a in arme do
			local seite = if i == 1 then 1 else -1 -- 1: rechts
			local schulter = rumpf * (V(1.48 * seite, 2.38, 0) * GS)
			local mitte, achse = griff.Position, -griff.YVector
			if i == 2 then
				mitte, achse = linksOrt, huefte.XVector
			end
			local hoch = schulter - mitte
			local y = (hoch - achse * hoch:Dot(achse)).Unit
			local handCF = CFrame.fromMatrix(mitte, y:Cross(achse), y, achse)
			local pol = rumpf:VectorToWorldSpace(V(0.95 * seite, -0.7, 0.5))
			local knick, gelenk = ellbogen(schulter, handCF * V(0, 0.62 * GS, 0), 1.48 * GS, 1.38 * GS, pol)
			local n = tostring(i)
			local ober, unter = glied(schulter, knick, rumpf.ZVector), glied(knick, gelenk, rumpf.ZVector)
			zeige(a.ober, "ober" .. n, ober, V(1.05, 1.02, 1.05) * GS, 0.3 + 0.05 * i, macht)
			zeige(a.unter, "unter" .. n, unter, V(1.0, 1.02, 1.0) * GS, 0.45 + 0.05 * i, macht)
			zeige(a.agold, "unter" .. n, unter, V(1.0, 1.02, 1.0) * GS, 0.45 + 0.05 * i)
			zeige(a.rad, "ober" .. n, ober * C(V(0.0, -1.48, 0) * GS) * grad(0, 90, t * 40), eins(0.34 * GS), 0.4)
			local istOffen = i == 1 and offen
			local hcf, htr = baue("hand" .. n, handCF, weg(0.6))
			a.hand(hcf, eins(GS * 0.98), if istOffen then 1 else htr, macht)
			a.hgold(hcf, eins(GS * 0.98), if istOffen then 1 else htr)
			if a.offen then
				a.offen(hcf * C(0, 0, 0), eins(GS * 0.98), if istOffen then htr else 1, macht)
			end
			local hebt = math.clamp((knick - schulter).Unit.Y + 0.85, 0, 1.3)
			local kappe = rumpf * C(V(1.56 * seite, 2.42, 0) * GS) * grad(0, 0, -(26 - 46 * hebt) * seite)
			zeige(a.schulter, "schulter" .. n, kappe, eins(0.88 * GS), 0.15, macht)
			zeige(a.sgold, "schulter" .. n, kappe, eins(0.88 * GS), 0.15)
		end
		-- Pendel in der linken Hand: schwingt weiter, auch wenn alles andere steht
		local schwung = 24 * math.sin(t * 2 * math.pi / 1.15) * (1 - 0.4 * macht)
		local haengt = C(linksOrt) * basis.Rotation * grad(8, 0, schwung)
		zeige(kette, "pendel", haengt * C(0, -0.1 * GS, 0), eins(0.62 * GS), 0.7)
		zeige(pendel, "pendel", haengt * C(0, -1.2 * GS, 0), eins(0.95 * GS), 0.75)

		-- Strahlenkranz aus Zahnring und zwölf Ziffern
		local ruecken = rumpf * C(V(0, 2.35, 1.55) * GS)
		zeige(kranzRad, "kranz", ruecken * grad(0, 0, t * 14), V(2.65, 2.65, 3.2) * GS, 0.1)
		zeige(kranzAussen, "aussen", ruecken * C(0, 0, 0.1 * GS), V(3.55, 3.55, 4) * GS, 0.1)
		local vonVorn = -ruecken.ZVector:Dot((cam.CFrame.Position - ruecken.Position).Unit)
		for i = 1, 12 do
			local w = i / 12 * 2 * math.pi
			local lage = ruecken * C(-math.sin(w) * 2.92 * GS, math.cos(w) * 2.92 * GS, -0.05 * GS)
			local t0 = 5.0 + i * 0.02
			local an = rampe(t, t0, t0 + 0.1) * (1 - weg(0.1))
			local puls = 0
			if t > 8.02 and t < 9 then
				puls = math.exp(-math.max(t - (8.02 + i * 0.055), 0) * 3) * (if t > 8.02 + i * 0.055 then 1 else 0)
			end
			kranzZahl[i](lage, V(0.74, 0.74, 1.4) * GS * (1 + 0.25 * puls), 1 - an)
			kranzSchein[i](lage.Position, (1.5 + 1.6 * puls) * GS, if vonVorn > 0 and an > 0.5 then 0.82 - 0.5 * puls - 0.15 * macht else 1, 0)
		end
		kranzLicht(ruecken * V(0, 0, 0.6 * GS), 8.5 * GS, if t > 5 and weg(0.1) < 0.4 and vonVorn > 0 then 0.68 - 0.2 * macht else 1, 0)

		-- Augen: kleine Zifferblätter
		local an = raus(rampe(t, 5.42, 5.52)) * (if weg(0) < 0.3 then 1 else 0)
		local stark = an * (0.26 + 0.35 * macht + 0.85 * math.exp(-math.max(t - 5.45, 0) * 3))
		for i, a in augen do
			local s = if i == 1 then 1 else -1
			local ort = kopf * C(V(0.30 * s, 0.14, -0.84) * KG)
			a.blatt(ort.Position, 0.33 * KG, if da and an > 0.02 then 1 - an else 1, t * 90 * s)
			setze(a.kern, ort * C(0, 0, 0.03 * KG), eins(0.075 * KG), if da and an > 0.02 then 0 else 1)
			a.zeiger(ort * grad(0, 0, t * 200 * s), V(0.15, 0.15, 0.1) * KG, if da and an > 0.5 then 0 else 1)
			local vor = kopf * (V(0.30 * s, 0.14, -1.0) * KG)
			a.schein(vor, 1.1 * KG * stark + 0.1, if da and stark > 0.02 then 0.45 else 1, 0)
			a.strich(vor, 2.9 * KG * stark + 0.1, if da and stark > 0.02 then 0.35 else 1, -7 * s, 0.24 * KG)
		end
		local fx = rampe(t, 5.42, 5.8)
		augenFunkel(kopf * (V(0.30, 0.14, -1.1) * KG), 1.5 * KG * math.sin(math.pi * fx) + 0.1, if fx > 0 and fx < 1 then 0 else 1, 45 * fx)

		-- Funken beim Einrasten
		for name, m in montage do
			local x = rampe(t, m.t0 - 0.02, m.t0 + 0.2)
			local ort = ({ huefte = huefte.Position, antlitz = kopf * V(0, 0, -KG), krone = kopf * V(0, KG, 0), schulter1 = rumpf * V(1.5 * GS, 2.5 * GS, 0), schulter2 = rumpf * V(-1.5 * GS, 2.5 * GS, 0), hand1 = griff.Position, hand2 = linksOrt, kranz = ruecken.Position })[name] or herz.Position + m.von * 0.12
			m.f(ort, m.g * 2 * math.sin(math.pi * x) + 0.1, if x > 0 and x < 1 then 0.1 else 1, m.dreh.X * 20 + 60 * x)
		end
		for _, f in fliegend do
			local a = t - f.t0
			local auf = raus(rampe(a, 0, 1.7))
			local fort = weich(rampe(t, 4.9, 5.7))
			local w = f.w + a * f.v
			local r = mix(f.r, 14, fort)
			local p = RIESE + V(math.cos(w) * r, mix(-90, f.h, auf), math.sin(w) * r * 0.8)
			f.f(C(basis * p) * CFrame.Angles(f.d.X * a + f.w, f.d.Y * a, f.d.Z * a), eins(f.g * (1 - fort) + 0.02), if a > 0 and fort < 0.97 then 0 else 1)
		end
	end

	-- Zeigerspeer: wird von der Himmelsuhr gerissen, geworfen, zurückgespult ------------------------
	local TREFF = lanze(V(0.6, 0.4, FERN), V(-0.06, -0.62, -1))
	local function zeichneSpeer(t: number, z: number)
		local inHand = speerHand * C(0, -0.25 * SL, 0)
		local lage, laenge, tr, flug = inHand, SL, 0, 0
		if t < 6.86 then
			tr = 1
		elseif t < 7.36 then -- saust quer über den Himmel in die Hand
			local x = rampe(t, 6.86, 7.36)
			local von = UHRLAGE * C(0, 0, -0.03 * UR) * grad(0, 0, -60)
			local e = x * x * (1.6 - 0.6 * x)
			local p = von.Position:Lerp(inHand.Position, e) + basis:VectorToWorldSpace(V(-26, 30, 0)) * math.sin(math.pi * e)
			lage = C(p) * (von.Rotation:Lerp(inHand.Rotation, e)) * grad(0, 0, 720 * (1 - e))
			laenge = mix(0.58 * UR, SL, e)
			flug = 1
		elseif t < 12.25 and z > 8.80 then
			local x = rampe(z, 8.80, WURF)
			local ende = basis * TREFF
			ende = ende * C(0, -SL, 0) -- die Spitze steckt im Ziel
			local los = speerHand * C(0, -0.25 * SL, 0)
			lage = C(los.Position:Lerp(ende.Position, x)) * ende.Rotation * CFrame.Angles(0, z * 20, 0)
			flug = if x < 1 then 1 else 0
			if z > WURF then
				lage *= CFrame.Angles(0.03 * math.sin(z * 90) * math.exp(-(z - WURF) * 14), 0, 0)
			end
		elseif t >= 12.25 then
			tr = rampe(t, 12.27, 12.40)
		end
		local macht = weich(rampe(t, 7.36, 8.4))
		speer(lage, eins(laenge), if tr > 0.02 then 1 else 0, macht)
		local spitze = lage * V(0, laenge * 0.80, 0)
		speerSchein(spitze, 9 + 12 * macht + 14 * flug, if tr < 0.02 then 0.62 - 0.15 * macht else 1, 0)
		local fx = rampe(t, 8.34, 8.72)
		spitzenFunkel(spitze, 22 * math.sin(math.pi * fx) + 0.1, if fx > 0 and fx < 1 then 0 else 1, 60 * fx)
		for i, s in spur do
			local ab = lage * V(math.sin(i * 2) * 0.05 * laenge, laenge * 0.1, math.cos(i * 2) * 0.05 * laenge)
			local dir = if t < 7.4 then (UHRLAGE.Position - ab).Unit else (speerHand.Position - ab).Unit
			strich(s, ab, ab + dir * math.min(46 + i * 14, (speerHand.Position - ab).Magnitude + (if t < 7.4 then 90 else 0)), 0.5 + i * 0.12, if flug > 0 then 0.3 else 1)
		end

		-- zwölf Zeiger, zwölf Einschläge
		for i, k in zwoelf do
			local a = t - k.t0
			local kommt = raus(rampe(a, 0, 0.12))
			local fall = rampe(t, SCHLAG - 0.09, SCHLAG)
			local fort = rampe(t, BRUCH - 0.02, BRUCH + 0.02)
			local aussen = V(math.sin(k.w), 0, -math.cos(k.w))
			local fuss = V(0, 0.2, FERN) + aussen * 4
			local kopfOrt = V(0, 0, FERN) + aussen * mix(37, 30, fall) + V(0, mix(50, 34, fall), 0)
			local r = (fuss - kopfOrt).Unit
			local L = 40
			local spitzeOrt = (kopfOrt + r * (L * 0.62)):Lerp(fuss, fall * fall)
			local cf = basis * lanze(spitzeOrt, r) * C(0, -L, 0)
			local an = a > 0 and fort < 1
			k.f(cf * C(0, -14 * (1 - kommt), 0), eins(L * (0.4 + 0.6 * kommt)), if an then 0 else 1, 1)
			local boden = basis * C(V(0, 0.35, FERN) + aussen * 25) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, math.pi + k.w)
			k.n(boden, V(7, 7, 2) * (1.6 - 0.6 * kommt), if an then 0 else 1)
			k.s(boden.Position + V(0, 1, 0), 15, if an then 0.8 - 0.4 * math.exp(-a * 9) else 1, 0)
			local x = rampe(a, 0, 0.16)
			k.fk(cf * V(0, L * 0.9, 0), 17 * math.sin(math.pi * x) + 0.1, if x > 0 and x < 1 then 0 else 1, 50 * x)
			strich(k.sp, basis * spitzeOrt, basis * (spitzeOrt - r * (70 * math.max(fall, 0.02))), 0.9, if fall > 0 and t < SCHLAG + 0.08 then 0.2 else 1)
		end
	end

	-- Explosion bei ihrer eigenen Zeit s, g = Stärke
	local function zeichneExplosion(s: number, g: number, licht: number)
		local da = s > 0 and s < 1.75
		local auf = raus(rampe(s, 0, 0.30))
		local ab = 1 - weich(rampe(s, 0.5, 1.3)) -- erst beim letzten Schlag kommt sie so weit
		local stufe = 0
		for i = 1, #ball do
			if da and s >= STUFEN[i][1] and s < STUFEN[i + 1][1] then
				stufe = i
			end
		end
		for i, flaechen in ball do -- zwischen zwei Stufen wächst das Modell stufenlos weiter
			local a, b = STUFEN[i], STUFEN[i + 1]
			local gr = 25 * g ^ 0.8 * (1 + (b[2] / a[2] - 1) * rampe(s, a[1], b[1]))
			for _, f in flaechen do
				f(basis * C(0, zielHoehe - 0.3, FERN), eins(gr), if i == stufe then rampe(s, 1.05, 1.7) else 1)
			end
		end
		for i, b in brocken do
			local p = V(0, zielHoehe, FERN) + b.o * g + b.v * (g ^ 0.5 * 0.62 * raus(rampe(s, 0, 0.7))) + V(0, -46 * s * s, 0)
			local lebt = da and p.Y > -30 and (p.Y > 0.4 or V(p.X - PM.X, 0, p.Z - PM.Z).Magnitude > PR)
			b.f(C(basis * p) * CFrame.Angles(b.d.X * s * 1.2 + i, b.d.Y * s * 1.2, i), eins(b.g * g), if lebt then 0 else 1)
		end
		for _, q in qualm do -- Staubring rollt über den Boden nach außen
			local e = raus(rampe(s, 0, 0.9))
			local gr = q.g * g ^ 0.6 * raus(rampe(s, 0, 0.35)) * (1 - 0.95 * weich(rampe(s, 0.7, 1.5)))
			local lage = basis * C(V(0, zielHoehe - 0.4, FERN) + q.v * (e * 0.56 * g ^ 0.5 + 0.1))
			gr *= rampe((lage.Position - cam.CFrame.Position).Magnitude, 10, 32) -- nichts Großes direkt vor der Linse
			local tr = if da and gr > 0.4 then 0 else 1
			q.hell(lage, eins(gr), tr)
			q.mittel(lage, eins(gr), tr)
			q.dunkel(lage, eins(gr), tr)
		end
		for _, r in strahl do
			local a = r.r * (r.v * raus(rampe(s, 0, 0.5)) * 0.42 * g ^ 0.6 + 3)
			local mitte = V(0, zielHoehe + 2, FERN)
			strich(r.f, basis * (mitte + a), basis * (mitte + a + r.r * (r.l * (0.3 + auf) * g ^ 0.5)), r.g * g * ab + 0.02, if da and ab > 0.05 and (basis * (mitte + a) - cam.CFrame.Position).Magnitude > 20 then 0 else 1)
		end
		for i, r in glut do
			local p = V(0, zielHoehe + 1, FERN) + r.r * (r.v * raus(rampe(s, 0, 0.9)) * 0.55 * g ^ 0.5) + V(0, -14 * s * s, 0)
			r.f(C(basis * p) * CFrame.Angles(0, 0, i + s * 5), eins(r.g * 1.3 * g ^ 0.5 * (1 - rampe(s, 0.6, 1.7)) + 0.02), if da and p.Y > 0 and (basis * p - cam.CFrame.Position).Magnitude > 13 then 0 else 1)
		end
		local m = ziel + V(0, 3, 0)
		E.kern(C(m), eins(9 * g * auf * ab + 0.05), if da and s < 0.09 then 0 else 1)
		E.huelle(C(m), eins(13 * g * auf * ab + 0.05), if da and s < 0.09 then 0.55 else 1)
		local dx = raus(rampe(s, 0, 0.3))
		E.druck(C(ziel), V(1, 0.8, 1) * (34 * g * dx + 0.05), if da and s < 0.7 then 0.86 + 0.14 * rampe(s, 0.12, 0.3) else 1)
		E.s1(m, 74 * g * auf * (0.4 + 0.6 * ab) + 0.1, if da then 1 - 0.40 * licht * ab else 1, 0)
		E.s2(m, 92 * g * auf + 0.1, if da then 1 - 0.40 * licht * ab else 1, s * 20)
		E.ring1(C(ziel + V(0, 0.5, 0)), 92 * g * dx + 0.2, if da then 0.1 + 0.9 * rampe(s, 0.25, 0.8) else 1)
		E.ring2(C(ziel + V(0, 0.7, 0)), 60 * g * dx + 0.2, if da then 0.3 + 0.7 * rampe(s, 0.25, 0.8) else 1)
		E.riss(C(ziel + V(0, 0.28, 0)), 74 * g * raus(rampe(s, 0, 0.12)) + 0.2, if da then 0.05 + 0.6 * rampe(s, 0.6, 1.7) else 1)
		E.boden(C(ziel + V(0, 0.4, 0)), 110 * g * auf + 0.2, if da then 1 - 0.55 * ab else 1)
	end

	local function zeichne(t: number)
		local z = uhrwerk(t)
		local welt = weltzeit(t, z)
		local nach, scherbe = t - SCHLAG, t - BRUCH
		local s = if nach >= 0 then nach else (if t > WURF and z < 12 then z - WURF else -1)
		local rueck = (t > 10.35 and t < 10.95) or (t > 11.90 and t < 12.24)
		if eigene and cc then
			local hoch = cam.ViewportSize.X < cam.ViewportSize.Y
			local lage, fov = kamera(t, z, hoch)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < 1.5 or t > SCHLAG)
		end
		zeichneBuehne(t, z, welt)
		zeichneGott(t, z)
		zeichneSpeer(t, z)
		zeichneExplosion(s, if nach >= 0 then 1.75 else 1, if nach >= 0 then 0.55 else 0.75)

		-- Gegner: fliegen, bleiben in der Luft stehen, fliegen zurück
		for _, k in kopien do
			local da = t > 6.4 and t < SCHLAG and k.wurzel.Parent ~= nil
			local mitte = k.wurzel.CFrame
			local flach = (mitte.Position - ziel) * V(1, 0, 1) + V(0.2, 0, -0.1)
			local e = raus(rampe(s, 0, 0.45)) * (if s > 0 then 1 else 0)
			local neuCF = C(mitte.Position + flach.Unit * (19 * e) + V(0, (13 + 6 * (k.n % 3)) * e, 0)) * CFrame.Angles((1.6 + 0.5 * k.n) * e, k.n * 1.3 * e, (if k.n % 2 == 0 then 1.4 else -1.2) * e) * mitte.Rotation
			local mal = neuCF * mitte:Inverse()
			for _, p in k.teile do
				p[2].Transparency = if da and p[1].Parent then p[1].Transparency else 1
				if da then
					p[2].CFrame = mal * p[1].CFrame
				end
			end
		end

		posiere(gelenke, t)
		-- Taschenuhr in der rechten Hand
		local arm = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
		local faust = basis * C(1.5, 2, 0)
		if arm and arm:IsA("BasePart") then
			faust = arm.CFrame * C(0, if arm.Name == "Right Arm" then -1 else -0.2, 0)
		end
		local US = 0.56
		local zeigt = rampe(t, 0.8, 1.6) * (1 - rampe(t, 16.0, 16.5)) -- vorher hängt sie an der Kette
		local lese = weich(rampe(t, 1.2, 1.8)) * (1 - weich(rampe(t, 2.95, 3.3))) + weich(rampe(t, 14.5, 14.9)) * (1 - weich(rampe(t, 16.0, 16.5)))
		local haengen = C(faust.Position + V(0, -0.75, 0)) * basis.Rotation * grad(0, 180, 6 * math.sin(welt * 3))
		local lesen = C(faust.Position) * basis.Rotation * C(-0.28, 0.50, -0.20) * grad(0, 180, 0) * grad(32, 0, 0) -- das Blatt zeigt zum Gesicht
		local tragen = C(faust.Position + faust:VectorToWorldSpace(V(0, -0.42, 0))) * basis.Rotation * grad(0, 0, 8 * math.sin(t * 2))
		local lage = haengen:Lerp(tragen, zeigt):Lerp(lesen, lese)
		local auf = 1 - weich(rampe(t, ZU - 0.09, ZU))
		if t < 1.9 then
			auf = raus(rampe(t, 1.55, 1.85))
		end
		uhr[1](lage, eins(US), 0)
		uhr[2](lage * C(0, -0.94 * US, -0.17 * US) * grad(-128 * auf, 0, 0), eins(US), 0)
		local blatt = lage * C(0, 0, -0.168 * US)
		uhr[3](blatt, V(0.86, 0.86, 0.5) * US, 0)
		local tick = math.floor(welt / 0.5) + raus(rampe(welt % 0.5, 0, 0.07))
		uhr[4](blatt * C(0, 0, -0.05) * grad(0, 0, 300), V(0.42, 0.42, 0.5) * US, if auf > 0.4 then 0 else 1)
		uhr[5](blatt * C(0, 0, -0.065) * grad(0, 0, 30 * tick - 150), V(0.62, 0.62, 0.5) * US, if auf > 0.4 then 0 else 1)
		uhr[6](lage * C(0, 1.42 * US, 0) * lage.Rotation:Inverse() * basis.Rotation * grad(0, 0, 14 * math.sin(t * 2.4)), V(0.42, 0.42, 0.42) * US, 0)
		uhrBlatt(blatt * C(0, 0, -0.03) * grad(-90, 0, 0) * grad(0, 180, 0), 1.66 * US, if auf > 0.4 then 0 else 1)
		local kl = rampe(t, KLICK, KLICK + 0.35)
		local kz = rampe(t, ZU, ZU + 0.3)
		uhrFunkel(blatt * V(0, 0.9 * US, -0.3), (if t < 10 then 0.7 * math.sin(math.pi * kl) else 3.2 * math.sin(math.pi * kz)) + 0.06, if (kl > 0 and kl < 1) or (kz > 0 and kz < 1) then 0 else 1, 50 * (kl + kz))
		local leuchtet = rampe(t, KLICK, KLICK + 0.1) * (1 - rampe(t, SCHLAG, SCHLAG + 0.6))
		uhrSchein(blatt * V(0, 0, -0.3), 2.2 + 0.3 * math.sin(t * 9), if leuchtet > 0.05 then 0.72 else 1, 0)

		-- Klick: eine Welle hält die ganze Welt an
		local kw = rampe(t, KLICK, KLICK + 0.75)
		local an = kw > 0 and kw < 1
		stopKugel(C(blatt.Position), eins(210 * rein(kw) + 0.05), if an then 0.86 + 0.14 * kw else 1)
		stopKugel2(C(blatt.Position), eins(150 * rein(kw) + 0.05), if an then 0.9 + 0.1 * kw else 1)
		for i, r in stopRinge do
			local x = rampe(t, KLICK + i * 0.05, KLICK + 0.75 + i * 0.08)
			r(basis * C(0, 0.3 + i * 0.05, 0), 260 * x ^ 1.5 + 0.2, if x > 0 and x < 1 then 0.1 + 0.9 * x else 1)
		end
		local bk = raus(rampe(t, KLICK, KLICK + 0.5)) * (1 - weich(rampe(t, SCHLAG + 0.3, SCHLAG + 1)))
		fussUhr(basis * C(0, 0.22, 0) * CFrame.Angles(0, -z * 0.5, 0), 24 * bk + 0.2, if bk > 0.02 then 0.12 else 1)
		fussSchein(basis * C(0, 0.26, 0), 34 * bk + 0.2, if bk > 0.02 then 0.5 else 1)
		local zk = raus(rampe(t, 7.9, 8.5)) * (1 - rampe(t, BRUCH, BRUCH + 0.4))
		zielUhr(C(ziel + V(0, 0.24, 0)) * basis.Rotation * CFrame.Angles(0, -(z - 8) * 1.5 * (if t < 12.25 then 1 else 0), 0), 66 * zk + 0.2, if zk > 0.02 then 0.15 else 1)
		zielSchein(C(ziel + V(0, 0.2, 0)), 90 * zk + 0.2, if zk > 0.02 then 0.62 else 1)

		-- letzter Schlag: Lichtsäulen und Wellen
		for i, l in saeulen do
			local x = raus(rampe(nach, 0.02, 0.2)) * (1 - weich(rampe(nach, 0.5, 1.3)))
			local w = i / 12 * 2 * math.pi
			local r = if i == 13 then 0 else 15
			local fuss = ziel + V(math.cos(w) * r, 0, math.sin(w) * r)
			strich(l, fuss - V(0, 14, 0), fuss + V(math.cos(w) * r * 1.6, 190, math.sin(w) * r * 1.6) * math.max(x, 0.02), (if i == 13 then 6 else 2.4) * x + 0.02, if x > 0.02 then 0 else 1)
		end
		for i, w in wellen do
			local x = rampe(t, w.t0, w.t0 + w.d)
			w.f(C(ziel + V(0, 0.9 + i * 0.1, 0)), w.g * raus(x) + 0.2, if x > 0 and x < 1 then 0.45 + 0.55 * x else 1)
		end

		-- Die Wirklichkeit bekommt Sprünge und zerspringt
		local kam = cam.CFrame
		local halb = math.tan(math.rad(cam.FieldOfView / 2)) * 9
		local breit = halb * math.max(cam.ViewportSize.X / cam.ViewportSize.Y, 0.6)
		local rx = 0.35 * raus(rampe(nach, 0.05, 0.08)) + 0.3 * raus(rampe(nach, 0.16, 0.19)) + 0.35 * raus(rampe(nach, 0.27, 0.30)) -- drei Rucke
		local rAn = rx > 0 and scherbe < 0
		local gross = math.max(breit, halb) * 2.7
		rissBild(kam * V(0.12 * breit, 0.05 * halb, -9), gross * (0.12 + 0.88 * rx), if rAn then 0.1 else 1, 12)
		rissSchein(kam * V(0.15 * breit, 0.03 * halb, -9.05), gross * (0.125 + 0.885 * rx), if rAn then 0.5 else 1, 12.6)
		for i, b in scherben do
			local e = raus(rampe(scherbe, 0, 1.5))
			local p = V(b.x * breit * 1.25 * (1 + 2.6 * e * b.v), b.y * halb * 1.35 * (1 + 2.2 * e * b.v) - 5 * scherbe * scherbe, -9 - 16 * e * b.v)
			b.f(kam * C(p) * CFrame.Angles(b.d.X * e, b.d.Y * e, i + b.d.Z * e), V(b.g, b.g, 1.2) * (halb * 0.235), if scherbe >= 0 and scherbe < 1.4 then 0.12 + 0.88 * rampe(scherbe, 0.7, 1.4) else 1)
		end
		for _, q in sand do
			local a = t - q.t0
			local x = raus(rampe(a, 0, 2.2))
			local p = q.o + q.v * (x * 1.8) + V(math.sin(a * 2.2 + q.p) * 2.5, 0, math.cos(a * 1.8 + q.p) * 2)
			local nah = (basis * p - cam.CFrame.Position).Magnitude
			q.f(C(basis * p) * CFrame.Angles(0, 0, a * 3 + q.p), eins(q.g * math.min(a * 8, 1) * (1 - rampe(a, 0.9, 2.2)) * math.clamp(nah / 30, 0.2, 1.4) + 0.05), if a > 0 and a < 2.2 and nah > 14 then 0 else 1)
		end

		if eigene and cc then
			local tag = scherbe >= 0
			Lighting.ColorShift_Top = if tag then RGB(70, 40, 6) else RGB(10, 26, 48)
			Lighting.Brightness = if tag then 2.1 else 2.0
			Lighting.Ambient = if tag then RGB(112, 98, 104) else RGB(74, 90, 140)
			Lighting.OutdoorAmbient = if tag then RGB(140, 122, 124) else RGB(98, 116, 172)
			local hell, kontrast, satt = -0.01, 0.20, 0.14
			local ton = Color3.new(1, 1, 1)
			-- die Welt verliert ihre Farbe, wenn die Zeit steht
			local still = rampe(t, KLICK + 0.05, KLICK + 0.35) * (1 - 0.72 * weich(rampe(t, 3.2, 4.4))) * (if t < 8.9 then 1 else 0)
			satt -= 0.95 * still
			ton = ton:Lerp(RGB(200, 226, 255), still)
			for _, b in { { KLICK, 0.22, 9 }, { 5.45, 0.14, 7 }, { 7.36, 0.20, 8 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			if z < 12 and z >= WURF and not rueck then
				local a = z - WURF
				if a < 0.018 then
					hell, kontrast, satt = 0.8, 0, -1
				elseif a < 0.065 then -- zwei Farben
					hell, kontrast, satt, ton = 0.06, 3.2, -1, RGB(120, 226, 255)
				else
					hell += 0.16 * math.exp(-(a - 0.065) * 24)
				end
			end
			if rueck then -- Zurückspulen: kühl und ausgewaschen, mit Flackern
				satt -= 0.5
				kontrast += 0.12
				hell += 0.03 * math.sin(t * 120)
				ton = RGB(178, 222, 255)
			end
			if t > 12.25 and nach < 0 then
				satt -= 0.25 * rampe(t, 12.3, 12.8)
			end
			if nach >= 0 and nach < 0.02 then
				hell, kontrast, satt = 0.85, 0, -1
			elseif nach >= 0.02 and nach < 0.07 then
				hell, kontrast, satt, ton = 0.05, 3.2, -1, RGB(255, 206, 110)
			elseif nach >= 0.07 and scherbe < 0 then
				hell += 0.20 * math.exp(-(nach - 0.07) * 10)
			end
			if scherbe >= 0 then
				hell += 0.75 * math.exp(-scherbe * 9)
				satt += 0.04
			end
			cc.Brightness = hell
			cc.Contrast = kontrast
			cc.Saturation = satt
			cc.TintColor = ton
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			local bh = (if hochkant then 0 else 0.08) * weich(rampe(t, 0, 0.5)) * (1 - weich(rampe(t, DAUER - 0.6, DAUER - 0.1)))
			if oben and unten then
				oben.Size = UDim2.fromScale(1, bh)
				unten.Size = UDim2.fromScale(1, bh)
			end
		end
	end

	local start = os.clock()
	local name = "Zeitbrecher" .. tostring(start)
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
			Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top = tagHell, tagAmbient, tagAussen, tagTon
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
			warn("Zeitbrecher:", fehler)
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
		warn("Zeitbrecher konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (Y) und Knopf auf dem Handy
ContextActionService:BindAction("Zeitbrecher", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.ButtonB)
ContextActionService:SetTitle("Zeitbrecher", "Zeit")
