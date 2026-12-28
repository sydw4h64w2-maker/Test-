--!strict
-- Sonnenfresser (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local ROT = RGB(255, 168, 32) -- äußerer Rand: Gold
local HEISS = RGB(255, 240, 200) -- innerer, heller Rand
local GLUT = RGB(255, 120, 20) -- Glut in den Ritzen
local DUNKEL = RGB(22, 14, 30) -- Kontur am Tag
local GOLD = RGB(255, 196, 70)
local TIEFGOLD = RGB(255, 138, 30)
local CREME = RGB(255, 246, 220)
local EISBLAU = RGB(90, 205, 255)
local WEISS = RGB(255, 252, 244)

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

type Netz = { v: { Vector3 }, n: { Vector3 }, g: { Vector3 }, uv: { Vector2 }, t: { number } }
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
		uv = table.create(n) :: { Vector2 }, t = table.create(m * 3) :: { number }, g = table.create(n) :: { Vector3 },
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

-- Dicke der Kontur je Form
local RAND: { [string]: number } = {
	segment_huelle = 0.012, schaedel = 0.03, kiefer = 0.03, horn = 0.025, maehne = 0.028, kamm = 0.026, bein = 0.03, krallen = 0.025, schweif = 0.03,
	kristall = 0.02, fels = 0.03, splitter = 0.03, kugel = 0.02,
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

-- Eine Figur aus Körper, Glut in den Ritzen und Kontur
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
	local huelle = if netze[name .. "_huelle"] then name .. "_huelle" else name
	if RAND[huelle] and not ohneRand then
		dazu(vorlage(huelle, RAND[huelle]), farbe or DUNKEL, "rand")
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
			p.Transparency = if t[4] == "rand" and tr > 0.02 then 1 elseif t[4] == "adern" and h < 0.05 then 1 else tr
			if h ~= alteHitze then
				if t[4] == "adern" then
					p.Color = if h < 0.5 then ROT:Lerp(GOLD, h * 2) else GOLD:Lerp(CREME, h * 2 - 1)
				elseif t[4] == "rand" and not farbe then
					p.Color = DUNKEL:Lerp(ROT, h)
				end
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
local LADEN = pose({ root = { 6, -30, 0 }, ra = { 165, 0, 14 }, la = { 50, 0, 26 }, rb = { -14, 0, 12 }, lb = { 20, 0, -12 }, kopf = { 8, 26, 0 }, re = { 30, 0, 0 }, le = { 40, 0, 0 }, tief = { -0.5 } })
local BODEN = pose({ root = { -62, 18, 0 }, ra = { 62, 0, -8 }, la = { -58, 0, -34 }, rb = { 42, 0, 10 }, lb = { -10, 0, -12 }, kopf = { 26, -10, 0 }, tief = { 1.55 }, vor = { 0.8 } })
local OFFEN = pose({ root = { 12, 0, 0 }, ra = { 28, 0, 78 }, la = { 28, 0, -78 }, rb = { -18, 0, 10 }, lb = { 14, 0, -10 }, kopf = { 20, 0, 0 }, tief = { -0.9 } })
local BRUELL = pose({ root = { -14, 0, 0 }, ra = { -34, 0, 48 }, la = { -34, 0, -48 }, rb = { -28, 0, 14 }, lb = { -8, 0, -14 }, kopf = { 22, 0, 0 }, re = { 35, 0, 0 }, le = { 35, 0, 0 }, tief = { 0.4 } })
local HINAUF = pose({ root = { 14, -18, 0 }, ra = { 176, 0, 6 }, la = { -20, 0, -30 }, rb = { -16, 0, 10 }, lb = { 14, 0, -10 }, kopf = { 26, 12, 0 }, tief = { 0.1 } })
local PACKEN = pose({ root = { 4, -10, 0 }, ra = { 150, 0, 6 }, la = { -30, 0, -34 }, rb = { -20, 0, 12 }, lb = { 18, 0, -12 }, kopf = { 16, 8, 0 }, re = { 70, 0, 0 }, tief = { 0.3 } })
local BEFEHL = pose({ root = { -20, 40, 0 }, ra = { 100, 0, -34 }, la = { -50, 0, -26 }, rb = { -34, 0, 10 }, lb = { 36, 0, -10 }, kopf = { 12, -36, 0 }, tief = { 0.45 }, vor = { 1.2 } })
local SCHNIPP = pose({ root = { 0, -20, 0 }, ra = { 118, 0, 10 }, la = { -8, 0, -10 }, rb = { -6, 0, 7 }, lb = { 8, 0, -7 }, kopf = { 4, 18, 0 }, re = { 50, 0, 0 } })
local SCHNAPP = pose({ root = { 0, -14, 0 }, ra = { 92, 0, 4 }, la = { -8, 0, -10 }, rb = { -6, 0, 7 }, lb = { 8, 0, -7 }, kopf = { -4, 12, 0 }, re = { 50, 0, 0 } })
local POSEN: { { any } } = {
	{ 0, STEHEN }, { 0.55, LADEN }, { 0.75, LADEN }, { 0.95, BODEN }, { 1.7, BODEN }, { 2.4, OFFEN }, { 3.5, OFFEN }, { 3.72, BRUELL }, { 4.5, BRUELL },
	{ 4.85, HINAUF }, { 7.3, HINAUF }, { CFG.BISS - 0.1, HINAUF }, { CFG.BISS + 0.05, PACKEN }, { 9.55, PACKEN }, { 9.85, BEFEHL }, { 12.6, BEFEHL }, { 13.3, STEHEN },
	{ 13.5, STEHEN }, { 13.95, SCHNIPP }, { TREFFER - 0.13, SCHNIPP }, { TREFFER - 0.03, SCHNAPP }, { 15.9, SCHNAPP }, { 16.6, STEHEN }, { 99, STEHEN },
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
	local zittern = if t > 3.72 and t < 4.4 then math.sin(t * 90) * 2 else 0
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

-- Der Weg des Drachen ----------------------------------------------------------
-- Ein einziger langer Pfad. Der Kopf wandert darauf entlang, der Körper folgt genau derselben Spur.
local SONNE = V(0, 104, 64)
local BISS: number, FROST: number = CFG.BISS, CFG.ERSTARREN
local DS = 3.0 -- Größe des Drachen
local GLIEDER, ABSTAND = 72, 1.95
local z = -CFG.ENTFERNUNG
local PFAD = {
	V(0, -190, 19), V(0, -120, 19), V(0, -60, 19), V(0, -14, 19), V(0, 12, 19), -- 5: bricht aus dem Boden
	V(-13, 20, 10), V(-17, 16, -5), V(-3, 13, -17), V(14, 14, -10), V(17, 18, 6), V(3, 23, 17), V(-13, 27, 8), -- 12: Spirale um die Figur
	V(-11, 28, -6), V(-2, 23.5, -13), V(1, 20, -19), -- 15: brüllt über der Figur
	V(7, 22, -30), V(22, 34, -32), V(33, 54, -12), V(34, 78, 22), -- 19: steigt auf
	V(29, 100, 52), V(18, 126, 60), V(-6, 133, 62), V(-28, 116, 62), V(-27, 90, 60), V(-6, 76, 54), V(17, 82, 46), V(24, 99, 44), -- 27: um die Sonne
	V(16, 109, 45), V(6, 107, 49), -- 29: der Biss
	V(-3, 101, 54), V(-17, 88, 46), V(-20, 66, 26), V(-9, 42, 8), V(0, 29, -10), -- 34: über die Figur hinweg
	V(5, 32, -28), V(9, 52, -42), V(4, 72, -50), V(-4, 78, z + 2), V(-8, 62, z - 9), V(-5, 36, z - 7), V(0, 14, z), V(0, -4, z + 1), V(0, -40, z + 1), V(0, -90, z + 1),
}
type Probe = { p: Vector3, s: number, hoch: Vector3, vor: Vector3 }
local PROBEN: { Probe } = {}
local MARKE: { number } = {} -- zurückgelegter Weg an jedem Punkt von PFAD
do
	local s = 0
	local hoch = V(0, 0, -1)
	for i = 1, #PFAD - 1 do
		local a, b, c, d = PFAD[math.max(i - 1, 1)], PFAD[i], PFAD[i + 1], PFAD[math.min(i + 2, #PFAD)]
		MARKE[i] = s
		for k = 0, 11 do
			local x = k / 12
			local p = (b * 2 + (c - a) * x + (a * 2 - b * 5 + c * 4 - d) * x ^ 2 + (b * 3 - a - c * 3 + d) * x ^ 3) * 0.5
			local letzte = PROBEN[#PROBEN]
			local vor = V(0, 1, 0)
			if letzte then
				vor = (p - letzte.p).Unit
				s += (p - letzte.p).Magnitude
				-- Rücken dreht sich sanft nach oben, kippt aber nie
				local auf = V(0, 1, 0)
				hoch += (auf - vor * vor:Dot(auf)) * 0.12
			end
			hoch = (hoch - vor * hoch:Dot(vor)).Unit
			table.insert(PROBEN, { p = p, s = s, hoch = hoch, vor = vor })
		end
	end
	MARKE[#PFAD] = s
end

local function aufPfad(s: number): (Vector3, Vector3, Vector3)
	local lo, hi = 1, #PROBEN
	while hi - lo > 1 do
		local m = (lo + hi) // 2
		if PROBEN[m].s <= s then
			lo = m
		else
			hi = m
		end
	end
	local a, b = PROBEN[lo], PROBEN[hi]
	local x = math.clamp((s - a.s) / math.max(b.s - a.s, 1e-6), 0, 1)
	return a.p:Lerp(b.p, x), a.vor:Lerp(b.vor, x).Unit, a.hoch:Lerp(b.hoch, x).Unit
end

-- {Zeit, Weg des Kopfes}; dazwischen läuft er weich ohne Ruckeln
local LAUF: { { number } } = {
	{ 0, MARKE[3] }, { 1.55, MARKE[4] }, { 2.0, MARKE[5] + 6 }, { 3.55, MARKE[14] }, { 3.75, MARKE[15] - 1 }, { 4.6, MARKE[15] + 4 },
	{ 5.9, MARKE[20] }, { 7.15, MARKE[27] }, { 7.45, MARKE[28] + 2 }, { BISS, MARKE[29] + 2 }, { 9.3, MARKE[30] + 8 },
	{ 10.5, MARKE[34] }, { 11.35, MARKE[37] + 6 }, { 11.98, MARKE[42] }, { 12.2, MARKE[42] + 9 }, { 99, MARKE[42] + 9.01 },
}
local STEIGUNG: { number } = {}
for i = 1, #LAUF do
	local vor = if i > 1 then (LAUF[i][2] - LAUF[i - 1][2]) / (LAUF[i][1] - LAUF[i - 1][1]) else 0
	local nach = if i < #LAUF then (LAUF[i + 1][2] - LAUF[i][2]) / (LAUF[i + 1][1] - LAUF[i][1]) else 0
	STEIGUNG[i] = if vor * nach <= 0 then 0 else 2 * vor * nach / (vor + nach)
end
local function kopfWeg(t: number): number
	local i = 1
	while i < #LAUF - 1 and LAUF[i + 1][1] <= t do
		i += 1
	end
	local a, b = LAUF[i], LAUF[i + 1]
	local h = b[1] - a[1]
	local x = math.clamp((t - a[1]) / h, 0, 1)
	return a[2] * (1 + 2 * x) * (1 - x) ^ 2 + STEIGUNG[i] * h * x * (1 - x) ^ 2 + b[2] * x * x * (3 - 2 * x) + STEIGUNG[i + 1] * h * x * x * (x - 1)
end

-- Lage auf dem Pfad mit Schlängeln: schaut nach vorne, Rücken oben
local function drachenLage(s: number, t: number, hub: number): CFrame
	local p, vor, hoch = aufPfad(s)
	local quer = vor:Cross(hoch)
	local w = s * 0.11 - math.min(t, FROST) * 3.4
	p += (quer * math.sin(w) + hoch * math.cos(w * 0.8) * 0.6) * hub
	return CFrame.fromMatrix(p, quer, hoch, -vor)
end

-- Maul: 0 zu, 1 weit offen
local MAUL: { { number } } = {
	{ 0, 0.1 }, { 1.6, 0.5 }, { 2.4, 0.3 }, { 3.5, 0.15 }, { 3.72, 1 }, { 4.35, 0.95 }, { 4.65, 0.2 }, { 6.6, 0.25 }, { 7.3, 1.15 }, { BISS - 0.07, 1.2 }, { BISS, 0 },
	{ 9.6, 0.05 }, { 10.3, 0.7 }, { 11.2, 0.35 }, { 11.7, 1 }, { 99, 1 },
}
local function maulOffen(t: number): number
	for i = 1, #MAUL - 1 do
		if t < MAUL[i + 1][1] then
			return mix(MAUL[i][2], MAUL[i + 1][2], weich(rampe(t, MAUL[i][1], MAUL[i + 1][1])))
		end
	end
	return 1
end

-- Kamera: {Start, Ende, von, bis, Blick von, Blick bis, FOV von, FOV bis, wie stark sie dem Kopf folgt}
local KAMERA: { { any } } = {
	{ 0, 1.0, V(4.2, 3.4, -9.5), V(2.8, 1.5, -7.5), V(0, 3.4, 0), V(0, 2.2, 0), 56, 50, 0 },
	{ 1.0, 2.15, V(-5, 1.2, -13), V(-8, 2, -23), V(0, 5, 6), V(0, 13, 8), 66, 72, 0 },
	{ 2.15, 3.45, V(-16, 5, -30), V(15, 7, -34), V(0, 12, 2), V(0, 15, 0), 70, 66, 0 },
	{ 3.45, 4.65, V(5, 9, -43), V(2.5, 10, -39), V(0, 18, -14), V(0, 18.5, -16), 48, 42, 0.25 },
	{ 4.65, 6.1, V(-7, 1.6, -19), V(-10, 2.5, -24), V(2, 18, 0), V(6, 58, 40), 72, 76, 0.55 },
	{ 6.1, 7.3, V(-46, 78, -34), V(-22, 88, -44), SONNE, SONNE, 66, 58, 0.1 },
	{ 7.3, BISS + 0.12, V(-22, 100, 26), V(-15, 102, 36), V(3, 105, 57), V(4, 106, 54), 62, 56, 0.2 },
	{ BISS + 0.12, 9.45, V(-5, 1.1, -21), V(-3.5, 1.2, -18), V(0, 34, 20), V(0, 32, 20), 84, 80, 0 },
	{ 9.45, 10.85, V(4.5, 2.2, -26), V(3, 2.6, -31), V(-3, 26, 10), V(0, 17, 0), 76, 72, 0.2 },
	{ 10.85, 12.0, V(-88, 24, z + 6), V(-96, 30, z + 2), V(0, 40, z + 16), V(0, 36, z + 6), 60, 58, 0 },
	{ 12.0, 12.5, V(25, 3.4, z - 7), V(23.5, 3.6, z - 5.5), V(14, 3.6, z + 4), V(14, 4.6, z + 4), 60, 54, 0 },
	{ 12.5, 13.05, V(24, 4, z - 40), V(29, 5, z - 46), V(0, 22, z), V(-2, 26, z + 6), 72, 76, 0 },
	{ 13.05, 13.85, V(62, 12, z - 34), V(50, 17, z - 46), V(0, 34, z + 14), V(0, 36, z + 14), 66, 62, 0 },
	{ 13.85, 14.3, V(4.4, 4.6, -7.2), V(3.6, 4.7, -6.2), V(0.9, 4.2, 0), V(1.0, 4.4, 0), 50, 44, 0 },
	{ 14.3, 15.65, V(-82, 9, z - 18), V(-100, 22, z - 8), V(0, 27, z + 4), V(0, 40, z - 22), 66, 72, 0 },
	{ 15.65, 99, V(4.5, 3.4, 10), V(3.4, 5, 20), V(0, 9, -30), V(0, 11, -40), 60, 64, 0 },
}
local STOESSE = { { 0.95, 1.3, 7 }, { 1.62, 2.4, 3.5 }, { 3.72, 1.6, 2.2 }, { BISS, 3.2, 9 }, { 11.98, 2.6, 4 }, { TREFFER, 3.2, 2.6 } }

local function kamera(t: number, kopf: Vector3, hoch: boolean): (CFrame, number)
	local k = KAMERA[#KAMERA]
	for _, s in KAMERA do
		if t >= s[1] and t < s[2] then
			k = s
			break
		end
	end
	local x = weich(rampe(t, k[1], math.min(k[2], DAUER)))
	local auge = (k[3] :: Vector3):Lerp(k[4], x)
	local fov = mix(k[7], k[8], x)
	local blick = (k[5] :: Vector3):Lerp(k[6], x):Lerp(kopf, k[9])
	if hoch then
		local neu = blick + (auge - blick) * 1.1
		auge = V(neu.X, math.max(neu.Y, 1.1), neu.Z)
		fov = math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * 1.4)), 100)
	end
	local cf = CFrame.lookAt(auge, blick)
	local w = 0.5 * rampe(t, 1.0, 1.6) * (1 - rampe(t, 1.8, 2.2)) + 0.6 * rampe(t, 7.2, BISS) * (if t < BISS then 1 else 0)
	for _, s in STOESSE do
		if t > s[1] then
			w += s[2] * math.exp(-(t - s[1]) * s[3])
		end
	end
	local schuettel = CFrame.Angles(math.sin(t * 71) * w * 0.012, math.sin(t * 59 + 1) * w * 0.012, math.sin(t * 47 + 2) * w * 0.01)
	return cf * schuettel * C(math.sin(t * 67) * w * 0.12, math.sin(t * 79) * w * 0.12, 0), fov
end

-- Töne aus Studios eigenen Dateien, falls kein eigener Soundtrack eingetragen ist
local KNALL_TON, WUSCH_TON = "rbxasset://sounds/impact_explosion_03.mp3", "rbxasset://sounds/Rocket whoosh 01.wav"
local TOENE: { { any } } = {
	{ 0.95, KNALL_TON, 1.2, 0.6 }, { 1.62, KNALL_TON, 0.6, 1.2 }, { 2.1, WUSCH_TON, 0.6, 0.8 }, { 3.72, KNALL_TON, 0.4, 1 }, { 4.7, WUSCH_TON, 0.7, 0.8 },
	{ BISS, KNALL_TON, 0.7, 1.3 }, { 10.0, WUSCH_TON, 0.6, 1 }, { 11.98, KNALL_TON, 0.8, 1.2 }, { TREFFER, KNALL_TON, 0.6, 1.5 },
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
	local rng = Random.new(7)
	local eigene = char == ich.Character and CFG.KAMERA
	local meine = Instance.new("Folder")
	meine.Name = "SonnenfresserEffekte"
	buehne = meine
	local ziel = basis * V(0, zielHoehe, z)
	local loch = basis * V(0, 0, 19)
	local flach = basis.Rotation

	-- Drache
	local schaedel, kiefer = form("schaedel", "schuppen"), form("kiefer", "schuppen")
	local zahnO, zahnU = form("zahn_oben", "elfenbein"), form("zahn_unten", "elfenbein")
	local horn, maehne, schweif = form("horn", "gold"), form("maehne", "maehne"), form("schweif", "maehne")
	local augen = { teil(KUGEL, eins(1), RGB(255, 240, 120)), teil(KUGEL, eins(1), RGB(255, 240, 120)) }
	local unterMaul = teil(KUGEL, eins(1), RGB(150, 18, 24))
	unterMaul.Material = GLATT
	local nuestern = {}
	local pupillen, lider = {}, {}
	for i = 1, 2 do
		pupillen[i] = teil(KUGEL, eins(1), RGB(12, 4, 10))
		lider[i] = teil(KUGEL, eins(1), RGB(40, 10, 12))
		nuestern[i] = teil(KUGEL, eins(1), RGB(16, 6, 12))
		nuestern[i].Material = GLATT
		pupillen[i].Material, lider[i].Material = GLATT, GLATT
	end
	local augenSchein = { sprite("schein", RGB(255, 200, 40), 3), sprite("schein", RGB(255, 200, 40), 3) }
	local rachen, zunge = teil(KUGEL, eins(1), RGB(120, 10, 14)), teil(KUGEL, eins(1), RGB(255, 78, 70))
	rachen.Material, zunge.Material = GLATT, GLATT
	local maulGlut, maulKern = sprite("schein", RGB(255, 170, 40), 3), sprite("schein", RGB(255, 245, 210), 3)
	local koerper, eisKoerper, dicke = {}, {}, {}
	for i = 1, GLIEDER do
		koerper[i] = { form("segment", "schuppen"), form("bauch", "bauch"), form("kamm", "maehne") }
		eisKoerper[i] = { form("segment", "eisschuppen", EISBLAU), form("bauch", "eisschuppen", EISBLAU), form("kamm", "eis", EISBLAU) }
		dicke[i] = DS * mix(0.8, 1, rampe(i, 1, 15)) * (1 - 0.8 * rampe(i, 40, GLIEDER) ^ 1.3)
	end
	local innen = {} -- Sonnenlicht, das im Bauch wandert
	for i = 1, 27 do
		innen[i] = sprite("schein", if i % 2 == 0 then RGB(255, 200, 80) else RGB(255, 150, 40), 2.6)
	end
	local eisGlanz = {}
	for i = 1, 14 do
		eisGlanz[i] = sprite("schein", RGB(110, 210, 255), 2)
	end
	local eisKopf, eisKiefer, eisHorn, eisMaehne = form("schaedel", "eisschuppen", EISBLAU), form("kiefer", "eisschuppen", EISBLAU), form("horn", "eis", EISBLAU), form("maehne", "eis", EISBLAU)
	local beine = {}
	for i, g in { 14, 14, 41, 41 } do
		beine[i] = { f = form("bein", "schuppen"), eis = form("bein", "eisschuppen", EISBLAU), kr = form("krallen", "elfenbein"), g = g, seite = if i % 2 == 0 then 1 else -1 }
	end
	-- Barthaare und Mähnenbänder wehen hinterher
	local haare = {}
	for i = 1, 10 do
		local glieder = {}
		for k = 1, 12 do
			glieder[k] = form("linse", nil, if i <= 2 then GOLD else ({ GOLD, HEISS, TIEFGOLD })[i % 3 + 1], i > 2)
		end
		local w = (i - 2) / 8 * math.pi * 2
		haare[i] = {
			f = glieder, seite = if i % 2 == 0 then 1 else -1, bart = i <= 2, w = w,
			an = if i <= 2 then V(0, -0.05, -2.45) else V(math.sin(w) * 0.75, 0.2 + math.cos(w) * 0.75, 0.9), l = if i <= 2 then 1.15 else 1.0 + i % 3 * 0.25,
		}
	end

	-- Sonne, Finsternis, Nacht
	local sonne = form("kugel", "sonne", RGB(255, 190, 60))
	local korona, korona2, sonnenSchein = sprite("strahlen", RGB(255, 200, 90), 3), sprite("strahlen", RGB(255, 240, 190), 2), sprite("schein", RGB(255, 190, 80), 3)
	local sonnenGlanz, sonnenKern = sprite("schein", RGB(255, 206, 90), 2.4), sprite("schein", RGB(255, 250, 225), 2.4)
	local finsternis, finsterSchein = sprite("finsternis", WEISS, 1.15), sprite("schein", RGB(255, 120, 40), 1.2)
	local finsterRand = sprite("ring", RGB(255, 170, 60), 3)
	local nacht = form("himmel", nil, RGB(6, 9, 30), true)
	local sterne = {}
	for i = 1, 130 do
		local w, h = rng:NextNumber(0, 2 * math.pi), math.asin(rng:NextNumber(0.03, 0.95))
		sterne[i] = {
			f = form("stern", nil, ({ WEISS, RGB(170, 210, 255), RGB(255, 226, 170) })[i % 3 + 1], true), g = rng:NextNumber(0.35, 1.3) * (if i % 9 == 0 then 1.9 else 1), p = rng:NextNumber(0, 6),
			ort = V(math.cos(w) * math.cos(h), math.sin(h), math.sin(w) * math.cos(h)) * 330,
		}
	end
	local lichter = {}
	for i = 1, 7 do
		local w = i / 7 * 2 * math.pi + 0.3
		lichter[i] = { f = sprite("polarlicht", RGB(60, 255, 170), 1.7), g = sprite("polarlicht", RGB(120, 80, 255), 1.5), ort = V(math.cos(w) * 290, 84 + i % 3 * 26, math.sin(w) * 290), b = 300 + i % 3 * 60, p = i }
	end
	local wolken = {}
	for i = 1, 30 do
		local w = i / 15 * 2 * math.pi
		local um = i <= 15 -- Kranz um die Sonne, der Rest zieht mit dem Aufstieg vorbei
		local r = rng:NextNumber(30, 50)
		wolken[i] = {
			f = sprite("wolke" .. (i % 2 + 1), WEISS, 1.05), t0 = if um then 5.2 + rng:NextNumber(0, 0.7) else 4.4 + rng:NextNumber(0, 1),
			ort = if um then SONNE + V(math.cos(w) * r, math.sin(w) * r * 0.8 - 6, rng:NextNumber(4, 26)) else V(rng:NextNumber(20, 60) * (if i % 2 == 0 then 1 else -1), rng:NextNumber(34, 84), rng:NextNumber(20, 80)),
			g = rng:NextNumber(20, 36), v = rng:NextNumber(-2.5, 2.5),
		}
	end
	-- Sonnenfeuer, das ins Maul gesaugt wird
	local feuer = {}
	for i = 1, 60 do
		feuer[i] = { f = form("linse", nil, ({ GOLD, CREME, TIEFGOLD })[i % 3 + 1], true), d = V(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)).Unit, t0 = 7.25 + rng:NextNumber(0, 0.45), g = rng:NextNumber(0.6, 1.7) }
	end

	-- Eigene Bühne: Abendhimmel, Berge im Dunst, Arena mit Säulen (nur in der Cutscene des Angreifers)
	local mitBuehne = eigene and CFG.BUEHNE and math.abs(zielHoehe) < 1
	local abend: Form?
	local milch, berge, saeulen = {}, {}, {}
	local bodenScheibe: Part?
	local arena: ((CFrame, number, number) -> ())?
	local arena2: ((CFrame, number, number) -> ())?
	if mitBuehne then
		abend = form("himmel", "abend", nil, true)
		for i = 1, 5 do
			milch[i] = sprite("milch", if i % 2 == 0 then RGB(150, 170, 255) else RGB(235, 190, 255), 1.1)
		end
		for i = 1, 26 do
			local fern = i > 13
			local w = i / 13 * 2 * math.pi + (if fern then 0.27 else 0) + rng:NextNumber(-0.1, 0.1)
			berge[i] = { f = sprite("berg" .. (i % 2 + 1), WEISS, 1), fern = fern, w = w, r = if fern then 405 else 320, b = rng:NextNumber(170, 250), h = rng:NextNumber(95, 170) * (if fern then 1.35 else 1), t0 = rng:NextNumber(0, 0.5) }
		end
		local b = teil(Enum.PartType.Cylinder, V(1, 1, 1), RGB(34, 38, 60))
		b.Material = GLATT
		b.Reflectance = 0.08
		bodenScheibe = b
		arena, arena2 = bodenbild("arena", RGB(255, 190, 90), 1.5, true), bodenbild("arena", RGB(255, 170, 90), 1, true)
		for i = 1, 14 do
			local teileS = {}
			for k, d in { { 5.5, 44, 22, RGB(120, 22, 30) }, { 8.5, 4, 2, RGB(66, 60, 84) }, { 6.4, 1.6, 9, RGB(232, 176, 70) }, { 6.4, 1.6, 38, RGB(232, 176, 70) }, { 8.6, 3, 45, RGB(232, 176, 70) }, { 11, 1.4, 47, RGB(30, 92, 84) } } do
				local p = teil(Enum.PartType.Cylinder, V(1, 1, 1), d[4] :: Color3)
				p.Material, p.CastShadow = GLATT, true
				teileS[k] = { p = p, d = d[1] :: number, h = d[2] :: number, y = d[3] :: number }
			end
			saeulen[i] = { t = teileS, w = (i - 0.5) / 14 * 2 * math.pi, l = sprite("schein", RGB(255, 170, 70), 2.4), k = teil(KUGEL, eins(1), RGB(255, 214, 130)) }
		end
	end

	-- Boden: Risse aus Gold, Loch, Platten
	local bodenFarbe = RGB(52, 56, 82)
	local strahl = RaycastParams.new()
	strahl.FilterType = Enum.RaycastFilterType.Exclude
	strahl.FilterDescendantsInstances = { char, meine }
	local unter = workspace:Raycast(basis * V(0, 3, 19), V(0, -12, 0), strahl)
	if not mitBuehne and unter and unter.Instance:IsA("BasePart") then
		bodenFarbe = unter.Instance.Color
	end
	local lochDunkel, lochDunkel2 = teil(Enum.PartType.Cylinder, V(1, 1, 1), RGB(10, 6, 4)), teil(Enum.PartType.Cylinder, V(1, 1, 1), RGB(4, 14, 34))
	local lochRand, zielRand = bodenbild("ring", RGB(255, 180, 50), 3), bodenbild("ring", RGB(90, 210, 255), 3)
	local lochSchein, heldSchein, zielSchein = bodenbild("schein", RGB(255, 170, 40), 2.4), bodenbild("schein", RGB(255, 190, 70), 2.2), bodenbild("schein", RGB(90, 200, 255), 2)
	local frost = bodenbild("frost", WEISS, 1.3)
	local risse = {}
	for i = 1, 20 do
		local zumLoch = i <= 6
		local p = V(0, 0, 0)
		local w = i / 14 * 2 * math.pi
		local punkte = { p }
		for k = 1, 5 do
			w += rng:NextNumber(-0.5, 0.5)
			p = if zumLoch then V(math.sin(k * 2.1 + i * 1.7) * (if k < 5 then 1.4 + i * 0.25 else 0), 0, k / 5 * 12) else p + V(math.cos(w), 0, math.sin(w)) * rng:NextNumber(1.2, 3.4)
			punkte[k + 1] = p
		end
		local f = {}
		for k = 1, 5 do
			f[k] = form("linse", nil, if i % 2 == 0 then GOLD else CREME)
		end
		risse[i] = { f = f, p = punkte, zumLoch = zumLoch }
	end
	local platten = {}
	for i = 1, 52 do
		local hinten = i <= 28
		local n = if hinten then 14 else 12
		local reihe = if (i - (if hinten then 0 else 28)) <= n then 1 else 2
		local p = teil(BLOCK, V(1, 1, 1), bodenFarbe:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.18)))
		p.Material = GLATT
		platten[i] = {
			p = p, hinten = hinten, w = i / n * 2 * math.pi + rng:NextNumber(-0.1, 0.1), r = (if reihe == 1 then 6.4 else 10.5) + rng:NextNumber(-0.6, 1.2),
			s = V(rng:NextNumber(2.6, 4), rng:NextNumber(0.8, 1.5), rng:NextNumber(3, 5)), k = rng:NextNumber(28, 66) / reihe ^ 0.6,
			t0 = (if hinten then 1.6 else 11.95) + (reihe - 1) * 0.06 + rng:NextNumber(0, 0.04), dreh = rng:NextNumber(-20, 20),
		}
	end
	local brocken = {}
	for i = 1, 46 do
		local w = rng:NextNumber(0, 6.28)
		brocken[i] = { f = form("fels", "fels", GOLD), v = V(math.cos(w) * rng:NextNumber(4, 24), rng:NextNumber(22, 60), math.sin(w) * rng:NextNumber(4, 24)), s = rng:NextNumber(0.4, 1.3), dreh = rng:NextNumber(2, 7) }
	end

	-- Kristalle: Kranz am Boden, auf dem Drachen, um die Gegner
	local kristalle = {}
	for i = 1, 62 do
		local w = i * 2.39996
		local r = 7 + 31 * math.sqrt(i / 62)
		kristalle[i] = { f = form("kristall", "eis", EISBLAU), w = w, r = r, s = rng:NextNumber(1.1, 2.6) * (1.25 - 0.4 * r / 38), k = rng:NextNumber(4, 30), y = rng:NextNumber(0, 6), t0 = 12.02 + r * 0.013 }
	end
	local ruecken = {}
	for i = 1, 34 do
		ruecken[i] = { f = form("kristall", "eis", EISBLAU), g = math.floor(3 + i * 1.95), w = rng:NextNumber(-110, 110), s = rng:NextNumber(0.5, 1.15) }
	end
	local splitter = {}
	for i = 1, 190 do
		local w = rng:NextNumber(0, 6.28)
		splitter[i] = {
			f = form("splitter", "eis", EISBLAU, i % 3 ~= 0), g = (i - 1) % GLIEDER + 1, s = rng:NextNumber(0.8, 2.6), dreh = rng:NextNumber(2, 9),
			v = V(math.cos(w), rng:NextNumber(-0.2, 1.1), math.sin(w)) * rng:NextNumber(14, 58),
		}
	end
	local glitzer = {}
	for i = 1, 70 do
		glitzer[i] = { f = form("stern", nil, ({ CREME, RGB(170, 230, 255), GOLD })[i % 3 + 1], true), ort = V(rng:NextNumber(-60, 60), 0, rng:NextNumber(-105, 6)), t0 = rng:NextNumber(14.7, 16.4), v = rng:NextNumber(9, 17), p = rng:NextNumber(0, 6) }
	end
	local opfer: { { f: Form, teil: BasePart, lage: CFrame? } } = {}
	for _, m in workspace:GetDescendants() do
		if m:IsA("Humanoid") and m.Parent and m.Parent ~= char then
			local w = m.Parent:FindFirstChild("HumanoidRootPart")
			if w and w:IsA("BasePart") and #opfer < 14 then
				table.insert(opfer, { f = form("kristall", "eis", EISBLAU), teil = w, lage = nil })
			end
		end
	end

	-- Staub: {Startzeit, Dauer, Ort, Flug, Größe}
	local staub = {}
	local function puste(t0: number, dauer: number, ort: Vector3, flug: Vector3, gross: number, farbe: Color3)
		table.insert(staub, { f = sprite("staub" .. (#staub % 2 + 1), farbe, 1), t0 = t0, d = dauer, o = ort, v = flug, g = gross, r = rng:NextNumber(0, 360), w = rng:NextNumber(-40, 40) })
	end
	for i = 1, 34 do
		local w, v = i / 34 * 2 * math.pi, rng:NextNumber(8, 30)
		puste(1.62 + rng:NextNumber(0, 0.12), rng:NextNumber(0.6, 1.2), loch + V(math.cos(w) * 6, 0, math.sin(w) * 6), V(math.cos(w) * v, rng:NextNumber(1, 14), math.sin(w) * v), rng:NextNumber(5, 10), RGB(255, 236, 208))
	end
	for i = 1, 30 do
		local w = i / 30 * 2 * math.pi
		puste(11.98 + i % 3 * 0.03, rng:NextNumber(0.4, 0.7), ziel + V(math.cos(w) * 7, 0, math.sin(w) * 7), V(math.cos(w) * 34, 1, math.sin(w) * 34), rng:NextNumber(4, 7), RGB(205, 232, 255))
	end
	for i = 1, 60 do
		local w, v = rng:NextNumber(0, 6.28), rng:NextNumber(14, 60)
		puste(TREFFER + rng:NextNumber(0, 0.15), rng:NextNumber(0.7, 1.3), ziel + V(math.cos(w) * 8, rng:NextNumber(0, 6), math.sin(w) * 8), V(math.cos(w) * v, rng:NextNumber(0, 16), math.sin(w) * v), rng:NextNumber(9, 17), RGB(222, 240, 255))
	end

	-- Knalleffekte
	local wellen = {}
	for i, d in { { 0.95, 26, "g", 0.5 }, { 1.62, 60, "l", 0.7 }, { 1.72, 90, "l", 0.8 }, { 11.98, 110, "z", 0.8 }, { TREFFER, 230, "z", 1.1 }, { TREFFER + 0.12, 170, "z", 1.1 } } do
		wellen[i] = { f = bodenbild("ring", if i <= 3 then RGB(255, 200, 90) else RGB(150, 225, 255), 2.6), t0 = d[1] :: number, g = d[2] :: number, d = d[4] :: number, ort = if d[3] == "g" then basis.Position elseif d[3] == "l" then loch else ziel }
	end
	local bruellRinge = {}
	for i = 1, 5 do
		bruellRinge[i] = sprite("ring", if i % 2 == 0 then CREME else GOLD, 2)
	end
	local blitz, blitzStrahl, blitzSchein = sprite("funkel", WEISS, 4), sprite("strahlen", RGB(255, 230, 170), 4), sprite("schein", RGB(255, 210, 120), 3)
	local schnippFunkel, schnippSchein = sprite("funkel", WEISS, 3), sprite("schein", RGB(140, 220, 255), 3)
	local faustSchein, faustFunkel = sprite("schein", RGB(255, 190, 60), 3), sprite("funkel", CREME, 3)
	local lichtSaeule = {}
	for i = 1, 9 do
		lichtSaeule[i] = form("linse", nil, if i % 2 == 0 then GOLD else CREME, true)
	end
	local linie = {}
	for i = 1, 36 do
		linie[i] = { f = form("linse", nil, if i % 3 == 0 then CREME else GOLD, true), w = rng:NextNumber(0, 6.28), r = rng:NextNumber(7, 16), v = rng:NextNumber(0, 40), l = rng:NextNumber(10, 26) }
	end
	local funken = {}
	for i = 1, 40 do
		funken[i] = { f = form("linse", nil, if i % 2 == 0 then GOLD else CREME, true), t0 = rng:NextNumber(0.2, 1.5), w = rng:NextNumber(0, 6.28), r = rng:NextNumber(1.8, 6) }
	end
	local lichtAnker = teil(BLOCK, V(0.2, 0.2, 0.2), WEISS)
	local licht = Instance.new("PointLight")
	licht.Color = RGB(255, 190, 80)
	licht.Range = 40
	licht.Brightness = 0
	licht.Parent = lichtAnker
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

	local tagHell, tagAmbient, tagAussen, tagTon = Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top

	local function zeichneBuehne(t: number, finster: number)
		if abend then
			abend(basis * C(0, -6, 0), eins(640), 0)
		end
		local mitte = basis * V(0, 0, z / 2)
		for i, m in milch do
			local x = weich(rampe(t, BISS + 0.6, 9.4)) * (1 - rampe(t, TREFFER, TREFFER + 0.5))
			local w = (i - 3) * 0.55 + 1.75
			m(basis * (V(math.cos(w) * 0.95, 0.62 + 0.18 * math.sin(i * 1.3), math.sin(w)) * 340), 330, if x > 0.02 then 1 - 0.42 * x else 1, 24, 190)
		end
		for _, b in berge do
			local x = 1
			local tag = if b.fern then RGB(236, 184, 178) else RGB(196, 160, 186)
			local nachtF = if b.fern then RGB(44, 62, 118) else RGB(24, 34, 74)
			b.f(mitte + V(math.cos(b.w) * b.r, b.h * 0.5 * x - 8, math.sin(b.w) * b.r), b.b, if x > 0.02 then 0 else 1, 0, math.max(b.h * x, 1), tag:Lerp(nachtF, finster))
		end
		if bodenScheibe then
			setze(bodenScheibe, C(basis.Position + V(0, 0.01, 0)) * grad(0, 0, 90), V(0.08, 1240, 1240), 0)
		end
		local a = raus(rampe(t, 0.95, 1.9))
		local puls = 0.5 * math.exp(-math.max(t - 1.0, 0) * 1.6) + 0.35 * math.exp(-math.max(t - BISS, 0) * 1.5) * (if t > BISS then 1 else 0)
		if arena and arena2 then
			arena(C(basis * V(0, 0.22, 0)) * basis.Rotation * CFrame.Angles(0, t * 0.05, 0), 84 * a, if a > 0.02 then 0.42 - 0.4 * math.min(puls, 0.9) else 1)
			arena2(C(mitte + V(0, 0.16, 0)) * basis.Rotation * CFrame.Angles(0, -t * 0.02, 0), 330, 0.74)
		end
		for i, s in saeulen do
			local x = 1
			local ort = mitte + V(math.cos(s.w) * 142, 48 * (x - 1), math.sin(s.w) * 142)
			for _, p in s.t do
				setze(p.p, C(ort + V(0, p.y, 0)) * grad(0, 0, 90), V(p.h, p.d, p.d), if x > 0.02 then 0 else 1)
			end
			setze(s.k, C(ort + V(0, 50.5, 0)), eins(5), if x > 0.02 then 0 else 1)
			s.l(ort + V(0, 50.5, 0), 26 + 2 * math.sin(t * 9 + i * 2), if x > 0.02 then 0.45 else 1, 0)
		end
	end

	local function zeichne(t: number)
		local nachT = t - TREFFER
		local eisT = math.min(t, FROST + 0.1)
		local finster = rampe(t, BISS, BISS + 0.75) * (1 - rampe(t, TREFFER + 0.35, TREFFER + 1.5))
		if t - letzterFluss > 0.05 then
			letzterFluss = t
			fliesse("maehne", 1 - t * 0.8 % 1)
			fliesse("sonne", t * 0.05)
		end

		-- Drache ---------------------------------------------------------------
		local weg0 = kopfWeg(t)
		local da = t > 1.3 and nachT < 0
		local frostStand = GLIEDER * 1.05 * rampe(t, FROST + 0.05, FROST + 0.95) -- so viele Glieder sind schon Kristall
		local schluck = mix(-4, GLIEDER + 6, rampe(t, BISS + 0.02, 9.7)) -- hier steckt gerade die Sonne
		local maul = maulOffen(t)
		local kopfHub = 0.5 * (1 - rampe(t, 11.2, 11.7))
		local kopf = basis * drachenLage(weg0, eisT, kopfHub)
		-- Kopf schaut beim Brüllen zur Kamera hinunter und beim Biss genau zur Sonne
		local bruell = weich(rampe(t, 3.45, 3.75)) * (1 - weich(rampe(t, 4.5, 4.8)))
		local gier = weich(rampe(t, 6.95, 7.35)) * (1 - weich(rampe(t, BISS + 0.2, 8.8)))
		if bruell > 0 then
			kopf = kopf:Lerp(CFrame.lookAt(kopf.Position, basis * V(4, 8.5, -45)) * grad(-9 + maul * math.sin(t * 40) * 1.2, 0, math.sin(t * 31) * 2.5), bruell)
		end
		if gier > 0 then
			kopf = kopf:Lerp(CFrame.lookAt(kopf.Position, basis * SONNE) * grad(16 * maul, 0, 0), gier)
		end
		local eisK = frostStand > 1
		local trK, trE = if da and not eisK then 0 else 1, if da and eisK then 0 else 1
		local gluehen = if t > BISS then 1 else 0.3 * bruell
		schaedel(kopf, eins(DS), trK, gluehen)
		local kieferLage = kopf * C(V(0, -0.28, 0.35) * DS) * grad(-34 * maul, 0, 0)
		kiefer(kieferLage, eins(DS), trK, gluehen)
		zahnO(kopf, eins(DS), if da then 0 else 1)
		zahnU(kieferLage, eins(DS), if da then 0 else 1)
		setze(rachen, kopf * C(V(0, -0.2, -1.05) * DS), V(0.8, 0.42, 3) * DS, trK)
		setze(unterMaul, kieferLage * C(V(0, 0, -1.1) * DS), V(0.66, 0.16, 2.3) * DS, trK)
		setze(zunge, kieferLage * C(V(0, 0.04, -1.05) * DS) * grad(4 + 5 * math.sin(t * 9) * maul, math.sin(t * 6) * 5, 0), V(0.4, 0.2, 2.1) * DS, trK)
		horn(kopf, eins(DS), trK)
		maehne(kopf * grad(math.sin(t * 5) * 4, math.sin(t * 3.7) * 4, 0), V(1, 1, 1 + 0.08 * math.sin(t * 7)) * DS, trK)
		eisKopf(kopf, eins(DS), trE)
		eisKiefer(kieferLage, eins(DS), trE)
		eisHorn(kopf, eins(DS), trE)
		eisMaehne(kopf, eins(DS), trE)
		for i, a in augen do
			local ort = kopf * (V(if i == 1 then 0.68 else -0.68, 0.52, -0.74) * DS)
			local seite = if i == 1 then 1 else -1
			local blick = kopf * C(V(0.68 * seite, 0.5, -0.76) * DS) * CFrame.Angles(0, -seite * math.rad(44), 0) * grad(8, 0, 0)
			setze(nuestern[i], kopf * C(V(0.27 * seite, 0.3, -2.6) * DS) * grad(20, -25 * seite, 0), V(0.17, 0.13, 0.16) * DS, trK)
			setze(lider[i], blick, V(0.56, 0.5, 0.36) * DS, trK)
			setze(a, blick * C(0, 0, -0.04 * DS), V(0.45, 0.39, 0.38) * DS, trK)
			setze(pupillen[i], blick * C(0, 0, -0.17 * DS), V(0.1, 0.33, 0.16) * DS, trK)
			augenSchein[i](ort, 2.6 + 2 * gluehen, if trK == 0 then 0.8 - 0.25 * gluehen else 1, 0)
		end
		local schlund = kopf * (V(0, -0.45, -0.7) * DS)
		local mg = if t < BISS then math.max(bruell * 0.8, 0.9 * rampe(t, 7.3, BISS)) else 1
		maulGlut(schlund, 9 * maul * mg, if trK == 0 and maul * mg > 0.1 then 0.4 else 1, 0)
		maulKern(schlund, 3.4 * maul * mg, if trK == 0 and maul * mg > 0.1 then 0.55 else 1, 0)

		local lagen = {}
		for i = 1, GLIEDER do
			local s = weg0 - DS * 0.95 - (i - 1) * ABSTAND
			local lage = basis * drachenLage(s, eisT, 1.5 * rampe(i, 1, 15) + 0.5 * kopfHub)
			if i <= 10 and (bruell > 0 or gier > 0) then -- Hals biegt sich zum gedrehten Kopf
				local x = math.max(bruell, gier) * (1 - i / 11) ^ 1.5
				local hals = kopf * C(0, 0, DS * 0.95 + (i - 1) * ABSTAND)
				lage = lage:Lerp(hals, x)
			end
			lagen[i] = lage
			local beule = math.exp(-((i - schluck) / 3.2) ^ 2)
			local hitze = if t < BISS then 0 else math.clamp(0.9 * rampe(schluck - i, -3, 2) + beule, 0, 1)
			local g = dicke[i] * (1 + 0.42 * beule)
			local istEis = i < frostStand
			local k1, k2 = V(g, g, ABSTAND), V(g, g * (1 + 0.12 * math.sin(t * 7 - i * 0.5)), g * 0.9)
			for q = 1, 3 do
				koerper[i][q](lage, if q == 3 then k2 else k1, if da and not istEis then 0 else 1, hitze)
				eisKoerper[i][q](lage, if q == 3 then k2 else k1, if da and istEis then 0 else 1)
			end
		end
		for i, f in innen do
			local k = math.floor(i * 2.6)
			local beule = math.exp(-((k - schluck) / 4) ^ 2)
			local x = if da and k >= frostStand then math.clamp(0.42 * rampe(schluck - k, -3, 3) + beule, 0, 1) * rampe(t, BISS, BISS + 0.1) else 0
			local p = lagen[k].Position
			f(p + ((workspace.CurrentCamera :: Camera).CFrame.Position - p).Unit * dicke[k] * 1.5, dicke[k] * (4.2 + 3 * beule), if x > 0.02 then 1 - 0.58 * x else 1, 0)
		end
		for i, f in eisGlanz do
			local k = i * 5 - 4
			local x = if da then rampe(frostStand, k, k + 5) else 0
			f(lagen[k].Position, dicke[k] * 8 * x, if x > 0.02 then 0.72 else 1, 0)
		end
		schweif(lagen[GLIEDER] * C(0, 0, 1.2) * grad(0, math.sin(eisT * 4) * 14, 0), eins(DS * 0.85), if da and frostStand < GLIEDER then 0 else 1)
		for i, b in beine do
			local rudern = math.sin(eisT * 5 + i * 1.6)
			local lage = lagen[b.g] * C(b.seite * dicke[b.g] * 0.72, -dicke[b.g] * 0.45, 0) * grad(-32 + rudern * 20, 0, b.seite * 42)
			local istEis = b.g < frostStand
			b.f(lage, eins(DS * 0.95), if da and not istEis then 0 else 1)
			b.kr(lage, eins(DS * 0.95), if da then 0 else 1)
			b.eis(lage, eins(DS * 0.98), if da and istEis then 0 else 1)
		end
		for i, h in haare do
			local an = da and not eisK and (kopf.Position - (workspace.CurrentCamera :: Camera).CFrame.Position).Magnitude > 13
			local ort = kopf * (h.an * DS)
			local richtung = kopf:VectorToWorldSpace(if h.bart then V(h.seite * 1.5, 0.15, 0.5).Unit else (V(h.an.X * 0.9, h.an.Y * 0.8, 1.2)).Unit)
			for k, f in h.f do
				local w = t * 6 - k * 0.5 + i * 1.3
				richtung = (richtung + kopf:VectorToWorldSpace(V(math.sin(w) * 0.3, math.cos(w * 0.8) * 0.3, 0.34) * 0.36)).Unit
				local ende = ort + richtung * h.l * DS * 0.38
				local dick = (if h.bart then 0.5 else 0.62) * (1.1 - k * 0.08)
				f(richte(ort, ende), V(dick, dick, (ende - ort).Magnitude * 2.6), if an then 0 else 1)
				ort = ende
			end
		end
		licht.Brightness = if t > BISS and nachT < 0 then 3 else 0
		lichtAnker.CFrame = C(kopf.Position)

		-- Sonne ------------------------------------------------------------------
		local auf = raus(rampe(t, 4.6, 5.6))
		local sog = rein(rampe(t, 7.35, BISS))
		local frei = weich(rampe(nachT, 0.05, 1.5)) -- am Ende steigt sie wieder auf
		local sOrt, sGross, sAn = basis * SONNE, 13 * auf, t > 4.6 and t < BISS
		if sAn then
			sOrt = sOrt:Lerp(schlund, sog)
			sGross *= (1 - 0.35 * weich(rampe(t, 6.9, 7.45))) * (1 - 0.8 * sog) * (1 + 0.03 * math.sin(t * 60) * rampe(t, 7.2, 7.5))
		elseif nachT > 0 then
			sAn = true
			sOrt = (ziel + V(0, 6, 0)):Lerp(basis * V(-8, 74, z - 95), frei)
			sGross = mix(3, 15, raus(rampe(nachT, 0, 1.2)))
		end
		local sTr = if sAn and sGross > 0.1 then 0 else 1
		sonne(C(sOrt) * CFrame.Angles(0.3, t * 0.4, 0.2), eins(math.max(sGross, 0.1)), sTr)
		local hinten = (sOrt - (workspace.CurrentCamera :: Camera).CFrame.Position).Unit * (sGross * 1.2)
		korona(sOrt + hinten, sGross * 7.5, if sTr == 1 then 1 else 0.15 + 0.4 * rampe(t, 6.9, 7.3) * (if t < BISS then 1 else 0), t * 9)
		korona2(sOrt + hinten, sGross * 5.2, if sTr == 1 then 1 else 0.3, -t * 14)
		sonnenSchein(sOrt + hinten, sGross * 4.4, if sTr == 1 then 1 else 0.5 + 0.3 * rampe(t, 6.9, 7.3) * (if t < BISS then 1 else 0), 0)
		local ruhig = rampe(t, 6.9, 7.3) * (if t < BISS then 1 else 0)
		sonnenGlanz(sOrt - hinten * 1.35, sGross * 2.9, if sTr == 1 then 1 else mix(0.6, 0.75, ruhig), 0)
		sonnenKern(sOrt - hinten * 1.4, sGross * 1.7, if sTr == 1 then 1 else mix(0.65, 0.85, ruhig), 0)
		for _, f in feuer do
			local x = rampe(t, f.t0, f.t0 + 0.28)
			local a = (basis * SONNE + f.d * 14):Lerp(schlund, rein(x))
			local b = (basis * SONNE + f.d * 14):Lerp(schlund, rein(math.max(x - 0.22, 0)))
			strich(f.f, b, a, f.g, if x > 0 and x < 1 then 0 else 1)
		end

		zeichneBuehne(t, finster)

		-- Finsternis und Nacht: die Dunkelheit wächst als Kugel aus der Sonne heraus ----
		local dunkel = basis * SONNE
		local nr = 470 * rein(rampe(t, BISS + 0.11, BISS + 0.55))
		local dTr = weich(rampe(nachT, 0.12, 1.0)) -- am Ende löst sie sich einfach auf
		nacht(C(dunkel), eins(math.max(nr, 0.1)), if nr > 1 then dTr else 1)
		local fern = nr / (dunkel - (workspace.CurrentCamera :: Camera).CFrame.Position).Magnitude
		finsterRand(dunkel, nr * 2.36 / math.sqrt(math.max(1 - fern * fern, 0.02)), if nr > 1 and fern < 0.95 then 0 else 1, 0)
		local fk = raus(rampe(t, BISS + 0.53, BISS + 0.95)) * (1 - rampe(nachT, 0, 0.2))
		-- Sie steht je nach Einstellung dort, wo sie am besten wirkt (Wechsel nur beim Schnitt)
		local fx, fg = V(0, 128, 150), 125
		if t < 9.45 then
			fx, fg = V(8, 226, 156), 265
		elseif t < 10.85 then
			fx, fg = V(-30, 120, 190), 170
		elseif t >= 13.85 and nachT < 0 then
			fx, fg = V(-104, 34, 215), 190
		end
		fx = basis * fx
		finsterSchein(fx + flach * V(0, 0, 3), 1.7 * fg * fk, if fk > 0.02 then 0.6 else 1, 0)
		finsternis(fx, (fg + 2 * math.sin(t * 5)) * fk, if fk > 0.02 then 0 else 1, t * 3)
		for i, s in sterne do
			local x = raus(rampe(t, BISS + 0.35 + i % 17 * 0.03, BISS + 0.7 + i % 17 * 0.03)) * (1 - rampe(nachT, 0.1, 0.6))
			s.f(C(basis * s.ort) * CFrame.Angles(0, 0, s.p + t * 0.3), eins(math.max(s.g * x * (1 + 0.35 * math.sin(t * 5 + s.p)), 0.05) * 1.7), if x > 0.02 then 0 else 1)
		end
		for _, l in lichter do
			local x = weich(rampe(t, BISS + 0.6, 9.6)) * (1 - rampe(nachT, 0, 0.5))
			local tr = if x > 0.02 then 1 - 0.8 * x * (0.85 + 0.15 * math.sin(t * 2 + l.p)) else 1
			local ort, kipp = l.ort + V(0, math.sin(t * 0.7 + l.p) * 8, 0), math.sin(t * 0.5 + l.p) * 4
			l.f(basis * ort, l.b, tr, kipp, 170)
			l.g(basis * (ort * 1.03 + V(0, 42, 0)), l.b * 1.05, 1 - (1 - tr) * 0.7, kipp, 230)
		end
		for i, w in wolken do
			local x = raus(rampe(t, w.t0, w.t0 + 0.8))
			local weg = rampe(t, BISS, BISS + 0.4)
			local saug = 1 - 0.25 * sog
			local ort = basis * (SONNE + (w.ort - SONNE) * saug + V(w.v * (t - w.t0), 0, 0))
			w.f(ort, w.g * x * (1 - weg), if x > 0.02 and weg < 1 then 0 else 1, math.sin(t + i) * 3)
		end

		-- Boden ------------------------------------------------------------------
		local rissAus = 1 - rampe(t, 6.2, 7.2)
		for i, r in risse do
			local lauf = if r.zumLoch then 5 * rampe(t, 0.97, 1.55) else 5 * raus(rampe(t, 0.95, 1.3))
			local dick = (0.55 + 0.12 * math.sin(t * 12 + i)) * rissAus
			for k, f in r.f do
				local x = math.clamp(lauf - k + 1, 0, 1)
				local a, b = basis * (r.p[k] + V(0, 0.32, 0)), basis * (r.p[k]:Lerp(r.p[k + 1], x) + V(0, 0.32, 0))
				strich(f, a - (b - a) * 0.12, b + (b - a) * 0.12, dick * (1.2 - k * 0.12), if x > 0 and t > 0.95 and dick > 0.04 then 0 else 1)
			end
		end
		local lk = raus(rampe(t, 1.6, 1.85)) * (1 - weich(rampe(t, 9.6, 10.4)))
		setze(lochDunkel, C(loch + V(0, 0.22, 0)) * grad(0, 0, 90), V(0.12, 11 * lk, 11 * lk), if lk > 0.02 then 0 else 1)
		lochRand(C(loch + V(0, 0.4, 0)), 14.5 * lk, if lk > 0.02 then 0 else 1)
		lochSchein(C(loch + V(0, 0.34, 0)), 52 * math.max(lk, 0.5 * rampe(t, 1.2, 1.6) * (1 - lk)), if t > 1.2 and lk + rampe(t, 1.2, 1.6) > 0.02 and t < 10.4 then 0.25 else 1)
		local zk = raus(rampe(t, 11.95, 12.15)) * (1 - weich(rampe(t, 15.8, 16.8)))
		setze(lochDunkel2, C(ziel + V(0, 0.22, 0)) * grad(0, 0, 90), V(0.12, 11 * zk, 11 * zk), if zk > 0.02 then 0 else 1)
		zielRand(C(ziel + V(0, 0.44, 0)), 14.5 * zk, if zk > 0.02 then 0 else 1)
		zielSchein(C(ziel + V(0, 0.38, 0)), 130 * zk, if zk > 0.02 then 0.35 else 1)
		local fr = raus(rampe(t, 12.0, 12.75)) * (1 - weich(rampe(t, 16.0, 17.0)))
		frost(C(ziel + V(0, 0.33, 0)) * flach, 104 * fr, if fr > 0.02 then 0.08 else 1)
		for _, d in platten do
			local x = raus(rampe(t, d.t0, d.t0 + 0.16)) * (1 - weich(if d.hinten then rampe(t, 9.6, 10.4) else rampe(t, 15.6, 16.6)))
			setze(d.p, C(if d.hinten then loch else ziel) * CFrame.Angles(0, d.w, 0) * C(0, x * 1.3 - 1.6, -d.r) * grad(d.k * x, d.dreh * x, d.dreh * x * 0.5), d.s, if x > 0.01 then 0 else 1)
		end
		for i, b in brocken do
			local a = t - 1.62
			local pos = b.v * a + V(0, -34 * a * a, 0)
			b.f(C(loch + pos) * CFrame.Angles(a * b.dreh, a * 3, i), eins(b.s), if a > 0 and pos.Y > -1.5 and a < 2.4 then 0 else 1)
		end

		-- Kristalle ----------------------------------------------------------------
		local weg = rampe(nachT, 0.02, 0.4)
		for _, k in kristalle do
			local x = raus(rampe(t, k.t0, k.t0 + 0.22)) * (1 - weg)
			k.f(C(ziel) * CFrame.Angles(0, k.w, 0) * C(0, -0.4, -k.r) * grad(-k.k, 0, 0) * CFrame.Angles(0, k.y, 0), V(k.s, k.s * math.max(x, 0.02), k.s), if x > 0.02 then 0 else 1)
		end
		for _, k in ruecken do
			local x = raus(rampe(frostStand - k.g, 0, 5))
			local g = math.min(k.g, GLIEDER)
			k.f(lagen[g] * grad(0, 0, k.w) * C(0, dicke[g] * 0.7, 0) * grad(24, 0, 0), eins(math.max(k.s * x, 0.02)), if x > 0.02 and nachT < 0 then 0 else 1)
		end
		for _, o in opfer do
			if t >= FROST and not o.lage and o.teil.Parent and (o.teil.Position - ziel).Magnitude < CFG.RADIUS then
				o.lage = C(o.teil.Position - V(0, 3.2, 0)) * CFrame.Angles(0, o.teil.Position.X, 0)
			end
			local x = raus(rampe(t, FROST, FROST + 0.25))
			o.f(o.lage or basis, V(5, 2.05 * math.max(x, 0.02), 5), if o.lage and x > 0.02 and nachT < 0 then 0.3 else 1)
		end
		for i, s in splitter do
			local a = math.max(nachT, 0)
			local g = s.s * (1 - rampe(a, 0.7, 1.6))
			local p = lagen[s.g].Position + s.v * raus(rampe(a, 0, 1.6)) * 1.3 + V(0, -16 * a * a, 0)
			s.f(C(p) * CFrame.Angles(a * s.dreh + i, a * 4, i), eins(math.max(g, 0.05)), if nachT > 0 and g > 0.05 and p.Y > ziel.Y - 1 then 0 else 1)
		end
		for _, g in glitzer do
			local h = 42 - (t - g.t0) * g.v
			local s = (0.5 + 0.5 * math.sin(t * 9 + g.p)) * 0.42 * (1 - rampe(t, DAUER - 0.5, DAUER))
			g.f(C(basis * (g.ort + V(math.sin(t * 2 + g.p) * 1.5, h, 0))) * CFrame.Angles(0, t * 2 + g.p, 0), eins(math.max(s, 0.04)), if t > g.t0 and h > 0 and s > 0.05 then 0 else 1)
		end

		-- Staub, Wellen, Blitze ----------------------------------------------------
		for _, r in staub do
			local a = (t - r.t0) / r.d
			if a <= 0 or a >= 1 then
				r.f(ziel, 0, 1, 0)
			else
				local pos = r.o + r.v * (raus(a) * r.d * 0.7)
				local gr = r.g * (0.45 + 0.75 * raus(a))
				r.f(V(pos.X, math.max(pos.Y, basis.Y + math.min(zielHoehe, 0) + gr * 0.4), pos.Z), gr, math.max(0.12 + 0.88 * rampe(a, 0.2, 0.95), 1 - a * 12), r.r + r.w * a)
			end
		end
		for i, w in wellen do
			local x = rampe(t, w.t0, w.t0 + w.d)
			w.f(C(w.ort + V(0, 0.48 + i * 0.04, 0)), w.g * raus(x), if x > 0 and x < 1 then x * x else 1)
		end
		for i, r in bruellRinge do
			local x = rampe(t, 3.72 + i * 0.13, 4.12 + i * 0.13)
			r(kopf * V(0, -0.5, -8 - 26 * x), 5 + 42 * raus(x), if x > 0 and x < 1 then 0.25 + 0.75 * x else 1, 0)
		end
		local bOrt, bT, bG = kopf.Position, BISS, if t < BISS + 0.12 then 60 else 150
		if nachT > 0 then
			bOrt, bT, bG = ziel + V(0, 8, 0), TREFFER, 260
		elseif t > 11.98 then
			bOrt, bT, bG = ziel + V(0, 4, 0), 11.98, 90
		end
		local bx = rampe(t, bT, bT + 0.4)
		local bAn = bx > 0 and bx < 1
		blitz(bOrt, bG * (1 - bx), if bAn then 0 else 1, 15)
		blitzStrahl(bOrt, bG * 1.2 * raus(bx), if bAn then bx else 1, t * 20)
		blitzSchein(bOrt, bG * 0.7 * raus(bx), if bAn then 0.2 + 0.8 * bx else 1, 0)
		for i, l in lichtSaeule do -- Lichtstrahlen, die beim Zerspringen in den Himmel schießen
			local x = raus(rampe(nachT, 0, 0.25)) * (1 - weich(rampe(nachT, 0.5, 1.3)))
			local w = i / 9 * 2 * math.pi
			local fuss = ziel + V(math.cos(w) * 5, 0, math.sin(w) * 5)
			strich(l, fuss, fuss + V(math.cos(w) * 34, 120, math.sin(w) * 34) * math.max(x, 0.02), 3.6 * x, if x > 0.02 then 0 else 1)
		end
		local linseOrt = (workspace.CurrentCamera :: Camera).CFrame.Position
		local tempo = math.clamp((kopfWeg(t + 0.02) - kopfWeg(t - 0.02)) / 0.04 / 120, 0, 1.3)
		local schnell = (t > 4.7 and t < 5.9) or (t > 9.8 and t < 11.95)
		for _, l in linie do
			local von = kopf * V(math.cos(l.w) * l.r, math.sin(l.w) * l.r, 2 + l.v)
			strich(l.f, von, kopf * V(math.cos(l.w) * l.r, math.sin(l.w) * l.r, 2 + l.v + l.l * math.max(tempo, 0.1)), 0.7, if schnell and tempo > 0.45 and (von - linseOrt).Magnitude > 34 then 0 else 1)
		end

		-- Figur ----------------------------------------------------------------------
		posiere(gelenke, t)
		for _, f in funken do
			local a = t - f.t0
			local pos = basis * (CFrame.Angles(0, f.w + a * 2, 0) * V(f.r * (1 - a * 0.5), a * a * 9, 0))
			strich(f.f, pos, pos + V(0, 1.4 * math.max(1.15 - a, 0.1), 0), 0.2, if a > 0 and a < 1.1 then 0 else 1)
		end
		local arm = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
		local faust = basis * V(1.5, 3, 0)
		if arm and arm:IsA("BasePart") then
			faust = arm.CFrame * V(0, if arm.Name == "Right Arm" then -0.95 else 0, 0)
		end
		local hk = raus(rampe(t, 0.2, 0.8)) * (1 - rampe(t, 1.0, 1.6)) + 0.75 * rampe(t, 4.7, 5.2) * (1 - rampe(t, 9.6, 10.4))
		faustSchein(faust, 2.9 * hk, if hk > 0.03 then 0.45 else 1, 0)
		faustFunkel(faust, 3.4 * hk, if hk > 0.03 then 0 else 1, t * 70)
		local sn = rampe(t, TREFFER - 0.13, TREFFER + 0.1)
		schnippFunkel(faust, 9 * math.sin(math.pi * sn), if sn > 0 and sn < 1 then 0 else 1, 45 * sn)
		schnippSchein(faust, 13 * raus(sn), if sn > 0 and sn < 1 then 0.2 + 0.8 * sn else 1, 0)
		heldSchein(basis * C(0, 0.3, 0), 17 * raus(rampe(t, 0.3, 0.95)) * (1 - rampe(t, 6, 7)), if t > 0.3 and t < 7 then 0.25 else 1)

		if eigene and cc then
			verstecke(t > 1.0 and t < 10.8)
			local hoch = cam.ViewportSize.X < cam.ViewportSize.Y
			local lage, fov = kamera(t, basis:Inverse() * kopf.Position, hoch)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			local warm = if mitBuehne then 1 else 0
			Lighting.ColorShift_Top = tagTon:Lerp(RGB(70, 34, 0):Lerp(RGB(0, 10, 50), finster), warm)
			Lighting.Brightness = mix(tagHell, tagHell * 0.6, finster)
			Lighting.Ambient = tagAmbient:Lerp(RGB(52, 62, 112), finster)
			Lighting.OutdoorAmbient = tagAussen:Lerp(RGB(84, 104, 170), finster)

			local hell, kontrast, satt = 0.01 - 0.05 * finster, 0.1 + 0.08 * finster, 0.16
			for _, b in { { 0.95, 0.12, 9 }, { 1.62, 0.25, 7 }, { 3.72, 0.1, 6 }, { 11.98, 0.35, 9 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			-- Biss und Zerspringen: erst weiß, dann hartes Schwarzweiß
			for i, s in { BISS, TREFFER } do
				local a = (t - s) * (if i == 1 and t < BISS + 0.1 then 3 else 1) -- der Biss läuft in Zeitlupe
				if a >= 0 and a < 0.035 then
					hell, kontrast, satt = 0.85, 0, -1
				elseif a >= 0.035 and a < 0.085 then
					hell, kontrast, satt = -0.25, 2.4, -1
				elseif a >= 0.085 then
					hell += 0.3 * math.exp(-(a - 0.085) * 9)
				end
			end
			local still = rampe(t, 13.05, 13.4) * (1 - rampe(t, TREFFER - 0.02, TREFFER)) -- Ruhe vor dem Knall
			satt -= 0.3 * still
			cc.Brightness = hell
			cc.Contrast = kontrast
			cc.Saturation = satt
			cc.TintColor = Color3.new(1, 1, 1):Lerp(RGB(206, 220, 255), finster)
			local bh = (if hoch then 0 else 0.08) * weich(rampe(t, 0, 0.5)) * (1 - weich(rampe(t, DAUER - 0.6, DAUER - 0.1)))
			if oben and unten then
				oben.Size = UDim2.fromScale(1, bh)
				unten.Size = UDim2.fromScale(1, bh)
			end
		end
	end
	-- Ablauf und sauberes Aufräumen
	local start = os.clock()
	local name = "Sonnenfresser" .. tostring(start)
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
			warn("Sonnenfresser:", fehler)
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
		warn("Sonnenfresser konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (X) und Knopf auf dem Handy
ContextActionService:BindAction("Sonnenfresser", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.ButtonX)
ContextActionService:SetTitle("Sonnenfresser", "Drache")
