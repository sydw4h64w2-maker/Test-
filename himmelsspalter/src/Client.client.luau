--!strict
-- Himmelsspalter (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(6, 8, 16) -- Kontur
local GLUTROT = RGB(120, 214, 255) -- Kontur, wenn etwas glüht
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
	klinge1 = 0.018, klinge2 = 0.018, klinge3 = 0.018, klinge4 = 0.018, klinge5 = 0.018, beschlag = 0.020, griff = 0.018,
	fels = 0.05, insel = 0.09, klippe1 = 0.008, klippe2 = 0.008, klippe3 = 0.008, stein1 = 0.05, stein2 = 0.05, stein3 = 0.05,
}
local GLANZ: { [string]: boolean } = { krone1 = true, krone2 = true, tropfen = true, kammschaum = true, kamm = true } -- einfarbig, aber beleuchtet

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
			p.Reflectance = if textur == "gold" then 0.14 elseif textur == "klinge" then 0.22 elseif textur == "basalt" then 0.05 else 0 -- Metall spiegelt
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
local ZIEHEN, BLITZ = 3.0, 3.9 -- Schwert aus dem Fels, der Blitz schlägt ein
local WACHS, DURCH = 4.65, 5.5 -- die Klinge wächst, stößt durch die Wolken
local WEIT, HOLT = 6.4, 7.3 -- Totale, Ausholen
local HIEB, SCHNITT = 7.7, 8.1 -- der Hieb
local SPALT = 8.75 -- der Himmel geht auf
local RINGE, REGEN = 11.0, 12.3 -- Runenkreise, Schwertregen
local GROSS = 13.45 -- das große Schwert fällt
local RUHE, SCHLUSS = 15.9, 17.3
local FERN = -CFG.ENTFERNUNG
local SEE, DECKE = -15, 158 -- Höhe von Meer und Wolken
local KLINGE = 1.15 -- Größe des Schwerts

-- Posen: Winkel in Grad (x,y,z). Arm: x=90 zeigt nach vorne, x=180 nach oben, z zur Seite. pin: Schwert gegen den Arm.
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
local WARTEN = pose({ root = { 0, 0, 0 }, ra = { -6, 0, 10 }, la = { -4, 0, -10 }, rb = { 0, 0, 6 }, lb = { 0, 0, -6 }, kopf = { -12, 0, 0 } })
local GREIFEN = pose({ root = { -8, 0, 0 }, ra = { 104, 0, -18 }, la = { 14, 0, -22 }, rb = { 16, 0, 6 }, lb = { -18, 0, -6 }, kopf = { -6, 0, 0 }, vor = { 0.5 }, tief = { 0.1 } })
local ZERREN = pose({ root = { -18, 0, 0 }, ra = { 92, 0, -16 }, la = { 88, 0, 20 }, rb = { 34, 0, 10 }, lb = { -10, 0, -10 }, kopf = { -10, 0, 0 }, vor = { 0.5 }, tief = { 0.45 } })
local HOCH = pose({ root = { 8, -14, 0 }, ra = { 172, 0, 8 }, la = { 20, 0, -44 }, rb = { 6, 0, 10 }, lb = { -8, 0, -10 }, kopf = { 26, 0, 0 } })
local HALTEN = pose({ root = { 12, 0, 0 }, ra = { 178, 0, -6 }, la = { 176, 0, 8 }, rb = { 14, 0, 14 }, lb = { -16, 0, -14 }, kopf = { 28, 0, 0 }, tief = { 0.25 } })
local AUSHOLEN = pose({ root = { 22, 0, 0 }, ra = { 196, 0, -8 }, la = { 194, 0, 10 }, rb = { 26, 0, 12 }, lb = { -30, 0, -12 }, kopf = { 14, 0, 0 }, tief = { 0.35 }, vor = { -0.4 } })
local HAUEN = pose({ root = { -30, 0, 0 }, ra = { 112, 0, -10 }, la = { 110, 0, 12 }, rb = { 62, 0, 10 }, lb = { -24, 0, -12 }, kopf = { 28, 0, 0 }, tief = { 0.95 }, vor = { 1.3 }, pin = { 0, 0, 0 } })
local NACH = pose({ root = { -10, -26, 0 }, ra = { 34, 0, 26 }, la = { 8, 0, -20 }, rb = { 18, 0, 10 }, lb = { -16, 0, -10 }, kopf = { 12, 26, 0 }, tief = { 0.15 } })
local RUFEN = pose({ root = { 6, 0, 0 }, ra = { 30, 0, 40 }, la = { 150, 0, -30 }, rb = { 8, 0, 9 }, lb = { -8, 0, -9 }, kopf = { 28, 0, 0 } })
local BEFEHL = pose({ root = { -12, 16, 0 }, ra = { 34, 0, 34 }, la = { 86, 0, -6 }, rb = { 26, 0, 9 }, lb = { -24, 0, -9 }, kopf = { 4, -14, 0 }, tief = { 0.2 } })
local STEMMEN = pose({ root = { -16, 0, 0 }, ra = { 40, 0, 30 }, la = { 110, 0, 20 }, rb = { 34, 0, 10 }, lb = { -34, 0, -10 }, kopf = { 4, 0, 0 }, tief = { 0.4 } })
local BLICKEN = pose({ root = { 0, 0, 0 }, ra = { 6, 0, 14 }, la = { -2, 0, -10 }, rb = { 0, 0, 6 }, lb = { 0, 0, -6 }, kopf = { 14, 0, 0 } })
local STUETZEN = pose({ root = { 0, 0, 0 }, ra = { 88, 0, -24 }, la = { 88, 0, 24 }, rb = { 0, 0, 8 }, lb = { 0, 0, -8 }, kopf = { -10, 0, 0 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.35, WARTEN }, { GRIFF, GREIFEN }, { 2.5, ZERREN }, { ZIEHEN, ZERREN }, { ZIEHEN + 0.22, HOCH }, { 4.4, HOCH }, { WACHS, HALTEN }, { HOLT, HALTEN }, { HIEB - 0.05, AUSHOLEN }, { HIEB + 0.24, HAUEN }, { SCHNITT + 0.35, HAUEN }, { SPALT, NACH }, { 10.8, NACH },
	{ RINGE + 0.3, RUFEN }, { REGEN - 0.1, RUFEN }, { REGEN + 0.08, BEFEHL }, { 13.3, BEFEHL }, { 13.6, RUFEN }, { ZU - 0.1, RUFEN }, { ZU, STEMMEN }, { 15.3, STEMMEN }, { RUHE, BLICKEN }, { SCHLUSS - 0.1, BLICKEN }, { SCHLUSS + 0.3, STUETZEN }, { 99, STUETZEN },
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
	{ 0, 1.05, V(56, -6, 58), V(24, 1.5, 26), V(-6, 12, -30), V(0, 4, -4), 74, 62, { 1.05, 1 } },
	{ 1.05, GRIFF + 0.06, V(-4.2, 1.2, -9.2), V(-3.2, 1.9, -7.6), V(0.4, 3.5, 0), V(0.2, 4.0, -0.6), 62, 54, { 1.25, 0.8 } },
	{ GRIFF + 0.06, 2.72, V(3.6, 1.0, -8.0), V(3.0, 4.6, -8.0), V(0.4, 1.8, -2.7), V(0.2, 5.0, -2.7), 46, 50, { 1.25, 1 } },
	{ 2.72, BLITZ - 0.05, V(4.5, 0.7, -9.5), V(6, 0.6, -11), V(0, 3.6, -1), V(0.8, 8.5, 0), 66, 74, { 1.2, 0.8 } },
	{ BLITZ - 0.05, WACHS, V(-9, 1.2, -13), V(-6.5, 0.8, -10.5), V(1, 9.5, 0), V(1, 11.5, 0), 72, 80, { 1.1, 0.8 } },
	{ WACHS, 5.62, V(15, 22, 20), V(26, 214, 58), V(0, 52, 0), V(0, 196, 0), 82, 84, { 1.0, 1 } },
	{ 5.62, WEIT, V(66, 216, 118), V(96, 226, 142), V(0, 226, -20), V(0, 244, -30), 70, 66, { 1.15, 1 } },
	{ WEIT, HOLT, V(34, 3.0, -172), V(26, 2.2, -160), V(0, 62, 0), V(0, 74, 0), 80, 84, { 1.1, 1 } },
	{ HOLT, HIEB + 0.05, V(4.6, 1.6, 12), V(3.2, 1.2, 9.5), V(0, 9, -14), V(0, 11, -10), 80, 88, { 1.1, 1 } },
	{ HIEB + 0.05, SCHNITT, V(-74, 26, 40), V(-84, 34, 26), V(0, 70, -60), V(0, 10, -110), 88, 82, { 1.05, 1 } },
	{ SCHNITT, SPALT, V(3.0, 2.0, -11.5), V(2.6, 2.2, -10.2), V(0, 2.9, 0), V(0, 3.0, 0), 44, 40, { 1.35, 0.8 } },
	{ SPALT, 10.15, V(0, 6, 26), V(0, 12, 58), V(0, 62, -170), V(0, 70, -170), 92, 88, { 1.0, 1 } },
	{ 10.15, RINGE, V(48, -26, 34), V(44, -10, 2), V(6, 14, -140), V(2, 34, -140), 84, 88, { 1.0, 1 } },
	{ RINGE, REGEN, V(16, 1.5, -40), V(7, 2, -44), V(0, 110, -72), V(0, 120, -66), 88, 98, { 1.0, 1 } },
	{ REGEN, GROSS, V(58, 12, -4), V(46, 17, -14), V(0, 13, -62), V(0, 20, -62), 72, 74, { 1.2, 1 } },
	{ GROSS, 14.3, V(30, 5, 44), V(22, 3.5, 24), V(0, 92, -62), V(0, 34, -62), 84, 88, { 1.1, 1 } },
	{ 14.3, RUHE, V(-34, 74, 66), V(-52, 88, 92), V(0, 6, -62), V(0, 34, -62), 78, 80, { 1.15, 1 } },
	{ RUHE, SCHLUSS, V(3, 2.4, 10), V(0, 5.6, 21), V(0, 22, -200), V(0, 42, -200), 72, 72, { 1.05, 1 } },
	{ SCHLUSS, 99, V(-9.4, 2.0, -8.8), V(-5.8, 6.3, -7.6), V(0.4, 3.6, -1), V(0.1, 4.1, -1.5), 56, 48, { 1.35, 0.8 } },
}
local STOESSE = { { 0.35, 0.5, 6 }, { ZIEHEN, 1.6, 5 }, { BLITZ, 3.6, 4 }, { WACHS, 1.8, 2 }, { DURCH, 1.5, 4 }, { HIEB + 0.12, 2.0, 5 }, { SPALT, 3.0, 1.6 }, { REGEN + 0.15, 1.2, 1.2 }, { ZU, 5.0, 3 }, { ZU + 1.0, 1.4, 3 }, { SCHLUSS + 0.32, 0.6, 8 } }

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
	local w = 0.5 * rampe(t, WACHS, HOLT) * (if t < HIEB then 1 else 0) + 0.7 * rampe(t, GROSS, ZU) * (if t < ZU then 1 else 0)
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
	{ 0.35, KNALL_TON, 0.8, 0.7 }, { GRIFF, KLICK_TON, 0.6, 1.4 }, { ZIEHEN, WUSCH_TON, 1.5, 1.2 }, { BLITZ, KNALL_TON, 1.4, 1.6 }, { WACHS, WUSCH_TON, 0.6, 1.4 }, { DURCH, KNALL_TON, 0.8, 0.8 }, { HIEB, WUSCH_TON, 0.8, 1.8 }, { SCHNITT, KLICK_TON, 0.4, 2 }, { SPALT, KNALL_TON, 0.45, 2 },
	{ RINGE, WUSCH_TON, 0.7, 0.8 }, { REGEN + 0.2, KNALL_TON, 1.7, 0.7 }, { REGEN + 0.5, KNALL_TON, 1.6, 0.7 }, { REGEN + 0.8, KNALL_TON, 1.8, 0.7 }, { GROSS, WUSCH_TON, 0.6, 1.4 }, { ZU, KNALL_TON, 0.4, 2 }, { SCHLUSS + 0.32, KNALL_TON, 1.8, 0.6 },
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
	meine.Name = "HimmelsspalterEffekte"
	buehne = meine
	local ziel = basis * V(0, zielHoehe, FERN)
	local welt = basis * C(0, zielHoehe, 0) -- die Welt richtet sich nach der Höhe der Gegner

	-- Farben der drei Himmel: Sturm, Nacht über den Wolken, Gold
	local GOLD, EIS, STURM, NACHT, MORGEN = RGB(255, 206, 112), RGB(150, 220, 255), RGB(58, 74, 92), RGB(14, 18, 54), RGB(255, 190, 150)
	local himmel: Form? = nil
	local dunstring, wolken, halbe = {}, {}, {}
	if mitBuehne then
		himmel = form("himmel", nil, STURM, true)
		for i = 1, 10 do
			dunstring[i] = karte("verlauf", RGB(104, 126, 146))
		end
		for i, bild in { "wolke_s", "wolke_n", "wolke_g" } do
			halbe[i] = { form("decke", bild, nil, true), form("decke", bild, nil, true) }
		end
		for i = 1, 22 do
			local w = i * 2.39996
			local r = 60 + 34 * math.sqrt(i) * 1.1
			wolken[i] = { s = form(if i % 2 == 0 then "wolke1" else "wolke2", "wolke_s", nil, true), n = form(if i % 2 == 0 then "wolke1" else "wolke2", "wolke_n", nil, true), g = form(if i % 2 == 0 then "wolke1" else "wolke2", "wolke_g", nil, true), w = w, r = r, h = zufall(-8, 12), k = zufall(22, 44), d = zufall(0, 360) }
		end
	end
	local goldhimmel, sterne, mond, mondschein = karte("goldhimmel", WEISS, 1.25), karte("sterne", RGB(214, 226, 255), 1.3), sprite("mond", RGB(255, 250, 236), 1.4), sprite("schein", RGB(170, 196, 255), 1)
	local strahlenKarten = {}
	for i = 1, 14 do
		strahlenKarten[i] = { f = karte("lichtstrahl", if i % 3 == 0 then RGB(255, 236, 190) else RGB(255, 204, 122)), z = 40 - i * 34, x = zufall(-26, 26), b = zufall(70, 130), p = zufall(0, 6.28) }
	end
	local rissglut = {} -- glühende Kante des Risses, bevor er aufgeht
	for i = 1, 3 do
		rissglut[i] = karte("aura", if i == 1 then WEISS elseif i == 2 then GOLD else RGB(255, 120, 60), 1.6)
	end

	-- Fels, Inseln, Meer
	local felsen = {}
	local meer: { any }, wand: { any }, schaum: { any }, kaemme: { any } = {}, {}, {}, {}
	local boden: Form? = nil
	if mitBuehne then
		felsen[1] = { f = form("fels", "basalt"), cf = C(0, 0, 0), s = eins(1) }
		felsen[2] = { f = form("insel", "basalt"), cf = C(0, 0, FERN), s = eins(1) }
		for i, d in { { 1, -74, -140, 26, 78, 20 }, { 2, 82, -128, 24, 66, 110 }, { 3, -128, -70, 30, 84, 60 }, { 1, 138, -36, 28, 92, 200 }, { 2, -104, 30, 24, 60, 300 }, { 3, 96, 64, 22, 52, 160 }, { 1, 52, -226, 34, 120, 80 }, { 2, -176, -210, 40, 130, 10 }, { 3, 190, -190, 40, 124, 250 }, { 3, -60, 120, 26, 64, 40 } } do
			felsen[i + 2] = { f = form("klippe" .. d[1], "basalt"), cf = C(d[2], SEE + 2, d[3]) * grad(0, d[6], 0), s = V(d[4], d[5], d[4]) }
		end
		for i = 1, 2 do
			meer[i] = { form("meer", "meer_s", nil, true), form("meer", "meer_g", nil, true) }
			wand[i] = form("wand", "wand", nil, true)
			schaum[i] = form("kammschaum", nil, RGB(236, 250, 255), true)
			kaemme[i] = form("kamm", nil, RGB(196, 222, 228), true)
		end
		boden = form("platte", "grund", nil, true)
	end
	local gischt = {}
	local sonne, sonnenschein, sonnenstrahl = sprite("mond", RGB(255, 246, 214), 2), sprite("schein", RGB(255, 214, 140), 1.6), karte("aura", RGB(255, 226, 170), 1.2)
	local nebelstoss = {}
	for i = 1, 46 do
		nebelstoss[i] = { f = sprite("dunst", RGB(232, 246, 252), 1), w = i * 2.39996, r = zufall(8, 58), h = zufall(8, 92), g = zufall(26, 58), t = 0.6 + zufall(0, 0.35) }
	end
	for i = 1, 34 do
		gischt[i] = { f = sprite("dunst", RGB(226, 242, 250), 1), s = if i % 2 == 0 then 1 else -1, z = zufall(-230, 60), p = zufall(0, 1), g = zufall(16, 34) }
	end

	-- Regen und Blitze
	local regen = {}
	if mitBuehne then
		for i = 1, 170 do
			local p = teil(BLOCK, V(0.03, 1.4, 0.03), RGB(190, 214, 232))
			p.Transparency = 1
			regen[i] = { p = p, x = zufall(0, 44), y = zufall(0, 30), z = zufall(0, 44), v = zufall(70, 92) }
		end
	end
	type Blitz = { t: number, d: number, p: { Vector3 }, l: { Part }, s: Sprite }
	local blitze: { Blitz } = {}
	local function blitz(t: number, d: number, a: Vector3, b: Vector3, dick: number, aeste: number)
		local punkte: { Vector3 }, linien: { Part } = {}, {}
		local function zug(p: Vector3, q: Vector3, n: number, k: number, ast: number)
			local weit = (q - p).Magnitude * 0.055
			local alt = p
			for i = 1, n do
				local x = i / n
				local neu = if i == n then q else p:Lerp(q, x) + V(zufall(-weit, weit), zufall(-weit, weit) * 0.4, zufall(-weit, weit))
				local l = teil(BLOCK, V(k, k, 1), RGB(226, 240, 255))
				l.Transparency = 1
				table.insert(linien, l)
				table.insert(punkte, alt)
				table.insert(punkte, neu)
				if ast > 0 and i > 1 and i < n and i % 3 == 0 then
					local ri = (q - p) * zufall(0.16, 0.30) + V(zufall(-1, 1), 0, zufall(-1, 1)) * weit * 4
					zug(neu, neu + ri, 5, k * 0.45, ast - 1)
				end
				alt = neu
			end
		end
		zug(a, b, 14, dick, aeste)
		table.insert(blitze, { t = t, d = d, p = punkte, l = linien, s = sprite("schein", RGB(170, 206, 255), 2) })
	end
	if mitBuehne then
		blitz(0.35, 0.32, V(-150, 146, -300), V(-120, SEE, -330), 1.6, 1)
		blitz(1.30, 0.26, V(70, 146, 150), V(52, SEE, 170), 1.2, 1)
	end
	local SPITZE = V(1.7, 12.4, -0.6)
	blitz(BLITZ, 0.34, V(12, DECKE - 12, -30), SPITZE, 0.7, 2)
	blitz(BLITZ + 0.10, 0.30, V(-30, DECKE - 12, -12), SPITZE, 0.5, 2)
	blitz(BLITZ + 0.24, 0.34, V(24, DECKE - 12, 20), SPITZE, 0.6, 2)
	for i = 1, 5 do
		local w = i * 1.9
		blitz(WEIT + 0.05 + i * 0.17, 0.2, V(math.sin(w) * 90, DECKE - 14, math.cos(w) * 90 - 20), V(math.sin(w + 0.6) * 5, 66 + i * 14, math.cos(w + 0.6) * 5), 0.9, 1)
	end

	-- Schwert
	local klinge, runen = {}, {}
	for i = 1, 5 do
		klinge[i] = form("klinge" .. i, "klinge")
	end
	for i = 1, 9 do
		runen[i] = { f = form("rune" .. i, nil, EIS), s = sprite("schein", RGB(120, 206, 255), 1.6) }
	end
	local kern, beschlag, griff, stein = form("kern", nil, RGB(220, 244, 255)), form("beschlag", "gold"), form("griff", "leder"), form("edelstein", nil, RGB(110, 214, 255))
	local lichtKern, lichtGold, lichtHof = form("lichtklinge", nil, RGB(255, 253, 244)), form("lichtklinge", nil, RGB(255, 214, 120)), form("lichtklinge", nil, RGB(110, 190, 255))
	local aura1, aura2 = karte("aura", RGB(255, 222, 150), 1.5), karte("aura", RGB(110, 180, 255), 1.2)
	local schwertSchein, schwertFunkel = sprite("schein", RGB(190, 226, 255), 1.6), sprite("funkel", RGB(236, 246, 255), 2)
	local durchbruch = {} -- Ringe in den Wolken
	for i = 1, 5 do
		durchbruch[i] = bodenbild("ringwelle", if i < 4 then RGB(255, 226, 160) else RGB(190, 214, 255), 1.4)
	end
	local ruckRing, ruckRing2 = bodenbild("welle", EIS, 2), bodenbild("ringwelle", RGB(214, 238, 255), 1.4)
	local rissBild = bodenbild("riss", RGB(120, 214, 255), 2)
	local schnittLinie = teil(BLOCK, V(0.02, 1, 0.02), WEISS)
	schnittLinie.Transparency = 1

	-- Splitter, die beim Ziehen aus dem Fels fliegen
	local brocken = {}
	for i = 1, 26 do
		local w = zufall(0, 6.28)
		brocken[i] = { f = form("stein" .. (i % 3 + 1), "basalt"), v = V(math.sin(w) * zufall(3, 13), zufall(9, 22), math.cos(w) * zufall(3, 13)), g = zufall(0.12, 0.42), d = V(zufall(-400, 400), zufall(-400, 400), 0) }
	end

	-- Runenkreise und Schwerter aus Licht
	local ringe = {}
	for i, d in { { "ring1", 230, 138, 1, GOLD }, { "ring2", 168, 128, -1.5, RGB(255, 232, 170) }, { "ring3", 96, 116, 2.2, RGB(255, 246, 220) } } :: { { any } } do
		ringe[i] = { f = karte(d[1], d[5], 1.7), g = d[2], y = d[3], v = d[4] }
	end
	local schwerter = {}
	for i = 1, 40 do
		local aussen_ = i % 2 == 0
		local w = i / 40 * 2 * math.pi
		local r = if aussen_ then 78 else 54
		local w2 = i * 2.39996
		local r2 = 7.5 + 17.5 * math.sqrt((i - 0.5) / 40)
		schwerter[i] = { f = form("lichtschwert", nil, RGB(255, 240, 200)), g = karte("aura", GOLD, 1.3), s = bodenbild("ringwelle", RGB(255, 220, 140), 1.6), k = sprite("funkel", RGB(255, 240, 200), 2), da = V(math.sin(w) * r, if aussen_ then 104 else 92, math.cos(w) * r), hin = V(math.sin(w2) * r2, 0, math.cos(w2) * r2), t = REGEN + 0.10 + (i * 17 % 40) / 40 * 0.95, l = zufall(13, 19), k1 = zufall(-9, 9), k2 = zufall(-9, 9), n = i }
	end
	local grossAura = karte("aura", GOLD, 1.6)
	local gross = { form("beschlag", "gold"), form("griff", "leder") } -- dein Schwert, so groß wie ein Berg
	for i = 1, 5 do
		table.insert(gross, form("klinge" .. i, "klinge"))
	end
	local grossRunen = { form("edelstein", nil, RGB(110, 214, 255)) }
	for i = 1, 9 do
		table.insert(grossRunen, form("rune" .. i, nil, RGB(255, 226, 140)))
	end

	-- Einschlag
	local saeule, saeule2, blitzE, strahlenE = karte("aura", RGB(255, 240, 204), 2), karte("aura", RGB(255, 170, 80), 1.6), sprite("schein", RGB(255, 236, 190), 2.4), sprite("strahlen", RGB(255, 240, 206), 2)
	local druck = {}
	for i = 1, 4 do
		druck[i] = bodenbild("ringwelle", if i % 2 == 0 then WEISS else RGB(255, 206, 120), 1.6)
	end
	local fontaenen = {}
	for i = 1, 4 do
		fontaenen[i] = { f = form(if i % 2 == 0 then "krone2" else "krone1", nil, if i % 2 == 0 then RGB(206, 238, 248) else RGB(150, 214, 232), true), t = ({ 0.62, 0.70, 0.80, 0.92 })[i], r = ({ 50, 42, 33, 24 })[i], h = ({ 44, 84, 118, 150 })[i], w = i * 0.9 }
	end
	local spritzer = {}
	for i = 1, 70 do
		local w = zufall(0, 6.28)
		local r = zufall(20, 74)
		spritzer[i] = { f = form("tropfen", "wand", nil, true), w = w, r = r, h = zufall(50, 118), g = zufall(0.9, 3) }
	end
	local funken = {} -- goldener Staub
	for i = 1, 90 do
		funken[i] = { f = sprite(if i % 4 == 0 then "funkel" else "schein", if i % 3 == 0 then RGB(255, 246, 214) else RGB(255, 206, 116), 2), ort = V(zufall(-40, 40), zufall(0, 40), zufall(-90, 26)), p = zufall(0, 6.28), v = zufall(1.5, 5), g = zufall(0.35, 1.1) }
	end
	local schatten = bodenbild("schein", RGB(4, 8, 16), 1)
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
	type Puppe = { wurzel: BasePart, teile: { { any } }, n: number, start: CFrame?, schatten: (CFrame, number, number) -> (), licht: Sprite }
	local puppen: { Puppe } = {}
	if eigene then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Humanoid") and m.Parent and m.Parent ~= char and #puppen < 12 then
				local w = m.Parent:FindFirstChild("HumanoidRootPart")
				if w and w:IsA("BasePart") and (w.Position - ziel).Magnitude < CFG.RADIUS then
					local k: Puppe = { wurzel = w :: BasePart, teile = {}, n = #puppen + 1, schatten = bodenbild("schein", RGB(4, 8, 16), 1), licht = sprite("schein", RGB(255, 226, 160), 2) }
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
			Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.7, 0.6
		end)
	end

	-- Gemeinsame Verläufe -------------------------------------------------------------------------
	-- wie weit Himmel und Meer offen sind
	local function offen(t: number): number
		return 6 * raus(rampe(t, SPALT, SPALT + 0.25)) + 140 * weich(rampe(t, SPALT + 0.12, 10.2))
	end
	local function meerOffen(t: number): (number, number) -- halbe Breite, Höhe der Wände
		local auf = raus(rampe(t, SPALT + 0.05, 9.9))
		local zu = rein(rampe(t, ZU + 0.18, ZU + 0.80))
		return 66 * auf * (1 - zu), 46 * raus(rampe(t, SPALT + 0.05, 10.0)) * (1 - 0.55 * zu) * (1 - raus(rampe(t, ZU + 0.75, ZU + 1.5)))
	end
	local function regenzeit(t: number): number -- im Griff bleibt der Regen in der Luft stehen
		return if t < GRIFF then t else GRIFF + (1 - math.exp(-(t - GRIFF) * 7)) / 7
	end
	local function laenge(t: number): number -- Länge der Lichtklinge
		if t < BLITZ + 0.12 or t > SCHNITT + 0.02 then
			return 0
		end
		return 10 * raus(rampe(t, BLITZ + 0.12, 4.4)) + 14 * raus(rampe(t, WACHS - 0.1, WACHS + 0.1)) + 210 * weich(rampe(t, WACHS, 5.8)) + 190 * weich(rampe(t, 5.7, 6.9))
	end
	-- Tafel, die um eine Achse zur Kamera gedreht wird (Lichtsäulen, Klingen)
	local function achse(a: Vector3, b: Vector3): CFrame
		local hoch = (b - a).Unit
		local mitte = (a + b) / 2
		local ri = cam.CFrame.Position - (a:Lerp(b, 0.3))
		ri = ri - hoch * ri:Dot(hoch)
		ri = if ri.Magnitude > 0.01 then ri.Unit else V(0, 0, 1)
		return CFrame.fromMatrix(mitte, ri:Cross(hoch), hoch, -ri)
	end
	local PHASE_NACHT = { 5.30, WEIT }

	-- Welt --------------------------------------------------------------------------------------------
	local function zeichneWelt(t: number)
		local nacht = t >= PHASE_NACHT[1] and t < PHASE_NACHT[2]
		local gold = weich(rampe(t, SPALT + 0.1, 9.9))
		local bild = if nacht then 2 elseif t >= SPALT + 0.12 then 3 else 1
		local zucken = 0
		for _, b in blitze do
			local a = t - b.t
			if a >= 0 and a < b.d then
				zucken = math.max(zucken, 1 - a / b.d)
			end
		end
		if himmel then
			local f = if nacht then NACHT else STURM:Lerp(MORGEN, gold)
			himmel(basis, eins(1000), 0, 0, f:Lerp(RGB(170, 196, 226), zucken * 0.5))
		end
		for i, d in dunstring do
			local w = (i - 0.5) / #dunstring * 2 * math.pi
			local ort = V(math.sin(w) * 640, SEE - 14 + 95, math.cos(w) * 640)
			d(basis * CFrame.lookAt(ort, V(0, ort.Y, 0)), 420, 190, if nacht then 1 else 0, 1, "x", RGB(104, 126, 146):Lerp(RGB(255, 208, 146), gold):Lerp(RGB(214, 228, 244), zucken * 0.6))
		end

		-- Wolkendecke, die am Riss aufreißt
		local auf = offen(t)
		for b, paar in halbe do
			for i, f in paar do
				local seite = if i == 1 then 1 else -1
				local tr = if b == bild then 0 else 1
				local kipp = 9 * weich(rampe(t, SPALT, 9.6)) * seite -- am fernen Ende weiter offen
				f(basis * C(seite * auf, DECKE + 10 * gold, 0) * grad(0, -kipp, 0) * grad(0, if i == 1 then 0 else 180, 0) * grad(0, 0, 3.5 * gold), V(700, if nacht then 190 else 170, 700), tr)
			end
		end
		for i, w in wolken do
			local kreis = weich(rampe(t, WEIT - 0.2, WEIT + 0.3)) * (if t < SCHNITT then 1 else 0)
			local cf: CFrame, k = CFrame.identity, w.k * 1
			local an = false
			if nacht then
				an = true
				cf = C(math.sin(w.w) * w.r * 1.5, DECKE + 22 + w.h, math.cos(w.w) * w.r * 1.5 - 30) * grad(0, w.d, 0)
				k *= 1.35
			elseif kreis > 0 and i <= 14 then -- Wirbel um die Klinge
				an = true
				local dreh = w.w + (t - WEIT) * 1.6
				local r = 34 + 5 * i
				cf = C(math.sin(dreh) * r, DECKE - 22 - 1.2 * (14 - i), math.cos(dreh) * r) * grad(0, math.deg(dreh), 0)
				k *= 0.9
			elseif t >= SPALT + 0.12 then -- Wolken am Rand des Risses
				an = true
				local seite = if i % 2 == 0 then 1 else -1
				cf = C(seite * (auf + 8 + w.h), DECKE - 4 + w.h * 0.5, 40 - i * 26) * grad(0, w.d, 0)
				k *= 0.8 * raus(rampe(t, SPALT + 0.12, SPALT + 0.6)) + 0.01
			end
			w.s(basis * cf, eins(k), if an and bild == 1 then 0 else 1)
			w.n(basis * cf, eins(k), if an and bild == 2 then 0 else 1)
			w.g(basis * cf, eins(k), if an and bild == 3 then 0 else 1)
		end
		-- hinter dem Riss
		local oben_ = basis * CFrame.lookAt(V(0, 470, -140), V(0, 0, -140), V(0, 0, -1))
		goldhimmel(oben_, 1500, 1500, if mitBuehne and bild == 3 then 0 else 1)
		sterne(basis * CFrame.lookAt(V(-120, 420, -560), V(20, 230, 60)), 1100, 1100, if nacht and mitBuehne then 0 else 1)
		mond(basis * V(-190, 356, -480), 96, if nacht and mitBuehne then 0 else 1, 0)
		mondschein(basis * V(-190, 356, -478), 420, if nacht and mitBuehne then 0.45 else 1, 0)
		-- die Naht glüht, bevor sie aufgeht
		local naht = rampe(t, SPALT - 0.02, SPALT + 0.10) * (1 - rampe(t, SPALT + 0.22, SPALT + 0.55))
		for i, r in rissglut do
			local a, b = basis * V(0, DECKE - 30, 120), basis * V(0, DECKE - 30, 120 - 760 * raus(rampe(t, SPALT - 0.02, SPALT + 0.22)))
			local breit = ({ 9, 34, 90 })[i] * (0.5 + 0.5 * naht)
			r(achse(a, b + basis:VectorToWorldSpace(V(0, 0, -0.1))), breit, (b - a).Magnitude, if naht > 0 and mitBuehne then 1 - naht * ({ 1, 0.8, 0.5 })[i] else 1)
		end
		for _, s in strahlenKarten do
			local a = 0.62 * weich(rampe(t, SPALT + 0.25, 10.0)) * (0.7 + 0.3 * math.sin(t * 0.9 + s.p)) * (if t > RUHE then 0.55 else 1)
			local u, o = basis * V(s.x * 0.6 + auf * 0.4 * math.sin(s.p), SEE, s.z), basis * V(s.x + auf * 0.5 * math.sin(s.p), DECKE + 40, s.z - 30)
			s.f(achse(u, o), s.b * (0.4 + auf / 100), (o - u).Magnitude, if mitBuehne and t < SCHLUSS then 1 - a else 1)
		end

		-- Fels und Meer
		for _, f in felsen do
			f.f(basis * f.cf, f.s, if nacht then 1 else 0)
		end
		local weit, hoehe = meerOffen(t)
		local ruhig = weich(rampe(t, 15.2, RUHE))
		for i, m in meer do
			local seite = if i == 1 then 1 else -1
			local lage = basis * C(seite * weit, SEE + 0.5 * math.sin(t * 1.4), seite * (t * 9 - 70)) * grad(0, if i == 1 then 0 else 180, 0)
			local s = V(700, mix(7.5, 2.2, ruhig), 700)
			m[1](lage, s, if nacht or t >= SPALT + 0.12 then 1 else 0)
			m[2](lage, s, if nacht or t < SPALT + 0.12 then 1 else 0)
			kaemme[i](lage, s, if nacht then 1 else 0, 0, RGB(104, 146, 160):Lerp(RGB(255, 244, 222), gold))
			local da = hoehe > 0.6 and weit > 0.3
			local lw = basis * C(seite * weit, SEE - 1, seite * ((t * 26) % 60 - 30)) * grad(0, if i == 1 then 0 else 180, 0)
			local sw = V(56, hoehe * (1 + 0.03 * math.sin(t * 5 + i)), 700)
			wand[i](lw, sw, if da then 0 else 1)
			schaum[i](lw, sw, if da then 0 else 1)
		end
		if boden then
			boden(basis * C(0, SEE - 21.5, 0), V(190, 2, 1400), if weit > 0.3 then 0 else 1)
		end
		for _, g in gischt do
			local x = (t * 0.8 + g.p) % 1
			local an = mitBuehne and hoehe > 4 and weit > 4
			g.f(basis * V(g.s * (weit - 6 + 10 * x), SEE + hoehe * (0.80 + 0.35 * x), g.z), g.g * (0.6 + 0.8 * x), if an then 0.45 + 0.55 * math.abs(2 * x - 1) else 1, g.p * 360)
		end

		-- Sonne am Horizont
		local auf2 = weich(rampe(t, ZU + 0.6, RUHE))
		sonne(basis * V(0, 14 + 14 * auf2, -590), 84, if t > ZU + 0.5 and mitBuehne then 0 else 1, 0)
		sonnenschein(basis * V(0, 18 + 14 * auf2, -586), 560, if t > ZU + 0.5 and mitBuehne then 1 - 0.8 * auf2 else 1, 0)
		sonnenstrahl(basis * CFrame.lookAt(V(0, SEE + 6.5, -330), V(0, SEE + 400, -329)), 60, 520, 1)

		-- Blitze
		for _, b in blitze do
			local a = t - b.t
			local an = a >= 0 and a < b.d
			local tr = if an then (if a % 0.09 < 0.055 then 0 else 0.65) else 1
			for i, l in b.l do
				l.Transparency = tr
				if an then
					local p, q = basis * b.p[i * 2 - 1], basis * b.p[i * 2]
					l.Size = V(l.Size.X, l.Size.Y, (q - p).Magnitude + l.Size.X * 0.5)
					l.CFrame = CFrame.lookAt((p + q) / 2, q)
				end
			end
			b.s(basis * b.p[#b.p], 60, if an then 0.3 + 0.7 * a / b.d else 1, 0)
		end

		-- Regen: fällt, bleibt stehen, wird weggesprengt
		local rt = regenzeit(t)
		local weg = t - ZIEHEN
		local kam_ = basis:Inverse() * cam.CFrame.Position
		for _, r in regen do
			local x, y, z = (r.x - kam_.X) % 44 - 22 + kam_.X, (r.y - rt * r.v - kam_.Y) % 30 - 13 + kam_.Y, (r.z - kam_.Z) % 44 - 22 + kam_.Z
			local ort = V(x, y, z)
			local an = t < ZIEHEN + 0.6 and y > -0.5
			local ri = V(0.10, -1, 0.04).Unit
			if weg > 0 then
				local fort = ort - V(0, 3, -2.6)
				ort += fort.Unit * 95 * weg
				ri = fort.Unit
			end
			local steht = rampe(t, GRIFF, GRIFF + 0.25) * (if weg > 0 then 0 else 1)
			local nah = (ort - kam_).Magnitude
			r.p.Transparency = if an and nah > 1.6 then 0.35 + 0.65 * rampe(weg, 0.2, 0.6) else 1
			if an then
				r.p.Size = V(mix(0.03, 0.075, steht), mix(1.5, 0.13, steht), mix(0.03, 0.075, steht))
				r.p.CFrame = basis * CFrame.lookAt(ort, ort + ri, V(1, 0.1, 0)) * grad(90, 0, 0)
			end
		end
	end

	-- Schwert ----------------------------------------------------------------------------------------------
	local IM_FELS = C(0, 5.0, -2.75) * grad(3, 0, 5)
	local AM_ENDE = C(0, 5.55, -2.35) * grad(0, 0, 0)
	local function zeichneSchwert(t: number, handCF: CFrame)
		local cf = basis * IM_FELS
		if t >= ZIEHEN then
			cf = cf:Lerp(handCF, raus(rampe(t, ZIEHEN, ZIEHEN + 0.16)))
			if t < ZIEHEN + 0.16 then
				cf += V(0, 2.4 * math.sin(math.pi * rampe(t, ZIEHEN, ZIEHEN + 0.16)), 0)
			end
		end
		if t >= SCHLUSS then
			local x = rein(rampe(t, SCHLUSS + 0.12, SCHLUSS + 0.32))
			cf = basis * AM_ENDE * C(0, 3.6 * (1 - x), 0)
		end
		if t > GRIFF + 0.4 and t < ZIEHEN then -- es bebt im Fels
			cf *= C(0, 0.05 * math.sin(t * 90), 0) * grad(0, 0, 0.5 * math.sin(t * 70))
		end
		local k = eins(KLINGE)
		local wach = rampe(t, BLITZ + 0.02, BLITZ + 0.25) * (1 - weich(rampe(t, SCHNITT + 0.1, SPALT)))
		for i, f in klinge do
			local los = wach * (0.10 + 0.20 * i) + wach * 0.05 * math.sin(t * 9 + i)
			local seite = wach * 0.06 * math.sin(t * 7 + i * 2)
			f(cf * C(seite, -los, 0) * grad(0, 0, 2.5 * wach * math.sin(t * 5 + i * 1.7)), k, 0, 0.9 * wach)
		end
		kern(cf * C(0, -0.4 * wach, 0), V(KLINGE * (1 + 0.6 * wach), KLINGE * (1 + 0.16 * wach), KLINGE * 1.4), if wach > 0.05 then 0 else 1)
		beschlag(cf, k, 0, 0.5 * wach)
		griff(cf, k, 0)
		local an = rampe(t, GRIFF + 0.05, GRIFF + 0.12)
		stein(cf, k, 0, 0, RGB(40, 70, 96):Lerp(RGB(130, 224, 255), an))
		for i, r in runen do
			local ein = GRIFF + 0.10 + (9 - i) * 0.055 -- von der Spitze zum Griff
			local x = rampe(t, ein, ein + 0.05)
			local puls = if t > SCHLUSS then 0.5 + 0.5 * math.sin((t - SCHLUSS) * 5 - i * 0.6) else 1
			local los = wach * (0.10 + 0.20 * math.ceil(i * 5 / 9.5))
			r.f(cf * C(0, -los, 0), k, if x > 0 and t < 99 then 0 else 1, 0, RGB(40, 90, 130):Lerp(RGB(170, 234, 255), puls))
			local ort = cf * V(0, -(0.86 + 5.4 * (0.075 + 0.092 * i)) * KLINGE - los, 0)
			local aufblitzen = math.exp(-math.max(t - ein, 0) * 9)
			r.s(ort, 1.0 + 2.4 * aufblitzen, if x > 0 then 0.62 - 0.5 * aufblitzen + (if t > SCHLUSS then 0.25 * (1 - puls) else 0) else 1, 0)
		end

		-- Klinge aus Licht
		local l = laenge(t)
		local spitze = cf * V(0, -6.5 * KLINGE, 0)
		if l > 0.5 then
			local breit = (1.1 + 0.032 * l) * (1 + 0.05 * math.sin(t * 50))
			local unten_ = cf * C(0, -0.9 * KLINGE, 0) * grad(180, 0, 0)
			lichtKern(unten_, V(breit * 0.6, l + 6, breit * 0.9), 0)
			lichtGold(unten_, V(breit, l + 7.5, breit), 1)
			lichtHof(unten_, V(breit * 1.6, l + 10, breit * 1.5), 1)
			local a, b = unten_.Position, unten_ * V(0, l + 12, 0)
			local tafel = achse(a, b)
			aura1(tafel * C(0, 0, -0.2), breit * 5, l + 16, 0.35)
			aura2(tafel * C(0, 0, 0.3), breit * 11, l + 20, 0.55)
			spitze = b
		else
			lichtKern(cf, k, 1)
			lichtGold(cf, k, 1)
			lichtHof(cf, k, 1)
			aura1(cf, 1, 1, 1)
			aura2(cf, 1, 1, 1)
		end
		local e = t - BLITZ
		local glanz = if e > 0 and t < SCHNITT then math.exp(-e * 8) else 0
		schwertSchein(cf * V(0, -4, 0), 10 + 16 * glanz, if e > 0 and t < SCHNITT then 0.7 - 0.5 * glanz else 1, 0)
		schwertFunkel(if e > 0 then spitze else cf * V(0, -0.7 * KLINGE, 0), if e > 0 then 7 + 0.10 * l + 22 * glanz else 6, if e > 0 and t < SCHNITT then 0.3 elseif t > ZIEHEN and e <= 0 then 0.3 else 1, 20 + t * 40)
		for i, r in durchbruch do
			local a = t - DURCH - (i - 1) * 0.13
			local x = rampe(a, 0, 1.5)
			r(basis * C(0, DECKE + 34 + i * 2, 0) * grad(0, i * 60, 0), 30 + 330 * raus(x), if x > 0 and x < 1 and t < WEIT and mitBuehne then 0.1 + 0.9 * x else 1)
		end
		-- Druckwellen am Boden: Ziehen und Aufstoßen am Ende
		local z = if t < SCHLUSS then t - ZIEHEN else t - SCHLUSS - 0.32
		local zx = rampe(z, 0, 0.7)
		ruckRing(basis * C(0, 0.12, -2.6), 2 + 52 * raus(zx), if zx > 0 and zx < 1 then zx else 1)
		ruckRing2(basis * C(0, 0.16, -2.6), 2 + 34 * raus(zx), if zx > 0 and zx < 1 then 0.2 + 0.8 * zx else 1)
		local risst = rampe(t, GRIFF + 0.5, ZIEHEN)
		rissBild(basis * C(0, 0.10, -2.7) * grad(0, 30, 0), 9 * risst, if risst > 0 and t < 4.6 then 0.1 + 0.9 * rampe(t, 3.6, 4.6) else 1)
		for _, b in brocken do
			local q = t - ZIEHEN
			local ort = V(0, 0.2, -2.6) + b.v * q + V(0, -26 * q * q, 0)
			b.f(basis * C(ort) * grad(b.d.X * q, b.d.Y * q, 0), eins(b.g), if q > 0 and q < 1.0 and ort.Y > -0.2 then 0 else 1)
		end
		-- der Schnitt quer durchs Bild
		local s = t - SCHNITT
		local cc_ = cam.CFrame
		local sx = raus(rampe(s, 0.03, 0.09))
		schnittLinie.Transparency = if s > 0.03 and t < SPALT then rein(rampe(s, 0.35, 0.62)) else 1
		schnittLinie.Size = V(0.012 * (1 - rampe(s, 0.1, 0.62)) + 0.002, math.max(5 * sx, 0.01), 0.002)
		schnittLinie.CFrame = cc_ * C(0.20, 0, -1.6) * grad(0, 0, -16)
	end

	-- Schwertregen und Einschlag ---------------------------------------------------------------------------
	local function zeichneHimmelszorn(t: number)
		for i, r in ringe do
			local x = schwung(rampe(t, RINGE + (i - 1) * 0.16, RINGE + 0.5 + (i - 1) * 0.16))
			local fort = rampe(t, ZU + 0.1, ZU + 0.7)
			local gr = r.g * math.max(x, 0) * (1 + 0.8 * raus(fort))
			r.f(welt * CFrame.lookAt(V(0, r.y, FERN), V(0, 0, FERN), V(0, 0, -1)) * grad(0, 0, t * 24 * r.v), gr, gr, if t > RINGE and fort < 1 then 1 - (0.95 - 0.55 * rampe(t, GROSS - 0.3, GROSS)) * (1 - fort) else 1)
		end
		for _, s in schwerter do
			local ein = RINGE + 0.35 + s.n / 40 * 0.7
			local x = raus(rampe(t, ein, ein + 0.18))
			local fall = rampe(t, s.t - 0.20, s.t)
			local da: Vector3 = s.da + V(0, FERN * 0, FERN)
			local hin: Vector3 = V(s.hin.X, 0, FERN + s.hin.Z)
			local dreh = (t - RINGE) * 0.35 * (1 - rampe(t, REGEN - 0.1, REGEN + 0.1))
			da = V(0, da.Y, FERN) + CFrame.Angles(0, dreh, 0) * V(s.da.X, 0, s.da.Z)
			local start = da + V(0, 5 * weich(rampe(t, REGEN - 0.15, s.t - 0.2)), 0)
			local ort = start:Lerp(hin - V(0, s.l * 0.16, 0), rein(fall))
			local kipp = grad(s.k1 * fall, 0, s.k2 * fall)
			local ri = (hin - start).Unit
			local cf = if fall > 0 and fall < 1 then CFrame.lookAt(ort, ort + ri, V(1, 0, 0)) * grad(90, 0, 0) else C(ort) * kipp
			local e = t - s.t
			local aus = rampe(t, 15.2 + s.n * 0.012, 16.0 + s.n * 0.012)
			local tr = if t > ein and aus < 1 then aus else 1
			local g = s.l * x
			s.f(welt * cf, V(g * 1.5, g, g * 1.5), tr)
			local a, b = welt * (cf * V(0, -0.1 * g, 0)), welt * (cf * V(0, g * (1.1 + 2.6 * fall * (if e < 0 then 1 else math.exp(-e * 9))), 0))
			s.g(achse(a, b), g * 0.42, (b - a).Magnitude, if tr < 1 then 0.35 + 0.65 * aus else 1)
			local q = rampe(e, 0, 0.45)
			s.s(welt * C(hin + V(0, 0.15 + s.n * 0.01, 0)), 2 + 17 * raus(q), if q > 0 and q < 1 then q else 1)
			s.k(welt * (hin + V(0, 1, 0)), 15 * (1 - q), if q > 0 and q < 1 then 0.1 + 0.9 * q else 1, s.n * 33)
		end
		-- das große Schwert
		local fall = rampe(t, GROSS, ZU)
		local e = t - ZU
		local lg = 150
		local auftritt = raus(rampe(t, GROSS - 0.25, GROSS + 0.05))
		local y = mix(122, -10, fall ^ 1.9)
		local weg_ = rampe(t, ZU + 0.75, ZU + 1.35)
		local cf = welt * C(0, y, FERN) * grad(0, 22, 0)
		local tr = if t > GROSS - 0.25 and weg_ < 1 then weg_ else 1
		local gk = 24.5 * auftritt
		local lage = cf * C(0, 6.26 * gk, 0)
		for i, f in gross do
			f(lage, V(gk * 1.5, gk, gk * 1.3), tr, if i > 2 then 0.10 + 0.5 * rampe(e, 0, 0.3) else 0.05)
		end
		for _, f in grossRunen do
			f(lage, V(gk * 1.5, gk, gk * 1.3), tr)
		end
		local a, b = cf * V(0, -6, 0), cf * V(0, lg * (1.1 + 0.6 * fall), 0)
		grossAura(achse(a, b), 74, (b - a).Magnitude, if tr < 1 then 0.55 + 0.45 * weg_ else 1)
		-- Licht und Druck
		local sx = rampe(e, 0, 0.12)
		local sw = rampe(e, 0.5, 1.7)
		local u, o = welt * V(0, -8, FERN), welt * V(0, 420, FERN)
		saeule(achse(u, o), (70 * raus(sx) + 20 * math.sin(t * 30)) * (1 - 0.8 * sw), 428, if e > 0 and sw < 1 then 0.05 + 0.95 * sw else 1)
		saeule2(achse(u, o) * C(0, 0, 0.5), 170 * raus(sx) * (1 - 0.6 * sw), 428, if e > 0 and sw < 1 then 0.35 + 0.65 * sw else 1)
		local mitte = welt * V(0, 10, FERN)
		blitzE(mitte, 180, if e > 0 and e < 0.4 then 0.15 + 0.85 * e / 0.4 else 1, 0)
		strahlenE(mitte, 150 + 300 * e, if e > 0 and e < 0.45 then 0.15 + 0.85 * e / 0.45 else 1, 10)
		for i, d in druck do
			local q = rampe(e, (i - 1) * 0.10, 0.9 + (i - 1) * 0.10)
			d(welt * C(0, 0.3 + i * 0.1, FERN) * grad(0, i * 80, 0), 10 + 210 * raus(q), if q > 0 and q < 1 then 0.05 + 0.95 * q else 1)
		end
		for _, k in fontaenen do
			local q = e - k.t
			local x = raus(rampe(q, 0, 0.5))
			local h = math.sin(math.pi * math.min(rampe(q, 0, 1.15) ^ 0.62, 1))
			k.f(welt * C(0, SEE - 2, FERN) * grad(0, k.w * 57 + q * 10, 0), V(k.r * (0.6 + 0.7 * x), math.max(k.h * h, 0.1), k.r * (0.6 + 0.7 * x)), if q > 0 and q < 1.15 then 0 else 1)
		end
		for _, s in spritzer do
			local q = e - 0.66
			local ort = V(math.sin(s.w) * (30 + s.r * q), SEE + s.h * q - 62 * q * q, FERN + math.cos(s.w) * (30 + s.r * q))
			local wo = welt * ort
			local ri = V(math.sin(s.w) * s.r, s.h - 124 * q, math.cos(s.w) * s.r)
			s.f(CFrame.lookAt(wo, wo + basis:VectorToWorldSpace(ri), V(0.01, 0, 1)) * grad(-90, 0, 0), eins(s.g), if q > 0 and ort.Y > SEE and (wo - cam.CFrame.Position).Magnitude > 9 then 0 else 1)
		end
		for _, n in nebelstoss do
			local q = rampe(e, n.t, n.t + 1.5)
			n.f(welt * V(math.sin(n.w) * n.r * (0.6 + 0.8 * q), SEE + n.h * raus(q), FERN + math.cos(n.w) * n.r * (0.6 + 0.8 * q)), n.g * (0.5 + 1.1 * raus(q)), if q > 0 and q < 1 then 0.35 + 0.65 * q else 1, n.w * 57)
		end
		for _, f in funken do
			local q = t - 14.9
			local h = (f.ort.Y + q * f.v) % 40
			local wo = basis * (V(f.ort.X, h, f.ort.Z) + V(math.sin(t * 0.7 + f.p) * 1.5, 0, math.cos(t * 0.6 + f.p) * 1.5))
			local nah = (wo - cam.CFrame.Position).Magnitude
			f.f(wo, f.g * (0.8 + 0.4 * math.sin(t * 3 + f.p)), if q > 0 and nah > 3 then 1 - 0.85 * math.min(q, 1) * math.sin(math.pi * h / 40) else 1, 0)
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
			local e = t - ZU
			local fern_ = V(s.X, 0, s.Z - FERN)
			local ri = if fern_.Magnitude > 0.5 then fern_.Unit else V(1, 0, 0)
			local schwebt = weich(rampe(t, GROSS - 0.3, ZU)) * 3
			local fort = raus(rampe(e, 0, 0.8)) * 46
			local schau = 18 * weich(rampe(t, SPALT, SPALT + 0.8))
			local cf = welt * C(s.X + ri.X * fort, s.Y + schwebt + 26 * math.sin(math.pi * rampe(e, 0, 1.2)) + 0.05 * math.sin(t * 50 + k.n), s.Z + ri.Z * fort) * s.Rotation * grad(schau + 300 * math.max(e, 0), 0, 120 * math.max(e, 0))
			local da = e < 0.55
			for _, q in k.teile do
				local kopie: BasePart = q[2]
				kopie.Transparency = if da then (q[1] :: BasePart).Transparency else 1
				if da then
					kopie.CFrame = cf * q[3]
				end
			end
			k.schatten(welt * C(s.X, 0.12, s.Z), 6, if e < 0 then 0.45 else 1)
			k.licht(cf.Position, 14 * math.sin(math.pi * rampe(e, 0.2, 0.9)), if e > 0.2 and e < 0.9 then 0.2 else 1, 0)
		end
	end

	local function zeichne(t: number)
		if eigene then
			local lage, fov = kamera(t, cam.ViewportSize.X < cam.ViewportSize.Y)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < GRIFF)
		end
		local pin = posiere(gelenke, t, V(0, 0, 0))
		zeichneWelt(t)
		local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")) :: BasePart
		zeichneSchwert(t, hand.CFrame * C(0, if hand.Name == "Right Arm" then -0.95 else -0.1, 0) * pin * grad(0, 90 * weich(rampe(t, HOLT, HIEB - 0.05)), 0))
		zeichneHimmelszorn(t)
		zeichnePuppen(t)
		schatten(basis * C(0, 0.09, 0), 7, 0.35)

		if eigene and cc then
			local gold = weich(rampe(t, SPALT + 0.1, 9.9))
			local nacht = t >= PHASE_NACHT[1] and t < PHASE_NACHT[2]
			local zucken = 0
			for _, b in blitze do
				local a = t - b.t
				if a >= 0 and a < b.d then
					zucken = math.max(zucken, (1 - a / b.d) * (if a % 0.09 < 0.055 then 1 else 0.4))
				end
			end
			if mitBuehne then
				local klar = rampe(t, BLITZ, BLITZ + 0.1) * (if t < SCHNITT then 1 else 0)
				Lighting.Brightness = (if nacht then 2.0 else mix(1.25, 3.0, gold)) + 2.2 * zucken + 0.5 * klar
				Lighting.ColorShift_Top = RGB(0, 6, 16):Lerp(RGB(60, 30, 0), gold)
				Lighting.Ambient = (if nacht then RGB(84, 96, 150) else RGB(78, 92, 112):Lerp(RGB(142, 110, 96), gold)):Lerp(RGB(190, 206, 236), zucken * 0.6)
				Lighting.OutdoorAmbient = (if nacht then RGB(96, 110, 170) else RGB(92, 108, 130):Lerp(RGB(170, 132, 112), gold)):Lerp(RGB(200, 216, 244), zucken * 0.6)
			end
			local hell, kontrast, satt = 0.04 * zucken, 0.14, 0.12 + 0.08 * gold
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { BLITZ, 0.22, 7 }, { SPALT, 0.30, 5 }, { ZU + 0.05, 0.25, 4 }, { SCHLUSS + 0.32, 0.10, 8 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			-- durch die Wolken: alles weiß
			hell += 0.55 * math.max(0, 1 - math.abs(t - 5.28) / 0.14)
			-- Standbilder
			for _, b in { { BLITZ, RGB(170, 214, 255) }, { ZU, RGB(255, 206, 110) } } :: { { any } } do
				local e = t - b[1]
				if e >= 0 and e < 0.02 then
					hell, kontrast, satt = -0.9, 3, -1
				elseif e >= 0.02 and e < 0.055 then
					hell, kontrast, satt, ton = 0.05, 3.0, -1, b[2]
				end
			end
			-- der Schnitt: ein Atemzug in Schwarz und Weiß
			if t >= SCHNITT and t < SPALT then
				local x = t - SCHNITT
				satt, kontrast, hell = -1, 0.55, -0.10 - 0.05 * rampe(x, 0, 0.6)
				if x < 0.03 then
					hell = 0.9
				end
			end
			hell += 1.0 * rein(rampe(t, DAUER - 0.45, DAUER - 0.03))
			cc.Brightness = hell
			cc.Contrast = kontrast
			cc.Saturation = satt
			cc.TintColor = ton
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			local bh = (if hochkant then 0 else 0.08) * weich(rampe(t, 0, 0.5))
			if oben and unten then
				oben.Size = UDim2.fromScale(1, bh)
				unten.Size = UDim2.fromScale(1, bh)
			end
		end
	end

	local start = os.clock()
	local name = "Himmelsspalter" .. tostring(start)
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
			warn("Himmelsspalter:", fehler)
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
		warn("Himmelsspalter konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (R2) und Knopf auf dem Handy
ContextActionService:BindAction("Himmelsspalter", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.ButtonR2)
ContextActionService:SetTitle("Himmelsspalter", "Schwert")
