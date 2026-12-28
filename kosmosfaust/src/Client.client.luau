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
local TREFFER: number, DAUER: number = CFG.EINSCHLAG, CFG.DAUER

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
local GRIFF = V(0, 3.5, -2.6) * S -- hier hält sie die Planeten

local function baueHand()
	local palme, arm = form("palme", "fluss"), form("arm", "fluss")
	local finger, daumen = {}, {}
	for i = 1, 4 do
		finger[i] = { form("glied1", "fluss"), form("glied2", "fluss"), form("glied3", "fluss") }
	end
	for k = 1, 3 do
		daumen[k] = form("glied" .. k, "fluss")
	end
	local OFFEN = { V(-1.7, 0.7, -0.2), V(-3.0, 1.9, -0.7), V(-3.8, 3.1, -1.2), V(-4.2, 4.2, -1.7) }
	local ZU = { V(-1.8, 0.7, -0.5), V(-2.35, 1.5, -1.9), V(-1.5, 2.25, -3.0), V(0.2, 2.45, -3.05) }

	return function(cf: CFrame, kralle: number, spreiz: number, hitze: number, weg: number)
		local nr = 0
		-- weg 0..1: die Hand zerreißt in Stücke, die nach oben verglühen
		local function stelle(f: Form, lokal: CFrame, s: Vector3)
			nr += 1
			if weg >= 1 then
				f(cf, s, 1)
			elseif weg > 0 then
				local x = math.clamp(weg * 1.5 - (nr * 0.618 % 1) * 0.5, 0, 1)
				local w = nr * 2.4
				local flug = V(math.cos(w) * 10, 6 + nr % 5 * 4, math.sin(w) * 10) * raus(x)
				f(C(flug) * cf * lokal * CFrame.Angles(x * math.sin(w) * 2, x * 2, 0), s * math.max((1 - x) ^ 1.5, 0.02), if x >= 1 then 1 else 0, 1)
			else
				f(cf * lokal, s, 0, hitze)
			end
		end
		stelle(palme, CFrame.identity, eins(S))
		stelle(arm, C(0, -0.2 * S, 0), eins(S))
		for i, f in finger do
			local gelenk = C((i - 2.5) * 1.02 * S, 3.95 * S, 0) * grad(0, 0, -(i - 2.5) * 8 * spreiz)
			for k = 1, 3 do
				local winkel = ({ 84, 98, 58 })[k] * kralle + ({ 4, 10, 8 })[k] * (1 - kralle)
				local laenge = ({ 0.95, 1.08, 1.0, 0.8 })[i]
				gelenk *= grad(-winkel, 0, 0)
				stelle(f[k], gelenk, V(S, S * laenge, S))
				gelenk *= C(0, ({ 1.75, 1.25, 1.0 })[k] * laenge * S, 0)
			end
		end
		local x = weich(kralle)
		for k = 1, 3 do
			local a, b = OFFEN[k]:Lerp(ZU[k], x) * S, OFFEN[k + 1]:Lerp(ZU[k + 1], x) * S
			local lang = (b - a).Magnitude / ({ 1.75, 1.25, 1.0 })[k]
			-- Glied zeigt nach +Y, Rücken (+Z) weg von der Handfläche
			local lage = CFrame.lookAt(a, b, V(-0.6, 0, -0.8)) * grad(-90, 0, 0)
			stelle(daumen[k], lage, V(S * 1.12, lang, S * 1.12))
		end
	end
end

-- Planeten -------------------------------------------------------------------
type Planet = { ort: Vector3, r: number, greif: number, setzen: (CFrame, number, number) -> () }

local function bauePlanet(r: number, textur: string, rand: Color3, ring: boolean?): (CFrame, number, number) -> ()
	local koerper = form("kugel", textur, rand)
	local scheibe = if ring then form("scheibe", textur, rand) else nil
	local schein = sprite("schein", rand, 1.5)
	local sonne = textur == "sonne"
	local corona, kranz = if sonne then sprite("strahlen", RGB(255, 190, 90), 3) else nil, if sonne then sprite("schein", RGB(255, 235, 170), 3) else nil
	return function(cf: CFrame, k: number, tr: number)
		if k < 0.01 then
			tr = 1
		end
		koerper(cf, eins(r * k), tr)
		if scheibe then
			scheibe(cf, eins(r * k), tr)
		end
		schein(cf.Position, r * k * 4.6, if tr >= 1 then 1 else 0.35, 0)
		if corona and kranz then
			local w = os.clock() * 12
			corona(cf.Position, r * k * 7.5, if tr >= 1 then 1 else 0.1, w)
			kranz(cf.Position, r * k * 3.1, if tr >= 1 then 1 else 0.25, 0)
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
	{ 7.72, V(0, 12, 22), FLACH, 0.3, 1.0 },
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
	{ 1.7, 3.7, V(-7, 1.4, -14), V(-14, 2.5, -40), V(0, 9, 8), V(0, 25, 12), 64, 72 },
	{ 3.7, 7.0, V(-18, 2.5, -41), V(16, 3, -44), V(0, 26, 10), V(0, 29, 10), 74, 76 },
	{ 7.0, 7.45, V(-15, 16, -26), V(-13, 18, -24), V(0, 23, 14), V(0, 23, 13), 62, 60 },
	{ 7.45, 8.42, V(-15, 27, -20), V(7, 20, -19), V(0, 22, 8), V(0, 24, 12), 56, 58 },
	{ 8.42, 9.6, V(-6, 1.6, -9), V(-4.2, 2, -7), V(1.5, 5, 2), V(1.5, 5, 2), 66, 58 },
	{ 9.6, 10.22, V(-38, 6, -8), V(-40, 9, -34), V(4, 20, 10), V(0, 11, -48), 74, 74 },
	{ 10.22, 12.5, V(-60, 7, -14), V(-74, 27, 12), V(0, 21, z), V(0, 16, z), 66, 64 },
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

-- Farbstimmung des Himmels: Tag, dann immer violetter, beim Einschlag zurück
local function stimmung(t: number): number
	return weich(rampe(t, 3.4, 7.8)) * (1 - weich(rampe(t, 11.4, 13.2)))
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
		{ ort = ORT_L, r = 6.5, greif = 4.5, setzen = bauePlanet(6.5, "kupfer", RGB(255, 120, 30), true) },
		{ ort = ORT_R, r = 6, greif = 5.25, setzen = bauePlanet(6, "azur", RGB(40, 140, 255)) },
		{ ort = ORT_S, r = 7, greif = 6.05, setzen = bauePlanet(7, "sonne", RGB(255, 110, 10)) },
		{ ort = V(-50, 46, 34), r = 5, greif = 6.5, setzen = bauePlanet(5, "magenta", RGB(235, 50, 255), true) },
		{ ort = V(50, 52, 36), r = 4.5, greif = 6.6, setzen = bauePlanet(4.5, "jade", RGB(30, 255, 170)) },
		{ ort = V(-22, 58, 40), r = 3.4, greif = 6.7, setzen = bauePlanet(3.4, "glut", RGB(255, 40, 40)) },
		{ ort = V(24, 40, 38), r = 2.8, greif = 6.75, setzen = bauePlanet(2.8, "mond", RGB(190, 180, 255)) },
	}

	-- Sterne: glühende Zacken, die später in die Hand gerissen werden
	local sterne = {}
	for i = 1, 54 do
		local w, h = rng:NextNumber(0, math.pi), rng:NextNumber(0.12, 1.25)
		local d = rng:NextNumber(65, 135)
		sterne[i] = {
			f = form("stern", nil, ({ GOLD, ROT, VIOLETT })[i % 3 + 1]),
			s = form("linse", nil, ({ GOLD, ROT, HEISS })[i % 3 + 1]),
			ort = V(math.cos(w) * math.cos(h), math.sin(h), math.sin(w) * math.cos(h)) * d,
			r = rng:NextNumber(0.7, 2.3),
			ab = rng:NextNumber(5.9, 6.75),
			phase = rng:NextNumber(0, 6),
		}
	end

	local funken = {}
	for i = 1, 40 do
		funken[i] = { f = form("linse", nil, if i % 3 == 0 then GOLD else ROT), w = rng:NextNumber(0, 6.28), r = rng:NextNumber(1.6, 6), t0 = rng:NextNumber(0.2, 1.6) }
	end

	-- Portal: wirbelnde Fläche mit Dornenkranz
	local portal = form("portal", "fluss")
	local portalKrone = form("krone", "streif")
	local portalDornen = {}
	for i = 1, 16 do
		portalDornen[i] = { f = form("dorn", "fluss"), w = i / 16 * 2 * math.pi + rng:NextNumber(-0.12, 0.12), s = rng:NextNumber(1.6, 3.4), k = rng:NextNumber(12, 34) }
	end

	-- Galaxie, die sich am Himmel öffnet
	local galaxie, galaxieSchein, galaxieKern = sprite("galaxie", WEISS, 1.25), sprite("schein", RGB(150, 60, 255), 1.4), sprite("funkel", WEISS, 3)
	-- Schwarzes Loch aus den zerdrückten Planeten
	local loch = teil(KUGEL, V(1, 1, 1), Color3.new(0, 0, 0))
	loch.Material = NEON -- schwarzes Neon bleibt auch im Licht völlig schwarz
	local lochScheibe = form("akkret", "akkret")
	local lochRing, lochStrahl = sprite("photon", RGB(255, 200, 150), 3), sprite("schein", RGB(255, 120, 60), 3)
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
	for i = 1, 58 do
		local art = if i <= 12 then "held" elseif i <= 32 then "hand" else "ziel"
		flammen[i] = {
			f = sprite("flamme" .. (i % 2 + 1), WEISS, 1.6), art = art, w = rng:NextNumber(0, 6.28), h = rng:NextNumber(0, 1),
			d = rng:NextNumber(0.45, 0.85), p = rng:NextNumber(0, 1), g = rng:NextNumber(0.7, 1.35),
		}
	end
	-- Trümmer, die beim Aufladen vom Boden abheben
	local schweben = {}
	for i = 1, 34 do
		local w, r = rng:NextNumber(0, 6.28), rng:NextNumber(20, 52)
		schweben[i] = { f = form("fels", "fluss"), ort = V(math.cos(w) * r, 0, 14 + math.sin(w) * r * 0.8), h = rng:NextNumber(3, 30), s = rng:NextNumber(0.5, 2.3), t0 = rng:NextNumber(5.6, 7.4), dreh = rng:NextNumber(-2, 2) }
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
	local griffWelle = { form("sichel", "streif", GOLD), form("sichel", "streif", RGB(60, 150, 255)), form("sichel", "streif", ROT) }
	local griffBlitz = sprite("funkel", WEISS, 3)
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
	for i = 1, 26 do
		local w = rng:NextNumber(0, 6.28)
		qualm("welt", rng:NextNumber(1.1, 3.6), rng:NextNumber(1.4, 2.4), V(math.cos(w) * 15, 0.5, 24 + math.sin(w) * 15), V(math.cos(w) * 4, rng:NextNumber(2, 7), math.sin(w) * 4), rng:NextNumber(7, 13))
	end
	for i = 1, 34 do -- Fahne am zerrissenen Armende und um die Faust
		local w = rng:NextNumber(0, 6.28)
		qualm("hand", rng:NextNumber(2.2, 10.2), rng:NextNumber(0.7, 1.3), V(math.cos(w) * 5, rng:NextNumber(-32, -14), math.sin(w) * 5), V(math.cos(w) * 5, -4, math.sin(w) * 5), rng:NextNumber(6, 11))
	end
	for i = 1, 26 do
		local w = rng:NextNumber(0, 6.28)
		qualm("hand", rng:NextNumber(7.0, 9.4), rng:NextNumber(0.6, 1.1), V(math.cos(w) * 7, rng:NextNumber(4, 12), math.sin(w) * 5 - 3), V(math.cos(w) * 9, rng:NextNumber(-4, 6), math.sin(w) * 9), rng:NextNumber(6, 10))
	end
	for i = 1, 44 do
		local w, v = rng:NextNumber(0, 6.28), rng:NextNumber(5, 30)
		qualm("ziel", TREFFER + 0.15 + rng:NextNumber(0, 0.9), rng:NextNumber(1.6, 3), V(math.cos(w) * 9, rng:NextNumber(0, 6), math.sin(w) * 9), V(math.cos(w) * v, rng:NextNumber(8, 34) * (1.1 - v / 34), math.sin(w) * v), rng:NextNumber(9, 19))
	end
	for i = 1, 40 do -- Staubwalze am Boden
		local w = i / 40 * 2 * math.pi
		qualm("ziel", TREFFER + 0.05 + i % 3 * 0.05, rng:NextNumber(1.2, 1.8), V(math.cos(w) * 12, 0, math.sin(w) * 12), V(math.cos(w) * 62, 1, math.sin(w) * 62), rng:NextNumber(12, 18))
	end

	-- Einschlag
	local kronen = { form("krone", "streif"), form("krone", "streif", VIOLETT), form("krone", "streif") }
	local wirbel = {}
	for i = 1, 5 do
		wirbel[i] = form("sichel", "streif")
	end
	local saeule = form("saeule", "streif")
	local kuppel = teil(KUGEL, V(1, 1, 1), HEISS)
	local blitz, blitzSchein = sprite("funkel", WEISS, 5), sprite("schein", RGB(255, 50, 60), 3)
	local krater = form("portal", "fluss")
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
		regen[i] = { f = form("linse", nil, ({ GOLD, HEISS, ROT })[i % 3 + 1]), ort = V(rng:NextNumber(-55, 55), 0, rng:NextNumber(-90, 0)), t0 = rng:NextNumber(11.2, 13.4), v = rng:NextNumber(18, 32) }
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
	for i, d in TOENE do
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

	local letzterFluss = -1
	local function zeichne(t: number)
		local handLokal, kralle, spreiz = handLage(t, zielHoehe)
		local hand = basis * handLokal
		local griff = hand * (GRIFF - V(0, 0, 7) * weich(rampe(t, 7.3, 7.6)) * (1 - rampe(t, 7.85, 8.05)))
		local ziel = basis * V(0, zielHoehe, -CFG.ENTFERNUNG)
		local nachT = t - TREFFER
		local flach = basis.Rotation

		-- fließende Texturen, 20-mal pro Sekunde reicht
		if t - letzterFluss > 0.05 then
			letzterFluss = t
			fliesse("fluss", t * (0.12 + 0.35 * rampe(t, 7, 8)))
			fliesse("streif", t * 0.9)
		end

		-- Hand
		local hitze = weich(rampe(t, 7.5, 8.05))
		local weg = if t < 1.7 then 1 else rampe(t, 11.0, 12.1)
		stelleHand(hand, kralle, spreiz, hitze, weg)

		-- Portal
		local auf = raus(rampe(t, 1.0, 1.9)) * (1 - weich(rampe(t, 9.3, 9.8)))
		local pTr = if auf > 0.02 then 0 else 1
		local pm = basis * C(0, 0.12, 24)
		portal(pm * CFrame.Angles(0, t * 1.4, 0), V(17.5 * auf, 1, 17.5 * auf), pTr)
		portalKrone(pm * CFrame.Angles(0, -t * 1.1, 0), V(19 * auf, 6 * auf * (1 + 0.15 * math.sin(t * 6)), 19 * auf), pTr)
		for i, d in portalDornen do
			local x = raus(rampe(t, 1.05 + i % 5 * 0.07, 1.5 + i % 5 * 0.07)) * (1 - rampe(t, 9.3, 9.7))
			local cf = pm * CFrame.Angles(0, d.w, 0) * C(0, d.s * (x - 1) * 2.6, -19) * grad(-d.k, 0, 0)
			d.f(cf, eins(d.s), if x > 0.01 then 0 else 1, 0.1)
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
			local pos = start:Lerp(griff, zug)
			local r = s.r * da * (0.85 + 0.25 * math.sin(t * 5 + s.phase))
			s.f(C(pos) * flach * CFrame.Angles(0, t + s.phase, 0.3 * math.sin(s.phase)), eins(r * (1 - zug * 0.5)), if da <= 0.02 or zug >= 1 then 1 else 0)
			strich(s.s, start:Lerp(griff, math.max(zug - 0.2, 0)), pos, r * 0.8, if zug > 0.01 and zug < 1 then 0 else 1)
		end

		-- Planeten
		local drueck = rein(rampe(t, 7.05, 7.5))
		for i, p in planeten do
			local da = raus(rampe(t, 2.6 + i * 0.1, 3.5 + i * 0.1))
			if da <= 0 or t >= 7.51 then
				p.setzen(basis, 0, 1)
			else
				local frei = basis * (p.ort + V(math.sin(t * 0.9 + i) * 1.2, math.sin(t * 1.3 + i * 2) * 1.2, 0))
				local x = weich(rampe(t, p.greif - (if i <= 3 then 0.12 else 0.55), p.greif + 0.12))
				local w = t * 5 + i * 2 * math.pi / 7
				local halt = hand * (GRIFF + V(math.cos(w) * 4.8, math.sin(w) * 4.4, math.sin(w * 1.3) * 1.6 - 1.5) * (1 - drueck))
				local klein = mix(1, 3.2 / p.r, weich(rampe(t, p.greif - 0.1, p.greif + 0.35))) * mix(1, 0.3, drueck)
				p.setzen(C(frei:Lerp(halt, x)) * flach * grad(24, 0, 16) * CFrame.Angles(0, t * (0.7 + 3 * x), 0), da * klein, 0)
			end
		end

		-- Griff: Sichel peitscht um den Planeten, Blitz
		local gt, go = 9, ziel
		for i, f in griffWelle do
			local a = t - planeten[i].greif
			local x = rampe(a, -0.12, 0.4)
			local ort = basis * planeten[i].ort
			f(C(ort) * flach * grad(70, 0, i * 50) * CFrame.Angles(0, x * 5, 0), eins(8 + 13 * raus(x)) * V(1, 1.6, 1), if x > 0 and x < 1 then rampe(x, 0.65, 1) else 1)
			if a >= 0 and a < 0.3 then
				gt, go = a, ort
			end
		end
		griffBlitz(go, 46 * (1 - rampe(gt, 0, 0.3)), if gt < 0.3 then 0.1 else 1, 20)

		-- Galaxie: öffnet sich, dreht sich, wird in die Hand gesaugt
		local gAuf = raus(rampe(t, 2.0, 3.6))
		local gZug = rein(rampe(t, 6.3, 7.5))
		local gOrt = (basis * V(0, 74, 120)):Lerp(griff, gZug)
		local gGr = 235 * gAuf * (1 - gZug * 0.96)
		local gTr = if t > 2.0 and gZug < 1 then 1 - math.min(gAuf * 1.5, 1) else 1
		galaxieSchein(gOrt, gGr * 1.25, math.max(gTr, 0.45), 0)
		galaxie(gOrt, gGr, gTr, -t * 9 - gZug * 500)
		galaxieKern(gOrt, gGr * 0.24, gTr, 15)

		-- Schwarzes Loch in der Hand
		local lx = raus(rampe(t, 7.46, 7.62)) * (1 - rein(rampe(t, 7.9, 8.08)))
		local lTr = if lx > 0.02 then 0 else 1
		local lGr = 7 * lx * (1 + 0.05 * math.sin(t * 90))
		setze(loch, C(griff), eins(lGr), lTr)
		local lcf = C(griff) * flach * grad(-22, 0, 14)
		lochScheibe(lcf * CFrame.Angles(0, -t * 20, 0), eins(lGr * 0.72), lTr)
		lochRing(griff, lGr * 2.3, lTr, 0)
		-- Schein hinter das Loch schieben, sonst schneidet er die Scheibe
		local hinter = (griff - (workspace.CurrentCamera :: Camera).CFrame.Position).Unit * 20
		lochStrahl(griff + hinter, lGr * 9, if lTr == 1 then 1 else 0.35, 0)

		-- Blitze um Hand und Faust
		for i, b in handBlitze do
			local an2 = (t > 6.4 and t < TREFFER) or (t > 2.0 and t < 3.2 and i <= 3) or (t > 4.45 and t < 6.3 and i <= 2)
			local w = b.w + math.floor(t * 6) * 1.7
			local a = hand * (V(math.cos(w) * 2.4, -6 + i * 1.3, math.sin(w) * 2.4) * S)
			local e = hand * (V(math.cos(w + 1.5) * 4.6, -1 + i * 1.2, math.sin(w + 1.5) * 4.6) * S)
			b.f(a, e, 3.2, 0.9, if an2 then 0 else 1, t + i * 0.37)
		end

		-- Flammen
		local heldAn = rampe(t, 0.5, 1.2) * (1 - rampe(t, 12.2, 13.0))
		for i, f in flammen do
			local a = (t / f.d + f.p) % 1
			local breit, pos = 0, ziel
			if f.art == "held" then
				local rr = 1.1 + 0.5 * f.h
				pos = basis * V(math.cos(f.w) * rr, 0.8 + f.h * 3.2 + a * 2.2, math.sin(f.w) * rr + 0.6)
				breit = 2.5 * f.g * heldAn * math.sin(math.pi * a)
			elseif f.art == "hand" then
				local auf2 = if t > 1.9 and weg <= 0 then 1 else 0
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
			local fort = rein(rampe(t, 9.55, 10.0))
			local pos = basis * (b.ort + V(0, b.h * x - 1.5 + math.sin(t * 2 + b.h) * 0.6, -fort * 90))
			b.f(C(pos) * CFrame.Angles(t * b.dreh, t * b.dreh * 0.7, 0), eins(b.s), if x > 0.01 and fort < 1 then 0 else 1, 0.35)
		end

		-- Lichtflecken
		local flacker = 1 + 0.07 * math.sin(t * 23) + 0.05 * math.sin(t * 37)
		bodenPortal(basis * C(0, 0.1, 24), 88 * auf * flacker, if auf > 0.02 then 0.25 else 1)
		bodenHeld(basis * C(0, 0.14, 0), 15 * heldAn * flacker, if heldAn > 0.02 then 0.3 else 1)
		local unter = hand * V(0, 8, -6)
		local fx = rampe(t, 7.2, 8.0) * (1 - rampe(t, TREFFER - 0.02, TREFFER))
		bodenFaust(C(V(unter.X, basis.Y + 0.18, unter.Z)) * flach, 95 * fx * flacker, if fx > 0.02 then 0.2 else 1)
		local zx = rampe(nachT, 0, 0.15) * (1 - rampe(nachT, 1.6, 3.4))
		bodenZiel(C(ziel + V(0, 0.22, 0)), 150 * zx * flacker, if zx > 0.02 then 0.1 else 1)
		for i, f in wellenRing do
			local x = rampe(nachT, (i - 1) * 0.16, (i - 1) * 0.16 + 0.9)
			f(C(ziel + V(0, 0.3 + i * 0.05, 0)), 20 + 230 * raus(x), if x > 0 and x < 1 then x * x else 1)
		end

		-- Kern in der Hand
		local laden = rampe(t, 6.2, 8.05)
		local puls = 1 + 0.12 * math.sin(t * 40)
		local an1 = (t > 6.2 and t < 7.48) or (t > 7.93 and t < 8.05)
		local nachhall = rampe(t, 8.05, 8.4)
		setze(kern, C(griff), eins(mix(0.6, 5.5, laden) * puls), if an1 then 0 else 1)
		kernSchein(griff, if an1 then mix(8, 38, laden) * puls else 90 * raus(nachhall), if an1 then 0.15 elseif t >= 8.05 then nachhall else 1, 0)
		kernStern(griff, if an1 then mix(6, 50, laden ^ 2) * puls else 130 * (1 - nachhall), if an1 or (t >= 8.05 and nachhall < 1) then 0 else 1, t * 40)
		kernStrahlen(griff, if t < 8.05 then 60 * rampe(t, 7.8, 8.05) * puls else 190 * (1 - nachhall), if t > 7.8 and nachhall < 1 then 0.15 else 1, t * 25)
		-- Linsenstreifen: Griffe, Zerdrücken, Einschlag
		local lsOrt, ls = griff, 0
		for _, e in { { planeten[1].greif, 0.5 }, { planeten[2].greif, 0.5 }, { planeten[3].greif, 0.7 }, { 8.03, 1.5 }, { TREFFER, 2.2 } } do
			if t >= e[1] and t < e[1] + 0.5 then
				ls = e[2] * (1 - rampe(t, e[1], e[1] + 0.5)) ^ 1.5
				lsOrt = if e[1] == TREFFER then ziel + V(0, 8, 0) else griff
			end
		end
		streifen(lsOrt, 150 * ls, if ls > 0.01 then 0 else 1, 0, 2.6 * ls)
		streifenRot(lsOrt, 210 * ls, if ls > 0.01 then 0.25 else 1, 0, 9 * ls)
		for i, s in strahlen do
			local x = rampe(t, 7.8 + i * 0.006, 8.04)
			local d = hand:VectorToWorldSpace(CFrame.Angles(0, 0, t * 0.8) * s.d)
			local l = s.l * raus(x) * (0.85 + 0.15 * math.sin(t * 50 + i))
			strich(s.f, griff + d * 2, griff + d * (2 + l), 0.7 + 1.1 * x, if x > 0 and t < 8.06 then 0 else 1)
		end

		-- Sicheln kreisen um die geladene Faust
		local faust = hand * C(0, 2.7 * S, -1 * S)
		local bahn = raus(rampe(t, 9.45, 9.75)) * (1 - rampe(t, TREFFER - 0.03, TREFFER))
		for i, f in bahnen do
			local cf = faust * grad(i * 47, 0, i * 31) * CFrame.Angles(0, -t * (5 + i * 1.3), 0)
			f(cf, eins((13.5 + i * 2) * bahn) * V(1, 1.3, 1), if bahn > 0.02 then 0 else 1)
		end

		-- Glühende Faust der Figur
		local arm = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
		local faustPos = basis * V(1.5, 3, 0)
		if arm and arm:IsA("BasePart") then
			faustPos = arm.CFrame * V(0, if arm.Name == "Right Arm" then -0.9 else 0, 0)
		end
		local hk = raus(rampe(t, 0.5, 1.4)) * (1 - rampe(t, 12.4, 13.2)) + 0.6 * rampe(t, 8.1, 9.2) * (1 - rampe(t, 9.8, 10.4))
		hk *= 1 + 0.1 * math.sin(t * 30)
		heldSchein(faustPos, hk * 3.6, if hk > 0.03 then 0.45 else 1, 0)
		heldFunkel(faustPos, hk * 3.8, if hk > 0.03 then 0 else 1, t * 60)
		lichtAnker.CFrame = C(faustPos)
		licht.Brightness = hk * 2.5

		-- Geschwindigkeitslinien
		local sx = rampe(t, 9.62, TREFFER)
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
			local x = rampe(nachT, (i - 1) * 0.13, (i - 1) * 0.13 + 1.0)
			local r = 8 + (46 - i * 7) * raus(x)
			local h = (26 + i * 9) * math.sin(math.pi * math.min(x ^ 0.55, 1))
			f(C(ziel) * CFrame.Angles(0, i * 2 + x * 0.7, 0), V(r, math.max(h, 0.1), r), if x > 0 and x < 1 then rampe(x, 0.7, 1) else 1)
		end
		for i, f in wirbel do
			local x = rampe(nachT, i * 0.04, i * 0.04 + 0.75)
			f(C(ziel + V(0, 3 + i * 6, 0)) * grad(i * 23 - 60, 0, i * 37 - 90) * CFrame.Angles(0, i * 1.3 - x * 4, 0), eins(12 + 30 * raus(x)) * V(1, 1.5, 1), if x > 0 and x < 1 then rampe(x, 0.6, 1) else 1)
		end
		for i, g in geysire do
			local t0 = 0.3 + i % 7 * 0.05
			local x = raus(rampe(nachT, t0, t0 + 0.18)) * (1 - weich(rampe(t, 13.0, 14.0)))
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
		blitzSchein(ziel + V(0, 6, 0), 150 * raus(rampe(nachT, 0, 0.3)), if an then rampe(nachT, 0.2, 1.3) * 0.8 + 0.2 + rampe(nachT, 1.2, 1.4) else 1, 0)
		local sb = 13 * raus(rampe(nachT, 0.03, 0.2)) * (1 - weich(rampe(nachT, 0.6, 1.6)))
		saeule(C(ziel) * CFrame.Angles(0, -t * 7, 0), V(sb, 150 * raus(rampe(nachT, 0.03, 0.45)) + 0.1, sb), if an and sb > 0.1 then 0 else 1)

		local ende = weich(rampe(t, 13.3, DAUER - 0.2)) -- alles versinkt wieder
		local kd = 25 * raus(rampe(nachT, 0, 0.2)) * (1 - ende)
		krater(C(ziel + V(0, 0.1, 0)) * CFrame.Angles(0, t * 0.5, 0), V(kd, 1, kd), if an and kd > 0.1 then 0 else 1)
		for i, r in risse do
			local lauf = raus(rampe(nachT, 0, 0.35)) * 4
			local dick = (1.7 + 0.5 * math.sin(t * 9 + i)) * (1 - rampe(t, 12.6, 13.8))
			for k, f in r.f do
				local x = math.clamp(lauf - (k - 1), 0, 1)
				local h = V(0, 0.12, 0)
				local a, b = ziel + r.punkte[k] + h, ziel + r.punkte[k]:Lerp(r.punkte[k + 1], x) + h
				strich(f, a - (b - a) * 0.12, b + (b - a) * 0.12, dick * (1.25 - k * 0.2), if an and x > 0 and dick > 0.05 then 0 else 1)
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
			local lage, fov = kamera(t)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = basis * lage
			cam.FieldOfView = fov

			local st = stimmung(t)
			local hell, kontrast, satt = 0.02 - 0.09 * st, 0.12 + 0.05 * st, 0.18
			for _, b in { { 1.7, 0.25, 7 }, { 4.5, 0.14, 10 }, { 5.25, 0.14, 10 }, { 6.05, 0.2, 10 }, { 8.05, 0.75, 8 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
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
			local bh = 0.08 * weich(rampe(t, 0, 0.5)) * (1 - weich(rampe(t, DAUER - 0.6, DAUER - 0.1)))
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
