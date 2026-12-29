--!strict
-- Schachmatt (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(10, 26, 30) -- Kontur
local GLUTROT = RGB(255, 226, 140) -- Kontur, wenn etwas glüht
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
	brettrand = 0.25, feld = 0.14, turm = 0.16, laeufer = 0.16, springer = 0.16, dame = 0.16, koenig_w = 0.16, koenig_r = 0.32, koenig_l = 0.32, faust = 0.26, bauer = 0.045, klinge = 0.03, krone = 0.02, umhang = 0.03, kasten = 0.08, kasten_deckel = 0.08,
	taube = 0.035, taube_kopf = 0.03, taube_schnabel = 0.02, taube_fluegel = 0.03, splitter1 = 0.05, splitter2 = 0.05, splitter3 = 0.05,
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
			p.Reflectance = if textur == "stahl_t" then 0.22 elseif textur == "gold_t" then 0.16 elseif textur == "onyx_t" then 0.10 elseif textur == "felds_t" or textur == "feldw_t" then 0.08 elseif textur == "weiss_t" then 0.05 else 0 -- Metall spiegelt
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
local KOENIG, TURM, LAEUFER, SPRINGER, SCHACH = 2.50, 4.08, 5.10, 6.48, 7.04 -- der schwarze König steigt auf, drei weiße Züge, sein Gegenschlag
local LAUF, TAKT, KROENUNG, RIESE, HIEB = 7.36, 0.145, 8.80, 9.30, 10.04 -- acht Felder nach oben, Umwandlung, das Schwert wächst, der Hieb
local FAELLT, MANN, HELD, PICKT, KLAUT, SCHLUSS = 10.95, 12.00, 13.05, 13.95, 14.72, 15.95
local FERN = -CFG.ENTFERNUNG
local FELD = 16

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
-- pin hält hier die Neigung der Waffe (x vor/zurück, z zur Seite)
local WARTEN = pose({ root = { 0, 8, 0 }, ra = { 40, 0, 10 }, la = { -8, 0, -20 }, rb = { 4, 0, 12 }, lb = { -6, 0, -12 }, kopf = { 6, -6, 0 }, pin = { 180, 0, 0 } })
local HOCH = pose({ root = { 4, 0, 0 }, ra = { 170, 0, 8 }, la = { 8, 0, -36 }, rb = { 12, 0, 14 }, lb = { -12, 0, -14 }, kopf = { 12, 0, 0 }, pin = { -8, 0, 0 } })
local STICH = pose({ root = { -24, 0, 0 }, ra = { 34, 0, -16 }, la = { 34, 0, 16 }, rb = { 60, 0, 12 }, lb = { -26, 0, -12 }, kopf = { 8, 0, 0 }, tief = { 1.0 }, pin = { 180, 0, 0 } })
local ZEIGEN = pose({ root = { 0, 14, 0 }, ra = { 96, 0, 4 }, la = { -6, 0, -24 }, rb = { 16, 0, 14 }, lb = { -16, 0, -14 }, kopf = { 6, -12, 0 }, pin = { -92, 0, 0 } })
local RENNEN = pose({ root = { -26, 0, 0 }, ra = { -40, 0, 26 }, la = { 60, 0, -14 }, rb = { 70, 0, 6 }, lb = { -52, 0, -6 }, kopf = { 18, 0, 0 }, pin = { 130, 0, 0 } })
local SCHWEBEN = pose({ root = { 6, 0, 0 }, ra = { 60, 0, 58 }, la = { 60, 0, -58 }, rb = { 6, 0, 8 }, lb = { -22, 0, -8 }, kopf = { 12, 0, 0 }, pin = { -40, 0, 0 } })
local RICHTEN = pose({ root = { 12, 0, 0 }, ra = { 174, 0, -12 }, la = { 172, 0, 14 }, rb = { 10, 0, 12 }, lb = { -26, 0, -12 }, kopf = { 4, 0, 0 }, pin = { 6, 0, 0 } })
local HAUEN = pose({ root = { -26, 0, 0 }, ra = { 66, 0, -14 }, la = { 64, 0, 14 }, rb = { 72, 0, 14 }, lb = { -24, 0, -14 }, kopf = { 16, 0, 0 }, tief = { 1.0 }, pin = { -64, 0, 0 } })
local STOLZ = pose({ root = { -2, 0, 0 }, ra = { 40, 0, 12 }, la = { 30, 0, -52 }, rb = { 4, 0, 14 }, lb = { -4, 0, -14 }, kopf = { 12, 0, 0 }, pin = { 180, 0, 0 } })
local GREIFEN = pose({ root = { 10, 0, 0 }, ra = { 166, 0, 22 }, la = { 164, 0, -22 }, rb = { 10, 0, 16 }, lb = { -10, 0, -16 }, kopf = { 26, 0, 0 }, pin = { -20, 0, 0 } })
local BALANCE = pose({ root = { 0, 180, 0 }, ra = { 88, 0, 62 }, la = { 88, 0, -62 }, rb = { 6, 0, 14 }, lb = { -6, 0, -14 }, kopf = { 22, 0, 0 }, pin = { -8, 0, 0 } })
local STAUNEN = pose({ root = { 12, 0, 0 }, ra = { 30, 0, 40 }, la = { 20, 0, -40 }, rb = { 8, 0, 14 }, lb = { -8, 0, -14 }, kopf = { 34, 0, 0 }, pin = { -40, 0, -20 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.14, WARTEN }, { 1.42, HOCH }, { GRIFF - 0.10, HOCH }, { GRIFF, STICH }, { KOENIG + 0.1, STICH }, { KOENIG + 0.35, STAUNEN }, { 3.42, STAUNEN }, { 3.52, ZEIGEN }, { SCHACH - 0.10, ZEIGEN }, { SCHACH + 0.04, STAUNEN }, { LAUF - 0.08, STAUNEN },
	{ LAUF, RENNEN }, { LAUF + TAKT * 8, RENNEN }, { KROENUNG - 0.10, HOCH }, { KROENUNG + 0.06, SCHWEBEN }, { RIESE - 0.05, SCHWEBEN }, { RIESE + 0.16, RICHTEN }, { HIEB, RICHTEN }, { ZU - 0.02, HAUEN }, { FAELLT + 0.75, HAUEN }, { FAELLT + 1.0, STOLZ },
	{ PICKT + 0.10, STOLZ }, { PICKT + 0.24, STAUNEN }, { KLAUT, STAUNEN }, { KLAUT + 0.12, GREIFEN }, { SCHLUSS - 0.08, GREIFEN }, { SCHLUSS + 0.12, BALANCE }, { 99, BALANCE },
}

local function posiere(gelenke: { Gelenk }, t: number, ort: Vector3, lenkung: CFrame?): CFrame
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
		if g.rolle == "root" and lenkung then
			dreh = lenkung * dreh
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
	{ 0, 1.14, V(-66, 74, 96), V(4.4, 5.2, 16), V(-8, 0, -60), V(0, 6.4, -40), 70, 62, { 1.0, 0.8 } },
	{ 1.14, GRIFF - 0.06, V(6.4, 1.3, -10.5), V(4.6, 2.0, -9.4), V(-0.6, 7.4, 0), V(-0.2, 6.6, 0), 74, 68, { 1.2, 0.8 } },
	{ GRIFF - 0.06, KOENIG, V(8, 11, 15), V(6, 15, 19), V(0, 0, -12), V(0, 0, -46), 70, 66, { 1.1, 0.7 } }, -- die Welle läuft durch die Felder
	{ KOENIG, 3.46, V(15, 2.6, -30), V(20, 2.2, -22), V(0, 5, -62), V(0, 48, -62), 66, 88, { 1.0, 0.8 } },
	{ 3.46, TURM + 0.22, V(82, 16, -22), V(60, 10, -20), V(48, 9, 4), V(6, 20, -62), 62, 76, { 1.0, 0.9 } }, -- der Turm zieht
	{ TURM + 0.22, 4.86, V(-34, 6, -15), V(-58, 9, -24), V(16, 13, -2), V(-32, 15, -46), 72, 74, { 1.0, 0.9 } }, -- der Läufer zieht
	{ 4.86, 5.56, V(-26, 11, -11), V(-20, 14, -7), V(-16, 29, -54), V(-10, 34, -58), 78, 74, { 1.05, 0.9 } },
	{ 5.56, SPRINGER + 0.24, V(-92, 9, -30), V(-74, 20, -40), V(-50, 15, -4), V(-4, 58, -62), 72, 66, { 1.0, 0.9 } }, -- der Springer springt
	{ SPRINGER + 0.24, LAUF - 0.02, V(3.8, 5.2, 11), V(4.8, 4.0, 10), V(0, 26, -50), V(0, 18, -40), 78, 84, { 1.0, 0.8 } }, -- Schach!
	{ LAUF - 0.02, KROENUNG - 0.16, V(0, 0, 0), V(0, 0, 0), V(0, 0, -1), V(0, 0, -1), 80, 80, { 1.0, 1 } }, -- Wendeltreppe, siehe zeichne
	{ KROENUNG - 0.16, RIESE, V(6.5, 100.5, -48), V(3.4, 101.0, -46), V(0, 104.6, -34), V(0, 104.6, -34), 74, 66, { 1.25, 0.8 } }, -- Umwandlung
	{ RIESE, HIEB, V(84, 86, 22), V(74, 78, 34), V(0, 122, -42), V(0, 114, -46), 74, 80, { 1.1, 0.9 } },
	{ HIEB, FAELLT - 0.02, V(92, 66, -8), V(72, 15, -14), V(0, 112, -54), V(0, 28, -56), 82, 78, { 1.0, 0.9 } },
	{ FAELLT - 0.02, MANN - 0.06, V(4.6, 3.6, -15), V(6.4, 6, -4), V(0, 15, -52), V(0, 22, -60), 78, 80, { 1.0, 0.8 } }, -- er fällt auseinander
	{ MANN - 0.06, HELD - 0.04, V(6, 21, -19), V(3, 17, -21), V(0, 1.4, -36), V(0, 1.6, -36.5), 58, 54, { 1.5, 1 } },
	{ HELD - 0.04, PICKT - 0.08, V(4, 4.4, -35), V(-6, 3.8, -31), V(-1, 4.6, -12), V(-9, 4.2, -14), 60, 50, { 1.35, 1 } }, -- die Taube
	{ PICKT - 0.08, KLAUT - 0.04, V(-7, 5.4, -31), V(5, 5.0, -30), V(-8, 3.0, -14), V(6, 3.2, -13), 56, 58, { 1.3, 1 } }, -- Dominoeffekt
	{ KLAUT - 0.04, 15.30, V(4.4, 6.0, -20), V(3.4, 6.6, -21.5), V(0, 8.2, -6), V(0, 9.4, -6), 62, 70, { 1.15, 1 } },
	{ 15.30, SCHLUSS - 0.04, V(-8.6, 3.6, -24.5), V(-5.6, 4.0, -24), V(-7, 5.0, -15), V(-7, 5.2, -15), 52, 47, { 1.2, 1 } },
	{ SCHLUSS - 0.04, 99, V(3.2, 5.4, 8), V(10.5, 12, 27), V(0, 6.8, -6), V(-2.5, 11, -34), 60, 68, { 1.05, 0.7 } },
}
local STOESSE = { { GRIFF, 2.0, 5 }, { KOENIG + 0.1, 2.0, 2 }, { TURM, 4.0, 4 }, { LAEUFER, 2.0, 4 }, { SPRINGER, 4.4, 4 }, { SCHACH, 4.6, 4 }, { LAUF + TAKT * 2 + 0.16, 1.6, 6 }, { LAUF + TAKT * 5 + 0.16, 1.6, 6 }, { KROENUNG, 1.4, 4 }, { RIESE, 1.2, 2 }, { ZU, 7.0, 2.4 }, { FAELLT + 0.72, 3.6, 4 }, { 12.70, 1.0, 7 } }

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
	if hoch and k[10] then -- eigener Bildausschnitt fürs Handy
		auge, blick = k[10][1] + (mit or V(0, 0, 0)), k[10][2] + (mit or V(0, 0, 0))
	end
	if hoch then -- hochkant weiter weg und mittiger
		auge = blick + (auge - blick) * V(k[9][2], 1, 1) * k[9][1]
		auge = V(auge.X, math.max(auge.Y, 1.2), auge.Z)
		fov = math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * 1.38)), 100)
	end
	local cf = CFrame.lookAt(auge, blick)
	local w = 0.35 * (rampe(t, KOENIG, 3.3) * (if t < TURM then 1 else 0) + rampe(t, RIESE, ZU) * (if t < ZU then 1.4 else 0))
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
	{ 1.24, WUSCH_TON, 1.6, 0.8 }, { GRIFF, KNALL_TON, 1.5, 1.2 }, { GRIFF + 0.34, KLICK_TON, 0.8, 1.2 }, { KOENIG, WUSCH_TON, 0.45, 1.6 }, { 3.5, WUSCH_TON, 0.8, 1.2 }, { TURM, KNALL_TON, 0.8, 1.6 }, { 4.5, WUSCH_TON, 1.1, 1.0 }, { LAEUFER, KNALL_TON, 1.5, 1.2 }, { 5.7, WUSCH_TON, 0.9, 1.2 },
	{ SPRINGER, KNALL_TON, 0.7, 1.8 }, { SCHACH, KNALL_TON, 0.5, 1.8 }, { LAUF, WUSCH_TON, 1.4, 1.0 }, { KROENUNG, KLICK_TON, 0.6, 1.6 }, { RIESE, WUSCH_TON, 0.5, 1.6 }, { HIEB, WUSCH_TON, 0.7, 2 }, { ZU, KNALL_TON, 0.35, 2 }, { FAELLT + 0.72, KNALL_TON, 0.6, 1.6 },
	{ MANN, KLICK_TON, 0.9, 1.4 }, { 12.70, KNALL_TON, 2.2, 0.8 }, { HELD, WUSCH_TON, 1.8, 0.6 }, { PICKT, KLICK_TON, 1.2, 1.2 }, { KLAUT, WUSCH_TON, 1.6, 1.0 }, { SCHLUSS, WUSCH_TON, 0.8, 1.2 },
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
	meine.Name = "SchachmattEffekte"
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
	-- Himmel, Wolkenmeer, Schachuhr
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local himmel: Form? = nil
	local glanz: Sprite? = nil
	local wolken: { { f: Sprite, p: Vector3, g: number, w: number } } = {}
	local zeiger: { Form } = {}
	local staubkorn: { { f: Sprite, x: number, y: number, z: number, g: number, p: number } } = {}
	local function dazu(f: Form, cf: CFrame, s: Vector3?)
		table.insert(statisch, { f = f, cf = cf, s = s })
	end
	if mitBuehne then
		himmel = form("himmel", "himmel_t", nil, true)
		glanz = sprite("schein", RGB(255, 250, 210), 0.62)
		dazu(form("wolkenmeer", "wolken_t", nil, true), C(0, -96, -40))
		dazu(form("sockel", "fels_t", nil, true), C(-8, 0, -56))
		dazu(form("uhr", "gold_t", nil, true), C(-8, 150, -660), eins(104))
		for i = 1, 2 do
			dazu(form("zifferblatt", "zifferblatt_t", nil, true), C(-8 + (if i == 1 then -137.3 else 137.3), 150, -660), eins(104))
		end
		for i = 1, 4 do
			zeiger[i] = form("zeiger", "onyx_t", nil, true)
		end
		for i, p: { any } in { { -230, 30, -330, "dame", 1 }, { 240, 60, -390, "springer", 2 }, { -340, 90, -120, "turm", 1 }, { 330, 10, -90, "laeufer", 2 }, { -190, -10, 190, "koenig_w", 1 }, { 220, 40, 210, "turm", 2 } } do -- ferne Bruchstücke
			local cf = C(p[1], p[2], p[3]) * grad(0, 31 * i, 0)
			dazu(form("sockel", "fels_t", nil, true), cf, eins(0.42))
			dazu(form("feld", if p[5] == 1 then "feldw_t" else "felds_t", nil, true), cf * C(0, 1, 0), V(3.7, 2, 3.7))
			dazu(form(p[4], if p[5] == 1 then "schwarz_t" else "weiss_t", nil, true), cf * C(0, 1, 0), eins(1.7))
		end
		for i = 1, 44 do
			local a = i * 2.39996
			local r = 128 + 12 * (i % 14)
			wolken[i] = { f = sprite("wolke" .. tostring(i % 2 + 1), RGB(240, 250, 240), 0.72), p = V(-8 + math.sin(a) * r, -26 - 7 * (i % 5), -56 + math.cos(a) * r), g = 62 + 9 * (i % 6), w = zufall(0, 6) }
		end
		for i = 1, 50 do
			staubkorn[i] = { f = sprite("schein", if i % 3 == 0 then RGB(255, 236, 160) else RGB(236, 255, 236), 1.0), x = zufall(0, 90), y = zufall(0, 50), z = zufall(0, 90), g = zufall(0.2, 0.42), p = zufall(0, 6) }
		end
	end

	-- Das Brett: 64 einzelne Marmorfelder in einem Rahmen
	local felder = {}
	for i = 0, 7 do
		for j = 0, 7 do
			table.insert(felder, { f = form("feld", if (i + j) % 2 == 0 then "feldw_t" else "felds_t", nil, true), x = -64 + FELD * i, z = -FELD * j })
		end
	end
	local rahmen = { form("brettrand", "onyx_t"), form("brettgold", "gold_t", nil, true) }
	local stufen, stufenlicht = {}, {}
	for i = 1, 8 do
		stufen[i] = form("feld", if i % 2 == 0 then "feldw_t" else "felds_t")
		stufenlicht[i] = sprite("schein", RGB(255, 230, 140), 1.0)
	end
	-- Weiße Figuren
	local function weisse(name: string): { Form }
		local q = { form(name, "weiss_t"), form(name .. "_gold", "gold_t", nil, true) }
		if name == "turm" or name == "laeufer" then
			table.insert(q, form(name .. "_licht", nil, RGB(255, 196, 80), true))
		elseif name == "springer" then
			table.insert(q, form("springer_auge", nil, RGB(255, 196, 80), true))
		end
		return q
	end
	local heer = {}
	for i, p in { { "turm", -4 }, { "springer", -3 }, { "laeufer", -2 }, { "dame", -1 }, { "laeufer", 1 }, { "springer", 2 }, { "turm", 3 } } do
		heer[i] = { f = weisse(p[1] :: string), x = (p[2] :: number) * FELD }
	end
	-- Der schwarze König in zwei Hälften, seine Fäuste
	local haelften = {}
	for i, q in { "r", "l" } do
		haelften[i] = { form("koenig_" .. q, "onyx_t"), form("koenig_gold_" .. q, "gold_t", nil, true), form("koenig_auge_" .. q, nil, RGB(255, 40, 50), true), form("koenig_schnitt", nil, RGB(255, 190, 90), true) }
	end
	local faeuste = { { form("faust", "onyx_t"), form("faust_gold", "gold_t", nil, true) }, { form("faust", "onyx_t"), form("faust_gold", "gold_t", nil, true) } }
	local blick = { sprite("schein", RGB(255, 40, 60), 1.0), sprite("schein", RGB(255, 40, 60), 1.0) }
	-- Gegner als Bauern
	local bauern, bauernort = {}, {}
	for i = 1, 5 do
		bauern[i] = { form("bauer", "schwarz_t"), form("bauer_auge", nil, RGB(226, 224, 210), true), form("bauer_pupille", nil, RGB(24, 8, 14), true), form("bauer_kreuz", nil, RGB(200, 20, 40), true) }
		bauernort[i] = V((i - 3) * 7.5, 0, FERN)
	end
	-- Königsschwert, Krone, Umhang, Flügel
	local schwert = { form("klinge", "stahl_t"), form("schwert_gold", "gold_t", nil, true), form("schwert_griff", "leder_t", nil, true), form("schwert_stein", nil, RGB(255, 40, 80), true) }
	local licht = { form("lichtklinge", nil, RGB(255, 206, 90), true), form("lichtkern", nil, RGB(255, 252, 225), true) }
	local schweif = {}
	for i = 1, 7 do
		schweif[i] = form("lichtklinge", nil, RGB(255, 206, 90), true)
	end
	local krone = { form("krone", "gold_t"), form("krone_stein", nil, RGB(255, 40, 80), true) }
	local umhang = { form("umhang", "umhang_t"), form("umhang_gold", "gold_t", nil, true) }
	local fluegel = { form("fluegel_r", nil, RGB(255, 214, 110), true), form("fluegel_l", nil, RGB(255, 214, 110), true) }
	local heilig = { sprite("strahlen", RGB(255, 226, 140), 0.9), sprite("schein", RGB(255, 200, 90), 0.6), sprite("funkel", RGB(255, 255, 236), 1.4) }
	local saeule = form("strahl", nil, RGB(255, 232, 150), true)
	local laser = { form("strahl", nil, RGB(255, 200, 80), true), form("strahl", nil, RGB(255, 253, 235), true) }
	-- Kasten, Taube, kleine Figuren
	local kasten = { form("kasten", "holz_t"), form("filz", "filz_t", nil, true) }
	local deckel = { form("kasten_deckel", "holz_t"), form("kasten_gold", "gold_t", nil, true) }
	local klein = {}
	for i, q in { "bauer", "turm", "springer", "laeufer", "dame", "koenig_w" } do
		klein[i] = if q == "bauer" then { form("bauer", "weiss_t") } else weisse(q)
	end
	local taube, taubekopf = { form("taube", "taube_t") }, { form("taube_kopf", "tkopf_t"), form("taube_weiss", nil, RGB(236, 236, 226), true), form("taube_auge", nil, RGB(190, 60, 10), true), form("taube_schnabel", "orange_t") }
	local taubenfluegel, taubenfuss = { form("taube_fluegel", "taube_t"), form("taube_fluegel", "taube_t") }, form("taube_fuss", "orange_t", nil, true)
	-- Schlagworte, wie im Manga ins Bild gestempelt
	local worte = {}
	for i = 1, 6 do
		worte[i] = karte("wort" .. tostring(i), RGB(255, 255, 255), 0.95)
	end

	-- Funken, Marmorsplitter, Staub
	local kraenze: { Form } = {}
	for i = 1, 5 do
		kraenze[i] = form("funkenkranz", nil, if i % 2 == 0 then RGB(255, 244, 200) else RGB(255, 206, 90), true)
	end
	local funken = {}
	for i = 1, 90 do
		funken[i] = { f = form("funke", nil, if i % 3 == 0 then RGB(255, 250, 220) else RGB(255, 200, 80), true), a = i * 2.39996, v = zufall(0.35, 1.15), h = zufall(0.4, 1.3), d = zufall(0.8, 1.25), s = zufall(0.8, 1.6) }
	end
	local brocken = {}
	for i = 1, 60 do
		brocken[i] = { f = form("splitter" .. tostring(i % 3 + 1), if i % 2 == 0 then "weiss_t" else "schwarz_t"), a = i * 2.39996, v = zufall(0.35, 1.1), h = zufall(0.4, 1.2), d = zufall(200, 700), s = zufall(0.7, 1.9) }
	end
	local truemmer = {}
	for i = 1, 44 do
		truemmer[i] = { f = form("splitter" .. tostring(i % 3 + 1), if i % 5 == 0 then "gold_t" else "onyx_t"), y = i / 44, n = if i % 2 == 0 then 1 else -1, v = zufall(0.4, 1.2), h = zufall(5, 20), d = zufall(200, 600), s = zufall(2.2, 5.0), q = zufall(-1, 1) }
	end
	local staub = {}
	for i = 1, 46 do
		staub[i] = { f = sprite("dunst", if i % 3 == 0 then RGB(255, 255, 240) else RGB(214, 240, 220), 0.8), a = i * 2.39996, v = zufall(0.5, 1.2), g = zufall(14, 30) }
	end
	local schwaden = {}
	for i = 1, 26 do
		schwaden[i] = { f = sprite("qualm" .. tostring(i % 2 + 1), RGB(140, 90, 190), 0.8), a = i * 2.39996, v = zufall(0.5, 1.1), g = zufall(12, 24) }
	end
	local ringe = {}
	for i = 1, 8 do
		ringe[i] = bodenbild("ring", if i % 2 == 0 then RGB(255, 250, 220) else RGB(255, 206, 90), 1.0)
	end
	local blitzlicht, blitzstern = sprite("schein", RGB(255, 214, 120), 1.0), sprite("strahlen", RGB(255, 244, 200), 1.3)
	local schatten, taubenschatten, koenigsschatten = bodenbild("schein", RGB(10, 24, 24), 1), bodenbild("schein", RGB(10, 24, 24), 1), bodenbild("schein", RGB(10, 24, 24), 1)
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
	type Puppe = { wurzel: BasePart, teile: { { any } }, n: number, start: CFrame?, schatten: (CFrame, number, number) -> () }
	local puppen: { Puppe } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #puppen < 12 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1, schatten = bodenbild("schein", RGB(16, 6, 12), 1) }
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
	local tag = { b = Lighting.Brightness, a = Lighting.Ambient, o = Lighting.OutdoorAmbient, f = Lighting.ColorShift_Top, z = Lighting.ClockTime, g = Lighting.GeographicLatitude, n = Lighting.FogEnd, nc = Lighting.FogColor, ns = Lighting.FogStart, luft = Lighting:FindFirstChildOfClass("Atmosphere"), ed = Lighting.EnvironmentDiffuseScale, es = Lighting.EnvironmentSpecularScale }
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
				tag.luft.Parent = nil -- sonst wirkt der Morgendunst nicht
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
	local function kraft(t: number, zeiten: { number }, d: number): number
		local k = 0
		for _, z in zeiten do
			if t >= z then
				k += math.exp(-(t - z) * d)
			end
		end
		return math.min(k, 1.4)
	end

	local function knochen(p: Vector3, y: Vector3, z: Vector3): CFrame -- Teil von p entlang y, Vorderseite etwa z
		local x = y:Cross(z)
		x = if x.Magnitude > 0.01 then x.Unit else V(1, 0, 0)
		return CFrame.fromMatrix(p, x, y.Unit)
	end
	local function huegel(x: number): number -- 0 → 1 → 0
		return math.sin(math.pi * math.clamp(x, 0, 1))
	end
	local PLATZ, LANDE = V(0, 0, -6), V(0, 0, -27)
	local RUNDE, WEIT = 40, 31
	local function stufe(k: number): Vector3 -- acht Felder, eine Wendeltreppe um den König
		local a = math.rad(RUNDE * k)
		return V(math.sin(a) * WEIT, 10.5 * k, FERN + math.cos(a) * WEIT)
	end
	local GIPFEL = V(0, 100, -34)
	local function held(t: number): Vector3
		if t < LAUF then
			return V(0, 0, 0)
		elseif t < LAUF + TAKT * 8 then
			local x = (t - LAUF) / TAKT
			local k = math.floor(x)
			local f = x - k
			local a = if k == 0 then V(0, 0, 0) else stufe(k)
			return a:Lerp(stufe(k + 1), f) + V(0, 4 * 4 * f * (1 - f), 0)
		elseif t < KROENUNG then
			local x = rampe(t, LAUF + TAKT * 8, KROENUNG)
			return stufe(8):Lerp(GIPFEL, weich(x)) + V(0, 6 * 4 * x * (1 - x), 0)
		elseif t < HIEB then
			return GIPFEL + V(0, 0.5 * math.sin((t - KROENUNG) * 4) + 5 * weich(rampe(t, RIESE, HIEB)), 0)
		elseif t < ZU then
			local x = rampe(t, HIEB, ZU)
			return (GIPFEL + V(0, 5, 0)):Lerp(LANDE, x * x)
		elseif t < MANN - 0.06 then
			return LANDE
		end
		return PLATZ
	end
	local function lenkung(t: number): CFrame
		if t < LAUF or t >= KROENUNG then
			return CFrame.identity
		end
		local d = (held(t + 0.03) - held(t)) * V(1, 0, 1)
		if d.Magnitude < 0.05 then
			return CFrame.identity
		end
		return CFrame.lookAt(V(0, 0, 0), d).Rotation:Lerp(CFrame.identity, weich(rampe(t, KROENUNG - 0.16, KROENUNG)))
	end

	-- Wellen laufen durch die Felder
	local WELLEN = { { GRIFF, V(0, 0, 0), 3.4 }, { KOENIG + 0.1, V(0, 0, FERN), 3.0 }, { TURM, V(16, 0, FERN), 2.6 }, { SPRINGER, V(0, 0, FERN), 2.6 }, { SCHACH, V(0, 0, -34), 3.4 }, { ZU, V(0, 0, -48), 5.0 }, { FAELLT + 0.72, V(0, 0, FERN), 3.4 }, { 12.70, V(0, 0, -36), 0.7 } }
	local function welle(t: number, x: number, z: number): number
		local h = 0
		for _, w: { any } in WELLEN do
			local d = (V(x, 0, z) - w[2]).Magnitude
			local e = if t > MANN - 0.1 and w[1] < MANN then 0 else t - w[1] - d / 105
			if e > 0 and e < 1.3 then
				h += w[3] * math.sin(e * 15) * math.exp(-e * 4.6) * math.clamp(1.25 - d / 150, 0.25, 1) * (if w[1] == GRIFF and d < 9 then 0 else 1)
			end
		end
		return h
	end

	local function koenigcf(t: number): CFrame
		local x = rampe(t, KOENIG + 0.05, 3.36)
		local y = -86 * (1 - raus(x)) + 0.5 * math.sin(t * 2.4) * x
		local a, b, c, s = 0, 0, 0, 0
		if t > 3.4 and t < TURM then
			b = -22 * weich(rampe(t, 3.55, 3.9)) -- er sieht den Turm kommen
		end
		for _, h: { any } in { { TURM, 0, 13, -9 }, { LAEUFER, -12, -5, 0 }, { SPRINGER, 6, 0, 0 } } do
			local e = t - h[1]
			if e > 0 then
				local k = math.exp(-e * 3.4) * math.cos(e * 7) + 0.0
				a += h[2] * k
				c += h[3] * k
				s += h[4] * math.exp(-e * 2.6)
			end
		end
		y -= 6 * math.exp(-math.max(t - SPRINGER, 0) * 5) * (if t > SPRINGER then 1 else 0)
		a += -16 * huegel(rampe(t, SPRINGER + 0.28, SCHACH + 0.2)) -- holt zum Gegenschlag aus
		if t > LAUF - 0.05 and t < HIEB then
			b = RUNDE * math.min((t - LAUF) / TAKT, 8) * (1 - weich(rampe(t, KROENUNG - 0.1, RIESE))) + 0
			if t > KROENUNG - 0.1 then
				b = mix(RUNDE * 8, 360, weich(rampe(t, KROENUNG - 0.1, KROENUNG + 0.2)))
			end
			a += 12 * weich(rampe(t, KROENUNG - 0.1, RIESE)) -- schaut hinauf
		elseif t >= HIEB then
			a += 12 * (1 - rampe(t, ZU, ZU + 0.2))
			a += 2.0 * math.sin(t * 60) * rampe(t, ZU, ZU + 0.05) * (1 - rampe(t, ZU + 0.3, FAELLT))
		end
		return C(s, y, FERN) * grad(0, 180 + b, 0) * grad(a, 0, c)
	end

	local function zeichneWelt(t: number, camPos: Vector3)
		if not mitBuehne then
			return
		end
		if not gebaut then
			gebaut = true
			for _, s in statisch do
				s.f(basis * s.cf, s.s or eins(1), 0)
			end
		end
		local cpos = basis:PointToObjectSpace(camPos)
		if himmel then
			himmel(CFrame.new(camPos) * basis.Rotation * grad(0, 90, 0), eins(1500), 0)
		end
		if glanz then
			glanz(CFrame.new(camPos) * basis.Rotation * V(0, 190, -1380), 900, 0.55, 0)
		end
		for i, f in zeiger do
			local s = if i <= 2 then -137.3 else 137.3
			local lauf_ = if i <= 2 then t * 60 else 40 -- die eigene Uhr läuft
			f(basis * C(-8 + s, 150, -654) * grad(0, 0, -(if i % 2 == 1 then lauf_ * 6 else 300 + lauf_ * 0.5)), V(104, if i % 2 == 1 then 104 else 72, 104), 0)
		end
		for i, w in wolken do
			w.f(basis * (w.p + V(5 * math.sin(t * 0.3 + w.w), 2 * math.sin(t * 0.5 + w.w), 0)), w.g, if (w.p - cpos).Magnitude < w.g * 0.75 then 1 else 0.04, 0, w.g * 0.62)
		end
		for _, q in staubkorn do
			local x = cpos.X - 45 + (q.x + t * 3 - cpos.X) % 90
			local y = cpos.Y - 25 + (q.y + t * 2 + 2 * math.sin(t + q.p) - cpos.Y) % 50
			local z = cpos.Z - 45 + (q.z + 3 * math.sin(t * 0.6 + q.p) - cpos.Z) % 90
			q.f(basis * V(x, y, z), q.g, if (V(x, y, z) - cpos).Magnitude < 7 then 1 else 0.3, 0)
		end
	end

	local function zeichneBrett(t: number)
		for _, q in felder do
			local h = welle(t, q.x, q.z)
			local kipp = 3.0 * (welle(t, q.x + 5, q.z) - h)
			q.f(basis * C(q.x, h, q.z) * grad(0, 0, kipp), eins(1), 0)
		end
		for _, f in rahmen do
			f(basis * C(-8, 0, -56), eins(1), 0)
		end
		for k, q in stufen do
			local an = LAUF + TAKT * k
			local x = rampe(t, an - 0.42, an - 0.10)
			local x2 = rampe(t, an + 0.20, an + 1.0)
			local ja = x > 0 and x2 < 1
			local p = stufe(k)
			local a = RUNDE * k
			q(if ja then basis * C(p + V(0, -30 * (1 - schwung(x)) - 90 * x2 * x2 - 0.9 * huegel(rampe(t, an, an + 0.2)), 0)) * grad(0, a, 0) * grad(300 * x2 * (if k % 2 == 0 then 1 else -1), 0, 160 * x2) else WEG, V(0.72, 0.9, 0.72), if ja then 0 else 1)
			stufenlicht[k](basis * (p + V(0, 0.6, 0)), 15, if t > an and t < an + 0.3 then 0.35 + 0.65 * rampe(t, an, an + 0.3) else 1, 0)
		end
	end

	local function stelle(q: { Form }, cf: CFrame, s: Vector3, da: boolean)
		for _, f in q do
			f(if da then basis * cf else WEG, s, if da then 0 else 1)
		end
	end
	local function turmcf(t: number): CFrame
		local x = weich(rampe(t, 3.48, 3.80))
		local y = rampe(t, 3.80, TURM)
		local nach = rampe(t, TURM, TURM + 0.5)
		return C(48 - 30 * y * y + 8 * raus(nach), 0.3 + 1.0 * huegel(x), mix(0, FERN - 2, x)) * grad(0, 0, 14 * huegel(y) * (1 - y) - 9 * huegel(nach)) * grad(-12 * huegel(x), 0, 0)
	end
	local function laeufercf(t: number): CFrame
		local x = weich(rampe(t, 4.46, 4.84))
		return C(16 - 56 * x, 0.3 + 1.0 * huegel(x), -42 * x) * grad(0, 0, 13 * huegel(x)) * grad(0, -720 * x - 62 * x, 0)
	end
	local function springercf(t: number): CFrame
		local A, D, E, F = V(-48, 0, 0), V(-40, 0, -34), V(0, 58, FERN), V(-17, 0, -30)
		if t < 5.66 then
			local x = rampe(t, 5.5, 5.66)
			return C(A) * grad(14 * weich(x), 0, 0) * C(0, -1.2 * weich(x), 0)
		elseif t < 6.02 then
			local x = rampe(t, 5.66, 6.02)
			return C(A:Lerp(D, x) + V(0, 17 * 4 * x * (1 - x), 0)) * grad(0, -40 * x, 0) * grad(24 * math.cos(x * math.pi), 0, 0)
		elseif t < SPRINGER then
			local x = rampe(t, 6.02, SPRINGER)
			return C(D:Lerp(E, x) + V(0, 38 * 4 * x * (1 - x), 0)) * grad(0, mix(-40, -400, weich(x)), 0) * grad(34 * math.cos(x * math.pi), 0, 0)
		end
		local x = rampe(t, SPRINGER + 0.04, SPRINGER + 0.40)
		return C(E:Lerp(F, x) + V(0, 14 * 4 * x * (1 - x), 0)) * grad(0, -40 + 40 * x, 0) * grad(-26 * huegel(x), 0, 0)
	end
	local function zeichneHeer(t: number)
		for i, q in heer do
			local cf = C(q.x, 0, 0)
			if i == 7 and t > 3.44 then
				cf = turmcf(t)
			elseif i == 5 and t > 4.44 then
				cf = laeufercf(t)
			elseif i == 2 and t > 5.46 then
				cf = springercf(t)
			end
			local weg = rampe(t, SCHACH + 0.06, SCHACH + 1.3)
			if weg > 0 then -- der Gegenschlag fegt alle vom Brett
				local p = cf.Position
				local r = (p - V(0, 0, -40)) * V(1, 0, 1)
				cf = C(p + r.Unit * (150 * weg) + V(0, 60 * weg - 190 * weg * weg, 0)) * CFrame.Angles(weg * 4 * (if i % 2 == 0 then 1 else -1), weg * 3, weg * 5) * cf.Rotation
			end
			local boden_ = if i == 7 or i == 5 or i == 2 then 0 else welle(t, cf.X, cf.Z)
			stelle(q.f, C(0, boden_, 0) * cf, eins(if weg > 0 then 0.8 else 0.8), weg < 1)
		end
	end

	local function faustcf(t: number, n: number): CFrame -- n: 1 = rechts im Bild, -1 = links
		local k = koenigcf(t)
		local ruhe = C(k.Position) * C(n * 27, 31 + 2.2 * math.sin(t * 2.6 + n), 13) * grad(-8, -12 * n, 9 * n)
		if t < 3.0 then
			ruhe = C(0, -40 * (1 - schwung(rampe(t, 2.8, 3.3))), 0) * ruhe
		end
		if t > TURM - 0.3 and t < TURM + 0.8 and n == 1 then -- will den Turm abwehren, wird weggestoßen
			local x = huegel(rampe(t, TURM - 0.06, TURM + 0.8))
			ruhe = C(-6 * x, 18 * x, 12 * x) * ruhe * grad(0, 0, -50 * x)
		end
		if t > SPRINGER + 0.28 and t < LAUF + 0.25 then -- beide Fäuste schlagen aufs Brett
			local hoch = weich(rampe(t, SPRINGER + 0.28, SCHACH - 0.12))
			local runter = rampe(t, SCHACH - 0.10, SCHACH)
			local ziel_ = C(n * 15, 7.5, -36) * grad(0, 0, 0)
			local oben_ = C(n * 19, 74, -44) * grad(24, 0, 10 * n)
			local c = ruhe:Lerp(oben_, hoch):Lerp(ziel_, runter * runter)
			return c:Lerp(ruhe, weich(rampe(t, LAUF - 0.02, LAUF + 0.25)))
		end
		for _, h: { any } in { { 2, 1 }, { 4, -1 }, { 6, 1 }, { 7.6, -1 } } do -- jagt dich die Treppe hinauf
			local tr = LAUF + TAKT * h[1] + 0.17
			if h[2] == n and t > tr - 0.26 and t < tr + 0.26 then
				local p = stufe(h[1])
				local ziel_ = C(p + V(0, 7, 0)) * grad(0, RUNDE * h[1], 0)
				local x = if t < tr then rampe(t, tr - 0.26, tr) ^ 2 else 1 - weich(rampe(t, tr + 0.02, tr + 0.26))
				return ruhe:Lerp(ziel_, x) * C(0, 14 * huegel(math.min(x, 1)) * (if t < tr then 1 else 0), 0)
			end
		end
		if t > RIESE then -- schützt den Kopf
			local x = weich(rampe(t, RIESE + 0.1, RIESE + 0.4))
			ruhe = ruhe:Lerp(C(n * 8.5, 78, -52 + 3 * n) * grad(200, 0, -28 * n), x)
			local f = rampe(t, ZU - 0.10, ZU + 0.5)
			if f > 0 then
				ruhe = C(n * 60 * f, 14 * huegel(f) - 90 * f * f, 0) * ruhe * grad(260 * f, 0, 200 * f)
			end
		end
		return ruhe
	end
	local function zeichneKoenig(t: number)
		local da = t > KOENIG + 0.02 and t < FAELLT + 0.74
		local k = koenigcf(t)
		local x = rampe(t, FAELLT, FAELLT + 0.72)
		local auf = 0.5 * rampe(t, ZU + 0.18, FAELLT) + 0.0
		local glut = RGB(255, 170, 60):Lerp(RGB(255, 246, 210), 0.5 + 0.5 * math.sin(t * 40))
		for i, q in haelften do
			local n = if i == 1 then 1 else -1
			local w = 92 * x ^ 2.6
			local cf = k * C(n * (auf + 9), 0, 0) * grad(0, 0, -n * w) * C(-n * 9, 0, 0)
			for j, f in q do
				local ja = da and (j ~= 4 or t > ZU)
				f(if ja then basis * cf else WEG, eins(1), if ja then 0 else 1, nil, if j == 4 then glut elseif j == 3 then (if t > ZU + 0.1 then RGB(70, 30, 40) else RGB(255, 40, 50):Lerp(RGB(255, 130, 110), 0.5 + 0.5 * math.sin(t * 11))) else nil)
			end
		end
		for i, q in faeuste do
			local n = if i == 1 then 1 else -1
			local ja = t > KOENIG + 0.3 and t < ZU + 0.5
			stelle(q, faustcf(t, n), eins(1.55), ja)
		end
		for i, f in blick do
			local n = if i == 1 then 1 else -1
			local p = basis * k * V(3.4 * n, 49.4, -13.2)
			local vorn = math.clamp(k.LookVector:Dot((basis:PointToObjectSpace(cam.CFrame.Position) - k.Position).Unit) * 3, 0, 1)
			local auf_ = rampe(t, 3.16, 3.24)
			f(p, 7 + 8 * math.exp(-math.max(t - 3.2, 0) * 6), if da and t < ZU then 1 - 0.45 * vorn * auf_ else 1, 0)
		end
		koenigsschatten(basis * C(k.X, 0.5, k.Z), 62, if t > 3 and da then 0.35 else 1)
	end

	local function zeichneBauern(t: number)
		for i, q in bauern do
			local a = bauernort[i]
			local x = schwung(rampe(t, GRIFF + 0.32, GRIFF + 0.50))
			local s = 1.45 * x
			local cf = C(a) * C(0, welle(t, a.X, a.Z) + 1.6 * math.abs(math.sin(t * 9 + i)) * (1 - rampe(t, 2.3, 2.45)), 0) * grad(0, 180, 6 * math.sin(t * 9 + i))
			local da, matt = t > GRIFF + 0.32 and t < KOENIG + 0.44, false
			if t > KOENIG then -- im Strudel zum König verschmolzen
				local z_ = rampe(t, KOENIG, KOENIG + 0.44)
				local w = math.rad(i * 72 + 620 * z_ * z_)
				local r = 13 * (1 - z_) + 1
				cf = C(a:Lerp(V(math.sin(w) * r, 6 + 9 * z_, FERN + math.cos(w) * r), weich(math.min(z_ * 2.2, 1)))) * grad(0, 180 + 900 * z_, 40 * z_)
				s = 1.45 * (1 - 0.8 * z_ ^ 3)
			end
			if t > MANN - 0.10 then
				da, matt = t < HELD - 0.04, true
				local an = MANN - 0.06 + 0.10 * i
				local f = rampe(t, an - 0.20, an)
				local y = 1.9 + 22 * (1 - f * f) + 1.6 * huegel(rampe(t, an, an + 0.18))
				cf = C(-9.2 + 4.6 * (i - 1), y, -39.9 + 7.8) * grad(0, 180, 0) * grad(90 + 160 * (1 - f), 0, 0)
				s = 1.42
				da = da and t > an - 0.20
			end
			for j, f in q do
				local ja = da and (j ~= 3 or not matt) and (j ~= 4 or matt)
				f(if ja then basis * cf else WEG, eins(math.max(s, 0.01)), if ja then 0 else 1)
			end
		end
		-- der Kasten
		local da = t > MANN - 0.08 and t < HELD - 0.04
		local kc = C(0, 0.2, -36)
		stelle(kasten, kc, eins(1), da)
		local zu_ = rampe(t, 12.54, 12.70)
		local w = 112 * (1 - zu_ * zu_) + 7 * huegel(rampe(t, 12.70, 12.82))
		stelle(deckel, kc * C(0, 3.7, -5) * grad(-w, 0, 0) * grad(0, 180, 0), eins(1), da)
	end

	local function hieb(t: number): number
		return mix(14, -91, rampe(t, HIEB + 0.05, ZU) ^ 1.6)
	end
	local function schwertcf(hand: Vector3, pin: CFrame, t: number): CFrame
		if t > RIESE + 0.2 and t < FAELLT + 0.5 then -- der große Hieb, genau durch die Mitte
			return CFrame.new(hand) * basis.Rotation * grad(if t < HIEB + 0.05 then 14 * rampe(t, RIESE + 0.2, HIEB) else hieb(t), 0, 0) * C(0, 0.35, 0)
		end
		return CFrame.new(hand) * basis.Rotation * lenkung(t) * pin * C(0, 0.35, 0)
	end
	local function taubenort(t: number): (Vector3, number, number) -- Ort der Füße, Blickrichtung, Flügelschlag
		local P1, P2, P3 = V(-15.6, 0, -14), V(-7, 0, -15), held(t) + V(0, 6.05, 0)
		if t < HELD + 0.42 then
			local x = raus(rampe(t, HELD - 0.02, HELD + 0.42))
			return V(-44, 24, -30):Lerp(P1, x), -70 * (1 - x), 1 - rampe(t, HELD + 0.36, HELD + 0.46)
		elseif t < KLAUT - 0.22 then
			return P1, -78 * weich(rampe(t, PICKT - 0.26, PICKT - 0.12)), 0
		elseif t < KLAUT then
			local x = rampe(t, KLAUT - 0.22, KLAUT)
			return P1:Lerp(P3 + V(0, 0.9, 0), x) + V(0, 5 * 4 * x * (1 - x), 0), -78, 1
		elseif t < 15.30 then
			local x = rampe(t, KLAUT, 15.30)
			local w = math.rad(-40 + 400 * x)
			return (P3 + V(0, 1.2, 0)):Lerp(P2 + V(0, 3, 0), weich(rampe(x, 0.5, 1))) + V(math.sin(w) * 5 * huegel(x), 4.5 * huegel(x), math.cos(w) * 5 * huegel(x)), 40 - 400 * x, 1
		elseif t < SCHLUSS - 0.04 then
			local x = rampe(t, 15.30, 15.42)
			return P2 + V(0.9 * math.sin((t - 15.42) * 7), 3 * (1 - x) + 0.35 * math.abs(math.sin((t - 15.42) * 14)), 0), 0, 1 - x
		end
		local x = rampe(t, SCHLUSS - 0.04, SCHLUSS + 0.34)
		return P2:Lerp(P3 + V(0, -0.25, 0), x) + V(0, 4 * 4 * x * (1 - x), 0), 180, if x < 1 then 1 else 0
	end
	local function zeichneTaube(t: number)
		local da = t > HELD - 0.02
		local G = 1.75
		local ort, dreh_, flug = taubenort(t)
		local s = basis * C(ort + V(0, 1.27 * G, 0)) * grad(0, dreh_, 0) * grad(14 * flug, 0, 4 * math.sin(t * 13) * (1 - flug))
		local stolz = weich(rampe(t, 15.34, 15.5)) * (if t < SCHLUSS then 1 else 0)
		s = s * grad(16 * stolz, 0, 0)
		for _, f in taube do
			f(if da then s else WEG, V(G, G * (1 + 0.10 * stolz), G * (1 + 0.08 * stolz)), if da then 0 else 1)
		end
		local nick = 0.16 * math.sin(t * 15) * (1 - flug)
		local pick = huegel(rampe(t, PICKT - 0.14, PICKT + 0.14))
		local k = s * C(0, 0.62 * G, (-0.62 - nick - 0.75 * pick) * G) * grad(-46 * pick - 22 * stolz, if t > HELD + 0.44 and t < PICKT - 0.26 then 24 * math.sin(t * 9) else 0, 0)
		for _, f in taubekopf do
			f(if da then k else WEG, eins(G), if da then 0 else 1)
		end
		for i, f in taubenfluegel do
			local n = if i == 1 then 1 else -1
			local schlag = 62 * math.sin(t * 52) * flug + 26 * flug
			f(if da then s * C(0.74 * G * n, 0.18 * G, -0.35 * G) * grad(0, 0, n * schlag) * C(0.10 * G * n, if flug > 0.3 then 0 else -0.05, 0.1) * grad(0, 0, n * 82 * flug) else WEG, V(G, G * (1 + 0.5 * flug), G * (1 + 0.15 * flug)), if da then 0 else 1)
		end
		taubenfuss(if da then s * C(0, 0.1, 0) * grad(if flug > 0.5 then 50 else -16 * stolz, 0, 0) else WEG, eins(G), if da then 0 else 1)
		taubenschatten(basis * C(ort.X, 0.35, ort.Z), 5.5, if da and ort.Y < 9 and t < SCHLUSS then 0.5 + 0.05 * ort.Y else 1)
		return k, G
	end
	local function zeichneKlein(t: number) -- sechs kleine Figuren, die Taube wirft sie um
		local da = t > HELD - 0.04
		for i, q in klein do
			local s = if i == 1 then 0.95 else 0.155
			local z = PICKT + 0.02 + 0.105 * (i - 1)
			local x = rampe(t, z, z + 0.20)
			local ende_ = if i == 6 then 88 else 63
			local w = ende_ * x * x + (if i == 6 then 7 * huegel(rampe(t, z + 0.2, z + 0.34)) * -1 else 0)
			local fuss = 1.3
			stelle(q, C(-11.4 + 3.9 * (i - 1) + fuss, 0, -14) * grad(0, 0, -w) * C(-fuss, 0, 0), eins(s), da)
		end
	end

	local function zeichneHeld(t: number, kopfCf: CFrame, hand: Vector3, pin: CFrame, rumpf: CFrame)
		local taubenkopf, G = zeichneTaube(t)
		local kc = if t < KLAUT then kopfCf else taubenkopf * C(0, 1.12 * G, -0.20 * G) * grad(-6, 0, 0)
		for _, f in krone do
			f(kc, eins(if t < KLAUT then 1 else 1.02), 0)
		end
		local weht = if t > LAUF and t < KROENUNG then 58 elseif t >= HIEB and t < ZU then -120 elseif t >= KROENUNG and t < HIEB then 22 + 8 * math.sin(t * 6) else 5 + 3 * math.sin(t * 2.4)
		for _, f in umhang do
			f(rumpf * C(0, 0.92, 0.58) * grad(-weht, 0, 0), eins(1), 0)
		end
		local steckt = (t > GRIFF + 0.0 and t < KOENIG + 0.3) or (t > FAELLT + 0.80 and t < 99) or t < 1.14
		local r = schwertcf(hand, pin, t)
		if t > KLAUT + 0.02 or (t > PICKT + 0.16 and t < 99) then
			r = basis * C(3.4, 5.0, -6) * grad(180, 0, 0) -- steckt neben dir im Brett
		end
		for _, f in schwert do
			f(r, eins(1.2), 0)
		end
		if steckt then
			steckt = true
		end
		-- Klinge aus Licht
		local L = 12 * schwung(rampe(t, RIESE - 0.02, RIESE + 0.16)) + 70 * weich(rampe(t, RIESE + 0.12, RIESE + 0.52))
		L *= 1 - rampe(t, ZU + 0.10, ZU + 0.30)
		local flacker = 1 + 0.05 * math.sin(t * 90)
		for i, f in licht do
			f(if L > 0.5 then r * C(0, 1.2 - 0.66 * L, 0) else WEG, V(L * 1.3 * flacker, L * 1.66, L * 1.5), if L > 0.5 then (if i == 1 then 0.18 else 0) else 1)
		end
		for i, f in schweif do -- Nachbild der Klinge
			local tz = t - 0.022 * i
			local ja = t > HIEB + 0.05 and t < ZU + 0.10 and tz > HIEB and L > 0.5
			f(if ja then CFrame.new(basis * (held(tz) + V(0, 5, -0.5))) * basis.Rotation * grad(hieb(tz), 0, 0) * C(0, 1.2 - 0.66 * L, 0) else WEG, V(L * 1.0, L * 1.66, L * 1.2), if ja then 0.45 + 0.07 * i else 1)
		end
		local blink = huegel(rampe(t, 1.40, 1.86))
		heilig[3](r * V(0, 5.6, 0), 7 * blink + 0.01, if blink > 0.02 then 1 - blink else 1, t * 120)
		-- Umwandlung zur Dame
		local fl = schwung(rampe(t, KROENUNG - 0.04, KROENUNG + 0.16)) * (1 - rampe(t, ZU + 0.05, ZU + 0.4))
		for i, f in fluegel do
			local n = if i == 1 then 1 else -1
			f(if fl > 0.02 then rumpf * C(0.25 * n, 0.5, 0.75) * grad(-14, -n * (14 + 10 * math.sin(t * 7)), n * 6 * math.sin(t * 7)) else WEG, eins(math.max(fl, 0.01) * 1.05), if fl > 0.02 then 0.08 else 1)
		end
		local g = rampe(t, KROENUNG - 0.12, KROENUNG) * (1 - rampe(t, HIEB - 0.05, HIEB + 0.1))
		heilig[1](rumpf * V(0, 1, 5), 38, if g > 0.02 then 1 - 0.62 * g else 1, t * 25)
		heilig[2](rumpf * V(0, 1, 5), 26, if g > 0.02 then 1 - 0.42 * g else 1, 0)
		local sg = rampe(t, KROENUNG - 0.10, KROENUNG) * (1 - rampe(t, KROENUNG + 0.1, KROENUNG + 0.5))
		saeule(if sg > 0.02 then basis * C(0, 120, -29) * grad(90, 0, 0) else WEG, V(2.6 * sg, 2.6 * sg, 260), if sg > 0.02 then 0.62 + 0.3 * (1 - sg) else 1)
		-- Strahl des Läufers
		local st = rampe(t, LAEUFER - 0.10, LAEUFER) * (1 - rampe(t, LAEUFER + 0.24, LAEUFER + 0.40))
		local lc = laeufercf(LAEUFER) * V(0, 21.6, 0)
		local lz = V(0, 45, FERN) + (V(0, 45, FERN) - lc).Unit * (70 * rampe(t, LAEUFER, LAEUFER + 0.08) - 14)
		for i, f in laser do
			f(if st > 0.02 then basis * CFrame.lookAt((lc + lz) / 2, lz) else WEG, V((if i == 1 then 2.5 else 1.3) * st, (if i == 1 then 2.5 else 1.3) * st, (lz - lc).Magnitude), if st > 0.02 then (if i == 1 then 0.45 else 0) else 1)
		end
	end

	local function zeichneWorte(t: number)
		local fov = math.rad(cam.FieldOfView)
		local hh = 3 * math.tan(fov / 2)
		local seiten = cam.ViewportSize.X / math.max(cam.ViewportSize.Y, 1)
		for i, f in worte do
			local z = ({ TURM + 0.02, LAEUFER + 0.02, SPRINGER + 0.02, KROENUNG + 0.06, SCHACH + 0.02, FAELLT + 0.18 })[i]
			local d = ({ 0.42, 0.40, 0.24, 0.42, 0.30, 0.80 })[i]
			local x = rampe(t, z, z + 0.07)
			local weg = rampe(t, z + d - 0.08, z + d)
			local ja = eigene and t > z and weg < 1
			local b = math.min(hh * 1.36, hh * seiten * 1.66) * (1 + (if seiten < 1 then 0.12 else 1.4) * (1 - x) + 0.06 * (t - z))
			local wo = ({ V(-0.36, -0.50, 0), V(0.34, -0.52, 0), V(-0.36, -0.52, 0), V(0.0, -0.56, 0), V(0, -0.54, 0), V(0, 0.46, 0) })[i]
			local sx = if seiten < 1 then 0 else wo.X * hh * seiten
			f(if ja then cam.CFrame * C(sx, wo.Y * hh * (if seiten < 1 then 0.9 else 1), -3) * grad(0, 180, 0) * grad(0, 0, -5) else WEG, b, b * 0.3125, if ja then weg else 1)
		end
	end

	local function zeichneFunken(t: number)
		for i, f in kraenze do
			local z = ({ TURM, SPRINGER, KROENUNG, ZU, ZU + 0.10 })[i]
			local R = ({ 40, 46, 46, 120, 80 })[i]
			local wo = ({ V(14, 12, FERN), V(0, 60, FERN), GIPFEL, V(0, 6, -50), V(0, 40, FERN) })[i]
			local x = rampe(t, z, z + (if i > 3 then 0.8 else 0.35))
			local ja = x > 0 and x < 1 and not (i == 3 and x > 0.6)
			f(if ja then basis * C(wo) * grad(0, i * 47, 0) else WEG, eins(R * raus(x) + 1), if ja then x ^ 2.2 else 1)
		end
		local a, m, R, H, D, boden = GRIFF, V(0, 1, -2), 16, 9, 0.7, true
		for _, e: { any } in { { TURM, V(14, 12, FERN), 34, 20, 0.8, false }, { LAEUFER, V(-6, 45, FERN + 6), 30, 16, 0.7, false }, { SPRINGER, V(0, 60, FERN), 40, 24, 0.7, false }, { SCHACH, V(0, 1, -36), 46, 24, 0.7, true }, { KROENUNG, GIPFEL + V(0, 3, 0), 40, 26, 1.1, false }, { ZU, V(0, 1, -48), 92, 78, 1.6, true }, { SCHLUSS + 0.3, V(0, 12, -6), 24, 20, 1.6, false } } do
			if t >= e[1] then
				a, m, R, H, D, boden = e[1], e[2], e[3], e[4], e[5], e[6] == true
			end
		end
		for i, q in funken do
			local x = rampe(t, a, a + D * q.d)
			local ja = x > 0.004 and x < 0.96
			local function wo(xx: number): Vector3
				local r = R * q.v * raus(xx)
				local y = H * (q.h * 5.2 * xx * (1 - xx) - 0.7 * xx * xx)
				return m + V(math.sin(q.a) * r, if boden then math.max(y, -m.Y + 0.3) else y, math.cos(q.a) * r)
			end
			local p0, p1 = wo(x), wo(x + 0.03)
			local g = q.s * R ^ 0.6 * 0.30
			q.f(if ja then basis * CFrame.lookAt(p0, if (p1 - p0).Magnitude > 0.001 then p1 else p0 + V(0, 0.1, 1)) else WEG, V(g * 0.8, g * 0.8, g * 2.6 * (1 - x)), if ja then rampe(x, 0.7, 1) else 1)
		end
		-- Marmorsplitter
		local ba, bm, bR, bH, bD, bs = GRIFF, V(0, 0, -2), 12, 7, 0.6, 0.45
		for _, e: { any } in { { KOENIG + 0.12, V(0, 0, FERN), 40, 26, 1.1, 1.6 }, { TURM, V(16, 8, FERN), 40, 16, 1.0, 1.3 }, { SPRINGER, V(0, 58, FERN), 44, 14, 1.2, 1.4 }, { SCHACH, V(0, 0, -36), 54, 24, 0.9, 1.4 }, { ZU, V(0, 0, -48), 88, 44, 1.5, 2.0 } } do
			if t >= e[1] then
				ba, bm, bR, bH, bD, bs = e[1], e[2], e[3], e[4], e[5], e[6]
			end
		end
		for i, q in brocken do
			local x = rampe(t, ba, ba + bD * (0.7 + 0.3 * q.v))
			local ja = x > 0 and x < 1
			local r = bR * q.v * raus(x)
			q.f(if ja then basis * C(bm + V(math.sin(q.a) * r, bH * q.h * 5.4 * x * (1 - x) - bm.Y * x * x, math.cos(q.a) * r)) * grad(q.d * x, q.d * x * 0.6, 40 * i) else WEG, eins(q.s * bs * (1 - 0.5 * x)), if ja then 0 else 1)
		end
		for i, q in truemmer do -- die Hälften zerspringen
			local x = rampe(t, FAELLT + 0.70, FAELLT + 0.70 + 0.95 * (0.7 + 0.3 * q.v))
			local ja = x > 0 and x < 1
			local X = q.n * (12 + 62 * q.y) + q.n * 20 * raus(x) * q.v
			q.f(if ja then basis * C(X, 5 + q.h * 5 * x * (1 - x) - 9 * x * x, FERN + q.q * (10 + 26 * raus(x))) * grad(q.d * x, q.d * x * 0.6, 40 * i) else WEG, eins(q.s * (1 - 0.6 * x)), if ja then 0 else 1)
		end
		for i, q in schwaden do -- dunkler Dunst, aus dem der König steigt
			local x = rampe(t, KOENIG + 0.02 * (i % 6), KOENIG + 1.2)
			local ja = x > 0 and x < 1
			local w = q.a + 3.4 * x
			local r = 9 + 22 * q.v * raus(x)
			q.f(basis * V(math.sin(w) * r, 2 + 30 * q.v * x * (i % 3) * 0.6, FERN + math.cos(w) * r), q.g * (0.5 + 0.8 * x), if ja then 0.12 + 0.88 * x ^ 1.5 else 1, 50 * i + 90 * x)
		end
		for i, q in staub do
			local b, bm2, br, bh, bd = GRIFF, V(0, 0.6, -2), 10, 2, 0.6
			for _, e: { any } in { { TURM, V(20, 0.6, FERN), 30, 6, 0.8 }, { SCHACH, V(0, 1, -36), 46, 7, 0.8 }, { ZU, V(0, 2, -50), 96, 14, 1.0 }, { FAELLT + 0.70, V(0, 2, FERN), 100, 16, 1.0 }, { 12.70, V(0, 0.6, -36), 17, 2, 0.6 } } do
				if t >= e[1] then
					b, bm2, br, bh, bd = e[1], e[2], e[3], e[4], e[5]
				end
			end
			local x = rampe(t, b, b + bd * (0.65 + 0.35 * q.v))
			local ja = x > 0 and x < 1
			local w = (if br > 40 then 0.4 + 0.6 * raus(x) else raus(x)) * br * q.v
			q.f(basis * (bm2 + V(math.sin(q.a) * w, 1 + bh * x * (0.5 + 0.5 * q.v), math.cos(q.a) * w)), q.g * (br / 90 + 0.06) * (0.5 + raus(x)), if ja then mix(if br > 90 then 0.70 else 0.62, 1, x) else 1, 40 * i + 50 * x)
		end
		for i, f in ringe do
			local z = ({ GRIFF, GRIFF + 0.12, TURM, SPRINGER + 0.40, SCHACH, ZU, ZU + 0.12, FAELLT + 0.7 })[i]
			local g = ({ 120, 80, 70, 40, 120, 210, 150, 120 })[i]
			local wo = ({ V(0, 0, -1), V(0, 0, -1), V(18, 0, FERN), V(-17, 0, -30), V(0, 0, -36), V(0, 0, -48), V(0, 0, -48), V(0, 0, FERN) })[i]
			local x = rampe(t, z, z + (if g > 100 then 0.9 else 0.5))
			local ja = x > 0 and x < 1
			f(basis * C(wo + V(0, 0.7 + 0.03 * i, 0)), g * raus(x) + 2, if ja then 0.1 + 0.9 * x else 1)
		end
		local k, bo, bg = 0, V(0, 0, 0), 0
		for _, e: { any } in { { GRIFF, V(0, 0.5, -1.5), 6, 14 }, { TURM, V(12, 14, FERN), 34, 11 }, { LAEUFER, V(-4, 45, FERN + 9), 26, 9 }, { SPRINGER, V(0, 60, FERN), 40, 11 }, { SCHACH, V(0, 3, -36), 30, 11 }, { KROENUNG, GIPFEL + V(0, 3, 4), 9, 10 }, { ZU, V(0, 9, -44), 90, 9 }, { FAELLT + 0.02, V(0, 34, FERN), 36, 6 } } do
			if t >= e[1] then
				k, bo, bg = math.exp(-(t - e[1]) * e[4]), e[2], e[3]
			end
		end
		local p: Vector3 = basis * bo
		p += (cam.CFrame.Position - p).Unit * math.min(bg * 0.3, 16)
		blitzlicht(p, bg * (0.7 + 0.5 * (1 - k)), if k > 0.04 then 1 - 0.75 * k else 1, 0)
		blitzstern(p, bg * (0.9 + 0.5 * (1 - k)), if k > 0.04 then 1 - 0.9 * k else 1, t * 30)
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
			if zahl <= 5 then
				bauernort[zahl] = V(s.X, 0, s.Z)
			end
			local e = rampe(t, GRIFF + 0.06, GRIFF + 0.36)
			local da = t < GRIFF + 0.36
			local cf = welt * C(0, 7 * huegel(e), 0) * s * grad(0, 720 * e * e, 0) -- wirbelt hoch und wird zum Bauern
			for _, q in k.teile do
				local kopie: BasePart, orig: BasePart, rel: CFrame = q[2], q[1], q[3]
				kopie.Transparency = if da then orig.Transparency else 1
				if da then
					kopie.CFrame = cf * rel
				end
			end
			k.schatten(welt * C(s.X, 0.4, s.Z), 5, if t > GRIFF and t < KOENIG then 0.5 else 1)
		end
	end

	local function zeichne(t: number)
		local ort = held(t)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local lage, fov = kamera(t, hochkant, nil)
			if t >= LAUF - 0.02 and t < KROENUNG - 0.16 then -- läuft außen mit die Wendeltreppe hinauf
				local x = math.clamp((t - LAUF) / TAKT, 0, 8.6)
				local a = math.rad(RUNDE * x + 34)
				local h = 10.5 * x
				local weit = if hochkant then 66 else 54
				local auge = V(math.sin(a) * weit, h + 9, FERN + math.cos(a) * weit)
				local b2 = held(t):Lerp(V(0, h + 2, FERN), 0.42)
				lage = CFrame.lookAt(auge, b2) * C(0.25 * math.sin(t * 60), 0.25 * math.sin(t * 71), 0)
				fov = if hochkant then 74 else 66
			end
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < GRIFF)
		end
		posiere(gelenke, t, ort, lenkung(t))
		local wurzel = char:FindFirstChild("HumanoidRootPart") :: BasePart
		local rechts = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or wurzel) :: BasePart
		local rumpf = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or wurzel) :: BasePart
		local kopfT = (char:FindFirstChild("Head") or wurzel) :: BasePart
		local pin = posiere({}, t, V(0, 0, 0))
		zeichneWelt(t, cam.CFrame.Position)
		zeichneBrett(t)
		zeichneHeer(t)
		zeichneKoenig(t)
		zeichnePuppen(t)
		zeichneBauern(t)
		zeichneKlein(t)
		zeichneHeld(t, kopfT.CFrame, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0), pin, rumpf.CFrame)
		zeichneWorte(t)
		zeichneFunken(t)
		schatten(basis * C(ort.X, 0.4, ort.Z), 6, if ort.Y < 8 then 0.45 else 1)

		if eigene and cc then
			if mitBuehne then
				local k = kraft(t, { TURM, SPRINGER, ZU }, 3)
				Lighting.Brightness = 1.75 + 0.6 * math.min(k, 1)
				Lighting.Ambient = RGB(108, 130, 128)
				Lighting.OutdoorAmbient = RGB(108, 130, 128)
				Lighting.ColorShift_Top = RGB(40, 34, 12)
				Lighting.FogColor = RGB(250, 232, 198)
				Lighting.FogStart, Lighting.FogEnd = 240, 4200
			end
			local hell, kontrast, satt = -0.02, 0.18, 0.18
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { GRIFF, 0.05, 8 }, { TURM, 0.05, 7 }, { SPRINGER, 0.05, 7 }, { KROENUNG, 0.02, 5 }, { ZU, 0.12, 5 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, b: { any } in { { TURM, RGB(255, 236, 200) }, { SPRINGER, RGB(214, 255, 236) }, { SCHACH, RGB(255, 120, 120) }, { ZU, RGB(255, 246, 214) } } do
				local e = t - b[1]
				if e >= 0 and e < 0.035 then
					kontrast, satt, ton = 1.5, -1, b[2]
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
	local name = "Schachmatt" .. tostring(start)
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
			warn("Schachmatt:", fehler)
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
		warn("Schachmatt konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L3) und Knopf auf dem Handy
ContextActionService:BindAction("Schachmatt", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE)
ContextActionService:SetTitle("Schachmatt", "Zepter")
