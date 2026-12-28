--!strict
-- Kosmosfaust (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
-- Koordinaten: Figur steht bei (0,0,0) und schaut nach -Z.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local AssetService = game:GetService("AssetService")
local StarterGui = game:GetService("StarterGui")
local ContextActionService = game:GetService("ContextActionService")

local ordner = script.Parent :: Instance
local CFG = require(ordner:WaitForChild("Einstellungen") :: ModuleScript) :: any
local remote = ordner:WaitForChild("Ausloesen") :: RemoteEvent
local ich = Players.LocalPlayer

local V, C, RGB = Vector3.new, CFrame.new, Color3.fromRGB
local TREFFER: number, DAUER: number, AUFPRALL: number = CFG.EINSCHLAG, CFG.DAUER, CFG.AUFPRALL

local ROT = RGB(255, 34, 48) -- äußerer Glut-Rand
local HEISS = RGB(255, 214, 200) -- innerer, weißglühender Rand
local GLUT = RGB(214, 14, 40) -- Adern
local GOLD = RGB(255, 178, 70)
local VIOLETT = RGB(120, 60, 255)
local WEISS = RGB(255, 246, 240)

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

type Netz = { v: { Vector3 }, n: { Vector3 }, uv: { Vector2 }, t: { number } }
type Vorlage = { p: BasePart, mitte: Vector3, s: Vector3 }
type Bild = { bild: EditableImage, inhalt: Content, puffer: buffer, b: number, h: number }

local netze: { [string]: Netz } = {}
local bilder: { [string]: Bild } = {}
local vorlagen: { [string]: Vorlage } = {}

local function ladeNetz(d: any): Netz
	local roh = entpacke(d.d)
	local n: number, m: number = d.n, d.t
	local netz: Netz = {
		v = table.create(n) :: { Vector3 }, n = table.create(n) :: { Vector3 },
		uv = table.create(n) :: { Vector2 }, t = table.create(m * 3) :: { number },
	}
	local function zahl(o: number, lo: number, hi: number): number
		return lo + buffer.readu16(roh, o) / 65535 * (hi - lo)
	end
	for i = 0, n - 1 do
		netz.v[i + 1] = V(zahl(i * 6, d.lo[1], d.hi[1]), zahl(i * 6 + 2, d.lo[2], d.hi[2]), zahl(i * 6 + 4, d.lo[3], d.hi[3]))
		netz.uv[i + 1] = Vector2.new(zahl(n * 6 + i * 4, d.ul[1], d.uh[1]), zahl(n * 6 + i * 4 + 2, d.ul[2], d.uh[2]))
		netz.n[i + 1] = V(0, 0, 0)
	end
	for i = 0, m * 3 - 1 do
		netz.t[i + 1] = buffer.readu16(roh, n * 10 + i * 2) + 1
	end
	for i = 1, m * 3, 3 do
		local a, b, c = netz.t[i], netz.t[i + 1], netz.t[i + 2]
		local k = (netz.v[b] - netz.v[a]):Cross(netz.v[c] - netz.v[a])
		netz.n[a] += k
		netz.n[b] += k
		netz.n[c] += k
	end
	for i, k in netz.n do
		netz.n[i] = if k.Magnitude > 1e-9 then k.Unit else V(0, 1, 0)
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
		local q = v + d.n[i] * rand
		punkte[i] = q
		lo = V(math.min(lo.X, q.X), math.min(lo.Y, q.Y), math.min(lo.Z, q.Z))
		hi = V(math.max(hi.X, q.X), math.max(hi.Y, q.Y), math.max(hi.Z, q.Z))
	end
	local mitte = (lo + hi) / 2
	local vi, ni, ui = {}, {}, {}
	for i, q in punkte do
		vi[i] = em:AddVertex(q - mitte)
		ni[i] = em:AddNormal(d.n[i])
		ui[i] = em:AddUV(d.uv[i])
	end
	for i = 1, #d.t, 3 do
		local a, b, c = d.t[i], d.t[i + 1], d.t[i + 2]
		if rand > 0 then
			b, c = c, b
		end
		local f = em:AddTriangle(vi[a], vi[b], vi[c])
		em:SetFaceNormals(f, { ni[a], ni[b], ni[c] })
		em:SetFaceUVs(f, { ui[a], ui[b], ui[c] })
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

-- Textur senkrecht weiterschieben (die Schlieren fließen)
local function fliesse(name: string, anteil: number)
	local b = bilder[name]
	local z = math.floor(anteil % 1 * b.h)
	local zeile = b.b * 4
	if z == 0 then
		b.bild:WritePixelsBuffer(Vector2.zero, Vector2.new(b.b, b.h), b.puffer)
		return
	end
	local oben, unten = buffer.create(z * zeile), buffer.create((b.h - z) * zeile)
	buffer.copy(oben, 0, b.puffer, (b.h - z) * zeile, z * zeile)
	buffer.copy(unten, 0, b.puffer, 0, (b.h - z) * zeile)
	b.bild:WritePixelsBuffer(Vector2.zero, Vector2.new(b.b, z), oben)
	b.bild:WritePixelsBuffer(Vector2.new(0, z), Vector2.new(b.b, b.h - z), unten)
end

-- Alle Formen: {Name, Rand innen, Rand außen}
local FORMEN: { { any } } = {
	{ "glied1", 0.035, 0.1 }, { "glied2", 0.035, 0.1 }, { "glied3", 0.035, 0.1 }, { "palme", 0.035, 0.1 }, { "arm", 0.04, 0.11 },
	{ "dorn", 0.02, 0.06 }, { "fels", 0.03, 0.1 }, { "kugel", 0.03, 0.085 }, { "scheibe", 0.018, 0.045 },
	{ "stern", 0.07, 0.2 }, { "sichel", 0.012, 0.035 }, { "krone", 0.006, 0.016 }, { "saeule", 0.02, 0.06 },
}
local RAND: { [string]: { number } } = {}
for _, f in FORMEN do
	RAND[f[1]] = { f[2], f[3] }
end

local zustand = "laedt"
local function ladeAlles()
	local anzahl = 0
	for _, m in (ordner:WaitForChild("Daten") :: Instance):GetChildren() do
		if m:IsA("ModuleScript") then
			for name, d in (require(m) :: any) do
				if d.art == "netz" then
					netze[name] = ladeNetz(d)
				else
					bilder[name] = ladeBild(d)
				end
				anzahl += 1
				task.wait() -- Spiel ruckelt beim Laden nicht
			end
		end
	end
	for name in netze do
		vorlage(name, 0)
		task.wait()
		if RAND[name] then
			vorlage(name, RAND[name][1])
			task.wait()
			vorlage(name, RAND[name][2])
			task.wait()
		end
	end
end

-- Eine Figur aus Körper, Adern und zwei Glut-Hüllen
type Form = (cf: CFrame, s: Vector3, tr: number, hitze: number?) -> ()
local function form(name: string, textur: string?, farbe: Color3?, ohneRand: boolean?): Form
	local teile: { { any } } = {}
	local function dazu(v: Vorlage, f: Color3, art: string): MeshPart
		local p = v.p:Clone() :: MeshPart
		p.Color = f
		p.Material = if art == "koerper" and textur then GLATT else NEON
		p.Parent = buehne
		table.insert(teile, { p, v.mitte, v.s, art })
		return p
	end
	local koerper = dazu(vorlage(name, 0), if textur then Color3.new(1, 1, 1) else (farbe or WEISS), "koerper")
	if textur then
		koerper.TextureContent = bilder[textur].inhalt
		koerper.CastShadow = true
	end
	if netze[name .. "_glut"] then
		dazu(vorlage(name .. "_glut", 0), GLUT, "adern")
	end
	if RAND[name] and not ohneRand then
		dazu(vorlage(name, RAND[name][1]), HEISS, "innen")
		dazu(vorlage(name, RAND[name][2]), farbe or ROT, "aussen")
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
			p.Transparency = if t[4] == "aussen" then (if tr > 0.02 then 1 else 0.45) elseif t[4] == "innen" and tr > 0.02 then 1 else tr
			if t[4] == "adern" and h ~= alteHitze then
				p.Color = if h < 0.5 then GLUT:Lerp(GOLD, h * 2) else GOLD:Lerp(WEISS, h * 2 - 1)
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

-- Bild, das immer zur Kamera schaut (Rauch, Flammen, Schein, Galaxie)
type Sprite = (pos: Vector3, groesse: number, tr: number, dreh: number, hoehe: number?) -> ()
local function sprite(bildName: string, farbe: Color3, hell: number): Sprite
	local anker = teil(BLOCK, V(0.05, 0.05, 0.05), WEISS)
	local bg = Instance.new("BillboardGui")
	bg.Adornee = anker
	bg.LightInfluence = 0
	bg.Brightness = hell
	bg.MaxDistance = 0
	bg.Enabled = false
	bg.Parent = anker
	local bild = Instance.new("ImageLabel")
	bild.BackgroundTransparency = 1
	bild.Size = UDim2.fromScale(1, 1)
	bild.ImageContent = bilder[bildName].inhalt
	bild.ImageColor3 = farbe
	bild.Parent = bg
	return function(pos: Vector3, groesse: number, tr: number, dreh: number, hoehe: number?)
		local an = tr < 0.99 and groesse > 0.05
		bg.Enabled = an
		if an then
			anker.CFrame = C(pos)
			bg.Size = UDim2.fromScale(groesse, hoehe or groesse)
			bild.ImageTransparency = tr
			bild.Rotation = dreh
		end
	end
end

-- Lichtfleck, der flach auf dem Boden liegt
local function bodenbild(bildName: string, farbe: Color3, hell: number): (CFrame, number, number) -> ()
	local platte = teil(BLOCK, V(1, 0.05, 1), farbe)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.LightInfluence = 0
	sg.Brightness = hell
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(256, 256)
	sg.Enabled = false
	sg.Parent = platte
	local bild = Instance.new("ImageLabel")
	bild.BackgroundTransparency = 1
	bild.Size = UDim2.fromScale(1, 1)
	bild.ImageContent = bilder[bildName].inhalt
	bild.ImageColor3 = farbe
	bild.Parent = sg
	return function(cf: CFrame, groesse: number, tr: number)
		local an = tr < 0.99 and groesse > 0.1
		sg.Enabled = an
		if an then
			platte.CFrame = cf
			platte.Size = V(groesse, 0.05, groesse)
			bild.ImageTransparency = tr
		end
	end
end

-- Blitz: zackige Linie, die 18-mal pro Sekunde neu springt
local function blitzlinie(glieder: number): (Vector3, Vector3, number, number, number, number) -> ()
	local rot: { Form }, weiss: { Form } = {}, {}
	for i = 1, glieder do
		rot[i], weiss[i] = form("linse", nil, ROT), form("linse", nil, HEISS)
	end
	return function(a: Vector3, b: Vector3, zacken: number, dicke: number, tr: number, t: number)
		local takt = math.floor(t * 18)
		local vor = a
		for i = 1, glieder do
			local x = i / glieder
			local s = takt * 12.9 + i * 78.2 + glieder
			local aus = V(math.sin(s * 1.3), math.sin(s * 2.1 + 1), math.sin(s * 3.7 + 2)) * zacken * math.sin(math.pi * x)
			local p = a:Lerp(b, x) + aus
			local d = (p - vor) * 0.14
			local da = if tr >= 1 or math.sin(takt * 7.7 + glieder * 3) < -0.55 then 1 else 0
			strich(weiss[i], vor - d, p + d, dicke, da)
			strich(rot[i], vor - d * 1.5, p + d * 1.5, dicke * 2.6, if da == 1 then 1 else 0.5)
			vor = p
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
	kopf = { 0, 0, 0 }, re = { 0, 0, 0 }, le = { 0, 0, 0 }, tief = { 0 }, vor = { 0 },
}
local function pose(werte: Pose): Pose
	local p = table.clone(STEHEN)
	for k, v in werte do
		p[k] = v
	end
	return p
end
local SAMMELN = pose({ root = { -16, -38, 0 }, ra = { -48, 0, 22 }, la = { 74, 0, 26 }, rb = { -30, 0, 12 }, lb = { 38, 0, -12 }, kopf = { 6, 34, 0 }, re = { 95, 0, 0 }, le = { 40, 0, 0 }, tief = { 0.45 } })
-- ab hier schwebt die Figur (tief < 0)
local HEBEN = pose({ root = { 12, 0, 0 }, ra = { 172, 0, 10 }, la = { -26, 0, -38 }, rb = { -26, 0, 6 }, lb = { 8, 0, -6 }, kopf = { 24, 0, 0 }, tief = { -1.6 } })
local GREIF_L = pose({ root = { 8, 46, 8 }, ra = { 138, 0, -44 }, la = { -34, 0, -44 }, rb = { -30, 0, 8 }, lb = { 14, 0, -12 }, kopf = { 16, 16, 0 }, tief = { -1.7 } })
local GREIF_R = pose({ root = { 8, -46, -8 }, ra = { 138, 0, 56 }, la = { -34, 0, -40 }, rb = { 14, 0, 12 }, lb = { -30, 0, -8 }, kopf = { 16, -18, 0 }, tief = { -1.7 } })
local DRUECKEN = pose({ root = { -20, 0, 0 }, ra = { 100, 0, -20 }, la = { 100, 0, 20 }, rb = { -34, 0, 14 }, lb = { -12, 0, -14 }, kopf = { -18, 0, 0 }, re = { 70, 0, 0 }, le = { 70, 0, 0 }, tief = { -1.9 } })
local AUSHOLEN = pose({ root = { 4, -78, 0 }, ra = { -78, 0, 36 }, la = { 92, 0, 30 }, rb = { -36, 0, 16 }, lb = { 42, 0, -12 }, kopf = { 4, 70, 0 }, re = { 110, 0, 0 }, le = { 15, 0, 0 }, tief = { 0.55 }, vor = { -0.8 } })
local SCHLAG = pose({ root = { -30, 62, 0 }, ra = { 104, 0, -46 }, la = { -64, 0, -20 }, rb = { -46, 0, 8 }, lb = { 50, 0, -8 }, kopf = { 16, -56, 0 }, tief = { 0.75 }, vor = { 2.4 } })
local VORNE = pose({ root = { -22, 10, 0 }, ra = { 98, 0, -14 }, la = { -46, 0, -30 }, rb = { -36, 0, 8 }, lb = { 20, 0, -10 }, kopf = { 14, -8, 0 }, tief = { -1.3 }, vor = { 0.8 } })
local POSEN: { { any } } = {
	{ 0, STEHEN }, { 0.7, SAMMELN }, { 1.7, SAMMELN }, { 2.5, HEBEN }, { 3.8, HEBEN },
	{ 4.4, GREIF_L }, { 4.85, GREIF_L }, { 5.22, VORNE }, { 5.4, VORNE },
	{ 6.0, GREIF_R }, { 6.48, GREIF_R }, { 6.82, VORNE }, { 7.0, VORNE },
	{ 7.5, HEBEN }, { 7.98, HEBEN }, { 8.28, VORNE }, { 8.45, VORNE }, { 8.9, HEBEN }, { 9.1, HEBEN },
	{ 9.4, DRUECKEN }, { 10.7, DRUECKEN }, { 11.15, AUSHOLEN }, { 11.78, AUSHOLEN }, { 11.92, SCHLAG },
	{ 14.9, SCHLAG }, { 15.8, STEHEN }, { 99, STEHEN },
}

local function tiefe(a: { any }, b: { any }, x: number): number
	return mix(a[2].tief[1], b[2].tief[1], x)
end
local function posiere(gelenke: { Gelenk }, t: number)
	local i = 1
	while POSEN[i + 1][1] <= t do
		i += 1
	end
	local a, b = POSEN[i], POSEN[i + 1]
	local q = rampe(t, a[1], b[1])
	local x = if b[1] - a[1] < 0.45 then raus(q) else weich(q) -- schnelle Bewegungen schnappen
	local luft = if tiefe(a, b, x) < 0 then math.sin(t * 2.6) * 0.18 else 0
	local zittern = if t > 9.4 and t < 10.5 then math.sin(t * 90) * 2 else 0
	local pa: Pose, pb: Pose = a[2], b[2]
	for _, g in gelenke do
		local wa, wb = pa[g.rolle], pb[g.rolle]
		local dreh = grad(wa[1], wa[2], wa[3]):Lerp(grad(wb[1], wb[2], wb[3]), x)
		if g.rolle == "ra" or g.rolle == "la" then
			dreh *= grad(zittern, 0, 0)
		end
		local pos = g.basis.Position
		if g.rolle == "root" then
			pos += V(0, luft - tiefe(a, b, x), -mix(pa.vor[1], pb.vor[1], x))
		end
		g.setzen(C(pos) * dreh * g.basis.Rotation)
	end
end

-- Die Riesenhand -------------------------------------------------------------
-- Eigene Einheiten: Handgelenk bei 0, Finger nach +Y, Handfläche nach -Z, Daumen bei -X.
local S = 3.2
local LAENGE = { 1.75, 1.25, 1.0 } -- Fingerglieder
local FAUST = { 84, 98, 58 }

-- Mittelpunkt einer gehaltenen Kugel mit Radius r (Handeinheiten), sie liegt an der Handfläche an
local function halt(r: number): Vector3
	return V(0, 3.1, -(0.72 + r)) * S
end

-- Beugt einen Finger Glied für Glied, bis er die gehaltene Kugel berührt
local function anlegen(r: number, x: number): { number }
	local rand = math.sqrt(math.max((r + 0.47) ^ 2 - x * x, 0.05))
	local cy, cz = 3.1, 0.72 + r
	local py, pz, richtung = 3.95, 0, 0
	local winkel = {}
	for k = 1, 3 do
		local bester = 0
		for a = 0, FAUST[k], 3 do
			local w = math.rad(richtung + a)
			local frei = true
			for _, f in { 0.5, 1, if k == 3 then 1.6 else 1 } do
				local l = LAENGE[k] * f
				local y, z = py + math.cos(w) * l - cy, pz + math.sin(w) * l - cz
				if y * y + z * z < (rand - 0.04) ^ 2 then
					frei = false
				end
			end
			if not frei then
				break
			end
			bester = a
		end
		winkel[k] = bester
		richtung += bester
		py += math.cos(math.rad(richtung)) * LAENGE[k]
		pz += math.sin(math.rad(richtung)) * LAENGE[k]
	end
	return winkel
end

local function baueHand()
	local palme, arm = form("palme", "fluss"), form("arm", "fluss")
	local finger, daumen = {}, {}
	for i = 1, 4 do
		finger[i] = { form("glied1", "fluss"), form("glied2", "fluss"), form("glied3", "fluss") }
	end
	for k = 1, 3 do
		daumen[k] = form("glied" .. k, "fluss")
	end
	local OFFEN = { V(-1.7, 0.7, -0.2), V(-3.1, 1.8, -0.6), V(-4.0, 3.0, -1.0), V(-4.5, 4.1, -1.5) }
	local ZU = { V(-1.7, 0.8, -0.4), V(-2.3, 2.0, -1.4), V(-1.7, 2.8, -2.5), V(0.1, 2.9, -2.8) }
	local UM = { V(-0.93, -0.3, 0.2).Unit, V(-0.9, -0.4, -0.35).Unit, V(-0.5, -0.45, -0.85).Unit }

	-- zu: 0 offen, 1 Finger liegen an der Kugel mit Radius r an (r = 0: Faust)
	return function(cf: CFrame, schulter: Vector3, zu: number, zuFinger: { number }, r: number, spreiz: number, hitze: number, weg: number)
		local nr = 0
		-- weg 0..1: die Hand zerreißt in Stücke, die nach oben verglühen
		local function stelle(f: Form, lage: CFrame, s: Vector3)
			nr += 1
			if weg >= 1 then
				f(cf, s, 1)
			elseif weg > 0 then
				local x = math.clamp(weg * 1.5 - (nr * 0.618 % 1) * 0.5, 0, 1)
				local w = nr * 2.4
				local flug = V(math.cos(w) * 10, 6 + nr % 5 * 4, math.sin(w) * 10) * raus(x)
				f(C(flug) * lage * CFrame.Angles(x * math.sin(w) * 2, x * 2, 0), s * math.max((1 - x) ^ 1.5, 0.02), if x >= 1 then 1 else 0, 1)
			else
				f(lage, s, 0, hitze)
			end
		end
		stelle(palme, cf, eins(S))
		-- Der Arm reicht immer vom Handgelenk bis ins Portal
		local gelenkOrt = cf * V(0, 0.3 * S, 0)
		stelle(arm, CFrame.lookAt(gelenkOrt, schulter, cf.UpVector) * grad(90, 0, 0), V(S, (gelenkOrt - schulter).Magnitude / 11.5, S))

		local kugel = math.clamp((r - 0.3) / 0.7, 0, 1)
		for i, f in finger do
			local seite = (i - 2.5) * 1.02
			local gelenk = cf * C(seite * S, 3.95 * S, 0) * grad(0, 0, -(i - 2.5) * 9 * spreiz)
			local an = anlegen(r, seite)
			local z = zuFinger[i]
			for k = 1, 3 do
				local lang = ({ 0.95, 1.08, 1.0, 0.85 })[i]
				gelenk *= grad(-mix(({ -10, 14, 16 })[k], mix(FAUST[k], an[k], kugel), z), 0, 0)
				stelle(f[k], gelenk, V(S, S * lang, S))
				gelenk *= C(0, LAENGE[k] * lang * S, 0)
			end
		end
		local punkte = { OFFEN[1]:Lerp(ZU[1], zu) }
		for k = 1, 3 do
			local dran = halt(r) / S + UM[k] * (r + 0.5)
			punkte[k + 1] = OFFEN[k + 1]:Lerp(ZU[k + 1]:Lerp(dran, kugel), zu)
		end
		for k = 1, 3 do
			local a, b = cf * (punkte[k] * S), cf * (punkte[k + 1] * S)
			-- Glied zeigt nach +Y, Rücken (+Z) weg von der Handfläche
			local lage = CFrame.lookAt(a, b, (cf:VectorToWorldSpace(V(-0.6, 0, -0.8)))) * grad(-90, 0, 0)
			stelle(daumen[k], lage, V(S * 1.1, (b - a).Magnitude / LAENGE[k], S * 1.1))
		end
	end
end

-- Planeten -------------------------------------------------------------------
type Planet = { ort: Vector3, r: number, r0: Vector3, setzen: (CFrame, number, number, number, number) -> () }

local function bauePlanet(r: number, textur: string, rand: Color3, ring: boolean?): (CFrame, number, number, number, number) -> ()
	local koerper = form("kugel", textur, rand)
	local scheibe = if ring then form("scheibe", textur, rand) else nil
	local schein = sprite("schein", rand, 1.5)
	local sonne = textur == "sonne"
	local corona, kranz = if sonne then sprite("strahlen", RGB(255, 190, 90), 3) else nil, if sonne then sprite("schein", RGB(255, 235, 170), 3) else nil
	-- glühende Risse, die beim Zupacken über die Oberfläche laufen
	local risse = {}
	if r > 5 then
		local rng = Random.new(math.floor(r * 100))
		for i = 1, 9 do
			local h = 1 - 2 * (i - 0.5) / 9
			local w = i * 2.4
			local p = V(math.cos(w) * math.sqrt(1 - h * h), h, math.sin(w) * math.sqrt(1 - h * h))
			local lauf = V(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
			for k = 1, 4 do
				local knick = V(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
				lauf = lauf + knick * 0.9
				lauf = (lauf - p * lauf:Dot(p)).Unit
				local q = (p + lauf * rng:NextNumber(0.2, 0.34)).Unit
				table.insert(risse, { f = form("linse", nil, if k <= 2 then HEISS else GOLD, true), a = p, b = q, k = k })
				p = q
			end
		end
	end
	-- bruch 0..1: der Ring zerspringt nach außen, riss 0..1: der Planet bricht auf
	return function(cf: CFrame, k: number, tr: number, bruch: number, riss: number)
		if k < 0.01 then
			tr = 1
		end
		koerper(cf, eins(r * k), tr)
		if scheibe then
			scheibe(cf, V(1 + bruch * 0.7, math.max(1 - bruch, 0.02), 1 + bruch * 0.7) * (r * k), if bruch >= 0.7 then 1 else tr)
		end
		for _, l in risse do
			local x = math.clamp(riss * 5 - l.k + 1, 0, 1)
			local a, b = cf * (l.a * (r * k * 1.005)), cf * (l.a:Lerp(l.b, x).Unit * (r * k * 1.005))
			strich(l.f, a - (b - a) * 0.15, b + (b - a) * 0.15, r * k * (0.07 + 0.09 * riss) * (1.2 - l.k * 0.18), if tr >= 1 or x <= 0 then 1 else 0)
		end
		schein(cf.Position, r * k * 4.6, if tr >= 1 then 1 else 0.35, 0)
		if corona and kranz then
			local w = os.clock() * 12
			local weg = (cf.Position - (workspace.CurrentCamera :: Camera).CFrame.Position).Unit * (r * k * 1.3)
			corona(cf.Position + weg, r * k * 7.5, if tr >= 1 then 1 else 0.1, w)
			kranz(cf.Position + weg, r * k * 3.1, if tr >= 1 then 1 else 0.25, 0)
		end
	end
end

-- Ablauf der Hand --------------------------------------------------------------
local PORTAL = V(0, 31, 38) -- Mitte des Galaxie-Portals hinter der Figur
local MITTE = V(0, 29, -10) -- hier rammt sie die Planeten zusammen
local P1, P2, P3 = V(-28, 32, -4), V(28, 30, -4), V(0, 53, -4)
local R1, R2, R3 = 5.6, 5.4, 6.0
local O1, O2, O3 = V(-5.4, -3.1, 0), V(5.4, -3.1, 0), V(0, 6.2, 0) -- Plätze im Klumpen
local KLUMPEN = 10.4 -- Radius des ganzen Klumpens
local GRIFFE, RAMMEN = { 4.62, 6.27, 7.8 }, { 5.25, 6.85, 8.3 }
local PACKEN, LOCH, KNALL = 9.35, 9.95, 10.55
local VOR = V(0, 9, 13) -- Anflug von hinten oben

-- 1 = voller Klumpen, wird beim Zerquetschen kleiner
local function pressung(t: number): number
	return 1 - 0.68 * rein(rampe(t, PACKEN + 0.05, LOCH))
end
local HOCH = V(3, 24, 26) -- Faust ausgeholt über der Figur

-- {t, Haltepunkt, zu, Kugelradius, Spreizung, Art der Bewegung dorthin}
local HAND: { { any } } = {
	{ 2.2, PORTAL + V(0, 0, 14), 0.8, 1, 0, weich },
	{ 3.0, V(0, 30, 6), 0, 1.7, 1.3, raus },
	{ 3.75, V(0, 31, 9), 0.12, 1.7, 1, weich },
	{ 4.3, P1 + VOR, 0, R1 / S, 1.3, weich },
	{ 4.5, P1, 0.2, R1 / S, 1.1, weich },
	{ GRIFFE[1], P1, 1, R1 / S, 0.5, raus },
	{ 4.85, P1 + V(-1.5, 2, -1.5), 1, R1 / S, 0.5, weich },
	{ RAMMEN[1], MITTE + O1, 1, R1 / S, 0.5, rein },
	{ 5.32, MITTE + O1, 1, R1 / S, 0.5, weich },
	{ 5.55, MITTE + O1 + VOR, 0, R1 / S, 1.2, weich },
	{ 5.95, P2 + VOR, 0, R2 / S, 1.3, weich },
	{ 6.15, P2, 0.2, R2 / S, 1.1, weich },
	{ GRIFFE[2], P2, 1, R2 / S, 0.5, raus },
	{ 6.48, P2 + V(1.5, 2, -1.5), 1, R2 / S, 0.5, weich },
	{ RAMMEN[2], MITTE + O2, 1, R2 / S, 0.5, rein },
	{ 6.92, MITTE + O2, 1, R2 / S, 0.5, weich },
	{ 7.15, MITTE + O2 + VOR, 0, R3 / S, 1.2, weich },
	{ 7.5, P3 + V(0, 5, 14), 0, R3 / S, 1.3, weich },
	{ 7.68, P3, 0.2, R3 / S, 1.1, weich },
	{ GRIFFE[3], P3, 1, R3 / S, 0.5, raus },
	{ 8.0, P3 + V(0, 2.5, -1), 1, R3 / S, 0.5, weich },
	{ RAMMEN[3], MITTE + O3, 1, R3 / S, 0.5, rein },
	{ 8.38, MITTE + O3, 1, R3 / S, 0.5, weich },
	{ 8.7, MITTE + V(0, 15, 15), 0, KLUMPEN / S, 1.6, weich },
	{ 9.05, MITTE + V(0, 16, 17), 0, KLUMPEN / S, 1.8, weich },
	{ 9.22, MITTE, 0.25, KLUMPEN / S, 1.4, rein },
	{ PACKEN, MITTE, 1, KLUMPEN / S, 1, raus },
	{ LOCH, MITTE, 1, KLUMPEN / S * 0.32, 0.4, weich }, -- Radius folgt hier der Pressung
	{ 10.06, MITTE + V(0, 0.5, 1.5), 0.55, 3.0, 1.9, raus }, -- das Loch drückt die Finger auf
	{ 10.3, MITTE + V(0, 0.5, 1.5), 0.6, 2.9, 1.7, weich },
	{ KNALL, MITTE, 1, 0, 0, rein },
	{ 10.75, MITTE + V(0, 1, 1), 1, 0, 0, raus },
	{ 11.25, HOCH, 1, 0, 0, weich },
	{ 11.8, HOCH + V(1, 1, 4), 1, 0, 0, weich },
}

local function ausgerichtet(ort: Vector3): CFrame -- Finger (+Y) weg vom Portal, Handrücken (+Z) nach oben
	local y = (ort - PORTAL + V(0, 3, -6)).Unit
	local hilf = if math.abs(y.Y) > 0.9 then V(0, 0, 1) else V(0, 1, 0)
	local zz = (hilf - y * hilf:Dot(y)).Unit
	return CFrame.fromMatrix(V(0, 0, 0), y:Cross(zz), y, zz)
end

-- liefert Hand, zu, Kugelradius, Spreizung, Haltepunkt
local function handLage(t: number, zielHoehe: number): (CFrame, number, number, number, Vector3)
	local ort: Vector3, zu: number, r: number, spreiz: number = PORTAL, 1, 0, 0
	if t >= 11.8 then
		-- Schlag: aus dem Portal über den Kopf der Figur hinweg in den Boden
		local q = rampe(t, 11.8, AUFPRALL)
		local x = rein(q) * 0.75 + q * 0.25
		ort = (HOCH + V(1, 1, 4)):Lerp(V(0, zielHoehe + 4.2, -CFG.ENTFERNUNG + 1), x) + V(0, 6 * math.sin(math.pi * x), 0)
		zu, r, spreiz = 1, 0, 0
	else
		local i = 1
		while i < #HAND - 1 and HAND[i + 1][1] <= t do
			i += 1
		end
		local a, b = HAND[i], HAND[i + 1]
		local q = rampe(t, a[1], b[1])
		local x = (b[6] :: (number) -> number)(q)
		ort = (a[2] :: Vector3):Lerp(b[2], x)
		zu = mix(a[3], b[3], x)
		r = mix(a[4], b[4], x)
		spreiz = mix(a[5], b[5], x)
		if t > PACKEN and t < LOCH then
			r = KLUMPEN * pressung(t) / S
		end
		if t > PACKEN and t < KNALL then
			ort += V(math.sin(t * 97), math.sin(t * 83), 0) * 0.3
		elseif t < PACKEN and zu < 0.5 then
			ort += V(math.sin(t * 1.7) * 0.4, math.sin(t * 2.3) * 0.5, 0)
		end
	end
	local dreh = ausgerichtet(ort)
	return CFrame.new(ort - dreh * halt(r)) * dreh, zu, r, spreiz, ort
end

-- Kamera: {Start, Ende, von, bis, Blick von, Blick bis, FOV von, FOV bis, wie stark sie der Hand folgt}
local z = -CFG.ENTFERNUNG
local KAMERA: { { any } } = {
	{ 0, 1.7, V(4.5, 2, -8), V(2.5, 2.6, -6.5), V(0, 3.2, 0), V(0, 3.3, 0), 55, 48, 0 },
	{ 1.7, 3.8, V(-6, 1.5, -16), V(-13, 5, -56), V(0, 17, 10), V(0, 31, 4), 74, 74, 0 },
	{ 3.8, 5.45, V(8, 9, -54), V(-4, 17, -50), V(-6, 23, 0), V(0, 26, -4), 68, 60, 0.5 },
	{ 5.45, 7.05, V(-8, 9, -54), V(4, 17, -50), V(6, 23, 0), V(0, 26, -4), 68, 60, 0.5 },
	{ 7.05, 8.5, V(12, 9, -46), V(5, 14, -48), V(0, 34, -2), V(0, 28, -4), 68, 62, 0.5 },
	{ 8.5, 9.3, V(-26, 13, -58), V(-19, 19, -52), V(0, 39, -4), V(0, 34, -6), 68, 62, 0 },
	{ 9.3, LOCH, V(-16, 23, -46), V(-11, 26, -42), MITTE + V(0, 3, 0), MITTE, 56, 46, 0 },
	{ LOCH, 11.0, V(-11, 27, -42), V(13, 31, -41), MITTE + V(0, 3, 0), MITTE + V(0, 3, 0), 52, 54, 0 },
	{ 11.0, 11.96, V(-5.5, 1.2, -11.5), V(-3.6, 1.5, -9.5), V(1.5, 11, 3), V(1.2, 8.5, 4), 82, 76, 0 },
	{ 11.96, TREFFER, V(3, 2.4, z - 34), V(1.5, 3.6, z - 27), V(0, 12, z + 6), V(0, 6.5, z + 2), 66, 60, 0 },
	{ TREFFER, 14.9, V(-62, 9, -14), V(-76, 27, 10), V(0, 19, z), V(0, 15, z), 64, 62, 0 },
	{ 14.9, 99, V(3.5, 3.6, 10), V(3, 5.5, 19), V(0, 4.5, -10), V(0, 6, -20), 58, 62, 0 },
}

local function kamera(t: number, ort: Vector3, hoch: boolean): (CFrame, number)
	local k = KAMERA[#KAMERA]
	for _, s in KAMERA do
		if t >= s[1] and t < s[2] then
			k = s
			break
		end
	end
	local x = weich(rampe(t, k[1], math.min(k[2], DAUER)))
	local folge: number = k[9]
	local auge = (k[3] :: Vector3):Lerp(k[4], x)
	local fov = mix(k[7], k[8], x)
	if hoch and folge > 0 then
		folge = 0.72 -- schmales Bild: näher an der Hand bleiben
	end
	local blick = (k[5] :: Vector3):Lerp(k[6], x):Lerp(ort, folge)
	if hoch then -- weiter weg und größerer Winkel, damit alles ins schmale Bild passt
		local weit = if t < 11.96 then 1.12 else 1
		if t >= TREFFER and t < 14.9 then
			blick += V(0, 9, 0) -- weniger leerer Boden unten
		end
		local neu = blick + (auge - blick) * weit
		auge = V(neu.X, math.max(neu.Y, 1.2), neu.Z)
		fov = math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * 1.4))
	end
	local cf = CFrame.lookAt(auge, blick)
	-- Wackeln
	local w = 0.35 * rampe(t, 2.2, 2.5) * (1 - rampe(t, 2.9, 3.4))
	for i = 1, 3 do
		if t > GRIFFE[i] then
			w += 0.5 * math.exp(-(t - GRIFFE[i]) * 10)
		end
		if t > RAMMEN[i] then
			w += (0.9 + i * 0.25) * math.exp(-(t - RAMMEN[i]) * 7)
		end
	end
	w += 0.35 * rampe(t, PACKEN, LOCH) * (if t < KNALL then 1 else math.exp(-(t - KNALL) * 6) * 4)
	if t > AUFPRALL then
		w += 2.2 * math.exp(-(t - AUFPRALL) * 16) + 0.9 * rampe(t, AUFPRALL, TREFFER) * (if t < TREFFER then 1 else 0)
	end
	if t > TREFFER then
		w += 3 * math.exp(-(t - TREFFER) * 2.6)
	end
	local schuettel = CFrame.Angles(math.sin(t * 71) * w * 0.012, math.sin(t * 59 + 1) * w * 0.012, math.sin(t * 47 + 2) * w * 0.01)
	return cf * schuettel * C(math.sin(t * 67) * w * 0.12, math.sin(t * 79) * w * 0.12, 0), fov
end

-- Töne aus Studios eigenen Dateien; eigene IDs einfach hier eintragen
local TOENE: { { any } } = {
	{ 0.1, "rbxasset://sounds/Rocket whoosh 01.wav", 0.45, 0.6 },
	{ 2.3, "rbxasset://sounds/impact_explosion_03.mp3", 0.4, 0.6 },
	{ RAMMEN[1], "rbxasset://sounds/impact_explosion_03.mp3", 1.1, 0.6 },
	{ RAMMEN[2], "rbxasset://sounds/impact_explosion_03.mp3", 1.0, 0.8 },
	{ RAMMEN[3], "rbxasset://sounds/impact_explosion_03.mp3", 0.85, 1 },
	{ KNALL, "rbxasset://sounds/impact_explosion_03.mp3", 1.5, 0.9 },
	{ AUFPRALL, "rbxasset://sounds/impact_explosion_03.mp3", 1.7, 0.7 },
	{ 11.8, "rbxasset://sounds/Rocket whoosh 01.wav", 0.8, 1 },
	{ TREFFER, "rbxasset://sounds/impact_explosion_03.mp3", 0.6, 1.5 },
}

-- Aufbau und Ablauf ------------------------------------------------------------
local stoppen: { [Model]: () -> () } = {}

-- Farbstimmung des Himmels: Tag, dann immer violetter, beim Einschlag zurück
local function stimmung(t: number): number
	return weich(rampe(t, 6, 10)) * (1 - weich(rampe(t, 13.6, 15.4)))
end

local function abspielen(char: Model, basis: CFrame, zielHoehe: number)
	if stoppen[char] then
		stoppen[char]()
	end
	if zustand ~= "bereit" then
		return
	end
	local rng = Random.new(7)
	local eigene = char == ich.Character and CFG.KAMERA
	local meine = Instance.new("Folder")
	meine.Name = "KosmosfaustEffekte"
	buehne = meine

	local stelleHand = baueHand()
	local planeten: { Planet } = {
		{ ort = P1, r = R1, r0 = O1, setzen = bauePlanet(R1, "kupfer", RGB(255, 130, 50), true) },
		{ ort = P2, r = R2, r0 = O2, setzen = bauePlanet(R2, "azur", RGB(70, 170, 255)) },
		{ ort = P3, r = R3, r0 = O3, setzen = bauePlanet(R3, "sonne", RGB(255, 130, 20)) },
		{ ort = V(-46, 50, 16), r = 3.6, r0 = V(-6.6, 4.4, -1), setzen = bauePlanet(3.6, "magenta", RGB(235, 80, 255), true) },
		{ ort = V(46, 52, 16), r = 3.4, r0 = V(6.6, 4.2, -1), setzen = bauePlanet(3.4, "jade", RGB(60, 255, 180)) },
		{ ort = V(-40, 16, 8), r = 2.8, r0 = V(0, -6.2, -2.5), setzen = bauePlanet(2.8, "glut", RGB(255, 60, 40)) },
		{ ort = V(41, 14, 8), r = 2.5, r0 = V(0.5, 0.5, -6), setzen = bauePlanet(2.5, "mond", RGB(200, 195, 255)) },
	}

	-- Sterne: glühende Zacken, die später in die Hand gerissen werden
	local sterne = {}
	for i = 1, 54 do
		local w, h = rng:NextNumber(0, math.pi), rng:NextNumber(0.12, 1.25)
		local d = rng:NextNumber(65, 135)
		sterne[i] = {
			f = form("stern", nil, ({ GOLD, HEISS, GOLD })[i % 3 + 1]),
			s = form("linse", nil, ({ GOLD, ROT, HEISS })[i % 3 + 1]),
			ort = V(math.cos(w) * math.cos(h), math.sin(h), math.sin(w) * math.cos(h)) * d,
			r = rng:NextNumber(0.35, 1.1),
			ab = rng:NextNumber(8.4, 9.1),
			phase = rng:NextNumber(0, 6),
		}
	end

	local funken = {}
	for i = 1, 40 do
		funken[i] = { f = form("linse", nil, if i % 3 == 0 then GOLD else ROT), w = rng:NextNumber(0, 6.28), r = rng:NextNumber(1.6, 6), t0 = rng:NextNumber(0.2, 1.6) }
	end

	-- Galaxie-Portal hinter der Figur
	local portal = teil(Enum.PartType.Cylinder, V(1, 1, 1), RGB(7, 2, 18))
	local portalRand, portalRand2 = bodenbild("ring", RGB(255, 60, 120), 3), bodenbild("ring", RGB(170, 90, 255), 2)
	local galaxie, galaxieSchein = bodenbild("galaxie", WEISS, 1.5), bodenbild("schein", RGB(150, 60, 255), 1.6)
	local portalDornen = {}
	for i = 1, 18 do
		portalDornen[i] = { f = form("dorn", "fluss"), w = i / 18 * 2 * math.pi + rng:NextNumber(-0.08, 0.08), s = if i % 2 == 0 then rng:NextNumber(2.2, 3.0) else rng:NextNumber(1.1, 1.6), k = rng:NextNumber(74, 86), y = rng:NextNumber(0, 6) }
	end
	-- Schwarzes Loch aus den zerdrückten Planeten
	local loch = teil(KUGEL, V(1, 1, 1), Color3.new(0, 0, 0))
	loch.Material = NEON -- schwarzes Neon bleibt auch im Licht völlig schwarz
	local lochScheibe = form("akkret", "akkret")
	local lochRing, lochStrahl = sprite("photon", RGB(255, 200, 150), 1.2), sprite("schein", RGB(255, 120, 60), 3)
	-- Licht auf dem Boden
	local bodenPortal, bodenHeld = bodenbild("schein", RGB(255, 30, 60), 2), bodenbild("schein", RGB(255, 60, 70), 2)
	local bodenFaust, bodenZiel = bodenbild("schein", RGB(255, 60, 60), 2), bodenbild("schein", RGB(255, 50, 50), 3)
	local wellenRing = { bodenbild("ring", RGB(255, 220, 200), 3), bodenbild("ring", ROT, 3), bodenbild("ring", VIOLETT, 3) }
	-- Blitze
	local handBlitze, zielBlitze = {}, {}
	for i = 1, 7 do
		handBlitze[i] = { f = blitzlinie(6), w = i * 2.4 }
	end
	for i = 1, 6 do
		zielBlitze[i] = { f = blitzlinie(7), w = i / 6 * 2 * math.pi }
	end
	-- Flammen an Figur, Arm und Faust
	local flammen = {}
	for i = 1, 44 do
		local art = if i <= 10 then "held" elseif i <= 22 then "hand" else "ziel"
		flammen[i] = {
			f = sprite("flamme" .. (i % 2 + 1), WEISS, 1.6), art = art, w = rng:NextNumber(0, 6.28), h = rng:NextNumber(0, 1),
			d = rng:NextNumber(0.45, 0.85), p = rng:NextNumber(0, 1), g = rng:NextNumber(0.7, 1.35),
		}
	end
	-- Trümmer, die beim Aufladen vom Boden abheben
	local schweben = {}
	for i = 1, 34 do
		local w, r = rng:NextNumber(0, 6.28), rng:NextNumber(20, 52)
		schweben[i] = { f = form("fels", "fluss"), ort = V(math.cos(w) * r, 0, 14 + math.sin(w) * r * 0.8), h = rng:NextNumber(2, 14), s = rng:NextNumber(0.5, 1.8), t0 = rng:NextNumber(8.4, 10.2), dreh = rng:NextNumber(-2, 2) }
	end
	-- Linseneffekt bei jedem großen Blitz
	local streifen, streifenRot = sprite("schein", WEISS, 4), sprite("schein", RGB(255, 60, 80), 3)
	local zielStrahlen, kernStrahlen = sprite("strahlen", RGB(255, 210, 190), 4), sprite("strahlen", RGB(255, 170, 150), 4)
	-- zweite Welle: Riesendornen brechen kreisförmig aus dem Boden
	local geysire = {}
	for i = 1, 14 do
		geysire[i] = { f = form("dorn", "fluss"), w = i / 14 * 2 * math.pi + rng:NextNumber(-0.14, 0.14), r = rng:NextNumber(33, 44), h = rng:NextNumber(8, 17), k = rng:NextNumber(4, 24), y = rng:NextNumber(0, 6) }
	end

	-- Aufladen
	local stossRing, stossBlitz = sprite("ring", RGB(255, 190, 150), 1.8), sprite("funkel", RGB(255, 225, 190), 1.8)
	local splitter = {}
	for i = 1, 26 do
		splitter[i] = { f = form("linse", nil, ({ HEISS, GOLD, ROT })[i % 3 + 1]), d = V(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 0.6)).Unit, v = rng:NextNumber(10, 26) }
	end
	local kern = teil(KUGEL, V(1, 1, 1), WEISS)
	local kernSchein, kernStern = sprite("schein", RGB(255, 90, 60), 3), sprite("funkel", WEISS, 4)
	local strahlen = {}
	for i = 1, 26 do
		local d = V(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 0.4))
		strahlen[i] = { f = form("linse", nil, if i % 2 == 0 then ROT else HEISS), d = d.Unit, l = rng:NextNumber(14, 36) }
	end
	local bahnen = {}
	for i = 1, 3 do
		bahnen[i] = form("sichel", "streif")
	end
	local heldSchein = sprite("schein", RGB(255, 60, 60), 2)
	local heldFunkel = sprite("funkel", WEISS, 3)
	local lichtAnker = teil(BLOCK, V(0.05, 0.05, 0.05), WEISS)
	local licht = Instance.new("PointLight")
	licht.Color = RGB(255, 70, 90)
	licht.Range = 30
	licht.Brightness = 0
	licht.Parent = lichtAnker
	local schlagLinien = {}
	for i = 1, 34 do
		schlagLinien[i] = { f = form("linse", nil, if i % 3 == 0 then HEISS else ROT), w = rng:NextNumber(0, 6.28), r = rng:NextNumber(11, 27), v = rng:NextNumber(0, 30), l = rng:NextNumber(14, 34) }
	end

	-- Rauch: {Art, Startzeit, Dauer, Ort, Flug, Größe}
	local rauch = {}
	local function qualm(art: string, t0: number, dauer: number, ort: Vector3, flug: Vector3, gross: number)
		table.insert(rauch, { f = sprite("rauch" .. (#rauch % 2 + 1), if #rauch % 4 == 0 then RGB(255, 190, 200) else Color3.new(1, 1, 1), 1), art = art, t0 = t0, d = dauer, o = ort, v = flug, g = gross, r = rng:NextNumber(0, 360), w = rng:NextNumber(-40, 40) })
	end
	for i = 1, 44 do
		local w, v = rng:NextNumber(0, 6.28), rng:NextNumber(4, 17)
		qualm("ziel", TREFFER + 0.15 + rng:NextNumber(0, 0.9), rng:NextNumber(1.6, 3), V(math.cos(w) * 9, rng:NextNumber(0, 6), math.sin(w) * 9), V(math.cos(w) * v, rng:NextNumber(8, 34) * (1.1 - v / 34), math.sin(w) * v), rng:NextNumber(12, 24))
	end
	for i = 1, 30 do -- Staubwalze am Boden
		local w = i / 30 * 2 * math.pi
		qualm("ziel", TREFFER + 0.05 + i % 3 * 0.05, rng:NextNumber(1.2, 1.8), V(math.cos(w) * 12, 0, math.sin(w) * 12), V(math.cos(w) * 52, 1, math.sin(w) * 52), rng:NextNumber(13, 19))
	end

	-- Einschlag
	local kronen = { form("krone", "streif"), form("krone", "streif", VIOLETT), form("krone", "streif") }
	local saeule = form("saeule", "streif")
	local kuppel = teil(KUGEL, V(1, 1, 1), HEISS)
	local blitz, blitzSchein = sprite("funkel", WEISS, 5), sprite("schein", RGB(255, 50, 60), 3)
	local krater = form("portal", "fluss")
	-- Bodenplatten in der Farbe des Bodens, die beim Aufprall hochkippen
	local bodenFarbe = RGB(118, 122, 146)
	local strahl = RaycastParams.new()
	strahl.FilterType = Enum.RaycastFilterType.Exclude
	strahl.FilterDescendantsInstances = { char, buehne }
	local treffer = workspace:Raycast(basis * V(0, zielHoehe + 6, -CFG.ENTFERNUNG), V(0, -14, 0), strahl)
	if treffer and treffer.Instance:IsA("BasePart") then
		bodenFarbe = treffer.Instance.Color
	end
	local platten = {}
	for i = 1, 34 do
		local reihe = if i <= 12 then 1 else 2
		local p = teil(BLOCK, V(1, 1, 1), bodenFarbe:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.18)))
		p.Material = GLATT
		platten[i] = {
			p = p, w = (if reihe == 1 then i / 12 else i / 22) * 2 * math.pi + rng:NextNumber(-0.1, 0.1),
			r = if reihe == 1 then 9 + rng:NextNumber(-1, 1) else 16 + rng:NextNumber(-1.5, 2.5),
			s = V(rng:NextNumber(3.4, 5.4), rng:NextNumber(1, 1.8), rng:NextNumber(4, 7)), k = rng:NextNumber(24, 62) / reihe ^ 0.5,
			t0 = AUFPRALL + (if reihe == 1 then 0 else 0.07) + rng:NextNumber(0, 0.05), dreh = rng:NextNumber(-20, 20),
			v = rng:NextNumber(30, 60), hoch = rng:NextNumber(25, 60),
		}
	end
	local risse = {}
	for i = 1, 16 do
		local punkte = { V(0, 0, 0) }
		local w = i / 16 * 2 * math.pi
		for k = 1, 4 do
			w += rng:NextNumber(-0.4, 0.4)
			punkte[k + 1] = punkte[k] + V(math.cos(w), 0, math.sin(w)) * rng:NextNumber(9, 15)
		end
		risse[i] = { punkte = punkte, f = { form("linse", nil, ROT), form("linse", nil, ROT), form("linse", nil, ROT), form("linse", nil, ROT) } }
	end
	local dornen = {}
	for i = 1, 46 do
		local reihe = if i <= 16 then 1 else 2
		local n = if reihe == 1 then 16 else 30
		dornen[i] = {
			f = form("dorn", "fluss"), w = i / n * 2 * math.pi + rng:NextNumber(-0.1, 0.1),
			r = (if reihe == 1 then 15 else 27) + rng:NextNumber(-2, 2),
			s = rng:NextNumber(3.2, 6.8) / reihe ^ 0.4, k = rng:NextNumber(18, 48), y = rng:NextNumber(0, 6),
		}
	end
	local brocken = {}
	for i = 1, 56 do
		local w = rng:NextNumber(0, 6.28)
		local stein = i % 3 ~= 0
		brocken[i] = {
			f = if stein then form("fels", "fluss") else form("stern", nil, if i % 2 == 0 then GOLD else ROT),
			v = V(math.cos(w), 0, math.sin(w)) * rng:NextNumber(8, 42) + V(0, rng:NextNumber(30, 80), 0),
			s = rng:NextNumber(0.6, 2.2), dreh = rng:NextNumber(2, 8), glut = stein,
		}
	end
	-- Glut, die am Ende vom Himmel sinkt
	local regen = {}
	for i = 1, 44 do
		regen[i] = { f = form("linse", nil, ({ GOLD, HEISS, ROT })[i % 3 + 1]), ort = V(rng:NextNumber(-55, 55), 0, rng:NextNumber(-90, 0)), t0 = rng:NextNumber(13.4, 15.6), v = rng:NextNumber(18, 32) }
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
	lichtAnker.CFrame = basis
	local toene = {}
	local spur = CFG.SOUND_ID ~= ""
	local liste: { { any } } = if spur then { { 0, CFG.SOUND_ID, 1, 1.5 } } else TOENE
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

	-- Alle anderen Figuren sind für den Angreifer unsichtbar, bis die Faust kommt (sonst stehen sie vor der Kamera)
	local statisten: { BasePart } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char then
				for _, p in m.Parent:GetDescendants() do
					if p:IsA("BasePart") then
						table.insert(statisten, p)
					end
				end
			end
		end
	end
	local versteckt = false
	local function verstecke(an: boolean)
		if versteckt ~= an then
			versteckt = an
			for _, p in statisten do
				p.LocalTransparencyModifier = if an then 1 else 0
			end
		end
	end

	local letzterFluss = -1
	local function zeichne(t: number)
		local handLokal, zu, kugelR, spreiz, ortLokal = handLage(t, zielHoehe)
		local hand = basis * handLokal
		local griff = basis * ortLokal
		-- Zeigefinger packt zuerst zu, der kleine Finger zuletzt
		local zuFinger = {}
		for i = 1, 4 do
			local _, zf = handLage(t + 0.05 - (i - 1) * 0.045, zielHoehe)
			zuFinger[i] = if t > PACKEN then zu else zf
		end
		local mitte = basis * MITTE
		local ziel = basis * V(0, zielHoehe, -CFG.ENTFERNUNG)
		local nachT = t - TREFFER
		local flach = basis.Rotation

		-- fließende Texturen, 20-mal pro Sekunde reicht
		if t - letzterFluss > 0.05 then
			letzterFluss = t
			fliesse("fluss", t * (0.12 + 0.35 * rampe(t, 9.4, 10.5)))
			fliesse("streif", t * 0.9)
		end

		-- Hand
		local hitze = weich(rampe(t, 9.7, KNALL))
		local weg = if t < 2.2 then 1 else rampe(t, 13.5, 14.6)
		stelleHand(hand, basis * (PORTAL + V(0, 0, 3)), zu, zuFinger, kugelR, spreiz, hitze, weg)

		-- Galaxie-Portal: öffnet sich hinter der Figur, schließt sich nach dem Schlag
		local auf = raus(rampe(t, 1.6, 2.5)) * (1 - weich(rampe(t, 13.6, 14.5)))
		local pTr = if auf > 0.02 then 0 else 1
		local pm = basis * C(PORTAL) * grad(-90, 0, 0)
		setze(portal, pm * grad(0, 0, 90), V(0.4, 36 * auf, 36 * auf), pTr)
		portalRand(pm * C(0, 1.1, 0), 43 * auf, pTr)
		portalRand2(pm * C(0, 1.0, 0) , 50 * auf * (1 + 0.03 * math.sin(t * 7)), if pTr == 1 then 1 else 0.3)
		galaxieSchein(pm * C(0, -1.5, 0), 118 * auf, if pTr == 1 then 1 else 0.3)
		galaxie(pm * C(0, 0.9, 0) * CFrame.Angles(0, t * 0.5, 0), 66 * auf, pTr)
		for i, d in portalDornen do
			local x = raus(rampe(t, 1.9 + i % 6 * 0.06, 2.3 + i % 6 * 0.06)) * auf
			d.f(pm * CFrame.Angles(0, d.w, 0) * C(0, 0, -22 * auf) * grad(-d.k, 0, 0) * CFrame.Angles(0, d.y, 0), V(0.6, 1.5, 0.6) * (d.s * math.max(x, 0.02)), if x > 0.02 then 0 else 1, 0.15)
		end

		-- Aufsteigende Energie um die Figur
		for _, f in funken do
			local a = t - f.t0
			local an = a > 0 and a < 1.1 and t < 3
			local pos = basis * (CFrame.Angles(0, f.w + a * 2, 0) * V(f.r * (1 - a * 0.5), a * a * 9, 0))
			strich(f.f, pos, pos + V(0, 1.6 * (1.15 - a), 0), 0.22, if an then 0 else 1)
		end

		-- Sterne
		for i, s in sterne do
			local da = raus(rampe(t, 2.0 + i % 12 * 0.13, 2.5 + i % 12 * 0.13))
			local zug = rein(rampe(t, s.ab, s.ab + 0.75))
			local start = basis * s.ort
			local pos = start:Lerp(mitte, zug)
			local r = s.r * da * (0.85 + 0.25 * math.sin(t * 5 + s.phase))
			s.f(C(pos) * flach * CFrame.Angles(0, t + s.phase, 0.3 * math.sin(s.phase)), eins(r * (1 - zug * 0.5)), if da <= 0.02 or zug >= 1 then 1 else 0)
			strich(s.s, start:Lerp(mitte, math.max(zug - 0.2, 0)), pos, r * 0.8, if zug > 0.01 and zug < 1 then 0 else 1)
		end

		-- Planeten: schweben, werden gepackt, mitgerissen und zusammengerammt
		local druck = pressung(t)
		for i, p in planeten do
			local da = raus(rampe(t, 2.7 + i * 0.09, 3.5 + i * 0.09))
			if da <= 0 or t >= LOCH then
				p.setzen(basis, 0, 1, 1, 0)
				continue
			end
			local lage = C(basis * (p.ort + V(math.sin(t * 0.9 + i), math.sin(t * 1.3 + i * 2), 0))) * flach * grad(24, 0, 16) * CFrame.Angles(0, t * 0.6, 0)
			local platz = mitte + flach * (p.r0 * druck)
			local bruch = 0
			local s = da
			if i <= 3 then
				-- kurz vor dem Griff hält der Planet still, danach sitzt er fest in der Hand
				local ruhe = weich(rampe(t, GRIFFE[i] - 0.6, GRIFFE[i] - 0.15))
				local tg = GRIFFE[i]
				local still = C(basis * p.ort) * flach * grad(24, 0, 16) * CFrame.Angles(0, tg * 0.6, 0)
				lage = lage:Lerp(still, ruhe)
				bruch = raus(rampe(t, tg - 0.14, tg + 0.25))
				if t >= tg and t < RAMMEN[i] + 0.07 then
					local handDort = basis * handLage(tg, zielHoehe)
					lage = hand * handDort:Inverse() * still
				elseif t >= RAMMEN[i] + 0.07 then
					local handDort = basis * handLage(tg, zielHoehe)
					local handDann = basis * handLage(RAMMEN[i], zielHoehe)
					lage = C(platz) * (handDann * handDort:Inverse() * still).Rotation
				end
			else
				local tf = 8.35 + (i - 4) * 0.12
				local x = rein(rampe(t, tf, tf + 0.5))
				lage = lage:Lerp(C(platz) * lage.Rotation, x)
				bruch = rampe(t, tf + 0.35, tf + 0.55)
			end
			if t > PACKEN then
				s *= druck ^ 0.8
				lage = C(platz + V(math.sin(t * 91 + i), math.sin(t * 77 + i * 2), 0) * 0.25) * lage.Rotation
			end
			local riss = if i > 3 then 0 else 0.4 * raus(rampe(t, GRIFFE[i], GRIFFE[i] + 0.3)) + 0.25 * raus(rampe(t, RAMMEN[i], RAMMEN[i] + 0.2)) + 0.35 * rampe(t, PACKEN, LOCH - 0.2)
			p.setzen(lage, s, 0, bruch, riss)
		end

		-- Stöße: beim Packen kleine Funken, beim Zusammenrammen Ring und Blitz
		local st0, stOrt, stK = -9, mitte, 0
		for i = 1, 3 do
			if t >= GRIFFE[i] then
				st0, stOrt, stK = GRIFFE[i], basis * planeten[i].ort, 0.55
			end
			if t >= RAMMEN[i] then
				st0, stOrt, stK = RAMMEN[i], mitte, 0.9 + i * 0.2
			end
		end
		if t >= PACKEN then
			st0, stOrt, stK = PACKEN, mitte, 1
		end
		local sa = rampe(t, st0, st0 + 0.42)
		local stAn = sa > 0 and sa < 1
		stossRing(stOrt, 58 * stK * raus(sa), if stAn and stK > 0.6 then sa else 1, 0)
		stossBlitz(stOrt, 34 * stK * (1 - sa), if stAn then 0 else 1, 20)
		for _, f in splitter do
			local a, b = stOrt + f.d * (5 + f.v * raus(sa) * stK), stOrt + f.d * (6 + f.v * raus(sa) * stK * 1.3)
			strich(f.f, a, b, 0.9 * (1 - sa), if stAn then 0 else 1)
		end

		-- Schwarzes Loch zwischen den Fingern, die Scheibe zeigt zur Kamera
		local lx = raus(rampe(t, LOCH, LOCH + 0.12)) * (1 - rein(rampe(t, 10.36, KNALL)))
		local lTr = if lx > 0.02 then 0 else 1
		local lGr = 3.0 * lx * (1 + 0.03 * math.sin(t * 90))
		setze(loch, C(mitte), eins(1.85 * lGr), lTr)
		lochScheibe(C(mitte) * flach * grad(-64, 0, 14) * CFrame.Angles(0, -t * 20, 0), eins(lGr), lTr)
		lochRing(mitte, lGr * 4.1, lTr, 0)
		-- Schein hinter das Loch schieben, sonst schneidet er die Scheibe
		local hinter = (mitte - (workspace.CurrentCamera :: Camera).CFrame.Position).Unit * 13
		lochStrahl(mitte + hinter, lGr * 16, if lTr == 1 then 1 else 0.3, 0)

		-- Blitze um Hand und Faust
		for i, b in handBlitze do
			local an2 = (t > PACKEN and t < LOCH) or (t > KNALL and t < TREFFER) or (t > 2.3 and t < 3.1 and i <= 3)
			local w = b.w + math.floor(t * 6) * 1.7
			local a = hand * (V(math.cos(w) * 2.4, -6 + i * 1.3, math.sin(w) * 2.4) * S)
			local e = hand * (V(math.cos(w + 1.5) * 4.6, -1 + i * 1.2, math.sin(w + 1.5) * 4.6) * S)
			b.f(a, e, 3.2, 0.9, if an2 then 0 else 1, t + i * 0.37)
		end

		-- Flammen
		local heldAn = rampe(t, 0.5, 1.2) * (1 - rampe(t, 14.4, 15.2))
		for i, f in flammen do
			local a = (t / f.d + f.p) % 1
			local breit, pos = 0, ziel
			if f.art == "held" then
				local rr = 1.1 + 0.5 * f.h
				pos = basis * V(math.cos(f.w) * rr * 1.3, 0.8 + f.h * 2.4 + a * 2, 1.0 + math.abs(math.sin(f.w)) * rr)
				breit = 2.5 * f.g * heldAn * math.sin(math.pi * a)
			elseif f.art == "hand" then
				local auf2 = if weg <= 0 then hitze else 0
				local y = -9 + f.h * 13
				local rr = if y > -1 then 2.3 else 1.7 - y * 0.12
				pos = hand * (V(math.cos(f.w) * rr, y, math.abs(math.sin(f.w)) * rr + 0.7) * S) + V(0, a * 7, 0)
				breit = (7.5 + 4 * hitze) * f.g * auf2 * math.sin(math.pi * a)
			else
				local an3 = rampe(nachT, 0.1, 0.4) * (1 - rampe(nachT, 1.9, 3.0))
				local rr = 9 + f.h * 22
				breit = 17 * f.g * an3 * math.sin(math.pi * a)
				pos = ziel + V(math.cos(f.w) * rr, breit * 0.7 + a * 6, math.sin(f.w) * rr)
			end
			f.f(pos, breit, if breit > 0.1 then 0.08 + 0.5 * a else 1, math.sin(t * 9 + i) * 7, breit * 1.7)
		end

		-- Trümmer heben ab, werden beim Schlag weggerissen
		for _, b in schweben do
			local x = raus(rampe(t, b.t0, b.t0 + 1.3))
			local fort = rampe(t, 11.8, 11.95)
			local pos = basis * (b.ort + V(0, b.h * x - 1.5 + math.sin(t * 2 + b.h) * 0.6, -fort * 90))
			b.f(C(pos) * CFrame.Angles(t * b.dreh, t * b.dreh * 0.7, 0), eins(b.s), if x > 0.01 and fort < 1 then 0 else 1, 0.35)
		end

		-- Lichtflecken
		local flacker = 1 + 0.07 * math.sin(t * 23) + 0.05 * math.sin(t * 37)
		bodenPortal(basis * C(0, 0.1, 26), 95 * auf * flacker, if auf > 0.02 then 0.25 else 1)
		bodenHeld(basis * C(0, 0.14, 0), 15 * heldAn * flacker, if heldAn > 0.02 then 0.3 else 1)
		local unter = hand * V(0, 8, -6)
		local fx = rampe(t, 9.4, 10.4) * (1 - rampe(t, TREFFER - 0.02, TREFFER))
		bodenFaust(C(V(unter.X, basis.Y + 0.18, unter.Z)) * flach, 95 * fx * flacker, if fx > 0.02 then 0.2 else 1)
		local zx = math.max(0.45 * rampe(t, AUFPRALL, TREFFER), rampe(nachT, 0, 0.15)) * (1 - rampe(nachT, 1.6, 3.4))
		bodenZiel(C(ziel + V(0, 0.22, 0)), 150 * zx * flacker, if zx > 0.02 then 0.1 else 1)
		for i, f in wellenRing do
			local x = rampe(nachT, (i - 1) * 0.16, (i - 1) * 0.16 + 0.9)
			f(C(ziel + V(0, 0.3 + i * 0.05, 0)), 20 + 230 * raus(x), if x > 0 and x < 1 then x * x else 1)
		end

		-- Kern in der Hand
		local laden = rampe(t, 8.3, LOCH)
		local puls = 1 + 0.12 * math.sin(t * 40)
		local an1 = t > RAMMEN[3] and t < LOCH
		local nachhall = rampe(t, KNALL, KNALL + 0.35)
		-- Glut zwischen den zusammengepressten Planeten
		setze(kern, C(mitte), eins(8 * puls * (druck + 0.1)), if t > PACKEN and t < LOCH then 0 else 1)
		kernSchein(griff, if an1 then mix(14, 34, laden) * puls else 90 * raus(nachhall), if an1 then 0.5 elseif t >= KNALL then nachhall else 1, 0)
		kernStern(griff, 130 * (1 - nachhall), if t >= KNALL and nachhall < 1 then 0 else 1, t * 40)
		kernStrahlen(griff, if t < KNALL then 60 * rampe(t, 10.36, KNALL) * puls else 190 * (1 - nachhall), if t > 10.36 and nachhall < 1 then 0.15 else 1, t * 25)
		-- Linsenstreifen: Griffe, Zerdrücken, Einschlag
		local lsOrt, ls = griff, 0
		for _, e in { { RAMMEN[3], 0.6 }, { KNALL, 1.5 }, { TREFFER, 2.2 } } do
			if t >= e[1] and t < e[1] + 0.5 then
				ls = e[2] * (1 - rampe(t, e[1], e[1] + 0.5)) ^ 1.5
				lsOrt = if e[1] == TREFFER then ziel + V(0, 8, 0) else griff
			end
		end
		streifen(lsOrt, 150 * ls, if ls > 0.01 then 0 else 1, 0, 2.6 * ls)
		streifenRot(lsOrt, 210 * ls, if ls > 0.01 then 0.25 else 1, 0, 9 * ls)
		for i, s in strahlen do
			local x = rampe(t, 9.5 + i * 0.012, LOCH)
			local d = hand:VectorToWorldSpace(CFrame.Angles(0, 0, t * 0.8) * s.d)
			local l = s.l * raus(x) * (0.85 + 0.15 * math.sin(t * 50 + i))
			strich(s.f, griff + d * 4, griff + d * (4 + l), 0.5 + 0.8 * x, if x > 0 and t < LOCH then 0 else 1)
		end

		-- Sicheln kreisen um die geladene Faust
		local faust = C(griff) * hand.Rotation
		local bahn = raus(rampe(t, 11.7, 11.95)) * (1 - rampe(t, AUFPRALL - 0.03, AUFPRALL))
		for i, f in bahnen do
			local cf = faust * grad(i * 47, 0, i * 31) * CFrame.Angles(0, -t * (5 + i * 1.3), 0)
			f(cf, eins((11 + i * 1.6) * bahn) * V(1, 1.3, 1), if bahn > 0.02 then 0 else 1)
		end

		-- Glühende Faust der Figur
		local arm = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
		local faustPos = basis * V(1.5, 3, 0)
		if arm and arm:IsA("BasePart") then
			faustPos = arm.CFrame * V(0, if arm.Name == "Right Arm" then -0.9 else 0, 0)
		end
		local hk = raus(rampe(t, 0.5, 1.4)) * (1 - rampe(t, 14.9, 15.7)) + 0.6 * rampe(t, 10.6, 11.5) * (1 - rampe(t, 12.0, 12.6))
		hk *= 1 + 0.1 * math.sin(t * 30)
		heldSchein(faustPos, hk * 3.6, if hk > 0.03 then 0.45 else 1, 0)
		heldFunkel(faustPos, hk * 3.8, if hk > 0.03 then 0 else 1, t * 60)
		lichtAnker.CFrame = C(faustPos)
		licht.Brightness = hk * 2.5

		-- Geschwindigkeitslinien
		local sx = rampe(t, 11.82, AUFPRALL)
		local dir = hand:VectorToWorldSpace(V(0, 1, 0))
		for _, l in schlagLinien do
			local von = hand * V(math.cos(l.w) * l.r, -12 - l.v, math.sin(l.w) * l.r)
			strich(l.f, von, von + dir * l.l * math.max(sx, 0.1), 0.9, if sx > 0.05 and sx < 1 then 0 else 1)
		end

		-- Rauch
		for _, r in rauch do
			local a = (t - r.t0) / r.d
			if a <= 0 or a >= 1 then
				r.f(ziel, 0, 1, 0)
			else
				local lokal = r.o + r.v * (raus(a) * r.d * 0.7)
				local gr = r.g * (0.45 + 0.75 * raus(a))
				local pos = if r.art == "hand" then hand * lokal elseif r.art == "ziel" then ziel + lokal else basis * lokal
				if r.art ~= "hand" then -- nicht im Boden abschneiden
					pos = V(pos.X, math.max(pos.Y, (if r.art == "ziel" then ziel.Y else basis.Y) + gr * 0.4), pos.Z)
				end
				r.f(pos, gr, math.max(rampe(a, 0.45, 1), 1 - a * 12), r.r + r.w * a)
			end
		end

		-- Einschlag ------------------------------------------------------------
		local an = nachT > 0
		for i, f in kronen do
			local x = rampe(nachT, 0.08 + (i - 1) * 0.13, 1.08 + (i - 1) * 0.13)
			local r = 8 + (46 - i * 7) * raus(x)
			local h = (26 + i * 9) * math.sin(math.pi * math.min(x ^ 0.55, 1))
			f(C(ziel) * CFrame.Angles(0, i * 2 + x * 0.7, 0), V(r, math.max(h, 0.1), r), if x > 0 and x < 0.9 then 0 else 1)
		end
		for i, g in geysire do
			local t0 = 0.3 + i % 7 * 0.05
			local x = raus(rampe(nachT, t0, t0 + 0.18)) * (1 - weich(rampe(t, 15.2, 16.2)))
			g.f(C(ziel) * CFrame.Angles(0, g.w, 0) * C(0, g.h * 2.8 * (x - 1), -g.r) * grad(-g.k, 0, 0) * CFrame.Angles(0, g.y, 0), V(g.h * 0.7, g.h, g.h * 0.7), if x > 0.01 then 0 else 1, math.exp(-math.max(nachT - t0, 0) * 0.9))
		end
		for i, b in zielBlitze do
			local w = b.w + math.floor(t * 5) * 0.9
			b.f(ziel + V(math.cos(w) * 4, 60 + i * 5, math.sin(w) * 4), ziel + V(math.cos(w) * (24 + i * 4), 0, math.sin(w) * (24 + i * 4)), 8, 1.8, if nachT > 0.12 and nachT < 1.7 then 0 else 1, t + i * 0.31)
		end
		zielStrahlen(ziel + V(0, 8, 0), 250 * raus(rampe(nachT, 0, 0.25)), if an and nachT < 0.9 then 0.05 + rampe(nachT, 0.15, 0.9) * 0.95 else 1, t * 14)
		local kx = rampe(nachT, 0, 0.35)
		setze(kuppel, C(ziel), eins(1 + 44 * raus(kx)), if an and kx < 1 then kx * kx else 1)
		blitz(ziel + V(0, 6, 0), 210 * (1 - rampe(nachT, 0.05, 0.55)), if an and nachT < 0.55 then 0 else 1, 12)
		local stau = rampe(t, AUFPRALL, TREFFER)
		blitzSchein(ziel + V(0, if an then 6 else 2, 0), if an then 150 * raus(rampe(nachT, 0, 0.3)) else 12 + 46 * stau, if an then rampe(nachT, 0.2, 1.3) * 0.8 + 0.2 + rampe(nachT, 1.2, 1.4) elseif stau > 0 then 0.75 - 0.6 * stau else 1, 0)
		local sb = 13 * raus(rampe(nachT, 0.03, 0.2)) * (1 - weich(rampe(nachT, 0.6, 1.6)))
		saeule(C(ziel) * CFrame.Angles(0, -t * 7, 0), V(sb, 150 * raus(rampe(nachT, 0.03, 0.45)) + 0.1, sb), if an and sb > 0.1 then 0 else 1)

		local ende = weich(rampe(t, 15.5, DAUER - 0.2)) -- alles versinkt wieder
		local kd = 25 * raus(rampe(nachT, 0, 0.2)) * (1 - ende)
		krater(C(ziel + V(0, 0.1, 0)) * CFrame.Angles(0, t * 0.5, 0), V(kd, 1, kd), if an and kd > 0.1 then 0 else 1)
		for _, d in platten do
			local x = raus(rampe(t, d.t0, d.t0 + 0.14))
			local a = math.max(nachT, 0)
			local s = 1 - rampe(a, 0.5, 1.1)
			local ort = V(0, x * 1.4 - 1.6 + d.hoch * a - 40 * a * a, -d.r - d.v * a)
			setze(d.p, C(ziel) * CFrame.Angles(0, d.w, 0) * C(ort) * grad(d.k * x + a * 400, d.dreh * x, d.dreh * x * 0.6), d.s * math.max(s, 0.05), if x > 0 and s > 0.05 then 0 else 1)
		end
		for i, r in risse do
			local lauf = raus(rampe(t, AUFPRALL, AUFPRALL + 0.1)) * 1.6 + 2.4 * raus(rampe(nachT, 0, 0.3))
			local dick = (1.7 + 0.5 * math.sin(t * 9 + i)) * (1 - rampe(t, 14.8, 16.0))
			for k, f in r.f do
				local x = math.clamp(lauf - (k - 1), 0, 1)
				local h = V(0, 0.12, 0)
				local a, b = ziel + r.punkte[k] + h, ziel + r.punkte[k]:Lerp(r.punkte[k + 1], x) + h
				strich(f, a - (b - a) * 0.12, b + (b - a) * 0.12, dick * (1.25 - k * 0.2), if t > AUFPRALL and x > 0 and dick > 0.05 then 0 else 1)
			end
		end
		for _, d in dornen do
			local x = raus(rampe(nachT, (d.r - 13) * 0.012, (d.r - 13) * 0.012 + 0.2)) * (1 - ende)
			d.f(C(ziel) * CFrame.Angles(0, d.w, 0) * C(0, d.s * 2.8 * (x - 1), -d.r) * grad(-d.k, 0, 0) * CFrame.Angles(0, d.y, 0), eins(d.s), if an and x > 0.01 then 0 else 1, 0.7 * math.exp(-nachT * 0.9))
		end
		for _, b in brocken do
			local a = nachT * mix(0.45, 1, rampe(nachT, 0.3, 1.2)) -- Zeitlupe nach dem Treffer
			local pos = b.v * a + V(0, -22 * a * a, 0)
			local s = b.s * (1 - rampe(nachT, 2.0, 2.6))
			b.f(C(ziel + pos) * CFrame.Angles(a * b.dreh, a * 3, 0), eins(math.max(s, 0.05)), if an and s > 0.05 and pos.Y > -2 then 0 else 1, 0.8)
		end
		for _, r in regen do
			local h = 46 - (t - r.t0) * r.v
			local pos = basis * (r.ort + V(0, h, 0))
			strich(r.f, pos, pos + V(0, 2.6, 0), 0.3, if t > r.t0 and h > 0 and t < DAUER - 0.1 then 0 else 1)
		end

		posiere(gelenke, t)

		if eigene and cc then
			verstecke(t > 1.7 and t < 11.9)
			local hoch = cam.ViewportSize.X < cam.ViewportSize.Y
			local lage, fov = kamera(t, ortLokal, hoch)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = basis * lage
			cam.FieldOfView = fov

			local st = stimmung(t)
			local hell, kontrast, satt = 0.02 - 0.09 * st, 0.12 + 0.05 * st, 0.18
			for _, b in { { 2.3, 0.2, 7 }, { RAMMEN[1], 0.07, 12 }, { RAMMEN[2], 0.08, 12 }, { RAMMEN[3], 0.12, 12 }, { LOCH, 0.4, 14 }, { KNALL, 0.75, 8 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			-- Aufprall: kurzer Blitz, dann saugt sich die Farbe aus dem Bild
			if t >= AUFPRALL and nachT < 0 then
				hell += 0.5 * math.exp(-(t - AUFPRALL) * 60) - 0.12 * stau
				satt -= 0.75 * stau
				kontrast += 0.25 * stau
			end
			-- Impact-Frames: weiß, dann hartes Schwarzweiß
			if nachT >= 0 and nachT < 0.05 then
				hell, kontrast, satt = 0.9, 0, -1
			elseif nachT >= 0.05 and nachT < 0.13 then
				hell, kontrast, satt = -0.3, 2.6, -1
			elseif nachT >= 0.13 then
				hell += 0.3 * math.exp(-(nachT - 0.13) * 8)
			end
			cc.Brightness = hell
			cc.Contrast = kontrast
			cc.Saturation = satt
			cc.TintColor = Color3.new(1, 1, 1):Lerp(RGB(222, 190, 236), st)
			local bh = (if hoch then 0 else 0.08) * weich(rampe(t, 0, 0.5)) * (1 - weich(rampe(t, DAUER - 0.6, DAUER - 0.1)))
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
		verstecke(false)
		if eigene then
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
			warn("Kosmosfaust:", fehler)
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
		warn("Kosmosfaust konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (Y) und Knopf auf dem Handy
ContextActionService:BindAction("Kosmosfaust", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.ButtonY)
ContextActionService:SetTitle("Kosmosfaust", "Faust")
