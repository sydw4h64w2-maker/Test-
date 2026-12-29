--!strict
-- Jokerspiel (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(22, 6, 14) -- Kontur
local GLUTROT = RGB(255, 206, 96) -- Kontur, wenn etwas glüht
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
	zylinder = 0.02, hutband = 0.02, stab = 0.012, stabgold = 0.01, spielkarte = 0.012, grosskarte = 0.008, pikklinge = 0.03, pikgriff = 0.03, pikgold = 0.02, s_herz = 0.05, s_kreuz = 0.03, kristall = 0.03, spielwuerfel = 0.03, jetons = 0.03, radgold = 0.08, luester = 0.03, muenze = 0.04,
	j_gesicht = 0.022, j_kiefer = 0.022, j_hut_r = 0.022, j_hut_s = 0.022, j_hut_m = 0.022, j_schellen = 0.014, j_kragen_r = 0.02, j_kragen_s = 0.02, j_kragen_g = 0.012, j_zahn_o = 0.010, j_zahn_u = 0.010, hand_l = 0.024, hand_r = 0.024, aermel = 0.024, aermelgold = 0.016,
}
local GLANZ: { [string]: boolean } = { kristall = true, luesterglas = true } -- einfarbig, aber beleuchtet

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
			p.Reflectance = if textur == "gold" then 0.20 elseif textur == "silber" then 0.24 elseif textur == "lack" then 0.12 elseif textur == "herz_t" or textur == "kreuz_t" or textur == "rubin" or textur == "topas" or textur == "klinge_t" then 0.14 elseif textur == "parkett_t" then 0.10 else 0 -- Metall spiegelt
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
local FONTAENE, STAB, WURF = 2.10, 3.22, 4.20 -- Karten aus dem Hut, Zauberstab, die Karten fliegen los
local HAUS, RAD, KUGEL = 4.85, 6.30, 7.62 -- Kartenhaus wächst, das Rad dreht, die Kugel fällt
local HAND, PIK, KARO, HERZ, KREUZ = 8.00, 8.98, 9.50, 10.05, 10.60 -- fünf Riesenkarten, vier Angriffe
local JOKER, SPREIZEN = 11.20, 12.20 -- der Joker steigt aus der Karte, die Hände gehen auf
local ZURUECK, FAECHER, HUTAB, VORHANG = 14.35, 15.10, 16.40, 17.75 -- Gegner werden Karten, Verbeugung, Vorhang
local FERN = -CFG.ENTFERNUNG
local SAAL = V(0, 0, -30) -- Mitte des Saals

local GOLD, LILA, GRUEN = RGB(255, 206, 96), RGB(176, 84, 255), RGB(30, 190, 130)

-- Posen: Winkel in Grad (x,y,z). Arm: x=90 zeigt nach vorne, x=180 nach oben, z zur Seite. pin dreht den Stab.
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
local WARTEN = pose({ root = { 0, 12, 0 }, ra = { 20, 0, -18 }, la = { -8, 0, -10 }, rb = { 2, 0, 5 }, lb = { -4, 0, -8 }, kopf = { 8, -10, 0 } })
local HUTGRIFF = pose({ root = { 4, 10, 0 }, ra = { 40, 0, 40 }, la = { 172, 0, 16 }, rb = { 6, 0, 6 }, lb = { -8, 0, -8 }, kopf = { -4, -8, 0 } })
local SCHNIPP = pose({ root = { 0, -8, 0 }, ra = { 150, 0, 26 }, la = { 66, 0, 20 }, rb = { 8, 0, 8 }, lb = { -8, 0, -8 }, kopf = { 4, 6, 4 } })
local ZAUBERN = pose({ root = { 8, -4, 0 }, ra = { 120, 0, 44 }, la = { 72, 0, 22 }, rb = { 12, 0, 10 }, lb = { -10, 0, -10 }, kopf = { 14, 4, 0 }, tief = { 0.1 } })
local INHUT = pose({ root = { -6, 14, 0 }, ra = { 62, 0, -34 }, la = { 72, 0, 22 }, rb = { 8, 0, 8 }, lb = { -8, 0, -8 }, kopf = { -10, -8, 0 }, tief = { 0.08 }, pin = { 70, 0, 0 } })
local STABHOCH = pose({ root = { 8, -10, 0 }, ra = { 176, 0, 12 }, la = { 58, 0, -4 }, rb = { 10, 0, 10 }, lb = { -12, 0, -10 }, kopf = { 20, 6, 0 }, pin = { 24, 0, 0 } })
local AUSHOLEN = pose({ root = { 8, -44, 0 }, ra = { 138, 0, 60 }, la = { 160, 0, 10 }, rb = { 20, 0, 12 }, lb = { -22, 0, -12 }, kopf = { 0, 40, 0 }, tief = { 0.25 }, pin = { 30, 0, 0 } })
local ZEIGEN = pose({ root = { -14, 34, 0 }, ra = { 96, 0, -26 }, la = { -34, 0, -34 }, rb = { 40, 0, 10 }, lb = { -30, 0, -10 }, kopf = { 6, -32, 0 }, tief = { 0.35 }, pin = { 0, 0, 0 } })
local RUFEN = pose({ root = { 6, 10, 0 }, ra = { 128, 0, 34 }, la = { 40, 0, -54 }, rb = { 8, 0, 10 }, lb = { -10, 0, -10 }, kopf = { 6, -8, 0 }, pin = { 10, 0, 0 } })
local AUFMARSCH = pose({ root = { 10, 0, 0 }, ra = { 150, 0, 48 }, la = { 150, 0, -48 }, rb = { 8, 0, 14 }, lb = { -8, 0, -14 }, kopf = { 10, 0, 0 }, pin = { 20, 0, 0 } })
local SCHLAG_R = pose({ root = { -10, 24, 0 }, ra = { 70, 0, -20 }, la = { -20, 0, -40 }, rb = { 24, 0, 12 }, lb = { -22, 0, -12 }, kopf = { 4, -22, 0 }, tief = { 0.2 }, pin = { -10, 0, 0 } })
local SCHLAG_L = pose({ root = { 4, -26, 0 }, ra = { 140, 0, 50 }, la = { 60, 0, 10 }, rb = { 12, 0, 12 }, lb = { -14, 0, -12 }, kopf = { 4, 24, 0 }, tief = { 0.1 }, pin = { 20, 0, 0 } })
local WEIT = pose({ root = { 10, 0, 0 }, ra = { 90, 0, 84 }, la = { 90, 0, -84 }, rb = { 12, 0, 14 }, lb = { -12, 0, -14 }, kopf = { 10, 0, 0 }, tief = { 0.15 }, pin = { 60, 0, 0 } })
local KLATSCH = pose({ root = { -12, 0, 0 }, ra = { 96, 0, -26 }, la = { 96, 0, 26 }, rb = { 22, 0, 10 }, lb = { -22, 0, -10 }, kopf = { 4, 0, 0 }, tief = { 0.25 }, pin = { 80, 0, 0 } })
local FANGEN = pose({ root = { 4, -10, 0 }, ra = { 20, 0, 26 }, la = { 130, 0, -20 }, rb = { 6, 0, 8 }, lb = { -8, 0, -8 }, kopf = { 12, 8, 0 }, pin = { 60, 0, 0 } })
local ZEIGT = pose({ root = { 0, -10, 0 }, ra = { 24, 0, 34 }, la = { 96, 0, -34 }, rb = { 4, 0, 8 }, lb = { -6, 0, -8 }, kopf = { -4, 10, 6 }, pin = { 50, 0, 0 } })
local HUTHIN = pose({ root = { 0, 10, 0 }, ra = { 74, 0, -18 }, la = { 92, 0, -6 }, rb = { 6, 0, 8 }, lb = { -6, 0, -8 }, kopf = { -8, -8, 0 }, pin = { 60, 0, 0 } })
local VERBEUGEN = pose({ root = { -46, 0, 0 }, ra = { 60, 0, 70 }, la = { 86, 0, 46 }, rb = { 44, 0, 4 }, lb = { 46, 0, -4 }, kopf = { 6, 0, 0 }, tief = { 0.18 }, pin = { 40, 0, 0 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.15, WARTEN }, { 1.50, HUTGRIFF }, { 1.62, HUTGRIFF }, { GRIFF - 0.06, SCHNIPP }, { 2.02, SCHNIPP }, { 2.30, ZAUBERN }, { 2.92, ZAUBERN }, { STAB - 0.08, INHUT }, { STAB, INHUT }, { STAB + 0.22, STABHOCH }, { 3.85, STABHOCH },
	{ WURF - 0.08, AUSHOLEN }, { WURF, AUSHOLEN }, { WURF + 0.16, ZEIGEN }, { 5.6, ZEIGEN }, { RAD, RUFEN }, { HAND - 0.02, RUFEN }, { HAND + 0.22, AUFMARSCH }, { 8.66, AUFMARSCH }, { 8.86, SCHLAG_R }, { 9.24, SCHLAG_R }, { KARO, SCHLAG_L }, { HERZ - 0.1, SCHLAG_L },
	{ HERZ + 0.1, SCHLAG_R }, { KREUZ - 0.1, SCHLAG_R }, { KREUZ + 0.1, SCHLAG_L }, { JOKER - 0.1, SCHLAG_L }, { JOKER + 0.25, AUFMARSCH }, { SPREIZEN, AUFMARSCH }, { SPREIZEN + 0.4, WEIT }, { ZU - 0.14, WEIT }, { ZU, KLATSCH }, { 13.85, KLATSCH },
	{ ZURUECK, FANGEN }, { FAECHER, FANGEN }, { FAECHER + 0.35, ZEIGT }, { HUTAB - 0.1, ZEIGT }, { HUTAB + 0.25, HUTHIN }, { 17.10, HUTHIN }, { 17.50, VERBEUGEN }, { 99, VERBEUGEN },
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
	{ 0, 1.06, V(0, 11, 62), V(0, 7.5, 16), V(0, 11, 0), V(0, 7, -30), 60, 68, { 1.0, 1 } },
	{ 1.06, GRIFF + 0.12, V(3.4, 2.4, -8.8), V(1.7, 3.5, -6.6), V(0, 3.6, 0), V(0, 4.4, 0), 56, 50, { 1.35, 0.8 } },
	{ GRIFF + 0.12, STAB - 0.02, V(-4.6, 3.4, -7.4), V(-2.0, 6.2, -14.5), V(0, 3.7, 0), V(0, 7.4, 0), 56, 68, { 1.2, 0.8 } },
	{ STAB - 0.02, WURF - 0.10, V(1.9, 2.0, -7.2), V(2.8, 1.5, -8.8), V(0.5, 4.6, 0), V(0.5, 5.9, 0), 58, 64, { 1.3, 0.8 } },
	{ WURF - 0.10, HAUS + 0.05, V(5.4, 6.2, 10), V(4.0, 9.0, 1), V(0, 6, -30), V(0, 9, -62), 76, 84, { 1.1, 0.9 } },
	{ HAUS + 0.05, RAD, V(-44, 7, -40), V(-26, 15, -16), V(0, 8, -62), V(0, 23, -62), 74, 82, { 1.1, 1 } },
	{ RAD, 7.32, V(20, 74, -26), V(7, 94, -46), V(0, 14, -62), V(0, 0, -62), 66, 56, { 1.1, 1 } },
	{ 7.32, HAND, V(9, 5.4, -24), V(5.5, 3.6, -29), V(0, 2.4, -44), V(0, 1.2, -40.6), 64, 50, { 1.1, 0.8 } },
	{ HAND, 8.74, V(-6.5, 1.8, -13), V(-2.5, 1.4, -18), V(0, 8, 4), V(0, 14, 10), 78, 84, { 1.1, 0.9 } },
	{ 8.74, KARO - 0.02, V(-7, 10, 6), V(-15, 12, -8), V(0, 22, -62), V(-3, 15, -64), 80, 78, { 1.05, 1 } },
	{ KARO - 0.02, HERZ - 0.02, V(37, 4, -34), V(31, 7, -30), V(0, 11, -62), V(0, 14, -62), 78, 76, { 1.1, 1 } },
	{ HERZ - 0.02, KREUZ - 0.02, V(-24, 9, -20), V(-31, 15, -12), V(0, 15, -62), V(0, 18, -62), 80, 78, { 1.1, 1 } },
	{ KREUZ - 0.02, JOKER, V(13, 3, -20), V(17, 6, -12), V(0, 36, -62), V(0, 13, -62), 86, 80, { 1.1, 1 } },
	{ JOKER, JOKER + 0.62, V(-7, 4, -16), V(0, 6, -10), V(0, 24, -98), V(0, 29, -90), 82, 76, { 1.1, 1 } },
	{ JOKER + 0.62, SPREIZEN - 0.05, V(15, 31, -47), V(6, 34, -50), V(0, 34, -84), V(0, 33.5, -80), 70, 62, { 1.35, 0.9 } },
	{ SPREIZEN - 0.05, ZU - 0.10, V(7, 4.5, 6), V(-1, 8, 15), V(0, 24, -80), V(0, 20, -66), 76, 84, { 1.0, 0.9 } },
	{ ZU - 0.10, 14.1, V(-6, 8, -4), V(6, 14, 14), V(0, 18, -62), V(0, 20, -62), 76, 80, { 1.1, 1 } },
	{ 14.1, FAECHER, V(25, 15, -10), V(9, 7, -2), V(0, 22, -80), V(0, 13, -50), 78, 84, { 1.1, 0.9 } },
	{ FAECHER, HUTAB, V(-3.6, 3.6, -8.8), V(-2.2, 4.4, -7.0), V(-0.8, 4.1, 0), V(-0.9, 4.5, 0), 58, 50, { 1.3, 0.8 } },
	{ HUTAB, 17.28, V(3.4, 5.4, -7.6), V(2.0, 4.8, -8.6), V(-0.3, 3.6, -0.6), V(-0.2, 3.8, -0.4), 54, 52, { 1.3, 0.8 } },
	{ 17.28, 99, V(0, 4.0, -15), V(0, 7.6, -30), V(0, 5, 0), V(0, 9, 6), 58, 64, { 1.1, 1 } },
}
local STOESSE = { { GRIFF, 0.4, 9 }, { STAB + 0.2, 0.5, 8 }, { WURF + 0.1, 0.9, 6 }, { RAD, 0.8, 5 }, { KUGEL + 0.18, 0.5, 8 }, { HAND, 1.4, 4 }, { 8.98, 2.2, 5 }, { KARO, 2.0, 5 }, { HERZ + 0.12, 2.4, 5 }, { KREUZ + 0.2, 3.4, 5 }, { JOKER + 0.3, 2.0, 3 }, { ZU, 5.0, 3 } }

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
	local w = 0.35 * rampe(t, HAND, HAND + 0.5) * (if t < 8.74 then 1 else 0) + 0.5 * rampe(t, SPREIZEN, ZU) * (if t < ZU then 1 else 0)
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
	{ GRIFF, KLICK_TON, 1, 1.8 }, { FONTAENE, WUSCH_TON, 1.7, 1 }, { FONTAENE + 0.4, WUSCH_TON, 1.9, 0.8 }, { STAB + 0.15, KNALL_TON, 1.9, 0.7 }, { WURF + 0.1, WUSCH_TON, 1.2, 1.6 }, { HAUS, KLICK_TON, 1.2, 1 }, { HAUS + 0.4, KLICK_TON, 1.4, 1 }, { HAUS + 0.8, KLICK_TON, 1.6, 1 },
	{ RAD, WUSCH_TON, 0.7, 1.2 }, { KUGEL, KLICK_TON, 1.6, 1.4 }, { KUGEL + 0.18, KLICK_TON, 0.9, 1.8 }, { HAND, WUSCH_TON, 0.6, 1.4 }, { PIK, KNALL_TON, 1.4, 1.2 }, { KARO, KNALL_TON, 1.6, 1.2 }, { HERZ + 0.1, KNALL_TON, 1, 1.4 }, { KREUZ + 0.2, KNALL_TON, 0.6, 1.8 },
	{ JOKER + 0.3, KNALL_TON, 0.8, 1.4 }, { SPREIZEN, WUSCH_TON, 0.6, 1.4 }, { ZU, KNALL_TON, 0.45, 2 }, { ZURUECK, WUSCH_TON, 1.1, 1.2 }, { FAECHER, KLICK_TON, 1.5, 1.2 }, { VORHANG, WUSCH_TON, 0.5, 1.2 }, { 18.15, WUSCH_TON, 1.5, 1 }, { 18.66, KLICK_TON, 1.9, 1.4 },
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
	meine.Name = "JokerspielEffekte"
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
	-- Der Saal: zwölf Logenstücke im Kreis, Kuppel, Marmorboden, Kronleuchter, Vorhang
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local lampen: { Form } = {}
	local kron: { Form } = {}
	local spots: { { k: Karte, b: (CFrame, number, number) -> (), s: Sprite } } = {}
	local vorhang: { { f: Form, g: Form } } = {}
	local glitzer: { { f: Sprite, ort: Vector3, p: number } } = {}
	if mitBuehne then
		for i = 1, 12 do
			local cf = C(SAAL) * grad(0, i * 30 + 15, 0)
			table.insert(statisch, { f = form("rang_gold", "gold", nil, true), cf = cf })
			table.insert(statisch, { f = form("rang_rot", "samt", nil, true), cf = cf })
			table.insert(statisch, { f = form("rang_dunkel", "tapete", nil, true), cf = cf })
			lampen[i] = form("rang_licht", nil, RGB(255, 226, 160))
			lampen[i](basis * cf, eins(1), 0)
		end
		table.insert(statisch, { f = form("kuppel", "kuppel_t", nil, true), cf = C(SAAL) })
		table.insert(statisch, { f = form("parkett", "parkett_t", nil, true), cf = C(SAAL) * C(0, 0.07, 0) })
		for i, d in { { -66, -8, 7, 20 }, { 62, -26, 7.5, -34 }, { 64, -100, 9, 60 }, { -62, -110, 8, 12 } } do -- Riesenwürfel
			table.insert(statisch, { f = form("spielwuerfel", "wuerfel_t"), cf = C(d[1], d[3] * (if i % 2 == 0 then 1.0 else 1.0), d[2]) * grad(if i % 2 == 0 then 90 else 0, d[4], if i == 3 then 90 else 0), s = eins(d[3]) })
		end
		for i, d in { { -80, -50, 8 }, { -70, -36, 5 }, { 74, -48, 8 }, { 60, -4, 5 }, { -76, -90, 9 }, { 82, -76, 6 }, { -44, 26, 6 }, { 42, 18, 7 } } do
			table.insert(statisch, { f = form("jetons", "jeton_t"), cf = C(d[1], 0, d[2]) * grad(0, i * 40, 0), s = V(d[3], d[3] * (0.7 + 0.2 * (i % 3)), d[3]) })
		end
		kron = { form("luester", "gold"), form("luesterglas", nil, RGB(255, 240, 214), true), form("luesterlicht", nil, RGB(255, 232, 170)) }
		for i = 1, 5 do
			spots[i] = { k = karte("lichtstrahl", if i == 1 then RGB(255, 240, 206) elseif i % 2 == 0 then RGB(255, 190, 120) else RGB(255, 120, 150), 1), b = bodenbild("schein", if i == 1 then RGB(255, 236, 196) else RGB(255, 180, 120), 1), s = sprite("schein", RGB(255, 244, 214), 1.6) }
		end
		for i = 1, 2 do
			vorhang[i] = { f = form("vorhang", "vorhang_t", nil, true), g = form("fransen", "gold", nil, true) }
		end
		for i = 1, 40 do -- Staub im Scheinwerferlicht
			glitzer[i] = { f = sprite("schein", RGB(255, 226, 170), 1.4), ort = V(zufall(-16, 16), zufall(0.5, 16), zufall(-30, 10)), p = zufall(0, 6.28) }
		end
	end

	-- Zauberhut und Zauberstab
	local hut = { form("zylinder", "lack"), form("hutband", "samt"), form("hutloch", nil, RGB(10, 4, 12), true) }
	local hutlicht, hutfunkel = sprite("schein", GOLD, 1.6), {}
	for i = 1, 26 do
		hutfunkel[i] = sprite("funkel", if i % 3 == 0 then RGB(255, 246, 214) elseif i % 3 == 1 then GOLD else RGB(255, 130, 160), 1.8)
	end
	local stab = { form("stab", "lack"), form("stabgold", "gold"), form("stabjuwel", nil, RGB(255, 90, 130)), }
	local stabschein, stabfunkel = sprite("schein", RGB(255, 120, 150), 1.6), sprite("funkel", RGB(255, 236, 226), 2)
	local spur = {}
	for i = 1, 16 do
		spur[i] = karte("aura", if i % 2 == 0 then GOLD else RGB(255, 110, 150), 1.7)
	end

	-- 92 Spielkarten: erst Fontäne, dann Kartenhaus
	type Platz = { cf: CFrame, s: number, y: number }
	local plaetze: { Platz } = {}
	local boden_y = 0.35
	for _, e: { number } in { { 12, 17 }, { 9, 13 }, { 6, 8.6 }, { 3, 4.6 }, { 1, 0 } } do -- Stockwerke: Anzahl, Radius
		local n, r = e[1], e[2]
		for i = 1, n do
			local ring = C(0, boden_y, 0) * grad(0, i / n * 360 + n * 7, 0) * C(0, 0, r)
			for s = -1, 1, 2 do
				table.insert(plaetze, { cf = ring * C(s * 1.87, 4.62, 0) * grad(0, 0, s * 22) * grad(0, 90, 0), s = 7.1, y = boden_y })
			end
			if n > 1 then
				table.insert(plaetze, { cf = ring * C(0, 9.42, 0) * grad(90, 0, 0) * grad(0, 0, 90), s = 6.6, y = boden_y + 5 })
			end
		end
		boden_y += 9.6
	end
	local karten: { { f: Form, p: Platz, a: number, v: number, h: number, d: Vector3, h0: number } } = {}
	local SORTEN = { "k_pik", "k_herz", "k_karo", "k_kreuz", "k_joker" }
	for i, p in plaetze do
		karten[i] = { f = form("spielkarte", SORTEN[if i % 13 == 0 then 5 else i % 4 + 1]), p = p, a = zufall(0, 6.28), v = zufall(14, 40), h = zufall(16, 46), d = V(zufall(-500, 500), zufall(-400, 400), zufall(-500, 500)), h0 = (i * 0.618034) % 1 }
	end

	-- Roulette
	local rad = { form("rad", "rad_t", nil, true), form("radgold", "gold"), form("kugel", nil, RGB(255, 252, 244)) }
	local radlicht, kugelschein, treffer = bodenbild("deko", GOLD, 1.8), sprite("schein", RGB(255, 240, 200), 1.4), { sprite("strahlen", GOLD, 1.8), sprite("funkel", RGB(255, 250, 226), 2.2) }

	-- Fünf Riesenkarten
	local riesen = {}
	for i, n in { "gross_pik", "gross_karo", "gross_joker", "gross_herz", "gross_kreuz" } do
		riesen[i] = { v = form("grosskarte", n), h = form("grossrueck", "gross_ruecken", nil, true), schein = karte("aura", if i == 3 then LILA else GOLD, 1.4), staub = bodenbild("ring", RGB(255, 226, 170), 1.4) }
	end
	-- Pik: Klingenregen
	local klingen = {}
	for i = 1, 26 do
		local a = i * 2.39996
		local r = 5 + 23 * math.sqrt(i / 26)
		klingen[i] = { k = form("pikklinge", "klinge_t"), g = form("pikgriff", "lack"), h = form("pikgold", "gold"), l = karte("aura", RGB(150, 150, 255), 1.6), ort = V(math.sin(a) * r, 0, math.cos(a) * r), t0 = PIK + zufall(0, 0.30), n = V(zufall(-16, 16), i * 77, zufall(-16, 16)), s = zufall(2.6, 4.2), ring = bodenbild("ring", RGB(190, 180, 255), 1.5) }
	end
	-- Karo: Kristalle aus dem Boden
	local kristalle = {}
	for i = 1, 16 do
		kristalle[i] = { f = form("kristall", if i % 3 == 0 then "topas" else "rubin"), a = i / 16 * 6.283, r = if i % 2 == 0 then 24 else 30, s = zufall(6, 10), t0 = KARO + 0.02 * i, g = sprite("funkel", RGB(255, 210, 190), 2) }
	end
	-- Herz: flammendes Herz
	local flammen = { sprite("flammenherz", RGB(255, 90, 40), 2), sprite("flammenherz", RGB(255, 60, 110), 2.2), sprite("strahlen", RGB(255, 170, 160), 1.5) }
	local grossherz = form("s_herz", "herz_t")
	local herzen = {}
	for i = 1, 14 do
		herzen[i] = { f = form("s_herz", "herz_t"), a = i / 14 * 6.283, h = zufall(10, 34), v = zufall(26, 52), s = zufall(1.2, 2.6) }
	end
	-- Kreuz: Riesenstempel
	local stempel = form("s_kreuz", "kreuz_t")
	local stempelrand = sprite("schein", GRUEN, 1.4)
	local druck = {}
	for i = 1, 7 do
		druck[i] = bodenbild(if i % 3 == 0 then "deko" else "ring", ({ RGB(255, 226, 170), RGB(255, 80, 110), GOLD, GRUEN, WEISS, LILA, GOLD })[i], 1.7)
	end
	local staub = {}
	for i = 1, 20 do
		staub[i] = sprite("dunst", if i % 2 == 0 then RGB(255, 214, 170) else RGB(255, 170, 170), 1)
	end

	-- Der Joker
	local gesicht = {
		{ form("j_gesicht", "gesicht"), 0 }, { form("j_zahn_o", "handschuh"), 0 }, { form("j_augen", nil, RGB(255, 224, 90)), 0 }, { form("j_pupille", nil, RGB(30, 4, 20), true), 0 }, { form("j_schlund", nil, RGB(70, 0, 24), true), 0 },
		{ form("j_hut_r", "samt_r"), 0 }, { form("j_hut_s", "samt_s"), 0 }, { form("j_hut_m", "samt_l"), 0 }, { form("j_schellen", "gold"), 0 }, { form("j_kragen_r", "samt_r"), 0 }, { form("j_kragen_s", "samt_s"), 0 }, { form("j_kragen_g", "gold"), 0 },
		{ form("j_kiefer", "gesicht"), 1 }, { form("j_zahn_u", "handschuh"), 1 },
	} :: { { any } }
	local augenlicht = { sprite("schein", RGB(255, 210, 70), 1.8), sprite("schein", RGB(255, 210, 70), 1.8) }
	local jokerlicht = { sprite("sonne", RGB(255, 90, 120), 1.2), sprite("sonne", GOLD, 1.0), sprite("schein", LILA, 1.3) }
	local haende = {}
	for i, n in { "hand_l", "hand_r" } do
		haende[i] = { form(n, "handschuh"), form("aermel", if i == 1 then "samt_s" else "samt_r"), form("aermelgold", "gold") }
	end

	-- Applaus: Konfetti, Münzen, Feuerwerk
	local blitz, strahlenE = sprite("schein", RGB(255, 236, 206), 2.2), sprite("strahlen", RGB(255, 230, 180), 1.9)
	local BUNT = { RGB(255, 60, 90), GOLD, RGB(90, 210, 255), LILA, RGB(90, 235, 150), RGB(255, 245, 230) }
	local konfetti = {}
	for i = 1, 170 do
		local a = i * 2.39996
		local p = teil(BLOCK, V(1.1, 0.08, 0.7), BUNT[i % 6 + 1])
		p.Transparency = 1
		konfetti[i] = { p = p, a = a, v = zufall(8, 62), h = zufall(30, 86), w = zufall(0, 6.28), d = zufall(200, 620) }
	end
	local muenzen = {}
	for i = 1, 44 do
		muenzen[i] = { f = form("muenze", "gold"), a = i * 2.39996, v = zufall(12, 48), h = zufall(26, 64), d = zufall(400, 900), s = zufall(1.6, 3) }
	end
	local feuerwerk = {}
	for i, d in { { -46, 52, -92, 0.10 }, { 44, 58, -100, 0.32 }, { -20, 70, -110, 0.55 }, { 26, 64, -70, 0.80 }, { -54, 60, -50, 1.0 } } do
		local l = {}
		for j = 1, 20 do
			l[j] = sprite("funkel", if j % 4 == 0 then WEISS else BUNT[i], 1.9)
		end
		feuerwerk[i] = { ort = V(d[1], d[2], d[3]), t0 = ZU + d[4], l = l, blitz = sprite("schein", BUNT[i], 1.8) }
	end
	local beute = {} -- aus den Gegnern werden Spielkarten
	for i = 1, 7 do
		beute[i] = { f = form("spielkarte", if i == 4 then "k_joker" else "k_gegner"), g = sprite("funkel", GOLD, 1.8) }
	end
	local schluss = { form("grosskarte", "gross_joker"), form("grossrueck", "gross_ruecken", nil, true) }
	local schlussglanz, schlusslicht = sprite("funkel", RGB(255, 252, 230), 2.4), sprite("sonne", GOLD, 1.3)
	local schatten = bodenbild("schein", RGB(20, 4, 10), 1)
	local stern_ = bodenbild("deko", GOLD, 1.5)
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
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1, schatten = bodenbild("schein", RGB(24, 6, 12), 1) }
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
	local WEG = C(0, -400, 0)
	-- Rouletterad: läuft an und bleibt mit dem Stern vorne stehen
	local function radWinkel(t: number): number
		local x = rampe(t, RAD - 0.15, KUGEL + 0.12)
		return 900 * (if x < 0.25 then 1.6 * x * x / 0.25 * 0.5 else 0.2 + 0.8 * (1 - (1 - (x - 0.25) / 0.75) ^ 2.2))
	end
	local function radLage(t: number): CFrame
		return basis * C(0, 0.25, FERN) * grad(0, radWinkel(t), 0)
	end
	local function licht_(t: number): number -- 1 = Saal hell, 0 = nur noch Scheinwerfer
		return 1 - 0.75 * rampe(t, GRIFF, GRIFF + 0.12) * (1 - rampe(t, ZU, ZU + 0.1))
	end

	local gebaut = false
	local function zeichneSaal(t: number)
		if not mitBuehne then
			return
		end
		if not gebaut then
			gebaut = true
			for _, s in statisch do
				s.f(basis * s.cf, s.s or eins(1), 0)
			end
		end
		local hell = licht_(t)
		for i, l in lampen do -- Lauflicht rund um die Logen
			local an = 0.5 + 0.5 * math.sin(t * (if t > ZU then 16 else 5) - i * 1.05)
			l(basis * C(SAAL) * grad(0, i * 30 + 15, 0), eins(1), 0, 0, RGB(130, 60, 40):Lerp(RGB(255, 232, 176), (0.35 + 0.65 * an) * (0.35 + 0.65 * hell)))
		end
		local kl = basis * C(0, 58, 8) * grad(1.5 * math.sin(t * 0.9), t * 3, 1.5 * math.cos(t * 0.7))
		kron[1](kl, eins(4.2), 0)
		kron[2](kl, eins(4.2), 0)
		kron[3](kl, eins(4.2), 0, 0, RGB(150, 90, 50):Lerp(RGB(255, 238, 190), 0.3 + 0.7 * hell))
		local spieler = V(0, 0, 0)
		local ziele = {
			{ V(-6, 74, 26), spieler, 15 }, { V(-52, 70, -24), V(-10 * math.sin(t * 0.8), 0, FERN + 6 * math.sin(t)), 34 }, { V(52, 70, -24), V(10 * math.sin(t * 0.7 + 1), 0, FERN - 6 * math.sin(t * 1.1)), 34 },
			{ V(-60, 66, -110), V(-22 + 10 * math.sin(t * 0.9), 0, -92), 34 }, { V(60, 66, -110), V(22 + 10 * math.sin(t * 0.8 + 2), 0, -92), 34 },
		} :: { { any } }
		for i, z in ziele do
			local an = if i == 1 then rampe(t, 0.15, 0.35) elseif i <= 3 then 0.55 + 0.45 * rampe(t, GRIFF, GRIFF + 0.15) else rampe(t, GRIFF, GRIFF + 0.2)
			local s = spots[i]
			local a, b = basis * (z[2] :: Vector3), basis * (z[1] :: Vector3)
			s.k(achse(a, b), (z[3] :: number) * 1.9, (b - a).Magnitude, 1 - (if i == 1 then 0.26 else 0.17) * an)
			s.b(basis * C(z[2] :: Vector3) * C(0, 0.20 + 0.02 * i, 0), (z[3] :: number) * 1.2, 1 - (if i == 1 then 0.50 else 0.34) * an)
			s.s(b, 7, 1 - 0.75 * an, 0)
		end
		for _, g in glitzer do
			local p = g.ort + V(1.5 * math.sin(t * 0.4 + g.p), (t * 0.5 + g.p) % 3, 1.5 * math.cos(t * 0.5 + g.p))
			g.f(basis * p, 0.16 + 0.08 * math.sin(t * 3 + g.p), 0.35, 0)
		end
		-- der Vorhang: am Anfang auf, am Ende zu
		local auf = weich(rampe(t, 0.10, 0.95))
		local zu = raus(rampe(t, VORHANG, VORHANG + 0.62))
		for i, v in vorhang do
			local s = if i == 1 then 1 else -1
			local ende = t > VORHANG - 0.05
			local da = t < 1.05 or ende
			local offen = if ende then 1 - zu else auf
			local breite = mix(74, 13, offen)
			local weht = 1 + 0.05 * math.sin(t * 9) * (if ende then 1 - rampe(t, VORHANG + 0.6, VORHANG + 1.1) else 1)
			-- der Saum liegt außen fest, die Mitte wandert
			local cf = if ende then basis * C(0, 0, -9.5) * grad(0, 180, 0) else basis * C(0, 0, 27)
			local lage = cf * C(s * 73, -0.5, 0) * (if s > 0 then grad(0, 180, 0) else CFrame.identity)
			v.f(if da then lage else WEG, V(breite, 78, 40 * weht), if da then 0 else 1)
			v.g(if da then lage else WEG, V(breite, 70, 40 * weht), if da then 0 else 1)
		end
	end

	-- Hut: auf dem Kopf, in der Hand, wieder auf dem Kopf, zur Verbeugung gezogen
	local function hutLage(t: number, kopf_: CFrame, hand: CFrame): CFrame
		local auf = kopf_ * C(0, 0.40, 0) * grad(-3, 0, 5)
		local hoch = hand * C(0, -0.35, 0) * grad(90, 0, 0) * C(0, -1.25, 0) -- Öffnung zeigt aus der Hand nach oben
		local w = rampe(t, 1.56, GRIFF - 0.04) * (1 - rampe(t, 3.72, 3.98)) + rampe(t, HUTAB - 0.02, HUTAB + 0.22)
		local x = weich(math.min(w, 1))
		-- in der Hand steht er kopfüber und gerade
		local p = hand * V(0, -1.05, 0)
		local vor = basis.LookVector
		local steht = CFrame.fromMatrix(p + V(0, 1.15, 0), vor:Cross(V(0, -1, 0)), V(0, -1, 0))
		if t > HUTAB and t > 17.25 then
			local y = weich(rampe(t, 17.25, 17.5))
			steht = steht:Lerp(hoch, y)
		end
		return auf:Lerp(steht, x) * C(0, 0.6 * math.sin(math.pi * x), 0)
	end

	local function fontaene(i: number, t: number, quelle: Vector3): (CFrame, number) -- Kartenwirbel um den Spieler
		local k = karten[i]
		local u = t - (FONTAENE + i * 0.0095)
		if u <= 0 then
			return C(quelle), 0
		end
		local x = raus(rampe(u, 0, 0.75))
		local a = i * 0.41 + u * 2.6
		local r = mix(0.1, 3.4 + 1.9 * k.h0 + 0.5 * math.sin(t * 2 + i), x)
		local mitte = V(quelle.X, 0, quelle.Z):Lerp(basis * V(0, 0, 0), x)
		local y = mix(quelle.Y - (basis * V(0, 0, 0)).Y, 0.8 + 12.5 * k.h0, x) + 2.2 * math.sin(math.pi * rampe(u, 0, 0.75))
		local p = V(mitte.X, (basis * V(0, 0, 0)).Y + y, mitte.Z) + basis.Rotation * V(math.sin(a) * r, 0, math.cos(a) * r)
		local dreh = basis.Rotation * grad(0, math.deg(a) + 180, 0) * grad(14 * math.sin(t * 3 + i), 0, 22) * grad(0, 900 * (1 - x) + 40 * math.sin(t * 2.2 + i * 2), 0)
		return C(p) * dreh, 0.95 * rampe(u, 0, 0.1)
	end

	local function zeichneKarten(t: number, quelle: Vector3)
		local rl = radLage(t)
		for i, k in karten do
			if t < FONTAENE or t > 14.6 then
				k.f(WEG, eins(0.1), 1)
				continue
			end
			local cf, s = fontaene(i, t, quelle)
			local start = WURF + 0.10 + 0.0042 * i
			local an = HAUS + 0.05 + (i / #karten) ^ 0.85 * 1.22
			if t > start then
				local von, vs = fontaene(i, start, quelle)
				local x = rampe(t, start, an)
				local e = weich(x)
				local nach = rl * k.p.cf
				local um = math.sin(math.pi * x)
				local bogen = V(math.sin(i * 1.7 + x * 5) * 7, 7 + 5 * k.h0, math.cos(i * 1.7 + x * 5) * 7) * um
				local fall = math.max(0, 1 - (t - an) / 0.12) * (if x >= 1 then 1 else 0)
				cf = C(von.Position:Lerp(nach.Position, e) + basis.Rotation * bogen) * von.Rotation:Lerp(nach.Rotation, rein(x)) * grad(0, 720 * (1 - e), 0) * C(0, 0.25 * fall, 0)
				s = mix(vs, k.p.s, rein(x)) * (1 + 0.10 * fall)
			end
			-- das Riesenkreuz zerdrückt das Haus
			local b = t - (KREUZ + 0.20 + 0.05 * (1 - k.p.y / 46))
			if b > 0 then
				local ab = rl * k.p.cf
				local rauswaerts = rl:PointToObjectSpace(ab.Position)
				local flach = V(rauswaerts.X, 0, rauswaerts.Z)
				local ri = (if flach.Magnitude > 0.5 then flach.Unit else V(math.sin(k.a), 0, math.cos(k.a))) + V(math.sin(k.a), 0, math.cos(k.a)) * 0.35
				local dauer = 0.35 + 0.02 * k.h
				local u = math.min(b, dauer)
				local boden = math.max(ab.Position.Y - basis.Position.Y, 0.2)
				local y = math.max(boden * (1 - rampe(u, 0, dauer * 0.8)) + k.h * 0.5 * u * (1 - u / dauer) * 2, 0.15 + 0.004 * i)
				local ort = V(ab.Position.X, basis.Position.Y + y, ab.Position.Z) + (rl.Rotation * ri) * (k.v * raus(u / dauer) * 0.9)
				local liegt = basis.Rotation * grad(0, i * 47, 0) * grad(if i % 2 == 0 then 90 else -90, 0, 0)
				cf = C(ort) * (ab.Rotation * grad(k.d.X * u, k.d.Y * u, k.d.Z * u)):Lerp(liegt, weich(rampe(b, dauer * 0.6, dauer)))
				s = k.p.s * mix(1, 0.8, rampe(b, 0, dauer))
			end
			local e = t - ZU -- der Klatscher fegt alles weg
			local tr = 0
			if e > 0 then
				local ri = basis:PointToObjectSpace(cf.Position) - V(0, 0, FERN)
				local flach = V(ri.X, 0, ri.Z)
				flach = if flach.Magnitude > 0.5 then flach.Unit else V(0, 0, 1)
				cf = (cf + basis.Rotation * (flach * (70 * e) + V(0, (24 + k.h) * e - 34 * e * e, 0))) * grad(k.d.X * e, k.d.Y * e, k.d.Z * e)
				tr = rampe(e, 0.7, 1.2)
			end
			k.f(cf, eins(s), tr)
		end
	end

	local function zeichneStab(t: number, hand: CFrame, quelle: Vector3)
		local da = t > STAB - 0.03
		local cf = hand
		local kommt = rampe(t, STAB - 0.02, STAB + 0.10)
		for i, f in stab do
			f(if da then cf * C(0, 0.35, 0) else WEG, eins(mix(0.4, 1, kommt)), if da then 0 else 1, 0, if i == 3 then RGB(255, 90, 130):Lerp(RGB(255, 240, 240), 0.5 + 0.5 * math.sin(t * 9)) else nil)
		end
		local spitze = cf * V(0, 2.70, 0)
		local blinkt = 0
		for _, z in { STAB + 0.24, WURF + 0.12, RAD, HAND + 0.1, 8.86, KARO, HERZ + 0.05, KREUZ + 0.05, JOKER + 0.2 } do
			if t > z - 0.05 then
				blinkt = math.max(blinkt, math.exp(-math.max(t - z, 0) * 6))
			end
		end
		stabschein(spitze, 1.8 + 7 * blinkt, if da then 0.45 - 0.3 * blinkt else 1, 0)
		stabfunkel(spitze, 1.2 + 6 * blinkt + 0.3 * math.sin(t * 13), if da then 0.1 else 1, t * 50)
		-- Funken fallen aus dem Hut und vom Stab
		local ausHut = t > GRIFF and t < 3.7
		for i, f in hutfunkel do
			local x = ((t - GRIFF) * 1.3 + i * 0.381) % 1
			local a = i * 2.39996
			local los = ausHut and t - GRIFF > x / 1.3
			local vom = if los then quelle else spitze
			local ziel = if los then V(math.sin(a) * 2.2 * x, 4.6 * x - 2.4 * x * x, math.cos(a) * 2.2 * x) else V(math.sin(a) * 1.3 * x, -2.8 * x * x, math.cos(a) * 1.3 * x)
			f(vom + basis.Rotation * ziel, 0.75 * (1 - x) + 0.05, if (los or (da and t < 17.2)) then 0.1 + 0.9 * x * x else 1, i * 40)
		end
		hutlicht(quelle, 3.2 + 0.5 * math.sin(t * 14), if ausHut then 0.35 else 1, 0)
		-- Wurfspur vom Stab zu den Gegnern
		for i, k in spur do
			local a = i * 0.7 + t * 5
			local u = t - WURF - 0.10 - 0.02 * (i % 5)
			local x, y = rampe(u, 0, 0.55), rampe(u, 0.16, 0.75)
			local function punkt(q: number): Vector3
				local ziel = basis * V(17 * math.sin(i * 1.3), 6 + 14 * ((i * 0.618) % 1), FERN + 17 * math.cos(i * 1.3))
				return spitze:Lerp(ziel, q) + basis.Rotation * V(4 * math.sin(a + q * 6), 5 * math.sin(math.pi * q) + 3 * math.cos(a + q * 6), 0) * math.sin(math.pi * q)
			end
			if x > 0 and y < 1 then
				local p, q = punkt(y), punkt(math.max(x, y + 0.02))
				k(achse(p, q), 1.7, (q - p).Magnitude, 0.25 + 0.5 * y)
			else
				k(WEG, 0.1, 0.1, 1)
			end
		end
	end

	local function zeichneRad(t: number)
		local auf = weich(rampe(t, RAD - 0.28, RAD + 0.05)) * (1 - rampe(t, 14.5, 14.9))
		local rl = radLage(t)
		local s = V(math.max(auf, 0.01), 1, math.max(auf, 0.01))
		rad[1](if auf > 0 then rl else WEG, s, if auf > 0 then 0 else 1)
		rad[2](if auf > 0 then rl else WEG, s, if auf > 0 then 0 else 1)
		radlicht(basis * C(0, 0.55, FERN) * grad(0, -t * 40, 0), 74, if t > RAD - 0.3 and t < 8.4 then 0.55 + 0.45 * rampe(t, 7.9, 8.4) else 1)
		-- die Kugel läuft gegen das Rad und springt ins goldene Feld
		local x = rampe(t, RAD, KUGEL)
		local w = math.rad(radWinkel(t) + 180) -- hier steht das goldene Feld
		local e = t - KUGEL
		local winkel = if e < 0 then math.rad(radWinkel(KUGEL) + 180) + (1 - x) ^ 1.7 * 26 + 0.35 * (1 - rampe(t, KUGEL - 0.3, KUGEL)) else w
		local r = mix(27.2, 21.7, rein(rampe(t, KUGEL - 0.35, KUGEL)))
		local y = 1.5 + (if e < 0 then 1.4 * math.abs(math.sin(rampe(t, KUGEL - 0.35, KUGEL) * math.pi * 2)) else 2.2 * math.abs(math.sin(e * 15)) * math.exp(-e * 9)) - 0.35 * rampe(t, KUGEL - 0.1, KUGEL)
		local ort = basis * V(math.sin(winkel) * r, y, FERN + math.cos(winkel) * r)
		local da = t > RAD and t < ZU
		rad[3](if da then C(ort) else WEG, eins(0.95), if da then 0 else 1)
		kugelschein(ort, 5, if da and t < 8.3 then 0.45 else 1, 0)
		local z = t - KUGEL - 0.16
		treffer[1](ort, 5 + 34 * raus(rampe(z, 0, 0.45)), if z > 0 and z < 0.45 then 0.1 + 0.9 * z / 0.45 else 1, 20)
		treffer[2](ort, 9 * (1 - rampe(z, 0, 0.5)) + 1.5, if z > -0.02 and t < 8.3 then 0.05 else 1, t * 60)
	end

	-- Riesenkarten: erst als Fächer hinter dem Spieler, dann schlagen sie um die Gegner ein
	local PLATZ = { { -36, -80, 28 }, { 37, -78, -28 }, { 0, FERN - 36, 0 }, { -44, -46, 62 }, { 45, -44, -62 } }
	local AB = { PIK - 0.24, KARO - 0.24, JOKER, HERZ - 0.24, KREUZ - 0.24 }
	local function zeichneRiesen(t: number)
		for i, k in riesen do
			local da = t > HAND - 0.02 and t < (if i == 3 then FAECHER + 0.2 else 14.75)
			if not da then
				k.v(WEG, eins(1), 1)
				k.h(WEG, eins(1), 1)
				k.schein(WEG, 1, 1, 1)
				k.staub(WEG, 1, 1)
				continue
			end
			local r = raus(rampe(t, HAND - 0.02 + 0.04 * i, HAND + 0.32 + 0.04 * i))
			local f = (i - 3) * 23 * schwung(rampe(t, HAND + 0.16, HAND + 0.56))
			local s = 19
			local hoch = basis * C(0, mix(-34, -5, r), 17 + 0.35 * i) * grad(-7, 0, 0) * grad(0, 0, f) * C(0, 23, 0) * grad(0, 180 * (1 - weich(rampe(t, 8.26 + 0.04 * i, 8.48 + 0.04 * i))), 0)
			local pl = PLATZ[i]
			local gr = if i == 3 then 38 else 23
			local steht = basis * C(pl[1], gr * 0.70, pl[2]) * grad(0, 180 + pl[3], 0) * grad(if i == 3 then 0 else -4, 0, 0)
			local x = rampe(t, AB[i], AB[i] + (if i == 3 then 0.42 else 0.26))
			local e = rein(x)
			local cf = hoch:Lerp(steht, e) + V(0, (if i == 3 then 46 else 34) * math.sin(math.pi * x), 0)
			cf *= grad(0, 720 * (1 - e) * (if x > 0 then 1 else 0), 0)
			if x > 0 and x < 1 then
				s = mix(19, gr, e)
			elseif x >= 1 then
				s = gr
				local w = t - AB[i] - 0.26
				cf *= grad(3 * math.sin(w * 30) * math.exp(-w * 7), 0, 0)
			end
			local um = rampe(t, ZU + 0.05 + 0.03 * i, ZU + 0.85)
			if i ~= 3 and um > 0 then -- vom Klatscher umgeworfen
				cf = basis * C(pl[1], 0.3, pl[2]) * grad(0, 180 + pl[3], 0) * grad(92 * rein(um), 0, 0) * C(0, gr * 0.7, 0)
			end
			if i == 3 and t > ZURUECK + 0.25 then -- die Jokerkarte fliegt klein zurück in die Hand
				local z = weich(rampe(t, ZURUECK + 0.25, FAECHER + 0.1))
				cf = cf:Lerp(basis * C(-1.2, 5.2, -1.4), z) * grad(0, 1080 * z, 0) + V(0, 14 * math.sin(math.pi * z), 0)
				s = mix(gr, 0.8, z)
			end
			k.v(cf, eins(s), 0)
			k.h(cf, eins(s), 0)
			local w = t - AB[i] - (if i == 3 then 0.42 else 0.26)
			k.staub(basis * C(pl[1], 0.5, pl[2]), 8 + 60 * raus(rampe(w, 0, 0.5)), if w > 0 and w < 0.5 then 0.2 + 0.8 * w / 0.5 else 1)
			local fuss, kopf_ = cf * V(0, -0.7 * s, 0.4), cf * V(0, 0.7 * s, 0.4)
			k.schein(achse(fuss, kopf_ + V(0, 0.1, 0)), s * 1.9, s * 1.9, if x >= 1 and t < 13.9 then 0.35 + 0.65 * rampe(w, 0, 0.4) else (if x > 0 then 1 else 0.86))
		end
	end

	local function zeichneAngriffe(t: number)
		for i, k in klingen do
			local x = rampe(t, k.t0 - 0.16, k.t0)
			local da = x > 0 and t < KREUZ + 0.5
			local s = k.s * (1 - rampe(t, KREUZ + 0.2, KREUZ + 0.5))
			local steckt = basis * C(k.ort.X, 1.7 * k.s, k.ort.Z + FERN) * grad(k.n.X, k.n.Y, k.n.Z)
			local zit = if x >= 1 then 7 * math.sin((t - k.t0) * 60) * math.exp(-(t - k.t0) * 9) else 0
			local cf = steckt * grad(zit, 0, zit * 0.6) * C(0, 80 * (1 - x), 0)
			k.k(if da then cf else WEG, eins(math.max(s, 0.01)), if da then 0 else 1)
			k.g(if da then cf else WEG, eins(math.max(s, 0.01)), if da then 0 else 1)
			k.h(if da then cf else WEG, eins(math.max(s, 0.01)), if da then 0 else 1)
			local e = rampe(t, k.t0, k.t0 + 0.3)
			local u = steckt * V(0, 2 * k.s, 0)
			k.l(achse(u, u + steckt.UpVector * 62), 2.4 * (1 - e), 62, if da and e < 1 then 0.2 + 0.8 * e else 1)
			k.ring(basis * C(k.ort.X, 0.62, k.ort.Z + FERN), 1 + 11 * raus(e), if e > 0 and e < 1 then 0.1 + 0.9 * e else 1)
		end
		for i, k in kristalle do
			local x = schwung(rampe(t, k.t0, k.t0 + 0.16)) * (1 - rein(rampe(t, KREUZ + 0.25, KREUZ + 0.55)))
			local da = x > 0.01 and t > k.t0
			local ort = V(math.sin(k.a) * k.r, 0, FERN + math.cos(k.a) * k.r)
			k.f(if da then basis * C(ort) * grad(0, i * 50, 0) * grad(-12, 0, 0) else WEG, V(k.s * 1.15, k.s * math.max(x, 0.01) * 1.25, k.s * 1.15), if da then 0 else 1)
			local g = rampe(t, k.t0, k.t0 + 0.4)
			k.g(basis * (ort + V(0, k.s * 1.8, 0)), 9 * (1 - g) + 2, if g > 0 and t < KREUZ then 0.15 + 0.5 * g else 1, i * 30)
		end
		local h = t - HERZ
		local x = rampe(h, 0, 0.16)
		local puls = 1 + 0.16 * math.sin(h * 34) * math.exp(-h * 3)
		local weg_ = rampe(h, 0.36, 0.56)
		local mitte = basis * V(0, 25, FERN + 18)
		for i, f in flammen do
			f(mitte, ({ 66, 52, 90 })[i] * schwung(x) * puls * (1 + 0.5 * weg_) * (1 + 0.04 * math.sin(t * 40 + i)), if h > 0 and weg_ < 1 then ({ 0.45, 0.30, 0.35 })[i] + 0.7 * weg_ else 1, 3 * math.sin(t * 20 + i))
		end
		grossherz(if h > 0 and weg_ < 1 then basis * C(0, 25, FERN + 20) * grad(-8, -44 + 12 * math.sin(h * 9), 0) else WEG, eins(19 * schwung(x) * puls * (1 - weg_) + 0.02), if h > 0 and weg_ < 1 then 0 else 1)
		for i, k in herzen do
			local u = h - 0.12
			local y = rampe(u, 0, 0.9)
			local da = u > 0 and y < 1
			local ort = V(math.sin(k.a) * (6 + k.v * u), 22 + k.h * u - 46 * u * u, FERN + math.cos(k.a) * (6 + k.v * u))
			k.f(if da then basis * C(ort) * grad(200 * u, i * 40 + 300 * u, 0) else WEG, eins(k.s * (1 - y * y) + 0.02), if da then 0 else 1)
		end
		-- der Kreuzstempel
		local z = t - KREUZ
		local f = rein(rampe(z, 0, 0.20))
		local hebt = rein(rampe(z, 0.42, 0.62))
		local prall = if z > 0.20 then math.abs(math.sin((z - 0.20) * 14)) * 3 * math.exp(-(z - 0.20) * 8) else 0
		local da = z > -0.02 and hebt < 1
		local y = mix(96, 16.4, f) + prall + 90 * hebt
		stempel(if da then basis * C(0, y, FERN) * grad(0, 30 * f, 0) else WEG, V(18, 18 * (if z > 0.2 and z < 0.3 then 0.88 else 1), 24), if da then 0 else 1)
		stempelrand(basis * V(0, y, FERN - 4), 74, if da then 0.5 else 1, 0)
		local ZEIT = { PIK + 0.02, KARO, HERZ + 0.12, KREUZ + 0.2, ZU, ZU + 0.06, ZU + 0.16 }
		for i, d in druck do
			local e = rampe(t, ZEIT[i], ZEIT[i] + (if i > 4 then 0.95 else 0.55))
			d(basis * C(0, 0.6 + 0.03 * i, FERN) * grad(0, i * 40, 0), 12 + (if i > 4 then 220 else 100) * raus(e), if e > 0 and e < 1 then 0.05 + 0.95 * e * e else 1)
		end
		for i, s in staub do
			local e1, e2 = t - KREUZ - 0.2, t - ZU
			local e = if e2 > 0 then e2 else e1
			local q = rampe(e, 0, 1.1)
			local a = i / 20 * 6.283
			local r = 14 + (if e2 > 0 then 62 else 34) * raus(q)
			s(basis * V(math.sin(a) * r, 4 + 7 * q, FERN + math.cos(a) * r), 16 + 22 * q, if e > 0 and q < 1 then (if e2 > 0 then 0.74 else 0.84) + 0.16 * q else 1, i * 50 + 40 * q)
		end
	end

	local function zeichneJoker(t: number)
		local u = t - JOKER - 0.42
		local raus_ = schwung(rampe(u, 0, 0.42))
		local rein_ = weich(rampe(t, ZURUECK - 0.1, ZURUECK + 0.35))
		local x = math.max(raus_ * (1 - rein_), 0)
		local da = u > 0 and rein_ < 1
		local lacht = rampe(u, 0.14, 0.24) * (1 - rampe(t, SPREIZEN + 0.55, ZU - 0.15)) + 0.8 * rampe(t, ZU + 0.25, ZU + 0.4)
		local schlag = math.abs(math.sin(t * 19))
		local vorne = rampe(t, SPREIZEN + 0.1, ZU) * (1 - rampe(t, 13.9, ZURUECK))
		local ort = V(1.2 * math.sin(t * 2.1), 33 - 1 * vorne + 1.6 * lacht * schlag, mix(FERN - 35, FERN - 17 + 6 * vorne, x))
		local neig = 10 + 12 * vorne - 9 * lacht * (1 - schlag)
		local kcf = basis * C(ort) * grad(0, 180, 0) * grad(0, 180, 0) * grad(neig, 4 * math.sin(t * 2.7), 7 * math.sin(t * 6.5) * lacht + 5 * math.sin(t * 1.7))
		local k = 17 * math.max(x, 0.01)
		local maul = 3 + lacht * (6 + 20 * schlag) + 24 * rampe(t, ZU - 0.12, ZU) * math.exp(-math.max(t - ZU, 0) * 5)
		local kiefer = kcf * C(0, -0.10 * k, -0.05 * k) * grad(maul, 0, 0) * C(0, 0.10 * k, 0.05 * k)
		for i, g in gesicht do
			local f: Form = g[1]
			f(if da then (if g[2] == 1 then kiefer else kcf) else WEG, eins(k), if da then 0 else 1)
		end
		local grell = rampe(t, SPREIZEN, SPREIZEN + 0.2) * (1 - rampe(t, 13.9, ZURUECK))
		for i, a in augenlicht do
			a(kcf * V((if i == 1 then 0.31 else -0.31) * k, 0.33 * k, 0.72 * k), (4 + 12 * grell) * (0.9 + 0.1 * math.sin(t * 40)), if da then 0.55 - 0.35 * grell else 1, 0)
		end
		local an = rampe(u, -0.05, 0.25) * (1 - rein_)
		local hinten = basis * V(0, 34, FERN - 34)
		jokerlicht[1](hinten, 150 * (0.4 + 0.6 * an), 1 - 0.42 * an, t * 14)
		jokerlicht[2](hinten, 104 * (0.4 + 0.6 * an), 1 - 0.38 * an, -t * 20)
		jokerlicht[3](hinten, 120 + 120 * math.max(0, 1 - math.abs(u) / 0.2), 1 - 0.55 * math.max(an, math.max(0, 1 - math.abs(u) / 0.2)), 0)
		-- die Hände: steigen auf, gehen weit auseinander, klatschen
		local h = schwung(rampe(t, SPREIZEN - 0.25, SPREIZEN + 0.25)) * (1 - rein_)
		local zu = rein(rampe(t, ZU - 0.14, ZU))
		local wieder = weich(rampe(t, 13.86, ZURUECK - 0.05))
		local hd = h > 0.01
		for i, l in haende do
			local s = if i == 1 then -1 else 1
			local weit = mix(20, 37, weich(rampe(t, SPREIZEN + 0.05, SPREIZEN + 0.55)))
			local abst = mix(mix(weit, 2.55, zu), 26, wieder)
			local hoehe = mix(mix(24, 15, zu), 25, wieder) + 2 * math.sin(t * 3 + i)
			local tiefe = mix(FERN - 26, FERN, math.max(zu, 0.5 * rampe(t, SPREIZEN, SPREIZEN + 0.5))) - 24 * rein_
			local kipp = mix(26, 8, zu) + 14 * wieder
			local cf = basis * C(s * abst, hoehe, tiefe) * grad(mix(-14, -6, zu), mix(-s * 58, 0, math.max(zu, 0)) * (1 - 0), 0) * grad(0, 0, -s * kipp)
			local g = 14.5 * math.max(h, 0.01)
			for _, f in l :: { Form } do
				f(if hd then cf else WEG, eins(g), if hd then 0 else 1)
			end
		end
	end

	local function zeichneApplaus(t: number)
		local e = t - ZU
		local m = basis * V(0, 18, FERN)
		blitz(m, 150, if e > 0 and e < 0.26 then 0.05 + 0.95 * e / 0.26 else 1, 0)
		strahlenE(m, 110 + 260 * math.max(e, 0), if e > 0 and e < 0.5 then 0.1 + 0.9 * e / 0.5 else 1, 14)
		for i, k in konfetti do
			local d = math.sqrt(math.max(e, 0))
			local u = math.max(e, 0)
			local r = k.v * (1 - math.exp(-u * 2.2))
			local steig = 18 + k.h * (1 - math.exp(-u * 2.6)) - 15 * u * (0.7 + 0.3 * math.sin(k.w))
			local da = e > 0 and steig > 0.3 and t < VORHANG + 0.7
			k.p.Transparency = if da then 0 else 1
			if da then
				k.p.CFrame = basis * C(math.sin(k.a) * r + 1.6 * math.sin(u * 3 + k.w), steig, FERN * (if i % 3 == 0 then 0.35 else 1) + math.cos(k.a) * r) * grad(k.d * u, k.d * 0.7 * u, 90 * d)
			end
		end
		for i, k in muenzen do
			local u = e - 0.02 * (i % 5)
			local y = 14 + k.h * u - 48 * u * u
			local da = u > 0 and y > 0.4
			k.f(if da then basis * C(math.sin(k.a) * k.v * u, y, FERN + math.cos(k.a) * k.v * u) * grad(k.d * u, i * 30, 0) else WEG, eins(k.s), if da then 0 else 1)
		end
		for _, f in feuerwerk do
			local u = t - f.t0
			local x = rampe(u, 0, 0.95)
			local ort = basis * f.ort
			f.blitz(ort, 40 * (1 - rampe(u, 0, 0.25)) + 1, if u > 0 and u < 0.25 then 0.2 else 1, 0)
			for j, s in f.l do
				local a, h = j * 2.39996, 1 - 2 * (j - 0.5) / 20
				local q = math.sqrt(1 - h * h)
				s(ort + basis.Rotation * V(math.sin(a) * q, h, math.cos(a) * q) * (24 * raus(x)) - V(0, 9 * x * x, 0), 7 * (1 - x) + 0.4, if x > 0 and x < 1 then x * x else 1, j * 30)
			end
		end
	end

	-- Aus den Gegnern werden Spielkarten: Flug in die Hand, Fächer, ab in den Hut
	local function zeichneBeute(t: number, hand: CFrame, quelle: Vector3)
		local blick = (workspace.CurrentCamera :: Camera).CFrame
		for i, k in beute do
			local start = ZU + 0.42
			if t < start or t > 17.3 then
				k.f(WEG, eins(1), 1)
				k.g(basis.Position, 0.1, 1, 0)
				continue
			end
			local a = i / 7 * 6.283
			local schweb = basis * C(math.sin(a) * 9, 15 + 2 * math.sin(t * 3 + i), FERN + 8 + 4 * math.cos(a)) * grad(12 * math.sin(t * 4 + i), 160 * (t - start) + i * 50, 0)
			local x = weich(rampe(t, 14.15 + 0.045 * i, 14.78 + 0.045 * i))
			-- Fächer: Drehpunkt in der Hand, Bild zeigt nach vorne
			local griff = hand * V(0, -1.0, 0)
			local vorn = CFrame.lookAt(griff, griff + basis.LookVector:Lerp((blick.Position - griff).Unit, 0.55), V(0, 1, 0))
			local weite = 15 * schwung(rampe(t, FAECHER + 0.12, FAECHER + 0.5)) * (1 - rampe(t, HUTAB - 0.12, HUTAB + 0.05))
			local f = vorn * grad(8, 0, (4 - i) * weite) * C(0, 0.82, -0.012 * i)
			local cf = if i == 4 and t < FAECHER + 0.08 then WEG else schweb:Lerp(f, x)
			if i ~= 4 then
				cf += V(0, 16 * math.sin(math.pi * x), 0)
				cf *= grad(0, 720 * x * (if x < 1 then 1 else 0), 0)
			end
			local s = mix(5.2, 1.02, x)
			-- eine nach der anderen springt in den Hut
			local z = rampe(t, HUTAB + 0.24 + 0.055 * i, HUTAB + 0.50 + 0.055 * i)
			if z > 0 then
				local p = cf.Position:Lerp(quelle, z) + V(0, 2.1 * math.sin(math.pi * z), 0)
				cf = C(p) * cf.Rotation * grad(360 * z, 0, 180 * z)
				s *= 1 - 0.6 * z
			end
			local da = z < 1
			k.f(if da then cf else WEG, eins(s), if da then 0 else 1)
			local g = rampe(t, start + 0.03 * i, start + 0.4 + 0.03 * i)
			k.g(schweb.Position, 12 * (1 - g) + 0.1, if g > 0 and g < 1 then 0.1 + g * 0.9 else 1, i * 30)
		end
	end

	-- Schlussbild: eine Jokerkarte wirbelt vor dem Vorhang ins Bild und funkelt
	local function zeichneSchluss(t: number)
		local x = rampe(t, 18.12, 18.52)
		local da = x > 0
		local cf = basis * C(mix(-16, 0, weich(x)), mix(-2, 7.6, schwung(x)), mix(-12, -18.5, x)) * grad(0, 1080 * (1 - raus(x)), mix(-120, 5, weich(x)) + 1.5 * math.sin(t * 4))
		for i, f in schluss do
			f(if da then cf else WEG, eins(5.6), if da then 0 else 1)
		end
		local e = rampe(t, 18.66, 19.12)
		schlussglanz(cf * V(0.75, 1.55, -0.5), 5 * math.sin(math.pi * e), if e > 0 and e < 1 then 0.02 else 1, 120 * e)
		schlusslicht(cf * V(0, 0, 0.6), 24, if da then 0.55 else 1, 0)
	end

	local function zeichnePuppen(t: number)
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
			local w = math.rad(radWinkel(t))
			local auf = weich(rampe(t, RAD - 0.28, RAD + 0.05)) * 0.35
			local dreh = CFrame.Angles(0, w, 0)
			local p = dreh * m
			local angst = 24 * weich(rampe(t, JOKER + 0.5, JOKER + 0.9))
			local huepf = 0
			for _, z in { PIK + 0.05, KARO, HERZ + 0.12, KREUZ + 0.22 } do
				local e = t - z
				if e > 0 and e < 0.4 then
					huepf = math.max(huepf, 2.2 * math.sin(math.pi * e / 0.4))
				end
			end
			local eng = 1 - 0.55 * rein(rampe(t, ZU - 0.12, ZU))
			local wackelt = 4 * math.sin(t * 11 + k.n * 2) * rampe(t, RAD, RAD + 0.3) * (1 - rampe(t, KUGEL, KUGEL + 0.3))
			local cf = welt * C(p.X * eng, s.Y + auf + huepf, p.Z * math.max(eng, 0.7) + FERN) * dreh * s.Rotation * grad(angst + wackelt, 0, wackelt)
			local da = t < ZU + 0.02
			for _, q in k.teile do
				local kopie: BasePart = q[2]
				kopie.Transparency = if da then (q[1] :: BasePart).Transparency else 1
				if da then
					kopie.CFrame = cf * q[3]
				end
			end
			k.schatten(welt * C(p.X * eng, 0.62, p.Z + FERN), 5, if da and t > GRIFF then 0.4 else 1)
		end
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
		local linkeHand = links.CFrame * C(0, if links.Name == "Left Arm" then 0 else 0.9, 0)
		zeichneSaal(t)
		local hcf = hutLage(t, kopfT.CFrame, linkeHand)
		for _, f in hut do
			f(hcf, eins(1.06), 0)
		end
		local quelle = hcf * V(0, 0.05, 0)
		zeichneKarten(t, quelle)
		zeichneStab(t, rechts.CFrame * C(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0) * grad(-90, 0, 0) * pin, quelle)
		zeichneRad(t)
		zeichneRiesen(t)
		zeichneAngriffe(t)
		zeichneJoker(t)
		zeichneApplaus(t)
		zeichneBeute(t, linkeHand, quelle)
		zeichneSchluss(t)
		zeichnePuppen(t)
		schatten(basis * C(0, 0.18, 0), 6, 0.4)
		stern_(basis * C(0, 0.14, 0) * grad(0, t * 12, 0), 20, 0.62)

		if eigene and cc then
			local hell_ = licht_(t)
			if mitBuehne then
				Lighting.Brightness = mix(1.25, 2.1, hell_)
				Lighting.Ambient = RGB(80, 48, 74):Lerp(RGB(176, 132, 118), hell_)
				Lighting.OutdoorAmbient = RGB(86, 54, 78):Lerp(RGB(188, 142, 124), hell_)
				Lighting.ColorShift_Top = RGB(40, 8, 24):Lerp(RGB(46, 24, 8), hell_)
			end
			local hell, kontrast, satt = 0, 0.20, 0.24
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { STAB + 0.24, 0.12, 9 }, { WURF + 0.12, 0.14, 7 }, { RAD, 0.12, 7 }, { KUGEL + 0.18, 0.14, 7 }, { PIK + 0.02, 0.18, 8 }, { KARO, 0.18, 8 }, { HERZ + 0.12, 0.20, 7 }, { KREUZ + 0.2, 0.22, 7 }, { JOKER + 0.42, 0.24, 6 }, { ZU + 0.05, 0.22, 4 } } do
				if t >= b[1] then
					hell += 0.65 * b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			-- Farbschnitte: jede Kartenfarbe blitzt einmal übers ganze Bild
			for _, b in { { PIK, RGB(170, 160, 255) }, { KARO - 0.02, RGB(255, 170, 90) }, { HERZ + 0.10, RGB(255, 90, 120) }, { KREUZ + 0.18, RGB(110, 255, 180) }, { ZU, RGB(255, 220, 120) } } :: { { any } } do
				local e = t - b[1]
				if e >= 0 and e < 0.035 then
					kontrast, satt, ton = 1.7, -1, b[2]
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
			bh = mix(bh, 0.5, rein(rampe(t, DAUER - 0.40, DAUER - 0.05)))
			if oben and unten then
				oben.Size = UDim2.fromScale(1, bh)
				unten.Size = UDim2.fromScale(1, bh)
			end
		end
	end

	local start = os.clock()
	local name = "Jokerspiel" .. tostring(start)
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
			warn("Jokerspiel:", fehler)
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
		warn("Jokerspiel konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (Steuerkreuz links) und Knopf auf dem Handy
ContextActionService:BindAction("Jokerspiel", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.DPadLeft)
ContextActionService:SetTitle("Jokerspiel", "Joker")
