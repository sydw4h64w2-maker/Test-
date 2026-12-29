--!strict
-- Pharaonenfluch (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(44, 20, 24) -- Kontur
local GLUTROT = RGB(255, 200, 110) -- Kontur, wenn etwas glüht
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
	sphinx = 0.16, sphinxnase = 0.12, obelisk = 0.10, ball = 0.024, k_leib = 0.16, k_kopf = 0.16, k_decke_r = 0.16, k_decke_l = 0.16, k_bein1 = 0.14, k_bein2 = 0.12, k_fluegel_r = 0.16, k_fluegel_l = 0.16,
	glaskrone = 0.14, sa_unten = 0.05, sa_deckel = 0.05, mumie = 0.04, st_gold = 0.014, nemes = 0.022, kragen = 0.018, brocken1 = 0.05, brocken2 = 0.05, brocken3 = 0.05,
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
			p.Reflectance = if textur == "gold" then 0.20 elseif textur == "glas_t" then 0.30 elseif textur == "lapis_t" or textur == "obsidian_t" then 0.14 else 0 -- Metall spiegelt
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
local STRUDEL, KAEFER, ROLLEN, RAMPE = 2.35, 3.35, 4.15, 5.50 -- Treibsand, der Skarabäus bricht hervor, die Kugel rollt, die Pyramide beginnt
local SPITZE, SPRUNG, ZUENDEN, SCHLAG = 6.90, 7.35, 8.25, 9.30 -- oben angekommen, Sprung, die Obelisken zünden die Kugel, der Schlag
local SARG, DECKEL, NASE, SCHLUSS = 12.25, 13.00, 14.10, 15.95 -- Särge, Mumien, die Nase der Sphinx, Schlussbild
local FERN = -CFG.ENTFERNUNG
local GOLD_L, TUERKIS, SAND = RGB(255, 206, 90), RGB(90, 236, 220), RGB(244, 204, 134)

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
-- pin hält hier die Neigung des Stabs (x vor/zurück, z zur Seite)
local WARTEN = pose({ root = { 0, -14, 0 }, ra = { 58, 0, 20 }, la = { -8, 0, -30 }, rb = { 4, 0, 10 }, lb = { -6, 0, -11 }, kopf = { 2, 10, 0 }, pin = { 0, 0, 4 } })
local WIRBELN = pose({ root = { 8, 0, 0 }, ra = { 172, 0, 10 }, la = { 30, 0, -70 }, rb = { 10, 0, 14 }, lb = { -14, 0, -14 }, kopf = { 12, 0, 0 }, pin = { 0, 0, 0 } })
local STOSS = pose({ root = { -12, 0, 0 }, ra = { 62, 0, 4 }, la = { 58, 0, -46 }, rb = { 34, 0, 14 }, lb = { -28, 0, -14 }, kopf = { 8, 0, 0 }, tief = { 0.5 }, pin = { 0, 0, 0 } })
local HOCH = pose({ root = { 6, 0, 0 }, ra = { 150, 0, 14 }, la = { 118, 0, -40 }, rb = { 12, 0, 14 }, lb = { -14, 0, -14 }, kopf = { 14, 0, 0 }, pin = { 6, 0, 0 } })
local HOCH2 = pose({ root = { 6, 180, 0 }, ra = { 150, 0, 14 }, la = { 118, 0, -40 }, rb = { 12, 0, 14 }, lb = { -14, 0, -14 }, kopf = { 14, 0, 0 }, pin = { 6, 0, 0 } })
local SPRINGEN = pose({ root = { -20, 0, 0 }, ra = { 150, 0, 20 }, la = { 40, 0, -60 }, rb = { 70, 0, 8 }, lb = { -40, 0, -8 }, kopf = { 18, 0, 0 }, pin = { -30, 0, 0 } })
local REITEN = pose({ root = { -10, -16, 0 }, ra = { 96, 0, 12 }, la = { 20, 0, -66 }, rb = { 30, 0, 18 }, lb = { -30, 0, -18 }, kopf = { 8, 12, 0 }, tief = { 0.45 }, pin = { -72, 0, 0 } })
local BREMSEN = pose({ root = { 14, 0, 0 }, ra = { 160, 0, 16 }, la = { 120, 0, -40 }, rb = { 34, 0, 16 }, lb = { -10, 0, -16 }, kopf = { 0, 0, 0 }, tief = { 0.3 }, pin = { 10, 0, 0 } })
local AUSHOLEN = pose({ root = { 10, 110, 0 }, ra = { 120, 0, 70 }, la = { 120, 0, 30 }, rb = { 40, 0, 14 }, lb = { -40, 0, -14 }, kopf = { 6, 56, 0 }, pin = { 60, 0, -70 } })
local TREFFEN = pose({ root = { -26, 220, 0 }, ra = { 88, 0, -10 }, la = { 88, 0, 14 }, rb = { -30, 0, 14 }, lb = { 44, 0, -14 }, kopf = { 14, -30, 0 }, pin = { -118, 0, 16 } })
local NACHSCHWUNG = pose({ root = { -30, 290, 0 }, ra = { 60, 0, -50 }, la = { 70, 0, -30 }, rb = { -20, 0, 14 }, lb = { 30, 0, -14 }, kopf = { 10, -70, 0 }, pin = { -150, 0, 60 } })
local STOLZ = pose({ root = { 2, 196, 0 }, ra = { 60, 0, 24 }, la = { -8, 0, -34 }, rb = { 6, 0, 12 }, lb = { -8, 0, -13 }, kopf = { 4, 0, 0 }, pin = { 0, 0, 4 } })
local NASEHIN = pose({ root = { 2, 318, 0 }, ra = { 60, 0, 24 }, la = { -8, 0, -34 }, rb = { 6, 0, 12 }, lb = { -8, 0, -13 }, kopf = { 4, 0, 0 }, pin = { 0, 0, 4 } })
local ERSCHRECKT = pose({ root = { 10, 318, 0 }, ra = { 70, 0, 40 }, la = { 150, 0, 10 }, rb = { 6, 0, 10 }, lb = { -6, 0, -10 }, kopf = { -6, 0, 0 }, pin = { 0, 0, 14 } })
local ACHSELN = pose({ root = { 2, 318, 0 }, ra = { 70, 0, 56 }, la = { 60, 0, -66 }, rb = { 4, 0, 10 }, lb = { -4, 0, -10 }, kopf = { 0, 40, 12 }, pin = { 0, 0, 10 } })
local JUBEL = pose({ root = { 6, 188, 0 }, ra = { 170, 0, 16 }, la = { 20, 0, -62 }, rb = { 12, 0, 16 }, lb = { -12, 0, -16 }, kopf = { 10, 0, 0 }, pin = { 0, 0, -8 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.14, WARTEN }, { 1.36, WIRBELN }, { GRIFF - 0.16, WIRBELN }, { GRIFF - 0.02, STOSS }, { 2.35, STOSS }, { 2.70, HOCH }, { 3.42, HOCH }, { 3.52, STOSS }, { 3.66, SPRINGEN }, { 4.02, SPRINGEN }, { 4.18, REITEN }, { SPITZE, REITEN }, { SPITZE + 0.1, BREMSEN }, { SPRUNG - 0.04, STOSS },
	{ SPRUNG + 0.12, SPRINGEN }, { ZUENDEN - 0.1, SPRINGEN }, { ZUENDEN + 0.15, HOCH2 }, { 8.86, HOCH2 }, { 9.04, AUSHOLEN }, { SCHLAG - 0.10, AUSHOLEN }, { SCHLAG, TREFFEN }, { SCHLAG + 0.14, NACHSCHWUNG }, { 10.2, NACHSCHWUNG }, { 10.6, STOLZ }, { NASE - 0.12, STOLZ }, { NASE + 0.05, NASEHIN }, { NASE + 0.98, NASEHIN }, { NASE + 1.06, ERSCHRECKT },
	{ NASE + 1.32, ERSCHRECKT }, { NASE + 1.46, ACHSELN }, { SCHLUSS - 0.02, ACHSELN }, { SCHLUSS + 0.2, JUBEL }, { 99, JUBEL },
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
	{ 0, 1.14, V(4, 4, 116), V(2, 7, 25), V(0, 26, -60), V(0, 17, -60), 72, 66, { 1.0, 0.9 } },
	{ 1.14, GRIFF - 0.04, V(-5.8, 1.1, -9.4), V(-4.6, 2.0, -7.8), V(-0.1, 4.0, 0), V(-0.1, 4.4, 0), 60, 58, { 1.3, 0.8 } },
	{ GRIFF - 0.04, 2.60, V(8.5, 5, 13), V(5, 10, 15), V(0, 2, -16), V(0, -2, -58), 72, 72, { 1.1, 0.7 } },
	{ 2.60, KAEFER, V(-34, 9, -40), V(-26, 13, -41), V(2, -5, -62), V(2, -7, -62), 72, 66, { 1.0, 0.9 } },
	{ KAEFER, ROLLEN, V(27, 4, -122), V(33, 8, -146), V(0, 9, -70), V(0, 16, -112), 74, 80, { 1.0, 0.9 } },
	{ ROLLEN, 4.82, V(-10, 3.6, -38), V(-6, 2.4, -25), V(1, 8, 0), V(0, 9, 0), 72, 86, { 1.0, 0.9 } }, -- vor der Kugel her
	{ 4.82, RAMPE - 0.12, V(33, 7, 0), V(28, 13, -6), V(0, 10, 12), V(0, 11, 8), 84, 80, { 1.3, 0.9 } }, -- nebenher
	{ RAMPE - 0.12, 6.20, V(14, 12, 74), V(9, 3, 60), V(0, 14, 0), V(0, 18, -10), 78, 86, { 1.0, 0.8 } }, -- hinterher
	{ 6.20, SPITZE + 0.08, V(104, 92, -306), V(66, 146, -352), V(0, 108, -368), V(0, 160, -404), 66, 62, { 1.0, 1 } },
	{ SPITZE + 0.08, 7.86, V(34, 158, -364), V(44, 206, -346), V(0, 184, -408), V(0, 274, -362), 84, 86, { 1.0, 0.9 } },
	{ 7.86, 8.84, V(-44, 284, -364), V(-32, 293, -362), V(0, 302, -343), V(1, 305, -345), 72, 66, { 1.0, 0.9 } },
	{ 8.84, SCHLAG + 0.12, V(21, 304, -363), V(17, 306, -362), V(1, 307, -346), V(1, 307, -345), 80, 76, { 1.1, 0.8 } },
	{ SCHLAG + 0.12, 10.05, V(12, 26, -40), V(8, 15, -27), V(0, -14, 24), V(0, -20, 26), 80, 92, { 1.0, 0.9 } }, -- mit der Sonne
	{ 10.05, ZU + 0.05, V(-30, 4, 2), V(-27, 5, -3), V(0, 96, -150), V(0, 16, -64), 86, 82, { 1.0, 0.9 } },
	{ ZU + 0.05, SARG - 0.04, V(24, 12, -4), V(36, 32, 16), V(0, 10, -62), V(0, 7, -62), 82, 74, { 1.0, 0.9 } },
	{ SARG - 0.04, NASE - 0.04, V(20, 3.0, 2), V(14, 4.2, -5), V(7, 5.4, -27), V(7, 5.0, -26), 70, 62, { 1.35, 0.8 } },
	{ NASE - 0.04, NASE + 0.99, V(52, 24, -66), V(55, 19, -68), V(74, 30, -108), V(71, 12, -100), 62, 66, { 1.0, 1 } },
	{ NASE + 0.99, SCHLUSS - 0.04, V(-9.4, 19.3, -24.6), V(-10.2, 19.1, -23.8), V(-16.6, 18.3, -18.0), V(-16.4, 18.3, -18.0), 60, 52, { 1.25, 1 } },
	{ SCHLUSS - 0.04, 99, V(5, 8.0, 26), V(-8.5, 17.4, 8.5), V(-6, 17, -40), V(-13, 17.2, -20), 80, 70, { 1.0, -0.5 } },
}
local STOESSE = { { GRIFF, 2.0, 4 }, { STRUDEL, 1.2, 2.5 }, { KAEFER, 3.6, 3 }, { ROLLEN, 2.4, 4 }, { RAMPE, 1.8, 3 }, { SPITZE + 0.08, 2.4, 4 }, { ZUENDEN, 1.6, 3 }, { SCHLAG, 4.4, 4 }, { ZU, 6.5, 2.2 }, { SARG + 0.1, 0.7, 4 }, { DECKEL + 0.2, 0.7, 5 }, { NASE + 0.62, 1.2, 6 } }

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
	local w = 0.35 * (rampe(t, ROLLEN, RAMPE) * (if t < SPITZE then 1 else 0) + rampe(t, SCHLAG + 0.1, ZU) * (if t < ZU then 1 else 0))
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
	{ GRIFF, KNALL_TON, 1.0, 1.2 }, { STRUDEL, WUSCH_TON, 0.45, 1.6 }, { KAEFER, KNALL_TON, 0.6, 1.8 }, { ROLLEN, KNALL_TON, 0.8, 1.2 }, { RAMPE, WUSCH_TON, 0.6, 1.4 }, { SPITZE + 0.08, KNALL_TON, 0.8, 1.6 }, { SPRUNG, WUSCH_TON, 1.2, 1.2 },
	{ ZUENDEN, WUSCH_TON, 0.7, 1.6 }, { ZUENDEN + 0.3, KNALL_TON, 0.7, 1.4 }, { SCHLAG, KNALL_TON, 1.4, 2 }, { SCHLAG, KLICK_TON, 0.5, 2 }, { SCHLAG + 0.1, WUSCH_TON, 0.45, 2 }, { ZU, KNALL_TON, 0.35, 2 }, { ZU + 0.2, KLICK_TON, 0.7, 2 },
	{ SARG, WUSCH_TON, 0.7, 1.2 }, { DECKEL + 0.2, KLICK_TON, 0.5, 1.4 }, { NASE + 0.62, KNALL_TON, 1.2, 1 }, { SCHLUSS, WUSCH_TON, 0.8, 1.2 },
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
	meine.Name = "PharaonenfluchEffekte"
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
	-- Die Wüste
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local wolken: { { f: Sprite, d: Vector3, g: number } } = {}
	local himmel: Form? = nil
	local finster: Form? = nil
	local deckel: Form? = nil
	local trichter: Form? = nil
	local sonne: { Sprite } = {}
	local flirren: { { f: Sprite, x: number, y: number, z: number, g: number, p: number } } = {}
	local function dazu(f: Form, cf: CFrame, s: Vector3?)
		table.insert(statisch, { f = f, cf = cf, s = s })
	end
	local PY = V(0, 0, -420) -- Mitte der großen Pyramide
	local SPHINX = C(80, 0, -122) * grad(0, -33, 0)
	if mitBuehne then
		himmel = form("himmel", "himmel_t", nil, true)
		finster = form("himmel", nil, RGB(26, 14, 58), true)
		dazu(form("duenen", "sand_t", nil, true), C(0, 0, FERN))
		deckel = form("deckel", "sand_t", nil, true)
		trichter = form("trichter", "sand_t", nil, true)
		for i = 1, 6 do -- kleine Sphingen säumen den Weg hinter dem Helden
			local s = if i % 2 == 0 then 1 else -1
			local cf = C(21 * s, 0, 38 + 27 * math.floor((i - 1) / 2)) * grad(0, -90 * s, 0)
			dazu(form("sphinx", "stein_t", nil, true), cf * C(0, 3.4, 0), eins(0.36))
			dazu(form("sphinxnase", "stein_t", nil, true), cf * C(0, 3.4, 0), eins(0.36))
			dazu(form("sphinxgold", "gold", nil, true), cf * C(0, 3.4, 0), eins(0.36))
			dazu(form("obeliskspitze", "stein_t", nil, true), cf * C(0, -40.6, 0), V(3.0, 1, 6.2))
		end
		for i = 1, 10 do -- Säulen an der Rennstrecke
			local s = if i % 2 == 0 then 1 else -1
			local k = math.floor((i - 1) / 2)
			local kaputt = i == 3 or i == 6 or i == 9
			dazu(form(if kaputt then "saeule_kaputt" else "saeule", "saeule_t", nil, true), C(41 * s, 0, -140 - 27 * k) * grad(0, 40 * i, 0), eins(1.1))
		end
		for _, p in { { -62, 6, 0, 1.2 }, { -76, -16, 100, 1.5 }, { -70, 24, 200, 1.0 }, { 82, 22, 160, 1.3 }, { 80, -8, 40, 1.05 }, { 74, 46, 300, 1.4 }, { -88, -84, 250, 1.4 }, { -74, -100, 30, 1.1 }, { 52, -150, 210, 1.3 }, { -46, 62, 90, 1.5 }, { 48, 74, 10, 1.2 } } do
			local cf = C(p[1], -0.4, p[2]) * grad(0, p[3], 0)
			dazu(form("palmstamm", "stamm_t", nil, true), cf, eins(p[4]))
			dazu(form("palmblatt", "blatt_t", nil, true), cf, eins(p[4]))
			dazu(form("datteln", "dattel_t", nil, true), cf, eins(p[4]))
		end
		for _, p in { { -330, -560, 0.62 }, { 300, -600, 0.5 }, { 420, -420, 0.34 } } do
			dazu(form("pyramide", "block_t", nil, true), C(p[1], -2, p[2]), eins(p[3]))
			dazu(form("pyr_gold", "gold", nil, true), C(p[1], -2, p[2]), eins(p[3]))
		end
		for i = 1, 15 do
			local a = -1.6 + 3.2 * (i / 15) + zufall(-0.08, 0.08)
			local h = zufall(0.10, 0.42)
			wolken[i] = { f = sprite("wolke", RGB(255, 255, 255), 1.0), d = V(math.sin(a), h, -math.cos(a)).Unit, g = zufall(260, 480) }
		end
		sonne = { sprite("schein", RGB(255, 238, 190), 1.2), sprite("strahlen", RGB(255, 246, 214), 1.4), sprite("schein", RGB(255, 255, 240), 2.2) }
		for i = 1, 60 do -- Sandkörner im Wind
			flirren[i] = { f = sprite("schein", RGB(255, 236, 180), 1.2), x = zufall(0, 90), y = zufall(0, 40), z = zufall(0, 90), g = zufall(0.12, 0.34), p = zufall(0, 6) }
		end
	end
	local nase = form("sphinxnase", "stein_t")
	local grosse = { form("sphinx", "stein_t"), form("sphinxgold", "gold", nil, true), form("sphinxauge", nil, RGB(30, 20, 26), true), form("sphinxweiss", nil, RGB(250, 240, 220), true) }

	-- Pyramide und Obelisken gehören zum Angriff
	local pyramide = { form("pyramide", "block_t", nil, true), form("treppe", "block_t", nil, true), form("pyr_gold", "gold", nil, true) }
	local OBELISK = { V(-46, 0, -30), V(46, 0, -30), V(-46, 0, -100), V(46, 0, -100) }
	local obelisken = {}
	for i = 1, 4 do
		obelisken[i] = { form("obelisk", "hiero_t"), form("obeliskspitze", "gold", nil, true) }
	end
	local strahlen_ = {}
	for i = 1, 4 do
		strahlen_[i] = { k = form("strahl", nil, RGB(255, 250, 214), true), h = form("strahl", nil, RGB(255, 196, 70), true), l = sprite("schein", GOLD_L, 1.8) }
	end

	-- Zeichen und Strudel
	local siegel = bodenbild("siegel", RGB(20, 170, 200), 1.0)
	local strudel = { bodenbild("strudel", RGB(255, 232, 176), 1.1), bodenbild("strudel", RGB(104, 54, 24), 0.9) }
	local glyphen = {}
	for i = 1, 14 do
		glyphen[i] = { f = sprite("glyphe" .. tostring((i - 1) % 8 + 1), if i % 2 == 0 then RGB(255, 150, 20) else RGB(20, 190, 210), 1.0), a = i / 14 * 6.283, h = zufall(2, 9) }
	end

	-- Skarabäus
	local kaefer_ = {
		fest = { form("k_leib", "obsidian_t"), form("k_kopf", "gold"), form("k_auge", nil, TUERKIS, true), form("k_sonne", nil, GOLD_L, true) },
		decke = { form("k_decke_r", "lapis_t"), form("k_decke_l", "lapis_t") }, saum = form("k_saum", "gold", nil, true),
		fluegel = { form("k_fluegel_r", "fluegel_t"), form("k_fluegel_l", "fluegel_t") },
		bein1 = {}, bein2 = {},
	}
	for i = 1, 6 do
		kaefer_.bein1[i] = form("k_bein1", "gold")
		kaefer_.bein2[i] = form("k_bein2", "gold")
	end
	local kaeferlicht = sprite("schein", GOLD_L, 1.2)

	-- Die Kugel, die zur Sonne wird
	local ball, ballglut, ballkern = form("ball", "ballsand_t"), form("ball", "glut_t", nil, true), form("ball", nil, RGB(255, 236, 150), true)
	local ballschein = { sprite("schein", RGB(255, 190, 70), 1.8), sprite("strahlen", RGB(255, 236, 170), 1.8), sprite("schein", RGB(255, 250, 220), 2.0) }
	local schweif = {}
	for i = 1, 26 do
		schweif[i] = sprite(if i % 2 == 0 then "gischt" else "schein", if i % 3 == 0 then RGB(255, 214, 110) else RGB(255, 116, 20), 1.0)
	end

	-- Glas
	local glas = { form("glaskrone", "glas_t"), form("glasschale", "glas_t", nil, true) }
	local glasglut = { form("glaskrone", nil, RGB(255, 170, 60), true), form("glasschale", nil, RGB(255, 210, 110), true) }
	local glanz = {}
	for i = 1, 14 do
		glanz[i] = { f = sprite("funkel", RGB(255, 255, 255), 2.0), a = i * 2.39996, r = zufall(26, 36), h = zufall(5, 24), p = zufall(0, 1) }
	end

	-- Särge und Mumien
	local saerge = {}
	for i = 1, 5 do
		saerge[i] = { u = form("sa_unten", "gold"), d = form("sa_deckel", "sarko_t"), m = form("mumie", "bandage_t"), k = form("mu_krone", "gold", nil, true), a = form("mu_auge", nil, RGB(255, 70, 30), true), s = form("mu_schlitz", nil, RGB(34, 18, 26), true), b = form("mu_binde", "bandage_t", nil, true) }
	end

	-- Stab, Kopftuch, Kragen
	local stab = { form("st_gold", "gold"), form("st_lapis", "lapis_t", nil, true), form("st_fluegel", "gold", nil, true) }
	local stabsonne = form("st_sonne", nil, GOLD_L, true)
	local stablicht, stabstrahl = sprite("schein", GOLD_L, 1.4), sprite("strahlen", RGB(255, 244, 200), 1.7)
	local tracht = { form("nemes", "nemes_t"), form("nemes_gold", "gold", nil, true), form("kragen", "kragen_t") }

	-- Staub, Funken, Brocken
	local kraenze: { Form } = {}
	for i = 1, 4 do
		kraenze[i] = form("funkenkranz", nil, if i % 2 == 0 then RGB(255, 246, 190) else RGB(255, 190, 70), true)
	end
	local funken = {}
	for i = 1, 80 do
		funken[i] = { f = form("funke", nil, if i % 3 == 0 then RGB(255, 250, 210) else RGB(255, 190, 80), true), a = i * 2.39996, v = zufall(0.35, 1.15), h = zufall(0.4, 1.3), d = zufall(0.8, 1.25), s = zufall(0.7, 1.4) }
	end
	local brocken = {}
	for i = 1, 30 do
		brocken[i] = { f = form("brocken" .. tostring(i % 3 + 1), "ballsand_t"), a = i * 2.39996, v = zufall(0.4, 1.1), h = zufall(14, 40), d = zufall(200, 600), s = zufall(0.8, 2.6) }
	end
	local staub = {}
	for i = 1, 60 do
		staub[i] = { f = sprite(if i % 2 == 0 then "dunst" else "gischt", SAND, 1.0), a = i * 2.39996, v = zufall(0.5, 1.2), g = zufall(14, 30) }
	end
	local spur = {}
	for i = 1, 30 do
		spur[i] = { f = sprite(if i % 2 == 0 then "dunst" else "gischt", SAND, 1.0), s = zufall(-1, 1), g = zufall(9, 17) }
	end
	local ringe = {}
	for i = 1, 6 do
		ringe[i] = bodenbild("ring", if i % 2 == 0 then RGB(255, 250, 214) else GOLD_L, 1.6)
	end
	local blitzlicht, blitzstern = sprite("schein", RGB(255, 224, 150), 1.6), sprite("strahlen", RGB(255, 246, 210), 1.8)
	local schatten = bodenbild("schein", RGB(70, 34, 20), 1)
	local grossschatten = bodenbild("schein", RGB(70, 34, 20), 1)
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
				tag.luft.Parent = nil -- sonst wirkt der Wüstendunst nicht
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
	-- Bahn der Kugel: erst über den Sand, dann die Treppe der Pyramide hinauf
	local START_S, KNICK = -132, 138 -- hier landet die Kugel, so weit ist es bis zur Pyramide
	local function pfad(s: number): CFrame -- Ort auf dem Boden, -Z zeigt in Fahrtrichtung
		local w = 45 * weich(math.clamp((s - KNICK + 14) / 28, 0, 1))
		local ort: Vector3
		if s <= KNICK then
			ort = V(0, 0, START_S - s)
		elseif s < KNICK + 212 then
			local u = (s - KNICK) * 0.70711
			ort = V(0, u + 1.6, START_S - KNICK - u)
		else
			ort = V(0, 151.5, START_S - KNICK - 150 - (s - KNICK - 212))
			w = 0
		end
		local rund = math.max(1 - math.abs(s - KNICK) / 14, 0) -- der Knick am Fuß ist rund
		return C(ort + V(0, 2.4 * rund * rund, 0)) * grad(w, 0, 0)
	end
	local function strecke(t: number): number
		if t < RAMPE then
			return KNICK * rampe(t, ROLLEN, RAMPE) ^ 1.35
		end
		local x = rampe(t, RAMPE, SPITZE)
		return KNICK + 194 * (0.75 * x + 0.25 * raus(x))
	end
	local OBEN = V(0, 303, -336) -- hier wartet die Kugel auf den Schlag
	local ZIEL = V(0, 1, FERN)
	local SCHLAGORT = V(3, 309, -356)
	local function radius(t: number): number
		if t < ROLLEN then
			return 4 + 4 * weich(rampe(t, 2.7, ROLLEN))
		end
		return mix(8, 14, rampe(t, ROLLEN, SPITZE)) - 5.5 * weich(rampe(t, ZUENDEN + 0.05, ZUENDEN + 0.45)) + 1.2 * math.max(math.sin(math.pi * rampe(t, ZUENDEN + 0.4, ZUENDEN + 0.75)), 0)
	end
	local function kugelort(t: number): Vector3
		local r = radius(t)
		if t < KAEFER then
			return V(0, -13, FERN)
		elseif t < ROLLEN then
			local x = rampe(t, KAEFER, ROLLEN)
			return V(0, mix(-13, r, math.min(x * 3, 1)) + 22 * 4 * x * (1 - x), mix(FERN, START_S, x))
		elseif t < SPITZE + 0.06 then
			local cf = pfad(strecke(t))
			local hopp = 1.6 * math.abs(math.sin((t - ROLLEN) * 13)) * (1 - 0.6 * rampe(t, ROLLEN, RAMPE))
			return cf * V(0, r + hopp, 0)
		elseif t < SCHLAG then
			local a = pfad(strecke(SPITZE + 0.06)) * V(0, r, 0)
			local x = rampe(t, SPITZE + 0.06, ZUENDEN - 0.05)
			return a:Lerp(OBEN, raus(x)) + V(0, 1.4 * math.sin(t * 3), 0) * rampe(t, ZUENDEN - 0.3, ZUENDEN)
		end
		return OBEN:Lerp(ZIEL, rampe(t, SCHLAG, ZU) ^ 1.45)
	end
	local ENDORT = C(-21, 0, -13) * grad(0, 196, 0)
	local function kaeferlage(t: number): CFrame
		if t < KAEFER then
			return C(0, -40, FERN + 20)
		elseif t < ROLLEN then
			local x = rampe(t, KAEFER, ROLLEN)
			return C(0, -30 + 30 * raus(math.min(x * 1.5, 1)) + 14 * 4 * x * (1 - x), mix(FERN + 14, START_S + 26, x)) * grad(34 * (1 - x) - 18 * math.sin(math.pi * x) * x, 0, 0)
		elseif t < SPITZE + 0.06 then
			local hopp = 0.5 * math.abs(math.sin(t * 26))
			return pfad(strecke(t) - radius(t) * 0.75 - 18.5) * C(0, hopp, 0) * grad(1.5 * math.sin(t * 26), 0, 1.5 * math.sin(t * 13))
		elseif t < 10.6 then
			local a = pfad(strecke(SPITZE + 0.06) - 28.5)
			local x = rampe(t, SPITZE + 0.06, SPITZE + 0.55)
			local b = C(0, 158 + 1.5 * math.sin(t * 4), -414) * grad(14, 180 * weich(rampe(t, 7.7, 8.4)), 0)
			return a:Lerp(b, weich(x))
		end
		local x = rampe(t, 10.95, 11.95)
		local a = C(-60, 70, -20) * grad(-20, 230, 0)
		local cf = a:Lerp(ENDORT, raus(x))
		-- er dreht sich zur Sphinx um, danach wieder nach vorn
		local zur = weich(rampe(t, NASE - 0.1, NASE + 0.05)) * (1 - weich(rampe(t, SCHLUSS - 0.12, SCHLUSS + 0.05)))
		return cf * grad(0, 122 * zur, 0) * C(0, 0.18 * math.sin(t * 3), 0)
	end
	local function fluegelauf(t: number): number
		return math.max(buckel(t, KAEFER + 0.06, ROLLEN - 0.05, 0.12), buckel(t, SPITZE + 0.08, 12.05, 0.18), weich(rampe(t, SCHLUSS + 0.05, SCHLUSS + 0.35)))
	end
	local SATTEL = V(0, 15.0, -7.2)
	local function held(t: number): Vector3
		if t < 3.60 then
			return V(0, 0, 0)
		elseif t < ROLLEN then
			local x = rampe(t, 3.60, ROLLEN)
			return V(0, 0, 0):Lerp(kaeferlage(ROLLEN) * SATTEL, x) + V(0, 34 * 4 * x * (1 - x), 0)
		elseif t < SPRUNG then
			return kaeferlage(t) * SATTEL
		elseif t < 10.6 then
			local x = rampe(t, SPRUNG, ZUENDEN)
			return (kaeferlage(SPRUNG) * SATTEL):Lerp(SCHLAGORT, raus(x)) + V(0, 1.5 * math.sin(t * 2.4), 0) * x + V(0, -30, -10) * rampe(t, SCHLAG + 0.2, 10.4) ^ 2
		end
		return kaeferlage(t) * SATTEL
	end
	local function heldrichtung(t: number): number -- Drehung der ganzen Figur
		if t < 10.6 then
			return if t > ZUENDEN - 0.2 then 180 else 0
		end
		return 0
	end

	local function dunkel(t: number): number -- die Obelisken saugen das Tageslicht in die Kugel
		return weich(rampe(t, ZUENDEN - 0.32, ZUENDEN + 0.40)) * (1 - rampe(t, ZU + 0.02, ZU + 0.45))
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
		local du = dunkel(t)
		if finster then
			finster(CFrame.new(camPos) * basis.Rotation * grad(0, 90, 0), eins(1460), 1 - 0.80 * du)
		end
		for i, w in wolken do
			w.f(camPos + basis:VectorToWorldSpace(w.d * 1300), w.g, 0.02 + 0.98 * du, 0, w.g * 0.62)
			local _ = i
		end
		local sd = V(0.30, 0.52, -0.80).Unit
		local puls = 1 + 0.04 * math.sin(t * 5)
		sonne[1](camPos + basis:VectorToWorldSpace(sd * 1250), 760 * puls, 0.35 + 0.65 * du, 0)
		sonne[2](camPos + basis:VectorToWorldSpace(sd * 1240), 620, 0.45 + 0.55 * du, t * 6)
		sonne[3](camPos + basis:VectorToWorldSpace(sd * 1230), 190 * puls * (1 - 0.85 * du), 0.6 * du, 0)
		if deckel and trichter then
			local offen = t >= STRUDEL
			deckel(if offen then WEG else basis * C(0, 0, FERN), eins(1), if offen then 1 else 0)
			local k = weich(rampe(t, STRUDEL, STRUDEL + 0.5))
			local glasda = t > ZU + 0.05
			trichter(if offen and not glasda then basis * C(0, 0, FERN) * grad(0, -(t - STRUDEL) * 330 * (if t < ROLLEN then 1 else 0.3), 0) else WEG, V(1, math.max(k, 0.03), 1), if offen and not glasda then 0 else 1)
		end
		for i, q in flirren do
			local x = cpos.X - 45 + (q.x + t * 26 + 3 * math.sin(t * 0.9 + q.p) - cpos.X) % 90
			local y = cpos.Y - 20 + (q.y + 2 * math.sin(t * 2 + q.p) - cpos.Y) % 40
			local z = cpos.Z - 45 + (q.z + t * 9 - cpos.Z) % 90
			q.f(basis * V(x, y, z), q.g, if y < 0.3 or (V(x, y, z) - cpos).Magnitude < 5 then 1 else 0.35, 0)
			local _ = i
		end
	end

	local function zeichneBauten(t: number)
		local da = mitBuehne or t > STRUDEL
		local tief = if mitBuehne then 0 else -165 * (1 - weich(rampe(t, STRUDEL, ROLLEN)))
		for _, f in pyramide do
			f(if da then basis * C(PY + V(0, tief, 0)) else WEG, eins(1), if da then 0 else 1)
		end
		for _, f in grosse do
			f(if da then basis * C(0, tief * 0.35, 0) * SPHINX else WEG, eins(1), if da then 0 else 1)
		end
		for i, o in obelisken do
			for _, f in o do
				f(if da then basis * C(OBELISK[i] + V(0, tief * 0.35, 0)) else WEG, eins(1), if da then 0 else 1)
			end
			-- die goldenen Spitzen sammeln Licht und zünden die Kugel
			local s = strahlen_[i]
			local von = OBELISK[i] + V(0, 49, 0)
			local x = rampe(t, ZUENDEN - 0.12, ZUENDEN + 0.12)
			local aus = 1 - rampe(t, ZUENDEN + 0.75, ZUENDEN + 0.95)
			local b = kugelort(t)
			local ja = x > 0.01 and aus > 0.01
			local cf = CFrame.lookAt(von, b) * grad(0, 180, 0)
			local l = (b - von).Magnitude * x
			local d = (1.1 + 0.3 * math.sin(t * 50 + i)) * aus
			s.k(if ja then basis * cf else WEG, V(d, d, l), if ja then 0 else 1)
			s.h(if ja then basis * cf else WEG, V(d * 2.1, d * 2.1, l), if ja then 0.55 else 1)
			local g = kraft(t, { GRIFF, ZUENDEN - 0.1 }, 1.6)
			s.l(basis * von, 6 + 16 * g, math.clamp(1 - 0.9 * g, 0.1, 1), t * 20)
		end
		-- die Nase der Sphinx
		local lage_: CFrame = SPHINX
		local e = t - (NASE + 0.30)
		if e > 0 then
			local fall = math.min(0.5 * 150 * e * e, 29.2)
			local liegt = e > 0.624
			local nach = if liegt then math.exp(-(e - 0.624) * 7) * math.abs(math.sin((e - 0.624) * 16)) * 2.6 else 0
			lage_ = SPHINX * C(0, 31.4 - fall + nach, 17 + 9 * math.min(e / 0.624, 1)) * grad(78 * math.min(e / 0.624, 1), 0, 14 * math.min(e / 0.624, 1)) * C(0, -31.4, -17)
		elseif t > NASE + 0.06 then
			lage_ = SPHINX * C(0.12 * math.sin(t * 90), 0, 0.3)
		end
		local nd = da
		nase(if nd then basis * C(0, tief * 0.35, 0) * lage_ else WEG, eins(1), if nd then 0 else 1)
	end

	local function zeichneZeichen(t: number)
		local x = rampe(t, GRIFF, GRIFF + 0.4)
		local aus = rampe(t, STRUDEL + 0.1, STRUDEL + 0.6)
		siegel(basis * C(0, 0.3, -2.6):Lerp(C(0, 0.3, FERN), weich(rampe(t, GRIFF + 0.12, STRUDEL))) * grad(0, t * 70, 0), 8 + 46 * raus(x), if x > 0.01 and aus < 1 then 0.03 + 0.97 * aus else 1)
		-- auf dem Sand glüht das Ziel, sobald die Sonne fällt
		if t > ZUENDEN then
			local z = weich(rampe(t, SCHLAG - 0.2, SCHLAG + 0.2))
			siegel(basis * C(0, 0.5, FERN) * grad(0, t * 160, 0), 90 - 30 * rampe(t, SCHLAG, ZU), if z > 0.01 and t < ZU then 1 - z else 1)
		end
		for i, f in strudel do
			local da = buckel(t, STRUDEL - 0.05, ROLLEN - 0.2, 0.3)
			f(basis * C(0, 0.35 + 0.1 * i, FERN) * grad(0, -(t - STRUDEL) * (380 + 60 * i) + 60 * i, 0), 58, 1 - (if mitBuehne then 0.45 else 0.9) * da)
		end
		for i, g in glyphen do
			local z = GRIFF + 0.10 + 0.02 * i
			local e = rampe(t, z, z + 0.25)
			local w = g.a + t * 2.6
			local r = 23 - 17 * weich(rampe(t, STRUDEL + 0.2, KAEFER))
			local da = e > 0 and t < KAEFER + 0.05
			g.f(basis * V(math.sin(w) * r, g.h * raus(e) + 1.5 + math.sin(t * 4 + i), FERN + math.cos(w) * r), 3.6 * schwung(e) + 0.05, if da then 0.05 else 1, 0)
		end
	end

	local function zeichneKaefer(t: number)
		local lage = kaeferlage(t)
		local da = t > KAEFER and not (t > 10.3 and t < 10.95)
		local w = basis * lage
		for i, f in kaefer_.fest do
			f(if da then w else WEG, eins(1), if da then 0 else 1, nil, if i == 4 then RGB(255, 206, 90):Lerp(RGB(255, 226, 130), 0.5 + 0.5 * math.sin(t * 7)) else nil)
		end
		local auf = fluegelauf(t)
		local ruhig = t > SCHLUSS
		local schlag = if ruhig then 0.25 * math.sin(t * 5) else math.sin(t * 58)
		for i = 1, 2 do
			local q = if i == 1 then 1 else -1
			local dcf = lage * C(0.6 * q, 13.6, -1) * grad(34 * auf, -46 * q * auf, 24 * q * auf) * C(-0.6 * q, -13.6, 1)
			kaefer_.decke[i](if da then basis * dcf else WEG, eins(1), if da then 0 else 1)
			local fcf = lage * C(3.4 * q, 13.0, 0) * grad(8, 0, 0) * grad(0, 0, q * (22 + 24 * schlag)) * grad(0, -q * 62 * (1 - auf), 0)
			local ja = da and auf > 0.05
			kaefer_.fluegel[i](if ja then basis * fcf else WEG, V(math.max(auf, 0.05), 1, math.max(auf, 0.05)), if ja then 0 else 1)
		end
		kaefer_.saum(if da and auf < 0.03 then w else WEG, eins(1), if da and auf < 0.03 then 0 else 1)
		-- sechs Beine: die vorderen schieben die Kugel, die anderen laufen
		local rennt = if t < SPITZE + 0.06 then 1 elseif t > 11.95 then 0 else 0.3
		local luft = buckel(t, SPITZE + 0.08, 11.95, 0.2) + buckel(t, KAEFER - 0.1, ROLLEN - 0.05, 0.1)
		for i = 1, 6 do
			local q = if i % 2 == 0 then 1 else -1
			local reihe = math.floor((i - 1) / 2) -- 0 vorne, 1 Mitte, 2 hinten
			local ph = t * 26 + (if (i + reihe) % 2 == 0 then math.pi else 0)
			local an = V(6.6 * q, 5.4, -9 + 8 * reihe)
			local fuss = V((14 - 1.5 * math.abs(reihe - 1)) * q, 0, -12 + 11.5 * reihe)
			fuss += V(0, math.max(math.sin(ph), 0) * 3.4, math.cos(ph) * 3.6) * rennt
			if reihe == 0 and t > KAEFER and t < SPITZE + 0.3 then -- Vorderbeine an der Kugel
				fuss = V(6.5 * q, 10.5 + 2.4 * math.sin(ph), -19.5 + 0.6 * math.cos(ph))
			end
			fuss = fuss:Lerp(V(12 * q, 0.5, -10 + 13 * reihe), math.min(luft, 1) * 0.8)
			local r = fuss - an
			local l = math.min(r.Magnitude, 17.2)
			local dir = r.Unit
			local a = (64 - 90.25 + l * l) / (2 * l)
			local hh = math.sqrt(math.max(64 - a * a, 0))
			local pol = V(0.6 * q, 1, 0)
			pol = (pol - dir * pol:Dot(dir)).Unit
			local knie = an + dir * a + pol * hh
			local vorn = V(q, 0.2, 0)
			kaefer_.bein1[i](if da then w * knochen(an, knie - an, vorn) else WEG, eins(1), if da then 0 else 1)
			kaefer_.bein2[i](if da then w * knochen(knie, fuss - knie, vorn) else WEG, eins(1), if da then 0 else 1)
		end
		kaeferlicht(w * V(0, 15.4, -7.2), 15, if da then (if t > NASE then 0.94 else 0.72) else 1, 0)
		local bod = lage.Position
		local gs = t > 11.2
		grossschatten(basis * C(bod.X, 0.22, bod.Z), 46, if gs and da then 0.5 else 1)
	end

	local function kugeldreh(t: number): CFrame
		if t < ROLLEN then
			return grad(-300 * (t - KAEFER), 0, 0)
		elseif t < SPITZE + 0.06 then
			return grad(-240 - math.deg(strecke(t) / 10.5), 0, 0)
		end
		return grad(-240 - math.deg(332 / 10.5) - 260 * raus(rampe(t, SPITZE + 0.06, SCHLAG)) - 900 * rampe(t, SCHLAG, ZU), 0, 0)
	end
	local function zeichneKugel(t: number)
		local o, r = kugelort(t), radius(t)
		local da = t > KAEFER and t < ZU + 0.03
		local heiss = rampe(t, ZUENDEN + 0.05, ZUENDEN + 0.42)
		local platz = t > ZUENDEN + 0.45
		local cf = basis * C(o) * kugeldreh(t)
		ball(if da and not platz then cf else WEG, eins(r), if da and not platz then 0 else 1)
		ballglut(if da and heiss > 0 then cf else WEG, eins(r * (0.985 + 0.03 * heiss)), if da and heiss > 0 then 0.55 * rampe(t, ZUENDEN + 0.55, ZUENDEN + 0.75) else 1)
		local kern = rampe(t, ZUENDEN + 0.42, ZUENDEN + 0.7)
		ballkern(if da and kern > 0 then cf else WEG, eins(r * (0.90 + 0.105 * kern)), if da and kern > 0 then 0 else 1, nil, RGB(255, 132, 8):Lerp(RGB(255, 186, 40), 0.5 + 0.5 * math.sin(t * 23)))
		local g = math.max(heiss, 0)
		local pu = 1 + 0.06 * math.sin(t * 31)
		local ow: Vector3 = basis * o
		local z = (cam.CFrame.Position - ow).Unit
		ballschein[1](ow, r * 6.4 * pu, if da and g > 0 then 1 - 0.75 * g else 1, 0)
		ballschein[2](ow - z * r * 0.4, r * 7.4 * pu, if da and g > 0 then 1 - 0.85 * g else 1, t * 60)
		ballschein[3](ow + z * r * 1.25, r * 1.9, if da and kern > 0 then 1 - 0.12 * kern else 1, 0)
		for i, q in schweif do
			local u = i / 26
			local ja = t > SCHLAG + 0.03 and t < ZU
			local p = kugelort(math.max(t - u * 0.22, SCHLAG))
			local br = r * 2.6 * (1 - 0.55 * u)
			q(basis * (p + V(math.sin(i * 2.4 + t * 9), math.cos(i * 2.4 + t * 9), 0) * r * 0.6 * u), br, if ja then 0.42 + 0.58 * u else 1, i * 40)
		end
	end

	local function zeichneGlas(t: number)
		local x = rampe(t, ZU + 0.03, ZU + 0.36)
		local da = x > 0
		local hoch = math.max(schwung(x), 0.02)
		local breit = 0.86 + 0.14 * raus(x)
		local heiss = 1 - rampe(t, ZU + 0.40, ZU + 0.95)
		local cf = basis * C(0, 0.2, FERN)
		glas[1](if da then cf else WEG, V(breit, hoch, breit), if da then 0.22 else 1)
		glas[2](if da then cf else WEG, V(1, 1, 1), if da then 0.05 else 1)
		local ja = da and heiss > 0.01
		glasglut[1](if ja then cf else WEG, V(breit, hoch, breit) * 1.012, if ja then 1 - 0.95 * heiss else 1, nil, RGB(255, 70, 10):Lerp(RGB(255, 176, 60), heiss))
		glasglut[2](if ja then cf * C(0, 0.1, 0) else WEG, V(1, 1, 1), if ja then 1 - 0.95 * heiss else 1)
		for _, q in glanz do
			local u = (t * 0.7 + q.p) % 1
			local an = da and heiss < 0.4 and u < 0.35
			q.f(basis * V(math.sin(q.a) * q.r, q.h, FERN + math.cos(q.a) * q.r), 7 * math.sin(math.pi * u / 0.35) + 0.05, if an then 0.05 else 1, 90 * u)
		end
	end

	local function zeichneSaerge(t: number)
		for i, s in saerge do
			local z = SARG + 0.05 + 0.07 * i
			local x = rampe(t, z, z + 0.34)
			local da = x > 0
			local ort = V((i - 3) * 7.4 + 7, 0, -27 + 1.2 * math.abs(i - 3))
			local w = grad(0, -4 * (i - 3), 0)
			local cf = C(ort + V(0, -12 * (1 - schwung(x)), 0)) * w
			local ruck = if t > DECKEL - 0.35 and t < DECKEL + 0.04 * i then 0.10 * math.sin(t * 80 + i) else 0
			local d = DECKEL + 0.04 * i
			local fall = rampe(t, d, d + 0.30) ^ 2
			local nach = if t > d + 0.30 then 5 * math.exp(-(t - d - 0.3) * 8) * math.abs(math.sin((t - d - 0.3) * 18)) else 0
			s.u(if da then basis * cf else WEG, eins(1), if da then 0 else 1)
			s.d(if da then basis * cf * C(ruck, 0, 0.1) * grad(86 * fall - nach, 0, 0) else WEG, eins(1), if da then 0 else 1)
			-- die Mumie hüpft heraus
			local e = t - (d + 0.34)
			local spr = math.min(math.max(e, 0) / 0.26, 3)
			local vor = 0
			local hub = 0
			if e > 0 then
				local n = math.floor(spr)
				local u = math.min(spr - n, 1)
				vor = math.min(n + weich(u), 3) * 3.4
				hub = if spr < 3 then 1.9 * 4 * u * (1 - u) else 0.55 * math.abs(math.sin(t * 9 + i * 1.3))
			end
			local mcf = basis * cf * C(0, 0.4 + hub, -0.7 + vor) * grad(0, 0, 5 * math.sin(t * 9 + i * 1.3) * (if e > 0 then 1 else 0))
			local md = x > 0.5
			local gr = eins(1.18)
			for _, f in { s.m, s.k, s.s, s.b } do
				f(if md then mcf else WEG, gr, if md then 0 else 1)
			end
			local wach = e > -0.12 and not ((t + i * 0.33) % 0.95 < 0.08)
			s.a(if md and wach then mcf else WEG, gr, if md and wach then 0 else 1)
		end
	end

	local function zeichneHeld(t: number, kopfCf: CFrame, hand: Vector3, pin: CFrame)
		for _, f in tracht do
			f(kopfCf, eins(1), 0)
		end
		local spin = 1080 * weich(rampe(t, 1.28, GRIFF - 0.12)) + 720 * weich(rampe(t, ZUENDEN + 0.1, 8.95))
		local cf = C(hand) * basis.Rotation * grad(0, heldrichtung(t), 0) * (if t > 10.6 then kaeferlage(t).Rotation else CFrame.identity) * pin * grad(0, 0, spin)
		local gr = eins(1 + 2.2 * weich(buckel(t, 8.78, SCHLAG + 0.13, 0.12))) -- zum Schlag wird der Stab riesig
		for _, f in stab do
			f(cf, gr, 0)
		end
		local g = 0.15 + kraft(t, { GRIFF, 3.55, ZUENDEN, SCHLAG, SCHLUSS + 0.15 }, 2.6) + 0.35 * buckel(t, 1.2, GRIFF, 0.2) + 0.5 * buckel(t, ZUENDEN, SCHLAG, 0.2)
		stabsonne(cf, gr, 0, nil, GOLD_L:Lerp(RGB(255, 252, 224), math.min(g, 1)))
		local kopf: Vector3 = cf * V(0, 3.05 * gr.X, 0)
		stablicht(kopf, 3.4 + 4 * g, math.clamp(0.8 - 0.4 * g, 0.2, 1), 0)
		stabstrahl(kopf + (cam.CFrame.Position - kopf).Unit * 0.8, 1 + 7 * g, math.clamp(1.15 - 0.8 * g, 0.1, 1), t * 50)
	end

	local function zeichneFunken(t: number)
		for i, f in kraenze do
			local z = ({ SCHLAG, SCHLAG + 0.05, ZU, ZU + 0.07 })[i]
			local R = ({ 46, 34, 150, 105 })[i]
			local x = rampe(t, z, z + (if i > 2 then 0.8 else 0.14))
			local ja = x > 0 and x < 1
			f(if ja then basis * C(if i > 2 then ZIEL else OBEN) * grad(if i > 2 then 0 else 130, i * 47, 0) else WEG, V(1, 0.8, 1) * (R * raus(x) + 1), if ja then x ^ 2.2 else 1)
		end
		local a, m, R, H, D, boden = GRIFF, V(0, 0.6, -2.6), 9, 7, 0.7, true
		for _, e in { { ZUENDEN + 0.42, OBEN, 40, 24, 0.8, false }, { SCHLAG, OBEN, 60, 40, 0.8, false }, { ZU, ZIEL, 120, 84, 2.0, true } } :: { { any } } do
			if t >= e[1] then
				a, m, R, H, D, boden = e[1], e[2], e[3], e[4], e[5], e[6] == true
			end
		end
		for _, q in funken do
			local x = rampe(t, a, a + D * q.d)
			local ja = x > 0.004 and x < 1 and not (t > SCHLAG + 0.12 and t < ZU)
			local function ort(u: number): Vector3
				local r = R * q.v * raus(u)
				local y = H * (q.h * 2.6 * u * (1 - u) * 2 - 0.7 * u * u)
				return m + V(math.sin(q.a) * r, if boden then math.max(y, -m.Y + 0.4) else y, math.cos(q.a) * r)
			end
			local p0 = ort(x)
			local v = ort(math.min(x + 0.02, 1)) - p0
			local g = q.s * R ^ 0.72 * 0.036
			q.f(if ja then basis * CFrame.lookAt(p0, p0 + (if v.Magnitude > 0.001 then v else V(0.3, 1, 0.2))) else WEG, V(g * 3.2, g * 3.2, g * (2.2 + 3 * (1 - x))), if ja then rampe(x, 0.75, 1) else 1)
		end
		for _, q in brocken do
			local b, bm, br, bd = KAEFER, V(0, 0, FERN), 44, 1.0
			for _, e in { { SPITZE + 0.07, V(0, 146, -408), 30, 0.8 }, { ZUENDEN + 0.40, OBEN, 17, 0.42 }, { ZU, V(0, 2, FERN), 86, 1.5 }, { NASE + 0.92, SPHINX * V(0, 1, 26), 9, 0.6 } } :: { { any } } do
				if t >= e[1] then
					b, bm, br, bd = e[1], e[2], e[3], e[4]
				end
			end
			local x = rampe(t, b, b + bd * (0.7 + 0.3 * q.v))
			local ja = x > 0 and x < 1
			local y = bm.Y + q.h * 4 * x * (1 - x) * (br / 50) - 9 * x * (br / 50)
			q.f(if ja then basis * C(bm.X + math.sin(q.a) * br * q.v * raus(x), y, bm.Z + math.cos(q.a) * br * q.v * raus(x)) * grad(q.d * x, q.d * x * 0.6, 0) else WEG, eins(q.s * math.min(br / 40, 1.2)), if ja then 0 else 1)
		end
		for i, q in staub do
			local b, bm, br, bh, bd, f = GRIFF, V(0, 0.6, -3), 9, 2, 0.8, SAND
			for _, e in { { STRUDEL, V(0, 1, FERN), 34, 3, 1.0, SAND }, { KAEFER, V(0, 1, FERN), 56, 14, 0.7, SAND }, { ROLLEN, V(0, 1, START_S), 40, 8, 0.9, SAND }, { SPITZE + 0.06, V(0, 146, -408), 42, 6, 0.9, SAND }, { ZUENDEN + 0.40, OBEN, 18, 4, 0.5, RGB(255, 170, 80) }, { ZU, V(0, 4, FERN), 118, 20, 1.5, RGB(255, 222, 168) }, { 11.8, V(-21, 1, -13), 30, 3, 0.8, SAND }, { SARG + 0.05, V(7, 0.6, -29), 22, 2, 0.5, SAND }, { DECKEL + 0.33, V(7, 0.4, -21), 20, 1.4, 0.45, SAND }, { NASE + 0.92, SPHINX * V(0, 1, 26), 16, 3, 0.8, SAND } } :: { { any } } do
				if t >= e[1] then
					b, bm, br, bh, bd, f = e[1], e[2], e[3], e[4], e[5], e[6]
				end
			end
			local x = rampe(t, b, b + bd * (0.65 + 0.35 * q.v))
			local ja = x > 0 and x < 1
			local w = raus(x) * br * q.v
			q.f(basis * (bm + V(math.sin(q.a) * w, 1 + bh * x * (0.5 + 0.5 * q.v), math.cos(q.a) * w)), q.g * (br / 80 + 0.08) * (0.5 + raus(x)), if ja then 0.48 + 0.52 * x else 1, 40 * i + 50 * x, nil, f)
		end
		-- Staubfahne hinter der Kugel
		for i, q in spur do
			local u = (i / 30 + t * 2.2) % 1
			local tt = t - u * 0.42
			local ja = tt > ROLLEN and tt < SPITZE
			local cf = pfad(strecke(tt) - 4)
			q.f(basis * (cf * V(q.s * (7 + 9 * u), 1.5 + 6 * u, 0)), q.g * (0.5 + u), if ja then 0.3 + 0.7 * u else 1, 40 * i + 60 * u)
		end
		for i, f in ringe do
			local z = ({ GRIFF, KAEFER, ROLLEN, SCHLAG, ZU, ZU + 0.10 })[i]
			local x = rampe(t, z, z + (if i > 4 then 1.0 else 0.55))
			local ja = x > 0 and x < 1
			local cf = if i == 4 then C(OBEN) * grad(40, 0, 0) else C(0, 0.5, ({ -2.6, FERN, START_S, 0, FERN, FERN })[i])
			f(basis * cf, ({ 24, 110, 70, 130, 270, 200 })[i] * raus(x) + 2, if ja then 0.05 + 0.95 * x else 1)
		end
		local k, bo, bg = 0, ZIEL, 0
		for _, e in { { GRIFF, V(0, 0.8, -2.6), 9, 10 }, { ZUENDEN + 0.42, OBEN, 46, 8 }, { SCHLAG, OBEN, 44, 11 }, { ZU, ZIEL + V(0, 6, 0), 170, 8 }, { SCHLUSS + 0.18, V(0, -500, 0), 1, 9 } } :: { { any } } do
			if t >= e[1] then
				k, bo, bg = math.exp(-(t - e[1]) * e[4]), e[2], e[3]
			end
		end
		local p: Vector3 = basis * bo
		p += (cam.CFrame.Position - p).Unit * math.min(bg * 0.3, 16)
		blitzlicht(p, bg * (0.7 + 0.5 * (1 - k)), if k > 0.04 then 1 - 0.75 * k else 1, 0)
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
			local da = t < ZUENDEN + 0.42
			if t < STRUDEL then
				local bebt = rampe(t, GRIFF + 0.2, STRUDEL)
				cf = welt * C(0, math.abs(math.sin(t * 31 + n)) * 0.3 * bebt, 0) * s * grad(0, 0, 3 * math.sin(t * 40 + n) * bebt)
			elseif t < KAEFER then
				local x = rampe(t, STRUDEL, KAEFER)
				local r0, w0 = V(s.X, 0, s.Z - FERN).Magnitude, math.atan2(s.X, s.Z - FERN)
				local r = mix(r0 + 3, 4.5, weich(x))
				local w = w0 - 11 * x ^ 1.4
				local y = -20 * (1 - (math.min(r, 27) / 27.4) ^ 1.5) * weich(rampe(t, STRUDEL, STRUDEL + 0.5))
				cf = welt * C(math.sin(w) * r, y + hoehe * 0.55, FERN + math.cos(w) * r) * grad(0, math.deg(w) + 90, 0) * grad(-14 + 9 * math.sin(t * 17 + n), 0, 12 * math.sin(t * 13 + n)) * s.Rotation
			else -- sie stecken kopfüber und quer in der Kugel
				local o, r = kugelort(t), radius(t)
				local dreh = kugeldreh(t) * grad((zahl * 72 + 20) % 360, 0, ({ -28, 24, -8, 34, -38 })[(zahl - 1) % 5 + 1])
				local zappeln = grad(9 * math.sin(t * 33 + n * 2), 0, 11 * math.sin(t * 29 + n))
				cf = welt * C(o) * dreh * C(0, r - 0.4, 0) * zappeln * C(0, hoehe * 0.72, 0) * s.Rotation
			end
			for i, q in k.teile do
				local kopie: BasePart, orig: BasePart, rel: CFrame = q[2], q[1], q[3]
				kopie.Transparency = if da then orig.Transparency else 1
				if da then
					local p = rel.Position
					local arm = 0
					if t > STRUDEL and math.abs(p.X) > 1.1 and math.abs(p.Y) < 1.2 then -- Arme rudern
						arm = 40 * math.sin(t * 27 + n + i)
					end
					if arm ~= 0 then
						local gel = CFrame.new(p.X, 1, p.Z)
						kopie.CFrame = cf * gel * grad(arm, 0, 60 * math.sign(p.X)) * gel:Inverse() * rel
					else
						kopie.CFrame = cf * rel
					end
				end
			end
			k.schatten(welt * C(s.X, 0.3, s.Z), 5, if t > GRIFF and t < STRUDEL then 0.5 else 1)
		end
	end

	local function zeichne(t: number)
		local ort = held(t)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local mit: Vector3? = if (t >= ROLLEN and t < 6.20) or (t >= SCHLAG + 0.12 and t < 10.05) then kugelort(t) - V(0, if t < 6.20 then radius(t) else 0, 0) else nil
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
		zeichneBauten(t)
		zeichneZeichen(t)
		zeichneKaefer(t)
		zeichneKugel(t)
		zeichneGlas(t)
		zeichneSaerge(t)
		zeichneHeld(t, kopfT.CFrame, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0), pin)
		zeichneFunken(t)
		zeichnePuppen(t)
		schatten(basis * C(ort.X, 0.2, ort.Z), 6, if t < 3.62 then 0.4 else 1)

		if eigene and cc then
			if mitBuehne then
				local k = kraft(t, { GRIFF, ZUENDEN + 0.42, SCHLAG, ZU }, 3)
				local du = dunkel(t)
				Lighting.Brightness = 2.5 + 0.7 * math.min(k, 1) - 1.7 * du
				Lighting.Ambient = RGB(142, 126, 138):Lerp(RGB(74, 56, 112), du)
				Lighting.OutdoorAmbient = Lighting.Ambient
				Lighting.ColorShift_Top = RGB(40, 26, 4)
				Lighting.FogColor = RGB(250, 226, 180):Lerp(RGB(90, 44, 92), du)
				Lighting.FogStart, Lighting.FogEnd = 220, 5200
			end
			local hell, kontrast, satt = -0.02, 0.12, 0.16
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { GRIFF, 0.05, 7 }, { KAEFER, 0.03, 5 }, { ZUENDEN + 0.42, 0.12, 6 }, { SCHLAG, 0.12, 7 }, { ZU, 0.16, 6 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, b in { { GRIFF, RGB(255, 236, 170) }, { SPITZE + 0.07, RGB(255, 236, 190) }, { SCHLAG, RGB(255, 226, 150) }, { ZU, RGB(255, 226, 160) } } :: { { any } } do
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
	local name = "Pharaonenfluch" .. tostring(start)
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
			warn("Pharaonenfluch:", fehler)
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
		warn("Pharaonenfluch konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L3) und Knopf auf dem Handy
ContextActionService:BindAction("Pharaonenfluch", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE)
ContextActionService:SetTitle("Pharaonenfluch", "Stab")
