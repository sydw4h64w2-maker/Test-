--!strict
-- Totengericht (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(14, 10, 26) -- Kontur
local GLUTROT = RGB(255, 190, 90) -- Kontur, wenn etwas glüht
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
	saeule = 0.10, sphinx = 0.05, obelisk = 0.06, feuerschale = 0.05, nemes = 0.022, stirnreif = 0.012, zepter = 0.016, skarabaeus = 0.05,
	a_kopf = 0.022, a_kiefer = 0.022, a_tuch = 0.022, a_rumpf = 0.026, a_oberarm = 0.024, a_unterarm = 0.024, a_reif = 0.016, a_spange = 0.016, a_faust = 0.02, a_pranke = 0.02, a_krallen = 0.012, a_gold = 0.008, a_kragen = 0.016, a_schurz = 0.022, a_guertel = 0.016,
	balken = 0.014, schale = 0.022, kette = 0.006, feder = 0.010, sarkophag = 0.035, sarggold = 0.016, abakus = 0.05, pyramide1 = 0.008, pyramide2 = 0.008, pyramide3 = 0.008, pyramide4 = 0.008,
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
			p.Reflectance = if textur == "gold" then 0.20 elseif textur == "obsidian" then 0.13 elseif textur == "skarab" then 0.18 elseif textur == "sarg_t" then 0.12 elseif textur == "kragen_t" then 0.12 else 0 -- Metall spiegelt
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
local KAEFER, ANUBIS, BLICK = 2.05, 3.10, 4.50 -- Skarabäen, Anubis steigt aus dem Sand, seine Augen gehen an
local SCHALE, FEDER, URTEIL = 5.10, 5.95, 7.05 -- die Waage hebt die Gegner, die Feder schwebt herab, schuldig
local RUF, FLUG, AUGE = 7.80, 8.35, 9.98 -- Zepter hoch, die Pyramide hebt ab, das Auge des Horus
local LADEN, STRAHL = 10.40, 11.35
local SARG, STAUB, MORGEN = 13.45, 15.45, 16.05 -- goldene Särge, sie zerfallen, die Sonne geht auf
local FERN = -CFG.ENTFERNUNG
local HP = 1.27 -- Höhe der Pyramide bei halber Kante 1

local TUERKIS, GOLD, GLUT, WARM = RGB(70, 255, 224), RGB(255, 206, 96), RGB(255, 120, 40), RGB(255, 226, 170)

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
-- pin hält hier die Neigung des Zepters (x vor/zurück, z zur Seite)
local WARTEN = pose({ root = { 0, 6, 0 }, ra = { 42, 0, 14 }, la = { -6, 0, -10 }, rb = { 2, 0, 5 }, lb = { -4, 0, -8 }, kopf = { 6, -4, 0 }, pin = { 0, 0, -4 } })
local HEBEN = pose({ root = { 6, 10, 0 }, ra = { 88, 0, 16 }, la = { 10, 0, -24 }, rb = { 8, 0, 8 }, lb = { -10, 0, -10 }, kopf = { 12, -8, 0 }, pin = { -6, 0, -4 } })
local STOSS = pose({ root = { -8, 4, 0 }, ra = { 40, 0, 14 }, la = { -20, 0, -34 }, rb = { 14, 0, 10 }, lb = { -14, 0, -12 }, kopf = { -10, -2, 0 }, tief = { 0.22 }, pin = { 0, 0, -3 } })
local BESCHWOEREN = pose({ root = { 6, -4, 0 }, ra = { 56, 0, 18 }, la = { 150, 0, -30 }, rb = { 8, 0, 10 }, lb = { -10, 0, -10 }, kopf = { 20, 4, 0 }, pin = { 0, 0, -5 } })
local SCHAUEN = pose({ root = { 2, 0, 0 }, ra = { 46, 0, 16 }, la = { 4, 0, -14 }, rb = { 4, 0, 8 }, lb = { -6, 0, -8 }, kopf = { 18, 0, 0 }, pin = { 0, 0, -4 } })
local RICHTEN = pose({ root = { 0, -18, 0 }, ra = { 46, 0, 16 }, la = { 92, 0, -10 }, rb = { 6, 0, 8 }, lb = { -8, 0, -10 }, kopf = { 12, 14, 0 }, pin = { 0, 0, -4 } })
local HOCH = pose({ root = { 10, -6, 0 }, ra = { 172, 0, 10 }, la = { 40, 0, -50 }, rb = { 12, 0, 12 }, lb = { -14, 0, -12 }, kopf = { 26, 4, 0 }, pin = { -4, 0, -6 } })
local LENKEN = pose({ root = { 12, 0, 0 }, ra = { 164, 0, 26 }, la = { 160, 0, -34 }, rb = { 10, 0, 14 }, lb = { -10, 0, -14 }, kopf = { 30, 0, 0 }, pin = { -10, 0, -18 } })
local AUSHOLEN = pose({ root = { 16, 14, 0 }, ra = { 186, 0, 14 }, la = { 120, 0, -30 }, rb = { 14, 0, 12 }, lb = { -18, 0, -12 }, kopf = { 20, -10, 0 }, tief = { 0.1 }, pin = { 30, 0, -6 } })
local NIEDER = pose({ root = { -22, -10, 0 }, ra = { 84, 0, 6 }, la = { -30, 0, -40 }, rb = { 40, 0, 10 }, lb = { -30, 0, -10 }, kopf = { 6, 8, 0 }, tief = { 0.4 }, pin = { -72, 0, 0 } })
local TIPPEN = pose({ root = { 0, 4, 0 }, ra = { 66, 0, 14 }, la = { -6, 0, -12 }, rb = { 2, 0, 6 }, lb = { -4, 0, -8 }, kopf = { 0, -2, 0 }, pin = { -4, 0, -4 } })
local TIPP = pose({ root = { -3, 4, 0 }, ra = { 40, 0, 14 }, la = { -6, 0, -12 }, rb = { 4, 0, 6 }, lb = { -5, 0, -8 }, kopf = { -4, -2, 0 }, tief = { 0.05 }, pin = { 0, 0, -3 } })
local HAND = pose({ root = { 2, -8, 0 }, ra = { 42, 0, 16 }, la = { 66, 0, -26 }, rb = { 3, 0, 7 }, lb = { -5, 0, -8 }, kopf = { -6, 12, 0 }, pin = { 0, 0, -4 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.35, WARTEN }, { 1.70, HEBEN }, { GRIFF - 0.08, HEBEN }, { GRIFF, STOSS }, { 2.10, STOSS }, { 2.45, BESCHWOEREN }, { ANUBIS, BESCHWOEREN }, { 3.6, SCHAUEN }, { FEDER, SCHAUEN }, { FEDER + 0.4, RICHTEN }, { RUF - 0.12, RICHTEN },
	{ RUF + 0.14, HOCH }, { FLUG + 0.2, HOCH }, { FLUG + 0.7, LENKEN }, { STRAHL, LENKEN }, { ZU - 0.42, AUSHOLEN }, { ZU - 0.12, AUSHOLEN }, { ZU, NIEDER }, { 13.1, NIEDER }, { SARG + 0.2, SCHAUEN }, { STAUB - 0.40, SCHAUEN }, { STAUB - 0.14, TIPPEN }, { STAUB - 0.05, TIPPEN }, { STAUB, TIPP },
	{ 16.2, TIPP }, { 16.7, SCHAUEN }, { 17.1, SCHAUEN }, { 17.45, HAND }, { 99, HAND },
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
	{ 0, 1.12, V(-9, 25, 42), V(-5, 6.5, 13), V(0, 22, -120), V(0, 12, -80), 66, 72, { 1.0, 1 } },
	{ 1.12, 2.02, V(3.6, 2.0, -9.4), V(2.4, 2.9, -8.0), V(0.4, 4.4, 0), V(0.4, 4.0, 0), 58, 52, { 1.3, 0.8 } },
	{ 2.02, ANUBIS - 0.05, V(-7.5, 1.4, -9), V(-5.5, 7, -17), V(0, 5, 0), V(0, 17, -2), 66, 80, { 1.15, 0.8 } },
	{ ANUBIS - 0.05, BLICK - 0.05, V(6, 4.2, 13), V(3, 5.6, 9), V(0, 10, -96), V(0, 36, -96), 62, 56, { 1.0, 0.9 } },
	{ BLICK - 0.05, SCHALE, V(13, 60, -56), V(7, 57, -62), V(0, 59, -92), V(0, 58, -92), 58, 52, { 1.25, 1 } },
	{ SCHALE, FEDER, V(-9, 6, -29), V(-29, 43, -44), V(-3, 6, -66), V(-17, 33, -77), 74, 68, { 1.0, 1 } },
	{ FEDER, 6.92, V(38, 54, -38), V(33, 38, -40), V(17, 56, -76), V(14, 36, -76), 66, 62, { 1.2, 0.9 } },
	{ 6.92, RUF - 0.08, V(2, 16, -10), V(-2, 22, -14), V(0, 40, -82), V(0, 34, -82), 76, 80, { 1.1, 1 } },
	{ RUF - 0.08, FLUG, V(-3.4, 1.0, -8.4), V(-2.4, 0.7, -9.8), V(0.4, 5.4, 0), V(0.6, 7.6, 0), 66, 70, { 1.2, 0.8 } },
	{ FLUG, AUGE, V(-3.5, 4.8, 19), V(2.5, 3.4, 23), V(0, 58, -240), V(0, 62, -80), 80, 86, { 1.0, 0.9 } },
	{ AUGE, LADEN, V(82, 56, 8), V(64, 60, 0), V(-20, 150, -430), V(-26, 158, -430), 78, 70, { 1.0, 0.9 } },
	{ LADEN, STRAHL, V(12.5, 2.2, -43), V(9.5, 1.8, -47), V(0, 40, -62), V(0, 58, -62), 82, 88, { 1.0, 1 } },
	{ STRAHL, ZU - 0.12, V(56, 44, -20), V(46, 50, -8), V(0, 44, -62), V(0, 46, -62), 78, 82, { 1.1, 1 } },
	{ ZU - 0.12, SARG + 0.05, V(-9, 9, 2), V(9, 20, 26), V(0, 34, -62), V(0, 36, -62), 80, 84, { 1.1, 1 } },
	{ SARG + 0.05, STAUB - 0.45, V(5, 11, -30), V(-4, 4.2, -39), V(0, 6, -62), V(0, 5.4, -62), 66, 62, { 0.85, 1 } },
	{ STAUB - 0.45, MORGEN + 0.1, V(-3.4, 5.4, 8.6), V(-2.6, 5.8, 7.2), V(0.4, 3.8, -40), V(0.4, 4.6, -40), 56, 58, { 1.1, 0.7 } },
	{ MORGEN + 0.1, 17.24, V(3, 3.4, 15), V(-1, 6.4, 19), V(-10, 30, -110), V(-12, 34, -110), 74, 70, { 1.05, 0.9 } },
	{ 17.24, 99, V(1.6, 3.4, -9.4), V(0.4, 4.3, -8.4), V(-0.3, 4.0, 0), V(-0.4, 4.2, 0), 56, 50, { 1.3, 0.8 } },
}
local STOESSE = { { GRIFF, 1.4, 6 }, { ANUBIS + 0.2, 1.6, 1.6 }, { ANUBIS + 0.75, 2.4, 4 }, { BLICK, 0.7, 6 }, { SCHALE, 1.0, 5 }, { 7.24, 1.8, 6 }, { 7.58, 2.6, 5 }, { RUF, 0.7, 5 }, { FLUG, 2.0, 1.5 }, { AUGE, 1.4, 4 }, { STRAHL, 2.2, 1.6 }, { ZU, 5.4, 2.8 }, { SARG + 0.1, 1.2, 4 }, { STAUB, 0.6, 6 } }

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
	local w = 0.5 * rampe(t, ANUBIS, ANUBIS + 0.3) * (1 - rampe(t, 4.2, 4.5)) + 0.45 * rampe(t, FLUG, FLUG + 0.4) * (1 - rampe(t, 9.4, 9.9)) + 0.6 * rampe(t, LADEN, ZU) * (if t < ZU then 1 else 0)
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
	{ GRIFF, KNALL_TON, 1.1, 1.2 }, { KAEFER, WUSCH_TON, 1.8, 1 }, { ANUBIS + 0.2, KNALL_TON, 0.5, 1.4 }, { ANUBIS + 0.75, KNALL_TON, 0.7, 1.4 }, { BLICK, KLICK_TON, 0.6, 1.4 }, { SCHALE, KNALL_TON, 1.3, 0.9 }, { FEDER, WUSCH_TON, 1.9, 0.7 }, { 7.24, KNALL_TON, 1.2, 1.2 }, { 7.58, KNALL_TON, 0.8, 1.5 },
	{ RUF, WUSCH_TON, 1, 1.2 }, { FLUG, KNALL_TON, 0.45, 1.6 }, { 9.0, WUSCH_TON, 0.5, 1.4 }, { AUGE, KNALL_TON, 0.9, 1 }, { STRAHL, KNALL_TON, 1.4, 1.4 }, { ZU, KNALL_TON, 0.4, 2 }, { SARG + 0.1, KNALL_TON, 1.5, 0.9 }, { STAUB, KLICK_TON, 0.8, 1.6 }, { STAUB + 0.1, WUSCH_TON, 0.8, 1.2 }, { 17.5, KLICK_TON, 1.6, 1 },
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
	meine.Name = "TotengerichtEffekte"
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
	-- Wüstennacht: Himmel, Dünen, Prozessionsstraße, Säulen, Sphinxe, Obelisken, Tempeltor
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local himmel: { Form } = {}
	local feuer: { { g: Sprite, k: Sprite, l: Sprite, b: (CFrame, number, number) -> (), ort: Vector3, s: number } } = {}
	local sterne: { { f: Sprite, ort: Vector3, p: number } } = {}
	local mond, mondhof, sonne, sonnenhof = sprite("mond", RGB(255, 244, 220), 1.3), sprite("schein", RGB(150, 190, 255), 1.1), sprite("sonne", RGB(255, 236, 180), 1.9), sprite("strahlen", RGB(255, 200, 120), 1.2)
	local wehen: { { f: Sprite, p: number, ort: Vector3 } } = {}
	if mitBuehne then
		himmel = { form("himmel", "himmel_t", nil, true), form("himmel", "himmel_m", nil, true) }
		table.insert(statisch, { f = form("sand", "sand_t", nil, true), cf = CFrame.identity })
		table.insert(statisch, { f = form("weg", "platten", nil, true), cf = C(0, 0.05, 0) })
		for i = 0, 6 do -- Säulenreihen links und rechts
			for s = -1, 1, 2 do
				local ort = C(s * (24 + 5 * i), -1, 20 - 30 * i)
				local k = 2.7 - (if i == 3 and s == 1 then 0.0 else 0)
				table.insert(statisch, { f = form("saeule", "glyphen"), cf = ort, s = eins(k) })
				table.insert(statisch, { f = form("abakus", "block"), cf = ort, s = eins(k) })
			end
		end
		for i, d in { { -17, -22, 90 }, { 17, -22, -90 }, { -30, -98, 62 }, { 30, -98, -62 } } do -- Sphinxe schauen auf den Weg
			local cf = C(d[1] * (if i < 3 then 1.0 else 1.6), 3.4, d[2]) * grad(0, d[3], 0)
			table.insert(statisch, { f = form("sphinx", "fels"), cf = cf, s = eins(5.2) })
			table.insert(statisch, { f = form("sockel", "glyphen"), cf = cf, s = eins(5.2) })
		end
		for s = -1, 1, 2 do
			table.insert(statisch, { f = form("obelisk", "obelisk_t"), cf = C(s * 78, -1, -150), s = V(6, 6, 6) })
			table.insert(statisch, { f = form("obeliskspitze", "gold"), cf = C(s * 78, -1, -150), s = V(6, 6, 6) })
			table.insert(statisch, { f = form("obelisk", "obelisk_t"), cf = C(s * 23, -1, 58), s = V(3, 3.4, 3) })
			table.insert(statisch, { f = form("obeliskspitze", "gold"), cf = C(s * 23, -1, 58), s = V(3, 3.4, 3) })
		end
		local tor = C(0, -1, 84) * grad(0, 180, 0)
		table.insert(statisch, { f = form("tor", "glyphen"), cf = tor, s = eins(15) })
		table.insert(statisch, { f = form("torgold", "gold"), cf = tor, s = eins(15) })
		for i = 0, 5 do
			for s = -1, 1, 2 do
				local ort = V(s * (if i == 0 then 13.5 else 17.5), 0, if i == 0 then 13 else 16 - 23 * i)
				local k = if i == 0 then 2.2 else 2.9
				table.insert(statisch, { f = form("feuerschale", "gold"), cf = C(ort), s = eins(k) })
				table.insert(feuer, { g = sprite("flamme", RGB(255, 120, 30), 1.7), k = sprite("glut", RGB(255, 236, 170), 2), l = sprite("schein", RGB(255, 140, 50), 1.1), b = bodenbild("schein", RGB(255, 140, 50), 1.1), ort = ort + V(0, 1.62 * k, 0), s = k })
			end
		end
		for i = 1, 34 do
			local a, h = zufall(-1.35, 1.35), zufall(0.22, 1.1)
			sterne[i] = { f = sprite("funkel", if i % 3 == 0 then RGB(255, 226, 190) else RGB(190, 220, 255), 1.6), ort = V(math.sin(a) * math.cos(h), math.sin(h), -math.cos(a) * math.cos(h)) * 660, p = zufall(0, 6.28) }
		end
		for i = 1, 26 do -- treibender Sand
			wehen[i] = { f = sprite("dunst", RGB(255, 206, 140), 0.8), p = zufall(0, 1), ort = V(zufall(-60, 60), zufall(0.5, 4), zufall(-110, 24)) }
		end
	end

	-- Kopftuch und Zepter
	local tuch = { form("nemes", "streifen"), form("stirnreif", "gold") }
	local zepter = { form("zepter", "gold"), form("zepterband", nil, TUERKIS), form("zepterstein", nil, TUERKIS) }
	local zepterlicht, zepterfunkel = sprite("schein", TUERKIS, 1.5), sprite("strahlen", RGB(210, 255, 244), 1.7)
	local siegelA, siegelB, siegelC = bodenbild("siegel", TUERKIS, 1.8), bodenbild("siegel", GOLD, 1.6), bodenbild("schein", TUERKIS, 1.1)

	-- Skarabäen
	local kaefer = {}
	for i = 1, 64 do
		kaefer[i] = { f = form("skarabaeus", if i % 3 == 0 then "gold" else "skarab"), l = karte("kaeferfluegel", if i % 3 == 0 then WARM else TUERKIS, 1.4), a = i * 2.39996, r = zufall(2.6, 8), h = zufall(0, 1), s = zufall(0.55, 1.05) }
	end
	local funken = {}
	for i = 1, 40 do
		funken[i] = sprite("funkel", if i % 3 == 0 then GOLD else TUERKIS, 1.8)
	end

	-- Anubis
	local koerper = {
		kopf = { form("a_kopf", "obsidian"), form("a_gold", "gold"), form("a_tuch", "streifen"), form("a_zahn_o", "elfenbein"), form("a_rachen", nil, RGB(110, 6, 20), true) },
		kiefer = { form("a_kiefer", "obsidian"), form("a_zahn_u", "elfenbein") },
		rumpf = { form("a_rumpf", "obsidian"), form("a_kragen", "kragen_t"), form("a_schurz", "falten", nil), form("a_guertel", "gold") },
	}
	local auge = form("a_auge", nil, TUERKIS, true)
	local augenschein = { sprite("schein", TUERKIS, 1.9), sprite("schein", TUERKIS, 1.9), sprite("funkel", RGB(230, 255, 250), 2), sprite("funkel", RGB(230, 255, 250), 2) }
	local arme = {}
	for i = 1, 2 do
		arme[i] = { o = { form("a_oberarm", "obsidian"), form("a_reif", "gold") }, u = { form("a_unterarm", "obsidian"), form("a_spange", "gold") }, faust = { form("a_faust", "obsidian") }, pranke = { form("a_pranke", "obsidian"), form("a_krallen", "gold") } }
	end
	local huegel = form("kugel", "sand_t", nil, true)
	local heiligen = { sprite("siegel", GOLD, 1.5), sprite("schein", RGB(60, 200, 190), 0.9) }
	local fallsand = {}
	for i = 1, 22 do
		fallsand[i] = { f = karte("sandfall", RGB(236, 184, 116), 0.9), x = zufall(-24, 24), z = zufall(-8, 12), h = zufall(0.2, 1), p = zufall(0, 1) }
	end

	-- Die Waage
	local waagbalken = form("balken", "gold")
	local schalen = { form("schale", "gold"), form("schale", "gold") }
	local ketten = {}
	for i = 1, 6 do
		ketten[i] = form("kette", "gold")
	end
	local feder = { form("feder", "feder_t"), form("federkiel", "gold") }
	local federlicht, federfunken = sprite("schein", RGB(150, 255, 240), 1.2), {}
	for i = 1, 14 do
		federfunken[i] = sprite("funkel", if i % 2 == 0 then RGB(214, 255, 248) else GOLD, 1.8)
	end
	local gewicht = { sprite("strahlen", GOLD, 1.7), sprite("ring", GOLD, 1.6) }

	-- Die Pyramide aus vier Scheiben
	local scheiben = {}
	for i = 1, 4 do
		scheiben[i] = { f = form("pyramide" .. i, if i == 4 then "spitze" else "block"), l = form("bahnen" .. i, nil, TUERKIS, true) }
	end
	local kern = { sprite("schein", TUERKIS, 1.6), sprite("strahlen", RGB(214, 255, 246), 1.8), sprite("schein", RGB(240, 255, 250), 2.1) }
	local bloecke = {}
	for i = 1, 42 do
		bloecke[i] = { f = form("abakus", if i % 6 == 0 then "gold" else "block"), a = i * 2.39996, r = zufall(24, 64), h = zufall(-36, 12), s = zufall(1.1, 3.6), v = zufall(26, 74), y = zufall(26, 80), d = zufall(120, 420), p = zufall(0, 6.28) }
	end
	local horus = { karte("horus", RGB(255, 206, 96), 1.15), karte("horus", TUERKIS, 0.8), karte("siegel", TUERKIS, 1.0), karte("siegel", GOLD, 1.4) }
	local strahl = { karte("strahl", TUERKIS, 1.8), karte("strahl", RGB(236, 255, 250), 2.3), karte("aura", GOLD, 1.7) }
	local runen = {}
	for i = 1, 24 do
		runen[i] = sprite("rune" .. tostring(i % 6), if i % 2 == 0 then GOLD else TUERKIS, 1.9)
	end

	-- Einschlag
	local blitz, strahlenE = sprite("schein", RGB(220, 255, 246), 2.2), sprite("strahlen", RGB(255, 232, 170), 1.9)
	local druck = {}
	for i = 1, 8 do
		druck[i] = bodenbild(if i % 3 == 0 then "siegel" else "ring", ({ TUERKIS, GOLD, TUERKIS, GOLD, WARM, TUERKIS, GOLD, WARM })[i], 1.7)
	end
	local staub = {}
	for i = 1, 40 do
		staub[i] = { f = sprite("dunst", ({ RGB(226, 172, 108), RGB(255, 208, 146), RGB(196, 142, 96) })[i % 3 + 1], 0.9), a = i / 40 * 6.283, k = zufall(0.7, 1.3) }
	end

	-- Särge
	local saerge = {}
	for i = 1, 8 do
		saerge[i] = { f = form("sarkophag", "sarg_t"), g = form("sarggold", "gold"), s = sprite("funkel", RGB(255, 244, 206), 2), b = bodenbild("ring", GOLD, 1.5) }
	end
	local bote, botenlicht = form("skarabaeus", "gold"), sprite("funkel", RGB(255, 244, 200), 1.8)
	local schatten = bodenbild("schein", RGB(24, 12, 10), 1)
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
	type Puppe = { wurzel: BasePart, teile: { { any } }, n: number, start: CFrame?, schatten: (CFrame, number, number) -> (), herz: Sprite }
	local puppen: { Puppe } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #puppen < 12 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1, schatten = bodenbild("schein", RGB(24, 12, 10), 1), herz = sprite("schein", RGB(255, 40, 50), 1.9) }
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

	-- Marke
	local WEG = C(0, -600, 0)
	local gebaut = false
	local function buckel(t: number, a: number, b: number, rand: number): number -- weich an, weich aus
		return weich(rampe(t, a, a + rand)) * (1 - weich(rampe(t, b - rand, b)))
	end
	local function stange(p: Vector3, q: Vector3, vor: Vector3): CFrame -- Knochen: +Y zeigt von p nach q
		local y = (q - p).Unit
		local z = vor - y * vor:Dot(y)
		z = if z.Magnitude > 0.001 then z.Unit else V(1, 0, 0)
		return CFrame.fromMatrix(p, y:Cross(z), y, z)
	end
	local function glied(a: Vector3, b: Vector3, pol: Vector3, l1: number, l2: number): (Vector3, Vector3) -- Ellenbogen und Handgelenk
		local d = b - a
		local L = math.min(d.Magnitude, (l1 + l2) * 0.995)
		local u = d.Unit
		local x = (l1 * l1 - l2 * l2 + L * L) / (2 * L)
		local h = math.sqrt(math.max(l1 * l1 - x * x, 0))
		local p = pol - u * pol:Dot(u)
		p = if p.Magnitude > 0.001 then p.Unit else V(0, -1, 0)
		return a + u * x + p * h, a + u * L
	end
	local function bahn(t: number, punkte: { { any } }): Vector3 -- weiche Fahrt durch Punkte {t, Ort}
		local p: Vector3 = punkte[1][2]
		for i = 1, #punkte - 1 do
			local a, b = punkte[i], punkte[i + 1]
			if t >= a[1] then
				p = (a[2] :: Vector3):Lerp(b[2] :: Vector3, weich(rampe(t, a[1], b[1])))
			end
		end
		return p
	end
	local function morgen(t: number): number
		return weich(rampe(t, MORGEN - 0.15, MORGEN + 0.9))
	end

	local function zeichneWelt(t: number)
		if not mitBuehne then
			return
		end
		if not gebaut then
			gebaut = true
			for _, s in statisch do
				s.f(basis * s.cf, s.s or eins(1), 0)
			end
		end
		local m = morgen(t)
		himmel[1](basis, eins(880), if m < 0.995 then 0 else 1)
		himmel[2](basis, eins(866), if m > 0.005 then 1 - m else 1)
		local mo = basis * V(190, 268, -560)
		mond(mo, 92, 0.05 + 0.95 * math.min(m * 2, 1), 0)
		mondhof(mo, 260, 0.62 + 0.38 * m, 0)
		local so = basis * V(-215, mix(-20, 150, m), -600)
		sonne(so, 150, 1 - m, 0)
		sonnenhof(so, 560, 1 - 0.55 * m, t * 5)
		for _, s in sterne do
			s.f(basis * s.ort, 12 + 7 * math.sin(t * 5 + s.p), 0.25 + 0.75 * m, 0)
		end
		local kalt = rampe(t, GRIFF, GRIFF + 0.25) * (1 - m)
		for i, f in feuer do
			local z = 1 + 0.12 * math.sin(t * 17 + i * 2) + 0.08 * math.sin(t * 29 + i)
			local auf = 1 + 0.9 * math.exp(-math.abs(t - GRIFF - 0.12) * 7)
			local s = f.s * auf
			local ort = basis * f.ort
			local vor = (cam.CFrame.Position - ort).Unit
			f.g(ort + V(0, 0.9 * s * z, 0), 3.0 * s * z, 0.05, 5 * math.sin(t * 9 + i), nil, RGB(255, 120, 30):Lerp(RGB(30, 230, 200), kalt))
			f.k(ort + V(0, 0.75 * s, 0) + vor * 0.5, 2.6 * s * z, 0.15, 4 * math.sin(t * 13 + i), nil, RGB(255, 236, 170):Lerp(RGB(220, 255, 246), kalt))
			f.l(ort + V(0, 0.8 * s, 0), 9 * s, 0.62, 0, nil, RGB(255, 140, 50):Lerp(RGB(40, 220, 200), kalt))
			f.b(basis * C(f.ort.X, 0.34, f.ort.Z), 13 * s, 0.55)
		end
		local still = if t > GRIFF and t < ANUBIS then 0 else 1 -- der Wind bleibt stehen
		for i, w in wehen do
			local x = (w.p + (if t < GRIFF then t else GRIFF + math.max(t - ANUBIS, 0)) * 0.11) % 1
			w.f(basis * (w.ort + V(-50 + 100 * x, 1.4 * math.sin(x * 9 + i), 0)), 9 + 6 * math.sin(i * 1.7), 1 - 0.24 * math.sin(math.pi * x) * (0.6 + 0.4 * still), i * 40 + x * 60)
		end
	end

	local function zeichneZepter(t: number, hand: Vector3, pin: CFrame): Vector3
		local cf = C(hand) * basis.Rotation * pin
		local laut = 0
		for _, z in { GRIFF, SCHALE, RUF + 0.1, FLUG, STRAHL, ZU, STAUB } do
			if t > z - 0.03 then
				laut = math.max(laut, math.exp(-math.max(t - z, 0) * 5))
			end
		end
		laut = math.max(laut, 0.6 * buckel(t, RUF, ZU, 0.3))
		for i, f in zepter do
			f(cf, eins(1), 0, 0, if i > 1 then TUERKIS:Lerp(WEISS, 0.25 + 0.6 * laut) else nil)
		end
		local spitze = cf * V(0, 3.02, 0)
		zepterlicht(spitze, 3.4 + 6 * laut, 0.45 - 0.15 * laut, 0)
		zepterfunkel(spitze, 1 + 9 * laut, if laut > 0.02 then 1 - 0.85 * laut else 1, t * 60)
		-- Siegel am Boden
		local w = raus(rampe(t, GRIFF, GRIFF + 0.4))
		local weg = rampe(t, ANUBIS + 0.6, ANUBIS + 1.2)
		siegelA(basis * C(0, 0.36, 0) * grad(0, t * 30, 0), 30 * w, if w > 0 then 0.12 + 0.88 * weg else 1)
		siegelB(basis * C(0, 0.42, FERN) * grad(0, -t * 22, 0), 58 * raus(rampe(t, GRIFF + 0.15, GRIFF + 0.7)), if t > GRIFF + 0.15 then 0.2 + 0.8 * rampe(t, SCHALE + 0.2, SCHALE + 0.9) else 1)
		siegelC(basis * C(0, 0.33, 0), 70 * w, if w > 0 then 0.55 + 0.45 * weg else 1)
		return spitze
	end

	local function zeichneKaefer(t: number, spitze: Vector3)
		for i, k in kaefer do
			local t0 = KAEFER + 0.010 * i
			local u = t - t0
			local function ort(q: number): Vector3
				local x = rampe(q, 0, 0.95)
				local a = k.a + q * (4.6 - k.h)
				local r = k.r * (0.35 + 0.9 * x)
				local p = V(math.sin(a) * r, 0.5 + 26 * x * (0.35 + 0.65 * k.h), math.cos(a) * r)
				local y = weich(rampe(q, 0.62 + 0.3 * k.h, 1.35 + 0.3 * k.h))
				local ziel = V(math.sin(a * 1.7) * 22 * (1 - 0.6 * y), 8 + 34 * k.h, FERN - 34 + math.cos(a * 1.7) * 18)
				return p:Lerp(ziel, y) + V(0, 9 * math.sin(math.pi * y), 0)
			end
			local da = u > 0 and u < 1.9
			local von: Vector3, bis: Vector3, s: number = V(0, 0, 0), V(0, 0, 0), 0
			if da then
				von = ort(u)
				bis = ort(u + 0.03)
				s = k.s * rampe(u, 0, 0.12) * (1 - rampe(u, 1.6 + 0.2 * k.h, 1.9))
			else -- am Ende aus den Särgen zurück ins Zepter
				local v = t - STAUB - 0.10 - 0.012 * i
				da = v > 0 and v < 1.25 and t < 17.3
				local start = V(-16 + 8 * (i % 5) + 2 * math.sin(k.a), 1 + 5 * k.h, FERN + 5 * math.cos(k.a))
				local function heim(q: number): Vector3
					local x = rein(rampe(q, 0, 1.25)) * 0.6 + 0.4 * rampe(q, 0, 1.25)
					local e = basis:PointToObjectSpace(spitze)
					return start:Lerp(e, x) + V(math.sin(k.a + q * 7) * 5, 9 + 3 * math.cos(k.a + q * 6), 0) * math.sin(math.pi * x)
				end
				von = heim(math.max(v, 0))
				bis = heim(math.max(v, 0) + 0.03)
				s = k.s * rampe(v, 0, 0.1) * (1 - rampe(v, 1.0, 1.25))
			end
			local cf: CFrame = WEG
			if da then
				cf = CFrame.lookAt((basis * C(von)).Position, (basis * C(bis :: Vector3)).Position) * grad(0, 180, 0)
			end
			k.f(cf, eins(math.max(s, 0.02)), if da then 0 else 1)
			k.l(cf * C(0, 0.18 * s, 0) * grad(90, 0, 0), 2.7 * s, 1.0 * s * (0.4 + 0.6 * math.abs(math.sin(t * 60 + i))), if da then 0.35 else 1)
		end
		for i, f in funken do
			local a = i * 2.39996
			local e = t - GRIFF
			if e > 0 and e < 0.9 then
				local x = e / 0.9
				f(basis * V(math.sin(a) * 13 * raus(x), 0.5 + 7 * x * ((i * 0.618) % 1), math.cos(a) * 13 * raus(x)), 1.3 * (1 - x) + 0.1, x, i * 30)
			else
				local v = t - ZU - 0.05
				local x = rampe(v, 0, 1.6)
				f(basis * V(math.sin(a) * 60 * raus(x), 6 + 50 * ((i * 0.618) % 1) * raus(x) - 16 * x, FERN + math.cos(a) * 60 * raus(x)), 4 * (1 - x) + 0.1, if v > 0 and x < 1 then x * x else 1, i * 30 + t * 90)
			end
		end
	end

	local S = 15 -- Größe von Anubis
	local GRIFFHOCH = V(-3, 55, -75) -- hier hält er die Waage
	local function neigung(t: number): number -- wie schief die Waage steht
		local a = 11 * weich(rampe(t, SCHALE + 0.55, SCHALE + 0.95)) + 5 * math.sin((t - SCHALE) * 9) * math.exp(-math.max(t - SCHALE - 0.7, 0) * 3) * rampe(t, SCHALE + 0.6, SCHALE + 0.8)
		a = mix(a, 0, schwung(rampe(t, 6.78, 6.98)))
		return mix(a, 27, rein(rampe(t, URTEIL, 7.24))) + 5 * math.sin((t - 7.24) * 26) * math.exp(-math.max(t - 7.24, 0) * 8) * rampe(t, 7.24, 7.26)
	end
	local function waagepunkt(t: number, s: number): Vector3
		return C(GRIFFHOCH.X, GRIFFHOCH.Y - 4.2, GRIFFHOCH.Z) * grad(0, 0, neigung(t)) * V(s * 21.6, 0, 0)
	end
	local function schaleOrt(t: number, s: number): Vector3 -- Mitte der Waagschale
		local haengt = waagepunkt(t, s) - V(0, 17, 0)
		haengt += V(0.8 * math.sin(t * 3), 0, 0)
		if s > 0 then
			return haengt:Lerp(haengt + V(0, -30, 0), 1 - weich(rampe(t, SCHALE + 0.1, SCHALE + 0.6)))
		end
		local x = weich(rampe(t, SCHALE + 0.15, SCHALE + 0.80))
		local p = V(0, 1.6, FERN):Lerp(haengt, x)
		local f = rein(rampe(t, 7.36, 7.58)) -- die Kette reißt
		return p:Lerp(V(-12, 3.2, FERN - 2), f)
	end

	local function zeichneAnubis(t: number)
		local auf = weich(rampe(t, ANUBIS + 0.05, ANUBIS + 1.25))
		local ab = rein(rampe(t, 16.85, 17.7))
		local da = t > ANUBIS and ab < 1
		local brust = basis * C(0, mix(-62, 33, auf) - 90 * ab + 0.5 * math.sin(t * 1.9), FERN - 34)
			* grad(6 * buckel(t, SCHALE, RUF, 0.4) + 14 * rampe(t, ZU - 0.15, ZU + 0.05) * (1 - rampe(t, 13.6, 14.4)) - 9 * buckel(t, FLUG, ZU - 0.1, 0.4) + 30 * weich(rampe(t, 16.25, 16.7)), 3 * math.sin(t * 1.1), 0)
		local nick = mix(-34, 9, weich(rampe(t, ANUBIS + 0.5, BLICK - 0.1))) + 14 * buckel(t, SCHALE, 6.0, 0.3) - 26 * buckel(t, FLUG, 11.2, 0.5) + 12 * rampe(t, ZU - 0.1, ZU) * (1 - rampe(t, 13.6, 14.4)) + 14 * weich(rampe(t, 16.25, 16.7))
		local gier = -22 * buckel(t, SCHALE + 0.3, 6.2, 0.4) + 24 * buckel(t, 6.0, 6.95, 0.3) - 14 * buckel(t, 7.0, RUF, 0.15)
		local bruellt = buckel(t, 7.28, RUF + 0.1, 0.12) + buckel(t, ZU - 0.35, ZU + 0.75, 0.15)
		local kopf_ = brust * C(0, 1.60 * S, 0.06 * S) * grad(nick - 12 * bruellt, gier + 2 * math.sin(t * 40) * bruellt, 3 * math.sin(t * 1.3))
		local ks = eins(S * 1.10)
		for _, f in koerper.kopf do
			f(if da then kopf_ else WEG, ks, if da then 0 else 1)
		end
		local maul = 2 + 24 * bruellt + 4 * buckel(t, BLICK, SCHALE, 0.2)
		local kcf = kopf_ * C(0, -0.15 * ks.X, 0.15 * ks.X) * grad(maul, 0, 0) * C(0, 0.15 * ks.X, -0.15 * ks.X)
		for _, f in koerper.kiefer do
			f(if da then kcf else WEG, ks, if da then 0 else 1)
		end
		for _, f in koerper.rumpf do
			f(if da then brust else WEG, eins(S), if da then 0 else 1)
		end
		local an = rampe(t, BLICK, BLICK + 0.08)
		local zorn = rampe(t, 7.20, 7.28) * (1 - rampe(t, 13.4, 14.0))
		local farbe = TUERKIS:Lerp(GLUT, zorn)
		auge(if da then kopf_ else WEG, ks, if da then 0 else 1, 0, RGB(16, 40, 44):Lerp(farbe:Lerp(WEISS, 0.45), an))
		local blitzt = math.exp(-math.max(t - BLICK, 0) * 4) * an + 0.8 * math.exp(-math.max(t - 7.26, 0) * 4) * rampe(t, 7.24, 7.28)
		for i, a in augenschein do
			local s = if i % 2 == 1 then 1 else -1
			local p = kopf_ * V(s * 0.27 * ks.X, 0.055 * ks.X, 0.42 * ks.X)
			if i < 3 then
				a(p, 4.5 + 9 * blitzt + 0.5 * math.sin(t * 30), if da and an > 0 then 0.45 - 0.3 * blitzt else 1, 0, nil, farbe)
			else
				a(p, 2.5 + 20 * blitzt, if da and an > 0 then 0.3 else 1, 0)
			end
		end
		local nimbus = weich(rampe(t, BLICK - 0.05, BLICK + 0.35)) * (1 - weich(rampe(t, 16.1, 16.8)))
		local hinten = kopf_ * V(0, 0.2 * S, -1.4 * S)
		heiligen[1](hinten, 86 * (0.3 + 0.7 * nimbus), 1 - 0.62 * nimbus, t * 16)
		heiligen[2](hinten, 130, 1 - 0.45 * nimbus, 0, nil, RGB(60, 200, 190):Lerp(RGB(230, 90, 40), zorn))
		-- Arme: Schulter, Ellenbogen, Hand
		local r1 = bahn(t, { { ANUBIS + 0.2, V(-24, -20, -84) }, { ANUBIS + 0.55, V(-27, 24, -76) }, { ANUBIS + 0.78, V(-27, 7, -76) }, { 4.78, V(-27, 7, -76) }, { 5.28, GRIFFHOCH }, { RUF - 0.05, GRIFFHOCH }, { FLUG, V(-28, 58, -80) }, { FLUG + 1.0, V(-27, 68, -84) }, { ZU - 0.35, V(-26, 70, -86) }, { ZU, V(-24, 24, -71) }, { 13.4, V(-24, 24, -71) }, { 14.4, V(-25, 12, -80) }, { 16.2, V(-25, 12, -80) }, { 16.7, V(-26, 6, -76) } })
		local r2 = bahn(t, { { ANUBIS + 0.2, V(24, -20, -84) }, { ANUBIS + 0.40, V(27, 24, -76) }, { ANUBIS + 0.62, V(27, 7, -76) }, { 4.35, V(27, 7, -76) }, { 5.0, V(28, 22, -72) }, { 6.9, V(28, 20, -72) }, { 7.2, V(24, 36, -68) }, { RUF - 0.05, V(24, 36, -68) }, { FLUG, V(28, 58, -80) }, { FLUG + 1.0, V(27, 68, -84) }, { ZU - 0.35, V(26, 70, -86) }, { ZU, V(24, 24, -71) }, { 13.4, V(24, 24, -71) }, { 14.4, V(25, 12, -80) }, { 16.2, V(25, 12, -80) }, { 16.7, V(4, 32, -78) } })
		if ab > 0 then
			r1 -= V(0, 90 * ab, 0)
			r2 -= V(0, 90 * ab, 0)
		end
		local l1, l2 = 1.16 * S, 1.10 * S
		for i, a in arme do
			local s = if i == 1 then -1 else 1
			local schulter = basis:PointToObjectSpace(brust * V(s * 1.02 * S, 0.40 * S, 0))
			local ell, hg = glied(schulter, if i == 1 then r1 else r2, V(s * 1.0, -0.8, 0.1), l1, l2)
			local o, u = basis * stange(schulter, ell, V(0, 0, 1)), basis * stange(ell, hg, V(0, 0, 1))
			for _, f in a.o do
				f(if da then o else WEG, V(S, l1, S), if da then 0 else 1)
			end
			for _, f in a.u do
				f(if da then u else WEG, V(S, l2, S), if da then 0 else 1)
			end
			local haelt = i == 1 and t > 5.02 and t < RUF + 0.05
			local ty = (hg - ell).Unit
			local hoch = ty:Lerp(if haelt then V(0, 1, 0.1) elseif t < 5.02 then V(0, -0.1, 1) elseif t > FLUG - 0.3 and t < ZU - 0.2 then V(0, 1, 0.3) else V(0, 0.35, 1), 0.65).Unit
			local vorn = if t < 4.7 or t > ZU - 0.12 then V(0, -1, 0) elseif i == 2 and t < 7 then V(0, 1, 0.2) else V(0, 0, 1)
			local h = stange(hg, hg + hoch, vorn)
			if i == 1 then -- Daumen nach innen: die linke Hand ist um die Fingerachse gedreht
				h *= grad(0, 0, 0)
			else
				h *= grad(0, 0, 0)
			end
			local handS = 1.42 * S
			for _, f in a.faust do
				f(if da and haelt then basis * h else WEG, eins(handS), if da and haelt then 0 else 1)
			end
			for _, f in a.pranke do
				f(if da and not haelt then basis * h else WEG, eins(handS), if da and not haelt then 0 else 1)
			end
		end
		-- Sandhügel um die Hüfte und rieselnder Sand
		local hoehe = schwung(rampe(t, ANUBIS - 0.25, ANUBIS + 0.35)) * (1 - ab)
		huegel(if hoehe > 0.01 then basis * C(0, -1, FERN - 34) else WEG, V(40, 0.1 + 12 * hoehe, 26), if hoehe > 0.01 then 0 else 1)
		local faellt = rampe(t, ANUBIS + 0.15, ANUBIS + 0.4) * (1 - rampe(t, 4.7, 5.4))
		for i, k in fallsand do
			local oben_ = brust * V(k.x, S * (0.1 + 1.5 * k.h) * (1 - math.abs(k.x) / 60), k.z)
			local l = 26 + 16 * k.h
			local y = 1 - (t * 1.6 + k.p) % 1
			k.f(achse(oben_ - V(0, l, 0), oben_), 7 + 4 * k.h, l, if da and faellt > 0 then 1 - 0.62 * faellt * (0.6 + 0.4 * math.sin(math.pi * y)) else 1)
		end
	end

	local function zeichneWaage(t: number)
		local da = t > SCHALE + 0.08 and t < FLUG
		local wuchs = schwung(rampe(t, SCHALE + 0.08, SCHALE + 0.4))
		local weg = rein(rampe(t, RUF - 0.05, FLUG - 0.05)) -- fällt aus der Hand und versinkt
		local mitte = C(GRIFFHOCH.X, GRIFFHOCH.Y - 4.2 - 70 * weg, GRIFFHOCH.Z)
		waagbalken(if da then basis * mitte * grad(0, 0, neigung(t) + 60 * weg) else WEG, V(22 * math.max(wuchs, 0.01), 22, 22), if da then 0 else 1)
		for i, f in schalen do
			local s = if i == 1 then -1 else 1
			local p = schaleOrt(t, s) - V(0, 70 * weg, 0)
			local kipp = if i == 1 then 16 * rampe(t, 7.5, 7.58) else 3 * math.sin(t * 5)
			local ein = raus(rampe(t, SCHALE - 0.02, SCHALE + 0.18))
			local cf = basis * C(p) * grad(0, 0, kipp)
			local an = da and ein > 0
			f(if an then cf else WEG, V(10.5 * ein, 10.5, 10.5 * ein), if an then 0 else 1)
			for j = 1, 3 do
				local a = j / 3 * 6.283 + 0.5
				local unten_ = cf * V(math.sin(a) * 10, 0.8, math.cos(a) * 10)
				local oben_ = basis * (waagepunkt(t, s) - V(0, 70 * weg, 0))
				local gerissen = i == 1 and t > 7.36
				if gerissen then
					oben_ = unten_ + V(math.sin(a) * 5, 12 * (1 - rampe(t, 7.36, 7.7)) + 0.5, math.cos(a) * 5)
				end
				local l = (oben_ - unten_).Magnitude
				ketten[(i - 1) * 3 + j](if an and l > 0.5 then stange(unten_, oben_, V(0, 0, 1)) else WEG, V(12, l, 12), if an then 0 else 1)
			end
		end
		-- die Feder der Wahrheit
		local f0, f1 = FEDER - 0.05, 6.84
		local x = rampe(t, f0, f1)
		local ziel = schaleOrt(t, 1)
		local p = ziel + V(0, 0.6, 1) + V(6 * math.sin(x * 9) * (1 - x), 34 * (1 - x) ^ 1.2, 0)
		local fda = t > f0 and t < FLUG
		local fcf = basis * C(p - V(0, 70 * weg, 0)) * grad(0, 25 + 40 * math.sin(x * 7) * (1 - x), 0) * grad(0, 0, -24 + 34 * math.cos(x * 9) * (1 - x))
		for _, f in feder do
			f(if fda then fcf else WEG, eins(15), if fda then 0 else 1)
		end
		federlicht(fcf * V(0, 7, 0), 26, if fda and weg == 0 then 0.55 else 1, 0)
		for i, f in federfunken do
			local y = (t * 0.7 + i * 0.381) % 1
			f(fcf * V(4 * math.sin(i * 2.4), 14 * ((i * 0.618) % 1), 0) + V(0, 9 * y, 0), 2.4 * (1 - y), if fda and weg == 0 then 0.1 + 0.9 * y else 1, i * 33)
		end
		local e = t - 7.24
		local m = basis * waagepunkt(7.3, -1)
		gewicht[1](m, 8 + 60 * raus(rampe(e, 0, 0.4)), if e > 0 and e < 0.4 then e / 0.4 else 1, 0)
		gewicht[2](m, 4 + 44 * raus(rampe(e, 0, 0.4)), if e > 0 and e < 0.4 then e / 0.4 else 1, 0)
	end

	-- Pyramide: steht am Horizont, fliegt heran, kopfüber, Scheiben drehen gegeneinander
	local function pyramide(t: number): (CFrame, number, number)
		local x = weich(rampe(t, FLUG + 0.05, AUGE - 0.10))
		local s = mix(130, 44, x)
		local y = mix(-1, 120, x) + 46 * math.sin(math.pi * x)
		local lade = rampe(t, LADEN, ZU - 0.14)
		y += 5 * lade
		local stoss = rein(rampe(t, ZU - 0.14, ZU))
		y = mix(y, 47, stoss)
		local z = mix(-330, FERN, x)
		local cf = C(0, y, z) * grad(0, 200 * x, 0) * grad(180 * weich(rampe(t, FLUG + 0.45, AUGE - 0.10)), 0, 0)
		local spalt = 0.11 * weich(rampe(t, 9.0, AUGE)) * (1 - 0.9 * stoss)
		return cf, s, spalt
	end
	local function zeichnePyramide(t: number)
		local cf, s, spalt = pyramide(t)
		local weg = rein(rampe(t, 12.84, 13.46)) -- bohrt sich ganz in den Sand
		cf = C(0, -62 * weg, 0) * cf
		local neu = weich(rampe(t, MORGEN - 0.1, MORGEN + 0.6))
		local zurueck = t > MORGEN - 0.1
		local laden = rampe(t, LADEN, STRAHL)
		local hell = if t > ZU then 0.6 + 0.4 * math.sin(t * 20) * math.exp(-(t - ZU) * 2) else 0.25 + 0.75 * laden
		for i, k in scheiben do
			local d = ({ 360, -720, 1080, -360 })[i] * (0.35 * weich(rampe(t, 9.0, LADEN)) + 0.65 * rein(rampe(t, LADEN, ZU)) + 0.5 * weg)
			local wo = basis * cf * C(0, spalt * s * (i - 1), 0) * grad(0, d, 0)
			local gr = eins(s)
			if zurueck then
				wo = basis * C(0, -1 - 90 * (1 - neu), -330)
				gr = eins(130)
			end
			local da = weg < 1 or zurueck
			if not mitBuehne and (t < FLUG or zurueck) then
				da = false
			end
			k.f(if da then wo else WEG, gr, if da then 0 else 1)
			k.l(if da then wo else WEG, gr, if da and not zurueck then 0 else 1, 0, RGB(16, 70, 76):Lerp(TUERKIS, rampe(t, GRIFF, GRIFF + 0.4) * 0.7 + 0.3 * laden):Lerp(WEISS, 0.7 * (hell - 0.25) * rampe(t, FLUG, FLUG + 0.3)))
		end
		local spitze = basis * (cf * V(0, (HP + 3 * spalt) * s, 0))
		local an = rampe(t, LADEN, STRAHL) * (if t < ZU then 1 else 0)
		kern[1](spitze, 10 + 34 * an, 1 - 0.7 * an, 0)
		kern[2](spitze, 8 + 40 * an + 5 * math.sin(t * 50), 1 - 0.8 * an, t * 90)
		kern[3](spitze, 4 + 14 * an, 1 - an, 0)
		for i, b in bloecke do -- losgerissene Quader
			local u = t - FLUG
			local e = t - ZU
			local a = b.a + u * 0.5
			local mitte = V(cf.Position.X, cf.Position.Y, cf.Position.Z)
			local r = b.r * mix(2.4, 1.0, rampe(u, 0, 1.5))
			local p = mitte + V(math.sin(a) * r, b.h + 3 * math.sin(t * 2 + b.p), math.cos(a) * r)
			local gr = b.s * rampe(u, 0.2, 0.7) * mix(2.0, 1, rampe(u, 0, 1.5))
			local da = u > 0.2
			if e > 0 then
				p = V(math.sin(b.a) * (14 + b.v * e), 6 + b.y * e - 62 * e * e, FERN + math.cos(b.a) * (14 + b.v * e))
				da = p.Y > -4
			end
			b.f(if da then basis * C(p) * grad(b.d * t * 0.3, b.d * t * 0.2, b.p * 50) * C(0, -12.35 * gr, 0) else WEG, eins(math.max(gr, 0.02)), if da then 0 else 1)
		end
		-- Auge des Horus
		local auf = schwung(rampe(t, AUGE - 0.04, AUGE + 0.30))
		local zu = rampe(t, ZU + 0.1, ZU + 0.6)
		local oa = basis * C(0, 176, -430) * grad(-8, 180, 0)
		local zit = 1 + 0.03 * math.sin(t * 24)
		local hda = t > AUGE - 0.04 and zu < 1
		horus[1](oa, 520 * zit, 520 * math.max(auf, 0.02) * zit, if hda then 0.12 + 0.88 * zu else 1)
		horus[2](oa * C(0, 0, 4), 536, 536 * math.max(auf, 0.02), if hda then 0.55 + 0.45 * zu else 1)
		horus[3](oa * C(0, 0, 8) * grad(0, 0, t * 14), 600 * auf, 600 * auf, if hda then 0.55 + 0.45 * zu else 1)
		local oben_ = basis * (cf * V(0, -0.10 * s, 0))
		horus[4](CFrame.lookAt(oben_, oben_ - V(0, 1, 0), basis.LookVector) * grad(0, 0, t * 30), s * 4.6 * raus(rampe(t, 9.4, AUGE)), s * 4.6 * raus(rampe(t, 9.4, AUGE)), if t > 9.4 and t < ZU then 0.25 else 1)
		-- Strahl auf die Gegner
		local st = raus(rampe(t, STRAHL, STRAHL + 0.14))
		local sda = t > STRAHL and t < ZU + 0.05
		local fuss = basis * V(0, 0, FERN)
		local ende = spitze:Lerp(fuss, st)
		if sda and (spitze - ende).Magnitude > 0.5 then
			local pcf, l = achse(ende, spitze), (spitze - ende).Magnitude
			local puls = 1 + 0.12 * math.sin(t * 60)
			strahl[1](pcf, 34 * puls, l, 0.12)
			strahl[2](pcf, 15 * puls, l, 0)
			strahl[3](pcf, 58, l, 0.45)
		else
			for _, f in strahl do
				f(WEG, 0.1, 0.1, 1)
			end
		end
		for i, r in runen do
			local x = (t * 1.1 + i / 24) % 1
			local a = i * 1.3 + t * 3
			local w = 30 * (1 - x) + 2
			local da = t > LADEN - 0.1 and t < ZU
			local o = basis:PointToObjectSpace(spitze)
			r(basis * V(math.sin(a) * w, mix(4, o.Y, x), FERN + math.cos(a) * w), 5.5 * math.sin(math.pi * x) + 0.2, if da then 0.1 else 1, 0)
		end
	end

	local function zeichneEinschlag(t: number)
		local e = t - ZU
		local m = basis * V(0, 14, FERN)
		blitz(m, 190, if e > 0 and e < 0.3 then 0.02 + 0.98 * e / 0.3 else 1, 0)
		strahlenE(m, 120 + 300 * math.max(e, 0), if e > 0 and e < 0.55 then 0.1 + 0.9 * e / 0.55 else 1, 20)
		local ZEIT = { GRIFF, 7.58, STRAHL, ZU, ZU + 0.05, ZU + 0.14, ZU + 0.26, SARG }
		for i, d in druck do
			local gross = i >= 4 and i < 8
			local x = rampe(t, ZEIT[i], ZEIT[i] + (if gross then 1.0 else 0.6))
			d(basis * C(0, 0.5 + 0.05 * i, if i == 1 then 0 else FERN) * grad(0, i * 40, 0), 10 + (if gross then 250 else 80) * raus(x), if x > 0 and x < 1 then 0.05 + 0.95 * x * x else 1)
		end
		-- Staubwände: Auftauchen, Schale, Einschlag, Särge, Abschied
		for i, s in staub do
			local a = s.a
			local ort, gr, tr = V(0, -50, 0), 1, 1
			local function wand(t0: number, dauer: number, mitte: Vector3, r0: number, r1: number, hoch: number, g0: number, g1: number, dicht: number)
				local x = rampe(t, t0, t0 + dauer)
				if x > 0 and x < 1 then
					local r = mix(r0, r1, raus(x)) * s.k
					ort = mitte + V(math.sin(a) * r, 2 + hoch * raus(x) * s.k, math.cos(a) * r)
					gr = mix(g0, g1, raus(x)) * s.k
					tr = 1 - dicht * (1 - x) * rampe(x, 0, 0.06)
				end
			end
			wand(ANUBIS - 0.15, 1.7, V(0, 0, FERN - 34), 16, 46, 9, 18, 40, 0.75)
			wand(7.57, 0.9, V(-12, 0, FERN), 8, 34, 6, 9, 22, 0.6)
			wand(FLUG, 1.3, V(0, 0, -300), 90, 190, 30, 80, 130, 0.7)
			wand(ZU, 1.9, V(0, 0, FERN), 14, 92, 15, 24, 58, 0.72)
			wand(12.90, 0.9, V(0, 0, FERN), 20, 56, 12, 20, 40, 0.6)
			wand(STAUB, 1.1, V(0, 0, FERN), 6, 24, 9, 9, 22, 0.55)
			s.f(basis * ort, gr, tr, i * 47 + t * 20)
		end
	end

	local function zeichnePuppen(t: number)
		local platz = 0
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
			local m = V(s.X, 0, s.Z - FERN)
			local x = weich(rampe(t, SCHALE - 0.05, SCHALE + 0.12)) * (1 - rampe(t, 7.58, 7.66))
			local p = schaleOrt(t, -1)
			local eng = mix(1, 0.52, x)
			local ort = V(m.X * eng, s.Y, m.Z * eng + FERN)
			if t > SCHALE - 0.05 and t < 7.58 then
				ort = V(ort.X, ort.Y, ort.Z):Lerp(V(p.X + m.X * eng, p.Y + s.Y - 1.6 + 0.02 * m.Magnitude, p.Z + m.Z * eng), x)
			elseif t >= 7.58 then -- aus der Schale geschleudert
				local w = rampe(t, 7.58, 8.05)
				ort = V(-12 + m.X * 0.52, s.Y + 1, FERN - 2 + m.Z * 0.52):Lerp(V(m.X * 0.8, s.Y, m.Z * 0.8 + FERN), w) + V(0, 7 * math.sin(math.pi * w), 0)
			end
			local zieht = rampe(t, STRAHL + 0.1, ZU - 0.1) -- der Strahl hebt sie an
			ort += V(0, 5 * weich(zieht), 0)
			local wirft = if t > 7.58 and t < 8.05 then 360 * rampe(t, 7.58, 8.05) else 0
			local zit = 3 * math.sin(t * 30 + k.n) * rampe(t, SCHALE + 0.3, SCHALE + 0.6) * (1 - rampe(t, 7.4, 7.6))
			local cf = welt * C(ort) * s.Rotation * grad(zit + wirft, 40 * zieht * k.n, zit)
			local da = t < ZU + 0.03
			for _, q in k.teile do
				local kopie: BasePart = q[2]
				kopie.Transparency = if da then (q[1] :: BasePart).Transparency else 1
				if da then
					kopie.CFrame = cf * q[3]
				end
			end
			local schlag = math.max(0, math.sin(t * 11 + k.n * 0.4)) ^ 3
			k.herz((cf * C(0, 0.4, 0)).Position + (cam.CFrame.Position - cf.Position).Unit * 1.4, 2.6 + 2.2 * schlag, if t > FEDER - 0.2 and t < 7.55 then 0.15 else 1, 0)
			k.schatten(welt * C(ort.X, 0.5, ort.Z), 5, if da and t > GRIFF and ort.Y < 9 then 0.45 else 1)
			platz += 1
			if saerge[platz] then
				saerge[platz].b(welt * C(m.X * 0.95, 0.55, m.Z * 0.8 + FERN), 14 * raus(rampe(t, SARG, SARG + 0.5)), if t > SARG and t < SARG + 0.6 then rampe(t, SARG, SARG + 0.6) else 1)
			end
		end
		for i, g in saerge do
			local k = puppen[i]
			local da = k ~= nil and k.start ~= nil and t > ZU + 0.75 and t < STAUB + 0.9
			local cf = WEG
			local zer = 0
			if da and k and k.start then
				local s: CFrame = welt:Inverse() * k.start
				zer = rein(rampe(t, STAUB + 0.05 * i, STAUB + 0.45 + 0.05 * i))
				local auf = schwung(rampe(t, SARG + 0.05 * i - 0.15, SARG + 0.30 + 0.05 * i))
				cf = welt * C(s.X * 0.95, mix(-10, 5.0, auf) - 9 * zer, (s.Z - FERN) * 0.8 + FERN) * grad(-4, 6 * math.sin(i * 3), 2 * math.sin(i * 5) + 10 * zer * math.sin(i * 4))
			end
			da = da and zer < 1
			local gr = V(4.4 * (1 - 0.3 * zer), 4.4, 4.4 * (1 - 0.3 * zer))
			g.f(cf, gr, if da then 0 else 1)
			g.g(cf, gr, if da then 0 else 1)
			local x = rampe(t, SARG + 0.55 + 0.09 * i, SARG + 1.0 + 0.09 * i)
			g.s(cf * V(1.0, 3.6, 2.0), 7 * math.sin(math.pi * x), if da and x > 0 and x < 1 then 0.05 else 1, 90 * x)
		end
	end

	local function zeichneBote(t: number, hand: Vector3) -- ein goldener Käfer landet auf der Hand
		local x = rampe(t, 17.15, 17.95)
		local da = x > 0
		local ziel = hand + V(0, 0.42, 0)
		local p = ziel + basis.Rotation * V(3.4 * math.sin(x * 9) * (1 - x), 3.6 * (1 - x) ^ 1.3, -1.5 * (1 - x))
		bote(if da then C(p) * basis.Rotation * grad(-14 * (1 - x), 200 + 300 * (1 - raus(x)), 0) else WEG, eins(0.5), if da then 0 else 1)
		local g = rampe(t, 17.92, 18.4)
		botenlicht(p + V(0, 0.25, 0), 2.6 * math.sin(math.pi * g), if g > 0 and g < 1 then 0.05 else 1, 100 * g)
	end

	local function zeichne(t: number)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local lage, fov = kamera(t, hochkant)
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < GRIFF)
		end
		posiere(gelenke, t, V(0, 0, 0))
		local wurzel = char:FindFirstChild("HumanoidRootPart") :: BasePart
		local rechts = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or wurzel) :: BasePart
		local links = (char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm") or wurzel) :: BasePart
		local kopfT = (char:FindFirstChild("Head") or wurzel) :: BasePart
		local pin = posiere({}, t, V(0, 0, 0))
		zeichneWelt(t)
		for _, f in tuch do
			f(kopfT.CFrame, eins(1.02), 0)
		end
		local spitze = zeichneZepter(t, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0), pin)
		zeichneKaefer(t, spitze)
		zeichneAnubis(t)
		zeichneWaage(t)
		zeichnePyramide(t)
		zeichneEinschlag(t)
		zeichnePuppen(t)
		zeichneBote(t, links.CFrame * V(0, if links.Name == "Left Arm" then -1.0 else -0.1, 0))
		schatten(basis * C(0, 0.30, 0), 6, 0.45)

		if eigene and cc then
			local m = morgen(t)
			if mitBuehne then
				Lighting.Brightness = mix(1.7, 2.7, m)
				Lighting.Ambient = RGB(98, 92, 138):Lerp(RGB(178, 138, 118), m)
				Lighting.OutdoorAmbient = RGB(106, 100, 150):Lerp(RGB(190, 148, 124), m)
				Lighting.ColorShift_Top = RGB(12, 22, 48):Lerp(RGB(60, 28, 0), m)
			end
			local hell, kontrast, satt = 0, 0.18, 0.18
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { GRIFF, 0.16, 7 }, { BLICK, 0.14, 7 }, { 7.24, 0.14, 8 }, { 7.58, 0.14, 7 }, { AUGE, 0.22, 5 }, { STRAHL, 0.20, 5 }, { ZU + 0.05, 0.24, 3.4 }, { STAUB, 0.08, 6 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, b in { { GRIFF, RGB(120, 255, 230) }, { 7.24, RGB(255, 190, 90) }, { STRAHL, RGB(140, 255, 236) }, { ZU, RGB(255, 226, 150) } } :: { { any } } do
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
	local name = "Totengericht" .. tostring(start)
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
			warn("Totengericht:", fehler)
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
		warn("Totengericht konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (Steuerkreuz rechts) und Knopf auf dem Handy
ContextActionService:BindAction("Totengericht", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.DPadRight)
ContextActionService:SetTitle("Totengericht", "Anubis")
