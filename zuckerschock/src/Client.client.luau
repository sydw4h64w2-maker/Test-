--!strict
-- Zuckerschock (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(74, 20, 44) -- Kontur
local GLUTROT = RGB(255, 120, 190) -- Kontur, wenn etwas glüht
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

-- Bild senkrecht weiterschieben: die Schokolade fließt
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
	gb_rumpf = 0.14, gb_kopf = 0.14, gb_arm = 0.14, marsh = 0.014, donut = 0.008, donut_guss = 0.008, tortenstock = 0.010, tortenguss = 0.009, kirsche = 0.03, kirschstiel = 0.02, kerze = 0.03, fleck = 0.02,
	lm_mann = 0.05, lm_krone = 0.02, lo_scheibe = 0.026, lo_stiel = 0.018, lo_schleife = 0.02, haube = 0.024, haube_band = 0.02, halstuch = 0.02, bonbon = 0.03, watte = 0.03,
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
			p.Reflectance = if textur == "gummi_t" then 0.22 elseif textur == "schokosee_t" or textur == "schokofall_t" then 0.24 elseif textur == "spirale_t" or textur == "rot_t" or textur == "karamell_t" or textur == "gold_t" then 0.14 else 0 -- Metall spiegelt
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
local SCHATTEN, BAER, SCHLUCK, SPRUNG = 2.42, 3.30, 4.20, 4.80 -- ein Schatten wächst, der Gummibär landet, schluckt, du springst auf
local HOP0, HOP1, HOP2, HOP3, OBEN = 5.10, 5.55, 6.00, 6.45, 7.35 -- von Marshmallow zu Marshmallow bis auf die Wolke
local BLASE, STEHT, SCHLAG, STAPEL, MANN, HELD, DRUECK, DRIN, PLOPP, SCHLUSS = 7.52, 8.35, 9.30, 10.52, 12.00, 13.05, 14.10, 14.42, 15.42, 15.95
local FERN = -CFG.ENTFERNUNG
local ROSA_L, BLAU_L = RGB(255, 90, 160), RGB(60, 180, 240)
local BUNT = { RGB(255, 60, 108), RGB(255, 148, 40), RGB(255, 214, 40), RGB(70, 206, 90), RGB(50, 180, 244), RGB(140, 104, 240), RGB(255, 110, 190) }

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
-- pin hält hier die Neigung des Lollis (x vor/zurück, z zur Seite)
local WARTEN = pose({ root = { 0, 12, 0 }, ra = { 26, 0, 30 }, la = { -8, 0, -26 }, rb = { 4, 0, 10 }, lb = { -6, 0, -11 }, kopf = { 2, -10, 0 }, pin = { 0, 0, -14 } })
local OEFFNEN = pose({ root = { 4, 14, 0 }, ra = { 104, 0, 62 }, la = { -20, 0, -58 }, rb = { 12, 0, 14 }, lb = { -14, 0, -14 }, kopf = { 6, -12, 0 }, pin = { 0, 0, -10 } })
local AUSHOLEN = pose({ root = { 10, -30, 0 }, ra = { 168, 0, 30 }, la = { 60, 0, -60 }, rb = { 20, 0, 14 }, lb = { -20, 0, -14 }, kopf = { 8, 26, 0 }, pin = { 24, 0, 0 } })
local SENKEN = pose({ root = { -26, 26, 0 }, ra = { 46, 0, -10 }, la = { -40, 0, -40 }, rb = { 44, 0, 14 }, lb = { -30, 0, -14 }, kopf = { 20, -20, 0 }, tief = { 0.7 }, pin = { -84, 0, 0 } })
local STAUNEN = pose({ root = { 12, 0, 0 }, ra = { 30, 0, 40 }, la = { 20, 0, -40 }, rb = { 8, 0, 14 }, lb = { -8, 0, -14 }, kopf = { 34, 0, 0 }, pin = { -40, 0, -20 } })
local SPRINGEN = pose({ root = { -20, 0, 0 }, ra = { 150, 0, 20 }, la = { 120, 0, -30 }, rb = { 70, 0, 8 }, lb = { -40, 0, -8 }, kopf = { 18, 0, 0 }, pin = { 10, 0, 0 } })
local REITEN = pose({ root = { -10, -52, 0 }, ra = { 160, 0, 30 }, la = { 120, 0, -60 }, rb = { 26, 0, 40 }, lb = { -6, 0, -36 }, kopf = { 4, 46, 0 }, tief = { 0.4 }, pin = { 0, 0, -20 } })
local STOLZ = pose({ root = { 0, 0, 0 }, ra = { 172, 0, 8 }, la = { 20, 0, -70 }, rb = { 16, 0, 16 }, lb = { -16, 0, -16 }, kopf = { 0, 0, 0 }, pin = { 16, 0, 0 } })
local FEGEN = pose({ root = { -34, 0, 0 }, ra = { 60, 0, 0 }, la = { -60, 0, -50 }, rb = { 50, 0, 14 }, lb = { -34, 0, -14 }, kopf = { 20, 0, 0 }, pin = { -112, 0, 0 } })
local ZUFRIEDEN = pose({ root = { 2, 10, 0 }, ra = { 60, 0, 40 }, la = { -10, 0, -52 }, rb = { 6, 0, 12 }, lb = { -8, 0, -13 }, kopf = { 2, -12, 0 }, pin = { 0, 0, -16 } })
local ERTAPPT = pose({ root = { 6, 0, 0 }, ra = { 40, 0, 74 }, la = { 40, 0, -74 }, rb = { 8, 0, 16 }, lb = { -8, 0, -16 }, kopf = { 26, 0, 0 }, pin = { 0, 0, -40 } })
local GENERVT = pose({ root = { 0, 8, 0 }, ra = { 70, 0, -44 }, la = { 76, 0, 44 }, rb = { 6, 0, 10 }, lb = { -4, 0, -10 }, kopf = { -4, -16, 0 }, pin = { -10, 0, 50 } })
local STARR = pose({ root = { -6, 0, 0 }, ra = { 60, 0, 86 }, la = { 60, 0, -86 }, rb = { 10, 0, 20 }, lb = { -10, 0, -20 }, kopf = { -10, 0, 0 }, pin = { 0, 0, -50 } })
local GEDREHT = pose({ root = { 0, 180, 0 }, ra = { 20, 0, 30 }, la = { 20, 0, -30 }, rb = { 6, 0, 12 }, lb = { -6, 0, -12 }, kopf = { -4, 0, 0 }, pin = { -20, 0, 30 } })
local JUBEL = pose({ root = { 6, 180, 0 }, ra = { 160, 0, 34 }, la = { 14, 0, -56 }, rb = { 10, 0, 16 }, lb = { -10, 0, -16 }, kopf = { 8, 0, 0 }, pin = { 0, 0, 16 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.18, WARTEN }, { 1.36, OEFFNEN }, { GRIFF - 0.26, OEFFNEN }, { GRIFF - 0.10, AUSHOLEN }, { GRIFF + 0.02, SENKEN }, { SCHATTEN, SENKEN }, { SCHATTEN + 0.3, STAUNEN }, { SPRUNG - 0.10, STAUNEN }, { SPRUNG, SPRINGEN }, { 5.02, SPRINGEN }, { HOP0 + 0.05, REITEN }, { STEHT, REITEN }, { STEHT + 0.22, STOLZ }, { SCHLAG - 0.14, STOLZ },
	{ SCHLAG + 0.02, FEGEN }, { 11, FEGEN }, { 11.6, ZUFRIEDEN }, { DRUECK - 0.1, ZUFRIEDEN }, { DRUECK + 0.1, ERTAPPT }, { DRIN, ERTAPPT }, { DRIN + 0.25, GENERVT }, { PLOPP, GENERVT }, { PLOPP + 0.1, STARR }, { SCHLUSS - 0.02, STARR }, { SCHLUSS + 0.16, GEDREHT }, { SCHLUSS + 0.34, GEDREHT }, { SCHLUSS + 0.56, JUBEL }, { 99, JUBEL },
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
	{ 0, 1.14, V(-58, 42, 118), V(5, 4.4, 28), V(24, 30, -150), V(0, 13, -60), 74, 66, { 1.0, 0.8 } },
	{ 1.14, GRIFF - 0.04, V(-6.6, 1.3, -10.2), V(-4.8, 2.2, -9.2), V(0.9, 4.6, 0), V(0.7, 4.9, 0), 62, 58, { 1.3, 0.8 } },
	{ GRIFF - 0.04, SCHATTEN, V(-9, 5.5, 13), V(-5, 11, 15), V(0, 2, -14), V(0, 1, -58), 72, 70, { 1.1, 0.7 } },
	{ SCHATTEN, BAER - 0.02, V(26, 36, 22), V(20, 30, 18), V(0, 11, 0), V(0, 11, 0), 80, 76, { 1.1, 1 } }, -- mit dem Bären herunter
	{ BAER - 0.02, SCHLUCK - 0.1, V(-27, 3.4, -20), V(-21, 3.2, -14), V(0, 11, -62), V(0, 17, -62), 76, 78, { 1.0, 0.9 } },
	{ SCHLUCK - 0.1, SPRUNG, V(17, 9, -26), V(13, 9, -30), V(0, 12, -62), V(0, 10.5, -62), 62, 56, { 1.2, 0.8 } },
	{ SPRUNG, HOP3 - 0.03, V(33, 14, 27), V(37, 7, 17), V(0, 17, -5), V(0, 17, -5), 78, 82, { 1.15, 0.9 } }, -- nebenher
	{ HOP3 - 0.03, OBEN - 0.02, V(14, 224, -384), V(10, 208, -390), V(0, 108, -250), V(0, 158, -325), 60, 68, { 1.0, 0.9 } }, -- von oben: durch die Donuts auf uns zu
	{ OBEN - 0.02, STEHT, V(40, 162, -276), V(36, 166, -268), V(2, 163, -318), V(2, 167, -306), 68, 74, { 1.05, 0.9 } },
	{ STEHT, SCHLAG + 0.12, V(-42, 158, -276), V(-38, 162, -270), V(2, 178, -314), V(2, 178, -310), 74, 82, { 1.1, 0.9 } },
	{ SCHLAG + 0.12, 10.02, V(8, -24, 30), V(6, -22, 26), V(0, 0, 0), V(0, 0, 0), 82, 88, { 1.0, 0.9 } }, -- vor der Blase her
	{ 10.02, ZU + 0.05, V(-34, 4, -6), V(-30, 5, -10), V(0, 84, -150), V(0, 15, -64), 74, 78, { 1.0, 0.9 } },
	{ ZU + 0.05, MANN - 0.04, V(-40, 8, -4), V(-50, 34, 12), V(0, 15, -62), V(0, 19, -62), 80, 72, { 1.0, 0.9 } },
	{ MANN - 0.04, HELD - 0.04, V(-15, 11, -26), V(9, 11.6, -25), V(-6, 9.6, -42), V(2, 9.8, -42), 62, 60, { 1.75, 1 } },
	{ HELD - 0.04, DRIN + 0.12, V(8, 3.4, -24), V(6, 4.4, -20.5), V(-0.6, 9.6, 4), V(-0.4, 9.0, 3), 70, 66, { 1.1, 0.9 } },
	{ DRIN + 0.12, PLOPP - 0.04, V(3.4, 9.4, -17), V(1.4, 8.8, -13.5), V(0, 8.8, 4), V(0, 8.7, 4), 52, 48, { 1.35, 1 } }, -- im Bauch
	{ PLOPP - 0.04, SCHLUSS - 0.04, V(7, 3.4, -21), V(5, 4.4, -18), V(-0.4, 8.6, 3), V(-0.2, 7.6, 2), 68, 62, { 1.1, 0.9 } },
	{ SCHLUSS - 0.04, 99, V(-2.6, 4.4, 5.5), V(-14, 12, 40), V(0, 4.8, -5), V(1, 17.5, -34), 58, 72, { 1.0, 0.7 } },
}
local STOESSE = { { GRIFF, 2.0, 4 }, { BAER, 5.0, 3 }, { SCHLUCK, 1.0, 5 }, { HOP1, 1.6, 4 }, { HOP2, 1.6, 4 }, { HOP3, 2.2, 4 }, { OBEN, 1.8, 4 }, { SCHLAG, 3.4, 3 }, { ZU, 6.5, 2.2 }, { PLOPP, 2.0, 4 } }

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
	local w = 0.35 * (rampe(t, HOP3, OBEN) * (if t < OBEN then 1 else 0) + rampe(t, SCHLAG + 0.1, ZU) * (if t < ZU then 1 else 0))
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
	{ 1.24, WUSCH_TON, 1.6, 0.8 }, { GRIFF, KNALL_TON, 1.3, 1.0 }, { SCHATTEN + 0.1, WUSCH_TON, 0.5, 1.4 }, { BAER, KNALL_TON, 0.7, 1.8 }, { SCHLUCK, KLICK_TON, 0.5, 1.4 }, { SPRUNG, WUSCH_TON, 1.0, 1.2 }, { HOP1, KNALL_TON, 1.4, 1.0 }, { HOP2, KNALL_TON, 1.5, 1.0 }, { HOP3, KNALL_TON, 1.3, 1.4 },
	{ OBEN, WUSCH_TON, 0.8, 1.0 }, { BLASE, WUSCH_TON, 0.5, 1.0 }, { STEHT + 0.2, WUSCH_TON, 0.9, 1.4 }, { SCHLAG, WUSCH_TON, 0.45, 2 }, { SCHLAG, KNALL_TON, 1.3, 1.6 }, { ZU, KNALL_TON, 0.35, 2 }, { STAPEL, KNALL_TON, 1.4, 0.8 }, { STAPEL + 0.3, KNALL_TON, 1.6, 0.8 },
	{ MANN, KLICK_TON, 1.0, 1.2 }, { MANN + 0.3, KLICK_TON, 1.2, 1.2 }, { DRUECK, WUSCH_TON, 0.8, 1.0 }, { PLOPP, KNALL_TON, 1.6, 1.2 }, { SCHLUSS, WUSCH_TON, 0.8, 1.2 },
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
	meine.Name = "ZuckerschockEffekte"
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
	-- Das Zuckerland
	local MZ = -34 -- Mitte des Riesenkekses
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local wolken: { { f: Sprite, p: Vector3, g: number, tief: boolean } } = {}
	local himmel: Form? = nil
	local zucker: { { f: Sprite, x: number, y: number, z: number, g: number, p: number } } = {}
	local function dazu(f: Form, cf: CFrame, s: Vector3?)
		table.insert(statisch, { f = f, cf = cf, s = s })
	end
	local function muffin(x: number, y: number, z: number, g: number, guss: string)
		local cf = C(x, y, z) * grad(0, x * 3 + z, 0)
		dazu(form("becher", "becher_t", nil, true), cf * C(0, 0.95 * g, 0), eins(g))
		dazu(form("sahne", guss, nil, true), cf * C(0, 0.93 * g, 0), eins(g * 1.04))
		dazu(form("kirsche", "rot_t", nil, true), cf * C(0, 2.62 * g, 0), eins(g * 0.24))
		dazu(form("kirschstiel", "mint_t", nil, true), cf * C(0, 2.62 * g, 0), eins(g * 0.24))
	end
	local function zuckerbaum(x: number, y: number, z: number, g: number, art: number)
		local cf = C(x, y, z) * grad(0, math.deg(math.atan2(-x, -z)) + 14 * (art % 3 - 1), 0)
		if art % 3 == 0 then
			dazu(form("stange", ({ "ringel_t", "ringel2_t", "ringel3_t" })[math.floor(art / 3) % 3 + 1], nil, true), cf * grad(0, if art % 2 == 0 then 0 else 180, 0), eins(g))
		elseif art % 3 == 1 then
			dazu(form("lo_stiel", "sahne_t", nil, true), cf * C(0, 3.2 * 3.4 * g - 1, 0), V(5, 3.4, 5) * g)
			dazu(form("watte", if art % 2 == 0 then "watte_t" else "flieder_t", nil, true), cf * C(0, 14.6 * g, 0), V(6.4, 5.8, 6.4) * g)
		else
			dazu(form("lo_stiel", "ringel3_t", nil, true), cf * C(0, 13 * g, 0), eins(4.2 * g))
			dazu(form("lo_scheibe", "spirale_t", nil, true), cf * C(0, 13 * g, 0), eins(4.2 * g))
		end
	end
	if mitBuehne then
		himmel = form("himmel", "himmel_t", nil, true)
		dazu(form("keks", "keks_t", nil, true), C(0, 0, MZ))
		dazu(form("schokostuecke", "schoko_t", nil, true), C(0, 0, MZ))
		dazu(form("see", "schokosee_t", nil, true), C(0, 0, MZ))
		dazu(form("land", "land_t", nil, true), C(0, 0, MZ))
		dazu(form("regenbogen", "regen_t", nil, true), C(60, -30, -760), V(520, 470, 520))
		dazu(form("pudding", "pudding_t", nil, true), C(-150, -5, -186) * grad(0, 40, 0), V(56, 62, 56))
		dazu(form("puddingsosse", "karamell_t", nil, true), C(-150, -5, -186) * grad(0, 40, 0), V(56, 62, 56))
		dazu(form("schokofall", "schokofall_t", nil, true), C(-150, -5, -186) * grad(0, 40, 0) * C(0, 0, 22), V(26, 56, 46))
		for i, p in { { 170, -230, 46 }, { -330, -300, 74 }, { 120, -490, 84 }, { 330, -330, 70 }, { -120, -470, 90 }, { 250, 40, 48 }, { -250, 60, 52 }, { 130, 260, 60 }, { -150, 250, 56 } } do
			muffin(p[1], -8, p[2], p[3], ({ "sahne_t", "mint_t", "rosa_t", "vanille_t", "flieder_t" })[i % 5 + 1])
		end
		for i, p in { { 46, -72, -28 }, { -48, -64, 34 } } do -- Lebkuchenhäuser auf dem Keks
			local cf = C(p[1], 0, p[2]) * grad(0, p[3], 0)
			dazu(form("haus", "leb_t", nil, true), cf)
			dazu(form("hausdach", if i == 1 then "schoko_t" else "rot_t", nil, true), cf)
			dazu(form("hausguss", "sahne_t", nil, true), cf)
			dazu(form("hausbonbons", "bunt_t", nil, true), cf)
			dazu(form("hauslicht", nil, RGB(255, 200, 90), true), cf)
		end
		for i, p in { { 84, -128, 26, 20 }, { -92, -20, 22, -60 }, { 96, 30, 20, 50 } } do -- Donuts im Schokosee
			local cf = C(p[1], 2, p[2]) * grad(0, p[4], 0) * grad(78, 0, 0)
			dazu(form("donut", "teig_t", nil, true), cf, eins(p[3]))
			dazu(form("donut_guss", ({ "rosa_t", "mint_t", "flieder_t" })[i], nil, true), cf, eins(p[3]))
			dazu(form("donut_streusel", "bunt_t", nil, true), cf, eins(p[3]))
		end
		for i = 1, 11 do -- Zuckerstangen am Keksrand
			local a = i / 11 * 6.283 + 0.28
			if math.abs(math.sin(a)) > 0.3 then
				zuckerbaum(math.sin(a) * 59, 0, MZ + math.cos(a) * 59, 0.9 + 0.2 * (i % 2), 3 * i)
			end
		end
		for i = 1, 34 do -- Wald am Ufer
			local a = i / 34 * 6.283 + 0.1
			local r = 205 + 16 * (i % 4)
			zuckerbaum(math.sin(a) * r, 0.5 + (i % 4) * 2.4, MZ + math.cos(a) * r, 1.7 + 0.35 * (i % 3), i)
		end
		for i = 1, 15 do -- Marshmallows schwimmen
			local a = i * 2.4
			local r = 78 + 7 * (i % 8)
			dazu(form("marsh", if i % 2 == 0 then "sahne_t" else "rosa_t", nil, true), C(math.sin(a) * r, -2.4, MZ + math.cos(a) * r) * grad(12 * math.sin(i), 40 * i, 10 * math.cos(i)), V(3.4, 3.6, 3.4))
		end
		for i = 1, 16 do
			local a = zufall(0, 6.283)
			local tief = i <= 9
			local r = if tief then zufall(90, 260) else zufall(560, 900)
			wolken[i] = { f = sprite("wolke" .. tostring(i % 2 + 1), RGB(255, 244, 250), 0.9), p = if tief then V(math.sin(a) * r, zufall(70, 112), -330 + math.cos(a) * r) else V(math.sin(a) * r, zufall(120, 330), -200 - math.abs(math.cos(a)) * r), g = if tief then zufall(70, 120) else zufall(150, 260), tief = tief }
		end
		for i = 1, 70 do
			zucker[i] = { f = sprite(if i % 4 == 0 then "stern" else "schein", if i % 3 == 0 then RGB(255, 255, 255) else BUNT[i % 7 + 1], 1.0), x = zufall(0, 90), y = zufall(0, 50), z = zufall(0, 90), g = if i % 4 == 0 then zufall(0.6, 1.1) else zufall(0.25, 0.5), p = zufall(0, 6) }
		end
	end

	-- Spirale, Karamell
	local spirale = { bodenbild("spirale", RGB(255, 40, 120), 1.0), bodenbild("spirale", RGB(255, 236, 246), 1.0) }
	local flecken, kreisel = {}, {}
	for i = 1, 5 do
		flecken[i] = form("fleck", "karamell_t")
		kreisel[i] = sprite("spirale", RGB(150, 60, 220), 1.0)
	end
	local landeschatten = bodenbild("schein", RGB(70, 10, 40), 1)

	-- Gummibären: der große und sechs kleine
	type Baer = { rumpf: Form, kopf: Form, arme: { Form }, auge: Form, glanz: Form, nase: Form, wange: Form, mund: Form }
	local function baerteile(farbe: Color3, dunkel: Color3, rand: boolean): Baer
		return {
			rumpf = form("gb_rumpf", "gummi_t", farbe, rand), kopf = form("gb_kopf", "gummi_t", farbe, rand), arme = { form("gb_arm", "gummi_t", farbe, rand), form("gb_arm", "gummi_t", farbe, rand) },
			auge = form("gb_auge", nil, RGB(56, 14, 36), true), glanz = form("gb_glanz", nil, RGB(255, 255, 255), true), nase = form("gb_nase", nil, dunkel, true), wange = form("gb_wange", nil, RGB(255, 130, 170), true), mund = form("gb_mund", nil, dunkel, true),
		}
	end
	local riese = baerteile(RGB(64, 214, 78), RGB(14, 74, 34), false)
	local kleine = {}
	for i, f in { RGB(255, 74, 92), RGB(255, 206, 50), RGB(255, 150, 50), RGB(90, 190, 255), RGB(190, 120, 255), RGB(255, 120, 190) } do
		kleine[i] = baerteile(f, RGB(90, 30, 50), false)
	end
	local grossschatten = bodenbild("schein", RGB(50, 40, 20), 1)
	local bauchlicht = sprite("schein", RGB(150, 255, 130), 1.0)
	local herzen = {}
	for i = 1, 14 do
		herzen[i] = sprite("herzbild", if i % 2 == 0 then RGB(255, 50, 110) else RGB(255, 120, 180), 1.0)
	end

	-- Trampoline, Himmelsringe, Wolkenplatz
	local marsh = { form("marsh", "sahne_t"), form("marsh", "rosa_t"), form("marsh", "mint_t") }
	local ringe3 = {}
	for i = 1, 3 do
		ringe3[i] = { form("donut", "teig_t"), form("donut_guss", ({ "rosa_t", "mint_t", "flieder_t" })[i]), form("donut_streusel", "bunt_t", nil, true) }
	end
	local wolkenplatz = {}
	for i = 1, 7 do
		wolkenplatz[i] = form("watte", if i % 2 == 0 then "watte_t" else "sahne_t", nil, true)
	end
	local band = {}
	for i = 1, 36 do
		band[i] = karte("regenband", RGB(255, 255, 255), 0.95)
	end

	-- Kaugummiblase
	local blase = form("blase", "blase_t", RGB(255, 130, 200), true)
	local blasenglanz = { sprite("schein", RGB(255, 255, 255), 1.2), sprite("ring", RGB(255, 150, 210), 1.0), sprite("schein", RGB(255, 255, 255), 1.2) }
	local schweif = {}
	for i = 1, 26 do
		schweif[i] = sprite(if i % 3 == 0 then "stern" elseif i % 3 == 1 then "gischt" else "schein", if i % 3 == 1 then RGB(255, 190, 224) else BUNT[i % 7 + 1], 1.0)
	end

	-- Torte, Kerzen, Lebkuchenmänner
	local torte = {}
	for i = 1, 5 do
		torte[i] = { form("tortenstock", "stock" .. tostring(i) .. "_t"), form("tortenguss", ({ "sahne_t", "rosa_t", "sahne_t", "vanille_t", "rosa_t" })[i]), form("tupfen", ({ "rosa_t", "sahne_t", "mint_t", "flieder_t", "sahne_t" })[i], nil, true) }
	end
	local kirsche = { form("kirsche", "rot_t"), form("kirschstiel", "mint_t") }
	local kerzen = {}
	for i = 1, 14 do
		kerzen[i] = { form("kerze", ({ "ringel_t", "ringel2_t", "ringel3_t" })[i % 3 + 1]), form("flamme", nil, RGB(255, 190, 60), true), form("flamme", nil, RGB(255, 246, 190), true) }
	end
	local kerzenlicht = sprite("schein", RGB(255, 170, 60), 1.0)
	local kleckse = {}
	for i = 1, 8 do
		kleckse[i] = form("fleck", "rosa_t")
	end
	local maenner = {}
	for i = 1, 5 do
		maenner[i] = { teile = { form("lm_mann", "leb_t"), form("lm_guss", "sahne_t", nil, true), form("lm_knoepfe", "bunt_t", nil, true), form("lm_krone", "gold_t") }, auge = form("lm_auge", nil, RGB(52, 22, 14), true) }
	end

	-- Lolli, Konditormütze, Halstuch
	local lolli = { form("lo_scheibe", "spirale_t"), form("lo_stiel", "ringel_t"), form("lo_schleife", "rosa_t") }
	local lollilicht = sprite("schein", RGB(255, 120, 190), 1.0)
	local tracht = { form("haube", "weiss_t"), form("haube_band", "rosa_t"), form("halstuch", "rot_t") }
	local kreise = {}
	for i = 1, 5 do
		kreise[i] = sprite("ring", if i % 2 == 0 then ROSA_L else BLAU_L, 1.1)
	end
	local tropfen = {}
	for i = 1, 16 do
		tropfen[i] = form("splitter" .. tostring(i % 3 + 1), "gummi_t", RGB(64, 214, 78), true)
	end

	-- Streusel, Bonbons, Puderzucker
	local kraenze: { Form } = {}
	for i = 1, 4 do
		kraenze[i] = form("funkenkranz", nil, if i == 3 then RGB(255, 244, 214) else BUNT[i * 2 - 1], true)
	end
	local funken = {}
	for i = 1, 90 do
		funken[i] = { f = form("streusel", nil, BUNT[i % 7 + 1], true), a = i * 2.39996, v = zufall(0.35, 1.15), h = zufall(0.4, 1.3), d = zufall(0.8, 1.25), s = zufall(0.8, 1.6) }
	end
	local brocken = {}
	for i = 1, 30 do
		brocken[i] = { f = form(if i % 3 == 0 then "donut_guss" else "bonbon", ({ "rosa_t", "mint_t", "vanille_t", "flieder_t", "rot_t" })[i % 5 + 1]), a = i * 2.39996, v = zufall(0.4, 1.1), h = zufall(16, 44), d = zufall(200, 600), s = zufall(1.2, 2.8) }
	end
	local klumpen = {}
	for i = 1, 26 do
		klumpen[i] = form("watte", if i % 3 == 0 then "sahne_t" else "rosa_t")
	end
	local staub = {}
	for i = 1, 50 do
		staub[i] = { f = sprite(if i % 2 == 0 then "dunst" else "gischt", if i % 3 == 0 then RGB(255, 176, 214) else RGB(255, 236, 244), 0.9), a = i * 2.39996, v = zufall(0.5, 1.2), g = zufall(14, 30) }
	end
	local ringe = {}
	for i = 1, 6 do
		ringe[i] = bodenbild("ring", if i % 2 == 0 then RGB(255, 60, 140) else RGB(255, 250, 240), 1.1)
	end
	local blitzlicht, blitzstern = sprite("schein", RGB(255, 120, 180), 1.1), sprite("strahlen", RGB(255, 236, 190), 1.3)
	local schatten = bodenbild("schein", RGB(70, 24, 30), 1)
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
				tag.luft.Parent = nil -- sonst wirkt der Zuckerdunst nicht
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
	-- Weg des Gummibären: Ort der Füße, Blickrichtung (-Z vorn), Stauchung
	local M1, M2, M3, WOLKE = V(-14, 0, -112), V(12, 4, -150), V(0, 10, -188), V(0, 150, -330)
	local PLATZ = V(0, 0, -6) -- hier steht der Held am Ende
	local BLASM = V(0, 168, -300) -- hier schwebt die Kaugummiblase
	local MARSH = 13 -- Größe der Trampoline
	local function wackeln(e: number, k: number): number -- Wackelpudding nach einem Aufprall
		return if e < 0 then 0 else k * math.exp(-e * 5.5) * math.cos(e * 17)
	end
	local function sprung(t: number, a: number, b: number, von: Vector3, nach: Vector3, h: number): Vector3
		local x = rampe(t, a, b)
		return von:Lerp(nach, x) + V(0, h * 4 * x * (1 - x), 0)
	end
	local function baer(t: number): (CFrame, number)
		if t < BAER then
			return C(0, 230 * (1 - rampe(t, SCHATTEN, BAER)) ^ 0.9, FERN) * grad(0, 180, 0) * grad(10 * math.sin(t * 9), 0, 6 * math.sin(t * 7)), 1.12
		elseif t < HOP0 then
			local s = 1 - wackeln(t - BAER, 0.42) - wackeln(t - SCHLUCK - 0.12, 0.14)
			if t > HOP0 - 0.2 then
				s *= 1 - 0.26 * math.sin(math.pi * 0.5 * rampe(t, HOP0 - 0.2, HOP0 - 0.02))
			end
			return C(0, 0, FERN) * grad(0, 180 * (1 - weich(rampe(t, SCHLUCK + 0.38, SPRUNG))), 0), s
		elseif t < HOP1 then
			local x = rampe(t, HOP0, HOP1)
			return C(sprung(t, HOP0, HOP1, V(0, 0, FERN), M1 + V(0, 16, 0), 26)) * grad(-10 * math.sin(x * 6.28), 12, 0), 1 + 0.22 * math.sin(math.pi * x)
		elseif t < HOP2 then
			local x = rampe(t, HOP1, HOP2)
			return C(sprung(t, HOP1, HOP2, M1 + V(0, 16, 0), M2 + V(0, 16, 0), 30)) * grad(-10 * math.sin(x * 6.28), -26, 0), 1 + 0.22 * math.sin(math.pi * x) - wackeln(t - HOP1, 0.4)
		elseif t < HOP3 then
			local x = rampe(t, HOP2, HOP3)
			return C(sprung(t, HOP2, HOP3, M2 + V(0, 16, 0), M3 + V(0, 16, 0), 34)) * grad(-10 * math.sin(x * 6.28), 14, 0), 1 + 0.22 * math.sin(math.pi * x) - wackeln(t - HOP2, 0.4)
		elseif t < OBEN then -- Salto durch die Donuts
			local x = rampe(t, HOP3, OBEN)
			return C(sprung(t, HOP3, OBEN, M3 + V(0, 16, 0), WOLKE, 26)) * grad(0, 180 * weich(rampe(x, 0.55, 1)), 0) * C(0, 12, 0) * grad(-360 * weich(rampe(x, 0.18, 0.72)), 0, 0) * C(0, -12, 0), 1 + 0.2 * math.sin(math.pi * x) - wackeln(t - HOP3, 0.4)
		elseif t < 11.0 then
			return C(WOLKE + V(0, 1.0 * math.sin(t * 2.6), 0)) * grad(0, 180, 0), 1 - wackeln(t - OBEN, 0.34) - wackeln(t - STEHT + 0.05, 0.12)
		elseif t < SCHLUSS - 0.04 then
			local vor = weich(rampe(t, DRUECK - 0.05, DRIN))
			local z = mix(13, 5.5, vor) + 5 * weich(rampe(t, PLOPP, PLOPP + 0.2))
			return C(0, 0, z) * grad(-7 * vor * (1 - rampe(t, PLOPP, PLOPP + 0.2)), 0, 3 * math.sin(t * 5)), 1 + 0.02 * math.sin(t * 5) - wackeln(t - DRIN, 0.12) - wackeln(t - PLOPP, 0.26)
		end
		return C(17, 3.2 * math.abs(math.sin((t - SCHLUSS) * 6.4)), -24) * grad(0, 160, 5 * math.sin(t * 6.4)), 1 + 0.10 * math.sin((t - SCHLUSS) * 12.8 - 1.2)
	end
	local function teil_(cf: CFrame, s: number, p: Vector3): Vector3 -- Punkt im gestauchten Bären
		local q = 1 / math.sqrt(math.max(s, 0.3))
		return cf * V(p.X * q, p.Y * s, p.Z * q)
	end
	local function kopfwinkel(t: number): (number, number)
		if t > BAER and t < SCHLUCK then
			return 34 * weich(rampe(t, BAER + 0.12, BAER + 0.35)) * (1 - rampe(t, SCHLUCK - 0.06, SCHLUCK + 0.04)), 0
		elseif t >= BLASE and t < STEHT then
			return -4 - 14 * math.sin(math.pi * math.min(rampe(t, BLASE, BLASE + 0.2), 1)) + 8 * rampe(t, BLASE, STEHT), 0
		elseif t > 11 and t < SCHLUSS - 0.04 then
			return -26 * (1 - weich(rampe(t, PLOPP, PLOPP + 0.2))) - 10, 0
		elseif t >= SCHLUSS - 0.04 then
			return 4, 10 * math.sin(t * 3.2)
		end
		return 3 * math.sin(t * 4), 0
	end
	local function kopfcf(t: number): CFrame
		local cf, s = baer(t)
		local n, g = kopfwinkel(t)
		return cf.Rotation * grad(n, g, 0) + teil_(cf, s, V(0, 14.4, 0))
	end
	local function maulpunkt(t: number): Vector3
		return kopfcf(t) * V(0, 1.6, -7.4)
	end
	local SITZ = V(0, 12.9, 0.4) -- auf dem Bärenkopf
	local function held(t: number): Vector3
		if t < SPRUNG then
			return V(0, 0, 0)
		elseif t < HOP0 then
			local x = rampe(t, SPRUNG, HOP0)
			return V(0, 0, 0):Lerp(kopfcf(t) * SITZ, x) + V(0, 22 * 4 * x * (1 - x), 0)
		elseif t < 11 then
			return kopfcf(t) * SITZ
		elseif t < DRUECK then
			return PLATZ
		elseif t < PLOPP then -- hineingedrückt: er schwebt im Bauch
			local cf, s = baer(t)
			local mitte = teil_(cf, s, V(0, 5.6, -0.6)) + V(0.5 * math.sin(t * 2.4), 0.5 * math.sin(t * 3.1), 0)
			return PLATZ:Lerp(mitte, weich(rampe(t, DRUECK + 0.12, DRIN + 0.06)))
		elseif t < PLOPP + 0.3 then
			local cf, s = baer(PLOPP)
			local x = rampe(t, PLOPP, PLOPP + 0.24)
			return (teil_(cf, s, V(0, 5.6, -0.6))):Lerp(PLATZ, raus(x)) + V(0, 3 * 4 * x * (1 - x), 0)
		end
		return PLATZ
	end
	local function lenkung(t: number): CFrame
		if t >= HOP0 and t < 11.0 then
			return kopfcf(t).Rotation
		elseif t >= SPRUNG and t < HOP0 then
			return CFrame.identity:Lerp(kopfcf(HOP0).Rotation, rampe(t, SPRUNG, HOP0)) * grad(-360 * weich(rampe(t, SPRUNG, HOP0)), 0, 0)
		elseif t >= DRIN and t < PLOPP then
			return grad(5 * math.sin(t * 2), 14 * math.sin(t * 1.7), 14 * math.sin(t * 2.3))
		end
		return CFrame.identity
	end
	local function blasenlage(t: number): (Vector3, number, number) -- Ort, Radius, Stauchung nach unten
		local r = 17 * schwung(rampe(t, BLASE + 0.06, STEHT - 0.10)) ^ 1
		if t < STEHT - 0.06 then
			local m = maulpunkt(t)
			r = math.max(17 * weich(rampe(t, BLASE + 0.04, STEHT - 0.08)) + 0.5 * math.sin(t * 26), 0.3)
			return m + (kopfcf(t).LookVector + V(0, 0.12, 0)) * r * 0.97, r, 1
		elseif t < SCHLAG then
			local m = maulpunkt(STEHT - 0.06)
			local von = m + (kopfcf(STEHT - 0.06).LookVector + V(0, 0.12, 0)) * 16.5
			return von:Lerp(BLASM, weich(rampe(t, STEHT - 0.06, STEHT + 0.4))) + V(0, 1.2 * math.sin(t * 4), 0), 17 + 0.5 * math.sin(t * 7), 1
		end
		local x = rampe(t, SCHLAG, ZU) ^ 1.4
		return BLASM:Lerp(V(0, 8, FERN), x), 17 * mix(1, 0.8, x), 1 - 0.5 * math.exp(-(t - SCHLAG) * 9) * math.cos((t - SCHLAG) * 24) + 0.24 * x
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
		fliesse("schokofall_t", 1 - (t * 0.7) % 1)
		local cpos = basis:PointToObjectSpace(camPos)
		if himmel then
			himmel(CFrame.new(camPos) * basis.Rotation * grad(0, 90, 0), eins(1500), 0)
		end
		for _, w in wolken do
			local an = not w.tief or (t > HOP3 - 0.03 and t < 10.02)
			w.f(basis * (w.p + V(3 * t, 0, 0)), w.g, if an then (if w.tief then 0.05 else 0.15) else 1, 0)
		end
		for _, q in zucker do
			local x = cpos.X - 45 + (q.x + 5 * math.sin(t * 0.8 + q.p) + t * 3 - cpos.X) % 90
			local y = cpos.Y - 25 + (q.y - t * 4 - cpos.Y) % 50
			local z = cpos.Z - 45 + (q.z + 3 * math.sin(t * 0.6 + q.p) - cpos.Z) % 90
			q.f(basis * V(x, y, z), q.g * (1 + 0.25 * math.sin(t * 6 + q.p)), if y < 0.2 or (V(x, y, z) - cpos).Magnitude < 7 then 1 else 0.2, 40 * t + 60 * q.p)
		end
	end

	local function zeichneKeks(t: number)
		local x = rampe(t, GRIFF, GRIFF + 0.35)
		local aus = rampe(t, BAER - 0.1, BAER)
		for i, f in spirale do
			f(basis * C(0, 0.2 + 0.03 * i, FERN * weich(rampe(t, GRIFF + 0.10, SCHATTEN)) - 3 * (1 - x)) * grad(0, -t * 330 + 90 * i, 0), 10 + 44 * raus(x), if x > 0.01 and aus < 1 then 0.08 + 0.92 * aus else 1)
		end
		for i, f in flecken do
			local k = ({ -15, -8, 0, 8, 15 })[i]
			local e = rampe(t, GRIFF + 0.18 + 0.03 * i, GRIFF + 0.45 + 0.03 * i)
			local ja = e > 0 and t < BAER
			local p = V(k, 0.05, FERN + 2 * math.abs(i - 3) - 2)
			f(if ja then basis * C(p) * grad(0, 70 * i, 0) else WEG, V(4.6, 3, 4.6) * math.max(schwung(e), 0.05), if ja then 0 else 1)
			kreisel[i](basis * (p + V(0, 8.2 + 0.4 * math.sin(t * 6 + i), 0)), 3.2, if ja and e > 0.6 then 0.1 else 1, -t * 500 + 60 * i)
		end
		local h = rampe(t, SCHATTEN - 0.1, BAER)
		landeschatten(basis * C(0, 0.34, FERN), 12 + 34 * h, if h > 0 and t < BAER then 0.9 - 0.55 * h else 1)
		for i, f in marsh do -- die Trampoline steigen aus dem Schokosee
			local p: Vector3 = ({ M1, M2, M3 })[i]
			local z: number = ({ HOP1, HOP2, HOP3 })[i]
			local hoch = schwung(rampe(t, SPRUNG - 0.05 + 0.10 * i, SPRUNG + 0.25 + 0.10 * i))
			local s = 1 - wackeln(t - z, 0.62)
			local ja = t > SPRUNG - 0.1 and t < 10.02
			local hh = MARSH * 0.62 * 2 * math.max(s, 0.3)
			f(if ja then basis * C(p.X, p.Y - 34 * (1 - hoch) + hh / 2 - 0.4, p.Z) else WEG, V(MARSH / math.sqrt(math.max(s, 0.3)), hh / 1.24, MARSH / math.sqrt(math.max(s, 0.3))), if ja then 0 else 1)
		end
		for i, q in ringe3 do -- Donuts am Himmel
			local x_ = ({ 0.24, 0.44, 0.63 })[i]
			local z = HOP3 + (OBEN - HOP3) * x_
			local a, b = sprung(z, HOP3, OBEN, M3 + V(0, 16, 0), WOLKE, 26), sprung(z + 0.02, HOP3, OBEN, M3 + V(0, 16, 0), WOLKE, 26)
			local auf = schwung(rampe(t, HOP2 + 0.1 * i, HOP2 + 0.3 + 0.1 * i))
			local puls = 1 + 0.3 * math.exp(-math.max(t - z, 0) * 6) * (if t > z then 1 else 0)
			local ja = auf > 0 and t < OBEN - 0.02
			local cf = basis * CFrame.lookAt(a + V(0, 12, 0), b + V(0, 12, 0), V(0, 0.2, 1)) * grad(90, 0, 0) * grad(0, t * 90, 0)
			for _, f in q do
				f(if ja then cf else WEG, eins(40 * math.max(auf, 0.02) * puls), if ja then 0 else 1)
			end
		end
		for i, f in wolkenplatz do
			local ja = t > HOP3 and t < 10.02
			local e = wackeln(t - OBEN, 1)
			local a = i * 1.05
			local p = if i == 7 then V(0, -8, 0) else V(math.sin(a) * 17, -9 + 2 * math.sin(i * 2.2), math.cos(a) * 15)
			f(if ja then basis * C(WOLKE + p - V(0, 3 * e, 0)) * grad(0, 70 * i, 0) else WEG, (if i == 7 then V(20, 8.6, 18) else V(13, 8.6, 12)) * (1 + 0.05 * math.sin(t * 2 + i)), if ja then 0 else 1)
		end
	end

	-- ein Gummibär aus Rumpf, Kopf, Armen und Gesicht; w1, w2 = Armrichtung im Bären
	local function stelle(b: any, cf: CFrame, s: number, g: number, n: number, gier: number, w1: Vector3, w2: Vector3, tr: number, maul: number, zu: number)
		local da = tr < 1
		local q = 1 / math.sqrt(math.max(s, 0.3))
		local mass = V(q, s, q) * g
		b.rumpf(if da then basis * cf else WEG, mass, tr)
		local k = cf.Rotation * grad(n, gier, 0) + cf * V(0, 14.4 * s * g, 0)
		local km = V((q + 1) / 2, (s + 1) / 2, (q + 1) / 2) * g
		b.kopf(if da then basis * k else WEG, km, tr)
		local gesicht = if da then 0 else 1
		b.auge(if da then basis * k * C(0, 5.2 * km.Y * (1 - zu), 0) else WEG, V(km.X, km.Y * zu, km.Z), gesicht)
		b.glanz(if da and zu > 0.5 then basis * k else WEG, km, if zu > 0.5 then gesicht else 1)
		b.nase(if da then basis * k else WEG, km, gesicht)
		b.wange(if da then basis * k else WEG, km, gesicht)
		b.mund(if da and maul > 0.05 then basis * k * C(0, 1.4 * (1 - maul), 0) else WEG, V(km.X * (0.6 + 0.4 * maul), km.Y * maul, km.Z), if maul > 0.05 then gesicht else 1)
		for i = 1, 2 do
			local w = if i == 1 then w1 else w2
			local r = if i == 1 then 1 else -1
			local p = cf * (V(5.2 * r * q, 12.6 * s, -0.8) * g)
			b.arme[i](if da then basis * knochen(p, cf:VectorToWorldSpace(V(w.X * r, w.Y, w.Z)), cf:VectorToWorldSpace(V(0.01, 0.2, 1))) else WEG, eins(g), tr)
		end
	end

	local function zeichneBaer(t: number)
		local cf, s = baer(t)
		local n, g = kopfwinkel(t)
		local da = t > SCHATTEN - 0.05 and (t < 10.02 or t > HELD - 0.05)
		local innen = (t > SCHLUCK and t < BLASE + 0.3) or (t > DRUECK + 0.2 and t < PLOPP + 0.1)
		local w1: Vector3, w2: Vector3 = V(0.35, -0.75, -0.75), V(0.35, -0.75, -0.75)
		local maul: number, zu: number = 0, 1
		if t < BAER then
			w1, w2, maul = V(1, 0.5 + 0.5 * math.sin(t * 30), -0.2), V(1, 0.5 - 0.5 * math.sin(t * 30), -0.2), 0.6
		elseif t < SCHLUCK + 0.02 then
			local x = weich(rampe(t, BAER + 0.1, BAER + 0.4))
			w1 = V(1, mix(-0.5, 0.7, x), -0.4)
			w2 = V(1, mix(-0.5, 0.7, x), -0.4)
			maul = 1.5 * x
		elseif t < SPRUNG then -- den Bauch klopfen
			local k = math.sin((t - SCHLUCK) * 20)
			w1, w2, zu = V(-0.10, -0.75 + 0.16 * k, -0.9), V(-0.10, -0.75 - 0.16 * k, -0.9), 0.2
		elseif t < OBEN then
			local k = math.sin(t * 14)
			w1, w2, maul = V(1, 0.4 + 0.5 * k, -0.2), V(1, 0.4 + 0.5 * k, -0.2), 0.7
		elseif t < STEHT then
			w1, w2, zu = V(0.7, -0.3, -0.7), V(0.7, -0.3, -0.7), if t > BLASE then 0.35 else 1
			maul = if t > BLASE - 0.1 then 0.5 else 0
		elseif t < 11 then
			w1, w2, maul = V(1, 0.2, -0.3), V(1, 0.2, -0.3), 0.6
		elseif t < DRUECK then
			w1, w2 = V(0.45, -0.6, -0.8), V(0.45, -0.6 + 0.0, -0.8)
			if t > DRUECK - 0.35 then
				local x = weich(rampe(t, DRUECK - 0.35, DRUECK))
				w1 = V(1, 0.1, -0.7):Lerp(V(0.45, -0.6, -0.8), 1 - x)
				w2 = V(1, 0.1, -0.7):Lerp(V(0.45, -0.6, -0.8), 1 - x)
			end
		elseif t < PLOPP then
			local x = weich(rampe(t, DRUECK, DRIN))
			w1 = V(1, 0.1, -0.7):Lerp(V(-0.02, -0.66, -0.85), x)
			w2 = V(1, 0.1, -0.7):Lerp(V(-0.02, -0.66, -0.85), x)
			zu = mix(1, 0.2, x)
			if t > PLOPP - 0.12 then
				maul = 0.8
				zu = 1.15
			end
		elseif t < SCHLUSS - 0.04 then
			w1, w2, maul, zu = V(0.9, 0.4, -0.5), V(0.9, 0.4, -0.5), 0.9, 1.1
		else
			w1, w2, maul = V(0.5, 1, -0.2 + 0.3 * math.sin(t * 13)), V(0.8, 0.5 + 0.4 * math.sin(t * 13), -0.4), 1
		end
		if zu == 1 and (t * 0.63) % 1 < 0.03 then
			zu = 0.15
		end
		stelle(riese, cf, s, 1, n, g, w1, w2 :: Vector3, if not da then 1 elseif innen then 0.44 else 0.16, maul, zu)
		bauchlicht(basis * teil_(cf, s, V(0, 9, 2)), 34, if da then 0.80 else 1, 0)
		local bod = cf.Position
		grossschatten(basis * C(bod.X, 0.36, bod.Z), 26, if da and bod.Y < 8 and bod.Z > -96 and t > BAER then 0.45 else 1)
		-- sechs kleine tanzen am Rand
		for i, b in kleine do
			local ja = mitBuehne or t > ZU + 0.4
			local o = V(({ -34, -30, -25, 25, 30, 34 })[i], 0, ({ -40, -50, -34, -34, -50, -40 })[i])
			if t >= SCHLUSS - 0.04 then
				o = V(({ -9, -13, -17, -21, -12, -16 })[i], 0, ({ -14, -10, -15, -20, -20, -25 })[i])
			elseif t > BAER - 0.02 and t < SPRUNG then
				o += V(math.sign(o.X) * 5, 0, -26)
			end
			local h = math.abs(math.sin(t * 7 + i * 1.1))
			local y = 1.6 * h + 9 * (function(x: number) return 4 * x * (1 - x) end)(rampe(t, BAER, BAER + 0.5)) + 7 * (function(x: number) return 4 * x * (1 - x) end)(rampe(t, ZU + 0.05, ZU + 0.6))
			local zur = if t >= SCHLUSS - 0.04 then 180 else math.deg(math.atan2(o.X, o.Z - FERN))
			stelle(b, C(o + V(0, y, 0)) * grad(0, zur, 8 * math.sin(t * 7 + i * 1.1)), 1 + 0.12 * (h - 0.5), 0.2, 6, 0, V(0.9, 0.7 * math.sin(t * 14 + i), -0.3), V(0.9, -0.7 * math.sin(t * 14 + i), -0.3), if ja then 0.12 else 1, 0.8, 1)
		end
		for i, f in herzen do
			local u = (t * 0.9 + i / 14) % 1
			local ja = t > DRUECK - 0.3 and t < PLOPP
			f(basis * (cf * V(math.sin(i * 2.4) * 9, 13 + 16 * u, -4 + 3 * math.cos(i * 2.4))), 1.4 + 1.6 * math.sin(math.pi * u), if ja then 0.1 + 0.9 * u ^ 3 else 1, 14 * math.sin(t * 5 + i))
		end
		-- Regenbogenspur
		for i, f in band do
			local t0 = math.min(t, OBEN) - 0.05 - (i - 1) * 0.045
			local ja = t0 - 0.045 > HOP0 and t < STEHT + 0.4
			if ja then
				local c1, c2 = baer(t0), baer(t0 - 0.045)
				local p1: Vector3, p2: Vector3 = basis * (c1.Position + V(0, 11, 0)), basis * (c2.Position + V(0, 11, 0))
				local m = (p1 + p2) / 2
				local x = p2 - p1
				local l = x.Magnitude
				if l > 0.1 then
					x = x.Unit
					local z = (m - cam.CFrame.Position).Unit
					local y = z:Cross(x)
					y = if y.Magnitude > 0.05 then y.Unit else V(0, 1, 0)
					if y.Y < 0 then
						y, x = -y, -x
					end
					f(CFrame.fromMatrix(m, x, y, x:Cross(y)), l * 1.05 + 1.8, 15, math.clamp(0.08 + 0.9 * (i / 36) ^ 2 + rampe(t, STEHT, STEHT + 0.4), 0, 1))
				else
					f(WEG, 1, 1, 1)
				end
			else
				f(WEG, 1, 1, 1)
			end
		end
	end

	local function zeichneBlase(t: number)
		local p, r, s = blasenlage(t)
		local da = t > BLASE + 0.04 and t < ZU + 0.03
		local platzt = rampe(t, ZU, ZU + 0.03)
		local q = 1 / math.sqrt(s)
		blase(if da then basis * C(p) else WEG, V(q, s, q) * r * (1 + 0.6 * platzt), if da then 0.50 + 0.4 * platzt else 1)
		local o: Vector3 = basis * p
		local z = (cam.CFrame.Position - o).Unit
		local rechts = z:Cross(V(0, 1, 0)).Unit
		blasenglanz[1](o + z * r - rechts * -0.42 * r + V(0, 0.45 * r, 0), r * 0.62, if da then 0.25 else 1, 0)
		blasenglanz[2](o, r * 2.36, if da then 0.45 else 1, 0)
		blasenglanz[3](o + z * r - rechts * 0.45 * r - V(0, 0.5 * r, 0), r * 0.34, if da then 0.5 else 1, 0)
		for i, f in schweif do
			local u = i / 26
			local ja = t > SCHLAG + 0.03 and t < ZU
			local p2 = blasenlage(math.max(t - u * 0.24, SCHLAG))
			local w = p2 + V(math.sin(i * 2.4), 0, math.cos(i * 2.4)) * 17 * (0.4 + 0.6 * u)
			f(basis * w, (if i % 3 == 0 then 6 else 20) * (1 - 0.4 * u), if ja then 0.3 + 0.7 * u else 1, i * 40 + t * 200)
		end
	end

	local RAD, HOCH = { 25, 20, 15.4, 11, 7 }, 6.6
	local function stockhoehe(i: number, t: number): number -- eine Etage nach der anderen ploppt heraus
		local z = STAPEL + 0.13 * (i - 1)
		local x = rampe(t, z - 0.16, z)
		return HOCH * (i - 1) - HOCH * 1.1 * (1 - schwung(x))
	end
	local function zeichneTorte(t: number)
		for i, q in torte do
			local z = STAPEL + 0.13 * (i - 1)
			local da = t > z - (if i == 1 then 0.16 else 0.14)
			local s = 1 - wackeln(t - z, 0.36)
			local cf = basis * C(0, stockhoehe(i, t), FERN) * grad(0, 25 * i, 0)
			local rr = RAD[i] / math.sqrt(math.max(s, 0.4))
			q[1](if da then cf else WEG, V(rr, HOCH / 0.56 * s, rr), if da then 0 else 1)
			q[2](if da then cf else WEG, V(rr, HOCH / 0.56 * s, rr), if da then 0 else 1)
			q[3](if da then cf * C(0, HOCH * s - 0.56 * rr * 0.9, 0) else WEG, V(rr, rr * 0.9, rr), if da and i > 1 then 0 else 1)
		end
		local z = STAPEL + 0.72
		local x = rampe(t, z - 0.2, z)
		local da = x > 0
		local s = 1 - wackeln(t - z, 0.3)
		local cf = basis * C(0, HOCH * 5 + 4.2 * s + 60 * (1 - x) ^ 1.3, FERN)
		for _, f in kirsche do
			f(if da then cf else WEG, V(4.8 / math.sqrt(s), 4.8 * s, 4.8 / math.sqrt(s)), if da then 0 else 1)
		end
		for i, q in kerzen do
			local e = if i <= 8 then 2 else 4
			local a = if i <= 8 then i / 8 * 6.283 + 0.2 else (i - 8) / 6 * 6.283
			local zk = STAPEL + 0.80 + 0.02 * i
			local xk = schwung(rampe(t, zk, zk + 0.15))
			local ja = t > zk
			local p = V(math.sin(a) * (RAD[e] - 2.2), HOCH * e - 0.2, FERN + math.cos(a) * (RAD[e] - 2.2))
			q[1](if ja then basis * C(p) else WEG, V(2.4, 2.2 * math.max(xk, 0.02), 2.4), if ja then 0 else 1)
			local brennt = t > zk + 0.2
			local fl = 1 + 0.12 * math.sin(t * 31 + i * 2)
			q[2](if brennt then basis * C(p + V(0, 5.2, 0)) * grad(4 * math.sin(t * 19 + i), 0, 5 * math.sin(t * 23 + i)) else WEG, V(3.4, 3.4 * fl, 3.4), if brennt then 0 else 1)
			q[3](if brennt then basis * C(p + V(0, 5.3, 0)) else WEG, V(1.8, 1.9 * fl, 1.8), if brennt then 0 else 1)
		end
		kerzenlicht(basis * V(0, 22, FERN), 60, if t > STAPEL + 1.1 then 0.80 else 1, 0)
		for i, f in kleckse do -- rosa Kaugummi klebt überall
			local a = i / 8 * 6.283
			local xk = rampe(t, ZU + 0.02, ZU + 0.3 + 0.02 * i)
			local ja = t > ZU + 0.02
			f(if ja then basis * C(math.sin(a) * 30 * raus(xk), 0.02, FERN + math.cos(a) * 26 * raus(xk)) * grad(0, 77 * i, 0) else WEG, V(12, 8, 12) * (0.7 + 0.3 * math.sin(i * 2)) * math.max(raus(xk), 0.05), if ja then 0 else 1)
		end
		for i, q in maenner do -- aus den Gegnern sind Lebkuchen geworden
			local zm = MANN + 0.02 + 0.13 * (i - 1)
			local xm = rampe(t, zm, zm + 0.2)
			local da_ = t > zm
			local a = math.rad((i - 3) * 19)
			local p = V(math.sin(a) * 22.4, HOCH + 0.5, FERN + math.cos(a) * 22.4)
			local hopp = if t > zm + 0.25 then 0.9 * math.abs(math.sin((t - zm) * 10)) else 0
			local s_ = math.max(schwung(xm), 0.02)
			local wo = basis * C(p + V(0, hopp - 4 * (1 - math.min(xm * 2, 1)), 0)) * grad(0, math.deg(a), 9 * math.sin((t - zm) * 10))
			local m = V(1.45 / math.sqrt(s_), 1.45 * s_, 1.45)
			for _, f in q.teile do
				f(if da_ then wo else WEG, m, if da_ then 0 else 1)
			end
			local wach = (t * 1.3 + i * 0.3) % 1 > 0.08
			q.auge(if da_ and wach then wo else WEG, m, if da_ and wach then 0 else 1)
		end
	end

	local function zeichneHeld(t: number, kopfCf: CFrame, hand: Vector3, pin: CFrame)
		local lk = lenkung(t)
		for _, f in tracht do
			f(kopfCf, eins(1), 0)
		end
		local gross = 1 + 6.6 * schwung(rampe(t, STEHT + 0.22, STEHT + 0.62)) * (1 - rampe(t, SCHLAG + 0.3, SCHLAG + 0.5))
		local drehung = if t < GRIFF then 720 * weich(rampe(t, 1.2, 1.75)) elseif t > STEHT + 0.2 and t < SCHLAG then 900 * (t - STEHT - 0.2) else 0
		local cf = C(hand) * basis.Rotation * lk * pin * C(0, 2.4 * gross, 0)
		lolli[1](cf * grad(0, 0, drehung), eins(gross), 0)
		lolli[2](cf, eins(gross), 0)
		lolli[3](cf, eins(gross), 0)
		local g = kraft(t, { 1.42, GRIFF, STEHT + 0.7, SCHLAG, SCHLUSS + 0.54 }, 2.4)
		lollilicht(cf.Position, (4.6 + 4 * g) * gross, math.clamp(0.75 - 0.35 * g, 0.2, 1), 0)
		for i, f in kreise do -- hypnotische Kreise
			local u = (t * 1.5 + i / 5) % 1
			local ja = (t > 1.45 and t < GRIFF - 0.12) or (t > STEHT + 0.55 and t < SCHLAG - 0.1)
			f(cf.Position, (2.4 + 5 * u) * gross, if ja then 0.35 + 0.65 * u else 1, 0)
		end
		local mitte, s = baer(PLOPP)
		local p0 = teil_(mitte, s, V(0, 8, -6))
		for i, f in tropfen do
			local x = rampe(t, PLOPP, PLOPP + 0.5)
			local ja = x > 0 and x < 1
			local a = i * 2.4
			f(if ja then basis * C(p0 + V(math.sin(a) * 9 * x, math.cos(a) * 6 * x + 5 * x - 14 * x * x, -9 * x * (0.5 + 0.5 * (i % 3) / 2))) * grad(500 * x, 300 * x, 0) else WEG, eins(0.7 * (1 - 0.5 * x)), if ja then 0.2 else 1)
		end
	end

	local function zeichneFunken(t: number)
		for i, f in kraenze do
			local z = ({ BAER, OBEN, ZU, STAPEL + 0.72 })[i]
			local R = ({ 50, 44, 96, 76 })[i]
			local x = rampe(t, z, z + (if i > 2 then 0.8 else 0.4))
			local ja = x > 0 and x < 1
			f(if ja then basis * C(({ V(0, 1, FERN), WOLKE, V(0, 2, FERN), V(0, 36, FERN) })[i]) * grad(0, i * 47, 0) else WEG, V(1, 0.8, 1) * (R * raus(x) + 1), if ja then x ^ 2.2 else 1)
		end
		local a, m, R, H, D, boden = GRIFF, V(0, 0.6, -3), 12, 8, 0.7, true
		for _, e in { { BAER, V(0, 0, FERN), 46, 30, 0.9, true }, { HOP1, M1 + V(0, 16, 0), 26, 14, 0.44, false }, { HOP2, M2 + V(0, 16, 0), 26, 14, 0.44, false }, { HOP3, M3 + V(0, 16, 0), 34, 24, 0.7, false }, { OBEN, WOLKE, 40, 20, 0.6, false }, { SCHLAG, BLASM + V(0, 12, 0), 50, 24, 0.8, false }, { ZU, V(0, 1, FERN), 90, 74, 1.9, true }, { PLOPP, V(0, 6, -4), 16, 9, 0.5, true }, { SCHLUSS + 0.5, V(0, 16, -34), 50, 30, 1.6, true } } :: { { any } } do
			if t >= e[1] then
				a, m, R, H, D, boden = e[1], e[2], e[3], e[4], e[5], e[6] == true
			end
		end
		for i, q in funken do
			local x = rampe(t, a, a + D * q.d)
			local ja = x > 0.004 and x < 1
			local r = R * q.v * raus(x)
			local y = H * (q.h * 5.2 * x * (1 - x) - 0.7 * x * x)
			local p0 = m + V(math.sin(q.a) * r, if boden then math.max(y, -m.Y + 0.3) else y, math.cos(q.a) * r)
			local g = q.s * R ^ 0.6 * 0.21
			q.f(if ja then basis * C(p0) * grad(700 * x + 40 * i, 500 * x, 60 * i) else WEG, eins(g), if ja then rampe(x, 0.8, 1) else 1)
		end
		for _, q in brocken do
			local b, bm, br, bd = BAER, V(0, 0, FERN), 40, 1.1
			if t >= ZU then
				b, bm, br, bd = ZU, V(0, 2, FERN), 80, 1.6
			end
			local x = rampe(t, b, b + bd * (0.7 + 0.3 * q.v))
			local ja = x > 0 and x < 1
			local y = bm.Y + q.h * 4 * x * (1 - x) * (br / 50) - 6 * x * (br / 50)
			q.f(if ja then basis * C(bm.X + math.sin(q.a) * br * q.v * raus(x), y, bm.Z + math.cos(q.a) * br * q.v * raus(x)) * grad(q.d * x, q.d * x * 0.6, 0) else WEG, eins(q.s * math.min(br / 40, 1.5)), if ja then 0 else 1)
		end
		for i, q in staub do
			local b, bm, br, bh, bd = GRIFF, V(0, 0.6, -4), 10, 2, 0.7
			for _, e in { { BAER, V(0, 1, FERN), 46, 8, 0.8 }, { HOP1, M1 + V(0, 2, 0), 30, 4, 0.44 }, { HOP2, M2 + V(0, 2, 0), 30, 4, 0.44 }, { HOP3, M3 + V(0, 4, 0), 36, 6, 0.6 }, { OBEN, WOLKE, 42, 4, 0.6 }, { SCHLAG, BLASM, 50, 8, 0.6 }, { ZU, V(0, 3, FERN), 104, 14, 1.3 }, { MANN, V(0, 0, 400), 10, 2, 0.6 } } :: { { any } } do
				if t >= e[1] then
					b, bm, br, bh, bd = e[1], e[2], e[3], e[4], e[5]
				end
			end
			local x = rampe(t, b, b + bd * (0.65 + 0.35 * q.v))
			local ja = x > 0 and x < 1
			local w = (if br > 40 then 0.4 + 0.6 * raus(x) else raus(x)) * br * q.v
			q.f(basis * (bm + V(math.sin(q.a) * w, 1 + bh * x * (0.5 + 0.5 * q.v), math.cos(q.a) * w)), q.g * (br / 90 + 0.06) * (0.5 + raus(x)), if ja then mix(if br > 90 then 0.8 else 0.68, 1, x) else 1, 40 * i + 50 * x)
		end
		for i, f in klumpen do -- Kaugummi spritzt in alle Richtungen
			local x = rampe(t, ZU, ZU + 0.75 + 0.04 * (i % 5))
			local ja = x > 0 and x < 1
			local aa = i * 2.39996
			local w, h = 58 * (0.45 + 0.55 * ((i * 0.618) % 1)), 40 * (0.5 + 0.5 * ((i * 0.37) % 1))
			local steig = h * 4 * (1 - 2 * x)
			local p = V(math.sin(aa) * w * x, 1 + h * 4 * x * (1 - x), FERN + math.cos(aa) * w * x)
			local lang = 1 + 0.9 * math.abs(1 - 2 * x)
			f(if ja then basis * C(p) * grad(0, math.deg(aa), 0) * grad(math.deg(math.atan2(w, steig)), 0, 0) else WEG, V(2.6 / lang ^ 0.5, 2.6 * lang, 2.6 / lang ^ 0.5) * (0.8 + 0.5 * ((i * 0.27) % 1)) * (1.15 - 0.5 * x), if ja then 0 else 1)
		end
		for i, f in ringe do
			local z = ({ GRIFF, BAER, BAER + 0.08, ZU, ZU + 0.10, STAPEL + 0.72 })[i]
			local x = rampe(t, z, z + (if i > 3 then 1.0 else 0.55))
			local ja = x > 0 and x < 1
			f(basis * C(0, 0.5 + 0.03 * i, ({ -3, FERN, FERN, FERN, FERN, FERN })[i]), ({ 30, 110, 80, 210, 160, 130 })[i] * raus(x) + 2, if ja then 0.1 + 0.9 * x else 1)
		end
		local k, bo, bg = 0, V(0, 0, 0), 0
		for _, e in { { GRIFF, V(0, 0.8, -3), 8, 10 }, { BAER, V(0, 3, FERN), 44, 11 }, { SCHLAG, BLASM + V(0, 14, 0), 40, 10 }, { ZU, V(0, 7, FERN), 84, 10 }, { SCHLUSS + 0.54, V(0, -500, 0), 1, 9 } } :: { { any } } do
			if t >= e[1] then
				k, bo, bg = math.exp(-(t - e[1]) * e[4]), e[2], e[3]
			end
		end
		local p: Vector3 = basis * bo
		p += (cam.CFrame.Position - p).Unit * math.min(bg * 0.3, 16)
		blitzlicht(p, bg * (0.7 + 0.5 * (1 - k)), if k > 0.04 then 1 - 0.8 * k else 1, 0)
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
			local n = k.n
			local cf: CFrame = k.start :: CFrame
			local h0 = s.Y
			local da = t < ZU
			local rudern = 0
			local platz = (zahl - 1) % 5 + 1
			local aw = platz * 1.257
			if t < BAER then -- hypnotisiert und festgeklebt: sie schwanken im Kreis
				local w = rampe(t, GRIFF + 0.2, GRIFF + 0.6) * 9
				local a = t * 9 + platz
				cf = welt * s * C(0, -h0, 0) * grad(w * math.sin(a), 0, w * math.cos(a)) * C(0, h0, 0)
			elseif t < SCHLUCK + 0.06 then -- hochgeschleudert und in das Maul
				local z = SCHLUCK - 0.30 + 0.06 * platz
				local x = rampe(t, BAER, z + 0.02)
				local von = V(s.X, h0, s.Z)
				local mund: Vector3 = maulpunkt(math.min(t, SCHLUCK))
				local oben_ = V(s.X * 0.9, 40 + 2 * platz, FERN + 13)
				local p = von:Lerp(oben_, raus(math.min(x * 1.5, 1)))
				p = p:Lerp(mund - V(0, 0, 1.5), weich(math.clamp((x - 0.55) / 0.45, 0, 1)))
				cf = welt * C(p) * grad(520 * x + 40 * platz, 200 * x, 0) * s.Rotation
				rudern = 50
				da = x < 1 or t > SCHLUCK
			elseif t < BLASE + 0.10 + 0.05 * platz then -- im Bauch
				local b, st = baer(t)
				local rein_ = rampe(t, SCHLUCK - 0.02, SCHLUCK + 0.25)
				local p = V(3.3 * math.sin(aw + t * 0.9), 7.6 + 2.0 * math.cos(aw * 2 + t * 1.3) + 5 * (1 - rein_), 2.6 * math.cos(aw + t * 0.9) - 0.4)
				local wo = teil_(b, st, p)
				cf = welt * C(wo) * b.Rotation * grad(30 * math.sin(t * 2 + aw), 60 * t + 72 * platz, 40 * math.cos(t * 1.7 + aw)) * s.Rotation
				rudern = 26
			elseif t < ZU then -- in der Kaugummiblase
				local p, r, st = blasenlage(t)
				local e = weich(rampe(t, BLASE + 0.10 + 0.05 * platz, STEHT))
				local platt = math.exp(-math.max(t - SCHLAG, 0) * 5) * (if t > SCHLAG then 1 else 0)
				local w = V(math.sin(aw + t * 1.2) * 0.52, math.cos(aw * 1.7 + t) * 0.40 - 0.5 * platt * (1 - st * 0.2), math.cos(aw + t * 1.2) * 0.52) * r
				cf = welt * C(maulpunkt(math.min(t, STEHT)):Lerp(p + w, if t < STEHT then e else 1)) * grad(t * 90 + 72 * platz, t * 70, 40 * platz) * s.Rotation
				rudern = 40
			end
			for i, q in k.teile do
				local kopie: BasePart, orig: BasePart, rel: CFrame = q[2], q[1], q[3]
				kopie.Transparency = if da then orig.Transparency else 1
				if da then
					local p = rel.Position
					if rudern > 0 and math.abs(p.X) > 1.1 and math.abs(p.Y) < 1.2 then -- Arme rudern
						local gel = CFrame.new(p.X, 1, p.Z)
						kopie.CFrame = cf * gel * grad(rudern * math.sin(t * 27 + n + i), 0, 60 * math.sign(p.X)) * gel:Inverse() * rel
					else
						kopie.CFrame = cf * rel
					end
				end
			end
			k.schatten(welt * C(s.X, 0.4, s.Z), 5, if t > GRIFF and t < BAER then 0.5 else 1)
		end
	end

	local function zeichne(t: number)
		local ort = held(t)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local mit: Vector3? = nil
			if t >= SCHATTEN and t < BAER - 0.02 then
				mit = baer(t).Position
			elseif t >= SPRUNG and t < OBEN - 0.02 then
				local p = baer(math.max(t, HOP0)).Position
				mit = if t < HOP3 - 0.03 then V(p.X, p.Y * 0.75, p.Z) else V(0, 0, 0)
			elseif t >= SCHLAG + 0.12 and t < 10.02 then
				mit = blasenlage(t)
			end
			local lage, fov = kamera(t, hochkant, mit)
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < GRIFF)
		end
		posiere(gelenke, t, ort, lenkung(t))
		local wurzel = char:FindFirstChild("HumanoidRootPart") :: BasePart
		local rechts = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or wurzel) :: BasePart
		local kopfT = (char:FindFirstChild("Head") or wurzel) :: BasePart
		local pin = posiere({}, t, V(0, 0, 0))
		zeichneWelt(t, cam.CFrame.Position)
		zeichneKeks(t)
		zeichneBaer(t)
		zeichneBlase(t)
		zeichneTorte(t)
		zeichneHeld(t, kopfT.CFrame, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0), pin)
		zeichneFunken(t)
		zeichnePuppen(t)
		schatten(basis * C(ort.X, 0.4, ort.Z), 6, if t < SPRUNG + 0.02 or t > 11.9 then 0.45 else 1)

		if eigene and cc then
			if mitBuehne then
				local k = kraft(t, { GRIFF, BAER, SCHLAG, ZU }, 3)
				Lighting.Brightness = 2.0 + 0.4 * math.min(k, 1)
				Lighting.Ambient = RGB(134, 116, 138)
				Lighting.OutdoorAmbient = RGB(134, 116, 138)
				Lighting.ColorShift_Top = RGB(30, 12, 0)
				Lighting.FogColor = RGB(255, 206, 226)
				Lighting.FogStart, Lighting.FogEnd = 240, 5200
			end
			local hell, kontrast, satt = 0.0, 0.12, 0.16
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { GRIFF, 0.04, 7 }, { BAER, 0.05, 5 }, { SCHLAG, 0.06, 7 }, { ZU, 0.12, 5 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, b in { { GRIFF, RGB(255, 190, 220) }, { BAER, RGB(255, 180, 200) }, { SCHLAG, RGB(255, 210, 230) }, { ZU, RGB(255, 200, 226) } } :: { { any } } do
				local e = t - b[1]
				if e >= 0 and e < 0.035 then
					kontrast, satt, ton = 1.4, -1, b[2]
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
	local name = "Zuckerschock" .. tostring(start)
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
			warn("Zuckerschock:", fehler)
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
		warn("Zuckerschock konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L3) und Knopf auf dem Handy
ContextActionService:BindAction("Zuckerschock", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE)
ContextActionService:SetTitle("Zuckerschock", "Lolli")
