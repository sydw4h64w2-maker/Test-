--!strict
-- Mitternachtsfeuer (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(14, 14, 36) -- Kontur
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
	haus1_wand = 0.10, haus2_wand = 0.10, haus3_wand = 0.10, haus1_dach = 0.10, haus2_dach = 0.10, haus3_dach = 0.10, haus1_schnee = 0.10, haus2_schnee = 0.10, haus3_schnee = 0.10, turm_wand = 0.10, turm_dach = 0.10, turm_schnee = 0.10, turm_gold = 0.08, zeiger = 0.08,
	laterne = 0.04, laternenschnee = 0.04, tanne = 0.06, schneemann = 0.06, schneemannteile = 0.03, moehre = 0.03, schneemannschal = 0.04, lunte = 0.05, moerser = 0.05,
	r_rumpf = 0.12, r_spitze = 0.12, r_gold = 0.10, r_stab = 0.10, r_seil = 0.05, lanze = 0.024, lanze_gold = 0.024, lanze_duese = 0.024, lanze_ring = 0.02, brille = 0.014, schalring = 0.02, schal = 0.02, brocken = 0.022, schirm = 0.03,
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
			p.Reflectance = if textur == "gold" then 0.20 elseif textur == "rakete_t" or textur == "blaustern" or textur == "streifen" then 0.06 else 0 -- Metall spiegelt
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
local LUNTE, AUS = 2.15, 3.40 -- der Funke läuft los, die Riesenrakete bricht aus dem Schnee
local DREI, ZWEI, EINS, NULL = 4.30, 5.00, 5.70, 6.40 -- Countdown bis Mitternacht
local WOLKEN, OBEN, BRILLE, STURZ = 7.50, 8.30, 8.95, 9.55 -- durch die Wolken, Flug im Mondlicht, Brille runter, Sturzflug
local STADT, VOGEL, SCHWEIF, JAHR = 11.45, 12.25, 13.25, 14.35 -- Himmel über der Stadt, der Feuervogel, er fliegt, die Jahreszahl
local LANDEN = 15.50
local FERN = -CFG.ENTFERNUNG
local DECKE = 300 -- Höhe der Wolkendecke
local GIPFEL = V(0, 540, FERN) -- hier explodiert die Rakete

local GOLD_L, ROT_L, BLAU_L = RGB(255, 206, 104), RGB(255, 84, 84), RGB(90, 170, 255)
local GRUEN_L, LILA_L, WEISS_L = RGB(104, 255, 150), RGB(214, 110, 255), RGB(255, 246, 226)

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
-- pin hält hier die Neigung der Lanze (x vor/zurück, z zur Seite)
local WARTEN = pose({ root = { 0, 10, 0 }, ra = { 42, 0, 18 }, la = { -10, 0, -14 }, rb = { 3, 0, 6 }, lb = { -5, 0, -9 }, kopf = { 6, -8, 0 }, pin = { 0, 0, -6 } })
local HEBEN = pose({ root = { 8, 16, 0 }, ra = { 128, 0, 16 }, la = { 24, 0, -36 }, rb = { 12, 0, 9 }, lb = { -14, 0, -10 }, kopf = { 14, -12, 0 }, pin = { -8, 0, -6 } })
local STOSS = pose({ root = { -14, 4, 0 }, ra = { 40, 0, 14 }, la = { -30, 0, -44 }, rb = { 22, 0, 12 }, lb = { -20, 0, -14 }, kopf = { -10, -2, 0 }, tief = { 0.34 }, pin = { 0, 0, -3 } })
local ZEIGEN = pose({ root = { -6, -14, 0 }, ra = { 34, 0, 22 }, la = { 92, 0, 6 }, rb = { 12, 0, 9 }, lb = { -14, 0, -12 }, kopf = { 0, 10, 0 }, tief = { 0.12 }, pin = { 0, 0, -8 } })
local SPANNEN = pose({ root = { -34, 10, 0 }, ra = { 20, 0, 26 }, la = { 44, 0, -16 }, rb = { 62, 0, 12 }, lb = { -36, 0, -12 }, kopf = { 26, -6, 0 }, tief = { 0.95 }, pin = { 8, 0, -14 } })
local ABFLUG = pose({ root = { -4, 0, 0 }, ra = { 176, 0, 6 }, la = { 168, 0, -10 }, rb = { -10, 0, 5 }, lb = { -30, 0, -5 }, kopf = { 26, 0, 0 }, pin = { 0, 0, 0 } })
local FLIEGEN = pose({ root = { -10, -24, 6 }, ra = { 172, 0, 14 }, la = { 52, 0, -58 }, rb = { -22, 0, 8 }, lb = { -52, 0, -8 }, kopf = { 18, 12, 0 }, pin = { -8, 0, -6 } })
local GRINSEN = pose({ root = { -8, 12, 0 }, ra = { 70, 0, 34 }, la = { 150, 0, 22 }, rb = { -10, 0, 12 }, lb = { -34, 0, -10 }, kopf = { -4, -6, 0 }, pin = { -20, 0, -16 } })
local GRINSEN2 = pose({ root = { -14, 8, 0 }, ra = { 78, 0, 30 }, la = { 60, 0, -50 }, rb = { -10, 0, 14 }, lb = { -40, 0, -12 }, kopf = { -10, -4, 0 }, pin = { -30, 0, -12 } })
local SENKRECHT = pose({ root = { -118, -36, 0 }, ra = { 170, 0, 8 }, la = { 160, 0, -14 }, rb = { -14, 0, 6 }, lb = { -30, 0, -6 }, kopf = { 34, 0, 0 }, pin = { -150, -36, 0 } })
local FALLEN = pose({ root = { -20, 0, 0 }, ra = { 130, 0, 26 }, la = { 90, 0, -60 }, rb = { 40, 0, 14 }, lb = { -30, 0, -14 }, kopf = { -10, 0, 0 }, pin = { 0, 0, -12 } })
local LANDUNG = pose({ root = { -40, 0, 0 }, ra = { 48, 0, 40 }, la = { 52, 0, -14 }, rb = { 74, 0, 16 }, lb = { -44, 0, -16 }, kopf = { 16, 0, 0 }, tief = { 1.15 }, pin = { 6, 0, -24 } })
local STEHT = pose({ root = { 2, 14, 0 }, ra = { 44, 0, 22 }, la = { 158, 0, 24 }, rb = { 6, 0, 10 }, lb = { -8, 0, -12 }, kopf = { 0, -10, 0 }, pin = { 0, 0, -8 } })
local STEHT2 = pose({ root = { 2, 10, 0 }, ra = { 44, 0, 22 }, la = { -26, 0, -40 }, rb = { 6, 0, 10 }, lb = { -8, 0, -12 }, kopf = { 6, -6, 0 }, pin = { 0, 0, -8 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.30, WARTEN }, { 1.66, HEBEN }, { GRIFF - 0.08, HEBEN }, { GRIFF, STOSS }, { 2.3, STOSS }, { 2.6, ZEIGEN }, { 4.6, ZEIGEN }, { 5.5, SPANNEN }, { NULL + 0.18, SPANNEN }, { NULL + 0.32, ABFLUG }, { WOLKEN - 0.02, ABFLUG },
	{ WOLKEN, FLIEGEN }, { BRILLE - 0.1, FLIEGEN }, { BRILLE + 0.12, GRINSEN }, { BRILLE + 0.30, GRINSEN }, { BRILLE + 0.44, GRINSEN2 }, { STURZ, GRINSEN2 }, { STURZ + 0.22, SENKRECHT }, { ZU + 0.4, SENKRECHT }, { LANDEN - 0.3, FALLEN }, { LANDEN + 0.16, FALLEN }, { LANDEN + 0.22, LANDUNG }, { 16.05, LANDUNG },
	{ 16.45, STEHT }, { 16.72, STEHT }, { 17.0, STEHT2 }, { 99, STEHT2 },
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
	{ 0, 1.15, V(-24, 44, 54), V(-13, 12, 25), V(6, 42, -120), V(0, 12, -60), 70, 64, { 1.0, 0.8 } },
	{ 1.15, 2.02, V(-4.2, 1.8, -9.4), V(-2.6, 2.6, -8.2), V(0.3, 5.2, 0), V(0.3, 4.4, 0), 60, 54, { 1.3, 0.8 } },
	{ 2.02, 2.62, V(5, 1.5, -4), V(3.4, 1.3, -15), V(0, 1.0, -8), V(0, 2.2, -50), 60, 66, { 1.0, 0.8 } },
	{ 2.62, 3.36, V(7, 2.4, -50), V(4, 2.0, -47), V(0, 3, -34), V(0, 3.4, -58), 62, 66, { 1.0, 0.9 } },
	{ 3.36, DREI - 0.02, V(-20, 2.5, -26), V(-15, 4, -22), V(0, 16, -62), V(0, 30, -62), 82, 78, { 1.0, 0.9 } },
	{ DREI - 0.02, ZWEI - 0.02, V(-15, 60, -116), V(-12, 63, -121), V(3, 69, -156), V(3, 69, -156), 62, 58, { 1.15, 0.7 } },
	{ ZWEI - 0.02, EINS - 0.02, V(12, 13, -34), V(8, 15, -38), V(-2.5, 17.5, -62), V(-2.5, 17.5, -62), 60, 58, { 1.25, 0.7 } },
	{ EINS - 0.02, NULL + 0.02, V(4.2, 1.9, -9.4), V(3.0, 1.6, -8.2), V(-0.7, 4.8, 0), V(-0.6, 4.3, 0), 60, 54, { 1.3, 0.6 } },
	{ NULL + 0.02, 6.98, V(-19, 2.4, -32), V(-23, 2.0, -26), V(0, 14, -62), V(0, 46, -62), 84, 88, { 1.0, 0.9 } },
	{ 6.98, WOLKEN, V(26, 262, -30), V(20, 268, -36), V(0, 0, -70), V(-3, 90, -66), 74, 80, { 1.0, 0.8 } },
	{ WOLKEN, OBEN, V(-66, 322, 34), V(-52, 372, 26), V(4, 318, -62), V(2, 452, -62), 72, 70, { 1.0, 0.8 } },
	{ OBEN, BRILLE - 0.02, V(-13, 6, 11), V(-10, 3.0, 13.5), V(4, 1.5, -6), V(5, 3.6, -7), 74, 70, { 1.1, 0.8 } }, -- fliegt mit
	{ BRILLE - 0.02, STURZ - 0.02, V(-3.6, 4.0, -6.0), V(-2.0, 4.5, -4.6), V(-0.1, 4.7, 0), V(-0.1, 4.8, 0), 58, 52, { 1.35, 0.8 } }, -- fliegt mit
	{ STURZ - 0.02, 9.96, V(-56, 626, 14), V(-50, 624, 10), V(-22, 584, -34), V(-14, 562, -44), 70, 66, { 1.0, 0.8 } },
	{ 9.96, ZU - 0.03, V(3.6, 12.4, 10.6), V(-4.6, 19.6, 16.4), V(12.6, -21.0, -15.0), V(9.0, -20.0, -13.2), 70, 84, { 1.0, 0.8 } }, -- fliegt mit
	{ ZU - 0.03, STADT, V(-150, 500, 130), V(-236, 516, 236), V(0, 536, -62), V(0, 536, -62), 66, 80, { 1.0, 0.9 } },
	{ STADT, VOGEL, V(-24, 2.4, 6), V(-23, 2.7, 2), V(-8, 30, -60), V(-2, 74, -170), 76, 80, { 1.0, 0.8 } },
	{ VOGEL, SCHWEIF, V(-10, 26, 58), V(8, 40, 44), V(0, 84, -130), V(0, 100, -130), 76, 82, { 1.0, 1 } },
	{ SCHWEIF, JAHR, V(-52, 46, 46), V(-44, 50, 36), V(0, 104, -130), V(14, 130, -40), 78, 88, { 1.0, 0.8 } },
	{ JAHR, LANDEN, V(18, 34, 34), V(10, 46, 50), V(0, 92, -130), V(0, 98, -130), 74, 78, { 1.0, 0.9 } },
	{ LANDEN, 16.16, V(-5.5, 1.5, -13), V(-4.6, 1.7, -11.5), V(0, 6, 0), V(0, 3.4, 0), 66, 60, { 1.1, 0.8 } },
	{ 16.16, 99, V(3.4, 2.6, -10.6), V(2.4, 3.2, -10.2), V(-0.6, 5.2, 0), V(-0.7, 5.4, 0), 60, 64, { 1.3, 0.8 } },
}
local STOESSE = { { GRIFF, 1.6, 6 }, { AUS, 3.4, 3 }, { DREI, 0.6, 7 }, { ZWEI, 0.6, 7 }, { EINS, 0.6, 7 }, { NULL + 0.05, 3.6, 1.6 }, { 7.36, 2.2, 5 }, { WOLKEN + 0.12, 1.4, 3 }, { ZU, 5.0, 2.4 }, { STADT, 1.6, 3 }, { VOGEL + 0.55, 1.8, 2.5 }, { SCHWEIF + 0.6, 1.6, 2.5 }, { JAHR + 0.25, 1.2, 4 }, { LANDEN + 0.22, 2.4, 5 } }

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
	local w = 0.3 * rampe(t, NULL, 7.0) * (if t < WOLKEN then 1 else 0) + 0.45 * rampe(t, 9.96, ZU) * (if t < ZU then 1 else 0) + 0.25 * rampe(t, EINS, NULL) * (if t < NULL then 1 else 0)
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
	{ GRIFF, KNALL_TON, 1.2, 1.2 }, { LUNTE, WUSCH_TON, 1.6, 0.6 }, { AUS, KNALL_TON, 0.7, 1.5 }, { DREI, KLICK_TON, 0.6, 1.6 }, { ZWEI, KLICK_TON, 0.6, 1.6 }, { EINS, KLICK_TON, 0.6, 1.6 }, { NULL, KNALL_TON, 0.5, 1.8 }, { NULL + 0.1, WUSCH_TON, 0.5, 1.8 },
	{ WOLKEN, WUSCH_TON, 0.8, 1.2 }, { BRILLE + 0.3, KLICK_TON, 1.2, 1.2 }, { STURZ, WUSCH_TON, 0.9, 1.5 }, { ZU, KNALL_TON, 0.4, 2 }, { STADT, KNALL_TON, 0.8, 1.2 }, { 11.8, KNALL_TON, 1.1, 0.9 }, { VOGEL + 0.5, WUSCH_TON, 0.4, 1.6 }, { SCHWEIF + 0.5, WUSCH_TON, 0.5, 1.6 },
	{ JAHR + 0.2, KNALL_TON, 0.9, 1.2 }, { 14.8, KNALL_TON, 1.2, 0.9 }, { 15.1, KNALL_TON, 1.0, 0.9 }, { LANDEN + 0.2, KNALL_TON, 1.1, 1.3 },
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
	meine.Name = "MitternachtsfeuerEffekte"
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
	-- Altstadt im Schnee
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local himmel: Form? = nil
	local decken: { Form } = {}
	local wolken: { { k: Karte, a: number, h: number, g: number } } = {}
	local flocken: { { f: Sprite, x: number, y: number, z: number, g: number, p: number } } = {}
	local lichter: { { f: Form, cf: CFrame, s: Vector3, p: number, farbe: Color3 } } = {}
	local hoefe: { { l: Sprite, ort: Vector3, g: number, p: number } } = {}
	local zeiger: { Form } = {}
	local uhr: { Karte } = {}
	local uhrschein = sprite("schein", RGB(255, 200, 110), 1.2)
	local mond, mondhof = sprite("mond", RGB(255, 250, 232), 1.15), sprite("schein", RGB(150, 170, 255), 0.9)
	local function dazu(f: Form, cf: CFrame, s: Vector3?)
		table.insert(statisch, { f = f, cf = cf, s = s })
	end
	if mitBuehne then
		himmel = form("himmel", "himmel_t", nil, true)
		dazu(form("schneeland", "schnee", nil, true), CFrame.identity)
		dazu(form("scheibe", "platz", nil, true), C(0, 0.04, -44), V(72, 1, 72))
		dazu(form("wehen", "schnee", nil, true), C(0, 0, -44), V(66, 60, 66))
		dazu(form("stadt_wand", "putz_d", nil, true), CFrame.identity)
		dazu(form("stadt_schnee", "schnee", nil, true), CFrame.identity)
		dazu(form("stadt_licht", nil, RGB(255, 186, 84), true), CFrame.identity)
		local putz = { "putz_a", "putz_b", "putz_c", "putz_d" }
		local zahl = 0
		local function haus(x: number, z: number, dreh: number)
			zahl += 1
			local art = "haus" .. tostring((zahl * 2 + zahl // 3) % 3 + 1)
			local cf = C(x, 0, z) * grad(0, dreh, 0)
			dazu(form(art .. "_wand", putz[(zahl * 3 + zahl // 4) % 4 + 1]), cf)
			dazu(form(art .. "_holz", "holz", nil, true), cf)
			dazu(form(art .. "_dach", "dach_t"), cf)
			dazu(form(art .. "_schnee", "schnee"), cf)
			table.insert(lichter, { f = form(art .. "_licht", nil, RGB(255, 196, 92), true), cf = cf, s = eins(1), p = 100, farbe = RGB(255, 196, 92) })
			local vorn = (cf * C(0, 7, 3)).Position
			table.insert(hoefe, { l = sprite("schein", RGB(255, 170, 80), 1.0), ort = vorn, g = 30, p = 0.80 })
		end
		for i = 0, 6 do
			haus(-57 - (i % 2) * 2, 22 - 22 * i, 90)
			haus(57 + (i % 2) * 2, 22 - 22 * i, -90)
		end
		for i = -1, 1 do
			haus(i * 24, 62, 180)
		end
		haus(-37, -138, 0)
		haus(37, -138, 0)
		local turm = C(0, 0, -168)
		dazu(form("turm_wand", "stein"), turm, eins(1.25))
		dazu(form("turm_dach", "dach_t"), turm, eins(1.25))
		dazu(form("turm_schnee", "schnee"), turm, eins(1.25))
		dazu(form("turm_gold", "gold"), turm, eins(1.25))
		dazu(form("turm_licht", nil, RGB(255, 196, 92), true), turm, eins(1.25))
		uhr = { karte("ziffernblatt", RGB(255, 255, 255), 1.25) }
		zeiger = { form("zeiger", "dunkel_t"), form("zeiger", "dunkel_t") }
		-- Weihnachtsbaum, Laternen, Lichterketten, Schneemann
		local baum = C(31, 0, -100)
		dazu(form("tanne", "tanne_t"), baum, eins(1.5))
		dazu(form("tannenschnee", "schnee", nil, true), baum, eins(1.5))
		local bunt = { ROT_L, GOLD_L, BLAU_L }
		for i = 1, 3 do
			table.insert(lichter, { f = form("tannenlicht" .. tostring(i), nil, bunt[i], true), cf = baum, s = eins(1.5), p = i, farbe = bunt[i] })
		end
		table.insert(lichter, { f = form("baumstern", nil, RGB(255, 236, 150), true), cf = baum * C(0, 44, 0), s = eins(3), p = 100, farbe = RGB(255, 236, 150) })
		table.insert(hoefe, { l = sprite("schein", RGB(255, 220, 120), 1.4), ort = V(31, 44, -98), g = 16, p = 0.4 })
		for i = 0, 7 do
			local s = if i % 2 == 0 then -1 else 1
			local cf = C(s * 38, 0, 8 - 33 * (i // 2))
			dazu(form("laterne", "dunkel_t"), cf)
			dazu(form("laternenlicht", nil, RGB(255, 214, 130), true), cf)
			dazu(form("laternenschnee", "schnee"), cf)
			table.insert(hoefe, { l = sprite("schein", RGB(255, 190, 100), 1.3), ort = V(s * 38, 10.2, 8 - 33 * (i // 2)), g = 13, p = 0.35 })
		end
		local kettenfarbe = { RGB(255, 206, 110), RGB(255, 110, 84), RGB(120, 196, 255) }
		for i = 0, 4 do
			local cf = C(0, if i == 2 then 37 else 25 + 2 * (i % 2), 14 - 30 * i) * grad(0, if i % 2 == 0 then 7 else -7, 0)
			dazu(form("kette", nil, RGB(24, 26, 40), true), cf, eins(56))
			for j = 1, 3 do
				table.insert(lichter, { f = form("kettenlicht" .. tostring(j), nil, kettenfarbe[j], true), cf = cf, s = eins(56), p = j, farbe = kettenfarbe[j] })
			end
		end
		local mann = C(-17, 0, -8) * grad(0, 150, 0)
		dazu(form("schneemann", "schnee"), mann)
		dazu(form("schneemannteile", "dunkel_t"), mann)
		dazu(form("moehre", "moehre_t"), mann)
		dazu(form("schneemannschal", "schal_t"), mann)
		for i = 1, 1 do
			decken[i] = form("wolkenbank", "wolke_t", nil, true)
		end
		for i = 1, 12 do
			wolken[i] = { k = karte("wolke", RGB(90, 84, 160), 0.7), a = i / 12 * 6.283 + zufall(-0.15, 0.15), h = zufall(120, 330), g = zufall(200, 330) }
		end
		for i = 1, 70 do
			flocken[i] = { f = sprite(if i % 4 == 0 then "flocke" else "schein", RGB(240, 246, 255), 1.0), x = zufall(0, 60), y = zufall(0, 40), z = zufall(0, 60), g = if i % 4 == 0 then zufall(0.25, 0.5) else zufall(0.3, 0.7), p = zufall(0, 6) }
		end
	end

	-- Lanze, Brille, Schal
	local lanze = { form("lanze", "streifen"), form("lanze_gold", "gold"), form("lanze_duese", "streifen"), form("lanze_ring", "gold") }
	local strahl, strahlkern = form("strahl", nil, RGB(255, 140, 50), true), form("strahlkern", nil, RGB(255, 246, 200), true)
	local lanzenlicht, lanzenstern, spitzenlicht = sprite("schein", RGB(255, 170, 70), 1.6), sprite("strahlen", RGB(255, 220, 150), 1.6), sprite("strahlen", RGB(255, 240, 210), 1.8)
	local brille, brillenglas, brillenband = form("brille", "gold"), form("brillenglas", nil, RGB(255, 176, 72)), form("brillenband", "leder", nil, true)
	local brillenschein = { sprite("schein", RGB(255, 190, 90), 1.4), sprite("schein", RGB(255, 190, 90), 1.4) }
	local schalring = form("schalring", "schal_t")
	local schal: { Form } = {}
	for i = 1, 11 do
		schal[i] = form("schal", "schal_t")
	end
	local sprueh = {}
	for i = 1, 40 do
		sprueh[i] = { f = sprite("schein", if i % 3 == 0 then RGB(255, 250, 220) else RGB(255, 190, 90), 1.8), a = i * 2.39996, h = zufall(-0.4, 1), v = zufall(0.5, 1.2), p = zufall(0, 1) }
	end

	-- Zündschnur
	local lunte = form("lunte", "seil_t")
	local funke, funkenstern = sprite("schein", RGB(255, 190, 80), 2), sprite("strahlen", RGB(255, 236, 170), 2)
	local glut = {}
	for i = 1, 30 do
		glut[i] = { s = bodenbild("schein", RGB(255, 140, 50), 1.5), r = sprite("dunst", RGB(170, 160, 200), 0.6) }
	end

	-- Riesenrakete
	local rakete = { form("r_rumpf", "rakete_t"), form("r_spitze", "blaustern"), form("r_gold", "gold"), form("r_stab", "holz"), form("r_seil", "seil_t") }
	local flamme, flammenkern = form("strahl", nil, RGB(255, 130, 40), true), form("strahlkern", nil, RGB(255, 246, 200), true)
	local flammenlicht = sprite("schein", RGB(255, 170, 80), 1.6)
	local moerser = {}
	for i = 1, 8 do
		moerser[i] = { f = form("moerser", if i % 2 == 0 then "blaustern" else "streifen"), a = (i - 0.5) / 8 * 6.283 }
	end
	local spritzer = { form("schneespritzer", "schnee", nil, true), form("schneespritzer", "schnee", nil, true) }
	local brocken = {}
	for i = 1, 22 do
		brocken[i] = { f = form("brocken", "schnee"), a = i * 2.39996, v = zufall(0.5, 1.2), h = zufall(12, 34), s = zufall(1, 2.8), d = zufall(100, 400) }
	end
	local fetzen = {}
	for i = 1, 30 do
		fetzen[i] = { f = form("brocken", if i % 3 == 0 then "blaustern" elseif i % 3 == 1 then "rot_t" else "gold"), a = i * 2.39996, h = zufall(-0.8, 1), v = zufall(0.5, 1.2), s = zufall(1.5, 4.5), d = zufall(100, 500) }
	end
	local ringrauch = {}
	for i = 1, 12 do
		ringrauch[i] = form("rauch", "wolke_t", nil, true)
	end
	local spur = {}
	for i = 1, 16 do
		spur[i] = form("rauch", "wolke_t", nil, true)
	end
	local stossringe: { { b: (CFrame, number, number) -> (), k: Karte } } = {}
	for i = 1, 5 do
		stossringe[i] = { b = bodenbild("ring", RGB(255, 220, 150), 1.6), k = karte("ring", RGB(255, 226, 170), 1.5) }
	end

	-- Ziffern: Countdown und das neue Jahr
	local countdown = { { z = form("ziffer3", nil, GOLD_L, true), k = form("ziffer3", nil, WEISS_L, true), l = sprite("schein", RGB(255, 170, 70), 1.2) }, { z = form("ziffer2", nil, ROT_L, true), k = form("ziffer2", nil, WEISS_L, true), l = sprite("schein", RGB(255, 90, 90), 1.2) }, { z = form("ziffer1", nil, BLAU_L, true), k = form("ziffer1", nil, WEISS_L, true), l = sprite("schein", RGB(90, 160, 255), 1.2) } }
	local heute = os.date("*t") :: any
	local jahr = tostring(heute.year + (if heute.month >= 7 then 1 else 0))
	local jahrziffern = {}
	for i = 1, 4 do
		local q = "ziffer" .. string.sub(jahr, i, i)
		jahrziffern[i] = { z = form(q, nil, ({ GOLD_L, ROT_L, BLAU_L, GRUEN_L })[i], true), k = form(q, nil, WEISS_L, true), l = sprite("schein", ({ GOLD_L, ROT_L, BLAU_L, GRUEN_L })[i], 1.1) }
	end

	-- Feuerwerk: Zeitpunkt, Ort, Bild, Farbe, Größe, Dauer
	type Schuss = { t: number, ort: Vector3, f: Form, art: string, farbe: Color3, g: number, d: number, blitz: Sprite, steig: Karte, dreh: number }
	local feuerwerk: { Schuss } = {}
	local function schuss(z: number, ort: Vector3, art: string, farbe: Color3, g: number, d: number)
		table.insert(feuerwerk, { t = z, ort = ort, f = form("b_" .. art, nil, farbe, true), art = art, farbe = farbe, g = g, d = d, blitz = sprite("schein", farbe:Lerp(WEISS_L, 0.4), 1.6), steig = karte("aura", RGB(255, 220, 150), 1.4), dreh = zufall(0, 360) })
	end
	do
		local arten = { "kugel", "weide", "ring", "palme", "punkte", "kugel" }
		local farben = { GOLD_L, ROT_L, BLAU_L, GRUEN_L, LILA_L, RGB(255, 150, 60) }
		for i = 1, 9 do -- Mitternacht über den Dächern
			local a = i * 2.39996
			schuss(NULL + 0.10 + 0.11 * i, V(math.sin(a) * zufall(130, 210), zufall(80, 150), FERN - 40 + math.cos(a) * zufall(130, 210)), arten[i % 6 + 1], farben[(i * 5) % 6 + 1], zufall(44, 66), 1.3)
		end
		-- die große Explosion über den Wolken
		schuss(ZU + 0.02, GIPFEL, "kugel", GOLD_L, 170, 1.0)
		schuss(ZU + 0.05, GIPFEL, "punkte", WEISS_L, 210, 1.0)
		for i = 1, 11 do -- Tochterkugeln in allen Farben
			local a = i / 11 * 6.283
			schuss(ZU + 0.09 + 0.022 * i, GIPFEL + V(math.sin(a) * 190 * 0.8, math.cos(a) * 150 + 24, math.sin(a) * 130 + zufall(-20, 20)), if i % 3 == 0 then "ring" else "kugel", farben[(i * 5) % 6 + 1], zufall(54, 74), 0.9)
		end
		schuss(ZU + 0.12, GIPFEL, "kugel", ROT_L, 115, 1.0)
		schuss(ZU + 0.18, GIPFEL, "weide", RGB(255, 170, 70), 230, 1.2)
		-- von der Stadt aus gesehen
		schuss(STADT - 0.10, V(0, 150, -300), "kugel", GOLD_L, 165, 1.3)
		schuss(STADT - 0.06, V(0, 150, -300), "punkte", WEISS_L, 185, 1.2)
		schuss(STADT + 0.02, V(0, 150, -300), "weide", RGB(255, 160, 70), 200, 1.5)
		schuss(STADT + 0.16, V(-150, 120, -240), "kugel", ROT_L, 80, 1.2)
		schuss(STADT + 0.28, V(150, 135, -240), "kugel", BLAU_L, 85, 1.2)
		schuss(STADT + 0.40, V(-70, 190, -300), "ring", GRUEN_L, 80, 1.1)
		schuss(STADT + 0.50, V(90, 90, -260), "palme", LILA_L, 85, 1.2)
		-- rund um die Jahreszahl
		for i = 1, 16 do
			local s = if i % 2 == 0 then 1 else -1
			local art = ({ "herz", "kugel", "stern", "weide", "ring", "palme", "kugel", "punkte" })[(i - 1) % 8 + 1]
			schuss(JAHR + 0.12 + 0.075 * i, V(s * zufall(70, 190), if i % 3 == 0 then zufall(150, 190) else zufall(60, 140), zufall(-330, -230)), art, farben[(i * 5) % 6 + 1], zufall(38, 62), 1.25)
		end
		for i = 1, 14 do -- Hintergrund des Schlussbilds, hinter dem Spieler
			local s = if i % 2 == 0 then 1 else -1
			local art = ({ "kugel", "herz", "weide", "stern", "ring", "kugel", "palme" })[(i - 1) % 7 + 1]
			schuss(LANDEN + 0.30 + 0.17 * i, V(s * zufall(26, 130), zufall(74, 140), zufall(150, 230)), art, farben[(i * 5) % 6 + 1], zufall(32, 50), 1.3)
		end
	end

	-- Der Feuervogel
	local VLAGEN = { RGB(236, 56, 24), RGB(255, 140, 32), RGB(255, 234, 140) }
	local vogel: { leib: { Form }, innen: { { Form } }, aussen: { { Form } } } = { leib = {}, innen = { {}, {} }, aussen = { {}, {} } }
	for i = 1, 3 do
		vogel.leib[i] = form("fl_leib" .. tostring(i), nil, VLAGEN[i], true)
		for q = 1, 2 do
			vogel.innen[q][i] = form("fl_innen" .. tostring(i), nil, VLAGEN[i], true)
			vogel.aussen[q][i] = form("fl_aussen" .. tostring(i), nil, VLAGEN[i], true)
		end
	end
	local schnabel, vogelauge = form("fl_schnabel", nil, RGB(255, 250, 230), true), form("fl_auge", nil, RGB(60, 10, 30), true)
	local vogelfunken, vogellicht, vogelstern = form("fl_funken", nil, RGB(255, 226, 150), true), sprite("schein", RGB(255, 130, 50), 1.0), sprite("strahlen", RGB(255, 190, 110), 1.0)
	local ziehen = {}
	for i = 1, 60 do
		ziehen[i] = { f = sprite("schein", if i % 2 == 0 then RGB(255, 214, 120) else RGB(255, 130, 60), 1.8), a = i * 2.39996, h = zufall(-1, 1), r = zufall(120, 260), p = zufall(0, 0.35) }
	end
	local regen = { form("goldregen", nil, RGB(255, 210, 110), true), form("goldregen", nil, RGB(255, 246, 200), true), form("goldregen", nil, RGB(255, 170, 70), true) }

	-- Landung und Fallschirme
	local landeringe = { bodenbild("ring", RGB(235, 244, 255), 1.5), bodenbild("ring", RGB(255, 220, 150), 1.4) }
	local landeschnee = form("schneespritzer", "schnee", nil, true)
	local schatten = bodenbild("schein", RGB(16, 18, 44), 1)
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
	type Puppe = { wurzel: BasePart, teile: { { any } }, n: number, start: CFrame?, schatten: (CFrame, number, number) -> (), schirm: Form, seile: Form, augen: { Sprite } }
	local puppen: { Puppe } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #puppen < 12 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1, schatten = bodenbild("schein", RGB(16, 18, 44), 1), schirm = form("schirm", "schirm_t"), seile = form("schirmseile", nil, RGB(240, 236, 226), true), augen = { sprite("schein", RGB(255, 255, 250), 2), sprite("schein", RGB(255, 255, 250), 2) } }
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
	local tag = { b = Lighting.Brightness, a = Lighting.Ambient, o = Lighting.OutdoorAmbient, f = Lighting.ColorShift_Top, z = Lighting.ClockTime, g = Lighting.GeographicLatitude, n = Lighting.FogEnd, luft = Lighting:FindFirstChildOfClass("Atmosphere"), ed = Lighting.EnvironmentDiffuseScale, es = Lighting.EnvironmentSpecularScale }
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
				tag.luft.Parent = nil -- sonst verschwindet die Stadt im Dunst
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
	local function stange(p: Vector3, q: Vector3, vor: Vector3): CFrame -- +Y zeigt von p nach q, +Z ungefähr nach vor
		local y = (q - p).Unit
		local z = vor - y * vor:Dot(y)
		z = if z.Magnitude > 0.001 then z.Unit else V(1, 0, 0)
		return CFrame.fromMatrix(p, y:Cross(z), y, z)
	end
	local function pfad(u: number): Vector3 -- Verlauf der Zündschnur, wie im Modell
		return V(9 * math.sin(u * 7) * (1 - u) ^ 0.7 * math.min(u * 5, 1) + 0.9 * (1 - u), 0.4, -2.2 - 55 * u)
	end
	local START = NULL + 0.10
	local function raketenLage(t: number): CFrame
		if t < AUS then
			return C(0, -90, FERN)
		elseif t < NULL then
			local x = rampe(t, AUS, AUS + 0.42)
			local y = mix(-62, 2.6, schwung(x))
			local w = (1 - x) * 12 + 1.1 * rampe(t, EINS, NULL)
			return C(0, y, FERN) * grad(w * math.sin(t * 38), 0, w * math.sin(t * 31))
		end
		local e = math.max(t - START, 0)
		if t < WOLKEN then
			return C(0, 2.6 + 260 * e * e, FERN) * grad(0.8 * math.sin(t * 40), 40 * e * e, 0.8 * math.sin(t * 33))
		end
		local x = rampe(t, WOLKEN, 9.4)
		return C(0, mix(DECKE - 52, 516, 1 - (1 - x) ^ 2.6), FERN) * grad(4 * math.sin(t * 2), 30 + 90 * (t - WOLKEN) - 10 * (t - WOLKEN) ^ 2, 5 * math.sin(t * 1.7))
	end
	local function reiter(t: number): Vector3 -- Verschiebung des Spielers
		if t < START + 0.10 then
			return V(0, 0, 0)
		elseif t < WOLKEN then
			local e = t - START - 0.10
			local x = weich(rampe(t, START + 0.10, 7.2))
			local a = 1.2 + e * 4.4
			return V(mix(0, 17 * math.sin(a), x), 250 * e * e, mix(0, FERN + 17 * math.cos(a), x))
		elseif t < STURZ then
			local r = raketenLage(t).Position
			local x = weich(rampe(t, BRILLE - 0.1, STURZ))
			return V(-17 + 1.5 * math.sin(t * 2.3), r.Y + 10 + 2 * math.sin(t * 3.1), FERN + 10):Lerp(V(-34, 606, FERN + 44), x)
		elseif t < STADT then
			local x = rampe(t, STURZ + 0.05, ZU)
			local p = V(-34, 606, FERN + 44):Lerp(GIPFEL + V(0, -3, 0), x ^ 1.7)
			if t > ZU then
				p = GIPFEL + (GIPFEL - V(-34, 606, FERN + 44)).Unit * 130 * raus(rampe(t, ZU, STADT))
			end
			return p
		elseif t < LANDEN - 0.10 then
			return V(0, 420, 60)
		end
		return V(0, 40 * (1 - rampe(t, LANDEN - 0.10, LANDEN + 0.20) ^ 1.6), 0)
	end
	local function ueberWolken(t: number): boolean
		return t >= WOLKEN and t < STADT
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
			if himmel then
				himmel(basis, eins(980), 0)
			end
			for _, h in hoefe do
				h.l(basis * h.ort, h.g, h.p, 0)
			end
			mond(basis * V(190, 620, -600), 150, 0, 0)
			mondhof(basis * V(190, 620, -604), 480, 0.6, 0)
		end
		for i, l in lichter do -- bunte Lichter blinken der Reihe nach
			local an = l.p == 100 or math.floor(t * 3.4 + l.p) % 3 ~= 0
			l.f(basis * l.cf, l.s, 0, 0, l.farbe:Lerp(RGB(60, 44, 70), if an then 0 else 0.55))
		end
		-- Turmuhr
		local rest = 0
		for i, z in { DREI, ZWEI, EINS, NULL } do
			rest += 6 * (1 - schwung(rampe(t, z, z + 0.14)))
		end
		local blatt = basis * C(0, 68.75, -168 + 12.0)
		uhr[1](blatt * grad(0, 180, 0), 19.6, 19.6, 0)
		zeiger[1](blatt * C(0, 0, 0.6) * grad(0, 0, rest), eins(1.25), 0)
		zeiger[2](blatt * C(0, 0, 0.35) * grad(0, 0, rest / 12 + 0.4), V(1.35, 0.78, 1.25), 0)
		uhrschein(basis * V(0, 68.75, -153), 40, 0.62, 0)
		-- Wolkendecke, vom Raketenstoß und der Explosion aufgewirbelt
		local ob = ueberWolken(t)
		local loch = 1 + 0.10 * raus(rampe(t, ZU, STADT))
		decken[1](basis * C(0, DECKE - 34, FERN) * grad(0, t * 0.8, 0), V(930, 930 * loch, 930), if ob then 0 else 1)
		for i, w in wolken do
			local a = w.a + t * 0.01
			local ort = V(math.sin(a) * 720, w.h + (if ob then 230 else 0), -math.cos(a) * 720)
			w.k(CFrame.lookAt(basis * ort, basis * V(0, ort.Y * 0.4, 0)), w.g * 1.9, w.g, 0.45)
		end
		-- Schneefall rund um die Kamera
		local cpos = basis:PointToObjectSpace(camPos)
		for i, f in flocken do
			local x = cpos.X - 30 + (f.x + 1.6 * math.sin(t * 0.9 + f.p) - cpos.X) % 60
			local y = cpos.Y - 20 + (f.y - t * 5.5 - cpos.Y) % 40
			local z = cpos.Z - 30 + (f.z + 1.2 * math.cos(t * 0.8 + f.p) - cpos.Z) % 60
			local nah = (V(x, y, z) - cpos).Magnitude
			f.f(basis * V(x, y, z), f.g, if ob or y < 0.3 or nah < 3 then 1 else 0.15, 40 * t + 60 * i)
		end
	end

	local function windrichtung(t: number): Vector3
		if t > START + 0.1 and t < WOLKEN then
			return V(0.1, -1, 0.25)
		elseif t >= WOLKEN and t < BRILLE then
			return V(-0.35, -1, 0.5)
		elseif t >= BRILLE and t < STURZ then
			return V(-0.9, -0.3, 0.6)
		elseif t >= STURZ and t < STADT then
			return V(-34, 66, 44)
		elseif t >= LANDEN - 0.02 and t < LANDEN + 0.2 then
			return V(0.2, 1, 0.3)
		end
		return V(-0.55, -0.55, 0.62)
	end
	local function zeichneTracht(t: number, kopfCf: CFrame, hand: Vector3, pin: CFrame)
		-- Brille: erst auf der Stirn, dann über den Augen
		local tief = weich(rampe(t, BRILLE + 0.14, BRILLE + 0.34)) * (1 - weich(rampe(t, 16.55, 16.75)))
		local b = kopfCf * C(0, mix(0.40, 0.07, tief), mix(0.05, 0, tief)) * grad(mix(14, 0, tief), 0, 0)
		brille(b, eins(1), 0)
		brillenglas(b, eins(1), 0)
		brillenband(b * grad(mix(-10, 0, tief), 0, 0), eins(1), 0)
		local bl = math.exp(-math.max(t - BRILLE - 0.36, 0) * 5) * (if t > BRILLE + 0.36 then 1 else 0) + 0.7 * rampe(t, EINS, NULL) * (if t < NULL + 0.3 then 1 else 0)
		for i, s in brillenschein do
			s(b * V(if i == 1 then 0.285 else -0.285, 0, -0.9), 0.8 + 1.4 * bl, if bl > 0.02 then 1 - 0.8 * math.min(bl, 1) else 1, 0)
		end
		schalring(kopfCf * C(0, -0.60, 0.02), eins(1), 0)
		local wind = basis.Rotation * windrichtung(t).Unit
		local p = kopfCf * V(0.30, -0.64, 0.62)
		local seite = wind:Cross(V(0, 1, 0))
		seite = if seite.Magnitude > 0.05 then seite.Unit else V(1, 0, 0)
		local auf = seite:Cross(wind).Unit
		for i, f in schal do
			local w = 0.10 + 0.05 * i
			local d = (wind + auf * (w * 1.5 * math.sin(t * 11 - i * 0.75)) + seite * (w * 0.9 * math.sin(t * 7.3 - i * 0.6))).Unit
			local q = p + d * 0.46
			f(stange(p, q, auf) * C(0, 0.23, 0), V(1 + 0.02 * i, 1, 1), 0)
			p = q
		end
		-- Die Lanze
		local cf: CFrame = C(hand) * basis.Rotation * pin
		if t > STURZ + 0.12 and t < STADT then
			local ziel: Vector3 = basis.Rotation * (GIPFEL - V(-34, 606, FERN + 44)).Unit
			local u = weich(rampe(t, STURZ + 0.12, STURZ + 0.3))
			local jetzt: Vector3 = cf.UpVector
			local h = jetzt:Lerp(ziel, u)
			cf = stange(hand, hand + (if h.Magnitude > 0.05 then h else ziel), V(0, 1, 0.3))
		end
		local gross = 1.06
		for _, f in lanze do
			f(cf, eins(gross), 0)
		end
		local spitze = cf * V(0, 6.1 * gross, 0)
		local schub = 0
		if t > GRIFF and t < LUNTE + 0.1 then
			schub = 0.25
		elseif t > EINS + 0.2 and t < START + 0.1 then
			schub = 0.55 * rampe(t, EINS + 0.2, NULL)
		elseif t >= START + 0.1 and t < WOLKEN + 0.8 then
			schub = 1.5
		elseif t >= WOLKEN + 0.8 and t < STURZ then
			schub = 0.8
		elseif t >= STURZ and t < ZU + 0.5 then
			schub = 2.6
		elseif t >= LANDEN - 0.02 and t < LANDEN + 0.22 then
			schub = 0.9
		end
		local flack = 1 + 0.18 * math.sin(t * 71) + 0.1 * math.sin(t * 113)
		local fuss = cf * C(0, -4.65 * gross, 0)
		local an = schub > 0.01
		strahl(if an then fuss else WEG, V(1.3, math.max(schub * 0.85 * flack, 0.02), 1.3), if an then 0.15 else 1)
		strahlkern(if an then fuss else WEG, V(1.3, math.max(schub * flack, 0.02), 1.3), if an then 0 else 1)
		lanzenlicht(fuss.Position, 3 + 5 * schub, if an then 0.35 else 1, 0)
		lanzenstern(fuss.Position + (cam.CFrame.Position - fuss.Position).Unit * 0.5, 2 + 4 * schub, if an then 0.2 else 1, t * 300)
		local g = (if t > GRIFF - 0.02 then math.exp(-(t - GRIFF) * 2.6) else 0) + 0.7 * buckel(t, STURZ + 0.2, ZU + 0.3, 0.2)
		spitzenlicht(spitze, 2 + 12 * g, if g > 0.03 then 1 - math.min(g, 1) else 1, t * 90)
		return cf, schub
	end

	local function zeichneFunken(t: number, lcf: CFrame, schub: number)
		for i, q in sprueh do -- Funkenregen aus den Düsen
			local x = (t * 2.4 * q.v + q.p) % 1
			local ort: Vector3 = lcf * V(math.sin(q.a) * (0.4 + 2.2 * x), -4.8 - (2 + 5 * schub) * x * q.v, math.cos(q.a) * (0.4 + 2.2 * x))
			q.f(ort - V(0, 2.5 * x * x, 0), 0.55 * (1 - 0.5 * x), if schub > 0.02 then 0.1 + 0.9 * x * x else 1, 0)
		end
		-- Die Zündschnur
		local da = t > GRIFF - 0.02 and t < AUS + 0.3
		local u = weich(rampe(t, LUNTE, AUS - 0.04)) * 0.6 + 0.4 * rampe(t, LUNTE, AUS - 0.04)
		lunte(if da then basis else WEG, eins(1), if da then 0 else 1)
		local p = basis * pfad(u)
		local fl = 1 + 0.25 * math.sin(t * 60)
		local brennt = da and t > LUNTE - 0.15 and t < AUS
		funke(p + V(0, 0.4, 0), 5 * fl, if brennt then 0.1 else 1, 0)
		funkenstern(p + V(0, 0.4, 0) + (cam.CFrame.Position - p).Unit * 0.5, 7 * fl, if brennt then 0 else 1, t * 500)
		for i, g in glut do
			local v = i / #glut
			local x = rampe(t, LUNTE + (AUS - LUNTE) * v * 0.92, LUNTE + (AUS - LUNTE) * v * 0.92 + 1.1)
			local o = basis * pfad(v)
			g.s(CFrame.new(o + V(0, -0.1, 0)) * basis.Rotation, 5 - 2 * x, if da and u > v then 0.25 + 0.75 * x else 1)
			g.r(o + V(0, 0.6 + 4 * x, 0), 1.6 + 4 * x, if da and u > v then 0.5 + 0.5 * x else 1, 50 * i)
		end
	end

	local function zeichneRakete(t: number)
		local lage = raketenLage(t)
		local cf = basis * lage
		local da = t >= AUS and t < ZU
		for _, f in rakete do
			f(if da then cf else WEG, eins(1), if da then 0 else 1)
		end
		local schub = if t > START - 0.05 and t < WOLKEN then 1 elseif t >= WOLKEN then 1 - 0.8 * rampe(t, WOLKEN + 0.4, 9.2) else 0
		local an = da and schub > 0.02
		local fl = 1 + 0.12 * math.sin(t * 67) + 0.08 * math.sin(t * 101)
		flamme(if an then cf * C(0, -2, 0) else WEG, V(9.5, 9 * schub * fl + 0.05, 9.5), if an then 0.12 else 1)
		flammenkern(if an then cf * C(0, -2, 0) else WEG, V(9.5, 9.5 * schub * fl + 0.05, 9.5), if an then 0 else 1)
		flammenlicht(cf * V(0, -14 * schub, 0), 74 * fl, if an then 0.35 else 1, 0)
		-- Ausbruch aus dem Schnee
		local e = t - AUS
		for i, s in spritzer do
			local x = rampe(t, AUS + 0.05 * (i - 1), AUS + 0.95 + 0.1 * i)
			local ja = x > 0 and x < 1
			s(if ja then basis * C(0, -14 * x * x, FERN) * grad(0, 70 * i, 0) else WEG, V(10 + 22 * raus(x), (if i == 1 then 24 else 38) * math.sin(math.pi * math.min(0.1 + x * 0.9, 1)) + 0.1, 10 + 22 * raus(x)), if ja then rampe(x, 0.75, 1) else 1)
		end
		for i, b in brocken do
			local x = e / 1.15
			local ja = x > 0 and x < 1
			local r = 5 + 30 * b.v * x
			b.f(if ja then basis * C(math.sin(b.a) * r, b.h * 4 * x * (1 - x), FERN + math.cos(b.a) * r) * grad(b.d * x, b.d * x * 0.7, 0) else WEG, eins(b.s), if ja then 0 else 1)
		end
		for i, m in moerser do -- Böllerrohre schieben sich aus dem Boden
			local x = schwung(rampe(t, AUS + 0.22 + 0.05 * i, AUS + 0.55 + 0.05 * i))
			local ja = t > AUS + 0.2 and t < STADT
			m.f(if ja then basis * C(math.sin(m.a) * 17, -8.4 * (1 - x) - 0.2, FERN + math.cos(m.a) * 17) * grad(12 * math.cos(m.a), 0, -12 * math.sin(m.a)) else WEG, eins(1), if ja then 0 else 1)
		end
		-- Qualm beim Start
		for i, r in ringrauch do
			local x = rampe(t, NULL + 0.02 * (i % 4), NULL + 1.5)
			local ja = x > 0 and x < 1 and t < WOLKEN
			local a = i / #ringrauch * 6.283
			local q = 6 + 26 * raus(x)
			r(if ja then basis * C(math.sin(a) * q, 1 + 7 * x, FERN + math.cos(a) * q) * grad(0, 50 * i + 60 * x, 0) else WEG, eins(5 + 9 * raus(x)), if ja then 0.05 + 0.95 * rampe(x, 0.55, 1) else 1)
		end
		for i, r in spur do
			local y = if t < WOLKEN then 6 + 18 * i else DECKE + 8 + 15 * i
			local ez = if t < WOLKEN then START + math.sqrt(math.max(y - 2.6 + 6, 0) / 260) else WOLKEN + 0.10 + 0.05 * i + 0.0016 * i * i
			local x = rampe(t, ez, ez + 1.3)
			local ja = x > 0 and x < 1 and t > NULL and t < STURZ + 0.3 and y < lage.Y - 14
			r(if ja then basis * C(4 * math.sin(i * 2.1), y - 4 * x, FERN + 4 * math.cos(i * 1.7)) * grad(0, 77 * i + 40 * x, 0) else WEG, eins((4 + 8 * raus(x)) * (if t < WOLKEN then 1 else 1.7) * (1 + 0.25 * math.sin(i * 2.7))), if ja then 0.08 + 0.92 * x * x else 1)
		end
		for i, q in stossringe do
			local z = if i <= 2 then NULL + 0.12 * i else ZU + 0.05 + 0.10 * (i - 3)
			local x = rampe(t, z, z + 0.9)
			local ja = x > 0 and x < 1
			local gross = if i <= 2 then 130 else 560
			q.b(basis * C(0, if i <= 2 then 0.5 else (if i == 3 then 540 else DECKE + 26), FERN), 10 + gross * raus(x), if ja then 0.1 + 0.9 * x else 1)
			q.k(CFrame.lookAt(basis * GIPFEL, cam.CFrame.Position), 10 + 400 * raus(x), 10 + 400 * raus(x), if ja and i == 4 then 0.35 + 0.65 * x else 1)
		end
		for i, f in fetzen do
			local x = rampe(t, ZU, ZU + 1.1)
			local ja = x > 0 and x < 1
			local r = 90 * raus(x) * f.v
			f.f(if ja then basis * C(GIPFEL + V(math.sin(f.a) * r, f.h * r - 40 * x * x, math.cos(f.a) * r)) * grad(f.d * x * 3, f.d * x, 0) else WEG, eins(f.s), if ja then rampe(x, 0.8, 1) else 1)
		end
	end

	local function zeichneZiffern(t: number)
		for i, q in countdown do
			local z = ({ DREI, ZWEI, EINS })[i]
			local x = t - z
			local ja = x > 0 and x < 0.66
			local ort = ({ V(11.5, 70, -146), V(-11.2, 19.5, -56), V(-6.2, 8.6, 9) })[i]
			local g = ({ 13, 13, 8.6 })[i]
			local s = g * schwung(rampe(x, 0, 0.16)) * (1 + 0.03 * math.sin(t * 50)) * (1 + 0.25 * rein(rampe(x, 0.52, 0.66)))
			local cf = CFrame.lookAt(basis * ort, cam.CFrame.Position) * grad(0, 180, 0)
			local tr = if ja then rein(rampe(x, 0.5, 0.66)) else 1
			q.z(if ja then cf else WEG, eins(math.max(s, 0.02)), tr)
			q.k(if ja then cf * C(0, 0, 0.012 * g) else WEG, V(math.max(s, 0.02), math.max(s, 0.02), math.max(s, 0.02) * 0.6) * 0.985, math.max(tr, 0.55))
			q.l(basis * ort, g * 1.9, if ja then 0.45 + 0.55 * tr else 1, 0)
		end
		for i, q in jahrziffern do
			local z = JAHR - 0.02 + 0.08 * i
			local x = t - z
			local ja = x > 0 and t < LANDEN
			local s = 60 * schwung(rampe(x, 0, 0.24)) * (1 + 0.02 * math.sin(t * 40 + i))
			local cf = basis * C(-66 + 44 * (i - 1), 102 + 2 * math.sin(i * 1.3), -128)
			q.z(if ja then cf else WEG, eins(math.max(s, 0.02)), if ja then 0 else 1)
			q.k(if ja then cf * C(0, 0, 0.6) else WEG, eins(math.max(s, 0.02) * 0.985), if ja then 0.5 + 0.3 * math.sin(t * 23 + i * 2) else 1)
			q.l(cf.Position, 88, if ja then 0.55 else 1, 0)
		end
	end

	local lichtfarbe, lichtstaerke = Color3.new(1, 1, 1), 0
	local function zeichneFeuerwerk(t: number)
		lichtstaerke = 0
		for _, q in feuerwerk do
			local x = (t - q.t) / q.d
			local ja = x > 0 and x < 1
			local r = 1 - (1 - math.clamp(x, 0, 1)) ^ 3.2
			local s = q.g * (if q.art == "weide" then 0.35 + 0.65 * raus(math.min(x * 1.2, 1)) else r)
			local ort = basis * (q.ort - V(0, q.g * 0.20 * x * x, 0))
			local cf = CFrame.new(ort) * grad(0, q.dreh, 0)
			if q.art == "herz" or q.art == "stern" then
				cf = CFrame.lookAt(ort, cam.CFrame.Position) * grad(0, 180, 0)
			elseif q.art == "ring" then
				cf *= grad(28, 0, 14)
			elseif q.art == "kugel" or q.art == "punkte" then
				cf *= grad(q.dreh, 0, 0)
			end
			local tr = rein(rampe(x, 0.5, 1)) + (if x > 0.45 then 0.25 * (0.5 + 0.5 * math.sin(t * 60 + q.dreh)) else 0)
			q.f(if ja then cf else WEG, eins(math.max(s, 0.02)), if ja then math.min(tr, 1) else 1, 0, q.farbe:Lerp(Color3.new(1, 1, 1), 0.75 * math.exp(-math.max(x, 0) * 9)))
			local b = if x > 0 then math.exp(-x * 5) else 0
			q.blitz(ort, q.g * (0.9 + 0.9 * r), if ja and b > 0.03 then 1 - 0.75 * b else 1, 0)
			-- Leuchtspur nach oben
			local st = rampe(t, q.t - 0.5, q.t)
			local sj = st > 0 and st < 1 and math.abs(q.t - ZU) > 0.5
			local kopf_ = basis * (q.ort - V(0, (q.ort.Y - 4) * (1 - raus(st)), 0))
			q.steig(achse(kopf_ - V(0, 5 + 16 * (1 - st), 0), kopf_), 1.6, 5 + 16 * (1 - st), if sj then 0.1 else 1)
			if b > lichtstaerke then
				lichtstaerke, lichtfarbe = b, q.farbe
			end
		end
	end

	local function zeichneVogel(t: number)
		local da = t > VOGEL + 0.10 and t < JAHR
		local auf = raus(rampe(t, VOGEL + 0.12, VOGEL + 0.85))
		local s = 66 * mix(0.25, 1, auf)
		local flug = rampe(t, SCHWEIF, JAHR + 0.1)
		local cf = basis * C(0, 92 + 6 * math.sin(t * 2.2), -128)
		if t >= SCHWEIF then
			cf = basis * C(mix(-6, 22, flug), mix(96, 112, weich(rampe(flug, 0, 0.6))) + 50 * rampe(flug, 0.6, 1) ^ 2, mix(-150, 70, flug)) * grad(mix(48, 76, weich(rampe(flug, 0, 0.35))) - 34 * rampe(flug, 0.6, 1), 0, 10 * math.sin(t * 3))
		end
		local schlag = math.sin(t * (if t < SCHWEIF then 5.5 else 9))
		local offen = mix(-78, 0, schwung(rampe(t, VOGEL + 0.30, VOGEL + 0.80)))
		local tr = if da then 1 - rampe(t, VOGEL + 0.10, VOGEL + 0.35) else 1
		tr = math.min(tr, 1)
		for i = 1, 3 do
			vogel.leib[i](if da then cf else WEG, eins(s), tr)
		end
		schnabel(if da then cf else WEG, eins(s), tr)
		vogelauge(if da then cf else WEG, eins(s), tr)
		for q = 1, 2 do
			local w1 = cf * C((if q == 1 then 0.10 else -0.10) * s, 0.32 * s, 0) * (if q == 1 then CFrame.identity else grad(0, 180, 0)) * grad(0, if q == 1 then 10 else -10, offen + 20 * schlag + 6)
			local w2 = w1 * C(0.9625 * s, 0.525 * s, -0.055 * s) * grad(0, 0, offen * 0.7 + 16 * math.sin(t * (if t < SCHWEIF then 5.5 else 9) - 0.9))
			for i = 1, 3 do
				vogel.innen[q][i](if da then w1 else WEG, eins(s), tr)
				vogel.aussen[q][i](if da then w2 else WEG, eins(s), tr)
			end
		end
		vogelfunken(if da then cf else WEG, V(s, s, s) * (1.05 + 0.10 * math.sin(t * 9)) * mix(2.4, 1, auf), if da then 0.1 + 0.5 * (0.5 + 0.5 * math.sin(t * 37)) else 1)
		vogellicht(cf * V(0, 0, -10), 270, if da then 0.62 + 0.38 * tr else 1, 0)
		vogelstern(cf * V(0, 0, -14), 340 + 24 * math.sin(t * 5), if da and t < SCHWEIF then 0.66 + 0.34 * tr else 1, t * 9)
		for i, z in ziehen do -- Funken strömen zusammen
			local x = rampe(t, VOGEL - 0.35 + z.p, VOGEL + 0.40 + z.p)
			local ja = x > 0 and x < 1
			local r = z.r * (1 - x) ^ 1.4
			local a = z.a + 2.6 * x
			z.f(basis * V(math.sin(a) * r, 92 + z.h * r * 0.7, -128 + math.cos(a) * r * 0.6), 9 * (1 - 0.6 * x), if ja then 0.1 else 1, 0)
		end
		for i, r in regen do -- goldener Regen hinter dem Vogel
			local ja = t > SCHWEIF + 0.2 and t < LANDEN
			local z = ({ -200, -150, -105 })[i]
			local x = rampe(t, SCHWEIF + 0.15 + 0.22 * i, SCHWEIF + 2.2 + 0.22 * i)
			r(if ja and x > 0 then basis * C(0, 108 - 95 * x, z) else WEG, V(220, 130, 80), if ja and x > 0 then 0.05 + 0.95 * rampe(x, 0.6, 1) else 1)
		end
	end

	local RUSS = RGB(52, 46, 56)
	local function zeichnePuppen(t: number)
		local zahl = 0
		local rl = welt * raketenLage(t)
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
			local da = true
			local ruhe = LANDEN + 0.25
			local sinkt = t > ruhe and zahl <= 5
			local boden = math.max(s.Y, 2.6)
			if t < ZU then
				local fest = weich(rampe(t, AUS + 0.02, AUS + 0.34))
				local a = (zahl - 1) * 2.39996 + 0.5
				local am = rl * C(math.sin(a) * 7.3, 13.2, math.cos(a) * 7.3) * grad(0, math.deg(a) + 180, 0) * grad(10 * math.sin(t * 13 + n) * fest, 0, 12 * math.sin(t * 11 + n * 2) * fest)
				cf = (welt * s):Lerp(am, fest)
			elseif sinkt then
				local x = rampe(t, ruhe, DAUER)
				local px = ({ -8.5, 7.5, -15, 14.5, -3.2 })[zahl]
				local pz = ({ 9, 12, 17, 20, 24 })[zahl]
				local h = mix(({ 15, 19, 24, 21, 30 })[zahl], boden + ({ 0, 1.2, 3, 2, 6 })[zahl], raus(x) * 0.7 + 0.3 * x)
				cf = welt * C(px + 0.8 * math.sin(t * 1.9 + n), h, pz) * grad(0, 14 * math.sin(t * 1.3 + n), 11 * math.sin(t * 2.4 + n))
			else
				da = false
			end
			for _, q in k.teile do
				local kopie: BasePart, orig: BasePart = q[2], q[1]
				kopie.Transparency = if da then orig.Transparency else 1
				if da then
					kopie.CFrame = cf * q[3]
				end
				if sinkt then
					kopie.Color = RUSS -- angekohlt
				end
			end
			k.schirm(if sinkt then cf * C(0, 8.2, 0) else WEG, eins(4.6), if sinkt then 0 else 1)
			k.seile(if sinkt then cf * C(0, 8.2, 0) else WEG, eins(4.6), if sinkt then 0 else 1)
			for i, a in k.augen do -- verdutzte Augen im Ruß
				local auf = math.sin(t * 2.1 + n * 1.7) < 0.93
				a(cf * V(if i == 1 then 0.27 else -0.27, 1.62, -0.66), 0.62, if sinkt and auf then 0 else 1, 0)
			end
			k.schatten(welt * C(s.X, 0.5, s.Z), 5, if t > GRIFF and t < AUS then 0.45 else 1)
		end
	end

	local function zeichne(t: number)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local mit: Vector3? = if (t >= OBEN and t < STURZ - 0.02) or (t >= 9.96 and t < ZU - 0.03) then reiter(t) else nil
			local lage, fov = kamera(t, hochkant, mit)
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < GRIFF)
		end
		posiere(gelenke, t, reiter(t))
		local wurzel = char:FindFirstChild("HumanoidRootPart") :: BasePart
		local rechts = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or wurzel) :: BasePart
		local kopfT = (char:FindFirstChild("Head") or wurzel) :: BasePart
		local pin = posiere({}, t, V(0, 0, 0))
		zeichneWelt(t, cam.CFrame.Position)
		local lcf, schub = zeichneTracht(t, kopfT.CFrame, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0), pin)
		zeichneFunken(t, lcf, schub)
		zeichneRakete(t)
		zeichneZiffern(t)
		zeichneFeuerwerk(t)
		zeichneVogel(t)
		zeichnePuppen(t)
		local lx = rampe(t, LANDEN + 0.20, LANDEN + 0.95)
		local lj = lx > 0 and lx < 1
		landeringe[1](basis * C(0, 0.4, 0), 4 + 34 * raus(lx), if lj then 0.1 + 0.9 * lx else 1)
		landeringe[2](basis * C(0, 0.45, 0), 2 + 22 * raus(lx), if lj then 0.1 + 0.9 * lx else 1)
		landeschnee(if lj then basis * C(0, -5 * lx * lx, 0) else WEG, V(3 + 5.5 * raus(lx), 5 * math.sin(math.pi * math.min(0.1 + lx * 0.9, 1)) + 0.05, 3 + 5.5 * raus(lx)), if lj then rampe(lx, 0.7, 1) else 1)
		schatten(basis * C(0, 0.34, 0), 6, if t < START + 0.1 or t > LANDEN then 0.45 else 1)

		if eigene and cc then
			local ob = ueberWolken(t)
			if mitBuehne then
				local vog = buckel(t, VOGEL + 0.1, JAHR + 0.2, 0.3)
				local feuer = math.max(0.5 * vog, if t > NULL and t < WOLKEN then 0.7 * (1 - rampe(t, NULL + 0.1, WOLKEN)) else 0)
				local f = lichtfarbe:Lerp(RGB(255, 150, 70), if feuer > lichtstaerke then 1 else 0)
				local k = math.max(lichtstaerke * 0.7, feuer)
				Lighting.Brightness = (if ob then 1.9 else 1.35) + 1.1 * k
				Lighting.Ambient = (if ob then RGB(120, 126, 178) else RGB(112, 114, 158)):Lerp(f, 0.5 * k)
				Lighting.OutdoorAmbient = (if ob then RGB(128, 134, 190) else RGB(118, 122, 170)):Lerp(f, 0.5 * k)
				Lighting.ColorShift_Top = RGB(4, 8, 30):Lerp(f, 0.35 * k)
				Lighting.FogEnd = 100000
			if tag.luft then
				tag.luft.Parent = nil -- sonst verschwindet die Stadt im Dunst
			end
			end
			local hell, kontrast, satt = 0, 0.16, 0.20
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { GRIFF, 0.14, 7 }, { AUS, 0.12, 6 }, { NULL + 0.05, 0.22, 4 }, { ZU + 0.05, 0.26, 4 }, { STADT, 0.16, 4 }, { VOGEL + 0.55, 0.12, 4 }, { JAHR + 0.25, 0.08, 5 }, { LANDEN + 0.22, 0.08, 6 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, b in { { GRIFF, RGB(255, 206, 130) }, { AUS + 0.12, RGB(190, 210, 255) }, { ZU, RGB(255, 214, 120) } } :: { { any } } do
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
	local name = "Mitternachtsfeuer" .. tostring(start)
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
			warn("Mitternachtsfeuer:", fehler)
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
		warn("Mitternachtsfeuer konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L3) und Knopf auf dem Handy
ContextActionService:BindAction("Mitternachtsfeuer", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.ButtonL3)
ContextActionService:SetTitle("Mitternachtsfeuer", "Lanze")
