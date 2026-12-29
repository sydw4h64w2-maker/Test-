--!strict
-- Neonklinge (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(8, 8, 18) -- Kontur
local GLUTROT = RGB(70, 236, 255) -- Kontur, wenn etwas glüht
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
	griff = 0.012, tsuba = 0.012, scheide = 0.014, gleiter = 0.035, automat = 0.03, laterne = 0.03, kasten = 0.012,
	klinge1 = 0.008, klinge2 = 0.008, klinge3 = 0.008, klinge4 = 0.008, klinge5 = 0.008, klinge6 = 0.008, klinge7 = 0.008, klinge8 = 0.008,
}
local GLANZ: { [string]: boolean } = { keiner = true } -- einfarbig, aber beleuchtet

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
			p.Reflectance = if textur == "stahl" then 0.25 elseif textur == "asphalt" then 0.18 elseif textur == "lack" then 0.12 elseif textur == "gleiter_t" then 0.15 else 0 -- Metall spiegelt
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
local GLIEDER, SCAN, SCANENDE, LOS = 2.30, 3.20, 4.25, 4.55 -- Klinge baut sich, Digitalblick, Spurt
local WAND, GIPFEL, HIEB = 5.62, 6.45, 7.35 -- die Fassade hoch, Salto vor dem Mond, der Schnitt
local LANDUNG, GLEITEN, LOESEN = 8.42, 8.62, 10.25 -- unten knien, der Turm rutscht, er zerfällt
local MASKE, STURZ = 11.55, 12.68 -- die Maske steht, sie stürzt herab
local AUSFALL, RUHE, KLICK = 14.55, 15.75, 16.75 -- Stromausfall, Klinge zurück, Klick
local FERN = -CFG.ENTFERNUNG
local TURM = V(0, 168, -170) -- Mitte der Schnittfläche

local CYAN, MAGENTA, GELB, VIOLETT = RGB(70, 236, 255), RGB(255, 56, 168), RGB(255, 214, 92), RGB(150, 92, 255)

-- Posen: Winkel in Grad (x,y,z). Arm: x=90 zeigt nach vorne, x=180 nach oben, z zur Seite. pin dreht die Klinge.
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
local WARTEN = pose({ root = { 0, -14, 0 }, ra = { -6, 0, 8 }, la = { 16, 0, -10 }, rb = { 0, 0, 6 }, lb = { 0, 0, -6 }, kopf = { -10, 14, 0 } })
local GREIFEN = pose({ root = { -6, 24, 0 }, ra = { 48, 0, -52 }, la = { 14, 0, -16 }, rb = { 14, 0, 8 }, lb = { -14, 0, -8 }, kopf = { -4, -22, 0 }, tief = { 0.12 } })
local QUER = pose({ root = { 0, 8, 0 }, ra = { 92, 0, -20 }, la = { 60, 0, 34 }, rb = { 6, 0, 10 }, lb = { -8, 0, -10 }, kopf = { 0, -8, 0 }, tief = { 0.1 }, pin = { 0, 0, 84 } })
local BEREIT = pose({ root = { -4, -34, 0 }, ra = { 66, 0, 34 }, la = { 58, 0, 30 }, rb = { 18, 0, 14 }, lb = { -26, 0, -14 }, kopf = { 2, 32, 0 }, tief = { 0.3 }, pin = { -34, 0, 0 } })
local GEDUCKT = pose({ root = { -34, -46, 0 }, ra = { -34, 0, 30 }, la = { 70, 0, -10 }, rb = { 62, 0, 14 }, lb = { -34, 0, -12 }, kopf = { 30, 38, 0 }, tief = { 1.0 }, pin = { -40, 0, 0 } })
local SPURT = pose({ root = { -58, 0, 0 }, ra = { -40, 0, 26 }, la = { -46, 0, -22 }, rb = { 46, 0, 4 }, lb = { -40, 0, -4 }, kopf = { 46, 0, 0 }, pin = { -70, 0, 0 } })
local SALTO = pose({ root = { 24, -150, 14 }, ra = { 168, 0, 24 }, la = { 150, 0, 18 }, rb = { 50, 0, 10 }, lb = { -30, 0, -14 }, kopf = { -12, 0, 0 }, pin = { 40, 0, 0 } })
local HOLEN = pose({ root = { 20, 26, -10 }, ra = { 176, 0, 30 }, la = { 168, 0, 24 }, rb = { 58, 0, 12 }, lb = { -36, 0, -16 }, kopf = { -10, 0, 0 }, pin = { 60, 0, 0 } })
local GEHAUEN = pose({ root = { -42, -46, 16 }, ra = { 42, 0, -44 }, la = { 30, 0, -40 }, rb = { 18, 0, 16 }, lb = { -52, 0, -18 }, kopf = { 26, 20, 0 }, pin = { -30, 0, 0 } })
local KNIEN = pose({ root = { -20, 152, 0 }, ra = { 26, 0, 66 }, la = { 46, 0, -14 }, rb = { 72, 0, 8 }, lb = { -36, 0, -8 }, kopf = { -6, 22, 0 }, tief = { 0.95 }, pin = { -58, 0, 0 } })
local AUFSTEHEN = pose({ root = { 0, 180, 0 }, ra = { 14, 0, 26 }, la = { 8, 0, -14 }, rb = { 6, 0, 8 }, lb = { -8, 0, -8 }, kopf = { -8, 0, 0 }, pin = { -50, 0, 0 } })
local ZURUECK = pose({ root = { 0, 196, 0 }, ra = { 62, 0, -44 }, la = { 18, 0, -18 }, rb = { 4, 0, 8 }, lb = { -6, 0, -8 }, kopf = { -16, -10, 0 }, pin = { 60, 0, 60 } })
local STECKEN = pose({ root = { 0, 204, 0 }, ra = { 46, 0, -54 }, la = { 14, 0, -16 }, rb = { 4, 0, 8 }, lb = { -6, 0, -8 }, kopf = { -20, -14, 0 }, pin = { 60, 0, 60 } })
local GEHEN = pose({ root = { 0, 338, 0 }, ra = { -6, 0, 9 }, la = { 14, 0, -10 }, rb = { 0, 0, 6 }, lb = { 0, 0, -6 }, kopf = { 12, 16, 0 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.35, WARTEN }, { GRIFF - 0.05, GREIFEN }, { 2.08, GREIFEN }, { 2.26, QUER }, { 3.02, QUER }, { SCAN, BEREIT }, { SCANENDE - 0.12, BEREIT }, { SCANENDE + 0.12, GEDUCKT }, { LOS, GEDUCKT }, { LOS + 0.12, SPURT }, { GIPFEL - 0.1, SPURT },
	{ GIPFEL + 0.25, SALTO }, { HIEB - 0.2, HOLEN }, { HIEB - 0.04, HOLEN }, { HIEB + 0.08, GEHAUEN }, { LANDUNG - 0.3, GEHAUEN }, { LANDUNG, KNIEN }, { LOESEN - 0.3, KNIEN }, { LOESEN + 0.2, AUFSTEHEN }, { RUHE - 0.1, AUFSTEHEN }, { RUHE + 0.35, ZURUECK },
	{ KLICK - 0.12, ZURUECK }, { KLICK, STECKEN }, { KLICK + 0.45, STECKEN }, { 17.7, GEHEN }, { 99, GEHEN },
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
	{ 0, 1.12, V(-22, 118, 96), V(3, 7, 24), V(4, 30, -90), V(0, 9, -40), 78, 68, { 1.0, 1 } },
	{ 1.12, GRIFF + 0.08, V(2.8, 2.4, -8.4), V(1.2, 3.6, -6.4), V(0, 3.4, 0), V(0, 4.0, 0), 58, 48, { 1.35, 0.8 } },
	{ GRIFF + 0.08, 2.22, V(-4.6, 2.8, -4.2), V(-3.8, 3.0, -4.6), V(-0.4, 2.5, -0.4), V(-0.3, 2.9, -0.6), 54, 50, { 1.3, 0.8 } },
	{ 2.22, SCAN - 0.02, V(-1.4, 4.3, -10.2), V(-0.6, 4.6, -7.4), V(-1.2, 4.0, -1.4), V(-0.5, 4.3, -1.4), 58, 50, { 1.5, 0.6 } },
	{ SCAN - 0.02, SCANENDE - 0.03, V(4.6, 6.0, 9.5), V(3.0, 5.6, 6.6), V(-1, 6.5, -40), V(-1, 5.4, -50), 76, 66, { 1.1, 0.8 } },
	{ SCANENDE - 0.03, LOS + 0.04, V(-5.4, 1.3, -7.0), V(-4.4, 1.5, -6.0), V(0, 2.3, -0.2), V(0, 2.2, -0.4), 60, 52, { 1.35, 0.8 } },
	{ WAND, GIPFEL + 0.02, V(17, 34, -112), V(26, 176, -96), V(0, 90, -141), V(2, 268, -141), 88, 94, { 1.0, 0.9 } },
	{ GIPFEL + 0.02, HIEB - 0.22, V(-13, 238, -84), V(-10.5, 240, -88), V(0, 248.5, -100), V(0, 249.0, -100), 62, 52, { 1.2, 0.8 } },
	{ HIEB - 0.22, 7.62, V(14, 246, -76), V(30, 216, -34), V(0, 240, -108), V(-2, 200, -140), 64, 84, { 1.15, 0.9 } },
	{ 7.62, LANDUNG - 0.18, V(17, 96, 62), V(10, 100, 48), V(0, 146, -170), V(0, 150, -170), 66, 58, { 1.15, 1 } },
	{ LANDUNG - 0.18, 9.02, V(3.0, 1.5, 9.6), V(-2.2, 2.2, 11.4), V(0.4, 8.6, -14), V(-1.2, 9.0, -14), 70, 74, { 1.15, 0.9 } },
	{ 9.02, LOESEN + 0.12, V(8, 88, 34), V(0, 76, 14), V(-4, 172, -170), V(-14, 162, -160), 60, 70, { 1.1, 1 } },
	{ LOESEN + 0.12, 11.15, V(15, 7, 8), V(8, 6, -2), V(-4, 104, -130), V(0, 70, -110), 84, 78, { 1.0, 1 } },
	{ 11.15, STURZ - 0.12, V(-8, 4, -8), V(4, 4.5, 0), V(0, 58, -92), V(0, 54, -92), 80, 70, { 1.1, 1 } },
	{ STURZ - 0.12, ZU - 0.03, V(-20, 4, -4), V(-18, 3.5, -9), V(0, 58, -80), V(0, 17, -62), 88, 82, { 1.1, 1 } },
	{ ZU - 0.03, AUSFALL - 0.12, V(-15, 5, -3), V(-7, 24, 22), V(0, 15, -62), V(0, 20, -62), 82, 76, { 1.1, 1 } },
	{ AUSFALL - 0.12, RUHE, V(3, 5, 26), V(-3, 7, 38), V(0, 40, -90), V(0, 112, -110), 80, 86, { 1.0, 1 } },
	{ RUHE, KLICK - 0.17, V(-3.2, 2.7, 8.6), V(-2.4, 2.9, 7.6), V(-0.2, 3.3, 0), V(-0.1, 3.2, 0), 52, 46, { 1.3, 0.8 } },
	{ KLICK - 0.17, 17.35, V(4.9, 3.1, 6.2), V(5.5, 3.3, 7.4), V(0.9, 3.1, -1.0), V(0.9, 3.4, -2.0), 50, 58, { 1.3, 0.8 } },
	{ 17.35, 99, V(3, 5.4, 15), V(9, 30, 58), V(0, 14, -40), V(0, 52, -90), 72, 78, { 1.0, 1 } },
}
local STOESSE = { { 2.95, 0.5, 9 }, { SCAN, 0.7, 7 }, { LOS, 1.6, 6 }, { HIEB, 2.2, 7 }, { LANDUNG, 2.6, 6 }, { GLEITEN, 1.4, 2 }, { LOESEN, 1.6, 2 }, { MASKE, 2.6, 3.4 }, { ZU, 5.0, 3 }, { AUSFALL, 0.8, 5 }, { KLICK, 0.7, 9 } }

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
	local w = 0.30 * rampe(t, SCANENDE, LOS) * (if t < LOS then 1 else 0) + 0.7 * rampe(t, GLEITEN, 9.6) * (if t < LOESEN then 1 else 0) + 0.8 * rampe(t, STURZ, ZU) * (if t < ZU then 1 else 0)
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
	{ GRIFF, KLICK_TON, 0.7, 1.4 }, { GLIEDER, KLICK_TON, 1.2, 1 }, { GLIEDER + 0.3, KLICK_TON, 1.5, 1 }, { 2.95, KNALL_TON, 1.8, 0.8 }, { SCAN, WUSCH_TON, 1.6, 1 }, { 3.5, KLICK_TON, 1.8, 0.7 }, { 3.8, KLICK_TON, 1.9, 0.7 },
	{ LOS, KNALL_TON, 1.2, 1.4 }, { LOS + 0.05, WUSCH_TON, 1.1, 1.6 }, { WAND, WUSCH_TON, 0.9, 1.6 }, { HIEB, WUSCH_TON, 1.7, 2 }, { LANDUNG, KNALL_TON, 0.9, 1.3 }, { GLEITEN, KNALL_TON, 0.45, 1.6 }, { LOESEN, KNALL_TON, 0.6, 1.4 },
	{ MASKE, KNALL_TON, 0.7, 1.7 }, { STURZ, WUSCH_TON, 0.6, 1.6 }, { ZU, KNALL_TON, 0.45, 2 }, { AUSFALL, KLICK_TON, 0.4, 1.8 }, { KLICK, KLICK_TON, 1, 2 }, { KLICK + 0.1, KNALL_TON, 1.7, 0.8 },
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
	meine.Name = "NeonklingeEffekte"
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
	-- Die Stadt: jedes Haus besteht aus Körper, drei Gruppen Fenster, Kantenlicht und einem Drahtgitter
	type Haus = { k: Form, f: { Form }, l: Form, d: Form?, cf: CFrame, s: Vector3, weit: number, war: { number }, p: number }
	local stadt: { Haus } = {}
	local WARM, FARBTON = { RGB(255, 206, 140), RGB(255, 232, 190), RGB(255, 178, 110) }, { CYAN, MAGENTA, VIOLETT, RGB(90, 160, 255), RGB(255, 120, 70) }
	local himmel: Form? = nil
	local dunstring, sterne, milch, kabel, gleiter, koi = {}, {}, {}, {}, {}, {}
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local laternen: { { m: Form, l: Form, k: Karte?, b: (CFrame, number, number) -> (), cf: CFrame, ort: Vector3, weit: number } } = {}
	local mond: { Sprite } = {}
	local augen = {}
	type Schild = { f: Karte, k: Form?, r: Form?, sp: Karte?, cf: CFrame, b: number, h: number, sb: CFrame, weit: number, p: number }
	local schilder: { Schild }, tafeln: { Schild } = {}, {}
	if mitBuehne then
		himmel = form("himmel", nil, RGB(14, 12, 40), true)
		mond = { sprite("schein", RGB(120, 150, 255), 1.2), sprite("mond", RGB(226, 236, 255), 1.25), sprite("ring", RGB(150, 190, 255), 0.8) }
		for i = 1, 12 do
			dunstring[i] = karte("verlauf", if i % 3 == 0 then RGB(255, 70, 170) elseif i % 3 == 1 then RGB(110, 60, 220) else RGB(50, 130, 230), 1)
		end
		for i = 1, 130 do
			local a, h = 3.1416 + ((i * 0.618034) % 1 - 0.5) * 2.6, 0.45 + 0.85 * ((i * 0.7549) % 1)
			sterne[i] = { f = sprite("funkel", if i % 4 == 0 then RGB(255, 214, 236) else RGB(214, 232, 255), 1.6), ort = V(math.sin(a) * math.cos(h), math.sin(h), math.cos(a) * math.cos(h)) * 700, g = if i % 9 == 0 then zufall(30, 44) else zufall(11, 22), p = zufall(0, 6.28) }
		end
		for i = 1, 9 do
			milch[i] = sprite("dunst", if i % 2 == 0 then RGB(168, 150, 255) else RGB(120, 200, 255), 1.1)
		end
		local function haus(art: number, x: number, z: number, k: number, dreh: number, fern: boolean, hoch: number?)
			local n = "haus" .. art
			local i = #stadt + 1
			local f = {}
			for j, b in { "a", "b", "c" } do
				if not fern or j < 3 then
					table.insert(f, form(n .. b, nil, if (i + j) % 3 == 0 then FARBTON[(i * 2 + j) % 5 + 1] else WARM[(i + j) % 3 + 1]))
				end
			end
			table.insert(stadt, { k = form(n, "fassade", if fern then RGB(120, 112, 190) else nil), f = f, l = form(n .. "l", nil, FARBTON[i % 5 + 1]), d = if fern then nil else form(n .. "d", nil, if i % 2 == 0 then CYAN else MAGENTA), cf = C(x, 0, z) * grad(0, dreh, 0), s = V(k, k * (hoch or 1), k), weit = V(x, 0, z - FERN).Magnitude, war = { -1, -1, -1, -1, -1 }, p = zufall(0, 1) })
		end
		for i, d in { { 1, -65, 74 }, { 5, -61, 34 }, { 2, -67, -46 }, { 4, -71, -98 }, { 3, -62, -146 }, { 4, 71, 78 }, { 3, 62, 32 }, { 1, 65, -40 }, { 5, 60, -78 }, { 2, 67, -122 }, { 1, 66, -168 }, { 5, -60, -190 } } do
			haus(d[1], d[2], d[3], 1, (i % 4) * 90 * (if d[1] == 1 then 0 else 1), false)
		end
		for i, d in { { 2, -124, 20 }, { 3, -120, -50 }, { 5, -132, -110 }, { 1, -118, -170 }, { 5, 122, 16 }, { 2, 128, -58 }, { 4, 126, -120 }, { 3, 120, -180 }, { 2, -62, 140 }, { 5, 66, 146 }, { 3, 0, 176 }, { 1, -30, 220 }, { 4, 44, 226 } } do
			haus(d[1], d[2], d[3], 1.25, i * 90, true, 1.25)
		end
		for i = 1, 24 do
			local a = i / 24 * 6.283
			local r = 330 + 90 * (i % 3)
			haus(i % 5 + 1, math.sin(a) * r, math.cos(a) * r - 60, 2.1, math.deg(a), true, zufall(1.3, 2.3) * (if math.abs(i - 12) < 2 then 0.5 else 1))
		end
		statisch[1] = { f = form("strasse", "asphalt"), cf = CFrame.identity }
		statisch[2] = { f = form("streifen", nil, RGB(196, 206, 255)), cf = CFrame.identity }
		local boden = teil(BLOCK, V(1600, 1, 1600), RGB(14, 14, 30))
		boden.Material = GLATT
		boden.Transparency = 0
		boden.CFrame = basis * C(0, -1.6, -60)
		for i = 1, 14 do -- Laternen
			local s = if i % 2 == 0 then 1 else -1
			local z = 66 - (i // 2) * 27
			local cf = C(s * 29, 0.5, z) * grad(0, if s > 0 then 180 else 0, 0)
			laternen[i] = { m = form("laterne", "lack"), l = form("laternenlicht", nil, RGB(214, 236, 255)), k = karte("lichtstrahl", RGB(150, 200, 255), 1) :: Karte?, b = bodenbild("schein", RGB(130, 170, 255), 1), cf = cf, ort = V(s * 24.4, 0, z), weit = V(s * 24, 0, z - FERN).Magnitude }
		end
		for i = 1, 6 do -- Automaten am Bordstein
			local s = if i % 2 == 0 then 1 else -1
			local cf = C(s * 41, 0.55, ({ 9, -13, -20, -52, -84, 27 })[i]) * grad(0, -s * 90, 0)
			table.insert(statisch, { f = form("automat", "lack", if i % 3 == 0 then RGB(255, 120, 160) else RGB(150, 190, 255)), cf = cf })
			table.insert(laternen, { m = form("wuerfel", nil, WEISS, true), l = form("automatlicht", nil, if i % 2 == 0 then RGB(170, 240, 255) else RGB(255, 190, 224)), k = nil :: Karte?, b = bodenbild("schein", if i % 2 == 0 then CYAN else MAGENTA, 0.9), cf = cf, ort = V(s * 36, 0.6, cf.Z), weit = 60 })
		end
		for i = 1, 5 do
			kabel[i] = { f = form("kabel", nil, RGB(10, 10, 20), true), cf = C(0, 34 + 8 * ((i * 2) % 3), ({ 112, 104, 120, -150, -156 })[i]) * grad(0, (i % 3 - 1) * 14, (i % 2) * 5 - 2) }
			table.insert(statisch, { f = kabel[i].f, cf = kabel[i].cf, s = V(92, 60, 60) })
		end
		for i = 1, 30 do -- hohe Neonschilder, die von den Häusern in die Straße ragen
			local s = if i % 2 == 0 then 1 else -1
			local z = ({ -22, -30, -44, -56, -70, -84, -98, -112, -126, 26, 40, 56, 14, -136, 70 })[(i + 1) // 2]
			local gross_ = 7 + 3 * ((i * 7) % 3)
			local y = 13 + ((i * 11) % 5) * 9
			local vorn = z < 13
			local far = FARBTON[(i * 3) % 5 + 1]
			local cf = C(s * (45 - gross_ * 0.55), y + gross_ * 2, z) * (if vorn then grad(0, 180, 0) else CFrame.identity)
			schilder[i] = { f = karte("schild" .. (i % 4 + 1), far, 1.7), k = form("kasten", "lack"), r = form("rahmen", nil, far), sp = karte("spiegel", far, 1.2), cf = cf, b = gross_, h = gross_ * 4, sb = CFrame.lookAt(V(s * (32 - (i % 3) * 5), 0.10, z + (if vorn then 21 else -21)), V(s * (32 - (i % 3) * 5), 50, z + (if vorn then 21 else -21)), V(0, 0, if vorn then -1 else 1)), weit = math.abs(z - FERN), p = zufall(0, 1) } :: Schild
		end
		for i = 1, 10 do -- breite Ladenschilder flach an den Häusern
			local s = if i % 2 == 0 then 1 else -1
			local z = ({ -34, -58, -92, 22, -116 })[(i + 1) // 2]
			local far = FARBTON[(i * 2 + 1) % 5 + 1]
			tafeln[i] = { f = karte("tafel" .. (i % 3 + 1), far, 1.7), k = form("kasten", "lack"), r = nil, sp = karte("spiegel", far, 1.0), cf = C(s * 45.2, 9 + (i % 3) * 2.5, z) * grad(0, s * 90, 0), b = 19, h = 7.1, sb = CFrame.lookAt(V(s * 33, 0.11, z), V(s * 33, 50, z), V(s, 0, 0)), weit = math.abs(z - FERN), p = zufall(0, 1) } :: Schild
		end
		for i, d in { { -47, 78, -112, -150 }, { 48, 104, -58, 152 }, { -44, 62, 62, -28 } } do -- Leuchtwände mit einem Auge
			augen[i] = { f = karte("auge", if i % 2 == 0 then MAGENTA else CYAN, 1.8), k = form("kasten", "lack"), cf = C(d[1], d[2], d[3]) * grad(0, d[4], 0) }
		end
		for i = 1, 22 do -- Fluggleiter auf vier Spuren
			local spur = i % 4 + 1
			gleiter[i] = { m = form("gleiter", "gleiter_t"), l = form("gleiterlicht", nil, if spur % 2 == 0 then RGB(255, 70, 90) else RGB(190, 240, 255)), a = karte("aura", if spur % 2 == 0 then RGB(255, 60, 110) else RGB(110, 220, 255), 1.4), x = ({ -15, 14, -8, 20 })[spur], y = ({ 52, 66, 92, 118 })[spur], r = if spur % 2 == 0 then -1 else 1, v = zufall(52, 84), z = zufall(0, 420), g = zufall(1.3, 1.8) }
		end
		for i = 1, 2 do
			local far = if i == 1 then CYAN else MAGENTA
			koi[i] = { m = form("koi", nil, far), s1 = form("koischwanz", nil, far), sch = sprite("schein", far, 0.9), code = {} }
			for j = 1, 5 do
				koi[i].code[j] = sprite("pixel", far, 1.4)
			end
		end
	end

	-- Regen: bleibt mit der Zeit in der Luft stehen
	local tropfen, ringe = {}, {}
	for i = 1, 130 do
		tropfen[i] = { p = teil(BLOCK, V(0.035, zufall(1.6, 3.4), 0.035), RGB(168, 196, 255)), x = zufall(-24, 24), y = zufall(0, 34), z = zufall(-34, 14), v = zufall(58, 84) }
		tropfen[i].p.Transparency = 1
	end
	for i = 1, 18 do
		ringe[i] = bodenbild("ring", RGB(170, 200, 255), 1)
	end

	-- Energie-Katana
	local schwert = { griff = form("griff", "wickel"), tsuba = form("tsuba", "stahl"), licht = form("tsubalicht", nil, CYAN), scheide = form("scheide", "lack"), schlicht = form("scheidenlicht", nil, CYAN), glied = {}, aura = karte("aura", CYAN, 1.7), aura2 = karte("aura", MAGENTA, 1.4), glanz = sprite("funkel", RGB(220, 250, 255), 2), schein = sprite("schein", CYAN, 1.3) }
	for i = 1, 8 do
		schwert.glied[i] = { k = form("klinge" .. i, "stahl"), s = form("schneide" .. i, nil, CYAN:Lerp(MAGENTA, (i - 1) / 9)), b = sprite("pixel", if i % 2 == 0 then CYAN else MAGENTA, 1.8), w = {} }
		for j = 1, 5 do
			schwert.glied[i].w[j] = teil(BLOCK, eins(0.1), if j % 2 == 0 then CYAN else MAGENTA)
			schwert.glied[i].w[j].Transparency = 1
		end
	end

	-- Digitalblick
	local scanring, scanwand, hexring = bodenbild("raster", CYAN, 1.6), {}, bodenbild("hexwelle", CYAN, 1.6)
	for i = 1, 14 do
		scanwand[i] = { f = karte("code", if i % 3 == 0 then MAGENTA else CYAN, 1.5), x = zufall(-38, 38), z = zufall(-120, -14), h = zufall(14, 30), p = zufall(0, 1) }
	end
	local helm = { sprite("hud", CYAN, 1.5), sprite("hud", MAGENTA, 1.2) }

	-- Lichtspur, Doppelgänger, Tritte an der Wand
	local band1: { Karte }, band2: { Karte } = {}, {}
	for i = 1, 44 do
		band1[i], band2[i] = karte("aura", CYAN, 1.8), karte("aura", MAGENTA, 1.5)
	end
	local doppel = {}
	for i = 1, 11 do
		doppel[i] = {}
		for j = 1, 6 do
			doppel[i][j] = teil(BLOCK, V(1, 1, 1), if i % 2 == 0 then MAGENTA else CYAN)
			doppel[i][j].Transparency = 1
		end
	end
	local tritte = {}
	for i = 1, 14 do
		tritte[i] = { a = form("sechseck", nil, if i % 2 == 0 then MAGENTA else CYAN), b = form("sechseck", nil, WEISS), s = {} }
		for j = 1, 7 do
			tritte[i].s[j] = sprite("pixel", if j % 2 == 0 then CYAN else RGB(220, 250, 255), 1.6)
		end
	end
	local wucht = sprite("strahlen", RGB(200, 246, 255), 1.6)

	-- Der Schnitt und der Turm
	local hiebe = { karte("hieb", CYAN, 2), karte("hieb", MAGENTA, 1.8), karte("hieb", WEISS, 2) }
	local strich = { karte("aura", WEISS, 2.4), karte("aura", CYAN, 2), karte("aura", MAGENTA, 1.6) }
	local stoerung = {}
	for i = 1, 5 do
		stoerung[i] = karte("stoerung", if i % 2 == 0 then MAGENTA else CYAN, 1.4)
	end
	local turm = { glut = form("schnittglut", nil, RGB(255, 150, 70)), glut2 = form("schnittglut", nil, RGB(255, 150, 70)), schein = sprite("schein", RGB(255, 150, 80), 1.6) }
	local halb = {}
	for i, n in { "turm_u", "turm_o" } do
		halb[i] = { k = form(n, "fassade"), a = form(n .. "a", nil, RGB(150, 226, 255)), b = form(n .. "b", nil, RGB(255, 214, 160)), c = form(n .. "c", nil, RGB(255, 110, 190)), l = form(n .. "l", nil, CYAN) }
	end
	local brocken = {} -- Funken und Splitter an der Schnittkante
	for i = 1, 36 do
		brocken[i] = { f = sprite(if i % 3 == 0 then "funkel" else "pixel", if i % 2 == 0 then RGB(255, 190, 110) else RGB(255, 110, 70), 1.8), x = zufall(-27, 27), z = zufall(20, 28), v = zufall(8, 40), h = zufall(4, 30), p = zufall(0, 1) }
	end

	-- Würfel, aus denen die Maske entsteht
	local wuerfel = {}
	for i = 1, 300 do
		local p = teil(BLOCK, V(1, 1, 1), if i % 5 == 0 then CYAN elseif i % 3 == 0 then RGB(120, 24, 70) else RGB(255, 60, 96))
		p.Transparency = 1
		local a, h = zufall(0, 6.283), zufall(-1, 1)
		local r = math.sqrt(1 - h * h)
		wuerfel[i] = { p = p, von = V(zufall(-27, 27), zufall(0, 150), zufall(-27, 27)), nach = V(r * math.sin(a) * 1.0, 0.35 + h * 1.15, math.abs(r * math.cos(a)) * 0.75), t0 = zufall(0, 0.62), g = zufall(1.1, 3.2), w = zufall(0, 6.28), r = zufall(16, 46) }
	end
	local maske = { teile = {}, kiefer = form("kiefer", "maske_t"), kzahn = form("kieferzahn", nil, RGB(255, 236, 190)), schein = sprite("schein", RGB(255, 40, 90), 1.3), augen = { sprite("schein", RGB(255, 226, 120), 2), sprite("schein", RGB(255, 226, 120), 2) }, schall = {} }
	for i = 1, 7 do
		maske.teile[i] = { m = form("maske" .. i, "maske_t"), h = if i >= 5 then form("horn" .. i, "horn_t") else nil, g = form("glut" .. i, nil, RGB(255, 214, 110)) }
	end
	for i = 1, 5 do
		maske.schall[i] = karte("ring", if i % 2 == 0 then CYAN else MAGENTA, 1.6)
	end

	-- Einschlag: Wabenwelle und Balken wie bei einer Musikanzeige
	local blitz, strahlenE = sprite("schein", RGB(255, 210, 236), 2.2), sprite("strahlen", RGB(255, 220, 240), 1.8)
	local wellen = { bodenbild("hexwelle", CYAN, 1.8), bodenbild("hexwelle", MAGENTA, 1.8), bodenbild("ring", WEISS, 1.8), bodenbild("raster", CYAN, 1.3) }
	local anzeige = {}
	for i = 1, 88 do
		local innen = i <= 36
		local a = if innen then i / 36 * 6.283 else (i - 36) / 52 * 6.283
		local p = teil(BLOCK, V(1.6, 1, 1.6), CYAN:Lerp(MAGENTA, 0.5 + 0.5 * math.sin(a * 2)))
		p.Transparency = 1
		anzeige[i] = { p = p, a = a, r = if innen then 27 else 38, n = i }
	end
	local splitter = {}
	for i = 1, 90 do
		local a = i * 2.39996
		local p = teil(BLOCK, V(1, 1, 1), if i % 3 == 0 then CYAN elseif i % 3 == 1 then MAGENTA else RGB(255, 80, 110))
		p.Transparency = 1
		splitter[i] = { p = p, a = a, v = zufall(20, 62), h = zufall(18, 66), g = zufall(0.7, 2.4), d = zufall(200, 700) }
	end
	local schatten = bodenbild("schein", RGB(4, 4, 14), 1)
	local schimmer = bodenbild("schein", CYAN, 1)
	local klickring, klickfunke = karte("ring", CYAN, 2), sprite("funkel", RGB(230, 252, 255), 2.2)
	local function pixelsatz(): { Sprite }
		local l = {}
		for i = 1, 22 do
			l[i] = sprite("pixel", if i % 3 == 0 then WEISS elseif i % 3 == 1 then CYAN else MAGENTA, 1.7)
		end
		return l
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
	type Puppe = { wurzel: BasePart, teile: { { any } }, n: number, start: CFrame?, schatten: (CFrame, number, number) -> (), pixel: { Sprite }, ziel: Sprite, rand: { BasePart } }
	local puppen: { Puppe } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #puppen < 12 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1, schatten = bodenbild("schein", RGB(4, 4, 14), 1), pixel = pixelsatz(), ziel = sprite("ziel", GELB, 1.8), rand = {} }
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

	-- Stadtzeit: im Griff steht alles still, erst mit dem Spurt läuft sie weiter
	local function stadtzeit(t: number): number
		local a = if t < GRIFF then t else GRIFF + (1 - math.exp(-(t - GRIFF) * 9)) / 9
		return a + math.max(t - LOS, 0)
	end
	local function flackern(x: number, p: number): number -- 0..1 beim Einschalten, mit Aussetzern
		if x <= 0 then
			return 0
		elseif x >= 1 then
			return 1
		end
		return if math.sin(x * 34 + p * 40) * math.sin(x * 61 + p * 17) > 0.25 - x then 1 else 0.05
	end
	-- Wie viel Licht ist noch in diesem Teil der Stadt an?
	local function strom(t: number, weit: number, p: number): number
		if t > SCAN and t < SCANENDE + 0.12 then
			return if t > SCANENDE - 0.1 then flackern(rampe(t, SCANENDE - 0.1, SCANENDE + 0.12), p) else 0
		end
		local aus = AUSFALL + weit / 420 * 0.75 + 0.06 * p
		if t < aus then
			if t > ZU and t < ZU + 0.5 then
			return 0.45 + 0.55 * math.abs(math.sin(t * 50 + p * 9))
		end
		-- die Maske saugt der Stadt den Strom ab
		local saugt = rampe(t, LOESEN + 0.3 + 0.5 * p, LOESEN + 0.45 + 0.5 * p) * (1 - rampe(t, ZU - 0.1, ZU))
		return 1 - (0.62 + 0.3 * p) * saugt * (if math.sin(t * 37 + p * 50) > -0.6 then 1 else 0.6)
		end
		return flackern(rampe(t, KLICK + 0.75 + weit / 420 * 0.8 + 0.12 * p, KLICK + 1.0 + weit / 420 * 0.8 + 0.12 * p), p)
	end

	-- Der Weg des Spurts: quer über die Straße, von Wand zu Wand, dann den Turm hinauf
	local WEG: { { t: number, p: Vector3 } } = {
		{ t = LOS - 0.2, p = V(0, 0, 0) }, { t = LOS, p = V(0, 0, 0) }, { t = 4.78, p = V(-10, 3, -24) }, { t = 4.96, p = V(-43, 20, -42) }, { t = 5.22, p = V(42, 40, -78) }, { t = 5.44, p = V(-40, 52, -112) }, { t = WAND, p = V(-6, 66, -139.5) },
		{ t = 6.0, p = V(3, 158, -139.5) }, { t = 6.34, p = V(6, 236, -139) }, { t = GIPFEL + 0.12, p = V(3, 252, -114) }, { t = 6.85, p = V(0, 249, -100) }, { t = HIEB - 0.02, p = V(0, 244, -101) }, { t = HIEB + 0.12, p = V(0, 236, -106) }, { t = 7.7, p = V(0, 214, -96) },
		{ t = LANDUNG - 0.32, p = V(0, 120, -40) }, { t = LANDUNG, p = V(0, 0, 0) }, { t = 99, p = V(0, 0, 0) },
	}
	local function weg(t: number): Vector3
		local i = 1
		while i < #WEG - 1 and WEG[i + 1].t <= t do
			i += 1
		end
		local a, b = WEG[i], WEG[i + 1]
		local x = rampe(t, a.t, b.t)
		if i == 1 or i >= #WEG - 1 then
			return a.p:Lerp(b.p, x)
		end
		local va, vb = WEG[i - 1], WEG[math.min(i + 2, #WEG)]
		local ma = (b.p - va.p) / math.max(b.t - va.t, 0.01) * (b.t - a.t) * 0.42
		local mb = (vb.p - a.p) / math.max(vb.t - a.t, 0.01) * (b.t - a.t) * 0.42
		local x2, x3 = x * x, x * x * x
		return a.p * (2 * x3 - 3 * x2 + 1) + ma * (x3 - 2 * x2 + x) + b.p * (3 * x2 - 2 * x3) + mb * (x3 - x2)
	end
	local function laufDreh(t: number): CFrame -- Blickrichtung im Spurt
		if t < LOS or t > GIPFEL then
			return CFrame.identity
		end
		local d = weg(t + 0.03) - weg(t - 0.01)
		if d.Magnitude < 0.05 then
			return CFrame.identity
		end
		local q = CFrame.lookAt(V(0, 0, 0), d, if math.abs(d.Unit.Y) > 0.9 then V(0, 0, 1) else V(0, 1, 0))
		return CFrame.identity:Lerp(q.Rotation, rampe(t, LOS, LOS + 0.1) * (1 - rampe(t, GIPFEL - 0.12, GIPFEL)))
	end

	-- Doppelgänger: sechs Blöcke in der Haltung von damals
	local function haltung(t: number): { CFrame }
		local i = 1
		while POSEN[i + 1][1] <= t do
			i += 1
		end
		local a, b = POSEN[i], POSEN[i + 1]
		local x = weich(rampe(t, a[1], b[1]))
		local pa: Pose, pb: Pose = a[2], b[2]
		local function w(n: string): CFrame
			return grad(pa[n][1], pa[n][2], pa[n][3]):Lerp(grad(pb[n][1], pb[n][2], pb[n][3]), x)
		end
		local rumpf = C(0, 3 - mix(pa.tief[1], pb.tief[1], x), 0) * w("root")
		return {
			rumpf, rumpf * C(0, 1, 0) * w("kopf") * C(0, 0.5, 0),
			rumpf * C(1, 0.5, 0) * w("ra") * C(0.5, -0.5, 0), rumpf * C(-1, 0.5, 0) * w("la") * C(-0.5, -0.5, 0),
			rumpf * C(1, -1, 0) * w("rb") * C(-0.5, -1, 0), rumpf * C(-1, -1, 0) * w("lb") * C(0.5, -1, 0),
		}
	end
	local MASS = { V(2.04, 2.04, 1.04), V(1.24, 1.24, 1.24), V(1.03, 2.03, 1.03), V(1.03, 2.03, 1.03), V(1.03, 2.03, 1.03), V(1.03, 2.03, 1.03) }

	local function zeichneStadt(t: number)
		if not himmel then
			return
		end
		local st = stadtzeit(t)
		local digital = t > SCAN and t < SCANENDE
		local sterneAn = rampe(t, AUSFALL + 0.1, AUSFALL + 0.55) * (1 - rampe(t, KLICK + 1.1, KLICK + 1.7))
		himmel(basis, eins(880), 0, 0, if digital then RGB(2, 6, 20) else RGB(16, 12, 46):Lerp(RGB(18, 34, 92), sterneAn))
		for i, d in dunstring do
			local w = (i - 0.5) / #dunstring * 2 * math.pi
			local ort = V(math.sin(w) * 640, 230, math.cos(w) * 640 - 60)
			d(basis * CFrame.lookAt(ort, V(0, ort.Y, -60)), 350, 560, 1 - 0.92 * (if digital then 0 else strom(t, 380, 0.5)), 1, "x")
		end
		for i, s in sterne do
			s.f(basis * (s.ort + V(0, 0, -60)), 1.9 * s.g * (0.75 + 0.35 * math.sin(t * 5 + s.p)), 1 - sterneAn, i * 20)
		end
		for i, m in milch do
			local x = (i - 5) / 4
			m(basis * V(-120 + 420 * x, 430 - 130 * x * x + 24 * math.sin(i * 2.4), -540 + 60 * math.sin(i * 1.7)), 280, 1 - 0.75 * sterneAn, i * 67)
		end
		local mo = basis * (if t < LANDUNG then V(300, 490, -470) else V(0, 566, -470))
		local gm = if t < LANDUNG then 230 else 330
		mond[1](mo, gm * 2.6, if digital then 1 else 0.5, 0)
		mond[2](mo + V(0, 0, 1), gm, if digital then 1 else 0, 0)
		mond[3](mo + V(0, 0, 2), gm * 1.5, if digital then 1 else 0.8, 0)
		for _, h in stadt do
			local an = strom(t, h.weit, h.p)
			local cf, s = basis * h.cf, h.s
			local w = { if digital then 0.0 else 0, 0, 0, 0, 0 }
			for j = 1, #h.f do
				local eins_ = if j == 3 and math.sin(st * 1.7 + h.p * 30) > 0.93 then 0.2 else 1 -- hier und da geht ein Licht aus
				w[j + 1] = 1 - an * eins_
			end
			w[5] = 1 - an
			for j = 2, #h.f + 1 do
				if h.war[j] ~= w[j] then
					h.war[j] = w[j]
					h.f[j - 1](cf, s, w[j])
				end
			end
			if h.war[5] ~= w[5] then
				h.war[5] = w[5]
				h.l(cf, s, w[5])
			end
			if h.war[1] ~= (if digital then 1 else 0) then
				h.war[1] = if digital then 1 else 0
				h.k(cf, s, 0, 0, if digital then RGB(8, 14, 34) else (if h.d then WEISS else RGB(120, 112, 190)))
				if h.d then
					h.d(cf, s, if digital then 0 else 1)
				end
			end
		end
		for _, s in statisch do
			s.f(basis * s.cf, s.s or eins(1), 0)
		end
		for i, l in laternen do
			local an = strom(t, l.weit, (i * 0.37) % 1)
			if l.k then
				l.m(basis * l.cf, eins(1), 0)
				l.k(achse(basis * l.ort, basis * (l.ort + V(0, 14.2, 0))), 13, 14.2, 1 - 0.55 * an)
				l.b(basis * (C(l.ort) + V(0, 0.12, 0)), 26, 1 - 0.55 * an)
			else
				l.m(basis * l.cf, eins(0.1), 1)
				l.b(basis * (C(l.ort) + V(0, 0.06, 0)), 13, 1 - 0.7 * an)
			end
			l.l(basis * l.cf, eins(1), 1 - an)
		end
		for i, s in schilder do
			local an = strom(t, s.weit, s.p) * (if i % 7 == 3 and math.sin(st * 23) * math.sin(st * 9.1 + i) > 0.55 then 0.15 else 1)
			s.f(basis * s.cf * C(0, 0, -0.16 * s.b), s.b, s.h, 1 - 0.95 * an)
			if s.k then
				s.k(basis * s.cf, V(s.b * 0.52, s.h * 0.505, s.b * 0.5), 0)
			end
			if s.r then
				s.r(basis * s.cf * C(0, 0, -0.10 * s.b), V(s.b * 0.52, s.h * 0.505, s.b * 0.5), 1 - an)
			end
			if s.sp then
				s.sp(basis * s.sb, s.b * 1.5, 42, 1 - 0.62 * an)
			end
		end
		for _, s in tafeln do
			local an = strom(t, s.weit, s.p)
			s.f(basis * s.cf * C(0, 0, -0.5), s.b, s.h, 1 - 0.95 * an)
			if s.k then
				s.k(basis * s.cf, V(s.b * 0.52, s.h * 0.54, 2), 0)
			end
			if s.sp then
				s.sp(basis * s.sb, s.b * 0.8, 20, 1 - 0.5 * an)
			end
		end
		for i, a in augen do
			local an = strom(t, 60, 0.3 * i)
			local lid = if (st * 0.9 + i * 0.37) % 1.7 > 1.6 then 0.08 else 1 -- blinzelt
			a.k(basis * a.cf, V(28, 14.5, 4), 0)
			a.f(basis * a.cf * C(0, 0, -0.6), 52, 26 * lid, 1 - 0.95 * an)
		end
		for i, g in gleiter do
			local z = (g.z + st * g.v) % 420 - 300
			local ort = V(g.x + 2 * math.sin(st + i), g.y + 1.5 * math.sin(st * 1.3 + i * 2), if g.r > 0 then -z - 90 else z)
			local cf = basis * C(ort) * grad(0, if g.r > 0 then 0 else 180, 4 * math.sin(st + i))
			local nah = if t > WAND and t < 17.4 and math.abs(ort.Z + 150) < 60 then 1 else 0 -- kein Verkehr durch den Turm
			local weg_ = math.max(nah, if t > GIPFEL and t < 17.3 then 1 else 0, if math.abs(ort.Z + 170) < 34 then 1 else 0)
			g.m(cf, eins(g.g), weg_)
			g.l(cf, eins(g.g), math.max(weg_, if digital then 1 else 0))
			local hinten = cf * V(0, 0, 2.6 * g.g)
			g.a(achse(cf * V(0, 0, 24), hinten), 1.6 * g.g, 24, math.max(weg_, if digital then 1 else 0.35))
		end
		for i, k in koi do -- zwei Fische aus Licht kreisen über der Kreuzung
			local an = strom(t, 40, 0.2 * i) * (if t < GIPFEL then 1 else rampe(t, KLICK + 1.2, KLICK + 1.6))
			local a = st * 0.9 + (i - 1) * math.pi
			local r = 19
			local ort = V(math.sin(a) * r, 58 + 4 * math.sin(a * 2 + i), -52 + math.cos(a) * r)
			local vor = V(math.cos(a), 0.2 * math.cos(a * 2 + i), -math.sin(a))
			local cf = basis * CFrame.lookAt(ort, ort + vor) * grad(0, 9 * math.sin(st * 5), 18)
			local tr = 1 - an * (0.62 + 0.12 * math.sin(st * 31))
			k.m(cf, eins(3.0), tr)
			k.s1(cf * C(0, 0.75, 12.9) * grad(0, 26 * math.sin(st * 5 - 1), 0), eins(3.0), tr)
			k.sch(basis * ort, 58, 1 - 0.42 * an, 0)
			for j, c in k.code do
				local x = (st * 0.6 + j / 5) % 1
				c(cf * V(3 * math.sin(j * 9), 2 * math.cos(j * 5), 6 + 26 * x), 1.6 * (1 - x), 1 - an * (1 - x), 0)
			end
		end
	end

	local function zeichneRegen(t: number, mitte: Vector3)
		local r = stadtzeit(t)
		local an = mitBuehne and not (t > SCAN and t < SCANENDE) and (t < WAND or t > LANDUNG - 0.18) and not (t > AUSFALL and t < RUHE)
		for _, d in tropfen do
			local y = (d.y - r * d.v) % 34
			d.p.Transparency = if an then (if t > AUSFALL and t < KLICK + 1 then 0.72 else 0.45) else 1
			if an then
				d.p.CFrame = basis * C(mitte.X + d.x, y + 0.4 + math.max(mitte.Y - 14, 0), mitte.Z + d.z)
			end
		end
		for i, q in ringe do
			local x = (r * 1.9 + i * 0.37) % 1
			local n = math.floor(r * 1.9 + i * 0.37)
			local w = (n * 7 + i * 13) * 2.39996
			local ra = 4 + 22 * ((n * 0.31 + i * 0.17) % 1)
			q(basis * C(mitte.X + math.sin(w) * ra, 0.10, mitte.Z + math.cos(w) * ra - 4), 0.3 + 2.2 * x, if an and mitte.Y < 20 then 0.35 + 0.65 * x else 1)
		end
	end

	-- Katana: erst nur ein Griff, dann rastet Glied für Glied die Klinge ein
	local function zeichneSchwert(t: number, hand: CFrame, rumpf: CFrame)
		local scheide = rumpf * C(-1.16, -0.92, -0.75) * grad(104, -8, 0)
		schwert.scheide(scheide, eins(1), 0)
		schwert.schlicht(scheide, eins(1), if t > GRIFF or t > KLICK then 0 else 0.4)
		local inScheide = scheide * C(0, -0.93, 0)
		local cf = inScheide
		if t > 2.06 and t < KLICK then
			cf = inScheide:Lerp(hand, raus(rampe(t, 2.06, 2.2)))
			if t > KLICK - 0.14 then
				cf = hand:Lerp(inScheide, weich(rampe(t, KLICK - 0.14, KLICK - 0.02)))
			end
		end
		schwert.griff(cf, eins(1.05), 0)
		schwert.tsuba(cf, eins(1.05), 0)
		schwert.licht(cf, eins(1.05), if t > GRIFF then 0 else 0.6)
		local ziehtEin = rampe(t, RUHE + 0.35, KLICK - 0.18)
		local laenge = 0
		for i, g in schwert.glied do
			local t0 = GLIEDER + (i - 1) * 0.075
			local q = rampe(t, t0, t0 + 0.10)
			local da = q > 0 and t < KLICK and ziehtEin < 1 - (i - 1) / 8
			local e = 1 - raus(q)
			local ab = cf * C((if i % 2 == 0 then 1 else -1) * 1.1 * e, 0.8 * e, 0) * grad(0, 200 * e, 0)
			g.k(ab, eins(1.05), if da then 0 else 1)
			local blink = math.max(0, 1 - math.abs(t - t0 - 0.12) / 0.09)
			local brennt = t > 2.92
			g.s(ab, eins(1.05), if da then 0 else 1, 0, if blink > 0 then WEISS elseif brennt then nil else RGB(90, 120, 170))
			local mitteG = cf * V(0, (1.08 + 4.7 * (i - 0.5) / 8) * 1.05, 0)
			g.b(mitteG, 1.1 * blink + 0.05, 1 - 0.9 * blink, 0)
			for j, w in g.w do -- Würfel fliegen heran und werden zum Glied
				local x = rampe(t, t0 - 0.22 - 0.02 * j, t0 + 0.05)
				local a = i * 2 + j * 1.9
				w.Transparency = if x > 0 and x < 1 then 0 else 1
				if x > 0 and x < 1 then
					w.Size = eins(0.24 * (1 - 0.6 * x))
					w.CFrame = C(mitteG + V(math.sin(a) * 2.6, math.cos(a * 1.7) * 2.0, math.cos(a) * 2.6) * (1 - rein(x))) * grad(400 * x, a * 60, 200 * x)
				end
			end
			-- beim Zurückstecken lösen sich die Glieder wieder
			local z = rampe(ziehtEin, 1 - i / 8, 1 - (i - 1) / 8 + 0.02)
			if t > RUHE + 0.3 and z > 0 and z < 1 then
				g.b(mitteG, 0.5 + 1.0 * math.sin(math.pi * z), 0.1 + 0.8 * z, 45 * z)
			end
			if da then
				laenge = i
			end
		end
		local an = t > 2.95 and laenge > 0
		local puls = 0.85 + 0.15 * math.sin(t * 26)
		local unten_, spitze = cf * V(0, 0.95, 0), cf * V(0, (1.1 + 4.7 * laenge / 8) * 1.05, 0.2)
		local zuend = math.max(0, 1 - math.abs(t - 3.0) / 0.12)
		local lang = math.max((spitze - unten_).Magnitude, 0.2)
		schwert.aura(achse(unten_ - (spitze - unten_) * 0.08, spitze + (spitze - unten_) * 0.08), (1.05 + 2 * zuend) * puls, lang * 1.18, if an then 0.30 else 1)
		schwert.aura2(achse(unten_ - (spitze - unten_) * 0.10, spitze + (spitze - unten_) * 0.12), (2.1 + 3 * zuend) * puls, lang * 1.24, if an then 0.62 else 1)
		schwert.glanz(spitze, 0.9 + 6 * zuend + 0.3 * math.sin(t * 19), if an then 0.1 else 1, t * 40)
		local fern = rampe(t, HIEB - 0.2, HIEB) * (1 - rampe(t, LANDUNG - 0.2, LANDUNG)) -- aus der Ferne soll man die Klinge sehen
		schwert.schein(cf * V(0, 3, 0), 7 + 14 * zuend + 20 * fern, if an then 0.72 - 0.4 * zuend - 0.4 * fern else 1, 0)
		-- Klick
		local k = t - KLICK
		klickfunke(cf * V(0, 0.95, 0), 3.2 * (1 - rampe(k, 0, 0.3)) + 0.1, if k > -0.02 and k < 0.3 then 0.05 else 1, 30)
		local kx = rampe(k, 0, 0.42)
		klickring(CFrame.lookAt(cf * V(0, 0.95, 0), (workspace.CurrentCamera :: Camera).CFrame.Position), 0.5 + 9 * raus(kx), 0.5 + 9 * raus(kx), if kx > 0 and kx < 1 then kx else 1)
	end

	local function zeichneScan(t: number, kopf: Vector3)
		local x = rampe(t, SCAN, SCAN + 0.75)
		local an = t > SCAN and t < SCANENDE
		scanring(basis * C(0, 0.14, -40), 300, if an then 0.25 else 1)
		hexring(basis * C(0, 0.2, 0), 6 + 240 * raus(x), if an and x < 1 then 0.1 + 0.9 * x * x else 1)
		for i, w in scanwand do
			local f = (t * 0.9 + w.p) % 1
			w.f(basis * C(w.x, 4 + w.h * 0.5 + 5 * (1 - f), w.z), w.h * 0.5, w.h, if an then 0.45 + 0.5 * math.abs(f - 0.5) else 1)
		end
		local r = raus(rampe(t, SCAN - 0.05, SCAN + 0.25)) * (1 - rampe(t, SCANENDE - 0.1, SCANENDE))
		helm[1](kopf + basis.Rotation * V(0, 0, -1.2), 7.5 * r, if r > 0.02 then 0.35 else 1, t * 90)
		helm[2](kopf + basis.Rotation * V(0, 0, -1.6), 10.5 * r, if r > 0.02 then 0.6 else 1, -t * 60)
	end

	local function zeichneSpurt(t: number)
		local SCHRITT = 0.034
		for _, paar in { { band1, 0, 0.62, 2.6 }, { band2, 1, 0.80, 4.6 } } :: { { any } } do
			for i, k in paar[1] do
				local u = t - (i - 1) * SCHRITT - 0.01
				local s = math.max(u - SCHRITT, LOS)
				local da = u > LOS and t < LANDUNG + 0.12 and u < LANDUNG
				if da and u - s > 0.004 then
					local versatz = V(0, 3 + 0.9 * math.sin(u * 14 + paar[2] * 3), 0)
					local a, b = basis * (weg(s) + versatz), basis * (weg(u) + versatz)
					if (b - a).Magnitude > 0.05 then
						local q = (i - 1) / 44
						k(achse(a - (b - a) * 0.20, b + (b - a) * 0.20), paar[4] * (1 - 0.6 * q), (b - a).Magnitude * 1.4, math.min(paar[3] - 0.45 + 0.75 * q, 1))
					else
						k(CFrame.identity, 0.01, 0.01, 1)
					end
				else
					k(CFrame.identity, 0.01, 0.01, 1)
				end
			end
		end
		local ZEITEN = { 4.70, 4.86, 4.96, 5.09, 5.22, 5.33, 5.44, 5.60, 5.80, 6.02, 6.24 }
		for i, d in doppel do
			local z = ZEITEN[i]
			local x = rampe(t, z, z + 0.85)
			local da = x > 0 and x < 1
			local cf = if da then basis * C(weg(z) + V(0, 3, 0)) * laufDreh(z) * C(0, -3, 0) else CFrame.identity
			local h = if da then haltung(if i % 2 == 0 then LOS + 0.2 else LOS + 0.05) else {}
			for j, p in d do
				p.Transparency = if da then 0.30 + 0.70 * x else 1
				if da then
					p.Size = MASS[j]
					p.CFrame = cf * h[j]
				end
			end
		end
		local ORTE: { { t: number, p: Vector3, d: number } } = { { t = 4.96, p = V(-44.5, 22, -42), d = 90 }, { t = 5.22, p = V(44, 42, -78), d = -90 }, { t = 5.44, p = V(-44, 54, -112), d = 90 }, { t = WAND, p = V(-6, 66, -141.6), d = 0 }, { t = 5.70, p = V(-4, 84, -141.6), d = 0 }, { t = 5.78, p = V(-1, 102, -141.6), d = 0 }, { t = 5.86, p = V(1, 121, -141.6), d = 0 }, { t = 5.94, p = V(2, 141, -141.6), d = 0 }, { t = 6.02, p = V(3, 162, -141.6), d = 0 }, { t = 6.10, p = V(4, 181, -141.6), d = 0 }, { t = 6.18, p = V(5, 200, -141.6), d = 0 }, { t = 6.26, p = V(5, 219, -141.6), d = 0 }, { t = 6.34, p = V(6, 236, -141.6), d = 0 } }
		for i, r in tritte do
			local o = ORTE[i]
			local x = if o then rampe(t, o.t, o.t + 0.55) else 0
			local da = x > 0 and x < 1
			local cf = if o then basis * C(o.p) * grad(0, o.d, 0) else CFrame.identity
			r.a(cf, eins(math.max(2 + 9 * raus(x), 0.1)), if da then x else 1)
			r.b(cf * grad(0, 0, 30), eins(math.max(1 + 5 * raus(x), 0.1)), if da then x else 1)
			for j, s in r.s do
				local a = j * 2.39996 + i
				local ra = 2 + 12 * raus(x)
				s(cf * V(math.sin(a) * ra, math.cos(a) * ra - 14 * x * x, 1 + 9 * x), 1.3 * (1 - x) + 0.05, if da then 0.05 + x * x else 1, j * 40 + 300 * x)
			end
		end
		local w = rampe(t, LOS, LOS + 0.28)
		wucht(basis * V(0, 8, 2), 5 + 18 * raus(w), if w > 0 and w < 1 then 0.1 + 0.9 * w else 1, 20)
	end

	-- Der Turm: ein Schnitt, dann rutscht die obere Hälfte ab und löst sich auf
	local RUTSCH = V(-1, -0.62, 0).Unit
	local function turmOben(t: number): CFrame
		local x = math.max(t - GLEITEN, 0)
		local s = 5 * x + 16 * x * x
		local k = math.max(t - 9.55, 0)
		return C(TURM + RUTSCH * math.min(s, 62) + V(0, -10 * k * k, 16 * k * k)) * grad(16 * k * k, 0, 9 * k * k)
	end
	local function zeichneTurm(t: number)
		if not mitBuehne and t < WAND - 0.2 then
			return
		end
		local da = mitBuehne or (t > WAND - 0.2 and t < 16.6)
		local tr = if da then 0 else 1
		local digital = t > SCAN and t < SCANENDE
		local an = strom(t, 110, 0.1)
		local unten_ = basis * C(TURM)
		local oben_ = basis * turmOben(t)
		local weg_ = if t < LOESEN then 0 else rampe(t, LOESEN + 0.15, LOESEN + 0.75)
		for i, h in halb do
			local cf = if i == 1 then unten_ else oben_
			local w = if i == 1 then tr else math.max(tr, weg_)
			local lichtAn = an * (if i == 2 and t > GLEITEN then (if math.sin(t * 41) * math.sin(t * 23) > -0.2 then 1 else 0.1) * (1 - weg_) else 1)
			h.k(cf, eins(1), w, 0, if digital then RGB(8, 14, 34) else WEISS)
			h.a(cf, eins(1), math.max(w, 1 - lichtAn))
			h.b(cf, eins(1), math.max(w, 1 - lichtAn))
			h.c(cf, eins(1), math.max(w, 1 - lichtAn * (if math.sin(t * 3) > 0.9 then 0.3 else 1)))
			h.l(cf, eins(1), math.max(w, if digital then 0 else 1 - lichtAn))
		end
		-- die Schnittlinie
		local sx = rampe(t, HIEB + 0.02, HIEB + 0.16)
		local s2 = rampe(t, HIEB + 0.1, HIEB + 0.5)
		for i, h in hiebe do
			local k = ({ 118, 134, 104 })[i]
			h(basis * CFrame.lookAt(TURM + V(0, -18, 48 - i), TURM + V(0, -18, 200)) * grad(0, 0, -31.8) * C(0, -k * 0.12, 0), k * 1.2, k * 0.55 * (0.55 + 0.45 * sx), if sx > 0 and s2 < 1 then 0.05 + 0.95 * s2 else 1, sx, "x")
		end
		local gl = if t < HIEB + 0.1 then 0 elseif t < GLEITEN then 0.55 + 0.45 * math.sin(t * 38) ^ 2 else 1
		local nachlass = rampe(t, 13.0, 14.6)
		for i, s in strich do
			local a, b = basis * (TURM + V(-27 * 1.03, -27 * 0.62 * 1.03, 28.4)), basis * (TURM + V(27 * 1.03, 27 * 0.62 * 1.03, 28.4))
			local ganz = a:Lerp(b, 0.5)
			local lang = 1.35 * sx
			if sx > 0 and t < GLEITEN + 0.5 then
				s(achse(ganz - (b - a) * lang / 2, ganz + (b - a) * lang / 2), ({ 1.6, 5, 11 })[i] * (0.6 + 0.6 * gl), (b - a).Magnitude * lang, 1 - ({ 1, 0.8, 0.5 })[i] * gl * (1 - rampe(t, GLEITEN + 0.2, GLEITEN + 0.5)))
			else
				s(CFrame.identity, 0.01, 0.01, 1)
			end
		end
		turm.glut(unten_, eins(1), if t > GLEITEN and nachlass < 1 and da then nachlass else 1)
		turm.glut2(oben_, eins(1), if t > GLEITEN and da then weg_ else 1)
		turm.schein(basis * (TURM + V(0, 4, 20)), 110, if t > GLEITEN and nachlass < 1 then 0.45 + 0.55 * nachlass else 1, 0)
		for i, f in stoerung do
			local n = math.floor(t * 24)
			local los = t > HIEB + 0.3 and t < LANDUNG - 0.18 and (n * 7 + i * 3) % 5 < 2
			f(basis * C(TURM + V(14 * math.sin(n * 3.1 + i * 2), 30 * math.sin(n * 1.7 + i), 32 + i)) * grad(0, 180, 0), 70, 60, if los then 0.35 else 1)
		end
		for _, b in brocken do
			local x = ((t - GLEITEN) * 0.9 + b.p) % 1
			local los = t > GLEITEN + 0.05 and t < LOESEN + 0.4
			b.f(basis * (TURM + V(b.x - 6 * x, b.x * 0.62 + b.h * x - 60 * x * x, b.z + b.v * x * 0.6)), 4.2 * (1 - x) + 0.2, if los then x * x else 1, 400 * x)
		end
	end

	-- Aus den Trümmern des Turms wird eine Maske
	local function maskenLage(t: number): (CFrame, number, number) -- Lage, Größe, Maul (Grad)
		local steht = V(0, 53 + 1.6 * math.sin(t * 2.2), -98)
		local k = 30
		local s = rampe(t, STURZ - 0.18, STURZ + 0.12)
		local f = rein(rampe(t, STURZ + 0.02, ZU))
		local ort = steht + V(0, 16 * weich(s) * (1 - f), 6 * weich(s))
		ort = ort:Lerp(V(0, 13, FERN - 1), f)
		local neig = 10 * weich(s) * (1 - f) - 12 * weich(s) + 84 * f
		local bruell_ = weich(rampe(t, MASKE + 0.12, MASKE + 0.32)) * (1 - 0.45 * rampe(t, MASKE + 0.75, STURZ - 0.2))
		local maul = 9 + 30 * bruell_ + 22 * weich(s) * (1 - rampe(t, ZU - 0.06, ZU + 0.01))
		if t > ZU - 0.05 then
			maul = mix(maul, 0, rampe(t, ZU - 0.05, ZU))
		end
		return C(ort) * grad(neig, 0, 0), k, maul
	end
	local function zeichneMaske(t: number)
		local lage, k, maul = maskenLage(math.min(t, ZU + 0.02))
		local cf = basis * lage
		local weg_ = rampe(t, ZU + 0.02, ZU + 0.16)
		for i, w in wuerfel do
			local a0 = LOESEN + 0.05 + w.t0 * 0.75
			local x = rampe(t, a0, a0 + 0.62)
			local p = w.p
			local da = x > 0 and t < MASKE + 0.05
			p.Transparency = if da then (if x >= 1 and t > MASKE - 0.05 then rampe(t, MASKE - 0.05, MASKE + 0.05) else 0) else 1
			if da then
				local von = turmOben(math.min(t, a0)) * w.von
				local nach = lage * (w.nach * k)
				local e = weich(x)
				local um = math.sin(math.pi * x)
				local dr = w.w + 5 * x
				local ort = von:Lerp(nach, e) + V(math.sin(dr) * w.r, 10, math.cos(dr) * w.r) * um
				p.Size = eins(w.g * (1 + 0.8 * um))
				p.CFrame = basis * C(ort) * grad(x * 500 + i * 40, i * 77, 300 * x)
			end
		end
		local stoer = math.exp(-math.max(t - MASKE, 0) * 5) * 5 + (if math.floor(t * 13) % 5 == 0 and t < STURZ then 1.4 else 0) + 7 * rampe(t, ZU, ZU + 0.1)
		for i, s in maske.teile do
			local t0 = MASKE - 0.50 + (i - 1) * 0.065
			local q = rampe(t, t0, t0 + 0.12)
			local n = math.floor(t * 30)
			local da = q > 0 and weg_ < 1
			local seite = if i % 2 == 0 then 1 else -1
			local dx = seite * 60 * (1 - raus(q)) + stoer * math.sin(n * 12.9 + i * 7.3)
			local ab = cf * C(dx, 0, 0)
			local tr = if da then weg_ else 1
			s.m(ab, eins(k), tr)
			if s.h then
				s.h(ab, eins(k), tr)
			end
			local an = t > MASKE + 0.02 and (t > MASKE + 0.22 or n % 2 == 0)
			s.g(ab, eins(k), if da and an then weg_ else 1, 0, if t < MASKE + 0.4 and n % 3 == 0 then CYAN else RGB(255, 214, 110))
		end
		local kq = rampe(t, MASKE - 0.56, MASKE - 0.42)
		local kcf = cf * C(0, 40 * (raus(kq) - 1), 0) * C(0, -0.12 * k, -0.15 * k) * grad(maul, 0, 0) * C(0, 0.12 * k, 0.15 * k)
		maske.kiefer(kcf, eins(k), if kq > 0 and weg_ < 1 then weg_ else 1)
		maske.kzahn(kcf, eins(k), if kq > 0 and weg_ < 1 and t > MASKE then weg_ else 1)
		local gl = rampe(t, MASKE, MASKE + 0.15) * (1 - weg_)
		maske.schein(cf * V(0, 0.4 * k, -0.2 * k), 120, 1 - 0.5 * gl, 0)
		for i, a in maske.augen do
			local s = if i == 1 then 1 else -1
			a(cf * V(s * 0.42 * k, 0.55 * k, 0.80 * k), 15 + 26 * math.exp(-math.max(t - MASKE - 0.2, 0) * 6) * gl + 3 * math.sin(t * 30), 1 - 0.8 * gl, 0)
		end
		for i, r in maske.schall do -- Schallwellen aus dem Maul
			local x = rampe(t, MASKE + 0.16 + 0.10 * i, MASKE + 0.75 + 0.10 * i)
			r(cf * C(0, -0.3 * k, 0.8 * k + 70 * x) * grad(0, 180, 0), 12 + 120 * x, 12 + 120 * x, if x > 0 and x < 1 then 0.35 + 0.65 * x else 1)
		end
	end

	local function zeichneEinschlag(t: number)
		local e = t - ZU
		local m = basis * C(0, 0.25, FERN)
		blitz(m * V(0, 8, 0), 130, if e > 0 and e < 0.26 then 0.1 + 0.9 * e / 0.26 else 1, 0)
		strahlenE(m * V(0, 8, 0), 110 + 260 * math.max(e, 0), if e > 0 and e < 0.5 then 0.15 + 0.85 * e / 0.5 else 1, 14)
		for i, w in wellen do
			local x = rampe(e, 0.05 * (i - 1), 0.85 + 0.12 * i)
			w(m * C(0, 0.06 * i, 0), 10 + ({ 250, 180, 300, 130 })[i] * raus(x), if x > 0 and x < 1 then 0.05 + 0.95 * x * x else 1)
		end
		for _, b in anzeige do
			local x = rampe(e, 0.03 + (b.r - 27) * 0.012, 0.2 + (b.r - 27) * 0.012)
			local puls = 0.35 + 0.65 * math.abs(math.sin(t * 9 + b.n * 1.3) * math.sin(t * 5.3 + b.n * 0.7))
			local h = (if b.r < 30 then 40 else 27) * schwung(x) * puls * (1 - rampe(t, AUSFALL - 0.45, AUSFALL + 0.05))
			local da = x > 0 and h > 0.3
			b.p.Transparency = if da then 0.05 else 1
			if da then
				b.p.Size = V(if b.r < 30 then 2.6 else 2.2, math.max(h, 0.1), 1.2)
				b.p.CFrame = m * C(math.sin(b.a) * b.r, h / 2, math.cos(b.a) * b.r) * grad(0, math.deg(b.a), 0)
			end
		end
		for _, s in splitter do
			local x = rampe(e, 0, 1.35)
			local da = x > 0 and x < 1
			s.p.Transparency = if da then 0 else 1
			if da then
				local z = e
				s.p.Size = eins(s.g * (1 - x * 0.7))
				s.p.CFrame = m * C(math.sin(s.a) * s.v * z, math.max(3 + s.h * z - 46 * z * z, 0.3), math.cos(s.a) * s.v * z) * grad(s.d * z, s.d * 0.7 * z, 0)
			end
		end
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
			local angst = 26 * weich(rampe(t, LOESEN, LOESEN + 0.5))
			local weg_ = 5 * weich(rampe(t, MASKE + 0.2, MASKE + 0.7))
			local e = math.max(t - ZU, 0)
			local cf = welt * C(s.X, s.Y + 1.6 * raus(rampe(e, 0.1, 0.8)) + 0.25 * math.sin(t * 1.7 + k.n), s.Z + weg_) * s.Rotation * grad(angst + 8 * math.sin(k.n) * rampe(e, 0.1, 0.8), 0, 16 * math.sin(k.n * 2.1) * rampe(e, 0.1, 0.8))
			local x = rampe(t, KLICK + 0.03 + 0.05 * k.n, KLICK + 0.95 + 0.05 * k.n)
			local digital = (t > SCAN and t < SCANENDE) or e > 0.05
			local da = x < 0.08
			for i, q in k.teile do
				local kopie: BasePart = q[2]
				kopie.Transparency = if da then (q[1] :: BasePart).Transparency else 1
				if da then
					local n = math.floor(t * 14 + k.n)
					local ruck = if e > 0 and (n + i) % 6 == 0 then 0.35 * math.sin(n * 5) else 0 -- Bildstörung
					kopie.CFrame = cf * C(ruck, 0, 0) * q[3]
					kopie.Material = if digital then NEON else (q[1] :: BasePart).Material
					kopie.Color = if not digital then (q[1] :: BasePart).Color elseif x > 0 then WEISS elseif e > 0 then (if i % 2 == 0 then RGB(28, 78, 150) else RGB(120, 24, 100)) else (if i % 2 == 0 then RGB(150, 24, 60) else RGB(255, 60, 90))
				end
			end
			k.schatten(welt * C(s.X, 0.3, s.Z), 5, if da then 0.4 else 1)
			-- Zielkreuze rasten ein
			local z = rampe(t, SCAN + 0.30 + 0.09 * k.n, SCAN + 0.42 + 0.09 * k.n)
			k.ziel(cf.Position, mix(26, 8.5, raus(z)), if z > 0 and t < SCANENDE + 0.15 then 0.05 else 1, 90 * (1 - raus(z)), nil, if z >= 1 then RGB(255, 70, 90) else GELB)
			for j, b in k.pixel do
				local w = j * 2.39996 + k.n
				local h = ((j * 0.37) % 1) * 5 - 2.5
				local r = 0.8 + 7 * raus(x) * (0.4 + (j * 0.61) % 1)
				b(cf.Position + V(math.sin(w) * r, h + (12 + 9 * ((j * 0.23) % 1)) * x * x, math.cos(w) * r), 1.5 * (1 - 0.7 * x), if x > 0 and x < 1 then x * x else 1, 0)
			end
		end
	end

	-- Kamera im Spurt: dicht hinter der Lichtspur
	local function jagd(t: number, hoch: boolean): (CFrame, number)
		local p = weg(t - 0.10) + V(0, 4, 0)
		local z = weg(t + 0.06) + V(0, 3, 0)
		local innen = V(-p.X * 0.35, 5.5, 15)
		local cf = CFrame.lookAt(p + innen, z:Lerp(p, 0.25))
		cf *= grad(0, 0, math.clamp((weg(t + 0.05).X - weg(t - 0.05).X) * -1.1, -24, 24))
		cf *= CFrame.Angles(math.sin(t * 71) * 0.008, math.sin(t * 59) * 0.008, 0)
		return cf, if hoch then 104 else 92
	end

	local function zeichne(t: number)
		local digital = t > SCAN and t < SCANENDE
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local lage, fov = kamera(t, hochkant)
			if t > LOS + 0.04 and t < WAND then
				lage, fov = jagd(t, hochkant)
			end
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < GRIFF)
		end
		local ort = weg(t)
		-- im Spurt zeigt die Figur in Laufrichtung
		posiere(gelenke, t, ort)
		local rumpfTeil = (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart")) :: BasePart
		local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")) :: BasePart
		local pin = posiere({}, t, ort)
		zeichneStadt(t)
		zeichneTurm(t)
		zeichneRegen(t, V(ort.X, ort.Y, ort.Z - 6))
		local kopfT = char:FindFirstChild("Head") :: BasePart?
		zeichneScan(t, if kopfT then kopfT.CFrame.Position else basis * V(0, 4.6, 0))
		zeichneSchwert(t, hand.CFrame * C(0, if hand.Name == "Right Arm" then -0.95 else -0.1, 0) * grad(-90, 0, 0) * pin, rumpfTeil.CFrame)
		zeichneSpurt(t)
		zeichneMaske(t)
		zeichneEinschlag(t)
		zeichnePuppen(t)
		local unten_ = ort.Y < 0.5
		schatten(basis * C(0, 0.3, 0), 6, if unten_ then 0.4 else 1)
		schimmer(basis * C(0, 0.34, 0), 9, if unten_ and t > 2.95 and t < KLICK then 0.72 else 1)

		if eigene and cc then
			local dunkel = rampe(t, AUSFALL, AUSFALL + 0.7) * (1 - rampe(t, KLICK + 0.8, KLICK + 1.6))
			if mitBuehne then
				Lighting.Brightness = if digital then 0.5 else mix(1.5, 1.1, dunkel)
				Lighting.Ambient = if digital then RGB(60, 90, 140) else RGB(108, 100, 168):Lerp(RGB(72, 88, 150), dunkel)
				Lighting.OutdoorAmbient = if digital then RGB(60, 90, 140) else RGB(124, 112, 186):Lerp(RGB(80, 98, 164), dunkel)
				Lighting.ColorShift_Top = if digital then RGB(0, 20, 50) else RGB(36, 6, 60):Lerp(RGB(0, 14, 50), dunkel)
			end
			local hell, kontrast, satt = 0, 0.14, 0.22
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { 2.95, 0.14, 9 }, { SCAN, 0.30, 8 }, { LOS, 0.20, 8 }, { HIEB + 0.05, 0.30, 7 }, { LANDUNG, 0.14, 7 }, { MASKE + 0.2, 0.16, 5 }, { ZU + 0.04, 0.22, 5 }, { KLICK, 0.12, 10 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			-- Bildstörungen: Farbe kippt für einzelne Bilder
			for _, b in { { SCAN - 0.03, RGB(120, 255, 255) }, { SCANENDE, RGB(255, 140, 220) }, { MASKE, RGB(255, 90, 130) }, { ZU, RGB(255, 120, 200) }, { ZU + 0.05, RGB(120, 240, 255) }, { AUSFALL - 0.12, RGB(255, 140, 220) } } :: { { any } } do
				local e = t - b[1]
				if e >= 0 and e < 0.035 then
					kontrast, satt, ton = 1.6, -0.7, b[2]
				end
			end
			if t >= HIEB + 0.12 and t < HIEB + 0.17 then -- der Schnitt: für einen Moment ist alles negativ dunkel
				hell, kontrast, satt, ton = -0.12, 2.2, -1, RGB(150, 240, 255)
			end
			hell -= 0.02 * dunkel
			local aus = rampe(t, DAUER - 0.34, DAUER - 0.10) -- wie ein alter Bildschirm, der ausgeht
			hell += 0.6 * aus
			cc.Brightness = hell
			cc.Contrast = kontrast
			cc.Saturation = satt
			cc.TintColor = ton
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			local bh = (if hochkant then 0 else 0.08) * weich(rampe(t, 0, 0.5))
			bh = mix(bh, 0.497, rein(aus)) + 0.004 * rampe(t, DAUER - 0.10, DAUER - 0.04)
			if oben and unten then
				oben.Size = UDim2.fromScale(1, bh)
				unten.Size = UDim2.fromScale(1, bh)
			end
		end
	end

	local start = os.clock()
	local name = "Neonklinge" .. tostring(start)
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
			warn("Neonklinge:", fehler)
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
		warn("Neonklinge konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (Steuerkreuz runter) und Knopf auf dem Handy
ContextActionService:BindAction("Neonklinge", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.DPadDown)
ContextActionService:SetTitle("Neonklinge", "Neon")
