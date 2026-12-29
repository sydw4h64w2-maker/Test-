--!strict
-- Tiefenzorn (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(6, 18, 32) -- Kontur
local GLUTROT = RGB(120, 255, 236) -- Kontur, wenn etwas glüht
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
	saeule = 0.09, saeule_b = 0.09, trommel = 0.09, terrasse = 0.10, gebaelk = 0.08, giebel = 0.08, muschel = 0.030, geweih = 0.012, faecher = 0.010, roehren = 0.012, hirn = 0.012, anemone = 0.010, krallen = 0.004,
	krone = 0.016, kronenkoralle = 0.008, dreizack = 0.022, k_kopf = 0.030, k_glied = 0.05, k_lid = 0.05, h_rumpf = 0.012, h_kiefer = 0.012, h_schwanz1 = 0.012, h_schwanz2 = 0.012, h_flosse = 0.012, h_zahn_o = 0.003, h_zahn_u = 0.003, brocken = 0.04, fisch = 0.016, korken = 0.02,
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
			p.Reflectance = if textur == "gold" then 0.20 elseif textur == "krake_t" or textur == "krakenarm" then 0.10 elseif textur == "hai_t" then 0.08 elseif textur == "krakenauge" then 0.14 elseif textur == "glas" then 0 elseif textur == "wasser" or textur == "woge_t" then 0.10 else 0 -- Metall spiegelt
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
local WOGE, BRUCH, RIFF = 2.10, 4.30, 5.00 -- die Woge wächst, bricht, unter Wasser blüht das Riff auf
local FINSTERNIS, LID, ARME, KRAKE = 6.90, 7.32, 7.90, 8.60 -- das Licht geht aus, das Auge öffnet sich, Fangarme, der ganze Krake
local RUF, TIEFE, RACHEN = 9.30, 9.90, 10.60 -- Dreizack hoch, der Abgrund reißt auf, der Hai steigt hoch
local SPRUNG, FALL, EBBE = 11.95, 13.60, 14.00 -- Sprung aus dem Meer, Eintauchen, das Wasser läuft ab
local POST = 15.20 -- die Flaschenpost
local FERN = -CFG.ENTFERNUNG
local FLUT = 64 -- so hoch steht das Wasser über dem Tempel
local HAI, KRAKENS = 38, 30 -- Größe von Hai und Krake

local TUERKIS = RGB(70, 255, 224)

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
-- pin hält hier die Neigung des Dreizacks (x vor/zurück, z zur Seite)
local WARTEN = pose({ root = { 0, 8, 0 }, ra = { 44, 0, 16 }, la = { -8, 0, -12 }, rb = { 3, 0, 6 }, lb = { -5, 0, -9 }, kopf = { 4, -6, 0 }, pin = { 0, 0, -5 } })
local HEBEN = pose({ root = { 8, 14, 0 }, ra = { 124, 0, 18 }, la = { 20, 0, -34 }, rb = { 10, 0, 9 }, lb = { -14, 0, -10 }, kopf = { 16, -12, 0 }, pin = { -10, 0, -6 } })
local STOSS = pose({ root = { -12, 4, 0 }, ra = { 40, 0, 14 }, la = { -26, 0, -40 }, rb = { 20, 0, 12 }, lb = { -18, 0, -14 }, kopf = { -12, -2, 0 }, tief = { 0.34 }, pin = { 0, 0, -3 } })
local WOGENRUF = pose({ root = { 10, 0, 0 }, ra = { 70, 0, 30 }, la = { 70, 0, -46 }, rb = { 8, 0, 10 }, lb = { -10, 0, -12 }, kopf = { 14, 0, 0 }, pin = { 8, 0, -16 } })
local WOGE_HOCH = pose({ root = { 16, 0, 0 }, ra = { 168, 0, 26 }, la = { 166, 0, -34 }, rb = { 14, 0, 14 }, lb = { -14, 0, -14 }, kopf = { 26, 0, 0 }, pin = { -6, 0, -14 } })
local WERFEN = pose({ root = { -26, 0, 0 }, ra = { 84, 0, 8 }, la = { 88, 0, -10 }, rb = { 30, 0, 12 }, lb = { -30, 0, -12 }, kopf = { 10, 0, 0 }, tief = { 0.35 }, pin = { -74, 0, 0 } })
local SCHWEBEN = pose({ root = { -10, -10, 0 }, ra = { 52, 0, 30 }, la = { 24, 0, -62 }, rb = { -14, 0, 10 }, lb = { -32, 0, -8 }, kopf = { 12, 8, 0 }, pin = { 0, 0, -10 } })
local SCHWEBEN2 = pose({ root = { -4, 12, 4 }, ra = { 58, 0, 24 }, la = { 60, 0, -52 }, rb = { -26, 0, 8 }, lb = { -10, 0, -12 }, kopf = { 8, -8, 0 }, pin = { 0, 0, -8 } })
local FINSTER = pose({ root = { 2, 0, 0 }, ra = { 50, 0, 22 }, la = { 10, 0, -30 }, rb = { -8, 0, 8 }, lb = { -20, 0, -8 }, kopf = { -10, 0, 0 }, pin = { 0, 0, -6 } })
local HOCH = pose({ root = { 12, -8, 0 }, ra = { 176, 0, 10 }, la = { 30, 0, -60 }, rb = { 6, 0, 14 }, lb = { -26, 0, -12 }, kopf = { 28, 6, 0 }, pin = { -4, 0, -4 } })
local HERAUF = pose({ root = { -12, 0, 0 }, ra = { 96, 0, 10 }, la = { 150, 0, -40 }, rb = { -6, 0, 12 }, lb = { -30, 0, -10 }, kopf = { 10, 0, 0 }, pin = { -40, 0, 0 } })
local REITEN = pose({ root = { -6, 146, 10 }, ra = { 168, 0, 34 }, la = { 76, 0, -64 }, rb = { 34, 0, 26 }, lb = { 12, 0, -34 }, kopf = { 6, 24, 0 }, tief = { 0.55 }, pin = { 0, 0, -20 } })
local REITEN2 = pose({ root = { -10, 158, -6 }, ra = { 178, 0, 18 }, la = { 96, 0, -76 }, rb = { 40, 0, 24 }, lb = { 18, 0, -36 }, kopf = { 10, 16, 0 }, tief = { 0.6 }, pin = { 0, 0, -8 } })
local RUHE = pose({ root = { 0, 6, 0 }, ra = { 44, 0, 18 }, la = { -8, 0, -16 }, rb = { 4, 0, 8 }, lb = { -6, 0, -10 }, kopf = { 6, -4, 0 }, pin = { 0, 0, -5 } })
local SEHEN = pose({ root = { -12, -8, 0 }, ra = { 40, 0, 18 }, la = { 44, 0, -14 }, rb = { 12, 0, 8 }, lb = { -10, 0, -10 }, kopf = { -28, 10, 0 }, tief = { 0.1 }, pin = { 12, 0, -5 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.30, WARTEN }, { 1.66, HEBEN }, { GRIFF - 0.08, HEBEN }, { GRIFF, STOSS }, { 2.15, STOSS }, { 2.6, WOGENRUF }, { 3.0, WOGENRUF }, { 3.7, WOGE_HOCH }, { BRUCH - 0.22, WOGE_HOCH }, { BRUCH - 0.04, WERFEN }, { 4.6, WERFEN },
	{ 5.2, SCHWEBEN }, { 6.2, SCHWEBEN2 }, { FINSTERNIS, FINSTER }, { 7.6, FINSTER }, { 8.4, SCHWEBEN }, { RUF - 0.1, SCHWEBEN }, { RUF + 0.16, HOCH }, { TIEFE, HOCH }, { TIEFE + 0.4, HERAUF }, { ZU, HERAUF }, { SPRUNG - 0.02, HERAUF }, { SPRUNG, REITEN }, { 12.75, REITEN }, { 13.2, REITEN2 }, { EBBE - 0.02, REITEN2 },
	{ EBBE, RUHE }, { 15.9, RUHE }, { 16.5, SEHEN }, { 99, SEHEN },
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
	{ 0, 1.15, V(-48, 13, 40), V(-25, 7, 21), V(0, 15, -48), V(0, 8, -34), 68, 64, { 1.0, 0.8 } },
	{ 1.15, 2.02, V(3.8, 2.0, -9.6), V(2.5, 2.7, -8.0), V(0.4, 4.6, 0), V(0.4, 4.0, 0), 58, 52, { 1.3, 0.8 } },
	{ 2.02, 2.95, V(4, 3.0, -80), V(2, 3.6, -86), V(0, 8, 20), V(0, 34, 40), 66, 78, { 1.0, 1 } },
	{ 2.95, 3.68, V(-66, 16, -62), V(-54, 20, -70), V(0, 42, 40), V(8, 50, 20), 78, 74, { 1.1, 0.9 } },
	{ 3.68, BRUCH + 0.04, V(-1.6, 1.9, -10.5), V(-1.0, 1.4, -8.6), V(0, 11, 6), V(0, 20, 4), 84, 90, { 1.1, 1 } },
	{ BRUCH + 0.04, RIFF, V(14, 22, -28), V(8, 15, -34), V(0, 14, -62), V(0, 15, -62), 74, 70, { 1.1, 1 } },
	{ RIFF, 6.15, V(-38, 7, -12), V(-20, 15, -22), V(6, 14, -70), V(3, 18, -68), 72, 74, { 1.0, 0.9 } },
	{ 6.15, FINSTERNIS, V(5, 2.2, -45), V(-3, 1.8, -47), V(0, 26, -62), V(0, 34, -62), 84, 80, { 1.0, 1 } },
	{ FINSTERNIS, LID - 0.02, V(2.8, 4.6, -9.0), V(2.0, 5.2, -7.6), V(0.3, 6.2, 0), V(0.3, 6.6, 0), 56, 50, { 1.3, 0.8 } },
	{ LID - 0.02, ARME, V(27, 36, -72), V(19, 34, -82), V(12.8, 31.5, -98), V(12.8, 31.5, -98), 56, 50, { 1.1, 1 } },
	{ ARME, KRAKE, V(-6, 4, -24), V(3, 9, -27), V(0, 12, -62), V(0, 24, -68), 78, 82, { 1.0, 1 } },
	{ KRAKE, RUF - 0.06, V(-13, 25, -22), V(9, 28, -27), V(0, 25, -84), V(0, 29, -90), 78, 82, { 1.0, 0.9 } },
	{ RUF - 0.06, TIEFE, V(-3.6, 3.4, -9.4), V(-2.6, 2.8, -11.0), V(0.4, 8.0, 0), V(0.6, 9.6, 0), 64, 70, { 1.2, 0.8 } },
	{ TIEFE, RACHEN, V(0, 57, -58), V(0, 50, -60.5), V(0, 0, -62), V(0, 0, -62), 64, 72, { 0.95, 1 } },
	{ RACHEN, ZU - 0.09, V(13, 7, -21), V(9, 13, -23), V(0, 12, -62), V(0, 29, -62), 80, 86, { 1.0, 1 } },
	{ ZU - 0.09, SPRUNG, V(-20, 18, -14), V(-14, 26, -20), V(0, 24, -62), V(0, 62, -62), 80, 88, { 1.0, 1 } },
	{ SPRUNG, 12.36, V(-36, 71, 34), V(2, 77, 40), V(-46, 92, -62), V(-10, 126, -62), 76, 82, { 1.0, 1 } },
	{ 12.36, 12.74, V(6.4, 4.6, 9.4), V(4.2, 5.4, 7.6), V(0.4, 4.4, 0), V(-0.4, 5.0, 0), 60, 56, { 1.2, 0.8 } }, -- reitet mit
	{ 12.74, 13.30, V(34, 171, -18), V(92, 122, -8), V(9, 172, -62), V(66, 118, -62), 64, 66, { 1.0, 1 } },
	{ 13.30, EBBE + 0.06, V(24, 76, 58), V(34, 84, 72), V(84, 88, -62), V(94, 74, -62), 74, 72, { 1.0, 1 } },
	{ EBBE + 0.06, POST, V(-30, 44, 46), V(-13, 13, 26), V(0, 30, -70), V(0, 13, -60), 72, 68, { 1.0, 0.9 } },
	{ POST, 16.15, V(-8, 2.6, -15.5), V(-3.4, 2.1, -12.8), V(6, 1.4, -27), V(0.8, 2.3, -3), 60, 58, { 1.1, 0.8 } },
	{ 16.15, 99, V(-2.8, 1.7, -11.4), V(-0.6, 2.5, -11.6), V(0.7, 2.1, -5), V(0.3, 3.1, -2), 52, 50, { 1.3, 0.8 } },
}
local STOESSE = { { GRIFF, 1.6, 6 }, { WOGE + 0.4, 0.9, 1.2 }, { BRUCH, 5.0, 2.2 }, { LID, 0.6, 5 }, { ARME, 2.2, 3 }, { ARME + 0.35, 1.4, 4 }, { KRAKE, 0.9, 3 }, { RUF + 0.1, 0.9, 4 }, { TIEFE, 1.8, 2.5 }, { ZU, 5.0, 4 }, { SPRUNG, 2.6, 2.2 }, { FALL, 3.4, 3 }, { 16.05, 0.3, 8 } }

local function kamera(t: number, hoch: boolean, mit: Vector3?, flug: Vector3?): (CFrame, number)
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
	if mit then -- die Kamera reitet mit
		auge += mit
		blick += mit
	end
	if flug then -- der Flasche nachsehen
		blick = flug:Lerp(blick, x * x)
	end
	if hoch then -- hochkant weiter weg und mittiger
		auge = blick + (auge - blick) * V(k[9][2], 1, 1) * k[9][1]
		auge = V(auge.X, math.max(auge.Y, 1.2), auge.Z)
		fov = math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * 1.38)), 100)
	end
	local cf = CFrame.lookAt(auge, blick)
	local w = 0.5 * rampe(t, WOGE, BRUCH) * (if t < BRUCH then 1 else 0) + 0.45 * rampe(t, TIEFE, ZU) * (if t < ZU then 1 else 0) + 0.3 * rampe(t, ARME, ARME + 0.2) * (1 - rampe(t, 9.2, 9.5))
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
	{ GRIFF, KNALL_TON, 1.1, 1.2 }, { WOGE, WUSCH_TON, 0.5, 1.4 }, { 3.2, WUSCH_TON, 0.4, 1.6 }, { BRUCH, KNALL_TON, 0.45, 1.8 }, { RIFF, WUSCH_TON, 1.4, 0.8 }, { FINSTERNIS, KNALL_TON, 0.6, 0.8 }, { LID, KLICK_TON, 0.5, 1.4 }, { ARME, KNALL_TON, 0.8, 1.4 }, { ARME + 0.35, WUSCH_TON, 0.8, 1.2 },
	{ RUF + 0.1, KNALL_TON, 1.6, 1 }, { TIEFE, KNALL_TON, 0.5, 1.4 }, { RACHEN, WUSCH_TON, 0.4, 1.6 }, { ZU, KNALL_TON, 0.45, 2 }, { SPRUNG, KNALL_TON, 0.7, 1.6 }, { FALL, KNALL_TON, 0.55, 1.6 }, { EBBE, WUSCH_TON, 0.7, 1 }, { 16.05, KLICK_TON, 0.9, 1.4 },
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
	meine.Name = "TiefenzornEffekte"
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
	-- Sturmsee, Tempel, Himmel
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local himmel: { Form } = {}
	local meer: { Form } = {}
	local wolken: { { k: Karte, a: number, h: number, g: number, p: number } } = {}
	local regen: { Karte } = {}
	local blitze: { Karte } = {}
	local schaechte: { { k: Karte, x: number, z: number, b: number, p: number } } = {}
	local kaustik: { (CFrame, number, number) -> () } = {}
	local riff: { { f: Form, cf: CFrame, s: number, p: number, w: number } } = {}
	local perlen: { { f: Form, l: Sprite, ort: Vector3, s: number } } = {}
	local sonne, sonnenhof, bogen = sprite("sonne", RGB(255, 240, 190), 1.9), sprite("strahlen", RGB(255, 196, 120), 1.2), karte("regenbogen", RGB(255, 255, 255), 0.8)
	if mitBuehne then
		himmel = { form("himmel", "himmel_t", nil, true), form("himmel", "himmel_m", nil, true) }
		meer = { form("meer", "wasser", nil, true), form("meer_u", "unterseite", nil, true) }
		table.insert(statisch, { f = form("riffboden", "sandgrund", nil, true), cf = CFrame.identity })
		table.insert(statisch, { f = form("terrasse", "marmor"), cf = CFrame.identity })
		for i = 0, 4 do -- Säulen, einige gebrochen
			for s = -1, 1, 2 do
				local ganz = not ((i == 1 and s == 1) or (i == 3 and s == -1))
				local ort = C(s * 22.5, 0, 12 - 26 * i)
				table.insert(statisch, { f = form(if ganz then "saeule" else "saeule_b", "saeule_t"), cf = ort * grad(0, 40 * i * s, 0) })
				if not ganz then
					table.insert(statisch, { f = form("trommel", "saeule_t"), cf = C(s * 30, -1.0, 12 - 26 * i - 7) * grad(0, 30 * s, 0) })
				end
			end
		end
		table.insert(statisch, { f = form("gebaelk", "marmor"), cf = C(-22.5, 27.4, -1) * grad(0, 90, 0), s = eins(1.02) })
		-- zweiter Tempel weit hinten
		for i = -3, 3 do
			if i ~= 0 then
				table.insert(statisch, { f = form("saeule", "saeule_t"), cf = C(i * 17 - (if i > 0 then 8 else -8), -9, -236), s = eins(1.7) })
			end
		end
		table.insert(statisch, { f = form("terrasse", "marmor"), cf = C(0, -9, -212), s = V(1.9, 1.7, 0.6) })
		table.insert(statisch, { f = form("gebaelk", "marmor"), cf = C(0, 37.5, -236), s = V(3.9, 1.7, 1.7) })
		table.insert(statisch, { f = form("giebel", "marmor"), cf = C(0, 45.0, -236), s = V(3.8, 3.4, 2) })
		for i = 1, 11 do
			wolken[i] = { k = karte("wolke", RGB(70, 104, 112), 0.9), a = -1.25 + 0.25 * (i - 1) + zufall(-0.06, 0.06), h = zufall(90, 250), g = zufall(190, 330), p = zufall(0, 6) }
		end
		for i = 1, 34 do
			regen[i] = karte("aura", RGB(190, 226, 236), 0.8)
		end
		for i = 1, 3 do
			blitze[i] = karte("blitz", RGB(214, 246, 255), 2.2)
		end
		for i = 1, 11 do
			schaechte[i] = { k = karte("lichtschacht", RGB(150, 246, 240), 1.0), x = zufall(-46, 46), z = zufall(-120, 4), b = zufall(9, 22), p = zufall(0, 6) }
		end
		kaustik = { bodenbild("kaustik", RGB(190, 255, 246), 1.0), bodenbild("kaustik", RGB(150, 240, 255), 0.9) }
		local sorten = { { "geweih", "korall_rot", 7 }, { "faecher", "korall_lila", 8 }, { "roehren", "korall_gelb", 6 }, { "hirn", "korall_gruen", 5 }, { "anemone", "anemone_t", 5 }, { "geweih", "korall_gelb", 7 }, { "faecher", "korall_rot", 8 }, { "tang", "tang_t", 24 }, { "roehren", "korall_lila", 6 }, { "tang", "tang_t", 30 } }
		for i = 1, 58 do -- das Riff wächst auf Stufen, an Säulen und ringsum
			local q = sorten[(i - 1) % #sorten + 1]
			local s = if i % 2 == 0 then 1 else -1
			local aussen = i > 26
			local x, z = s * (if aussen then zufall(34, 62) else zufall(17, 26.5)), zufall(-104, if aussen then 26 else 14)
			if q[1] == "tang" then
				x = s * zufall(33, 58)
			end
			local y = if math.abs(x) < 27 then 0 elseif math.abs(x) < 30 then -2.2 elseif math.abs(x) < 33 then -4.4 else -6.4
			riff[i] = { f = form(q[1] :: string, q[2] :: string, nil, q[1] == "tang"), cf = C(x, y - 0.1, z) * grad(0, zufall(0, 360), 0), s = (q[3] :: number) * zufall(0.7, 1.25), p = zufall(0, 0.7), w = if q[1] == "tang" then 5 else 1.4 }
		end
		for i, d in { { -13, 9, 150 }, { 13, 9, -150 }, { -15, -84, 30 }, { 15, -84, -30 } } do -- Riesenmuscheln mit Leuchtperle
			local cf = C(d[1], 0.1, d[2]) * grad(0, d[3], 0)
			table.insert(statisch, { f = form("muschel", "muschel_t"), cf = cf * C(0, 0, 1.6) * grad(180, 0, 0) * C(0, -1.6, 0), s = eins(4) })
			table.insert(statisch, { f = form("muschel", "muschel_t"), cf = cf * C(0, 1.4, -2.4) * grad(-62, 180, 0) * C(0, 0, 0), s = eins(4) })
			perlen[i] = { f = form("kugel", nil, RGB(255, 250, 240), true), l = sprite("schein", RGB(160, 250, 255), 1.2), ort = (cf * C(0, 1.7, 0.4)).Position, s = 1.0 }
		end
	end
	local mosaik = form("scheibe", "mosaik", nil, true)

	-- Krone und Dreizack
	local krone = { form("krone", "gold"), form("kronenkoralle", "korall_rot"), form("kronenperlen", nil, RGB(255, 250, 240), true) }
	local dreizack = { form("dreizack", "gold"), form("dreizackband", nil, TUERKIS, true), form("dreizackstein", nil, TUERKIS) }
	local dreilicht, dreifunkel = sprite("schein", TUERKIS, 1.5), sprite("strahlen", RGB(210, 255, 248), 1.7)
	local augen = { sprite("schein", TUERKIS, 2), sprite("schein", TUERKIS, 2) }
	local siegel = { bodenbild("siegel", TUERKIS, 1.7), bodenbild("siegel", RGB(150, 230, 255), 1.5), bodenbild("schein", TUERKIS, 1.0) }
	local rufringe: { { b: (CFrame, number, number) -> (), k: Karte } } = {}
	for i = 1, 6 do
		rufringe[i] = { b = bodenbild("ring", TUERKIS, 1.6), k = karte("ring", TUERKIS, 1.5) }
	end

	-- Die Woge
	local woge = { form("woge", "woge_t", nil, true), form("krallen", nil, RGB(186, 226, 230)), form("schaum", "schaum_t", nil, true) }
	local gischt = {}
	for i = 1, 46 do
		gischt[i] = { f = sprite("gischt", if i % 3 == 0 then RGB(196, 240, 244) else RGB(250, 255, 255), 1.0), a = i * 2.39996, r = zufall(0.2, 1), h = zufall(0, 1), g = zufall(0.7, 1.4) }
	end
	local tropfen = {}
	for i = 1, 60 do
		tropfen[i] = sprite("schein", if i % 2 == 0 then RGB(214, 250, 255) else RGB(250, 255, 255), 1.4)
	end

	-- Unterwasser: Blasen, Fische, Quallen
	local blasen = {}
	for i = 1, 54 do
		blasen[i] = { f = sprite("blase", RGB(214, 255, 252), 1.0), x = zufall(-34, 34), z = zufall(-100, 6), v = zufall(7, 17), g = zufall(0.5, 2.4), p = zufall(0, 64) }
	end
	local wolkeB = {}
	for i = 1, 44 do
		wolkeB[i] = { f = sprite("blase", RGB(236, 255, 255), 1.1), a = i * 2.39996, h = zufall(-1, 1), v = zufall(0.4, 1), g = zufall(0.8, 3.4) }
	end
	local fische = {}
	for i = 1, 84 do
		fische[i] = { f = form("fisch", "fisch" .. tostring(i % 3 + 1), nil, true), a = i * 2.39996, r = zufall(0, 1), h = i / 84, s = zufall(1.5, 3.0), v = zufall(0.85, 1.2) }
	end
	local quallen = {}
	for i = 1, 9 do
		quallen[i] = { g = form("qualle", "qualle_t", nil, true), t = form("quallenfaden", nil, RGB(255, 190, 255), true), l = sprite("schein", if i % 2 == 0 then RGB(120, 220, 255) else RGB(240, 130, 255), 1.4), a = i * 0.7 + 0.3, r = zufall(24, 44), h = zufall(8, 40), s = zufall(2.6, 5.0), p = zufall(0, 6) }
	end

	-- Der Krake
	local krakenkopf = form("k_kopf", "krake_t")
	local krakenaugen, lider, augenglut = { form("k_auge", "krakenauge", nil, true), form("k_auge", "krakenauge", nil, true) }, {}, { sprite("schein", RGB(255, 170, 50), 1.5), sprite("schein", RGB(255, 170, 50), 1.5) }
	for i = 1, 4 do
		lider[i] = form("k_lid", "krake_t")
	end
	local ARMZAHL, GLIEDER = 8, 15
	local fangarme = {}
	for i = 1, ARMZAHL do
		fangarme[i] = {}
		for j = 1, GLIEDER do
			fangarme[i][j] = form("k_glied", "krakenarm")
		end
	end
	local tinte = {}
	for i = 1, 22 do
		tinte[i] = { f = sprite("dunst", if i % 2 == 0 then RGB(30, 8, 44) else RGB(12, 4, 24), 0.9), a = i * 2.39996, r = zufall(0.3, 1), h = zufall(-1, 1) }
	end

	-- Der Hai
	local hai = { form("h_rumpf", "hai_t"), form("h_zahn_o", "zahn_t"), form("h_gaumen", "rachen_t", nil, true), form("h_linien", nil, TUERKIS, true), form("h_auge", nil, RGB(255, 214, 70), true), form("h_pupille", nil, RGB(10, 14, 24), true) }
	local haikiefer = { form("h_kiefer", "hai_t"), form("h_zahn_u", "zahn_t"), form("h_schlund", "rachen_t", nil, true) }
	local haischwanz = { form("h_schwanz1", "hai_t"), form("h_schwanz2", "hai_t") }
	local haiflossen = { form("h_flosse", "hai_t"), form("h_flosse", "hai_t") }
	local haiaugen = { sprite("schein", RGB(255, 230, 120), 1.8), sprite("schein", RGB(255, 230, 120), 1.8), sprite("schein", TUERKIS, 1.0) }
	local loch, lochrand = form("scheibe", "abgrund", nil, true), bodenbild("ring", TUERKIS, 1.3)
	local brocken = {}
	for i = 1, 26 do
		brocken[i] = { f = form("brocken", "marmor"), a = i / 26 * 6.283 + zufall(-0.1, 0.1), r = zufall(15, 23), s = zufall(1.4, 3.8), h = zufall(4, 40), d = zufall(60, 260) }
	end
	local wirbel = {}
	for i = 1, 5 do
		wirbel[i] = bodenbild("ring", if i % 2 == 0 then TUERKIS else RGB(230, 255, 255), 1.3)
	end
	local bisslicht, bissring = sprite("schein", RGB(224, 255, 250), 2.1), sprite("strahlen", RGB(200, 255, 246), 1.8)

	-- Sprung aus dem Meer
	local kronen = { form("wasserkrone", "spritz_t", nil, true), form("wasserkrone", "spritz_t", nil, true) }
	local perlenregen = { form("tropfen", "schaum_t", nil, true), form("tropfen", "schaum_t", nil, true) }
	local saeulen = { form("wassersaeule", "spritz_t", nil, true), form("wassersaeule", "spritz_t", nil, true) }
	local wellenringe = {}
	for i = 1, 6 do
		wellenringe[i] = bodenbild("ring", RGB(250, 255, 255), 1.3)
	end
	local springer = {}
	for i = 1, 12 do
		springer[i] = { f = form("fisch", "fisch" .. tostring(i % 3 + 1)), x = zufall(-90, 90), z = zufall(-120, -24), t0 = zufall(0, 0.9), h = zufall(12, 34), s = zufall(3, 6), v = zufall(-30, 30) }
	end

	-- Flaschenpost
	local flasche = { form("flasche", "glas", nil, true), form("korken", "kork_t"), form("flaschenwasser", "wasser", nil, true), form("flaschenkante", nil, RGB(150, 208, 198), true) }
	local flaschenglanz = sprite("funkel", RGB(255, 255, 255), 1.8)
	local schatten = bodenbild("schein", RGB(8, 20, 28), 1)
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
	type Puppe = { wurzel: BasePart, teile: { { any } }, n: number, start: CFrame?, schatten: (CFrame, number, number) -> (), huelle: Sprite }
	local puppen: { Puppe } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #puppen < 12 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1, schatten = bodenbild("schein", RGB(8, 20, 28), 1), huelle = sprite("blase", RGB(226, 255, 252), 1.1) }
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
				tag.luft.Parent = nil -- sonst wirkt der Unterwassernebel nicht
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
	local function abend(t: number): number
		return if t > ZU + 0.2 then 1 else 0
	end
	local function pegel(t: number): number -- Meeresspiegel
		local y = mix(-4.6, -12.5, weich(rampe(t, WOGE, 3.4)))
		y = mix(y, FLUT, rein(rampe(t, BRUCH - 0.02, BRUCH + 0.10)))
		return mix(y, -5.4, weich(rampe(t, EBBE + 0.02, 15.0)) ^ 0.8)
	end
	local function finster(t: number): number -- wie dunkel es unter Wasser ist
		return weich(rampe(t, FINSTERNIS - 0.25, FINSTERNIS + 0.15)) * (1 - 0.45 * weich(rampe(t, KRAKE - 0.2, KRAKE + 0.3))) * (1 - 0.5 * weich(rampe(t, ZU, ZU + 0.3)))
	end

	-- Der Hai: Lage zur Zeit t (Nase = +Z des Modells), Größe, Maulöffnung
	local function haiLage(t: number): (CFrame, number, number)
		if t < RACHEN then -- von oben gesehen: kommt aus dem Schwarzen näher
			local x = rampe(t, TIEFE + 0.15, RACHEN)
			local k = mix(0.12, 0.92, x ^ 1.7)
			return C(2 * math.sin(t * 5) * (1 - x), 0.6 - 0.16 * HAI * k, FERN) * grad(0, 60 - 60 * x, 0) * grad(-90, 0, 0), HAI * k, 8 + 44 * weich(rampe(t, TIEFE + 0.3, RACHEN - 0.05))
		elseif t < SPRUNG then
			local y = mix(-46, 4, weich(rampe(t, RACHEN - 0.1, ZU)) * 0.6 + 0.4 * rampe(t, RACHEN - 0.1, ZU) ^ 2) + 62 * rein(rampe(t, ZU + 0.05, SPRUNG))
			local maul = mix(56, 0, rein(rampe(t, ZU - 0.10, ZU)))
			return C(0, y, FERN) * grad(0, 6 * math.sin(t * 8) + 90 * weich(rampe(t, ZU, SPRUNG)), 0) * grad(-90, 0, 0), HAI, maul
		end
		local s = rampe(t, SPRUNG, FALL + 0.22)
		local p = V(mix(-78, 98, s), 20 + 130 * math.sin(math.pi * s), FERN)
		local neig = math.deg(math.atan2(176, 130 * math.pi * math.cos(math.pi * s)))
		return C(p) * grad(0, 0, -neig) * grad(0, 90 + 14 * math.sin(s * 5), 0) * grad(-90, 0, 0), HAI, 14 * math.sin(math.pi * s)
	end
	local function reiter(t: number): Vector3 -- Verschiebung des Spielers
		if t >= SPRUNG and t < EBBE - 0.02 then
			local cf = haiLage(t)
			local p = cf * V(0, 0.445 * HAI, 0.20 * HAI)
			local n = (cf * V(0, 1, 0.20)) - cf * V(0, 0, 0.20)
			local ort = p + n.Unit * 2.6
			return ort - V(0, 3, 0)
		end
		local h = 3.2 * buckel(t, BRUCH, EBBE, 0.6)
		return V(0.3 * math.sin(t * 1.3) * math.min(h, 1), h + 0.5 * math.sin(t * 1.9) * math.min(h, 1) + 1.6 * buckel(t, RUF, TIEFE + 0.6, 0.3), 0)
	end

	local function zeichneWelt(t: number, unter: boolean, camPos: Vector3)
		mosaik(basis * C(0, 0.12, FERN), V(16, 1, 16), if t < TIEFE + 0.1 or t > EBBE then 0 else 1)
		if not mitBuehne then
			return
		end
		if not gebaut then
			gebaut = true
			for _, s in statisch do
				s.f(basis * s.cf, s.s or eins(1), 0)
			end
		end
		local ab = abend(t)
		himmel[1](basis, eins(980), if unter or ab == 0 then 0 else 1)
		himmel[2](basis, eins(966), if unter or ab == 0 then 1 else 0)
		local y = pegel(t)
		local ruhig = if ab == 1 then 0.45 else 1.25
		meer[1](basis * C(26 * math.sin(t * 0.5) + 5 * t, y, 9 * t % 90 - 40), V(1, ruhig, 1), if unter then 1 else 0)
		meer[2](basis * C(6 * t, y, 8 * t % 90 - 40), V(1, 1.2, 1), if unter then 0 else 1)
		local sda = ab == 1 and not unter
		sonne(basis * V(-120, 96, -640), 170, if sda then 0 else 1, 0)
		sonnenhof(basis * V(-120, 96, -630), 700, if sda then 0.45 else 1, t * 4)
		local bg = weich(rampe(t, EBBE + 0.2, 15.0))
		bogen(basis * C(60, -40, -420) * grad(0, 180, 0), 620, 620, if sda and bg > 0 then 1 - 0.55 * bg else 1)
		for i, w in wolken do
			local a = w.a + t * 0.012
			local f = if ab == 1 then RGB(255, 168, 130):Lerp(RGB(190, 110, 180), i / 11) else RGB(74, 108, 116):Lerp(RGB(30, 56, 70), (i % 4) / 3)
			local ort = V(math.sin(a) * 700, w.h * (if ab == 1 then 1.25 else 1), -math.cos(a) * 700)
			w.k(CFrame.lookAt(basis * ort, basis.Position), w.g * 1.7, w.g, if unter then 1 else 0.12, nil, nil, f)
		end
		-- Regen und Blitze
		for i, r in regen do
			local nass = ab == 0 and not unter
			local x = (t * 2.6 + i * 0.381) % 1
			local cpos = basis:PointToObjectSpace(camPos)
			local o = basis * V(cpos.X - 30 + (i * 7.3) % 60, cpos.Y + 22 - 44 * x, cpos.Z - 34 + (i * 11.9) % 68)
			r(achse(o, o + basis.Rotation * V(-1.6, 9, 0)), 0.22, 9, if nass then 0.55 else 1)
		end
		for i, b in blitze do
			local z = ({ 0.42, 1.52, 3.05 })[i]
			local e = t - z
			local hell = if e > 0 and e < 0.32 then math.max(0, math.sin(e * 40)) * (1 - e / 0.32) + 0.3 * (1 - e / 0.32) else 0
			local ort = ({ V(-170, 130, -520), V(-150, 120, 480), V(210, 140, 440) })[i]
			b(CFrame.lookAt(basis * ort, basis * V(0, 130, 0)), 150, 290, if hell > 0.02 then 1 - hell else 1)
		end
		-- Licht im Wasser
		local hell = (if unter then 1 else 0) * (1 - 0.92 * finster(t))
		for i, s in schaechte do
			local oben_ = basis * V(s.x + 5 * math.sin(t * 0.4 + s.p), FLUT, s.z)
			local unten_ = basis * V(s.x - 16, -4, s.z + 10)
			s.k(achse(unten_, oben_), s.b, (oben_ - unten_).Magnitude, 1 - 0.34 * hell * (0.7 + 0.3 * math.sin(t * 1.7 + s.p)))
		end
		kaustik[1](basis * C(3 * math.sin(t * 0.7), 0.30, -36) * grad(0, 6 * math.sin(t * 0.5), 0), 100, 1 - 0.40 * hell)
		kaustik[2](basis * C(-3 * math.sin(t * 0.9), 0.36, -38) * grad(0, 60 + 7 * math.sin(t * 0.6), 0), 84, 1 - 0.30 * hell)
		for i, k in riff do
			local g = schwung(rampe(t, RIFF - 0.15 + k.p, RIFF + 0.55 + k.p))
			local w = k.w * math.sin(t * 1.6 + i) * (if unter then 1 else 0.3)
			local welk = if t > EBBE and k.w == 5 then 0.35 else 1
			k.f(if g > 0.01 then basis * k.cf * grad(w, 0, w * 0.7) else WEG, V(1, welk, 1) * (k.s * math.max(g, 0.02)), if g > 0.01 then 0 else 1)
		end
		for i, p in perlen do
			p.f(basis * C(p.ort), eins(p.s), 0)
			p.l(basis * p.ort, 7 + math.sin(t * 3 + i), 0.45, 0)
		end
	end

	local function zeichneWoge(t: number)
		local auf = weich(rampe(t, WOGE, 3.9))
		local da = t > WOGE + 0.05 and t < BRUCH + 0.08
		local bruch_ = rein(rampe(t, BRUCH - 0.18, BRUCH + 0.08))
		local h = mix(6, 82, auf) * (1 - 0.35 * bruch_)
		local z = mix(190, 34, weich(rampe(t, WOGE, BRUCH - 0.1))) - 70 * bruch_
		local cf = basis * C(0, pegel(math.min(t, BRUCH - 0.03)) - 0.02 * h, z) * grad(-10 * bruch_ + 1.2 * math.sin(t * 3), 0, 0)
		for _, f in woge do
			f(if da then cf else WEG, V(105, h, 82), if da then 0 else 1)
		end
		local ab = abend(t)
		for i, g in gischt do
			local ort, gr, tr, dr = V(0, -500, 0), 1, 1, i * 40
			if t > WOGE + 0.4 and t < BRUCH - 0.02 then -- Schaum am Kamm
				local x = -160 + 320 * ((i * 0.618) % 1)
				local y = (t * 0.9 + g.h) % 1
				ort = V(x, 0.97 * h * (1 - 0.25 * (x / 185) ^ 2) + 4 * math.sin(i) - 9 * y * y, z - 0.35 * 82 - 26 * y)
				gr, tr = (9 + 12 * y) * g.g, 0.15 + 0.85 * y ^ 1.5 + 0.7 * (1 - auf)
			elseif t >= BRUCH - 0.02 and t < BRUCH + 0.55 then -- Aufprall: alles weiß
				local y = rampe(t, BRUCH - 0.02, BRUCH + 0.55)
				local cp = basis:PointToObjectSpace(cam.CFrame.Position)
				local vor = basis:VectorToObjectSpace(cam.CFrame.LookVector) * (14 + 22 * g.r)
				ort = cp + vor + V(math.sin(g.a) * 62 * g.r, math.cos(g.a) * 40 * g.r, 0) * (0.8 + 1.0 * y)
				gr, tr, dr = 24 * g.g * (0.8 + y), 0.12 + 0.88 * rampe(y, 0.05, 0.75), i * 40 + y * 90
			else -- Eintauchen und Auftauchen des Hais
				for _, q in { { SPRUNG, -66 }, { FALL, 84 } } do
					local y = rampe(t, q[1], q[1] + 1.1)
					if y > 0 and y < 1 and t < EBBE + 0.05 then
						local r = (14 + 34 * g.r) * raus(y)
						ort = V(q[2] + math.sin(g.a) * r, FLUT + 44 * g.h * math.sin(math.pi * math.min(y * 1.15, 1)), FERN + math.cos(g.a) * r)
						gr, tr = (8 + 16 * y) * g.g, 0.1 + 0.9 * y ^ 1.6
					end
				end
			end
			local farbe = if ab == 1 then RGB(255, 236, 214):Lerp(RGB(214, 236, 250), (i % 3) / 3) else nil
			g.f(basis * ort, gr, math.clamp(tr, 0, 1), dr, nil, farbe)
		end
		for i, d in tropfen do
			local ort, gr, tr = V(0, -500, 0), 0.1, 1
			for _, q in { { SPRUNG, -66, 1.0 }, { FALL, 84, 1.3 } } do
				local e = t - q[1]
				if e > 0 and e < 1.6 and t < EBBE + 0.05 then
					local a = i * 2.39996
					local v = 12 + 34 * ((i * 0.618) % 1)
					local y = (40 + 46 * ((i * 0.377) % 1)) * q[3] * e - 44 * e * e
					ort, gr, tr = V(q[2] + math.sin(a) * v * (0.4 + e), FLUT + y, FERN + math.cos(a) * v * (0.4 + e)), 2.4, if y > 0 then 0.05 else 1
				end
			end
			if t > SPRUNG + 0.2 and t < FALL and i % 2 == 0 then -- Wasser läuft vom Hai ab
				local x = (t * 1.4 + i * 0.27) % 1
				local alt = haiLage(math.max(t - 0.45 * x, SPRUNG))
				local o = alt * V(math.sin(i) * 0.34 * HAI, -0.2 * HAI, (-1.8 + 2.6 * ((i * 0.618) % 1)) * HAI)
				if o.Y - 30 * x * x > FLUT then
					ort, gr, tr = o - V(0, 30 * x * x, 0), 2.2 * (1 - 0.5 * x), 0.05 + 0.6 * x
				end
			end
			d(basis * ort, gr, tr, 0, nil, if ab == 1 and i % 2 == 1 then RGB(255, 220, 180) else nil)
		end
	end

	local function zeichneDreizack(t: number, hand: Vector3, pin: CFrame, kopfCF: CFrame): Vector3
		local cf = C(hand) * basis.Rotation * pin
		local laut = 0
		for _, z in { GRIFF, BRUCH - 0.1, RIFF, RUF + 0.12, TIEFE, ZU, SPRUNG + 0.3 } do
			if t > z - 0.03 then
				laut = math.max(laut, math.exp(-math.max(t - z, 0) * 5))
			end
		end
		laut = math.max(laut, 0.5 * buckel(t, WOGE, BRUCH, 0.4), 0.5 * buckel(t, RUF, ZU, 0.2))
		for i, f in dreizack do
			f(cf, eins(1), 0, 0, if i > 1 then TUERKIS:Lerp(RGB(255, 255, 255), 0.2 + 0.6 * laut) else nil)
		end
		local spitze = cf * V(0, 3.6, 0)
		dreilicht(spitze, 3 + 4 * laut, 0.5 - 0.2 * laut, 0)
		dreifunkel(spitze, 1 + 6 * laut, if laut > 0.02 then 1 - 0.7 * laut else 1, t * 60)
		-- glühende Augen im Dunkeln
		local gl = weich(rampe(t, FINSTERNIS + 0.05, FINSTERNIS + 0.25)) * (1 - weich(rampe(t, TIEFE + 0.4, RACHEN)))
		for i, a in augen do
			a(kopfCF * V(if i == 1 then 0.27 else -0.27, 0.03, -0.72), 0.9, if gl > 0 then 1 - 0.85 * gl else 1, 0)
		end
		local w = raus(rampe(t, GRIFF, GRIFF + 0.45))
		local weg = rampe(t, 2.9, 3.6)
		siegel[1](basis * C(0, 0.40, 0) * grad(0, t * 26, 0), 30 * w, if w > 0 then 0.12 + 0.88 * weg else 1)
		siegel[2](basis * C(0, 0.46, FERN) * grad(0, -t * 20, 0), 46 * raus(rampe(t, GRIFF + 0.12, GRIFF + 0.7)), if t > GRIFF + 0.12 then 0.2 + 0.8 * weg else 1)
		siegel[3](basis * C(0, 0.36, 0), 66 * w, if w > 0 then 0.55 + 0.45 * weg else 1)
		for i, q in rufringe do -- der Ruf in die Tiefe
			local x = rampe(t, RUF + 0.12 + 0.10 * i, RUF + 0.75 + 0.10 * i)
			local tr = if x > 0 and x < 1 then 0.1 + 0.9 * x else 1
			q.b(basis * C(0, 7.5 - 3 * x, 0), 4 + 74 * raus(x), tr)
			q.k(CFrame.lookAt(spitze, cam.CFrame.Position), 1 + 22 * raus(x), 1 + 22 * raus(x), if i % 2 == 0 then tr else 1)
		end
		return spitze
	end

	local function armZiel(i: number, t: number): Vector3 -- Spitze des Fangarms, hier hängt der Gegner
		local a = i / 8 * 2 * math.pi + 0.35
		local hoch = weich(rampe(t, ARME + 0.25, KRAKE + 0.3))
		local r = mix(12, 8.6, hoch)
		return V(math.sin(a) * r + math.sin(t * 2 + i) * 0.8, mix(13, 25, hoch) + 1.6 * math.sin(t * 1.7 + i * 2), FERN + math.cos(a) * r)
	end
	local function zeichneTiere(t: number, unter: boolean)
		-- Blasen
		for i, b in blasen do
			local y = (b.p + t * b.v) % FLUT
			local da = unter and t > BRUCH
			b.f(basis * V(b.x + math.sin(t * 3 + i) * 0.8, y, b.z), b.g, if da then 0.25 else 1, 0)
		end
		for i, b in wolkeB do
			local ort, gr, tr = V(0, -500, 0), 1, 1
			for k, q in { { BRUCH, V(0, 12, FERN), 30, 1.4 }, { ARME, V(0, 4, FERN), 26, 1.0 }, { RACHEN - 0.1, V(0, -4, FERN), 24, 1.1 }, { ZU, V(0, 26, FERN), 34, 0.6 } } :: { { any } } do
				local x = rampe(t, q[1], (q[1] :: number) + (q[4] :: number))
				if x > 0 and x < 1 then
					local r = (q[3] :: number) * raus(x) * b.v
					ort = (q[2] :: Vector3) + V(math.sin(b.a) * r, b.h * r * 0.6 + 16 * x, math.cos(b.a) * r)
					gr, tr = b.g * (0.6 + x), 0.1 + 0.9 * x * x
				end
			end
			b.f(basis * ort, gr, if unter then tr else 1, 0)
		end
		-- Fischschwarm: kommt aus der Ferne, wirbelt um die Gegner, flieht vor der Finsternis
		local da = unter and t > BRUCH + 0.2 and t < 8.0
		for i, f in fische do
			local function ort(q: number): Vector3
				local rein_ = weich(rampe(q, RIFF - 0.3, RIFF + 1.0 + 0.3 * f.r))
				local flucht = rein(rampe(q, FINSTERNIS - 0.15, FINSTERNIS + 0.75))
				local a = f.a + q * 2.3 * f.v + 1.5 * flucht
				local r = mix(100, 13 + 13 * f.r * f.r, rein_) + 130 * flucht
				return V(math.sin(a) * r, 3 + 42 * f.h + 2.5 * math.sin(q * 2 + i) + 14 * flucht, FERN + math.cos(a) * r)
			end
			if da then
				local p, n = ort(t), ort(t + 0.03)
				f.f(CFrame.lookAt(basis * p, basis * n) * grad(0, 180 + 13 * math.sin(t * 22 + i * 2), 0), eins(f.s), 0)
			else
				f.f(WEG, eins(1), 1)
			end
		end
		for i, q in quallen do
			local d = unter and t > RIFF and t < ZU - 0.10
			local puls = math.sin(t * 3.2 + q.p)
			local a = q.a + t * 0.05
			local s = q.s * weich(rampe(t, RIFF, RIFF + 1.2 + 0.1 * i))
			local cf = basis * C(math.sin(a) * q.r, q.h + 2.2 * t % 60 * 0.3 + puls * 0.8, FERN + 14 + math.cos(a) * q.r) * grad(8 * math.sin(t + i), 0, 8 * math.cos(t * 0.8 + i))
			q.g(if d then cf else WEG, V(1 + 0.10 * puls, 1 - 0.14 * puls, 1 + 0.10 * puls) * math.max(s, 0.02), if d then 0.12 else 1)
			q.t(if d then cf else WEG, V(1 + 0.08 * puls, 1 - 0.08 * puls, 1 + 0.08 * puls) * math.max(s, 0.02), if d then 0 else 1)
			q.l(cf * V(0, 0.2 * s, 0), 4.6 * s, if d then 0.52 else 1, 0)
		end
	end

	local function zeichneKrake(t: number)
		local flucht = rein(rampe(t, TIEFE + 0.22, RACHEN))
		local da = t > FINSTERNIS and flucht < 1
		local auf = weich(rampe(t, FINSTERNIS, LID + 0.2))
		local kopf_ = basis * C(0, mix(6, 30, auf) + 1.2 * math.sin(t * 1.5) - 10 * flucht, mix(-140, -112, auf) - 120 * flucht) * grad(4 * math.sin(t * 1.1) + 6, 4 * math.sin(t * 0.9), 3 * math.sin(t * 0.7))
		local puls = 1 + 0.02 * math.sin(t * 5)
		krakenkopf(if da then kopf_ else WEG, V(1, puls, 1) * KRAKENS, if da then 0 else 1)
		local schreck = weich(rampe(t, TIEFE + 0.02, TIEFE + 0.14))
		local offen = weich(rampe(t, LID, LID + 0.16)) * (1 - 0.9 * math.exp(-((t - 8.82) / 0.05) ^ 2))
		for i, a in krakenaugen do
			local s = if i == 1 then 1 else -1
			local ort = kopf_ * C(s * 0.42 * KRAKENS, 0.05 * KRAKENS, 0.42 * KRAKENS) * grad(0, s * 20, 0)
			local blick_ = grad(mix(4 + 3 * math.sin(t * 2.3), 24, schreck), -s * 14 + 9 * math.sin(t * 1.3), 0)
			a(if da then ort * blick_ else WEG, eins(0.175 * KRAKENS), if da then 0 else 1)
			local w = mix(1, mix(36, 62, schreck), offen)
			lider[i](if da then ort * grad(-w, 0, 0) else WEG, eins(0.196 * KRAKENS), if da then 0 else 1)
			lider[i + 2](if da then ort * grad(w * 0.8, 0, 0) * grad(0, 0, 180) else WEG, eins(0.194 * KRAKENS), if da then 0 else 1)
			augenglut[i](ort * V(0, 0, 0.2 * KRAKENS), 20, if da and offen > 0.05 then 1 - 0.42 * offen else 1, 0)
		end
		-- Fangarme
		for i, arm in fangarme do
			local a = i / 8 * 2 * math.pi + 0.35
			local x = raus(rampe(t, ARME + 0.03 * i, ARME + 0.55 + 0.03 * i)) * (1 - rein(rampe(t, TIEFE + 0.02 * i, TIEFE + 0.50)))
			local ada = x > 0.01
			local aus = V(math.sin(a), 0, math.cos(a))
			local fuss = V(math.sin(a) * 25, -7, FERN + math.cos(a) * 25)
			local ziel = armZiel(i, t)
			local p1, p2 = fuss + V(0, 20, 0) + aus * 7, ziel + V(0, 13, 0) + aus * 11
			local seite = V(aus.Z, 0, -aus.X)
			local function kurve(u: number): Vector3
				if u < 0.72 then
					local v = u / 0.72
					local w = 1 - v
					return fuss * w ^ 3 + p1 * (3 * w * w * v) + p2 * (3 * w * v * v) + (ziel + aus * 2.7) * v ^ 3 + seite * (2.2 * math.sin(t * 2.4 + i * 1.7 + u * 6) * v * w * 2)
				end
				local v = (u - 0.72) / 0.28 -- wickelt sich um den Gegner
				local b = v * 1.45 * 2 * math.pi
				local r = 2.7 - 0.7 * v
				return ziel + aus * (math.cos(b) * r) + seite * (math.sin(b) * r) - V(0, 3.4 * v - 0.4, 0)
			end
			for j, f in arm do
				local u0, u1 = (j - 1) / GLIEDER * x, j / GLIEDER * x
				if ada then
					local p, q = kurve(u0), kurve(u1)
					local g = mix(3.5, 0.8, (u0 / math.max(x, 0.01)) ^ 0.8)
					f(basis * stange(p, q, (V(0, p.Y, FERN) - p) + V(0, 0.01, 0)), V(g, (q - p).Magnitude * 1.12 + 0.1, g), 0)
				else
					f(WEG, eins(1), 1)
				end
			end
		end
		for i, k in tinte do
			local y = rampe(t, TIEFE + 0.2, RACHEN + 0.4)
			local r = 40 * raus(y) * k.r
			k.f(basis * V(math.sin(k.a) * r, 28 + k.h * 24 * y, FERN - 44 + math.cos(k.a) * r * 0.5), 20 + 34 * raus(y), if y > 0 and y < 1 then 0.12 + 0.88 * y * y else 1, i * 50 + 40 * y)
		end
	end

	local function zeichneHai(t: number, unter: boolean)
		local lage, s, maul = haiLage(t)
		local da = t > TIEFE + 0.15 and t < EBBE - 0.05
		local cf = basis * lage
		local wedel = 9 * math.sin(t * (if t < SPRUNG then 13 else 7)) * (if t < SPRUNG then 1 else 1.4)
		for _, f in hai do
			f(if da then cf else WEG, eins(s), if da then 0 else 1)
		end
		local kcf = cf * C(0, -0.13 * s, 0.20 * s) * grad(maul, 0, 0) * C(0, 0.13 * s, -0.20 * s)
		for _, f in haikiefer do
			f(if da then kcf else WEG, eins(s), if da then 0 else 1)
		end
		local s1 = cf * C(0, 0, -0.66 * s) * grad(0, wedel, 0) * C(0, 0, 0.66 * s)
		local s2 = s1 * C(0, 0, -1.37 * s) * grad(0, wedel * 1.7, 0) * C(0, 0, 1.37 * s)
		haischwanz[1](if da then s1 else WEG, eins(s), if da then 0 else 1)
		haischwanz[2](if da then s2 else WEG, eins(s), if da then 0 else 1)
		for i, f in haiflossen do
			local q = if i == 1 then 1 else -1
			local r = cf * C(q * 0.37 * s, -0.16 * s, -0.02 * s) * (if q > 0 then grad(0, 0, -24 + 7 * math.sin(t * 5)) else grad(0, 0, 180 + 24 - 7 * math.sin(t * 5)))
			f(if da then r else WEG, eins(s * 0.86), if da then 0 else 1)
		end
		for i, a in haiaugen do
			local q = if i == 1 then 1 else -1
			if i < 3 then
				a(cf * V(q * 0.27 * s, 0.13 * s, 0.86 * s), 0.30 * s, if da and unter then 0.35 else 1, 0)
			else
				a(cf * V(0, 0.1 * s, 0.2 * s), 2.2 * s, if da and unter then 0.72 else 1, 0)
			end
		end
		-- der Abgrund
		local auf = schwung(rampe(t, TIEFE, TIEFE + 0.3))
		local zu = t > EBBE
		local offen = auf > 0.01 and not zu
		loch(if offen then basis * C(0, 0.14, FERN) else WEG, V(22 * math.max(auf, 0.02), 1, 22 * math.max(auf, 0.02)), if offen then 0 else 1)
		lochrand(basis * C(0, 0.5, FERN) * grad(0, t * 40, 0), 48 * auf, if offen and unter then 0.35 else 1)
		for i, b in brocken do
			local e = t - TIEFE - 0.02
			local x = rampe(e, 0, 1.5)
			local p = V(math.sin(b.a) * (b.r + 11 * raus(x)), 0.4 + b.h * raus(x) * 0.8 + math.sin(t + i), FERN + math.cos(b.a) * (b.r + 11 * raus(x)))
			local sda = e > 0 and t < SPRUNG
			b.f(if sda then basis * C(p) * grad(b.d * raus(x), b.d * 0.7 * raus(x), i * 50) else WEG, eins(b.s), if sda then 0 else 1)
		end
		for i, w in wirbel do
			local x = (t * 1.5 + i / 5) % 1
			local wda = t > TIEFE + 0.1 and t < RACHEN and unter
			w(basis * C(0, 0.7 + 0.1 * i, FERN) * grad(0, t * 90 + i * 30, 0), 46 * (1 - x) + 2, if wda then 0.45 + 0.55 * math.abs(x * 2 - 1) else 1)
		end
		local e = t - ZU
		bisslicht(basis * V(0, 27, FERN), 130, if e > 0 and e < 0.22 then 0.05 + 0.95 * e / 0.22 else 1, 0)
		bissring(basis * V(0, 27, FERN), 90 + 160 * math.max(e, 0), if e > 0 and e < 0.4 then 0.1 + 0.9 * e / 0.4 else 1, 15)
		-- Wasserkronen
		for i, q in { { SPRUNG - 0.02, -66, 1.25, 30 }, { FALL - 0.02, 84, 1.5, 40 } } do
			local x = rampe(t, q[1], q[1] + q[3])
			local wda = x > 0 and x < 1 and t < EBBE + 0.05
			local hoch = math.sin(math.pi * math.min(x * 1.08 + 0.06, 1))
			local mitte = basis * C(q[2], FLUT - 2, FERN)
			kronen[i](if wda then mitte * grad(0, i * 50, 0) else WEG, V((0.45 + 0.75 * raus(x)) * q[4] * 1.25, q[4] * 1.35 * hoch + 0.1, (0.45 + 0.75 * raus(x)) * q[4] * 1.25), if wda then 0.16 + 0.84 * rampe(x, 0.7, 1) else 1)
			perlenregen[i](if wda then mitte * C(0, q[4] * 0.7 * hoch, 0) * grad(0, i * 80, 0) else WEG, V((0.4 + 1.1 * raus(x)) * q[4] * 1.3, q[4] * 1.7 * hoch + 0.1, (0.4 + 1.1 * raus(x)) * q[4] * 1.3), if wda then 0 else 1)
			saeulen[i](if wda then mitte else WEG, V(q[4] * 0.62, q[4] * (if i == 1 then 1.5 else 2.3) * hoch + 0.1, q[4] * 0.62), if wda then 0.04 + 0.96 * rampe(x, 0.8, 1) else 1)
		end
		for i, w in wellenringe do
			local z = if i < 4 then SPRUNG + 0.12 * i else FALL + 0.12 * (i - 3)
			local x = rampe(t, z, z + 1.5)
			w(basis * C(if i < 4 then -66 else 84, FLUT + 1.6, FERN), 30 + 190 * raus(x), if x > 0 and x < 1 and not unter and t < EBBE then 0.2 + 0.8 * x else 1)
		end
		for i, f in springer do
			local x = rampe(t, SPRUNG + 0.1 + f.t0, SPRUNG + 0.9 + f.t0)
			local fda = x > 0 and x < 1 and t < EBBE
			local function ort(q: number): Vector3
				return V(f.x + f.v * q, FLUT - 3 + f.h * 4 * q * (1 - q), f.z)
			end
			f.f(if fda then CFrame.lookAt(basis * ort(x), basis * ort(x + 0.02)) * grad(0, 180, 0) else WEG, eins(f.s), if fda then 0 else 1)
		end
	end

	local function zeichnePuppen(t: number, flasche_: CFrame)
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
			local m = V(s.X, 0, s.Z - FERN)
			local n = k.n
			local arm = (zahl - 1) % 8 + 1
			local schweb = weich(rampe(t, BRUCH + 0.05, 5.3))
			local ort = V(m.X * (1 - 0.1 * schweb), s.Y, m.Z * (1 - 0.1 * schweb) + FERN):Lerp(V(m.X * 0.9, 14 + 3 * math.sin(n * 2.1) + 1.2 * math.sin(t * 1.6 + n), m.Z * 0.9 + FERN), schweb)
			local fang = weich(rampe(t, ARME + 0.28, ARME + 0.62))
			if fang > 0 then
				ort = ort:Lerp(armZiel(arm, t) + V(0, -1.2, 0), fang)
				local frei = weich(rampe(t, TIEFE + 0.2, RACHEN + 0.3))
				ort = ort:Lerp(V(m.X * 0.42, 27 + 2.5 * math.sin(n * 1.7), m.Z * 0.42 + FERN), frei)
			end
			local wirbel_ = schweb * (1 - 0.7 * fang)
			local kipp = grad(24 * wirbel_ * math.sin(t * 1.3 + n), (60 * t * wirbel_ + 40 * n) * wirbel_, 30 * wirbel_ * math.cos(t * 1.1 + n * 2))
			if t > BRUCH and t < 5.4 then -- von der Woge herumgeschleudert
				kipp *= grad(720 * raus(rampe(t, BRUCH, 5.4)) * (if n % 2 == 0 then 1 else -1), 0, 0)
			end
			local cf = welt * C(ort) * s.Rotation * kipp
			local da = t < ZU
			local klein = t > POST - 0.1
			if klein then
				local g = 0.27
				local hopp = math.abs(math.sin(t * 9 + n * 1.9)) * 0.22
				local mini = flasche_ * C(0.42 * (if zahl % 2 == 0 then 1 else -1), -0.30 + hopp, -2.0 + 0.44 * ((zahl - 1) % 8)) * grad(0, 90 + 25 * math.sin(t * 3 + n), 6 * math.sin(t * 8 + n))
				for _, q in k.teile do
					local kopie: BasePart, orig: BasePart = q[2], q[1]
					local rel: CFrame = q[3]
					kopie.Transparency = if zahl <= 8 then orig.Transparency else 1
					kopie.Size = orig.Size * g
					kopie.CFrame = mini * C(rel.Position * g) * rel.Rotation
				end
			else
				for _, q in k.teile do
					local kopie: BasePart = q[2]
					kopie.Transparency = if da then (q[1] :: BasePart).Transparency else 1
					if da then
						kopie.CFrame = cf * q[3]
					end
				end
			end
			k.huelle(cf.Position, 8.4 + 0.4 * math.sin(t * 4 + n), if da and t > BRUCH + 0.3 and t < ARME + 0.4 then 0.12 elseif da and t > ARME then 0.30 else 1, 0)
			k.schatten(welt * C(ort.X, 0.5, ort.Z), 5, if da and t > GRIFF and ort.Y < 6 then 0.45 else 1)
		end
	end

	local function flaschenLage(t: number): (CFrame, number)
		local x = rampe(t, POST - 0.1, 16.05)
		local y = raus(x)
		local p = V(mix(9, 0.9, y), 1.38 + 0.5 * math.abs(math.sin(x * 9)) * (1 - x), mix(-34, -5.4, y))
		return C(p) * grad(0, 90 + 30 * (1 - y), 0), 900 * (1 - y)
	end
	local function zeichneFlasche(t: number)
		local lage, roll = flaschenLage(t)
		local cf = basis * lage
		local da = t > POST - 0.1
		flasche[3](if da then cf else WEG, eins(1), if da then 0.35 else 1)
		flasche[1](if da then cf * grad(0, 0, roll) else WEG, eins(1), if da then 0.74 else 1)
		flasche[4](if da then cf * grad(0, 0, roll) else WEG, eins(1), if da then 0.4 else 1)
		flasche[2](if da then cf * grad(0, 0, roll) else WEG, eins(1), if da then 0 else 1)
		local g = rampe(t, 16.7, 17.3)
		flaschenglanz(cf * V(-0.4, 1.0, 1.0), 1.5 * math.sin(math.pi * g), if g > 0 and g < 1 then 0.05 else 1, 90 * g)
	end

	local function zeichne(t: number)
		local unter = false
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local mit: Vector3? = if t >= 12.36 and t < 12.74 then reiter(t) else nil
			local flug: Vector3? = if t >= POST and t < 16.15 then flaschenLage(t).Position else nil
			local lage, fov = kamera(t, hochkant, mit, flug)
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			unter = (mitBuehne and lage.Position.Y < pegel(t)) == true
			zeigeGegner(t < GRIFF)
		end
		posiere(gelenke, t, reiter(t))
		local wurzel = char:FindFirstChild("HumanoidRootPart") :: BasePart
		local rechts = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or wurzel) :: BasePart
		local kopfT = (char:FindFirstChild("Head") or wurzel) :: BasePart
		local pin = posiere({}, t, V(0, 0, 0))
		zeichneWelt(t, unter, cam.CFrame.Position)
		for _, f in krone do
			f(kopfT.CFrame, eins(0.86), 0)
		end
		zeichneWoge(t)
		zeichneDreizack(t, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0), pin, kopfT.CFrame)
		zeichneTiere(t, unter or not mitBuehne)
		zeichneKrake(t)
		zeichneHai(t, unter or not mitBuehne)
		zeichnePuppen(t, welt * flaschenLage(t))
		zeichneFlasche(t)
		schatten(basis * C(0, 0.34, 0), 6, if t < BRUCH or t > EBBE then 0.45 else 1)

		if eigene and cc then
			local ab = abend(t)
			local f = finster(t)
			if mitBuehne then
				local b = 0
				for _, z in { 0.42, 1.52, 3.05 } do
					local e = t - z
					if e > 0 and e < 0.32 then
						b = math.max(b, (1 - e / 0.32) * (0.5 + 0.5 * math.sin(e * 40)))
					end
				end
				if unter then
					Lighting.Brightness = mix(2.0, 0.9, f)
					Lighting.Ambient = RGB(92, 170, 184):Lerp(RGB(40, 58, 104), f)
					Lighting.OutdoorAmbient = RGB(100, 184, 196):Lerp(RGB(46, 66, 116), f)
					Lighting.ColorShift_Top = RGB(0, 40, 44):Lerp(RGB(0, 14, 40), f)
					Lighting.FogColor = RGB(22, 128, 152):Lerp(RGB(4, 14, 40), f)
					Lighting.FogStart = 8
					Lighting.FogEnd = mix(260, 210, f)
				else
					Lighting.Brightness = mix(1.7 + 2 * b, 2.8, ab)
					Lighting.Ambient = RGB(92, 116, 128):Lerp(RGB(190, 140, 122), ab)
					Lighting.OutdoorAmbient = RGB(100, 126, 138):Lerp(RGB(200, 150, 130), ab)
					Lighting.ColorShift_Top = RGB(8, 26, 34):Lerp(RGB(64, 30, 0), ab)
					Lighting.FogStart = 0
					Lighting.FogEnd = 100000
			if tag.luft then
				tag.luft.Parent = nil -- sonst wirkt der Unterwassernebel nicht
			end
				end
			end
			local hell, kontrast, satt = 0, 0.16, 0.20
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { GRIFF, 0.16, 7 }, { BRUCH, 0.25, 8 }, { LID, 0.10, 7 }, { ARME, 0.10, 6 }, { RUF + 0.12, 0.16, 5 }, { ZU + 0.05, 0.24, 5 }, { SPRUNG, 0.22, 4 }, { FALL, 0.10, 4 }, { 16.05, 0.06, 6 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, b in { { GRIFF, RGB(120, 255, 236) }, { ARME, RGB(255, 140, 150) }, { ZU, RGB(150, 240, 255) } } :: { { any } } do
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
	local name = "Tiefenzorn" .. tostring(start)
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
			warn("Tiefenzorn:", fehler)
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
		warn("Tiefenzorn konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (R3) und Knopf auf dem Handy
ContextActionService:BindAction("Tiefenzorn", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.ButtonR3)
ContextActionService:SetTitle("Tiefenzorn", "Dreizack")
