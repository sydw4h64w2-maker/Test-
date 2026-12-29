--!strict
-- Kettensturm (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

type Netz = { v: { Vector3 }, n: { Vector3 }, g: { Vector3 }, uv: { Vector2 }, t: { number } }
type Vorlage = { p: BasePart, mitte: Vector3, s: Vector3 }
type Bild = { inhalt: Content?, puffer: buffer, b: number, h: number }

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
		netz.g[i] = glatt
		netz.n[i] = if d.fl == 1 then eine(netz.n[i]) elseif d.fl == 2 then V(0, 1, 0) else glatt
	end
	return netz
end

-- Fertige Bilder und Modelle in feste Inhalte umwandeln: die bearbeitbare Kopie wird frei, das spart viel Speicher
local function fest(objekt: Object): Content
	local inhalt = Content.fromObject(objekt)
	local ok, ergebnis, neu = pcall(function(): (any, any)
		return AssetService:CreateDataModelContentAsync(inhalt)
	end)
	if ok and ergebnis == Enum.CreateContentResult.Success and neu then
		(objekt :: any):Destroy()
		return neu
	end
	return inhalt
end

local function vorlage(name: string): Vorlage
	if vorlagen[name] then
		return vorlagen[name]
	end
	local d = netze[name]
	local em = AssetService:CreateEditableMesh()
	assert(em, "Speicher für Modelle voll")
	local lo, hi = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9)
	for _, q in d.v do
		lo = V(math.min(lo.X, q.X), math.min(lo.Y, q.Y), math.min(lo.Z, q.Z))
		hi = V(math.max(hi.X, q.X), math.max(hi.Y, q.Y), math.max(hi.Z, q.Z))
	end
	local mitte = (lo + hi) / 2
	local vi, ni, ui = {}, {}, {}
	for i, q in d.v do
		vi[i] = em:AddVertex(q - mitte)
		ni[i] = em:AddNormal(d.n[i])
		ui[i] = em:AddUV(d.uv[i])
	end
	for i = 1, #d.t, 3 do
		local a, b, c = d.t[i], d.t[i + 1], d.t[i + 2]
		local f = em:AddTriangle(vi[a], vi[b], vi[c])
		em:SetFaceNormals(f, { ni[a], ni[b], ni[c] })
		em:SetFaceUVs(f, { ui[a], ui[b], ui[c] })
	end
	local p = AssetService:CreateMeshPartAsync(fest(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
	grund(p)
	vorlagen[name] = { p = p, mitte = mitte, s = hi - lo }
	return vorlagen[name]
end

local WERT: { [number]: number } = {}
for i = 1, 64 do
	WERT[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i)] = i - 1
end
local function atmen(i: number) -- lange Schleifen auf mehrere Bilder verteilen
	if i % 65536 == 65535 then
		task.wait()
	end
end
local function bildAus(puffer: buffer, b: number, h: number): Content
	local bild = AssetService:CreateEditableImage({ Size = Vector2.new(b, h) })
	assert(bild, "Speicher für Texturen voll")
	bild:WritePixelsBuffer(Vector2.zero, Vector2.new(b, h), puffer)
	return fest(bild)
end
-- Farbbild mit Palette (1 oder 2 Zeichen je Punkt). Bei Materialien steckt im vierten Kanal, wie rau die Stelle ist.
local function ladeBild(d: any): Bild
	local pal = {}
	for i = 1, #d.pal // 8 do
		pal[i - 1] = tonumber(string.sub(d.pal, i * 8 - 1, i * 8) .. string.sub(d.pal, i * 8 - 3, i * 8 - 2) .. string.sub(d.pal, i * 8 - 5, i * 8 - 4) .. string.sub(d.pal, i * 8 - 7, i * 8 - 6), 16)
	end
	local puffer = buffer.create(d.b * d.h * 4)
	local text: string = d.d
	for i = 0, d.b * d.h - 1 do
		local nr = if d.k == 2 then WERT[string.byte(text, i * 2 + 1)] * 64 + WERT[string.byte(text, i * 2 + 2)] else WERT[string.byte(text, i + 1)]
		buffer.writeu32(puffer, i * 4, pal[nr] :: number)
		atmen(i)
	end
	return { puffer = puffer, b = d.b, h = d.h }
end
-- Aus dem Höhenbild entsteht das Relief (Normal Map)
local function ladeRelief(d: any): Content
	local b: number, h: number, text: string = d.b, d.h, d.d
	local hoehe = table.create(b * h, 0) :: { number }
	for i = 0, b * h - 1 do
		hoehe[i + 1] = (WERT[string.byte(text, i * 2 + 1)] * 64 + WERT[string.byte(text, i * 2 + 2)]) * d.f / 4095
		atmen(i)
	end
	local puffer = buffer.create(b * h * 4)
	for y = 0, h - 1 do
		local o, u = (y - 1) % h * b, (y + 1) % h * b
		for x = 0, b - 1 do
			local dx = (hoehe[y * b + (x + 1) % b + 1] - hoehe[y * b + (x - 1) % b + 1]) * 0.5
			local dy = (hoehe[u + x + 1] - hoehe[o + x + 1]) * 0.5
			local l = 1 / math.sqrt(dx * dx + dy * dy + 1)
			buffer.writeu32(puffer, (y * b + x) * 4, 4278190080 + math.floor(127.5 + 127.5 * l) * 65536 + math.floor(127.5 + 127.5 * dy * l) * 256 + math.floor(127.5 - 127.5 * dx * l))
			atmen(y * b + x)
		end
	end
	return bildAus(puffer, b, h)
end

local stoffe: { [string]: SurfaceAppearance } = {}
local METALL: { [string]: string } = { eisen = "metall1" }
local function ladeStoff(name: string, relief: Content)
	local q = bilder[name]
	local rauh, farbe = buffer.create(q.b * q.h * 4), buffer.create(q.b * q.h * 4)
	for i = 0, q.b * q.h - 1 do
		local w = buffer.readu32(q.puffer, i * 4)
		local r = w // 16777216
		buffer.writeu32(rauh, i * 4, 4278190080 + r * 65793)
		buffer.writeu32(farbe, i * 4, 4278190080 + w % 16777216)
		atmen(i)
	end
	local karten: { [string]: any } = { ColorMap = bildAus(farbe, q.b, q.h), NormalMap = relief, RoughnessMap = bildAus(rauh, q.b, q.h) }
	q.inhalt = karten.ColorMap
	if METALL[name] then
		karten.MetalnessMap = bilder[METALL[name]].inhalt
	end
	local ok, sa = pcall(function()
		return AssetService:CreateSurfaceAppearanceAsync(karten)
	end)
	if ok and sa then
		stoffe[name] = sa -- sonst bleibt es bei der einfachen Textur
	end
end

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
	local reliefs: { [string]: Content } = {}
	for name, d in alles do
		if d.art then
			local rest = { d.d } -- lange Daten liegen in mehreren Modulen
			for i = 2, d.st do
				rest[i] = alles[name .. "__" .. i].d
			end
			d.d = table.concat(rest)
			if d.art == "netz" then
				netze[name] = ladeNetz(d)
			elseif d.art == "relief" then
				reliefs[string.sub(name, 8)] = ladeRelief(d) -- ohne "relief_"
			else
				bilder[string.sub(name, 6)] = ladeBild(d) -- ohne "bild_"
			end
			d.d = nil
			task.wait() -- Spiel ruckelt beim Laden nicht
		end
	end
	for name, q in bilder do
		if not reliefs[name] then
			q.inhalt = bildAus(q.puffer, q.b, q.h)
		end
	end
	for name, relief in reliefs do
		ladeStoff(name, relief)
		task.wait()
	end
	for _, q in bilder do
		q.puffer = buffer.create(0)
	end
	for name in netze do
		vorlage(name)
		task.wait()
	end
end

-- Eine Form mit Material (textur) oder einfarbig leuchtend (nur farbe)
type Form = (cf: CFrame, s: Vector3, tr: number, neu: Color3?) -> ()
local function form(name: string, textur: string?, farbe: Color3?, schatten: boolean?, leuchtet: boolean?): Form
	local v = vorlage(name)
	local p = v.p:Clone() :: MeshPart
	p.Color = farbe or WEISS
	p.Material = if textur and not leuchtet then GLATT else NEON
	if textur then
		if stoffe[textur] then
			stoffe[textur]:Clone().Parent = p
		else
			p.TextureContent = bilder[textur].inhalt :: Content
		end
		p.CastShadow = schatten ~= false
	end
	p.Parent = buehne
	local mitte, gross = v.mitte, v.s
	return function(cf: CFrame, s: Vector3, tr: number, neu: Color3?)
		if tr >= 0.99 then
			if p.Transparency ~= 1 then
				p.Transparency = 1
				p.CFrame = CFrame.new(0, -900, 0)
			end
			return
		end
		p.Size = V(math.max(gross.X * s.X, 0.05), math.max(gross.Y * s.Y, 0.05), math.max(gross.Z * s.Z, 0.05))
		p.CFrame = cf * C(mitte * s)
		p.Transparency = tr
		if neu then
			p.Color = neu
		end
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
	bild.ImageContent = bilder[bildName].inhalt :: Content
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
		bild.ImageContent = bilder[bildName].inhalt :: Content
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
local GRIFF: number, ZU: number = CFG.ERSTARREN, CFG.EINSCHLAG
local WIRBEL, RUCK, FLUG = 1.15, 2.72, 2.90 -- Kette kreist, reißt an, Held fliegt los
local SCHLAG = { 3.45, 3.90, 4.32, 4.74, 5.16 } -- Nahkampf am Boden
local NADEL, LAUF, GIPFEL, PENDEL, LOS = 5.35, 5.72, 6.40, 6.62, 7.45 -- Felsnadeln, Lauf nach oben, Schwung an der Kette
local LUFT = { 7.85, 8.03, 8.21, 8.39, 8.57 } -- Treffer in der Luft
local DREH, WURF, LAND, BLICK, FLUCHT, BRETT, KANTE, HANG, RAMPE, ZIEL, RUHE = 8.78, 9.35, 10.35, 10.92, 11.50, 11.95, 12.85, 13.65, 15.35, 16.15, 17.30
local FERN = -CFG.ENTFERNUNG
local MITTE = V(0, 0, FERN)
local OBEN = V(0, 1, 0)

-- Posen: Winkel in Grad (x,y,z). Arm: x=90 zeigt nach vorne, x=180 nach oben, z zur Seite.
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
local RUHIG = pose({ root = { 2, 16, 0 }, ra = { 12, 0, 14 }, la = { -4, 0, -14 }, rb = { 6, 0, 8 }, lb = { -8, 0, -10 }, kopf = { 2, -14, 0 } })
local KREIS1 = pose({ root = { 4, 30, 0 }, ra = { 150, 0, 40 }, la = { 40, 0, -40 }, rb = { 22, 0, 16 }, lb = { -26, 0, -16 }, kopf = { 0, -26, 0 }, tief = { 0.35 } })
local KREIS2 = pose({ root = { -4, -26, 0 }, ra = { 176, 0, 10 }, la = { -30, 0, -50 }, rb = { -20, 0, 16 }, lb = { 26, 0, -16 }, kopf = { 0, 22, 0 }, tief = { 0.45 } })
local AUSHOLEN = pose({ root = { 14, 52, 0 }, ra = { 196, 0, 30 }, la = { 80, 0, -10 }, rb = { 30, 0, 18 }, lb = { -40, 0, -14 }, kopf = { 0, -44, 0 }, tief = { 0.55 } })
local WERFEN = pose({ root = { -22, -48, 0 }, ra = { 92, 0, -18 }, la = { -50, 0, -40 }, rb = { 52, 0, 10 }, lb = { -46, 0, -12 }, kopf = { 12, 40, 0 }, tief = { 0.75 } })
local HALTEN = pose({ root = { 14, 34, 0 }, ra = { 86, 0, -20 }, la = { 96, 0, 24 }, rb = { 46, 0, 16 }, lb = { -30, 0, -16 }, kopf = { -4, -26, 0 }, tief = { 0.6 } })
local GEZOGEN = pose({ root = { -58, 0, 0 }, ra = { 172, 0, -6 }, la = { 164, 0, 10 }, rb = { -14, 0, 8 }, lb = { -34, 0, -8 }, kopf = { 48, 0, 0 } })
local SPRUNGTRITT = pose({ root = { 52, 20, 0 }, ra = { -30, 0, 50 }, la = { 60, 0, -60 }, rb = { 92, 0, 6 }, lb = { 10, 0, -10 }, kopf = { -34, -14, 0 } })
local AUFWAERTS = pose({ root = { 20, -36, 0 }, ra = { 178, 0, 6 }, la = { -40, 0, -30 }, rb = { -18, 0, 10 }, lb = { 64, 0, -10 }, kopf = { 26, 24, 0 } })
local SENSE = pose({ root = { -10, -70, 0 }, ra = { 84, 0, 60 }, la = { 20, 0, -70 }, rb = { 40, 0, 24 }, lb = { -50, 0, -30 }, kopf = { 4, 50, 0 }, tief = { 0.9 } })
local RUNDTRITT = pose({ root = { 16, 80, 34 }, ra = { 60, 0, 70 }, la = { -20, 0, -60 }, rb = { 60, 0, 80 }, lb = { 0, 0, -8 }, kopf = { 0, -60, -20 } })
local HAMMERN = pose({ root = { 24, 10, 0 }, ra = { 200, 0, -8 }, la = { 196, 0, 8 }, rb = { 40, 0, 12 }, lb = { 30, 0, -12 }, kopf = { 12, 0, 0 } })
local SAUSEN = pose({ root = { -30, 0, 0 }, ra = { -60, 0, 26 }, la = { -60, 0, -26 }, rb = { 60, 0, 6 }, lb = { -50, 0, -6 }, kopf = { 26, 0, 0 } })
local HAENGEN = pose({ root = { -16, 0, 0 }, ra = { 182, 0, -4 }, la = { 176, 0, 14 }, rb = { 34, 0, 12 }, lb = { -44, 0, -12 }, kopf = { 20, 0, 0 } })
local KUGEL_ = pose({ root = { -20, 0, 0 }, ra = { 70, 0, -20 }, la = { 70, 0, 20 }, rb = { 120, 0, 6 }, lb = { 120, 0, -6 }, kopf = { -30, 0, 0 } })
local SCHLEUDERN = pose({ root = { 22, 0, 0 }, ra = { 100, 0, -22 }, la = { 100, 0, 22 }, rb = { 30, 0, 26 }, lb = { 30, 0, -26 }, kopf = { -8, 0, 0 } })
local STURZ = pose({ root = { -76, 0, 0 }, ra = { 150, 0, -10 }, la = { 150, 0, 10 }, rb = { -10, 0, 16 }, lb = { -30, 0, -16 }, kopf = { 50, 0, 0 } })
local LANDUNG = pose({ root = { -34, 14, 0 }, ra = { 62, 0, 4 }, la = { -50, 0, -54 }, rb = { 96, 0, 16 }, lb = { -34, 0, -22 }, kopf = { 10, -10, 0 }, tief = { 1.35 } })
local AUFBLICK = pose({ root = { 4, 8, 0 }, ra = { 14, 0, 20 }, la = { -10, 0, -24 }, rb = { 16, 0, 12 }, lb = { -18, 0, -14 }, kopf = { 16, -6, 0 }, tief = { 0.15 } })
local STAMPFEN1 = pose({ root = { 14, 0, 0 }, ra = { 120, 0, 40 }, la = { 120, 0, -40 }, rb = { 110, 0, 8 }, lb = { -6, 0, -8 }, kopf = { -16, 0, 0 } })
local STAMPFEN2 = pose({ root = { -30, 0, 0 }, ra = { -40, 0, 40 }, la = { -40, 0, -40 }, rb = { 40, 0, 10 }, lb = { -10, 0, -10 }, kopf = { 14, 0, 0 }, tief = { 0.6 } })
local SURF1 = pose({ root = { -14, 62, 0 }, ra = { 20, 0, 88 }, la = { 10, 0, -76 }, rb = { 30, 0, 38 }, lb = { 26, 0, -40 }, kopf = { 4, -56, 0 }, tief = { 0.85 } })
local SURF2 = pose({ root = { -24, 56, 0 }, ra = { -14, 0, 104 }, la = { 30, 0, -58 }, rb = { 40, 0, 34 }, lb = { 20, 0, -44 }, kopf = { 8, -52, 0 }, tief = { 1.15 } })
local TRICK = pose({ root = { -44, 60, 0 }, ra = { 30, 0, 40 }, la = { 60, 0, -120 }, rb = { 84, 0, 30 }, lb = { 80, 0, -30 }, kopf = { 20, -50, 0 }, tief = { 0.4 } })
local HELD1 = pose({ root = { 6, 18, 0 }, ra = { 8, 0, 22 }, la = { -8, 0, -26 }, rb = { 26, 0, 12 }, lb = { -14, 0, -14 }, kopf = { 6, -20, 0 }, tief = { 0.2 } })

local POSEN: { { any } } = {
	{ 0, RUHIG }, { WIRBEL - 0.12, RUHIG }, { WIRBEL + 0.08, KREIS1 }, { WIRBEL + 0.28, KREIS2 }, { WIRBEL + 0.46, KREIS1 }, { GRIFF - 0.12, AUSHOLEN }, { GRIFF - 0.02, AUSHOLEN }, { GRIFF + 0.08, WERFEN }, { 2.44, WERFEN }, { 2.60, HALTEN }, { RUCK, HALTEN },
	{ FLUG + 0.10, GEZOGEN }, { SCHLAG[1] - 0.16, GEZOGEN }, { SCHLAG[1] - 0.02, SPRUNGTRITT }, { SCHLAG[1] + 0.12, SPRUNGTRITT },
	{ SCHLAG[2] - 0.16, SAUSEN }, { SCHLAG[2] - 0.02, AUFWAERTS }, { SCHLAG[2] + 0.12, AUFWAERTS }, { SCHLAG[3] - 0.14, AUSHOLEN }, { SCHLAG[3], SENSE }, { SCHLAG[3] + 0.12, SENSE },
	{ SCHLAG[4] - 0.16, SAUSEN }, { SCHLAG[4] - 0.02, RUNDTRITT }, { SCHLAG[4] + 0.12, RUNDTRITT }, { SCHLAG[5] - 0.16, HAMMERN }, { SCHLAG[5] - 0.02, STAMPFEN2 }, { SCHLAG[5] + 0.16, STAMPFEN2 }, { 5.46, SAUSEN },
	{ GIPFEL, SAUSEN }, { GIPFEL + 0.10, AUSHOLEN }, { PENDEL, HAENGEN }, { LOS - 0.06, HAENGEN }, { LOS + 0.08, KUGEL_ }, { LUFT[1] - 0.12, KUGEL_ },
	{ LUFT[1], SPRUNGTRITT }, { LUFT[2] - 0.10, SAUSEN }, { LUFT[2], AUFWAERTS }, { LUFT[3] - 0.10, SAUSEN }, { LUFT[3], RUNDTRITT }, { LUFT[4] - 0.10, SAUSEN }, { LUFT[4], AUFWAERTS }, { LUFT[5] - 0.10, SAUSEN }, { LUFT[5], SPRUNGTRITT },
	{ DREH, SCHLEUDERN }, { WURF - 0.06, SCHLEUDERN }, { WURF + 0.02, HAMMERN }, { WURF + 0.14, STURZ }, { ZU, STURZ }, { ZU + 0.12, KUGEL_ }, { LAND - 0.16, KUGEL_ }, { LAND, LANDUNG }, { LAND + 0.32, LANDUNG }, { BLICK, AUFBLICK }, { FLUCHT, AUFBLICK },
	{ FLUCHT + 0.12, STAMPFEN1 }, { FLUCHT + 0.20, STAMPFEN2 }, { FLUCHT + 0.30, KUGEL_ }, { BRETT, SURF1 }, { 12.4, SURF2 }, { KANTE - 0.05, SURF1 }, { KANTE + 0.16, TRICK }, { HANG - 0.16, TRICK }, { HANG, SURF2 }, { 14.0, SURF1 }, { 14.35, SURF2 }, { 14.75, SURF1 }, { RAMPE - 0.08, SURF2 },
	{ RAMPE + 0.06, AUSHOLEN }, { RAMPE + 0.16, HAENGEN }, { ZIEL - 0.24, HAENGEN }, { ZIEL - 0.12, KUGEL_ }, { ZIEL, LANDUNG }, { ZIEL + 0.22, LANDUNG }, { ZIEL + 0.60, HELD1 }, { 99, HELD1 },
}
local function laufend(t: number): boolean
	return (t > 5.46 and t < GIPFEL)
end
local function posiere(gelenke: { Gelenk }, t: number, ort: Vector3, lenkung: CFrame)
	local i = 1
	while POSEN[i + 1][1] <= t do
		i += 1
	end
	local a, b = POSEN[i], POSEN[i + 1]
	local q = rampe(t, a[1], b[1])
	local x = if b[1] - a[1] < 0.2 then raus(q) else weich(q) -- schnelle Bewegungen schnappen
	local pa: Pose, pb: Pose = a[2], b[2]
	local atem = math.sin(t * 2.4) * 1.6
	if laufend(t) then -- Sprint: Arme und Beine gegengleich
		local w = math.sin(t * 27)
		local p = pose({ root = { -20, 9 * w, 0 }, ra = { 12 + 74 * w, 0, 8 }, la = { 12 - 74 * w, 0, -8 }, rb = { 20 - 78 * w, 0, 3 }, lb = { 20 + 78 * w, 0, -3 }, kopf = { 16, -8 * w, 0 }, tief = { 0.12 + 0.16 * math.abs(w) } })
		pa, pb = p, p
	end
	for _, g in gelenke do
		local wa, wb = pa[g.rolle], pb[g.rolle]
		local dreh = grad(wa[1], wa[2], wa[3]):Lerp(grad(wb[1], wb[2], wb[3]), x)
		if g.rolle == "ra" or g.rolle == "la" then
			dreh *= grad(atem, 0, 0)
		end
		local pos = g.basis.Position
		if g.rolle == "root" then
			pos += ort + lenkung:VectorToWorldSpace(V(0, -mix(pa.tief[1], pb.tief[1], x), 0))
			dreh = lenkung * dreh
		end
		g.setzen(C(pos) * dreh * g.basis.Rotation)
	end
end

local function schwung(x: number): number -- schnappt über das Ziel hinaus und federt zurück
	local c = 1.9
	return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2
end
local function huegel(x: number): number -- 0 → 1 → 0
	return math.sin(math.pi * math.clamp(x, 0, 1))
end
local function kurve(punkte: { Vector3 }, x: number): Vector3 -- weiche Kurve durch alle Punkte
	local n = #punkte - 1
	local u = math.clamp(x, 0, 1) * n
	local i = math.min(math.floor(u), n - 1)
	local f = u - i
	local a, b, c, d = punkte[math.max(i, 1)], punkte[i + 1], punkte[i + 2], punkte[math.min(i + 3, n + 1)]
	return (b * 2 + (c - a) * f + (a * 2 - b * 5 + c * 4 - d) * (f * f) + (b * 3 - a - c * 3 + d) * (f * f * f)) * 0.5
end
local function wuerfel(i: number, j: number): number -- fester Zufall 0..1
	local s = math.sin(i * 127.1 + j * 311.7) * 43758.5453
	return s - math.floor(s)
end
local STOESSE = { { GRIFF + 0.45, 1.2, 5 }, { SCHLAG[1], 3.4, 5 }, { SCHLAG[2], 2.4, 6 }, { SCHLAG[3], 2.4, 6 }, { SCHLAG[4], 2.6, 6 }, { SCHLAG[5], 3.4, 5 }, { NADEL + 0.05, 3.2, 1.6 }, { GIPFEL, 1.6, 5 }, { LUFT[1], 2, 8 }, { LUFT[2], 2, 8 }, { LUFT[3], 2, 8 }, { LUFT[4], 2, 8 }, { LUFT[5], 2.6, 7 }, { ZU, 8, 2 }, { LAND, 2.6, 5 }, { BLICK + 0.1, 1.6, 1.2 }, { FLUCHT + 0.2, 2, 5 }, { HANG, 5, 4 }, { ZIEL, 2, 5 }, { RUHE + 0.42, 0.8, 5 } }

-- Töne aus Studios eigenen Dateien, falls kein eigener Soundtrack eingetragen ist
local KNALL_TON, WUSCH_TON, KLICK_TON = "rbxasset://sounds/impact_explosion_03.mp3", "rbxasset://sounds/Rocket whoosh 01.wav", "rbxasset://sounds/clickfast.wav"
local TOENE: { { any } } = {
	{ 0.1, WUSCH_TON, 0.7, 1.0 }, { WIRBEL, WUSCH_TON, 1.5, 0.8 }, { WIRBEL + 0.3, WUSCH_TON, 1.8, 0.9 }, { GRIFF, WUSCH_TON, 1.1, 1.6 }, { GRIFF + 0.5, KLICK_TON, 0.6, 1.6 }, { FLUG, WUSCH_TON, 0.9, 1.6 },
	{ SCHLAG[1], KNALL_TON, 1.2, 1.8 }, { SCHLAG[2], KNALL_TON, 1.5, 1.5 }, { SCHLAG[3], KNALL_TON, 1.4, 1.5 }, { SCHLAG[4], KNALL_TON, 1.6, 1.5 }, { SCHLAG[5], KNALL_TON, 1.1, 1.8 }, { NADEL, KNALL_TON, 0.45, 2 }, { GIPFEL, WUSCH_TON, 1.0, 1.4 }, { PENDEL + 0.2, WUSCH_TON, 0.7, 1.6 },
	{ LUFT[1], KNALL_TON, 1.7, 1.4 }, { LUFT[2], KNALL_TON, 1.8, 1.4 }, { LUFT[3], KNALL_TON, 1.9, 1.4 }, { LUFT[4], KNALL_TON, 2.0, 1.4 }, { LUFT[5], KNALL_TON, 1.5, 1.6 }, { DREH, WUSCH_TON, 1.2, 1.4 }, { WURF, WUSCH_TON, 0.8, 1.8 }, { ZU, KNALL_TON, 0.35, 2.4 }, { LAND, KNALL_TON, 1.3, 1.2 },
	{ BLICK, KNALL_TON, 0.3, 1.8 }, { FLUCHT + 0.2, KNALL_TON, 1.2, 1.4 }, { BRETT, WUSCH_TON, 0.5, 2 }, { KANTE, WUSCH_TON, 0.8, 1.6 }, { HANG, KNALL_TON, 0.9, 1.8 }, { 14.3, WUSCH_TON, 0.5, 2 }, { RAMPE, WUSCH_TON, 1.0, 1.6 }, { ZIEL, KNALL_TON, 1.2, 1.2 }, { RUHE + 0.42, KLICK_TON, 0.5, 1.2 },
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
	meine.Name = "KettensturmEffekte"
	buehne = meine
	local ziel = basis * V(0, zielHoehe, FERN)
	local welt = basis * C(0, zielHoehe, 0) -- die Welt richtet sich nach der Höhe der Gegner

	local function buckel(t: number, a: number, b: number, rand: number): number -- weich an, weich aus
		return weich(rampe(t, a, a + rand)) * (1 - weich(rampe(t, b - rand, b)))
	end
	-- Gelände: Hochfläche bis z=56, dann bricht der Hang ab
	local function boden(z: number): number
		if not mitBuehne or z <= 56 then
			return 0
		end
		return -(0.5 * (z - 56) + 14 * (1 - math.exp(-(z - 56) / 22)))
	end
	local FLANKE = { 0, 14, 37, 78, 130, 172, 215, 258, 300, 345, 390 } -- Bergflanke hinter der Hochfläche, alle 40 Studs ab z=-120
	local function flanke(z: number): number
		if not mitBuehne or z > -120 then
			return 0
		end
		local u = math.min((-120 - z) / 40, 9.99)
		local i = math.floor(u)
		return mix(FLANKE[i + 1], FLANKE[i + 2], u - i)
	end
	local TURM: { { any } } = { -- Felsnadeln: Ort, Größe, Drehung, Start, Sorte
		{ V(-16, 0, -82), 0.90, 38.7, 0, 1 }, { V(18, 0, -88), 1.28, 200, 0.05, 2 }, { V(30, 0, -46), 0.72, 90, 0.10, 1 }, { V(-34, 0, -48), 0.62, 250, 0.08, 2 }, { V(-4, 0, -116), 0.70, 140, 0.13, 1 },
	}
	local WAND = { 4.3, 5.4, 6.3, 7.0, 7.3, 6.0, 5.2, 4.9, 5.0, 5.2, 5.3, 5.0, 4.2, 3.6, 2.6 } -- Dicke der ersten Nadel alle 4 Studs
	local ZIELORT = V(8, boden(408), 408)
	local ZIELHOEHE = 43.2
	local function kreis(i: number): Vector3
		return V(math.sin(math.rad(72 * i)), 0, math.cos(math.rad(72 * i)))
	end
	local function luftort(i: number, t: number): Vector3 -- hier schweben die Gegner für die Luft-Combo
		local a = math.rad(144 * i)
		return MITTE + V(13 * math.sin(a), 86 + 4 * ((i * 2) % 3) + 1.2 * math.sin(t * 3 + i), 13 * math.cos(a))
	end
	local function kampfort(i: number): Vector3 -- hier steht der Held beim Schlag
		return if i == 1 then MITTE + kreis(1) * 9 + V(-1.6, 0, 3.0) else MITTE + kreis(i) * 5.9
	end
	local function brettweg(t: number): Vector3 -- Fahrt vor der Lawine
		if t < KANTE then
			local x = rampe(t, BRETT, KANTE)
			return V(-3 * math.sin(x * 7), 0, -30 + 86 * (0.35 * x + 0.65 * x * x))
		elseif t < HANG then
			local x = rampe(t, KANTE, HANG)
			local z = 56 + 116 * x
			local e = boden(172)
			return V(-3 * math.sin(7) * (1 - x), mix(0, e, x * (0.35 + 0.65 * x)) + 17 * huegel(x) * (1 - 0.4 * x), z)
		end
		local x = rampe(t, HANG, RAMPE)
		local z = 172 + 204 * x
		local y = boden(z)
		return V(11 * math.sin(x * 11) * weich(rampe(x, 0, 0.12)) * (1 - 0.6 * rampe(x, 0.85, 1)), y, z)
	end

	-- Wo ist der Held? Füße, Oben, Blickrichtung, dazu Salto und Schraube in Grad
	local function lageRoh(t: number): (Vector3, Vector3, Vector3, number, number)
		local vorn = V(0, 0, -1)
		if t < FLUG then
			return V(0, 0, 0), OBEN, vorn, 0, 0
		elseif t < SCHLAG[1] then
			local x = rampe(t, FLUG, SCHLAG[1] - 0.02)
			local z = kampfort(1)
			return V(0, 0, 0):Lerp(z, 0.35 * x + 0.65 * x * x) + V(0, 1.7 * huegel(x) + 0.6 * x, 0), OBEN, (z - V(0, 0, 0)).Unit, 0, 0
		elseif t < 5.50 then
			local i = 1
			while i < 5 and t >= SCHLAG[i + 1] - 0.24 do
				i += 1
			end
			local z = kampfort(i)
			if i == 1 then
				return z + V(-0.6, 0.6 * (1 - rampe(t, SCHLAG[1], SCHLAG[1] + 0.12)), -2.2) * raus(rampe(t, SCHLAG[1], SCHLAG[2] - 0.24)), OBEN, vorn, 0, 0
			end
			local a = if i == 2 then kampfort(1) + V(-0.6, 0, -2.2) else kampfort(i - 1)
			local x = weich(rampe(t, SCHLAG[i] - 0.24, SCHLAG[i] - 0.03))
			local hoch = if i == 3 then 0.6 elseif i == 5 then 7 elseif i == 4 then 3.4 else 1.0
			local dreh = if i == 4 then 360 * x elseif i == 3 then -360 * x else 0
			return a:Lerp(z, x) + V(0, hoch * huegel(x), 0), OBEN, kreis(i), if i == 5 then -360 * x else 0, dreh
		elseif t < LAUF then -- Sprint zur ersten Nadel
			local d = V(16, 0, 20).Unit
			local fuss_ = TURM[1][1] + d * 4.6
			local a = kampfort(5)
			return a:Lerp(fuss_, rampe(t, 5.50, LAUF)), OBEN, (fuss_ - a).Unit, 0, 0
		elseif t < GIPFEL then -- senkrecht nach oben
			local d = V(16, 0, 20).Unit
			local x = rampe(t, LAUF, GIPFEL)
			local y = 1.5 + 49 * (0.3 * x + 0.7 * x * x)
			local u = y / 0.9 / 4
			local i = math.min(math.floor(u), 13)
			local dick = mix(WAND[i + 1], WAND[i + 2], u - i) * 0.9
			local kipp = raus(rampe(t, LAUF, LAUF + 0.1))
			return TURM[1][1] + d * (dick + 0.4) + V(0, y, 0), OBEN:Lerp(d, kipp).Unit, (-d):Lerp(OBEN, kipp).Unit, 0, 0
		end
		local w0 = math.atan2(-22, 12)
		local N2: Vector3 = TURM[2][1]
		local function pendel(x: number): Vector3
			local a = w0 - math.rad(240) * x
			local r = mix(25, 20, x)
			return N2 + V(math.sin(a) * r, 66 - 24 * huegel(x) + 16 * x * x, math.cos(a) * r)
		end
		if t < PENDEL then
			local d = V(16, 0, 20).Unit
			local a: Vector3 = TURM[1][1] + d * 3.4 + V(0, 50.5, 0)
			local x = rampe(t, GIPFEL, PENDEL)
			local z = pendel(0)
			return a:Lerp(z, x) + V(0, 5 * huegel(x), 0), OBEN, (V(z.X - a.X, 0, z.Z - a.Z)).Unit, 0, 0
		elseif t < LOS then
			local x = rampe(t, PENDEL, LOS)
			local e = 0.25 * x + 0.75 * weich(x)
			local p, q = pendel(e), pendel(math.min(e + 0.02, 1.02))
			local seil = (N2 + V(0, 76, 0) - p).Unit
			return p, (seil + OBEN * 0.5).Unit, (q - p).Unit, 0, 0
		elseif t < LUFT[1] then
			local x = rampe(t, LOS, LUFT[1] - 0.03)
			local a, b = pendel(1), luftort(1, LUFT[1]) + V(0, -2.4, 2.6)
			return a:Lerp(b, x) + V(0, 13 * huegel(x), 0), OBEN, V(b.X - a.X, 0, b.Z - a.Z).Unit, -720 * weich(x), 0
		elseif t < DREH then
			local i = 1
			while i < 5 and t >= LUFT[i] do
				i += 1
			end
			if t >= LUFT[5] then
				local x = weich(rampe(t, LUFT[5], DREH))
				local a = luftort(5, LUFT[5]) + V(0, -2.4, 0)
				local b = V(0, 103, FERN)
				return a:Lerp(b, x), OBEN, V(b.X - a.X, 0, b.Z - a.Z).Unit, 0, 360 * x
			end
			local a, b = luftort(i - 1, LUFT[i - 1]) + V(0, -2.4, if i == 2 then 2.6 else 0), luftort(i, LUFT[i]) + V(0, -2.4, 0)
			local x = weich(rampe(t, LUFT[i - 1] + 0.02, LUFT[i] - 0.01))
			return a:Lerp(b, x), OBEN, V(b.X - a.X, 0, b.Z - a.Z).Unit, 0, 360 * x * (if i % 2 == 0 then 1 else -1)
		elseif t < ZU then
			local x = rampe(t, WURF, ZU)
			return V(0, 103 - 86 * x ^ 2.2, FERN), OBEN, vorn, 0, 0
		elseif t < FLUCHT then
			local x = rampe(t, ZU, LAND)
			local rutsch = 5 * raus(rampe(t, LAND, LAND + 0.5))
			return V(0, 17 * (1 - x) + 15 * huegel(x), mix(FERN, -39, x) + rutsch), OBEN, vorn, 360 * weich(x), 0
		elseif t < BRETT then
			local x = rampe(t, FLUCHT + 0.22, BRETT)
			local w = math.rad(180 * weich(rampe(t, FLUCHT, FLUCHT + 0.3)))
			return V(0, 9 * huegel(x) + 0.36 * x, mix(-34, -30, x)), OBEN, V(math.sin(w), 0, -math.cos(w)), 0, 0
		elseif t < RAMPE then
			local p, q = brettweg(t), brettweg(t + 0.03)
			local d = (q - p).Unit
			local n = V(0, d.Z, -d.Y).Unit
			local neig = (brettweg(t + 0.10).X - 2 * p.X + brettweg(t - 0.10).X) * 0.16
			local x = rampe(t, KANTE + 0.05, HANG - 0.05)
			if t > KANTE and t < HANG then
				n = OBEN:Lerp(n, 0.5).Unit
			end
			return p + n * 0.36, (n + V(math.clamp(neig, -0.6, 0.6), 0, 0)).Unit, d, 0, 360 * weich(x)
		elseif t < ZIEL then
			local x = rampe(t, RAMPE, ZIEL)
			local a = brettweg(RAMPE)
			local gipfel = ZIELORT + V(0.25, ZIELHOEHE, -0.4)
			local e = kurve({ a, V(-14, mix(a.Y, gipfel.Y, 0.55), 396), V(-10, gipfel.Y + 6, 424), V(6, gipfel.Y + 12, 420), gipfel }, 0.35 * x + 0.65 * weich(x))
			return e, OBEN, V(0.2, 0, 1).Unit, -360 * weich(rampe(t, ZIEL - 0.42, ZIEL - 0.04)), 0
		end
		return ZIELORT + V(0.25, ZIELHOEHE, -0.4), OBEN, V(0.2, 0, 1).Unit, 0, 0
	end
	local function lage(t: number): (Vector3, CFrame) -- Verschiebung und Drehung der Figur
		local fuss, hoch, blick, salto, schraube = lageRoh(t)
		blick = (blick - hoch * blick:Dot(hoch)).Unit
		local cf = CFrame.fromMatrix(V(0, 0, 0), blick:Cross(hoch), hoch) * grad(0, schraube, 0) * grad(salto, 0, 0)
		return fuss + hoch * 3 - V(0, 3, 0), cf
	end
	local function mitte(t: number): Vector3
		local fuss, hoch = lageRoh(t)
		return fuss + hoch * 3
	end
	local function ruhig(t: number, w: number): Vector3 -- geglätteter Ort für die Kamera
		local s = V(0, 0, 0)
		for k = -3, 3 do
			s += mitte(t + k * w)
		end
		return s / 7
	end
	local function lawine(t: number): number -- z der Lawinenfront
		local K = { { BLICK, -470 }, { 11.5, -300 }, { BRETT, -120 }, { KANTE, 6 }, { HANG, 124 }, { 14.6, 268 }, { RAMPE, 358 }, { 15.9, 430 }, { 17.0, 560 }, { 99, 600 } }
		for i = 1, #K - 1 do
			if t < K[i + 1][1] then
				return mix(K[i][2], K[i + 1][2], rampe(t, K[i][1], K[i + 1][1]))
			end
		end
		return 600
	end
	local function buendel(t: number): Vector3 -- alle Gegner zusammengebunden
		if t < WURF then
			local x = rampe(t, DREH, WURF)
			local a = math.rad(-840 * x ^ 1.35)
			return V(0, 105, FERN) + V(math.sin(a) * 17, 5 * math.sin(a * 1.0 + 0.6), math.cos(a) * 17)
		end
		local x = rampe(t, WURF, ZU)
		return buendel(WURF - 0.0001):Lerp(MITTE + V(0, 2, 0), x ^ 1.7) + V(0, 14 * huegel(math.min(x * 1.6, 1)) * (1 - x), 0)
	end

	-- Kameraeinstellungen: von, bis, Funktion(t, x) → Auge, Blick, FOV, Neigung
	type Sicht = (t: number, x: number) -> (Vector3, Vector3, number, number)
	local hochkant = false
	local SICHTEN: { { any } } = {}
	local function sicht(a: number, b: number, f: Sicht)
		table.insert(SICHTEN, { a, b, f })
	end
	local function haken(t: number): Vector3 -- Spitze des Hakens beim Wurf
		local x = rampe(t, GRIFF, 2.42)
		if x < 1 then
			local w = 1 - x
			return V(1.2, 4.6, -2):Lerp(MITTE + V(-17, 3, 2), 0.25 * x + 0.75 * x * x) + V(3.2 * math.sin(x * 13) * w, 2.2 * math.cos(x * 13) * w + 3 * huegel(x), 0)
		end
		local y = rampe(t, 2.42, 2.86)
		local a = math.rad(-83 + 760 * y)
		local r = mix(17, 10.5, y)
		return MITTE + V(math.sin(a) * r, 3, math.cos(a) * r)
	end
	sicht(0, WIRBEL, function(t, x) -- Flug vom Gipfel herab
		local e = 0.55 * x + 0.45 * raus(x)
		local p = if mitBuehne then kurve({ V(-70, 250, -385), V(-58, 172, -306), V(-34, 84, -226), V(-16, 30, -150), V(9, 6.0, -70), V(9, 3.0, -20), V(5.5, 3.2, -9.5) }, e) else kurve({ V(-64, 52, -330), V(-46, 33, -232), V(-22, 12, -128), V(10, 4.6, -52), V(8, 3.0, -17), V(5.5, 3.2, -9.5) }, e)
		return p, V(0, 3.2, 0):Lerp(MITTE, 0.6 * (1 - weich(rampe(x, 0.2, 0.75)))), mix(84, 58, weich(x)), 16 * math.sin(e * 6.2) * (1 - x)
	end)
	sicht(WIRBEL, GRIFF - 0.05, function(t, x)
		local a = math.rad(mix(150, -18, weich(x)))
		local r = mix(9.4, 7.6, x) * (if hochkant then 1.25 else 1)
		return V(math.sin(a) * r, mix(1.6, 5.0, x), math.cos(a) * r), V(0, 3.9, -0.6 - 2 * x), 66, mix(-7, 6, x)
	end)
	sicht(GRIFF - 0.05, 2.46, function(t, x) -- die Kamera reitet auf dem Haken
		local p, q = haken(t), haken(t + 0.06)
		local d = (q - p).Unit
		return haken(t - 0.03) + V(1.3, 1.5, 0) - V(0, 0, -1) * mix(3, 6, x), p + V(d.X * 5, d.Y * 5 - 0.6, -18), mix(80, 96, x), 26 * math.sin(x * 9)
	end)
	sicht(2.46, FLUG, function(t, x)
		local a = math.rad(mix(62, 20, x))
		return MITTE + V(math.sin(a) * 27, mix(9, 5, x), math.cos(a) * 27), MITTE + V(0, 3.4, 0), 64, mix(8, -4, x)
	end)
	sicht(FLUG, SCHLAG[1] - 0.03, function(t, x) -- Seite an Seite, dicht über dem Schnee
		local c = ruhig(t, 0.012)
		return V(c.X + mix(8, 6.5, x), mix(1.5, 1.1, x), c.Z - mix(9, 1.5, x)), c + V(0, -0.4, mix(1, -4, x)), mix(78, 90, x), mix(-10, 9, x)
	end)
	sicht(SCHLAG[1] - 0.03, NADEL, function(t, x) -- eine einzige Runde um den ganzen Kampf
		local c = ruhig(t - 0.03, 0.03)
		local k = 1
		while k < 5 and t > SCHLAG[k + 1] do
			k += 1
		end
		local a = math.rad(72 * (k + rampe(t, SCHLAG[k], SCHLAG[k + 1] or NADEL + 0.2)) - 104) -- auf der Seite, die schon freigekämpft ist
		local punch = 0
		for _, s in SCHLAG do
			if t > s then
				punch += math.exp(-(t - s) * 9)
			end
		end
		local r = mix(6.4, (11.5 - 1.8 * math.min(punch, 1)) * (if hochkant then 1.15 else 1), weich(rampe(t, SCHLAG[2], SCHLAG[3])))
		return MITTE + V(math.sin(a) * r, 1.6 + 2.6 * (0.5 + 0.5 * math.sin(a * 1.5)), math.cos(a) * r), c * 0.86 + (MITTE + V(0, 4.0, 0)) * 0.14 + V(0, 0.8 * math.min(punch, 1), 0), 76 - 8 * math.min(punch, 1), 7 * math.sin(a * 2)
	end)
	sicht(NADEL, LAUF + 0.02, function(t, x)
		return V(mix(19, 14, x), 1.8, mix(-38, -44, x)), V(-4, mix(10, 30, weich(x)), -84), 88, mix(-4, 5, x)
	end)
	sicht(LAUF + 0.02, GIPFEL + 0.04, function(t, x) -- klebt am Läufer
		local c = ruhig(t, 0.012)
		local d = V(16, 0, 20).Unit
		return c + d * mix(6.5, 9, x) + V(mix(3.5, -5, x), mix(-7, -10, x), mix(-2, 3, x)), c + V(0, mix(4, 7, x), 0), 88, mix(-14, 16, x)
	end)
	sicht(GIPFEL + 0.04, LOS, function(t, x) -- im Kreis um die Nadel geschleudert
		local p = ruhig(t - 0.05, 0.02)
		local n: Vector3 = TURM[2][1]
		local a = V(p.X - n.X, 0, p.Z - n.Z)
		return V(n.X, 0, n.Z) + a * mix(1.62, 1.75, x) + V(0, p.Y + mix(5, -4, x) + 12 * huegel(x), 0), mitte(t):Lerp(V(n.X, p.Y + 4, n.Z), 0.12), 80, mix(-14, 14, x)
	end)
	sicht(LOS, LUFT[1] - 0.04, function(t, x) -- gegen die Wolken
		local c = ruhig(t, 0.02)
		local a = math.rad(mix(-30, 25, x))
		return c + V(math.sin(a) * -13, mix(-7, -5, x), math.cos(a) * -13), c + V(0, 1, 0), mix(74, 64, x), mix(10, -6, x)
	end)
	sicht(LUFT[1] - 0.04, DREH, function(t, x) -- fünf Treffer als Stern
		local a = math.rad(mix(20, 200, x))
		local r = if hochkant then 40 else 29
		local c = ruhig(t, 0.02)
		return MITTE + V(math.sin(a) * r, 90 + 9 * math.sin(x * 5), math.cos(a) * r), c * 0.45 + (MITTE + V(0, 90, 0)) * 0.55, 66, mix(10, -12, x)
	end)
	sicht(DREH, WURF, function(t, x) -- an den Helden geheftet, die Welt dreht sich
		local c, b = mitte(t), buendel(t)
		local d = V(b.X - c.X, 0, b.Z - c.Z).Unit
		local s = d:Cross(OBEN)
		return c - d * (if hochkant then 13 else 10) + s * 4 + V(0, 4.4, 0), c + d * 7 + V(0, -0.8, 0), 82, 9 * math.sin(x * 6)
	end)
	sicht(WURF, ZU, function(t, x) -- Sturzflug
		local c = mitte(t)
		return c + V(5, mix(6, 15, x), mix(9, 7, x)), c:Lerp(MITTE, 0.18), mix(80, 98, x), mix(0, 50, rein(x))
	end)
	sicht(ZU, LAND - 0.02, function(t, x)
		return V(mix(24, 17, x), mix(4, 2.6, x), mix(-10, -16, x)), (MITTE + V(0, 16, 0)):Lerp(V(0, 5, -45), weich(x)), mix(94, 78, x), mix(8, -3, x)
	end)
	sicht(LAND - 0.02, BLICK, function(t, x)
		local a = math.rad(mix(-150, -118, weich(x)))
		local r = if hochkant then 13.5 else 8.6
		return V(math.sin(a) * r, mix(1.3, 2.4, x), -34 + math.cos(a) * r), V(0, mix(2.4, 4.0, weich(x)), -34.4), 56, mix(-6, 3, x)
	end)
	sicht(BLICK, FLUCHT, function(t, x) -- der Berg bricht
		return V(if hochkant then 1.2 else mix(6.5, 4.5, x), 3.4, mix(-17, -19, x)), V(-2, mix(74, 62, x), -330), mix(62, 50, weich(x)), 0
	end)
	sicht(FLUCHT, BRETT + 0.06, function(t, x)
		local a = math.rad(mix(-24, 16, weich(x)))
		return V(math.sin(a) * 12, mix(1.5, 2.6, x), -32 + math.cos(a) * 12), V(0, 4.2, -34), mix(66, 74, x), mix(5, -4, x)
	end)
	sicht(BRETT + 0.06, KANTE + 0.02, function(t, x) -- rückwärts vor dem Helden her
		local c = ruhig(t, 0.012)
		return c + V(mix(-6, 5, weich(x)), mix(-0.6, 0.4, x), mix(12, 13, x)), c + V(0, 1.8, -5), 78, mix(-7, 7, x)
	end)
	sicht(KANTE + 0.02, HANG - 0.05, function(t, x) -- der große Sprung
		local c = ruhig(t, 0.016)
		local a = math.rad(mix(64, -58, 0.5 * x + 0.5 * weich(x)))
		local r = if hochkant then 15 else 12.5
		return c + V(math.sin(a) * r, mix(-4.5, 5, x), math.cos(a) * r), c + V(0, 0.4, 0), 76, mix(12, -12, x)
	end)
	sicht(HANG - 0.05, 14.62, function(t, x) -- Verfolgung durch die Bäume
		local c = ruhig(t - 0.05, 0.03)
		local p = V(c.X * 0.75, mitte(t).Y, c.Z)
		return p + V(1.5 * math.sin(x * 5), mix(5.0, 3.0, x), -7.6), p + V(0, -4.4, 12), mix(76, 88, x), 8 * math.sin(x * 9)
	end)
	sicht(14.62, RAMPE - 0.02, function(t, x) -- die Lawine holt auf
		local c = ruhig(t, 0.014)
		return c + V(mix(6, -5, weich(x)), mix(-3.6, -4.4, x), mix(12.5, 10.5, x)), c + V(0, 2.2, -7), mix(76, 88, x), mix(8, -9, x)
	end)
	sicht(RAMPE - 0.02, ZIEL - 0.06, function(t, x) -- mit der Kette auf die letzte Nadel
		local c = ruhig(t, 0.03)
		local a = math.rad(mix(150, 40, x))
		return ZIELORT + V(math.sin(a) * 34, mix(20, ZIELHOEHE + 5, weich(x)), math.cos(a) * 34), c:Lerp(ZIELORT + V(0, ZIELHOEHE * 0.8, 0), 0.3), 74, mix(-9, 6, x)
	end)
	sicht(ZIEL - 0.06, RUHE, function(t, x) -- Held über dem Schneemeer
		local c = mitte(ZIEL + 1)
		local a = math.rad(mix(-62, 24, 0.5 * x + 0.5 * weich(x)))
		local r = mix(10.5, 17, weich(x)) * (if hochkant then 1.15 else 1)
		return c + V(math.sin(a) * r, mix(-1.6, 0.4, x), math.cos(a) * r), c + V(0, 1.0, 0), 60, mix(-5, 0, x)
	end)
	local GAG = V(-6, boden(436) + 0.6, 436)
	sicht(RUHE, 99, function(t, x)
		local y = rampe(t, RUHE, DAUER)
		return GAG + V(mix(6, 3.0, weich(y)), mix(2.0, 3.0, weich(y)) - 3.2, mix(10.5, 13.5, weich(y)) * (if hochkant then 1.4 else 1)), GAG + V(0.8, 2.6, 0), 60, 0
	end)
	local function kamera(t: number): (CFrame, number, Vector3, Vector3)
		local k = SICHTEN[#SICHTEN]
		for _, s in SICHTEN do
			if t >= s[1] and t < s[2] then
				k = s
				break
			end
		end
		local auge, blick, fov, neigung = (k[3] :: Sicht)(t, rampe(t, k[1], k[2]))
		local grund_ = boden(auge.Z) + flanke(auge.Z) + (if auge.Z < -120 then 7 else 0.7)
		auge = V(auge.X, math.max(auge.Y, grund_), auge.Z)
		if hochkant then
			fov = math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * 1.36)), 104)
		end
		local w = 0.10 + 0.5 * buckel(t, BRETT, RAMPE, 0.1) + 0.5 * buckel(t, NADEL, GIPFEL, 0.1) + 0.7 * buckel(t, WURF, ZU, 0.1)
		for _, s in STOESSE do
			if t > s[1] then
				w += s[2] * math.exp(-(t - s[1]) * s[3])
			end
		end
		local cf = CFrame.lookAt(auge, blick) * grad(0, 0, neigung)
		local schuettel = CFrame.Angles(math.sin(t * 61) * w * 0.009 + math.sin(t * 2.1) * 0.004, math.sin(t * 53 + 1) * w * 0.009 + math.sin(t * 1.7) * 0.004, math.sin(t * 41 + 2) * w * 0.008)
		return cf * schuettel * C(math.sin(t * 57) * w * 0.07, math.sin(t * 67) * w * 0.07, 0), fov, auge, blick
	end

	-- Welt -------------------------------------------------------------------------
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local function dazu(f: Form, cf: CFrame, s: Vector3?)
		table.insert(statisch, { f = f, cf = cf, s = s })
	end
	local himmel: { Form } = {}
	local wolken: { { f: Sprite, p: Vector3, g: number, d: number } } = {}
	if mitBuehne then
		for i = 1, 8 do -- vier Viertel oben, dieselben gespiegelt darunter (Dunst bis zur Wolkendecke)
			himmel[i] = form("himmel", "himmel" .. tostring((i - 1) % 4 + 1), WEISS, false, true)
		end
		dazu(form("boden", "schnee"), C(0, 0, 0))
		dazu(form("hang", "schnee"), C(0, 0, 0))
		dazu(form("berg1", "berg1_t"), C(10, -70, -760) * grad(0, 200, 0), V(700, 560, 640))
		for i, b in { { -900, -520, 1, 40, 620, 470 }, { 860, -640, 2, 160, 600, 430 }, { -1080, 160, 2, 280, 560, 520 }, { 1040, 120, 1, 90, 620, 500 }, { -760, 900, 1, 330, 640, 430 }, { 700, 1000, 2, 20, 620, 400 }, { -150, 1260, 2, 220, 560, 330 }, { 420, -1150, 1, 120, 520, 560 }, { -430, -1160, 2, 60, 560, 600 } } do
			dazu(form("berg" .. tostring(b[3]), "berg" .. tostring(b[3]) .. "_t", nil, false), C(b[1], -330, b[2]) * grad(0, b[4], 0), V(b[5], b[6] + 120, b[5]))
		end
		for i = 1, 54 do -- Felsen mit Schneehauben
			local z = -120 + 11 * i + zufall(-5, 5)
			local seite = if i % 2 == 0 then 1 else -1
			local x = seite * ((if z > 50 then 33 else 78) + zufall(0, 44))
			local n = tostring(i % 3 + 1)
			local g = zufall(3.2, 10.5)
			local cf = C(x, boden(z) + zufall(1, 6) + (if z > 50 then 2 else 4), z) * grad(zufall(-12, 12), zufall(0, 360), zufall(-12, 12))
			dazu(form("fels" .. n, "fels"), cf, eins(g))
			dazu(form("fels" .. n .. "_s", "schnee"), cf, eins(g))
		end
		for i = 1, 66 do -- verschneite Tannen am Hang
			local z = 66 + 6.1 * i + zufall(-4, 4)
			local seite = if i % 2 == 0 then 1 else -1
			local x = seite * (24 + zufall(0, 1) ^ 1.5 * 62)
			if not ((V(x, 0, z) - V(8, 0, 408)).Magnitude < 30) then
				local cf = C(x, boden(z) + 0.4 + math.max(math.abs(x) - 30, 0) * 0.16, z) * grad(zufall(-3, 3), zufall(0, 360), zufall(-3, 3))
				local s = zufall(0.75, 1.5)
				dazu(form("tanne_h", "rinde"), cf, eins(s))
				dazu(form("tanne_n", "nadel"), cf, V(s, s * zufall(0.95, 1.15), s))
				dazu(form("tanne_s", "schnee"), cf, eins(s))
			end
		end
		local decke = teil(BLOCK, V(2040, 4, 2040), RGB(214, 221, 234)) -- geschlossene Wolkendecke tief unten
		decke.Material = GLATT
		decke.Transparency = 0
		decke.CFrame = basis * C(0, -345, 60)
		decke.Parent = buehne
		for i = 1, 44 do -- Wolkenmeer unter den Gipfeln
			local a, r = i * 2.39996, 330 + 760 * (i / 44) ^ 0.7
			wolken[i] = { f = sprite("staub" .. tostring(i % 3 + 1), RGB(236, 238, 246), 0.86), p = V(math.sin(a) * r, -300 + 46 * wuerfel(i, 1), 100 + math.cos(a) * r), g = 330 + 170 * wuerfel(i, 2), d = 360 * wuerfel(i, 3) }
		end
	end
	local nadeln = {}
	for i, d in TURM do
		nadeln[i] = { form("nadel" .. tostring(d[5]), "fels"), form("nadel" .. tostring(d[5]) .. "_s", "schnee") }
	end
	local ziel_ = { form("nadel2", "fels"), form("nadel2_s", "schnee") }
	local krater = { form("krater", "fels"), form("kraterboden", "fels", nil, false) }
	local platte = form("platte", "fels")
	-- Kette: Glieder, glühender Kern, Flammen
	local glieder: { Form } = {}
	for i = 1, 190 do
		glieder[i] = form("glied", "eisen")
	end
	local kern: { Form } = {}
	for i = 1, 70 do
		kern[i] = form("strahl", nil, RGB(255, 120, 30))
	end
	local flammen: { Sprite } = {}
	for i = 1, 110 do
		flammen[i] = sprite("flamme" .. tostring(i % 2 + 1), RGB(255, 255, 255), 1.7)
	end
	local glut: { Sprite } = {}
	for i = 1, 40 do
		glut[i] = sprite("schein", RGB(255, 120, 36), 1.1)
	end
	local enterhaken = form("haken", "eisen")
	-- Teilchen
	local staub: { Sprite } = {}
	for i = 1, 270 do
		staub[i] = sprite("staub" .. tostring(i % 3 + 1), RGB(255, 255, 255), 0.97)
	end
	local sonne = { sprite("schein", RGB(255, 226, 176), 1.5), sprite("schein", RGB(255, 246, 226), 3) }
	local klumpen = form("fels2", "schnee")
	local rauch: { Sprite } = {}
	for i = 1, 26 do
		rauch[i] = sprite("rauch1", RGB(255, 255, 255), 0.9)
	end
	local funken: { Form } = {}
	for i = 1, 130 do
		funken[i] = form("funke", nil, if i % 3 == 0 then RGB(255, 236, 180) else RGB(255, 150, 50))
	end
	local steine: { Form } = {}
	for i = 1, 110 do
		steine[i] = form("split" .. tostring(i % 3 + 1), if i % 3 == 0 then "fels" else "schnee")
	end
	local flocken: { Sprite } = {}
	for i = 1, 120 do
		flocken[i] = sprite("schein", RGB(255, 255, 255), 1.0)
	end
	local ringe = { bodenbild("ring", RGB(255, 255, 255), 1), bodenbild("ring", RGB(255, 255, 255), 1), bodenbild("ring", RGB(255, 226, 190), 1) }
	local blitz, stern = sprite("schein", RGB(255, 196, 120), 1.6), sprite("strahlen", RGB(255, 240, 214), 1.8)
	local lampen: { { p: BasePart, l: PointLight } } = {}
	for i = 1, 3 do
		local p = teil(BLOCK, V(0.1, 0.1, 0.1), WEISS)
		local l = Instance.new("PointLight")
		l.Color = RGB(255, 176, 74)
		l.Range = 26
		l.Brightness = 0
		l.Enabled = false
		l.Shadows = false
		l.Parent = p
		lampen[i] = { p = p, l = l }
	end
	-- Umhang: ein echtes Netz, das jedes Bild neu gelegt wird
	local SPALTEN, REIHEN = 7, 27
	local stoffnetz = AssetService:CreateEditableMesh() :: EditableMesh
	local stoffpunkte: { number }, stoffnormalen: { number } = {}, {}
	local umhang: MeshPart
	do
		local d = netze["umhang"]
		local ui = {}
		for i, q in d.v do
			stoffpunkte[i] = stoffnetz:AddVertex(q)
			stoffnormalen[i] = stoffnetz:AddNormal(V(0, 0, 1))
			ui[i] = stoffnetz:AddUV(d.uv[i])
		end
		for i = 1, #d.t, 3 do
			local a, b, c = d.t[i], d.t[i + 1], d.t[i + 2]
			local f = stoffnetz:AddTriangle(stoffpunkte[a], stoffpunkte[b], stoffpunkte[c])
			stoffnetz:SetFaceNormals(f, { stoffnormalen[a], stoffnormalen[b], stoffnormalen[c] })
			stoffnetz:SetFaceUVs(f, { ui[a], ui[b], ui[c] })
		end
		for _, s in { -1, 1 } do -- zwei winzige Ecken halten den Rahmen immer gleich groß
			local e = V(12, 12, 12) * s
			local a, b, c = stoffnetz:AddVertex(e), stoffnetz:AddVertex(e - V(0.002, 0, 0) * s), stoffnetz:AddVertex(e - V(0, 0.002, 0) * s)
			local f = stoffnetz:AddTriangle(a, b, c)
			stoffnetz:SetFaceNormals(f, { stoffnormalen[1], stoffnormalen[1], stoffnormalen[1] })
			stoffnetz:SetFaceUVs(f, { ui[1], ui[1], ui[1] })
		end
		umhang = AssetService:CreateMeshPartAsync(Content.fromObject(stoffnetz), { CollisionFidelity = Enum.CollisionFidelity.Box })
		grund(umhang)
		umhang.Color = RGB(170, 20, 22)
		umhang.Material = Enum.Material.Fabric
		if stoffe.tuch then
			stoffe.tuch:Clone().Parent = umhang
		end
		umhang.CastShadow = true
		umhang.Transparency = 0
		umhang.Parent = meine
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
	local tiefe: DepthOfFieldEffect?
	if eigene then
		local d2 = Instance.new("DepthOfFieldEffect")
		d2.Parent = Lighting
		tiefe = d2
		local c2 = Instance.new("ColorCorrectionEffect")
		c2.Parent = Lighting
		cc = c2
		local b2 = Instance.new("BloomEffect")
		b2.Intensity = 0.45
		b2.Size = 24
		b2.Threshold = 1.6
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
	type Puppe = { wurzel: BasePart, teile: { { any } }, n: number, start: CFrame? }
	local puppen: { Puppe } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #puppen < 12 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1 }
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

	-- Tageslicht so drehen, dass es von schräg hinten auf die Bühne fällt
	local tag = { b = Lighting.Brightness, a = Lighting.Ambient, o = Lighting.OutdoorAmbient, f = Lighting.ColorShift_Top, z = Lighting.ClockTime, g = Lighting.GeographicLatitude, n = Lighting.FogEnd, nc = Lighting.FogColor, ns = Lighting.FogStart, luft = Lighting:FindFirstChildOfClass("Atmosphere"), ed = Lighting.EnvironmentDiffuseScale, es = Lighting.EnvironmentSpecularScale }
	if mitBuehne then
		pcall(function()
			local wunsch = basis:VectorToWorldSpace(V(-0.55, 0.42, 0.72).Unit) -- tief stehende Morgensonne
			local beste, zeit, breite = -2, tag.z, tag.g
			for z = 6.5, 17.5, 0.5 do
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
				tag.luft.Parent = nil -- sonst wirkt der Dunst nicht
			end
			Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 1, 1
		end)
	end

	-- Marke
	local WEG = C(0, -900, 0)
	local gebaut = false
	local function stelle(q: { Form }, cf: CFrame, s: Vector3, da: boolean)
		for _, f in q do
			f(if da then basis * cf else WEG, s, if da then 0 else 1)
		end
	end
	local function knochen(p: Vector3, y: Vector3, z: Vector3): CFrame -- Teil von p entlang y, Vorderseite etwa z
		local x = y:Cross(z)
		x = if x.Magnitude > 0.01 then x.Unit else V(1, 0, 0)
		return CFrame.fromMatrix(p, x, y.Unit)
	end
	local WIND = V(-9, -1.4, 14)

	-- Teilchen: jeder Stoß ist {Start, Ort, Anzahl, Weite, Höhe, Größe, Dauer, Art, Fallen}
	local SCHUB: { { any } } = {}
	local function stoss(t0: number, p: Vector3, n: number, weite: number, hoch: number, g: number, d: number, art: string, fall: number?)
		table.insert(SCHUB, { t0, p, n, weite, hoch, g, d, art, fall or 0 })
	end
	for i, s in SCHLAG do
		local e = MITTE + kreis(i) * 9 + V(0, 1, 0)
		stoss(s, e, if i == 1 or i == 5 then 14 else 8, if i == 1 or i == 5 then 15 else 9, 5, 5, 0.9, "staub")
		stoss(s, e + V(0, 2, 0), 16, 13, 9, 1, 0.5, "funke", 14)
		stoss(s, e, 12, 14, 12, 0.5, 0.9, "stein", 22)
		if i > 1 then
			stoss(s - 0.22, kampfort(i - 1), 5, 6, 2.4, 3.6, 0.6, "staub")
		end
	end
	stoss(2.44, MITTE + V(-17, 1, 2), 8, 8, 4, 4, 0.7, "staub")
	stoss(FLUG, V(0, 0.4, -1), 12, 9, 4, 4.4, 0.8, "staub")
	for i, d in TURM do
		stoss(NADEL + d[4], d[1], 14, 17, 9, 11, 1.5, "staub")
		stoss(NADEL + d[4], d[1], 12, 20, 26, 1.5, 1.5, "stein", 46)
		stoss(ZU + 0.10 + 0.05 * i, d[1] + V(0, 6, 0), 10, 22, 16, 15, 1.5, "staub")
		stoss(ZU + 0.10 + 0.05 * i, d[1] + V(0, 14, 0), 10, 24, 16, 2.0, 1.4, "stein", 46)
	end
	for i, s in LUFT do
		stoss(s, luftort(i, s), 16, 12, 4, 1.2, 0.45, "funke", 6)
		stoss(s, luftort(i, s), 5, 8, 2, 4.5, 0.55, "staub")
	end
	stoss(GIPFEL, TURM[1][1] + V(3, 50, 4), 9, 9, 4, 4.5, 0.8, "staub")
	stoss(LOS, TURM[2][1] + V(8, 70, 8), 8, 8, 4, 5, 0.8, "staub")
	stoss(ZU, MITTE, 46, 62, 10, 20, 1.9, "staub")
	stoss(ZU, MITTE, 26, 20, 46, 17, 1.7, "staub", 26)
	stoss(ZU, MITTE, 40, 46, 44, 2.0, 1.7, "stein", 66)
	stoss(ZU, MITTE + V(0, 2, 0), 70, 48, 34, 2.2, 0.9, "funke", 30)
	stoss(ZU + 0.04, MITTE, 14, 17, 26, 13, 1.1, "rauch")
	stoss(LAND, V(0, 0.5, -39), 14, 11, 4, 5, 1.0, "staub")
	stoss(FLUCHT + 0.2, V(0, 0.4, -31), 12, 10, 5, 4.6, 0.8, "staub")
	stoss(FLUCHT + 0.2, V(0, 0.4, -31), 12, 11, 12, 0.8, 0.9, "stein", 24)
	stoss(KANTE, V(0, 0.4, 56), 14, 11, 7, 6, 0.9, "staub")
	stoss(HANG, V(0, boden(172), 172), 22, 18, 9, 8, 1.1, "staub")
	stoss(HANG, V(0, boden(172), 172), 16, 18, 16, 1.0, 1.1, "stein", 34)
	stoss(RAMPE, brettweg(RAMPE), 16, 13, 10, 7, 0.9, "staub")
	stoss(ZIEL, ZIELORT + V(0, ZIELHOEHE, 0), 9, 6, 2.6, 3.4, 0.9, "staub")
	stoss(RUHE + 0.42, GAG + V(0, 3.2, 0), 10, 4.5, 2.4, 2.6, 0.9, "staub")

	local function zeichneTeilchen(t: number, cpos: Vector3)
		local ns, nf, nt, nr = 0, 0, 0, 0
		local zumHeld = mitte(t) - cpos
		local fern = zumHeld.Magnitude
		zumHeld = if fern > 0.1 then zumHeld / fern else OBEN
		local function puff(p: Vector3, g: number, tr: number, d: number, ton: number)
			local nah = (p - cpos).Magnitude
			if ns < #staub and nah > g * 0.42 + 1.4 then
				ns += 1
				local w = math.min(tr + 0.5 * (1 - rampe(nah, g * 0.42 + 1.4, g + 6)), 1)
				local s = (p - cpos):Dot(zumHeld) -- Staub zwischen Kamera und Held wird durchsichtig
				if s > 0 and s < fern + g * 0.2 then
					w = mix(w, 1, (if s < fern - 1 then 1 else 0.9) * (1 - rampe((p - cpos - zumHeld * s).Magnitude, g * 0.32 + 1, g * 0.5 + 3)))
				end
				staub[ns](basis * p, g, w, (d % 360 - 180) * 0.16, nil, RGB(255, 255, 255):Lerp(RGB(178, 196, 226), ton))
			end
		end
		for nr_, b in SCHUB do
			local x = (t - b[1]) / b[7]
			if x > 0 and x < 1 then
				local p: Vector3 = b[2]
				local r = raus(x)
				for k = 1, b[3] do
					local a = k * 2.39996 + nr_
					local v = 0.35 + 0.65 * wuerfel(k + nr_ * 7, 1)
					local h = wuerfel(k + nr_ * 7, 2)
					local q = p + V(math.sin(a) * v * b[4] * r, b[5] * (0.15 + 0.85 * h) * (if b[9] > 0 then x * 1.9 else r) - b[9] * x * x, math.cos(a) * v * b[4] * r)
					local grund_ = boden(q.Z)
					if b[8] == "staub" then
						puff(V(q.X, math.max(q.Y, grund_ + 0.5), q.Z) + WIND * (0.18 * x * b[7]), b[6] * (0.45 + 0.75 * r) * (0.7 + 0.6 * h), 0.06 + 0.94 * x ^ 1.6, 360 * h + 40 * x, 0.5 * wuerfel(k, 5))
					elseif b[8] == "rauch" and nr < #rauch then
						nr += 1
						rauch[nr](basis * q, b[6] * (0.5 + r) * (0.7 + 0.6 * h), 0.18 + 0.82 * x ^ 1.3, 360 * h + 60 * x)
					elseif b[8] == "funke" and nf < #funken then
						nf += 1
						local q2 = p + V(math.sin(a) * v * b[4] * raus(x + 0.03), b[5] * (0.15 + 0.85 * h) * (x + 0.03) * 1.9 - b[9] * (x + 0.03) ^ 2, math.cos(a) * v * b[4] * raus(x + 0.03))
						local l = math.clamp((q2 - q).Magnitude * 1.2, 0.3, 4) * b[6] ^ 0.5
						funken[nf](basis * knochen(q, if l > 0.01 then q2 - q else OBEN, V(0.1, 0.1, 1)), V(0.10 * b[6], l, 0.10 * b[6]) * (1 - x * 0.7), 0)
					elseif b[8] == "stein" and nt < #steine and (q - cpos).Magnitude > 7 and (t < ZU + 0.4 or (q - cpos - zumHeld * fern).Magnitude > 6) then
						nt += 1
						steine[nt](basis * C(V(q.X, math.max(q.Y, grund_ + 0.1), q.Z)) * grad(700 * x * h, 360 * h, 500 * x), eins(b[6] * (0.4 + 0.9 * wuerfel(k, 4))), if x > 0.93 then 1 else 0)
					end
				end
			end
		end
		-- Spur hinter dem Helden: Rutschen, Laufen, Brett
		local function spur(a: number, b: number, takt: number, alter: number, g: number, weite: number, hoch: number)
			if t < a or t > b + alter then
				return
			end
			local k0 = math.floor(t / takt)
			for m = 0, math.floor(alter / takt) do
				local te = (k0 - m) * takt
				local x = (t - te) / alter
				if te > a and te < b and x < 1 then
					local fuss = lageRoh(te)
					local h, s = wuerfel(k0 - m, 1), wuerfel(k0 - m, 2) * 2 - 1
					local gy = boden(fuss.Z)
					if fuss.Y - gy < 3.4 or (te > LAUF and te < GIPFEL) then
						puff(V(fuss.X + s * weite * raus(x), (if te > LAUF and te < GIPFEL then fuss.Y else gy) + hoch * h * raus(x) * (1.3 - 0.6 * x) + 0.4, fuss.Z) + WIND * (0.2 * x), g * (0.4 + 0.9 * raus(x)) * (0.7 + 0.6 * h), 0.10 + 0.90 * x ^ 1.4, 360 * h, 0.35 * h)
					end
				end
			end
		end
		spur(FLUG + 0.05, SCHLAG[1], 0.018, 0.5, 3.4, 3.2, 3.0)
		spur(5.50, GIPFEL, 0.030, 0.45, 2.6, 2.0, 1.6)
		spur(LAND, LAND + 0.4, 0.02, 0.6, 3.0, 3, 2.4)
		spur(BRETT, KANTE, 0.012, 0.55, 4.0, 5.5, 5.0)
		spur(HANG, RAMPE, 0.012, 0.55, 4.6, 7.0, 6.5)
		-- Lawine
		if t > BLICK and t < DAUER then
			local z0 = lawine(t)
			local stark = raus(rampe(t, BLICK + 0.05, BLICK + 0.45))
			local breit = if z0 < 40 then 98 else 60
			for i = 1, 150 do -- jeder Ballen quillt vorne hervor, steigt, wächst und bleibt zurück
				local u, v, h = wuerfel(i, 7), wuerfel(i, 8), wuerfel(i, 9)
				local x = (t * (0.42 + 0.3 * h) + v) % 1
				local z = z0 - 16 - 64 * x ^ 1.4
				local berg = flanke(z)
				local g = (13 + 25 * h) * (0.55 + 0.75 * raus(x)) * (0.45 + 0.55 * stark) * (if z0 < -130 then 1.5 else 1)
				local y = boden(z) + berg + g * 0.22 + (5 + 25 * u * h) * raus(x)
				local da = stark * rampe(x, 0, 0.10) * (1 - rampe(x, 0.72, 1)) * (1 - rampe(t, 16.0, 17.3))
				puff(V((((i * 0.618034) % 1) * 2 - 1) * breit + 4 * math.sin(t * 2 + i), y, z), g, 1 - 0.98 * da, 360 * u + 60 * x, 0.55 * (1 - raus(x)) * h)
			end
			for i = 1, 60 do -- Brocken springen vor der Front her
				if nt < #steine and t < 16 then
					nt += 1
					local u = wuerfel(i, 11) * 2 - 1
					local x = (t * (1.3 + wuerfel(i, 12)) + wuerfel(i, 13)) % 1
					local z = z0 + mix(-9, 11, x)
					steine[nt](basis * C(V(u * 46, boden(z) + 1 + 9 * huegel(x) * wuerfel(i, 14) + flanke(z), z)) * grad(600 * t + i * 40, i * 70, 400 * t), eins(0.8 + 2.6 * wuerfel(i, 15) ^ 2), if t < 11.3 then 1 else 0)
				end
			end
		end
		for i = ns + 1, #staub do
			staub[i](V(0, 0, 0), 1, 1, 0)
		end
		for i = nr + 1, #rauch do
			rauch[i](V(0, 0, 0), 1, 1, 0)
		end
		for i = nf + 1, #funken do
			funken[i](WEG, eins(1), 1)
		end
		for i = nt + 1, #steine do
			steine[i](WEG, eins(1), 1)
		end
	end

	local function zeichneWelt(t: number, camPos: Vector3)
		local cpos = basis:PointToObjectSpace(camPos)
		for i, f in flocken do -- treibende Eiskristalle
			local p = V(wuerfel(i, 1), wuerfel(i, 2), wuerfel(i, 3)) * 60 + (WIND * 1.6) * t + V(2 * math.sin(t * 2 + i), 1.5 * math.sin(t * 2.7 + i * 2), 0)
			local x, y, z = cpos.X - 30 + (p.X - cpos.X) % 60, cpos.Y - 30 + (p.Y - cpos.Y) % 60, cpos.Z - 30 + (p.Z - cpos.Z) % 60
			local nah = (V(x, y, z) - cpos).Magnitude
			f(basis * V(x, y, z), 0.10 + 0.13 * wuerfel(i, 4), if nah < 5 or nah > 29 then 1 else 0.15, 0)
		end
		klumpen(basis * C(GAG + V(0, mix(19, -0.3, rein(rampe(t, RUHE + 0.05, RUHE + 0.42))), 0.3)) * grad(200 * rampe(t, RUHE, RUHE + 0.42), 40, 0), if t > RUHE + 0.42 then V(2.7, 1.9, 2.5) else V(2.3, 2.3, 2.3), if t > RUHE + 0.05 then 0 else 1)
		if mitBuehne then
			local sd = V(-0.55, 0.42, 0.72).Unit
			sonne[1](CFrame.new(camPos) * basis.Rotation * (sd * 1180), 620, 0.30, 0)
			sonne[2](CFrame.new(camPos) * basis.Rotation * (sd * 1170), 150, 0, 0)
			if not gebaut then
				gebaut = true
				for _, s in statisch do
					s.f(basis * s.cf, s.s or eins(1), 0)
				end
			end
			for i, f in himmel do
				f(CFrame.new(camPos) * basis.Rotation * grad(if i > 4 then 180 else 0, 90 * (i - 1), 0), eins(1500), 0)
			end
			for _, w in wolken do
				w.f(basis * (w.p + V(2.5 * t, 0, 0)), w.g, 0.12, w.d)
			end
		end
		for i, d in TURM do
			local x = schwung(rampe(t, NADEL + d[4], NADEL + d[4] + 0.42))
			local f = rein(rampe(t, ZU + 0.08 + 0.05 * i, ZU + 1.0 + 0.05 * i))
			local da = t > NADEL + d[4] and t < BLICK - 0.02
			local p: Vector3 = d[1]
			local weg = V(p.X - MITTE.X, 0, p.Z - MITTE.Z).Unit
			local achse = OBEN:Cross(weg)
			local zitter = (if t < NADEL + 0.5 then 0.25 else 0) * math.sin(t * 90 + i)
			local cf = CFrame.new(p + V(zitter, -66 * (d[2] :: number) * (1 - x) - 16 * f, 0)) * CFrame.fromAxisAngle(achse, math.rad(78 * f)) * grad(0, d[3], 0)
			stelle(nadeln[i], cf, eins(d[2]), da)
		end
		stelle(ziel_, C(ZIELORT - V(0, 2, 0)) * grad(0, 40, 0), eins(0.75), t > 14.3 and (mitBuehne or t > 15.2))
		local ka = schwung(rampe(t, ZU, ZU + 0.16))
		stelle(krater, C(MITTE), V(0.4 + 0.6 * ka, math.max(ka, 0.05), 0.4 + 0.6 * ka), t > ZU and t < 13.4)
		-- Steinplatte
		local pj = t > FLUCHT + 0.20 and t < 16.2
		local pc = WEG
		if pj then
			if t < BRETT then
				local x = rampe(t, FLUCHT + 0.20, BRETT)
				pc = basis * C(0, mix(-0.6, 0, x) + 4.2 * huegel(x), -30) * grad(-540 * (1 - weich(x)), 0, 0)
			elseif t < RAMPE then
				local fuss, hoch, blick, _, schraube = lageRoh(t)
				blick = (blick - hoch * blick:Dot(hoch)).Unit
				pc = basis * CFrame.fromMatrix(fuss - hoch * 0.36, blick:Cross(hoch), hoch) * grad(0, schraube, 0)
			else
				local x = (t - RAMPE) / 0.8
				pc = basis * C(brettweg(RAMPE) + V(6 * x, 26 * x - 58 * x * x, 60 * x)) * grad(-700 * x, 30 * x, 200 * x)
			end
		end
		platte(pc, eins(1.12), if pj then 0 else 1)
	end

	-- Kette durch Punkte legen: Glieder gleich weit auseinander, jedes zweite um 90° gedreht
	local ng, nk, nfl, ngl = 0, 0, 0, 0
	local auge = V(0, 0, 0) -- Kameraort, damit nichts direkt vor der Linse klebt
	local function kette(t: number, punkte: { Vector3 }, s: number, heiss: number)
		local schritt = 1.07 * s
		local rest = 0
		local seit, flamme = 0, 0
		for i = 1, #punkte - 1 do
			local a, b = punkte[i], punkte[i + 1]
			local l = (b - a).Magnitude
			if l < 0.001 then
				continue
			end
			local d = (b - a) / l
			local u = rest
			while u < l do
				if ng < #glieder then
					ng += 1
					seit += 1
					glieder[ng](basis * knochen(a + d * u, d, V(0.13, 0.21, 1)) * grad(0, if seit % 2 == 0 then 90 else 0, 0), eins(s), 0)
					flamme += 1
					if heiss > 0.05 and flamme % 2 == 0 and nfl < #flammen and (a + d * u - auge).Magnitude > 6 then -- Flammen lecken an der Kette
						nfl += 1
						local h = wuerfel(nfl, 21)
						local x = (t * (2.2 + h) + h * 7) % 1
						flammen[nfl](basis * (a + d * u + V((h - 0.5) * 0.7, 0.3 + 1.5 * x, 0) + WIND * (0.03 * x)), s * (1.3 + 1.5 * h) * (1 - 0.5 * x) * heiss, 0.15 + 0.8 * x * x, 25 * math.sin(t * 9 + nfl))
					end
					if heiss > 0.05 and flamme % 5 == 0 and ngl < #glut and (a + d * u - auge).Magnitude > 9 then
						ngl += 1
						glut[ngl](basis * (a + d * u), 6.5 * s, 1 - 0.32 * heiss, 0)
					end
				end
				u += schritt
			end
			rest = u - l
			if nk < #kern and heiss > 0.05 then
				nk += 1
				kern[nk](basis * knochen((a + b) / 2, b - a, V(0.13, 0.21, 1)), V(0.17 * s, l * 1.02, 0.17 * s), 0)
			end
		end
	end
	local function bogenpunkte(a: Vector3, b: Vector3, durch: Vector3, n: number): { Vector3 }
		local o: { Vector3 } = {}
		for i = 0, n do
			local u = i / n
			o[i + 1] = a:Lerp(b, u) + durch * (4 * u * (1 - u))
		end
		return o
	end
	local function schleife(m: Vector3, r: number, h: number, w0: number, grade: number, n: number): { Vector3 }
		local o: { Vector3 } = {}
		for i = 0, n do
			local a = math.rad(w0 + grade * i / n)
			o[i + 1] = m + V(math.sin(a) * r, h * (i / n - 0.5), math.cos(a) * r)
		end
		return o
	end
	local function schweif(t: number, hand: Vector3, l: number): { Vector3 } -- Kette weht der Hand hinterher
		local o = { hand }
		local n = 12
		for i = 1, n do
			local alt = t - i * 0.016
			local ziel__ = mitte(alt) + V(0, 0.4, 0) + V(math.sin(t * 7 + i * 0.6) * 0.09 * i, -0.13 * i, math.cos(t * 6 + i * 0.5) * 0.09 * i)
			local d = ziel__ - o[i]
			d = if d.Magnitude > 0.05 then d.Unit else V(0, -1, 0)
			local q = o[i] + d * (l / n)
			o[i + 1] = V(q.X, math.max(q.Y, boden(q.Z) + 0.3), q.Z)
		end
		return o
	end
	local function gegnerort(i: number, t: number): Vector3
		local e = MITTE + kreis(i) * 9 + V(0, 3, 0)
		if t < SCHLAG[i] then
			return e
		elseif t < LUFT[1] - 0.1 then
			local x = rampe(t, SCHLAG[i], SCHLAG[i] + 2.4)
			return e:Lerp(luftort(i, t), raus(x)) + kreis(i) * (9 * huegel(x))
		elseif t < WURF then
			local x = weich(rampe(t, LUFT[5] + 0.03, DREH + 0.02))
			local r = kreis(i) * 2.7
			return luftort(i, t):Lerp(buendel(t) + V(r.X, r.Z * 0.9, 0.8 * (i - 3)), x)
		elseif t < ZU then
			local r = kreis(i) * 2.7
			return buendel(t) + V(r.X, r.Z * 0.9, 0.8 * (i - 3))
		end
		local x = rampe(t, ZU + 0.02, ZU + 1.1)
		return MITTE + kreis(i) * (4 + 60 * raus(x)) + V(0, 3 + 96 * x - 98 * x * x, 0)
	end

	local function zeichneKette(t: number, hand: Vector3)
		auge = basis:PointToObjectSpace(cam.CFrame.Position)
		ng, nk, nfl, ngl = 0, 0, 0, 0
		local spitze, richtung = V(0, -900, 0), OBEN
		local s = 0.62
		local heiss = 0.55 + 0.45 * math.max(buckel(t, WIRBEL, SCHLAG[5] + 0.3, 0.3), buckel(t, GIPFEL, ZU + 0.3, 0.2), buckel(t, RAMPE, ZIEL + 0.2, 0.15))
		if t > BLICK and t < RAMPE then
			heiss = 0.35
		elseif t > ZIEL then
			heiss = 0.5 - 0.3 * rampe(t, ZIEL, RUHE)
		end
		if t < WIRBEL or (t > LAND and t < RAMPE) or t > ZIEL then -- hängt locker herab
			local o = { hand }
			for i = 1, 8 do
				local w = 0.12 * i
				local q = o[i] + V(-0.12 * w + 0.05 * math.sin(t * 3 + i * 0.5), -0.42, 0.10 * w + 0.05 * math.cos(t * 2.6 + i * 0.5))
				o[i + 1] = V(q.X, math.max(q.Y, (if t > ZIEL then ZIELORT.Y + ZIELHOEHE else boden(q.Z)) + 0.35), q.Z)
			end
			if t > BRETT and t < RAMPE then
				o = schweif(t, hand, 7)
			end
			s = 0.5
			kette(t, o, s, heiss)
			spitze, richtung = o[#o], o[#o - 1] - o[#o]
		elseif t < GRIFF then -- kreist über dem Kopf
			local x = rampe(t, WIRBEL, GRIFF)
			local o = { hand }
			local r = 1.5 + 6 * raus(math.min(x * 1.8, 1))
			for i = 1, 14 do
				local u = i / 14
				local a = -(t - WIRBEL) * (15 + 7 * x) - 0.10 + 1.5 * u * u
				o[i + 1] = hand + V(math.sin(a) * r * u, 0.9 * u + 1.1 * math.sin(a + 1) * u, math.cos(a) * r * u)
			end
			kette(t, o, s, heiss)
			spitze, richtung = o[15], o[14] - o[15]
		elseif t < SCHLAG[1] then -- Wurf und Fessel
			local h = haken(t)
			s = 0.8
			if t < 2.42 then
				local x = rampe(t, GRIFF, 2.42)
				local o: { Vector3 } = {}
				for i = 0, 26 do
					local u = i / 26
					local w = 1.6 * math.sin(u * math.pi) * (1 - 0.6 * x)
					o[i + 1] = hand:Lerp(h, u) + V(math.sin(u * 15 - t * 26) * w, math.cos(u * 15 - t * 26) * w, 0)
				end
				kette(t, o, s, heiss)
				spitze, richtung = h, o[26] - h
			else
				local y = rampe(t, 2.42, 2.86)
				local r = mix(17, 10.5, y)
				local w0 = -83
				if t > RUCK then
					r = mix(10.5, 9.6, rampe(t, RUCK, FLUG))
				end
				local ring = schleife(MITTE + V(0, 3, 0), r, 1.6, w0, math.max(760 * y, 1), math.max(math.floor(46 * y), 2))
				local durch = V(0, -2.2 * (1 - rampe(t, 2.5, RUCK)) - 0.2, 0)
				kette(t, bogenpunkte(hand, ring[1], durch, 12), s, heiss)
				kette(t, ring, s, heiss)
				spitze, richtung = ring[#ring], ring[#ring - 1] - ring[#ring]
			end
		elseif t < NADEL then
			local o: { Vector3 }
			local i = if t > SCHLAG[5] - 0.14 then 5 elseif t > SCHLAG[3] - 0.14 and t < SCHLAG[3] + 0.26 then 3 else 0
			if i > 0 then -- Kettenhieb im Halbkreis
				local x = rampe(t, SCHLAG[i] - 0.14, SCHLAG[i] + 0.12)
				o = { hand }
				local c = mitte(t)
				for k = 1, 16 do
					local u = k / 16
					local a = math.rad(72 * i + mix(190, -120, x) + 70 * (1 - u))
					o[k + 1] = c:Lerp(hand, 1 - u) + V(math.sin(a) * 10 * u, (if i == 5 then 7 * (1 - x) - 2 else 0) * u, math.cos(a) * 10 * u)
				end
			else
				o = schweif(t, hand, 8)
			end
			kette(t, o, s, heiss)
			spitze, richtung = o[#o], o[#o - 1] - o[#o]
		elseif t < GIPFEL + 0.06 then
			local o = schweif(t, hand, 9)
			kette(t, o, s, heiss)
			spitze, richtung = o[#o], o[#o - 1] - o[#o]
		elseif t < LOS + 0.05 then
			local n: Vector3 = TURM[2][1] + V(0, 71, 0)
			local x = raus(rampe(t, GIPFEL + 0.06, PENDEL))
			local h = hand:Lerp(n, x)
			s = 0.72
			kette(t, bogenpunkte(hand, h, V(0, -1.5 * (1 - x), 0), 8), s, heiss)
			if x >= 1 then
				local ring = schleife(n, 4.6, 2.6, 0, 720, 26)
				kette(t, ring, s, heiss)
				spitze, richtung = ring[27], ring[26] - ring[27]
			else
				spitze, richtung = h, hand - h
			end
		elseif t < ZU + 0.05 then -- jeder Getroffene hängt an der Kette
			s = 0.72
			local o = { hand }
			for i = 5, 1, -1 do
				if t >= LUFT[i] then
					table.insert(o, gegnerort(i, t))
				end
			end
			if t < LUFT[1] then
				o = schweif(t, hand, 9)
			elseif t > DREH then
				o = bogenpunkte(hand, buendel(t), V(0, -0.8, 0), 8)
			end
			kette(t, o, s, heiss)
			for i = 1, 5 do
				if t >= LUFT[i] and t < DREH then
					kette(t, schleife(gegnerort(i, t), 2.0, 1.8, 80 * i + t * 90, 560, 14), 0.6, heiss)
				end
			end
			if t >= DREH then
				kette(t, schleife(buendel(t), 5.0, 4.5, t * 200, 1080, 36), s, heiss)
			end
			spitze, richtung = o[#o], if #o > 1 then o[#o - 1] - o[#o] else OBEN
		elseif t < LAND then
			local o = schweif(t, hand, 9)
			kette(t, o, s, heiss)
			spitze, richtung = o[#o], o[#o - 1] - o[#o]
		else -- auf die letzte Nadel
			local n = ZIELORT + V(0.25, ZIELHOEHE - 1.5, -0.4)
			local x = raus(rampe(t, RAMPE + 0.02, RAMPE + 0.18))
			local h = hand:Lerp(n, x)
			s = 0.72
			kette(t, bogenpunkte(hand, h, V(0, -1.4 * (1 - x), 0), 8), s, heiss)
			spitze, richtung = h, hand - h
		end
		enterhaken(basis * knochen(spitze, richtung, V(0.13, 0.21, 1)) * C(0, -1.5 * s, 0), eins(s * 1.15), 0)
		for i = ng + 1, #glieder do
			glieder[i](WEG, eins(1), 1)
		end
		for i = nk + 1, #kern do
			kern[i](WEG, eins(1), 1)
		end
		for i = nfl + 1, #flammen do
			flammen[i](V(0, 0, 0), 1, 1, 0)
		end
		for i = ngl + 1, #glut do
			glut[i](V(0, 0, 0), 1, 1, 0)
		end
		lampen[1].p.CFrame = basis * C(spitze + V(0, 1, 0))
		lampen[1].l.Enabled = true
		lampen[1].l.Brightness = 0.9 * heiss
		lampen[2].p.CFrame = basis * C(hand + V(0, 0.5, 0))
		lampen[2].l.Enabled = true
		lampen[2].l.Brightness = 0.3 * heiss
	end

	-- Umhang: jede Reihe folgt der vorigen, zeitlich versetzt; dazu Wind und Schwerkraft
	local function zeichneUmhang(t: number)
		local ort, dreh = lage(t)
		local rumpf = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		local tcf = if rumpf and rumpf:IsA("BasePart") then basis:Inverse() * rumpf.CFrame else C(ort + V(0, 3, 0)) * dreh
		local quer = tcf.RightVector
		local hinten = -tcf.LookVector
		local punkt = tcf * V(0, 0.92, 0.72)
		local LANG = 0.30
		local mitten = table.create(REIHEN) :: { Vector3 }
		local quere = table.create(REIHEN) :: { Vector3 }
		mitten[1], quere[1] = punkt, quer
		for j = 2, REIHEN do
			local u = (j - 1) / (REIHEN - 1)
			local alt = t - 0.011 * (j - 1)
			local v = (mitte(alt) - mitte(alt - 0.03)) / 0.03 -- der Stoff spürt die Bewegung von eben
			local w = WIND * 0.9 - v
			local st = math.min(w.Magnitude / 40, 1)
			local d = V(0, -1.15 + 0.75 * st, 0) + (if w.Magnitude > 0.1 then w.Unit * (0.35 + 1.5 * st) else V(0, 0, 0)) + hinten * (0.5 * (1 - u))
			local welle = math.sin(t * (9 + 9 * st) - j * 0.55) * (0.16 + 0.34 * u) + 0.5 * math.sin(t * 5.3 - j * 0.31) * 0.3 * u
			local seite = d.Unit:Cross(quere[j - 1])
			seite = if seite.Magnitude > 0.05 then seite.Unit else hinten
			d = d.Unit + seite * welle
			local p = mitten[j - 1] + d.Unit * LANG
			local rel = p - punkt -- nicht durch den Rücken
			local innen = rel:Dot(hinten)
			if innen < 0.1 and rel:Dot(tcf.UpVector) > -4.6 and math.abs(rel:Dot(quer)) < 1.6 and innen > -2.2 then
				p += hinten * (0.1 - innen)
			end
			if not (t > LAUF and t < WURF + 0.4) and t < RAMPE then
				p = V(p.X, math.max(p.Y, boden(p.Z) + 0.25), p.Z)
			end
			mitten[j] = p
			local q = quere[j - 1] + V(0.05 * math.sin(t * 6 - j * 0.4), 0.10 * math.sin(t * 7.3 - j * 0.5) * u, 0.05 * math.cos(t * 5 - j * 0.3))
			quere[j] = q.Unit
		end
		local m = mitten[math.ceil(REIHEN * 0.4)]
		local gitter = table.create(SPALTEN * REIHEN) :: { Vector3 }
		for i = 1, SPALTEN do
			local s = (i - 1) / (SPALTEN - 1) - 0.5
			for j = 1, REIHEN do
				local u = (j - 1) / (REIHEN - 1)
				local breit = 1.75 + 1.5 * u ^ 0.8
				local d = (mitten[math.min(j + 1, REIHEN)] - mitten[math.max(j - 1, 1)])
				local n = quere[j]:Cross(d)
				n = if n.Magnitude > 0.001 then n.Unit else hinten
				local falte = 0.22 * math.sin(s * 15 + t * 6 - j * 0.35) * (0.3 + u) - 0.9 * s * s * (1 - u)
				local franse = if j == REIHEN then 0.35 * math.sin(i * 7.7) else 0
				gitter[(i - 1) * REIHEN + j] = mitten[j] + quere[j] * (s * breit) + n * falte + (if d.Magnitude > 0.001 then d.Unit * franse else V(0, 0, 0)) - m
			end
		end
		local zahl = SPALTEN * REIHEN
		for i = 1, SPALTEN do
			for j = 1, REIHEN do
				local k = (i - 1) * REIHEN + j
				local a = gitter[(math.min(i + 1, SPALTEN) - 1) * REIHEN + j] - gitter[(math.max(i - 1, 1) - 1) * REIHEN + j]
				local b = gitter[(i - 1) * REIHEN + math.min(j + 1, REIHEN)] - gitter[(i - 1) * REIHEN + math.max(j - 1, 1)]
				local n = b:Cross(a)
				n = if n.Magnitude > 1e-5 then n.Unit else hinten
				stoffnetz:SetPosition(stoffpunkte[k], gitter[k] - n * 0.03)
				stoffnetz:SetPosition(stoffpunkte[k + zahl], gitter[k] + n * 0.03)
				stoffnetz:SetNormal(stoffnormalen[k], -n)
				stoffnetz:SetNormal(stoffnormalen[k + zahl], n)
			end
		end
		umhang.CFrame = basis * C(m)
	end

	local function zeichneLicht(t: number)
		local k, p, g = 0, MITTE, 10
		for i, s in SCHLAG do
			if t >= s and t < s + 0.3 then
				k, p, g = math.exp(-(t - s) * 14), MITTE + kreis(i) * 9 + V(0, 4, 0), 12
			end
		end
		for i, s in LUFT do
			if t >= s and t < s + 0.17 then
				k, p, g = math.exp(-(t - s) * 14), luftort(i, s), 14
			end
		end
		if t >= ZU and t < ZU + 0.9 then
			k, p, g = math.exp(-(t - ZU) * 5), MITTE + V(0, 9, 0), 74
		elseif t >= 2.42 and t < 2.62 then
			k, p, g = math.exp(-(t - 2.42) * 16), MITTE + V(-17, 3, 2), 9
		end
		local an = k > 0.02
		blitz(basis * p, g * (1.4 + 0.8 * (1 - k)), if an then 1 - 0.85 * k else 1, 0)
		stern(basis * p, g * (1.6 - 0.4 * k), if an then 1 - 0.95 * k else 1, 40 * k)
		lampen[3].p.CFrame = basis * C(p)
		lampen[3].l.Enabled = an
		lampen[3].l.Brightness = 7 * k
		lampen[3].l.Range = math.min(g * 1.6, 60)
		for i, r in ringe do -- Druckwelle über dem Schnee
			local x = rampe(t, ZU + 0.05 * (i - 1), ZU + 0.55 + 0.12 * i)
			r(basis * C(0, 0.35 + 0.1 * i, FERN), 20 + 190 * raus(x), if x > 0 and x < 1 then 0.35 + 0.65 * x else 1)
		end
	end

	local function zeichnePuppen(t: number)
		local zahl = 0
		for _, k in puppen do
			if not k.start and t >= GRIFF then
				local wo: CFrame = k.wurzel.CFrame
				k.start = wo
				for _, q in k.teile do
					q[3] = wo:Inverse() * (q[1] :: BasePart).CFrame
				end
			end
			if not k.start then
				continue
			end
			zahl += 1
			local i = (zahl - 1) % 5 + 1
			local s: CFrame = welt:Inverse() * (k.start :: CFrame)
			local cf = s
			local da = t < ZU + 1.0 or t >= RUHE - 0.02
			local e = C(MITTE + kreis(i) * 9 + V(0, 3, 0)) * grad(0, 72 * i + 180, 0)
			if t < 2.45 then
				cf = s
			elseif t < SCHLAG[i] then
				local x = weich(rampe(t, 2.45, 2.88))
				cf = s:Lerp(e, x) * grad(-14 * huegel(x) + 5 * math.sin(t * 31 + i) * x, 0, 8 * math.sin(t * 27 + 2 * i) * x)
			elseif t < ZU then
				local a = t - SCHLAG[i]
				local dreh = 620 * (1 - math.exp(-a * 1.6)) + 60 * a
				cf = C(gegnerort(i, t)) * grad(0, 72 * i, 0) * grad(-dreh, 40 * a, dreh * 0.4)
			elseif t < RUHE - 0.02 then
				local x = t - ZU
				cf = C(gegnerort(i, t)) * grad(700 * x, 72 * i, 500 * x)
			else -- stecken kopfüber im Schnee
				local x = 3.1 * (i - 3)
				local z = GAG.Z + ({ 0.8, -1.6, 0.2, -1.2, 1.0 })[i]
				cf = C(GAG.X + x, boden(z) - 1.2, z) * grad(({ 8, -10, 4, -6, 12 })[i], 40 * i, 180 + 7 * math.sin(t * 13 + i * 2))
			end
			for _, q in k.teile do
				local kopie: BasePart, orig: BasePart, rel: CFrame = q[2], q[1], q[3]
				kopie.Transparency = if da then orig.Transparency else 1
				if da then
					local mehr = CFrame.identity
					if t >= RUHE and rel.Position.Y < -1.2 then -- die Beine strampeln
						local seite = if rel.Position.X > 0 then 1 else -1
						mehr = C(0, -1, 0) * grad(26 * seite * math.sin(t * 17 + i), 0, 0) * C(0, 1, 0)
					end
					kopie.CFrame = welt * cf * mehr * rel
				end
			end
		end
	end

	local function zeichne(t: number)
		hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
		local ort, dreh = lage(t)
		local fokus = 30
		if eigene then
			cam.CameraType = Enum.CameraType.Scriptable
			local cf, fov, auge, blick = kamera(t)
			cam.CFrame = basis * cf
			cam.FieldOfView = fov
			fokus = (auge - (if t > RUHE then GAG elseif t > BLICK and t < FLUCHT then blick else mitte(t))).Magnitude
			zeigeGegner(t < GRIFF)
		end
		posiere(gelenke, t, ort, dreh)
		local wurzel = char:FindFirstChild("HumanoidRootPart") :: BasePart
		local rechts = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or wurzel) :: BasePart
		local hand = basis:PointToObjectSpace(rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -1.0 else -0.1, 0))
		zeichneWelt(t, cam.CFrame.Position)
		zeichneKette(t, hand)
		zeichneUmhang(t)
		zeichnePuppen(t)
		zeichneLicht(t)
		zeichneTeilchen(t, basis:PointToObjectSpace(cam.CFrame.Position))

		if eigene and cc then
			if mitBuehne then
				Lighting.Brightness = 3
				Lighting.Ambient = RGB(86, 98, 124)
				Lighting.OutdoorAmbient = RGB(118, 132, 164)
				Lighting.ColorShift_Top = RGB(46, 26, 4)
				Lighting.FogColor = RGB(196, 206, 222)
				Lighting.FogStart, Lighting.FogEnd = 120, 4000
			end
			local hell, kontrast, satt = 0, 0.10, 0.06
			for _, b: { number } in { { SCHLAG[1], 0.10, 14 }, { SCHLAG[5], 0.08, 14 }, { LUFT[5], 0.08, 14 }, { ZU, 0.42, 9 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			cc.Brightness = hell
			cc.Contrast = kontrast
			cc.Saturation = satt
			cc.TintColor = Color3.new(1, 0.995, 0.985)
			if tiefe then
				tiefe.FocusDistance = fokus
				tiefe.InFocusRadius = math.max(fokus * 0.45, 6)
				local nah = 1 - rampe(fokus, 9, 40)
				tiefe.FarIntensity = 0.08 + 0.32 * nah
				tiefe.NearIntensity = 0.25 * nah
			end
			local bh = (if hochkant then 0 else 0.08) * weich(rampe(t, 0, 0.5))
			bh = mix(bh, 0.5, rein(rampe(t, DAUER - 0.30, DAUER - 0.03)))
			if oben and unten then
				oben.Size = UDim2.fromScale(1, bh)
				unten.Size = UDim2.fromScale(1, bh)
			end
		end
	end

	local start = os.clock()
	local name = "Kettensturm" .. tostring(start)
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
			Lighting.FogColor, Lighting.FogStart = tag.nc, tag.ns
			if tag.luft then
				tag.luft.Parent = Lighting
			end
			cam.CameraType = altTyp
			cam.FieldOfView = altFov
			if cc then cc:Destroy() end
			if bloom then bloom:Destroy() end
			if tiefe then tiefe:Destroy() end
			if gui then gui:Destroy() end
			pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
			end)
		end
		meine:Destroy()
		stoffnetz:Destroy()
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
			warn("Kettensturm:", fehler)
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
		warn("Kettensturm konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L3) und Knopf auf dem Handy
ContextActionService:BindAction("Kettensturm", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE)
ContextActionService:SetTitle("Kettensturm", "Kette")
