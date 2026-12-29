--!strict
-- Vulkanhammer (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(18, 8, 18) -- Kontur
local GLUTROT = RGB(255, 170, 70) -- Kontur, wenn etwas glüht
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

-- Bild senkrecht weiterschieben: die Lava fließt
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
	h_stiel = 0.02, h_kopf = 0.026, h_gold = 0.014, helm = 0.022, helm_gold = 0.016, helm_horn = 0.02, bart = 0.022, bart_ring = 0.014,
	t_kopf = 0.34, t_horn = 0.34, t_bart = 0.30, t_rumpf = 0.40, t_oberarm = 0.36, t_unterarm = 0.36, t_faust = 0.012, t_pranke = 0.012, amboss = 0.26,
	zw_leib = 0.035, zw_muetze = 0.03, brocken1 = 0.05, brocken2 = 0.05, brocken3 = 0.05,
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
			p.Reflectance = if textur == "gold" then 0.20 elseif textur == "eisen_t" then 0.16 else 0 -- Metall spiegelt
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
local AMBOSS, LAVA, TITAN, STEIGT = 2.85, 3.55, 4.30, 4.95 -- der Amboss bricht hervor, die Lava stürzt, der Titan erwacht und erhebt sich
local SCHLAG1, SCHLAG2 = 6.05, 6.75 -- der Titan schmiedet im Takt des Spielers
local HANDAUF, SPRUNG, WURF = 7.15, 7.42, 8.10 -- seine Hand, der Sprung hinein, der Wurf durch den Krater
local OBEN, WACHS, STURZ = 9.10, 9.62, 10.40 -- über dem Vulkan wächst der Hammer, dann der Sturz
local LOESCH, ZWERGE, FAUST, SCHLUSS = 12.70, 13.55, 14.55, 15.70 -- Löschwasser, die Gartenzwerge, Faust an Faust
local FERN = -CFG.ENTFERNUNG
local HOEHE = 23 -- Oberkante des Ambosses
local TIEF = -10 -- Lavaspiegel

local BLAU_L, GLUT_L, WARM = RGB(110, 236, 255), RGB(255, 150, 50), RGB(255, 190, 96)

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
-- pin hält hier die Neigung des Hammers (x vor/zurück, z zur Seite)
local WARTEN = pose({ root = { 0, -10, 0 }, ra = { 62, 0, 18 }, la = { -8, 0, -26 }, rb = { 4, 0, 10 }, lb = { -6, 0, -11 }, kopf = { 2, 8, 0 }, pin = { 52, 90, 0 } })
local HEBEN = pose({ root = { 12, 0, 0 }, ra = { 176, 0, -8 }, la = { 168, 0, 10 }, rb = { 10, 0, 12 }, lb = { -14, 0, -12 }, kopf = { 10, 0, 0 }, pin = { 40, 90, 0 } })
local SCHLAGEN = pose({ root = { -30, 0, 0 }, ra = { 66, 0, -10 }, la = { 66, 0, 12 }, rb = { 40, 0, 12 }, lb = { -30, 0, -12 }, kopf = { 18, 0, 0 }, tief = { 0.55 }, pin = { -122, 90, 0 } })
local SCHAUEN = pose({ root = { 6, 0, 0 }, ra = { 40, 0, 26 }, la = { 6, 0, -24 }, rb = { 6, 0, 11 }, lb = { -8, 0, -12 }, kopf = { 16, 0, 0 }, pin = { 30, 90, 0 } })
local GEHOCKT = pose({ root = { -22, 0, 0 }, ra = { 30, 0, 30 }, la = { -40, 0, -20 }, rb = { 78, 0, 10 }, lb = { -36, 0, -10 }, kopf = { 20, 0, 0 }, tief = { 0.9 }, pin = { 60, 90, 0 } })
local STEIGEN = pose({ root = { -14, 0, 0 }, ra = { 172, 0, 6 }, la = { -30, 0, -24 }, rb = { 16, 0, 6 }, lb = { -26, 0, -7 }, kopf = { 20, 0, 0 }, pin = { 8, 90, 0 } })
local GROSS = pose({ root = { 16, 0, 0 }, ra = { 178, 0, -8 }, la = { 172, 0, 10 }, rb = { 34, 0, 14 }, lb = { -40, 0, -14 }, kopf = { 14, 0, 0 }, pin = { 24, 90, 0 } })
local KOMET = pose({ root = { -50, 0, 0 }, ra = { 116, 0, -8 }, la = { 116, 0, 10 }, rb = { -30, 0, 8 }, lb = { -52, 0, -8 }, kopf = { 26, 0, 0 }, pin = { -90, 90, 0 } })
local NACHHALL = pose({ root = { -34, 0, 0 }, ra = { 92, 0, -8 }, la = { 92, 0, 10 }, rb = { 26, 0, 12 }, lb = { -26, 0, -12 }, kopf = { 20, 0, 0 }, pin = { -90, 90, 0 } })
local SCHULTER = pose({ root = { 2, 0, 0 }, ra = { 64, 0, 18 }, la = { -8, 0, -26 }, rb = { 6, 0, 11 }, lb = { -8, 0, -12 }, kopf = { 2, 22, 0 }, pin = { 56, 90, 0 } })
local FAUSTHIN = pose({ root = { -8, 14, 0 }, ra = { 62, 0, 20 }, la = { 96, 0, 6 }, rb = { 14, 0, 11 }, lb = { -20, 0, -12 }, kopf = { 12, -8, 0 }, pin = { 56, 90, 0 } })
local JUBEL = pose({ root = { 10, 118, 0 }, ra = { 80, 0, 40 }, la = { 160, 0, -30 }, rb = { 10, 0, 14 }, lb = { -10, 0, -14 }, kopf = { 12, 0, 0 }, pin = { 40, 90, 0 } })
local STUETZ = pose({ root = { 4, 180, 0 }, ra = { 58, 0, 10 }, la = { 16, 0, -44 }, rb = { 10, 0, 10 }, lb = { -6, 0, -14 }, kopf = { 4, -10, 0 }, pin = { 180, 90, 0 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.14, WARTEN }, { 1.46, HEBEN }, { GRIFF - 0.14, HEBEN }, { GRIFF - 0.02, SCHLAGEN }, { 2.9, SCHLAGEN }, { 3.3, SCHAUEN }, { 5.35, SCHAUEN }, { 5.62, HEBEN }, { SCHLAG1 - 0.13, HEBEN }, { SCHLAG1, SCHLAGEN }, { 6.2, SCHLAGEN },
	{ 6.42, HEBEN }, { SCHLAG2 - 0.13, HEBEN }, { SCHLAG2, SCHLAGEN }, { 6.95, SCHLAGEN }, { 7.2, SCHAUEN }, { SPRUNG - 0.02, GEHOCKT }, { SPRUNG + 0.14, STEIGEN }, { 7.80, GEHOCKT }, { WURF - 0.02, GEHOCKT }, { WURF + 0.14, STEIGEN }, { WACHS - 0.1, STEIGEN },
	{ WACHS + 0.18, GROSS }, { STURZ, GROSS }, { STURZ + 0.24, KOMET }, { ZU, KOMET }, { ZU + 0.1, NACHHALL }, { 12.1, NACHHALL }, { 12.4, STEIGEN }, { 12.65, SCHULTER }, { FAUST, SCHULTER }, { FAUST + 0.36, FAUSTHIN }, { FAUST + 0.62, FAUSTHIN },
	{ FAUST + 0.9, JUBEL }, { SCHLUSS - 0.02, JUBEL }, { SCHLUSS + 0.26, STUETZ }, { 99, STUETZ },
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
	{ 0, 1.14, V(6, 208, -46), V(20, 46, 26), V(0, 0, -64), V(0, 8, -70), 76, 70, { 1.0, 0.9 } },
	{ 1.14, GRIFF - 0.04, V(-6.6, 1.9, -9.6), V(-5.2, 2.2, -8.4), V(-0.2, 4.2, 0), V(-0.2, 5.0, 0), 62, 60, { 1.25, 0.8 } },
	{ GRIFF - 0.04, AMBOSS + 0.02, V(7.5, 4.4, 9), V(3.6, 8.4, 4), V(0, 2, -14), V(0, 2, -60), 72, 74, { 1.1, 0.7 } },
	{ AMBOSS + 0.02, LAVA, V(-32, 3.5, -30), V(-42, 14, -20), V(0, 4, -62), V(2, 26, -62), 80, 74, { 1.0, 0.9 } },
	{ LAVA, TITAN, V(70, 44, 26), V(26, 52, 52), V(-10, 34, -90), V(0, 28, -96), 78, 72, { 1.0, 0.9 } },
	{ TITAN, STEIGT, V(-13, 26, -78), V(-5, 12, -84), V(0, 12, -126), V(0, 10, -126), 64, 58, { 1.0, 0.9 } },
	{ STEIGT, 5.70, V(3, 9, 26), V(2, 4.6, 15), V(0, 26, -100), V(-2, 60, -130), 72, 80, { 1.0, 0.9 } },
	{ 5.70, 6.24, V(-15, 25.6, -41), V(-11, 25.2, -45), V(-5, 66, -108), V(-3, 52, -104), 88, 92, { 1.0, 0.8 } },
	{ 6.24, 6.62, V(15, 27.4, -42), V(12.5, 26.6, -45), V(0, 25.5, -62), V(0, 26.5, -64), 66, 62, { 1.0, 0.9 } },
	{ 6.62, HANDAUF, V(30, 27, -22), V(40, 32, -10), V(0, 40, -76), V(0, 46, -90), 78, 82, { 1.0, 0.9 } },
	{ HANDAUF, 7.80, V(-10, 5, 13), V(-9, 9, 19), V(1, 5, -6), V(2, 5, -14), 72, 80, { 1.0, 0.8 } }, -- springt mit
	{ 7.80, 8.34, V(1, 55, -64), V(-16, 60, -54), V(16, 54, -96), V(8, 118, -98), 64, 86, { 1.0, 1 } },
	{ 8.34, OBEN, V(3, 13, 8), V(-3, 15, 6), V(0, 0, -1), V(0, 0, -1), 78, 90, { 1.0, 0.9 } }, -- fliegt mit
	{ OBEN, WACHS - 0.05, V(230, 300, 150), V(200, 318, 120), V(0, 262, -70), V(0, 296, -70), 66, 60, { 1.0, 0.9 } },
	{ WACHS - 0.05, STURZ, V(-8, -3.5, 13), V(-34, -14, 66), V(0, 2.5, -1), V(2, 24, 0), 66, 78, { 1.0, 0.8 } }, -- schwebt mit
	{ STURZ, 11.0, V(20, 40, 40), V(9, 58, 30), V(0, -14, -30), V(0, -40, -34), 80, 92, { 1.0, 0.9 } }, -- stürzt mit
	{ 11.0, ZU + 0.06, V(-46, 30, -14), V(-40, 27, -20), V(0, 150, -52), V(0, 40, -58), 84, 80, { 1.0, 0.9 } },
	{ ZU + 0.06, LOESCH - 0.1, V(-58, 34, 14), V(-88, 52, 34), V(0, 34, -66), V(0, 44, -84), 80, 78, { 1.0, 0.9 } },
	{ LOESCH - 0.1, ZWERGE - 0.1, V(40, 36, -14), V(31, 31, -24), V(-2, 52, -80), V(-4, 30, -66), 82, 68, { 1.0, 0.9 } },
	{ ZWERGE - 0.1, FAUST, V(-17, 26.8, -50), V(-12, 26.0, -53.4), V(-7, 25.6, -64), V(-9, 25.4, -64), 56, 50, { 1.35, 0.8 } },
	{ FAUST, SCHLUSS - 0.04, V(-2, 31.5, -47), V(1, 30, -49.5), V(16, 28, -68), V(15.4, 27.6, -66), 66, 58, { 1.1, 0.9 } },
	{ SCHLUSS - 0.04, 99, V(20, 24.6, -36), V(16, 25.0, -40.5), V(8, 38, -62), V(9, 37, -62), 80, 76, { 0.92, 0.8 } },
}
local STOESSE = { { GRIFF, 2.6, 4 }, { AMBOSS, 2.8, 3 }, { LAVA, 1.2, 4 }, { STEIGT, 1.8, 2.4 }, { SCHLAG1, 4.2, 4 }, { SCHLAG2, 4.4, 4 }, { SPRUNG, 0.8, 6 }, { WURF, 1.6, 4 }, { OBEN, 1.4, 3 }, { WACHS, 2.0, 3 }, { ZU, 6.5, 2.2 }, { LOESCH + 0.15, 0.8, 4 }, { FAUST + 0.40, 1.6, 6 } }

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
	local w = 0.5 * rampe(t, STURZ + 0.2, ZU) * (if t < ZU then 1 else 0)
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
	{ GRIFF, KNALL_TON, 0.8, 1.4 }, { AMBOSS, KNALL_TON, 0.6, 1.6 }, { LAVA, WUSCH_TON, 0.5, 1.4 }, { TITAN, KNALL_TON, 0.4, 1 }, { STEIGT, KNALL_TON, 0.45, 1.6 }, { SCHLAG1, KNALL_TON, 1.3, 2 }, { SCHLAG1, KLICK_TON, 0.5, 2 }, { SCHLAG2, KNALL_TON, 1.4, 2 }, { SCHLAG2, KLICK_TON, 0.55, 2 },
	{ SPRUNG, WUSCH_TON, 1.3, 1 }, { WURF, WUSCH_TON, 0.8, 1.6 }, { OBEN, KNALL_TON, 0.5, 1.4 }, { WACHS, WUSCH_TON, 0.5, 1.6 }, { STURZ, WUSCH_TON, 0.45, 2 }, { ZU, KNALL_TON, 0.35, 2 }, { ZU, KLICK_TON, 0.35, 2 },
	{ LOESCH + 0.12, WUSCH_TON, 0.6, 1.8 }, { ZWERGE + 0.5, KLICK_TON, 1.6, 1 }, { FAUST + 0.40, KNALL_TON, 1.1, 1.2 }, { SCHLUSS + 0.26, KLICK_TON, 0.6, 1.4 },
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
	meine.Name = "VulkanhammerEffekte"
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
	-- Die Schmiede im Vulkan
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local kruste: { Form } = {}
	local see: { (CFrame, number, number) -> () } = {}
	local faelle: { { k: Karte, h: Sprite, a: number, r: number, y: number, b: number } } = {}
	local raeder: { { f: Form, cf: CFrame, s: number, g: number, p: number } } = {}
	local schalen: { { f: { Sprite }, l: Sprite, ort: Vector3, p: number } } = {}
	local kessel: { { f: Form, m: Form, k: Form, l: Sprite, ort: Vector3, s: number, p: number } } = {}
	local glutflug: { { f: Sprite, x: number, y: number, z: number, g: number, p: number } } = {}
	local himmel: Form? = nil
	local aussen: { Form } = {}
	local lichter: { Form } = {}
	local mond, mondhof = sprite("mond", RGB(255, 246, 226), 1.1), sprite("schein", RGB(255, 170, 120), 0.8)
	local asche: { { f: Sprite, a: number, r: number, h: number, g: number, p: number } } = {}
	local blitze = { karte("blitz", RGB(255, 214, 190), 1.6), karte("blitz", RGB(210, 200, 255), 1.6) }
	local seeschein = sprite("schein", RGB(255, 96, 24), 0.7)
	local function feuer(): { Sprite } -- sechs gemalte Einzelbilder, immer eines sichtbar
		local l = {}
		for i = 1, 6 do
			l[i] = sprite("feuer" .. tostring(i), RGB(255, 255, 255), 1.25)
		end
		return l
	end
	local function dazu(f: Form, cf: CFrame, s: Vector3?)
		table.insert(statisch, { f = f, cf = cf, s = s })
	end
	local function wandort(a: number, r: number, y: number): CFrame -- an der Höhlenwand, -Z zeigt zur Mitte
		local ort = V(math.sin(a) * r, y, -70 - math.cos(a) * r)
		return CFrame.lookAt(ort, V(0, y, -70))
	end
	if mitBuehne then
		himmel = form("himmel", "himmel_t", nil, true)
		dazu(form("hoehle", "fels_t", nil, true), C(0, 0, -70))
		aussen = { form("berg", "fels_t", nil, true), form("berglava", nil, RGB(255, 120, 30), true), form("kraterrand", "fels_t", nil, true) }
		dazu(form("saeulenrand", "basalt_t", nil, true), C(0, 0, -38))
		dazu(form("platte", "boden_t", nil, true), C(0, 0, -38))
		for i = 1, 4 do
			see[i] = bodenbild("lava", RGB(255, 255, 255), 1.25)
		end
		kruste = { form("kruste", "basalt_t", nil, true) }
		for i, a in { -2.35, -1.45, -0.72, 0.72, 1.45, 2.35 } do
			local cf = wandort(a, 163, 92)
			dazu(form("auslauf", "basalt_t", nil, true), cf * grad(0, 180, 0), eins(1.25))
			faelle[i] = { k = karte("lavafall", RGB(255, 255, 255), 1.35), h = sprite("schein", RGB(255, 130, 40), 1.0), a = a, r = 153, y = 92, b = 17 }
		end
		for i, a in { -1.95, -1.08, 1.08, 1.95, -0.46, 0.46 } do
			local cf = wandort(a, if i > 4 then 158 else 146, TIEF - 2)
			dazu(form("z_saeule", "basalt_t", nil, true), cf, V(1.5, 1.75, 1.5))
			local f = form("z_licht", nil, BLAU_L, true)
			lichter[i] = f
			dazu(f, cf, V(1.5, 1.75, 1.5))
		end
		for i, a in { 0.62, 1.9, 2.75, -2.75, -1.9, -0.62 } do -- Feuerschalen am Rand der Plattform
			local ort = V(math.sin(a) * 57, 0, -38 - math.cos(a) * 57)
			dazu(form("feuerschale", "gold", nil, true), C(ort), eins(1))
			schalen[i] = { f = feuer(), l = sprite("schein", WARM, 1.2), ort = ort + V(0, 6.6, 0), p = i * 1.9 }
		end
		for i, d in { { -1.72, 150, 58, 34, 1 }, { -1.44, 156, 98, 22, -1.55 }, { 1.70, 150, 62, 38, -1 }, { 1.36, 154, 108, 24, 1.58 }, { 2.8, 158, 74, 30, 1 }, { -2.8, 158, 84, 26, -1 } } do
			raeder[i] = { f = form("rad", "gold", nil, true), cf = wandort(d[1], d[2], d[3]), s = d[4], g = 34 * d[5], p = i * 13 }
		end
		for i, d in { { 46, 96, -18, 9 }, { -56, 118, -30, 11 }, { 60, 140, -104, 10 }, { -38, 88, 22, 7 }, { 20, 150, 10, 8 } } do
			kessel[i] = { f = form("kessel", "eisen_t", nil, true), m = form("schmelze", nil, RGB(255, 190, 70), true), k = form("kette", "eisen_t", nil, true), l = sprite("schein", WARM, 1.1), ort = V(d[1], d[2], d[3]), s = d[4], p = i * 2.1 }
		end
		for i = 1, 5 do
			local a = i * 1.3
			dazu(form("kette", "eisen_t", nil, true), C(math.sin(a) * 84, 118, -70 + math.cos(a) * 84) * grad(0, i * 40, 0), V(90, 100, 90))
		end
		for i = 1, 54 do
			local tief = i > 24 -- ein Meer aus Aschewolken rund um den Berg
			asche[i] = { f = sprite("asche", if tief then RGB(196, 150, 170) else RGB(255, 255, 255), 0.95), a = i * 2.39996, r = if tief then zufall(330, 760) else zufall(170, 430), h = if tief then zufall(20, 130) else zufall(170, 330), g = if tief then zufall(260, 420) else zufall(110, 210), p = zufall(0, 6) }
		end
		for i = 1, 70 do
			glutflug[i] = { f = sprite("schein", if i % 3 == 0 then RGB(255, 220, 120) else RGB(255, 130, 40), 1.6), x = zufall(0, 80), y = zufall(0, 60), z = zufall(0, 80), g = zufall(0.2, 0.62), p = zufall(0, 6) }
		end
	end

	-- Amboss, Runenspur
	local amboss = { form("amboss", "eisen_t"), form("amboss_gold", "gold", nil, true) }
	local ambossrunen = form("amboss_runen", nil, BLAU_L, true)
	local runen = {}
	for i = 1, 9 do
		runen[i] = bodenbild("rune" .. tostring((i - 1) % 8 + 1), BLAU_L, 1.6)
	end
	local siegel, siegel2 = bodenbild("siegel", BLAU_L, 1.5), bodenbild("siegel", GLUT_L, 1.6)

	-- Der Schmiedetitan
	local titan = {
		rumpf = { form("t_rumpf", "titan_t"), form("t_gitter", "eisen_t", nil, true), form("t_guertel", "gold", nil, true) },
		ofen = form("t_ofen", nil, RGB(255, 140, 40), true), brust = form("t_brustrune", nil, BLAU_L, true),
		kopf = { form("t_kopf", "titan_t"), form("t_horn", "horn_t"), form("t_bart", "steinbart_t") },
		auge = form("t_auge", nil, BLAU_L, true), helm = form("t_helmrune", nil, BLAU_L, true), bartglut = form("t_bartglut", nil, RGB(255, 130, 36), true),
		ober = { form("t_oberarm", "titan_t"), form("t_oberarm", "titan_t") }, unter = { form("t_unterarm", "titan_t"), form("t_unterarm", "titan_t") }, reif = { form("t_reif", "gold", nil, true), form("t_reif", "gold", nil, true) },
		faust = { form("t_faust", "titan_t"), form("t_faust", "titan_t") }, pranke = form("t_pranke", "titan_t"),
		hammer = { form("h_stiel", "holz_t"), form("h_gold", "gold", nil, true), form("h_kopf", "titan_t") }, hrune = form("h_rune", nil, GLUT_L, true),
	}
	local titanblick = { sprite("schein", BLAU_L, 1.4), sprite("schein", BLAU_L, 1.4) }
	local ofenschein = sprite("schein", RGB(255, 130, 40), 1.1)
	local eimer = { form("eimer", "holz_t", nil, true), form("eimer_eisen", "eisen_t", nil, true) }
	local guss = form("guss", "wasser_t", nil, true)

	-- Hammer, Helm und Bart des Spielers
	local hammer = { form("h_stiel", "holz_t"), form("h_gold", "gold"), form("h_kopf", "eisen_t") }
	local hrune, hfeuer = form("h_rune", nil, BLAU_L, true), form("h_feuer", nil, RGB(255, 150, 40), true)
	local hfeuer2 = form("h_feuer", nil, RGB(255, 236, 150), true)
	local hlicht, hstrahl = sprite("schein", BLAU_L, 1.3), sprite("strahlen", RGB(200, 250, 255), 1.6)
	local tracht = { form("helm", "eisen_t"), form("helm_gold", "gold"), form("helm_horn", "horn_t"), form("bart", "bart_t"), form("bart_ring", "gold") }
	local schweif = {}
	for i = 1, 22 do
		schweif[i] = sprite(if i % 2 == 0 then "gischt" else "schein", if i % 3 == 0 then RGB(255, 226, 140) else RGB(255, 120, 36), 1.4)
	end

	-- Gartenzwerge
	local zwerge = {}
	for i = 1, 5 do
		zwerge[i] = { leib = form("zw_leib", "eisen_t"), muetze = form("zw_muetze", "rot_t"), krone = form("zw_krone", "gold", nil, true), auge = form("zw_auge", nil, RGB(255, 60, 30), true), glut = form("zw_leib", nil, GLUT_L, true), glut2 = form("zw_muetze", nil, GLUT_L, true), schein = sprite("schein", GLUT_L, 1.2), blitz = sprite("funkel", RGB(255, 255, 255), 1.8) }
	end

	-- Funken, Brocken, Rauch
	local kraenze: { Form } = {}
	for i = 1, 6 do
		kraenze[i] = form("funkenkranz", nil, if i % 2 == 0 then RGB(255, 236, 150) else RGB(255, 160, 50), true)
	end
	local funken = {}
	for i = 1, 90 do
		funken[i] = { f = form("funke", nil, if i % 3 == 0 then RGB(255, 244, 190) else RGB(255, 170, 60), true), a = i * 2.39996, v = zufall(0.35, 1.15), h = zufall(0.4, 1.3), d = zufall(0.8, 1.25), s = zufall(0.7, 1.4) }
	end
	local brocken = {}
	for i = 1, 34 do
		brocken[i] = { f = form("brocken" .. tostring(i % 3 + 1), "basalt_t"), a = i * 2.39996, v = zufall(0.4, 1.1), h = zufall(14, 40), d = zufall(200, 600), s = zufall(1.2, 3.4) }
	end
	local qualm = {}
	for i = 1, 46 do
		qualm[i] = { f = sprite(if i % 2 == 0 then "dunst" else "gischt", RGB(255, 255, 255), 1.0), a = i * 2.39996, v = zufall(0.5, 1.2), g = zufall(14, 30) }
	end
	local fontaenen = {}
	for i = 1, 10 do
		fontaenen[i] = { f = feuer(), a = (i + 0.5) / 10 * 6.283, p = zufall(0, 6), g = zufall(0.8, 1.2) }
	end
	local bomben = {}
	for i = 1, 26 do
		bomben[i] = { f = form("brocken" .. tostring(i % 3 + 1), "glut_t", nil, true), l = sprite("schein", RGB(255, 130, 40), 1.3), a = i * 2.39996, v = zufall(30, 120), h = zufall(60, 150), d = zufall(0, 1), s = zufall(2.2, 5) }
	end
	local ringe = {}
	for i = 1, 6 do
		ringe[i] = bodenbild("ring", if i % 2 == 0 then RGB(255, 240, 190) else GLUT_L, 1.6)
	end
	local blitzlicht, blitzstern = sprite("schein", RGB(255, 210, 130), 1.6), sprite("strahlen", RGB(255, 240, 200), 1.8)
	local schatten = bodenbild("schein", RGB(16, 6, 12), 1)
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
				tag.luft.Parent = nil -- sonst wirkt der Höhlendunst nicht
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
	local PX = 14.5 -- hier steht der Schmied später auf dem Amboss
	local function kurve(t: number, liste: { { any } }): (Vector3, number) -- Stützpunkte {Zeit, Ort, Winkel, Art}
		local a, b = liste[1], liste[#liste]
		if t <= a[1] then
			return a[2], a[3]
		elseif t >= b[1] then
			return b[2], b[3]
		end
		for i = 2, #liste do
			if t < liste[i][1] then
				a, b = liste[i - 1], liste[i]
				break
			end
		end
		local x = rampe(t, a[1], b[1])
		x = if b[4] == "schlag" then rein(x) ^ 1.3 elseif b[4] == "raus" then raus(x) else weich(x)
		return (a[2] :: Vector3):Lerp(b[2], x), mix(a[3], b[3], x)
	end
	-- Titanenhammer: Griff und Winkel (0 = liegt nach vorne auf dem Amboss, 90 = aufrecht)
	local RUHE = V(-60, 38, -104)
	local AUFGEZOGEN, AUFSCHLAG = V(-18, 106, -126), V(1, 45.5, -106)
	local HAMMERWEG: { { any } } = {
		{ 5.0, RUHE, 90 }, { 5.35, RUHE, 90 }, { 5.72, AUFGEZOGEN, 126 }, { SCHLAG1 - 0.16, AUFGEZOGEN + V(0, 2, -2), 130 }, { SCHLAG1, AUFSCHLAG, 0, "schlag" }, { SCHLAG1 + 0.14, AUFSCHLAG, 0 },
		{ SCHLAG1 + 0.42, AUFGEZOGEN, 122 }, { SCHLAG2 - 0.16, AUFGEZOGEN + V(0, 2, -2), 130 }, { SCHLAG2, AUFSCHLAG, 0, "schlag" }, { SCHLAG2 + 0.14, AUFSCHLAG, 0 }, { SCHLAG2 + 0.62, RUHE, 90 },
	}
	-- freie linke Hand
	local HANDWEG: { { any } } = {
		{ HANDAUF - 0.05, V(44, 22, -104), 0 }, { SPRUNG, V(20, 47, -92), 0 }, { 7.80, V(20, 47, -92), 0 }, { 7.93, V(20, 42, -92), 0 }, { WURF, V(10, 92, -100), 0, "schlag" }, { WURF + 0.3, V(12, 98, -102), 0, "raus" }, { 9.0, V(66, 34, -104), 0 },
		{ 12.2, V(66, 34, -104), 0 }, { 12.62, V(-4, 73, -88), 0 }, { ZWERGE - 0.15, V(-4, 73, -88), 0 }, { ZWERGE + 0.4, V(64, 40, -100), 0 }, { FAUST, V(40, 30, -96), 0 }, { FAUST + 0.22, V(PX, 27, -86), 0 }, { FAUST + 0.40, V(PX - 0.6, 27, -72.6), 0, "schlag" },
		{ FAUST + 0.62, V(PX - 0.6, 27.2, -74), 0 }, { FAUST + 1.0, V(62, 84, -112), 0 }, { SCHLUSS, V(62, 84, -112), 0 }, { SCHLUSS + 0.4, V(60, 90, -108), 0 },
	}
	local NEIGUNG: { { any } } = {
		{ 5.3, V(0, 0, 0), 0 }, { 5.72, V(0, 0, 0), -9 }, { SCHLAG1 - 0.14, V(0, 0, 0), -10 }, { SCHLAG1, V(0, 0, 0), 15, "schlag" }, { SCHLAG1 + 0.42, V(0, 0, 0), -7 }, { SCHLAG2 - 0.14, V(0, 0, 0), -10 }, { SCHLAG2, V(0, 0, 0), 16, "schlag" }, { SCHLAG2 + 0.6, V(0, 0, 0), 8 },
		{ 7.9, V(0, 0, 0), 12 }, { WURF, V(0, 0, 0), -6, "schlag" }, { 9.0, V(0, 0, 0), -10 }, { ZU, V(0, 0, 0), -10 }, { ZU + 0.2, V(0, 0, 0), -16, "raus" }, { 12.2, V(0, 0, 0), 2 }, { 12.7, V(0, 0, 0), 20 }, { ZWERGE, V(0, 0, 0), 20 }, { FAUST, V(0, 0, 0), 20 }, { FAUST + 0.4, V(0, 0, 0), 30, "schlag" }, { SCHLUSS, V(0, 0, 0), 14 }, { DAUER, V(0, 0, 0), 11 },
	}
	local function stand(t: number): number -- so tief steckt der Titan noch in der Lava
		return -72 * (1 - weich(rampe(t, STEIGT, STEIGT + 0.62))) + 1.6 * math.sin(math.pi * rampe(t, STEIGT + 0.62, STEIGT + 1.0))
	end
	local function handflaeche(t: number): Vector3
		local w = kurve(t, HANDWEG)
		return w + V(0, 4.2, 6)
	end
	local SCHLAGORT = V(0, 46.9, -15.5) -- hier hängt der Schmied am Stiel, wenn der Riesenhammer trifft
	local function schmied(t: number): Vector3
		if t < SPRUNG then
			return V(0, 0, 0)
		elseif t < 7.80 then
			local x = rampe(t, SPRUNG, 7.80)
			return V(0, 0, 0):Lerp(handflaeche(7.80), x) + V(0, 66 * x * (1 - x), 0)
		elseif t < WURF then
			return handflaeche(t)
		elseif t < STURZ then
			local x = rampe(t, WURF, OBEN + 0.45)
			return handflaeche(WURF):Lerp(V(0, 326, -70), raus(x)) + V(0, 5 * weich(rampe(t, OBEN + 0.45, STURZ)), 0)
		elseif t < ZU then
			local x = rampe(t, STURZ + 0.10, ZU)
			return V(0, 331, -70):Lerp(SCHLAGORT, 0.25 * x + 0.75 * x ^ 2.4)
		elseif t < 12.62 then
			local x = weich(rampe(t, 12.12, 12.60))
			return SCHLAGORT:Lerp(V(PX, HOEHE, -60), x) + V(0, 34 * x * (1 - x), 0)
		end
		return V(PX, HOEHE, -60)
	end
	local function hammergroesse(t: number): number
		return mix(1, 16, schwung(rampe(t, WACHS, WACHS + 0.42))) - 15 * weich(rampe(t, 12.02, 12.40))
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

	local function zeichneWelt(t: number, camPos: Vector3)
		if not mitBuehne then
			return
		end
		if not gebaut then
			gebaut = true
			for _, s in statisch do
				s.f(basis * s.cf, s.s or eins(1), 0)
			end
			for i, f in see do
				f(basis * C(if i % 2 == 0 then 100 else -100, TIEF, -70 + (if i <= 2 then 100 else -100)), 200.2, 0)
			end
		end
		local cpos = basis:PointToObjectSpace(camPos)
		local draussen = cpos.Y > 190
		for _, f in aussen do -- den Berg von außen gibt es nur, solange man ihn sieht
			f(if cpos.Y > 224 then basis * C(0, 0, -70) else WEG, eins(1), if cpos.Y > 224 then 0 else 1)
		end
		if himmel then
			himmel(CFrame.new(camPos) * basis.Rotation * grad(0, 200, 0), eins(1500), 0)
		end
		local md = V(0.40, 0.40, -0.82).Unit
		mond(camPos + basis:VectorToWorldSpace(md * 1100), 420, if draussen then 0 else 1, -14)
		mondhof(camPos + basis:VectorToWorldSpace(md * 1090), 1100, if draussen then 0.45 else 1, 0)
		kruste[1](basis * C(0, TIEF + 0.5 * math.sin(t * 1.6), -70) * grad(0, t * 2.4, 0), eins(1), 0)
		fliesse("lavafall", t * 0.9)
		local auf = weich(rampe(t, LAVA, LAVA + 0.42))
		for i, f in faelle do
			local o = V(math.sin(f.a) * f.r, 0, -70 - math.cos(f.a) * f.r)
			local h = f.y - TIEF
			local breit = f.b * (1 + 0.03 * math.sin(t * 7 + i) + 0.35 * kraft(t, { LAVA + 0.2, SCHLAG1, SCHLAG2, ZU }, 2.5))
			f.k(basis * CFrame.lookAt(o + V(0, TIEF + h / 2, 0), V(0, TIEF + h / 2, -70)), breit, h, if auf > 0.01 then 0 else 1, math.max(auf, 0.01), "o")
			f.h(basis * (o * V(0.97, 0, 0.97) + V(0, TIEF + 10, -2)), 74, if auf > 0.6 then 0.45 + 0.06 * math.sin(t * 9 + i) else 1, 0)
		end
		local gang = if t < LAVA then 0 else t - LAVA + 0.5 * math.sin(t * 2)
		for _, r in raeder do
			r.f(basis * r.cf * grad(0, 0, r.g * (gang * 1.4 + 0.2 * t) + r.p), V(r.s, r.s, r.s * 0.9), 0)
		end
		for _, l in lichter do
			local _ = l
		end
		for i, s in schalen do
			local fl = 1 + 0.16 * math.sin(t * 15 + s.p) + 0.08 * math.sin(t * 31 + s.p * 2)
			local g = 0.75 + 0.5 * weich(rampe(t, LAVA, LAVA + 0.2)) + 0.4 * kraft(t, { SCHLAG1, SCHLAG2, ZU }, 3)
			local h = 15 * g * (0.9 + 0.1 * fl)
			local bildnr = math.floor(t * 14 + s.p * 7) % 6 + 1
			for j, f in s.f do
				f(basis * (s.ort + V(0, h * 0.5 - 2.2, 0)), 12, if j == bildnr then 0 else 1, 0, h)
			end
			s.l(basis * (s.ort + V(0, 6, 0)), 34 * fl, 0.5, 0)
			local _ = i
		end
		for i, k in kessel do
			local w = 3.5 * math.sin(t * 0.9 + k.p) + 9 * kraft(t, { AMBOSS, SCHLAG1, SCHLAG2, ZU }, 1.6) * math.sin(t * 6 + k.p)
			local ober = basis * C(k.ort + V(0, 90, 0)) * grad(0, k.p * 60, w)
			k.k(ober * C(0, -90 + 2.1 * k.s, 0), V(62, 88, 62), 0)
			k.f(ober * C(0, -90, 0), eins(k.s), 0)
			k.m(ober * C(0, -90, 0), eins(k.s), 0)
			k.l(ober * V(0, -90 + 1.2 * k.s, 0), 4.6 * k.s, 0.5, 0)
			local _ = i
		end
		seeschein(basis * V(0, TIEF - 6, -130), 420, if draussen then 1 else 0.72, 0)
		for i, q in glutflug do
			local x = cpos.X - 40 + (q.x + 3 * math.sin(t * 0.9 + q.p) - cpos.X) % 80
			local y = cpos.Y - 30 + (q.y + t * (7 + q.p) - cpos.Y) % 60
			local z = cpos.Z - 40 + (q.z + 3 * math.cos(t * 0.7 + q.p) - cpos.Z) % 80
			q.f(basis * V(x, y, z), q.g, if y < 0.3 or (V(x, y, z) - cpos).Magnitude < 5 then 1 else 0.15 + 0.35 * math.abs(math.sin(t * 5 + i)), 0)
		end
		for i, q in asche do
			q.f(basis * V(math.sin(q.a + t * 0.03) * q.r, q.h + 4 * math.sin(t + q.p), -70 + math.cos(q.a + t * 0.03) * q.r), q.g, if draussen then 0.12 else 1, 14 * math.sin(q.p), q.g * 0.7)
			local _ = i
		end
		for i, b in blitze do
			local z = ({ WACHS + 0.02, WACHS + 0.46 })[i]
			local ja = t > z and t < z + 0.20 and math.sin((t - z) * 90) > -0.4
			local o = V(if i == 1 then -190 else 240, 330, -420)
			b(basis * CFrame.lookAt(o, V(0, 330, 40)), 170, 300, if ja then 0.05 else 1)
		end
	end

	local function zeichneAmboss(t: number)
		local x = rampe(t, AMBOSS, AMBOSS + 0.38)
		local y = mix(-6, HOEHE, schwung(x)) - 0.9 * kraft(t, { SCHLAG1, SCHLAG2 }, 7) - 1.6 * kraft(t, { ZU }, 5)
		local da = t > AMBOSS - 0.02
		for _, f in amboss do
			f(if da then basis * C(0, y, FERN) else WEG, eins(1), if da then 0 else 1)
		end
		local glut = math.clamp(kraft(t, { SCHLAG1, SCHLAG2, ZU }, 1.6), 0, 1)
		ambossrunen(if da then basis * C(0, y, FERN) else WEG, eins(1), if da then 0 else 1, nil, BLAU_L:Lerp(GLUT_L, glut))
		for i, f in runen do
			local z = GRIFF + 0.04 + 0.085 * i
			local e = rampe(t, z, z + 0.10)
			local aus = rampe(t, AMBOSS + 0.1, AMBOSS + 0.6)
			f(basis * C(0, 0.25, -3 - 5.9 * i) * grad(0, 0, 0), 5.4 * (1.7 - 0.7 * e), if e > 0.01 and aus < 1 then 0.02 + 0.98 * aus else 1)
		end
		local g = rampe(t, GRIFF + 0.72, AMBOSS)
		siegel(basis * C(0, 0.3, FERN) * grad(0, t * 60, 0), 14 + 40 * raus(g), if g > 0.01 and t < AMBOSS + 0.5 then 0.05 + 0.95 * rampe(t, AMBOSS + 0.1, AMBOSS + 0.5) else 1)
		local h = rampe(t, ZU, ZU + 0.7)
		siegel2(basis * C(0, 0.35, FERN) * grad(0, -t * 50, 0), 150 * raus(h) + 4, if h > 0.01 and t < ZU + 1.6 then 0.05 + 0.95 * rampe(t, ZU + 0.7, ZU + 1.6) else 1)
	end

	local function knochen(p: Vector3, y: Vector3, z: Vector3): CFrame -- Teil von p entlang y, Vorderseite etwa z
		local x = y:Cross(z)
		x = if x.Magnitude > 0.01 then x.Unit else V(1, 0, 0)
		return CFrame.fromMatrix(p, x, y.Unit)
	end
	local function zeichneTitan(t: number)
		local ty = stand(t)
		local _, neig = kurve(t, NEIGUNG)
		local atem = math.sin(t * 2.2)
		local oben_ = t > STEIGT - 0.05
		local wurzel = C(0, ty, -138) * C(0, -7, 0) * grad(neig, 0, 0) * C(0, 7, 0)
		local rumpf = wurzel * C(0, 0.5 * atem, 0)
		for _, f in titan.rumpf do
			f(if oben_ then basis * rumpf else WEG, eins(1), if oben_ then 0 else 1)
		end
		local wach = rampe(t, TITAN + 0.14, TITAN + 0.30)
		local hitze = 0.5 + 0.2 * math.sin(t * 6) + kraft(t, { TITAN + 0.2, SCHLAG1, SCHLAG2, WURF, ZU }, 2)
		titan.ofen(if oben_ then basis * rumpf else WEG, eins(1), if oben_ then 0 else 1, nil, RGB(200, 60, 16):Lerp(RGB(255, 200, 90), math.min(hitze * 0.6, 1)))
		titan.brust(if oben_ then basis * rumpf else WEG, eins(1), if oben_ then 0 else 1, nil, BLAU_L)
		ofenschein(basis * (rumpf * V(0, 13, 32)), 60, if oben_ then 0.55 else 1, 0)
		-- Kopf: schaut dem Schmied nach
		local ziel = schmied(t) + V(0, 4, 0)
		if t < 7.0 then
			ziel = V(0, HOEHE, FERN)
		elseif t > LOESCH and t < FAUST then
			ziel = V(-4, HOEHE + 2, -58)
		end
		local kopfort = rumpf * V(0, 86, 12)
		if not mitBuehne then -- in der eigenen Map wächst der Helm erst mit dem Amboss aus dem Boden
			kopfort -= V(0, 70 * (1 - weich(rampe(t, AMBOSS, TITAN - 0.2))), 0)
		end
		local d = (ziel - kopfort)
		local hoch = math.deg(math.atan2(d.Y, math.max(d.Z, 14)))
		local seit = math.deg(math.atan2(d.X, math.max(d.Z, 14)))
		local folgt = rampe(t, STEIGT + 0.3, STEIGT + 0.7)
		local kopfcf = C(kopfort) * grad(math.clamp(-hoch, -44, 24) * folgt * 0.8, math.clamp(seit, -30, 30) * folgt * 0.8, 1.5 * math.sin(t * 1.7) * folgt)
		local kopfw = basis * kopfcf
		for i, f in titan.kopf do
			f(kopfw * (if i == 3 then C(0, -0.4 * math.abs(math.sin(t * 5)) * wach, 0) else CFrame.identity), eins(1), 0)
		end
		local zwinker = if t > ZWERGE + 0.4 and t < ZWERGE + 0.52 then 0.1 else 1
		titan.auge(kopfw, V(1, math.max(wach * zwinker, 0.06), 1), 0, nil, RGB(24, 40, 52):Lerp(BLAU_L, wach))
		titan.helm(kopfw, eins(1), 0, nil, RGB(24, 40, 52):Lerp(BLAU_L, wach))
		titan.bartglut(kopfw, eins(1), 0, nil, RGB(90, 24, 16):Lerp(RGB(255, 150, 50), math.min(wach * (0.65 + 0.35 * hitze), 1)))
		for i, f in titanblick do
			f(kopfw * V(if i == 1 then 6.7 else -6.7, 0.8, 15), 13 + 12 * kraft(t, { TITAN + 0.2, SCHLAG1, SCHLAG2 }, 3), if wach > 0.2 then 0.45 else 1, 0)
		end
		-- Hammer
		local griff, w = kurve(t, HAMMERWEG)
		griff += V(0, ty, 0)
		local hy = V(0, math.sin(math.rad(w)), math.cos(math.rad(w)))
		local hx = V(0, -math.cos(math.rad(w)), math.sin(math.rad(w)))
		local hcf = CFrame.fromMatrix(griff, hx, hy)
		for _, f in titan.hammer do
			f(if oben_ then basis * hcf else WEG, eins(15), if oben_ then 0 else 1)
		end
		titan.hrune(if oben_ then basis * hcf else WEG, eins(15), if oben_ then 0 else 1, nil, BLAU_L:Lerp(GLUT_L, math.clamp(kraft(t, { SCHLAG1, SCHLAG2 }, 1.5), 0, 1)))
		-- Arme: Schulter, Ellbogen, Hand
		for i = 1, 2 do
			local q = if i == 1 then -1 else 1 -- 1 = seine Rechte (−X)
			local schulter = rumpf * V(42 * q, 57, 2)
			local amHammer = i == 1 or t < HANDAUF - 0.05
			local punkt: Vector3
			local handcf: CFrame? = nil
			local offen = false
			if amHammer then
				punkt = griff + hy * (if i == 1 then 0 else -13)
				if i == 2 then -- greift erst zum Ausholen zu und lässt danach los
					local zu = weich(rampe(t, 5.35, 5.62)) * (1 - weich(rampe(t, SCHLAG2 + 0.2, SCHLAG2 + 0.4)))
					punkt = V(60, 34 + ty, -104):Lerp(punkt, zu)
				end
			else
				punkt = kurve(t, HANDWEG)
				offen = t < 12.2 or (t > ZWERGE + 0.1 and t < FAUST - 0.1)
				if offen then
					local flach = buckel(t, HANDAUF, WURF + 0.5, 0.18)
					handcf = CFrame.fromMatrix(punkt, V(-1, 0, 0), V(0, 0, 1)):Lerp(CFrame.fromMatrix(punkt, V(0, 0, 1), V(0.2, 1, 0).Unit), 1 - flach)
				elseif t >= FAUST - 0.1 and t < SCHLUSS - 0.5 then
					handcf = CFrame.fromMatrix(punkt, V(1, 0, 0), V(0, 0, 1))
				elseif t >= SCHLUSS - 0.5 then
					handcf = CFrame.fromMatrix(punkt, V(1, 0, 0), V(0, 1, 0)) * grad(0, 0, 8 * math.sin(t * 9))
				end
			end
			local handgelenk = if handcf then punkt else punkt + (schulter - punkt).Unit * 6
			local r = handgelenk - schulter
			local l = math.min(r.Magnitude, 69)
			local dir = r.Unit
			local a = (36 * 36 - 34 * 34 + l * l) / (2 * l)
			local hh = math.sqrt(math.max(36 * 36 - a * a, 0))
			local pol = V(q, -0.55, 0.1)
			pol = (pol - dir * pol:Dot(dir)).Unit
			local ellbogen = schulter + dir * a + pol * hh
			local gelenk = schulter + dir * l
			local vorn = V(0, 0.2, 1)
			titan.ober[i](if oben_ then basis * knochen(schulter, ellbogen - schulter, vorn) else WEG, eins(1), if oben_ then 0 else 1)
			local ucf = knochen(ellbogen, gelenk - ellbogen, vorn)
			titan.unter[i](if oben_ then basis * ucf else WEG, eins(1), if oben_ then 0 else 1)
			titan.reif[i](if oben_ then basis * ucf else WEG, eins(1), if oben_ then 0 else 1)
			local fcf: CFrame
			if handcf then
				fcf = handcf - handcf.Position + gelenk
			else
				local y = (punkt - ellbogen)
				local achse_ = if amHammer then hy else V(1, 0, 0)
				y = (y - achse_ * y:Dot(achse_)).Unit
				local rot = CFrame.fromMatrix(V(0, 0, 0), achse_ * -q, y)
				fcf = rot + ((if amHammer and (gelenk - punkt).Magnitude < 9 then punkt else gelenk) - rot * V(0, 5.4, 2.6))
			end
			titan.faust[i](if oben_ and not (offen and i == 2) then basis * fcf else WEG, eins(28), if oben_ and not (offen and i == 2) then 0 else 1)
			if i == 2 then
				titan.pranke(if oben_ and offen then basis * fcf else WEG, eins(30), if oben_ and offen then 0 else 1)
			end
		end
		-- Löscheimer
		local ej = t > 12.15 and t < ZWERGE + 0.3
		local kipp = weich(rampe(t, LOESCH - 0.05, LOESCH + 0.16)) * (1 - weich(rampe(t, ZWERGE - 0.15, ZWERGE + 0.1)))
		local hand = kurve(t, HANDWEG)
		local ecf = C(hand + V(0, -3, 3)) * grad(84 * kipp, 0, 0) * C(0, -16.5 * (1 - 0.35 * kipp), 0)
		for _, f in eimer do
			f(if ej then basis * ecf else WEG, eins(11), if ej then 0 else 1)
		end
		local gx = rampe(t, LOESCH + 0.04, LOESCH + 0.22)
		local gj = gx > 0.01 and t < LOESCH + 0.72
		fliesse("wasser_t", t * 2.2)
		guss(if gj then basis * C(-5, 58 - 26 * rampe(t, LOESCH + 0.5, LOESCH + 0.72), -86) else WEG, V(20, 17 * gx, 17 * math.min(gx * 1.4, 1)), if gj then 0.06 else 1)
	end

	local function zeichneSchmied(t: number, kopfCf: CFrame, hand: Vector3, pin: CFrame)
		for _, f in tracht do
			f(kopfCf, eins(1), 0)
		end
		local s = hammergroesse(t)
		local cf = C(hand) * basis.Rotation * pin
		if t > SCHLUSS + 0.1 then -- steht auf dem Kopf, der Schmied stützt sich auf
			local x = weich(rampe(t, SCHLUSS + 0.12, SCHLUSS + 0.28))
			local steh = basis * C(PX - 1.3, HOEHE + 3.62, -57.7) * grad(180, 90, 0)
			cf = cf:Lerp(steh, x)
		end
		-- am Riesenstiel hängt der Schmied außen dran, sonst steckt er darin
		cf += basis:VectorToWorldSpace(V(0, 0, -1):Lerp(V(0, -1, 0), weich(rampe(t, STURZ, STURZ + 0.24))) * 3.3 * (s - 1) / 15)
		for _, f in hammer do
			f(cf, eins(s), 0)
		end
		local gross = weich(rampe(t, WACHS, WACHS + 0.3)) * (1 - weich(rampe(t, 12.0, 12.4)))
		hrune(cf, eins(s), 0, nil, BLAU_L:Lerp(GLUT_L, 0.85 * gross))
		local schub = rampe(t, STURZ + 0.22, STURZ + 0.4) * (if t < ZU + 0.05 then 1 else 0)
		local fl = 1 + 0.12 * math.sin(t * 90)
		hfeuer(if schub > 0.02 then cf * grad(0, 180, 0) else WEG, V(s * (0.4 + 1.1 * schub * fl), s * 1.05, s * 1.05), if schub > 0.02 then 0 else 1)
		hfeuer2(if schub > 0.02 then cf * grad(0, 180, 0) * C(0.4, 1.1 * s, 0) else WEG, V(s * (0.4 + 0.75 * schub * fl), s * 0.62, s * 0.62), if schub > 0.02 then 0 else 1)
		local kopf: Vector3 = cf * V(0, 2.95 * s, 0)
		local g = 0.2 + kraft(t, { GRIFF, 5.6, SCHLAG1, SCHLAG2, WACHS, WACHS + 0.3 }, 3) + 0.5 * buckel(t, 1.3, GRIFF, 0.2)
		hlicht(kopf, (3.4 + 3 * g) * s ^ 0.9, math.clamp(0.85 - 0.45 * g, 0.2, 1), 0, nil, BLAU_L:Lerp(GLUT_L, gross))
		hstrahl(kopf + (cam.CFrame.Position - kopf).Unit * 1.2 * s, 4.2 * g * s ^ 0.9, math.clamp(1.2 - 0.6 * g, 0.2, 1), t * 70)
		for i, q in schweif do
			local u = i / 22
			local ja = (t > WURF and t < WACHS - 0.1) or (t > STURZ + 0.25 and t < ZU)
			local tt = t - u * (if t > STURZ then 0.30 else 0.5)
			local o = schmied(math.max(tt, if t > STURZ then STURZ + 0.1 else WURF)) + (if t > STURZ then V(0, 22, -46) else V(0, 2, 0))
			local br = (if t > STURZ then 30 else 5) * (1 - 0.6 * u)
			q(basis * (o + V(math.sin(i * 2.4 + t * 9) * br * 0.24 * u, 0, math.cos(i * 2.4 + t * 9) * br * 0.24 * u)), br, if ja then 0.15 + 0.85 * u else 1, i * 40)
		end
	end

	local function zeichneZwerge(t: number)
		for i, z in zwerge do
			local x = (i - 3) * 4.8 - 3
			local kommt = weich(rampe(t, 11.95, 12.3))
			local da = t > 11.95
			local heiss = 1 - rampe(t, LOESCH + 0.30, LOESCH + 0.45)
			local wut = if t > ZWERGE + 0.35 then 1 else 0
			local huepf = math.abs(math.sin(t * 11 + i * 1.7)) * 0.32 * wut * (if i == 3 then 1.6 else (if t > FAUST then 0.4 else 0.8))
			local cf = basis * C(x, HOEHE + huepf, -63.5) * grad(0, 4 * math.sin(i * 5) + (if i == 3 then 14 * math.sin(t * 13) * wut else 0), (if i % 2 == 0 then 5 else -5) * math.sin(t * 9 + i) * wut)
			local s = eins(1.28) * V(1, mix(0.4, 1, kommt), 1)
			local kalt = da and heiss < 0.5
			for _, f in { z.leib, z.muetze, z.krone } do
				f(if kalt then cf else WEG, s, if kalt then 0 else 1)
			end
			local blinz = (t + i * 0.37) % 0.9 < 0.08
			z.auge(if kalt and wut > 0 then cf else WEG, s * V(1, if blinz then 0.98 else 1, 1), if kalt and wut > 0 and not blinz then 0 else 1)
			local farbe = RGB(255, 90, 24):Lerp(RGB(255, 226, 130), 0.5 + 0.4 * math.sin(t * 8 + i))
			local glueht = da and not kalt
			z.glut(if glueht then cf else WEG, s, if glueht then 0 else 1, nil, farbe)
			z.glut2(if glueht then cf else WEG, s, if glueht then 0 else 1, nil, RGB(255, 236, 160))
			z.schein(cf * V(0, 2.4, 0), 12, if glueht then 0.35 else 1, 0)
			local b = ZWERGE + 0.12 + 0.09 * i
			local e = rampe(t, b, b + 0.24)
			z.blitz(cf * V(0.5, 3.4, 0.9), 3.4 * math.sin(e * math.pi) + 0.06, if e > 0 and e < 1 then 0.05 else 1, 60 * e)
		end
	end

	local function zeichneFunken(t: number)
		local mitte = V(0, HOEHE + 1.5, FERN)
		for i, f in kraenze do
			local z = ({ SCHLAG1, SCHLAG1 + 0.05, SCHLAG2, SCHLAG2 + 0.05, ZU, ZU + 0.07 })[i]
			local R = ({ 58, 40, 66, 46, 170, 120 })[i]
			local d = if i > 4 then 0.95 else 0.42
			local x = rampe(t, z, z + d)
			local ja = x > 0 and x < 1
			f(if ja then basis * C(mitte) * grad(0, i * 47, 0) else WEG, V(1, 0.8, 1) * (R * raus(x) + 1), if ja then x ^ 2.2 else 1)
		end
		local a, m, R, H, D = GRIFF, V(0, 0.6, -3.4), 9, 8, 0.7
		for _, e in { { SCHLAG1, mitte, 62, 40, 0.95 }, { SCHLAG2, mitte, 70, 46, 1.1 }, { ZU, mitte, 130, 100, 2.2 }, { FAUST + 0.40, V(PX - 0.8, 27, -62.4), 11, 8, 0.7 } } :: { { any } } do
			if t >= e[1] then
				a, m, R, H, D = e[1], e[2], e[3], e[4], e[5]
			end
		end
		for _, q in funken do
			local x = rampe(t, a, a + D * q.d)
			local ja = x > 0.004 and x < 1
			local function ort(u: number): Vector3
				local r = R * q.v * raus(u)
				return m + V(math.sin(q.a) * r, math.max(H * (q.h * 2.6 * u * (1 - u) * 2 - 0.7 * u * u), -m.Y + 0.4), math.cos(q.a) * r)
			end
			local p0 = ort(x)
			local v = ort(math.min(x + 0.02, 1)) - p0
			local g = q.s * R ^ 0.72 * 0.05
			q.f(if ja then basis * CFrame.lookAt(p0, p0 + (if v.Magnitude > 0.001 then v else V(0.3, 1, 0.2))) else WEG, V(g * 3.2, g * 3.2, g * (2.2 + 3 * (1 - x))), if ja then rampe(x, 0.75, 1) else 1)
		end
		for _, q in brocken do
			local b, bm, br, bd = AMBOSS, V(0, 0, FERN), 40, 1.1
			if t >= TITAN + 0.1 then
				b, bm, br, bd = TITAN + 0.1, V(0, 28, -118), 16, 0.8
			end
			if t >= STEIGT then
				b, bm, br, bd = STEIGT, V(0, TIEF, -124), 66, 1.3
			end
			if t >= ZU then
				b, bm, br, bd = ZU, V(0, 4, FERN), 88, 1.6
			end
			local x = rampe(t, b, b + bd * (0.7 + 0.3 * q.v))
			local ja = x > 0 and x < 1
			local klein = if b > TITAN and b < STEIGT then 0.4 else 1
			local y = bm.Y + (if klein < 1 then -44 * x * x else q.h * 4 * x * (1 - x) * (br / 50) - 9 * x)
			q.f(if ja then basis * C(bm.X + math.sin(q.a) * br * q.v * (if klein < 1 then 1 else raus(x)), y, bm.Z + math.cos(q.a) * br * q.v * (if klein < 1 then 0.4 else raus(x))) * grad(q.d * x, q.d * x * 0.6, 0) else WEG, eins(q.s * klein), if ja then 0 else 1)
		end
		for i, q in qualm do
			local b, bm, br, bh, bd, f = GRIFF, V(0, 0.6, -3), 9, 2, 0.8, RGB(150, 124, 130)
			for _, e in { { AMBOSS, V(0, 1, FERN), 46, 10, 1.3, RGB(150, 118, 118) }, { STEIGT, V(0, TIEF, -118), 74, 30, 1.5, RGB(196, 120, 90) }, { ZU, V(0, 8, FERN), 100, 26, 1.5, RGB(224, 150, 100) }, { LOESCH + 0.18, V(-3, HOEHE + 1, -62), 34, 22, 1.35, RGB(244, 250, 255) } } :: { { any } } do
				if t >= e[1] then
					b, bm, br, bh, bd, f = e[1], e[2], e[3], e[4], e[5], e[6]
				end
			end
			local x = rampe(t, b, b + bd * (0.65 + 0.35 * q.v))
			local ja = x > 0 and x < 1
			local dampf = b == LOESCH + 0.18
			local w = raus(x) * br * q.v
			q.f(basis * (bm + V(math.sin(q.a) * w, 1 + bh * x * (0.5 + 0.5 * q.v), math.cos(q.a) * w)), q.g * (br / 80 + 0.08) * (0.5 + raus(x)) * (if dampf then 2.1 else 1), if ja then (if dampf then 0.12 + 0.88 * x ^ 2 else 0.4 + 0.6 * x) else 1, 40 * i + 50 * x, nil, f)
		end
		-- Lavafontänen: rund um die Plattform, oben aus dem Krater
		local aus = t > OBEN - 0.35 and t < 11.02
		for i, q in fontaenen do
			local fl = 1 + 0.14 * math.sin(t * 17 + q.p) + 0.08 * math.sin(t * 37 + q.p)
			local cf, br, ho = CFrame.identity, 0, 0
			if aus then
				local k = weich(rampe(t, OBEN - 0.3, OBEN + 0.15)) * (1 - 0.58 * weich(rampe(t, WACHS - 0.22, WACHS)))
				local r = if i <= 3 then 12 else 34
				cf = C(math.sin(q.a * 3) * r, 196, -70 + math.cos(q.a * 3) * r)
				br, ho = (if i <= 3 then 58 else 32) * q.g, (if i <= 3 then 118 else 60) * k * q.g * fl
			else
				local k = kraft(t, { AMBOSS + 0.05, LAVA + 0.1, STEIGT + 0.1, SCHLAG1 + 0.03, SCHLAG2 + 0.03, ZU + 0.05 }, 2.4)
				local xx = math.sin(q.a) * 94
				local zz = -38 - math.cos(q.a) * 94
				cf = C(xx, TIEF - 2, zz)
				br, ho = 11 * q.g * math.min(k * 2, 1), (8 + 26 * k) * q.g * fl * math.min(k * 3, 1)
			end
			local ja = ho > 0.8 and br > 0.4
			local bildnr = math.floor(t * 14 + q.p * 7) % 6 + 1
			for j, f in q.f do
				f(basis * (cf * V(0, ho * 0.62, 0)), br * 1.7, if ja and j == bildnr then 0 else 1, 0, ho * 1.4)
			end
		end
		for _, q in bomben do
			local e = t - OBEN + 0.3 - q.d * 0.8
			local x = e / 1.5
			local ja = x > 0 and x < 1 and aus
			local o = V(math.sin(q.a) * q.v * x, 222 + q.h * 3.4 * x * (1 - x) - 60 * x * x, -70 + math.cos(q.a) * q.v * x)
			q.f(if ja then basis * C(o) * grad(500 * x, 300 * x, 0) else WEG, eins(q.s), if ja then 0 else 1)
			q.l(basis * o, q.s * 6, if ja then 0.35 else 1, 0)
		end
		for i, f in ringe do
			local z = ({ GRIFF, AMBOSS, SCHLAG1, SCHLAG2, ZU, ZU + 0.10 })[i]
			local x = rampe(t, z, z + (if i > 4 then 1.0 else 0.6))
			local ja = x > 0 and x < 1
			f(basis * C(0, if i == 3 or i == 4 or i == 6 then HOEHE + 0.4 else 0.4, if i == 1 then -3.4 else FERN), ({ 24, 120, 90, 100, 250, 190 })[i] * raus(x) + 2, if ja then 0.05 + 0.95 * x else 1)
		end
		local k, bo, bg = 0, mitte, 0
		for _, e in { { GRIFF, V(0, 0.8, -3.4), 16 }, { SCHLAG1, mitte, 78 }, { SCHLAG2, mitte, 78 }, { ZU, mitte, 230 }, { FAUST + 0.40, V(PX - 0.8, 27, -62.4), 18 } } :: { { any } } do
			if t >= e[1] then
				k, bo, bg = math.exp(-(t - e[1]) * (if e[1] == ZU then 6 else 8)), e[2], e[3]
			end
		end
		local p: Vector3 = basis * bo
		p += (cam.CFrame.Position - p).Unit * math.min(bg * 0.3, 14)
		blitzlicht(p, bg * (0.7 + 0.5 * (1 - k)), if k > 0.04 then 1 - 0.95 * k else 1, 0)
		blitzstern(p, bg * (0.9 + 0.5 * (1 - k)), if k > 0.04 then 1 - 0.95 * k else 1, t * 30)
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
			local hoehe = s.Y
			local x1 = (zahl - 3) * 5.0
			local breit, hoch, glut = 1, 1, 0
			local da = t < ZU
			local yo = HOEHE + hoehe
			if t < AMBOSS then
				local bebt = rampe(t, GRIFF + 0.6, AMBOSS)
				cf = welt * C(0, math.abs(math.sin(t * 31 + n)) * 0.35 * bebt, 0) * s * grad(0, 0, 3 * math.sin(t * 40 + n) * bebt)
			elseif t < 3.72 then
				local x = rampe(t, AMBOSS, 3.72)
				local y = mix(hoehe, yo, math.min(x * 1.6, 1)) + (20 + 3 * math.sin(n * 2)) * 4 * x * (1 - x)
				cf = welt * C(mix(s.X, x1, x), y, mix(s.Z, FERN, x)) * s.Rotation * grad(360 * x * (if n % 2 == 0 then 1 else -1), 0, 30 * math.sin(x * math.pi))
			else
				local angst = rampe(t, TITAN, TITAN + 0.3)
				local dreh = 180 * weich(rampe(t, STEIGT + 0.1 + 0.04 * zahl, STEIGT + 0.34 + 0.04 * zahl)) -- sie drehen sich zum Titanen um
				if t >= SCHLAG1 then
					local e = t - SCHLAG1
					local w = 1 - 0.25 * math.exp(-e * 5) * math.cos(e * 26)
					breit, hoch, glut = 1.22 * w, 0.30 / w, 1
				end
				if t >= SCHLAG2 then
					local e = t - SCHLAG2
					local w = 1 - 0.25 * math.exp(-e * 5) * math.cos(e * 26)
					breit, hoch, glut = 0.80 * w, 0.42 / w, 1.6
				end
				local huepf = 0.5 * math.abs(math.sin(t * 17 + n * 1.3)) * angst * (if glut > 0 then 0.4 else 1) + 5 * math.max(math.sin(math.pi * rampe(t, SCHLAG1, SCHLAG1 + 0.34)), 0) * 0.5 + 3 * math.max(math.sin(math.pi * rampe(t, SCHLAG2, SCHLAG2 + 0.34)), 0)
				cf = welt * C(x1 * (if glut > 1 then 0.92 else 1), HOEHE + huepf, FERN) * grad(0, dreh, 4 * math.sin(t * 37 + n) * angst * (if glut > 0 then 0 else 1)) * C(0, hoehe * hoch, 0) * s.Rotation
			end
			for _, q in k.teile do
				local kopie: BasePart, orig: BasePart, rel: CFrame = q[2], q[1], q[3]
				kopie.Transparency = if da then orig.Transparency else 1
				if da then
					local g: Vector3 = orig.Size
					if glut > 0 then
						local ax, ay, az = math.abs(rel.RightVector.Y), math.abs(rel.UpVector.Y), math.abs(rel.LookVector.Y)
						g *= V(if ax > ay and ax > az then hoch else breit, if ay >= ax and ay > az then hoch else breit, if az >= ax and az >= ay then hoch else breit)
						kopie.Material = Enum.Material.Neon
						kopie.Color = RGB(255, 120, 30):Lerp(RGB(255, 224, 130), math.clamp(glut - 1 + 0.40 + 0.25 * math.sin(t * 8 + n), 0, 1)):Lerp(orig.Color, 0.10)
					end
					kopie.Size = V(math.max(g.X, 0.05), math.max(g.Y, 0.05), math.max(g.Z, 0.05))
					local p = rel.Position
					kopie.CFrame = cf * CFrame.new(p.X * breit, p.Y * hoch, p.Z * breit) * rel.Rotation
				end
			end
			k.schatten(if t < AMBOSS then welt * C(s.X, 0.3, s.Z) else welt * C(x1, HOEHE + 0.15, FERN), 5, if t > GRIFF and (t < AMBOSS or (t > 3.6 and t < SCHLAG1)) then 0.5 else 1)
		end
	end

	local function zeichne(t: number)
		local ort = schmied(t)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local mit: Vector3? = if (t >= HANDAUF and t < 7.80) or (t >= 8.34 and t < OBEN) or (t >= WACHS - 0.05 and t < 11.0) then ort else nil
			local lage, fov = kamera(t, hochkant, mit)
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < GRIFF)
		end
		posiere(gelenke, t, ort)
		local wurzel = char:FindFirstChild("HumanoidRootPart") :: BasePart
		local rechts = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or wurzel) :: BasePart
		local kopfT = (char:FindFirstChild("Head") or wurzel) :: BasePart
		local pin = posiere({}, t, V(0, 0, 0))
		zeichneWelt(t, cam.CFrame.Position)
		zeichneAmboss(t)
		zeichneTitan(t)
		zeichneSchmied(t, kopfT.CFrame, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0), pin)
		zeichneZwerge(t)
		zeichneFunken(t)
		zeichnePuppen(t)
		schatten(basis * C(ort.X, (if t > 12.4 then HOEHE else 0) + 0.2, ort.Z), 6, if t < SPRUNG or t > 12.55 then 0.45 else 1)

		if eigene and cc then
			if mitBuehne then
				local k = kraft(t, { GRIFF, LAVA + 0.1, SCHLAG1, SCHLAG2, ZU }, 3)
				local feuer = weich(rampe(t, LAVA, LAVA + 0.3))
				local draussen = basis:PointToObjectSpace(cam.CFrame.Position).Y > 190
				Lighting.Brightness = if draussen then 2.0 else 1.25 + 0.35 * feuer + 0.8 * math.min(k, 1)
				Lighting.Ambient = if draussen then RGB(120, 92, 120) else RGB(112, 78, 86):Lerp(RGB(158, 98, 82), feuer)
				Lighting.OutdoorAmbient = Lighting.Ambient
				Lighting.ColorShift_Top = RGB(40, 18, 0)
				if draussen then
					Lighting.FogStart, Lighting.FogEnd = 0, 100000
				else
					Lighting.FogColor = RGB(58, 16, 22):Lerp(RGB(120, 40, 22), feuer)
					local hinauf = weich(rampe(t, WURF - 0.1, WURF + 0.2)) * (if t < 9 then 1 else 0)
					Lighting.FogStart, Lighting.FogEnd = 60 + 500 * hinauf, 560 + 1500 * hinauf
				end
			end
			local hell, kontrast, satt = 0, 0.16, 0.16
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { GRIFF, 0.10, 7 }, { AMBOSS, 0.08, 5 }, { TITAN + 0.16, 0.10, 6 }, { SCHLAG1, 0.16, 6 }, { SCHLAG2, 0.18, 6 }, { OBEN, 0.12, 5 }, { WACHS, 0.16, 5 }, { ZU, 0.30, 3.2 }, { FAUST + 0.40, 0.10, 7 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, b in { { GRIFF, RGB(150, 240, 255) }, { SCHLAG1, RGB(255, 200, 120) }, { SCHLAG2, RGB(255, 200, 120) }, { WACHS + 0.02, RGB(255, 210, 190) }, { ZU, RGB(255, 226, 160) } } :: { { any } } do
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
	local name = "Vulkanhammer" .. tostring(start)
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
			warn("Vulkanhammer:", fehler)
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
		warn("Vulkanhammer konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L3) und Knopf auf dem Handy
ContextActionService:BindAction("Vulkanhammer", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE)
ContextActionService:SetTitle("Vulkanhammer", "Hammer")
