--!strict
-- Donnerriff (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(12, 6, 24) -- Kontur
local GLUTROT = RGB(255, 120, 200) -- Kontur, wenn etwas glüht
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
	schaedel = 0.42, kiefer = 0.36, hoerner = 0.36, hand = 0.34, gitarre = 0.05, gitarre_hals = 0.035, plektrum = 0.03, brille = 0.02, box = 0.16, trommeln = 0.10, podest = 0.10, note = 0.08, stand = 0.10, markise = 0.08, schild = 0.06, preis = 0.04,
	wackel = 0.045, wackelkopf = 0.05, krone = 0.03, maus = 0.045, maus_arm = 0.03, triangel = 0.025, flightcase = 0.05, mikro = 0.03, splitter1 = 0.05, splitter2 = 0.05, splitter3 = 0.05,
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
			p.Reflectance = if textur == "chrom_t" then 0.22 elseif textur == "gold_t" then 0.16 elseif textur == "buehne_t" or textur == "gitarre_t" then 0.12 elseif textur == "schwarz_t" then 0.14 elseif textur == "horn_t" then 0.08 else 0 -- Metall spiegelt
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
local BAHN, NOTE, SCHLAG = 2.50, 4.10, 0.30 -- die Notenbahn rollt aus, fünf Treffer im Takt
local ERWACHT, BRUELL, HEBEN, BLITZ, RIESE, HIEB = 5.80, 6.60, 7.36, 8.50, 9.10, 9.95 -- der Schädel wacht auf, brüllt, die Bühne fährt hoch, Blitz, Riesengitarre, Sprung
local ROCK, STAND, STILL, MAUS, PLING, JUBEL, SCHLUSS = 10.95, 12.00, 13.05, 13.62, 14.30, 14.52, 15.95
local FERN = -CFG.ENTFERNUNG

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
local COOL = pose({ root = { 4, 10, 0 }, ra = { 34, 0, -20 }, la = { 58, 0, -30 }, rb = { 6, 0, 16 }, lb = { -8, 0, -16 }, kopf = { -8, -8, 0 }, pin = { 0, 0, 0 } })
local AUSHOLEN = pose({ root = { 14, 8, 0 }, ra = { 176, 0, 14 }, la = { 58, 0, -30 }, rb = { 12, 0, 18 }, lb = { -14, 0, -18 }, kopf = { 14, -4, 0 }, pin = { 0, 0, 0 } })
local AKKORD = pose({ root = { -12, -8, 0 }, ra = { 14, 0, -16 }, la = { 58, 0, -30 }, rb = { 30, 0, 20 }, lb = { -20, 0, -18 }, kopf = { -16, 0, 0 }, tief = { 0.35 }, pin = { 0, 0, 0 } })
local RIFF = pose({ root = { 6, 4, 0 }, ra = { 62, 0, -14 }, la = { 62, 0, -34 }, rb = { 10, 0, 18 }, lb = { -12, 0, -18 }, kopf = { 10, 0, 0 }, pin = { 0, 0, 0 } })
local SOLO = pose({ root = { 22, 6, 0 }, ra = { 44, 0, -22 }, la = { 74, 0, -26 }, rb = { 26, 0, 16 }, lb = { -10, 0, -20 }, kopf = { 26, -6, 0 }, tief = { 0.3 }, pin = { 0, 0, 0 } })
local EMPFANG = pose({ root = { 10, 0, 0 }, ra = { 172, 0, 10 }, la = { 58, 0, -30 }, rb = { 8, 0, 18 }, lb = { -10, 0, -18 }, kopf = { 26, 0, 0 }, pin = { 0, 0, 0 } })
local RICHTEN = pose({ root = { 12, 0, 0 }, ra = { 174, 0, -12 }, la = { 172, 0, 14 }, rb = { 10, 0, 12 }, lb = { -26, 0, -12 }, kopf = { 4, 0, 0 }, pin = { 6, 0, 0 } })
local HAUEN = pose({ root = { -26, 0, 0 }, ra = { 66, 0, -14 }, la = { 64, 0, 14 }, rb = { 72, 0, 14 }, lb = { -24, 0, -14 }, kopf = { 16, 0, 0 }, tief = { 1.0 }, pin = { -64, 0, 0 } })
local GRUSS = pose({ root = { 12, 6, 0 }, ra = { 164, 0, 18 }, la = { 58, 0, -30 }, rb = { 10, 0, 22 }, lb = { -10, 0, -22 }, kopf = { 6, -4, 0 }, pin = { 0, 0, 0 } })
local OFFEN = pose({ root = { 8, 0, 0 }, ra = { 76, 0, 74 }, la = { 76, 0, -74 }, rb = { 4, 0, 14 }, lb = { -4, 0, -14 }, kopf = { 16, 0, 0 }, pin = { 0, 0, 0 } })
local RATLOS = pose({ root = { 0, -20, 0 }, ra = { 40, 0, 34 }, la = { 40, 0, -34 }, rb = { 2, 0, 10 }, lb = { -2, 0, -10 }, kopf = { -4, -34, 8 }, pin = { 0, 0, 0 } })
local KNIEN = pose({ root = { 16, -26, 0 }, ra = { 40, 0, -20 }, la = { 66, 0, -30 }, rb = { 60, 0, 14 }, lb = { -30, 0, -14 }, kopf = { 20, -14, 0 }, tief = { 1.0 }, pin = { 0, 0, 0 } })
local STAUNEN = pose({ root = { 12, 0, 0 }, ra = { 30, 0, 40 }, la = { 20, 0, -40 }, rb = { 8, 0, 14 }, lb = { -8, 0, -14 }, kopf = { 34, 0, 0 }, pin = { -40, 0, -20 } })
local POSEN: { { any } } = {
	{ 0, COOL }, { 1.14, COOL }, { 1.46, AUSHOLEN }, { GRIFF - 0.12, AUSHOLEN }, { GRIFF, AKKORD }, { BAHN, AKKORD }, { BAHN + 0.3, EMPFANG }, { 3.5, RIFF }, { NOTE + SCHLAG * 0 - 0.09, RIFF }, { NOTE + SCHLAG * 0, AKKORD }, { NOTE + SCHLAG * 1 - 0.09, RIFF }, { NOTE + SCHLAG * 1, AKKORD }, { NOTE + SCHLAG * 2 - 0.09, RIFF }, { NOTE + SCHLAG * 2, AKKORD }, { NOTE + SCHLAG * 3 - 0.09, RIFF }, { NOTE + SCHLAG * 3, AKKORD }, { NOTE + SCHLAG * 4 - 0.09, RIFF }, { NOTE + SCHLAG * 4, AKKORD }, { 5.55, AKKORD },
	{ ERWACHT, STAUNEN }, { BRUELL - 0.10, STAUNEN }, { BRUELL + 0.1, AKKORD }, { HEBEN, COOL }, { 7.7, RIFF }, { 7.85, AKKORD }, { 8.0, RIFF }, { 8.15, AKKORD }, { BLITZ - 0.16, EMPFANG }, { BLITZ + 0.10, EMPFANG }, { BLITZ + 0.18, RIFF }, { BLITZ + 0.28, SOLO }, { BLITZ + 0.38, RIFF }, { BLITZ + 0.48, SOLO }, { RIESE - 0.02, SOLO }, { RIESE + 0.18, RICHTEN }, { HIEB, RICHTEN }, { ZU - 0.02, HAUEN }, { ROCK - 0.02, HAUEN }, { ROCK + 0.16, GRUSS }, { ROCK + 0.30, AKKORD }, { ROCK + 0.45, GRUSS }, { ROCK + 0.60, AKKORD }, { ROCK + 0.75, GRUSS }, { ROCK + 0.90, AKKORD },
	{ STILL - 0.04, OFFEN }, { MAUS - 0.05, OFFEN }, { MAUS + 0.12, RATLOS }, { JUBEL, RATLOS }, { JUBEL + 0.10, STAUNEN }, { SCHLUSS - 0.06, STAUNEN }, { SCHLUSS + 0.20, SOLO }, { SCHLUSS + 0.35, KNIEN }, { SCHLUSS + 0.50, SOLO }, { SCHLUSS + 0.65, KNIEN }, { SCHLUSS + 0.80, SOLO }, { SCHLUSS + 0.95, KNIEN }, { SCHLUSS + 1.10, SOLO }, { SCHLUSS + 1.25, KNIEN }, { SCHLUSS + 1.40, SOLO }, { SCHLUSS + 1.55, KNIEN }, { SCHLUSS + 1.70, SOLO }, { SCHLUSS + 1.85, KNIEN }, { SCHLUSS + 2.00, SOLO }, { 99, KNIEN },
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
	{ 0, 1.14, V(-64, 40, -196), V(8, 6.5, -17), V(0, 34, 30), V(0, 6, 0), 72, 62, { 1.0, 0.8 } }, -- über das Publikum zur Bühne
	{ 1.14, GRIFF - 0.06, V(4.6, 2.6, -8.4), V(3.2, 3.4, -7.4), V(0, 4.6, 0), V(0, 5.0, 0), 60, 56, { 1.25, 0.9 } },
	{ GRIFF - 0.06, BAHN, V(9, 9, 13), V(7, 14, 17), V(0, 2, -14), V(0, 1, -46), 72, 68, { 1.1, 0.7 } }, -- der erste Akkord
	{ BAHN, 3.35, V(-12, 8, 13), V(-8, 15, 15), V(0, 6, -26), V(6, 34, -120), 70, 78, { 1.0, 0.8 } }, -- die Bahn rollt in den Himmel
	{ 3.35, 5.46, V(0, 17, 13), V(0, 16, 12), V(0, 9.5, -20), V(0, 9.5, -20), 64, 58, { 1.3, 1 } }, -- wie im Musikspiel
	{ 5.46, BRUELL - 0.06, V(3.4, 4.2, -13), V(5.5, 1.6, -19), V(0, 6, 4), V(0, 27, 40), 60, 84, { 1.0, 0.9 } }, -- hinter dir gehen zwei Augen an
	{ BRUELL - 0.06, HEBEN - 0.04, V(-15, 4, -34), V(-9, 5, -27), V(0, 24, 40), V(0, 29, 40), 74, 82, { 1.0, 0.9 } },
	{ HEBEN - 0.04, BLITZ - 0.18, V(0, 0, 0), V(0, 0, 0), V(0, 0, -1), V(0, 0, -1), 80, 80, { 1.0, 1 } }, -- Hebebühne, siehe zeichne
	{ BLITZ - 0.18, RIESE, V(6.4, 69, -13), V(4.0, 69.4, -10), V(0, 71.8, 0), V(0, 71.0, 0), 74, 62, { 1.2, 0.8 } },
	{ RIESE, HIEB, V(9, 67, -15), V(32, 62, -29), V(0, 73, 0), V(0, 86, 0), 74, 82, { 1.1, 0.9 } }, -- die Gitarre wächst
	{ HIEB, ZU, V(56, 64, -50), V(50, 17, -34), V(0, 84, -12), V(0, 17, -44), 82, 80, { 1.0, 0.9 } },
	{ ZU, ROCK - 0.02, V(50, 17, -34), V(43, 13, -28), V(0, 17, -44), V(0, 15, -52), 80, 86, { 1.0, 0.9 } },
	{ ROCK - 0.02, STAND - 0.06, V(4.6, 1.9, -46.5), V(6.0, 3.2, -52), V(0, 13, -26), V(0, 19, -16), 80, 84, { 1.0, 0.9 } }, -- Rockergruß
	{ STAND - 0.06, STILL - 0.04, V(31, 8.8, -19), V(24, 8.4, -17), V(26, 8.0, 0), V(26, 8.0, 0), 66, 60, { 1.5, 1 } }, -- Fanstand
	{ STILL - 0.04, MAUS, V(4.4, 6.4, 5), V(3.4, 7.4, 8), V(0, 3.4, -20), V(0, 1.8, -26), 62, 66, { 1.1, 0.8 } }, -- Stille
	{ MAUS, JUBEL - 0.02, V(0.4, 4.2, -18.5), V(3.0, 4.4, -16.5), V(2.6, 3.9, -6), V(3.6, 4.0, -6), 54, 50, { 1.35, 1 } }, -- die Maus
	{ JUBEL - 0.02, 15.24, V(9.4, 5.0, 1.0), V(9.0, 9.0, 7), V(4.0, 4.4, -20), V(1, 3, -40), 60, 76, { 1.0, 0.7 } },
	{ 15.24, SCHLUSS - 0.04, V(6.6, 5.6, -15.5), V(6.0, 5.6, -13.6), V(4.2, 4.6, -7), V(4.8, 4.9, -7), 50, 46, { 1.3, 1 } },
	{ SCHLUSS - 0.04, 99, V(3, 10, -23), V(14, 15, -56), V(-3.5, 9, 0), V(0, 23, 20), 62, 76, { 1.0, 0.8 } },
}
local STOESSE = { { GRIFF, 3.0, 4 }, { NOTE, 1.0, 7 }, { NOTE + SCHLAG, 1.1, 7 }, { NOTE + SCHLAG * 2, 1.2, 7 }, { NOTE + SCHLAG * 3, 1.3, 7 }, { NOTE + SCHLAG * 4, 2.4, 4 }, { BRUELL, 4.4, 2.0 }, { BLITZ, 4.4, 4 }, { RIESE, 1.2, 2 }, { ZU, 7.0, 2.2 }, { ROCK + 0.16, 2.0, 4 }, { JUBEL, 2.2, 3 } }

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
	local w = 0.35 * (rampe(t, BRUELL, BRUELL + 0.1) * (if t < HEBEN then 1.6 else 0) + rampe(t, RIESE, ZU) * (if t < ZU then 1.4 else 0))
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
	{ 1.2, WUSCH_TON, 1.6, 0.8 }, { GRIFF, KNALL_TON, 1.3, 1.4 }, { BAHN, WUSCH_TON, 0.8, 1.4 }, { NOTE, KNALL_TON, 1.6, 1.0 }, { NOTE + SCHLAG, KNALL_TON, 1.7, 1.0 }, { NOTE + SCHLAG * 2, KNALL_TON, 1.8, 1.0 }, { NOTE + SCHLAG * 3, KNALL_TON, 1.9, 1.0 }, { NOTE + SCHLAG * 4, KNALL_TON, 1.2, 1.4 },
	{ ERWACHT, KLICK_TON, 0.5, 1.4 }, { BRUELL, KNALL_TON, 0.45, 2 }, { HEBEN, WUSCH_TON, 0.6, 1.4 }, { BLITZ, KNALL_TON, 1.0, 2 }, { RIESE, WUSCH_TON, 0.5, 1.6 }, { HIEB, WUSCH_TON, 0.7, 2 }, { ZU, KNALL_TON, 0.35, 2 }, { ROCK, KNALL_TON, 0.8, 1.4 },
	{ STAND, KLICK_TON, 0.9, 1.2 }, { MAUS, KLICK_TON, 1.8, 0.6 }, { PLING, KLICK_TON, 2.4, 1.6 }, { JUBEL, KNALL_TON, 0.9, 1.4 }, { SCHLUSS, KNALL_TON, 0.8, 1.6 },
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
	meine.Name = "DonnerriffEffekte"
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
	-- Stadion bei Nacht
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local himmel: Form? = nil
	local leuchten: { { f: Sprite, p: Vector3, g: number } } = {}
	local staubkorn: { { f: Sprite, x: number, y: number, z: number, g: number, p: number } } = {}
	local function dazu(f: Form, cf: CFrame, s: Vector3?)
		table.insert(statisch, { f = f, cf = cf, s = s })
	end
	local blockorte: { Vector3 } = {}
	if mitBuehne then
		himmel = form("himmel", "himmel_t", nil, true)
		dazu(form("boden", "boden_t", nil, true), C(0, 0, -60))
		dazu(form("stadion", "raenge_t", nil, true), C(0, 0, -60))
		dazu(form("stadion_licht", nil, RGB(220, 40, 130), true), C(0, 0, -60))
		for i = 1, 14 do -- Flutlichter am Dachrand
			local a = math.rad(360 / 14 * (i + 0.5))
			leuchten[i] = { f = sprite("schein", if i % 2 == 0 then RGB(255, 160, 220) else RGB(210, 190, 255), 0.75), p = V(math.sin(a) * 292, 99, -60 + math.cos(a) * 292), g = 46 }
		end
		for i = 0, 10 do
			for j = 0, 9 do
				local x, z = -110 + 22 * i, -26 - 22 * j
				if not (math.abs(x) < 12 and z > -62) and (V(x, 0, z) - V(0, 0, -62)).Magnitude > 31 and (V(x, 0, z) - V(0, 0, -60)).Magnitude < 146 then
					table.insert(blockorte, V(x, -9, z))
				end
			end
		end
	end
	for i = 1, 50 do
		staubkorn[i] = { f = sprite("schein", if i % 3 == 0 then RGB(255, 150, 220) else RGB(220, 255, 140), 1.0), x = zufall(0, 90), y = zufall(0, 50), z = zufall(0, 90), g = zufall(0.2, 0.42), p = zufall(0, 6) }
	end
	-- Publikum: Blöcke mit je 16 Fans, sie springen im Takt
	local fans = {}
	for i, p in blockorte do
		fans[i] = { f = form("fans" .. tostring(i % 3 + 1), "fans_t", nil, true), l = form("staebe" .. tostring(i % 3 + 1), nil, ({ RGB(190, 235, 40), RGB(240, 60, 150), RGB(150, 90, 255), RGB(250, 190, 40) })[i % 4 + 1], true), p = p, w = zufall(0, 6), d = 90 * (i % 4) }
	end
	-- Bühne, Gerüst, Bildwände, Schlagzeug
	local buehne = { form("buehne", "buehne_t", nil, true), form("buehne_licht", nil, RGB(200, 240, 50), true) }
	if mitBuehne then
		dazu(form("geruest", "chrom_t", nil, true), C(0, 0, 0))
		dazu(form("trommeln", "trommel_t"), C(-27, 0, 16) * grad(0, -10, 0), eins(1.15))
		dazu(form("becken", "gold_t", nil, true), C(-27, 0, 16) * grad(0, -10, 0), eins(1.15))
		for q = -1, 1, 2 do
			dazu(form("leinwand", "leinwand_t", nil, true), C(88 * q, 42, 30) * grad(0, 16 * q, 0), eins(1.25))
			dazu(form("leinwand_rahmen", "chrom_t", nil, true), C(88 * q, 42, 30) * grad(0, 16 * q, 0), eins(1.25))
		end
	end
	local boxen = {}
	for i = 0, 19 do
		local x = ({ -50, -37, 37, 50 })[i % 4 + 1]
		boxen[i + 1] = { form("box", "box_t"), form("membran", "membran_t", nil, true), form("membran_licht", nil, if i % 2 == 0 then RGB(200, 240, 50) else RGB(240, 50, 140), true), cf = C(x, 9 * math.floor(i / 4), 26) * grad(0, if x < 0 then -8 else 8, 0) }
	end
	local strahler = {}
	for i = 1, 14 do
		local q = if i <= 8 then V(-58 + 116 / 7 * (i - 1), 73.5, 28) else V(({ -62, -62, -62, 62, 62, 62 })[i - 8], ({ 20, 40, 60, 20, 40, 60 })[i - 8], 25)
		strahler[i] = { form("strahler", "chrom_t", nil, true), form("lichtkegel", nil, ({ RGB(190, 235, 40), RGB(240, 60, 150), RGB(130, 90, 255) })[i % 3 + 1], true), p = q }
	end
	local strahlerlicht = {}
	for i = 1, 14 do
		strahlerlicht[i] = sprite("schein", ({ RGB(225, 255, 120), RGB(255, 130, 200), RGB(190, 160, 255) })[i % 3 + 1], 1.0)
	end
	-- Der Riesenschädel, seine Hände
	local schaedel = { form("schaedel", "schaedel_t"), form("hoerner", "horn_t"), form("zaehne_oben", "zahn_t", nil, true) }
	local irokese = form("irokese", nil, RGB(240, 50, 130), true)
	local kiefer = { form("kiefer", "schaedel_t"), form("zaehne_unten", "zahn_t", nil, true) }
	local augen = {}
	for i = 1, 2 do
		augen[i] = { form("membran", "membran_t", nil, true), form("membran_licht", nil, RGB(200, 240, 50), true) }
	end
	local augenlicht = { sprite("schein", RGB(200, 255, 60), 1.0), sprite("schein", RGB(200, 255, 60), 1.0) }
	local haende = { { form("hand", "schaedel_t"), form("hand_gold", "gold_t", nil, true) }, { form("hand", "schaedel_t"), form("hand_gold", "gold_t", nil, true) } }
	local podest = { form("podest", "chrom_t"), form("podest_licht", nil, RGB(240, 60, 150), true) }
	local stempel = form("stempel", "chrom_t", nil, true)
	-- Gitarre, Plektrum, Sonnenbrille
	local gitarre = { form("gitarre", "gitarre_t"), form("gitarre_brett", "schwarz_t", nil, true), form("gitarre_hals", "schwarz_t"), form("gitarre_metall", "chrom_t", nil, true), form("gitarre_licht", nil, RGB(215, 255, 60), true), form("gitarre_rand", nil, RGB(200, 240, 50), true) }
	local schweif = {}
	for i = 1, 7 do
		schweif[i] = form("gitarre", nil, RGB(200, 240, 50), true)
	end
	local plektrum = form("plektrum", "gold_t")
	local brille = { form("brille", "schwarz_t"), form("brille_glanz", nil, RGB(220, 220, 240), true) }
	-- Notenbahn
	local bahn = { form("bahn", "bahn_t", nil, true), form("bahn_licht", nil, RGB(190, 235, 50), true) }
	local FARBEN = { RGB(150, 230, 40), RGB(50, 210, 220), RGB(245, 180, 30), RGB(240, 60, 150), RGB(170, 90, 250) }
	local noten, ziele = {}, {}
	for i = 1, 5 do
		noten[i] = { form("note", "chrom_t"), form("note_ring", nil, FARBEN[i], true) }
		ziele[i] = form("zielring", nil, FARBEN[i], true)
	end
	local taktstriche = {}
	for i = 1, 12 do
		taktstriche[i] = form("balken", nil, RGB(120, 80, 200), true)
	end
	-- Schall, Blitze, Equalizer, Flammen
	local schall = {}
	for i = 1, 12 do
		schall[i] = form("schallring", nil, if i % 2 == 0 then RGB(200, 240, 50) else RGB(240, 60, 150), true)
	end
	local blitze = {}
	for i = 1, 6 do
		blitze[i] = form("blitz" .. tostring(i % 2 + 1), nil, if i % 2 == 0 then RGB(250, 255, 220) else RGB(210, 250, 70), true)
	end
	local pegel = {}
	for i = 1, 54 do
		pegel[i] = form("balken", nil, FARBEN[(i - 1) % 5 + 1], true)
	end
	local flammen = {}
	for i = 1, 16 do
		flammen[i] = { form("flamme", nil, RGB(255, 130, 30), true), form("flamme", nil, RGB(255, 225, 120), true) }
	end
	-- Fanstand mit Wackelköpfen
	local stand = { form("stand", "holz_t"), form("markise", "markise_t"), form("schild", "schild_t") }
	local preise, wackel = {}, {}
	for i = 1, 5 do
		preise[i] = form("preis", if i == 4 then "preis2_t" else "preis1_t")
		wackel[i] = { form("wackel", "rot_t"), form("feder", "chrom_t", nil, true), form("wackelkopf", "rot_t"), form("krone", "gold_t"), form("wackel_auge", nil, RGB(236, 230, 214), true) }
	end
	-- Die Maus
	local maus = { form("maus", "maus_t"), form("maus_rosa", nil, RGB(235, 130, 155), true), form("maus_auge", nil, RGB(26, 14, 34), true), form("maus_glanz", nil, RGB(236, 236, 236), true) }
	local mausarme = { form("maus_arm", "maus_t"), form("maus_arm", "maus_t") }
	local triangel, stab = form("triangel", "chrom_t"), form("stab", "gold_t", nil, true)
	local koffer = { form("flightcase", "koffer_t"), form("flightcase_metall", "chrom_t", nil, true) }
	local mikro = form("mikro", "chrom_t")
	local herzen, zeichen = {}, {}
	for i = 1, 26 do
		herzen[i] = sprite("herz", if i % 2 == 0 then RGB(255, 70, 140) else RGB(255, 130, 190), 0.8)
		zeichen[i] = sprite("notenzeichen", if i % 2 == 0 then RGB(215, 255, 80) else RGB(255, 120, 200), 0.9)
	end
	local worte = {}
	for i = 1, 8 do
		worte[i] = karte("wort" .. tostring(i), RGB(255, 255, 255), 0.95)
	end

	-- Funken, Splitter, Nebel, Konfetti
	local kraenze: { Form } = {}
	for i = 1, 10 do
		kraenze[i] = form("funkenkranz", nil, FARBEN[(i - 1) % 5 + 1], true)
	end
	local funken = {}
	for i = 1, 90 do
		funken[i] = { f = form("funke", nil, if i % 3 == 0 then RGB(255, 250, 220) elseif i % 3 == 1 then RGB(215, 255, 70) else RGB(255, 90, 170), true), a = i * 2.39996, v = zufall(0.35, 1.15), h = zufall(0.4, 1.3), d = zufall(0.8, 1.25), s = zufall(0.8, 1.6) }
	end
	local brocken = {}
	for i = 1, 50 do
		brocken[i] = { f = form("splitter" .. tostring(i % 3 + 1), if i % 2 == 0 then "buehne_t" else "chrom_t"), a = i * 2.39996, v = zufall(0.35, 1.1), h = zufall(0.4, 1.2), d = zufall(200, 700), s = zufall(0.7, 1.9) }
	end
	local konfetti = {}
	for i = 1, 90 do
		konfetti[i] = { f = form("balken", nil, FARBEN[(i - 1) % 5 + 1], true), x = zufall(-60, 60), y = zufall(0, 60), z = zufall(-80, 20), d = zufall(200, 600), s = zufall(0.4, 0.8), p = zufall(0, 6) }
	end
	local staub = {}
	for i = 1, 46 do
		staub[i] = { f = sprite("dunst", if i % 3 == 0 then RGB(255, 170, 230) else RGB(170, 120, 240), 0.7), a = i * 2.39996, v = zufall(0.5, 1.2), g = zufall(14, 30) }
	end
	local schwaden = {}
	for i = 1, 26 do
		schwaden[i] = { f = sprite("rauch" .. tostring(i % 2 + 1), RGB(220, 180, 255), 0.75), a = i * 2.39996, v = zufall(0.5, 1.1), g = zufall(9, 17) }
	end
	local ringe = {}
	for i = 1, 8 do
		ringe[i] = bodenbild("ring", if i % 2 == 0 then RGB(255, 120, 200) else RGB(215, 255, 80), 1.0)
	end
	local blitzlicht, blitzstern = sprite("schein", RGB(225, 255, 120), 0.9), sprite("strahlen", RGB(245, 255, 210), 1.2)
	local glut, funkel = sprite("schein", RGB(200, 255, 70), 0.7), sprite("funkel", RGB(255, 255, 236), 1.4)
	local schatten, mausschatten = bodenbild("schein", RGB(4, 2, 12), 1), bodenbild("schein", RGB(4, 2, 12), 1)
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
				tag.luft.Parent = nil -- sonst wirkt der Nebelmaschine nicht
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
	local function schlag(t: number): number -- pumpt im Takt der Musik
		if t < GRIFF or (t > STILL and t < JUBEL) then
			return 0
		end
		return (1 - ((t - GRIFF) / SCHLAG) % 1) ^ 2.5
	end
	local GIPFEL, LANDE = 66, V(0, 0, -34)
	local SPITZE = 3.6 -- so weit sitzt der Griff am Gitarrenhals über der Korpusmitte
	local function hoehe(t: number): number -- Höhe der Hebebühne
		if t < BAHN then
			return 0
		elseif t < ERWACHT - 0.2 then
			return 5 * weich(rampe(t, BAHN, BAHN + 0.35))
		elseif t < HEBEN then
			return 5 * (1 - weich(rampe(t, ERWACHT - 0.2, ERWACHT + 0.1)))
		elseif t < ZU + 0.3 then
			return GIPFEL * weich(rampe(t, HEBEN, BLITZ - 0.14))
		elseif t < SCHLUSS - 0.04 then
			return 0
		end
		return 11 * raus(rampe(t, SCHLUSS - 0.04, SCHLUSS + 0.4))
	end
	local function held(t: number): Vector3
		if t < HIEB then
			return V(0, hoehe(t), 0)
		elseif t < ZU then
			local x = rampe(t, HIEB, ZU)
			return V(0, GIPFEL * (1 - x * x) + 16 * 4 * x * (1 - x) * (1 - x * 0.5), LANDE.Z * x)
		elseif t < STAND - 0.06 then
			return LANDE
		elseif t < STILL - 0.04 then
			return V(-6, 0, 20)
		elseif t < SCHLUSS - 0.04 then
			return V(0, 0, -6)
		end
		return V(-9.5, 0, -7)
	end
	local function lenkung(t: number): CFrame
		return CFrame.identity
	end

	-- Dieselbe Kurve wie im Modell der Bahn
	local function bahnort(U: number, u: number): Vector3
		return V((U - 0.5) * 15 + 60 * math.sin(u * 2.6) * u, 5 + 120 * u ^ 1.7, -7 - 330 * u)
	end
	local SPUREN = { 0.5, 0.1, 0.9, 0.3, 0.7 }
	local function lauf(t: number, i: number): number -- wie weit Note i noch entfernt ist
		return (NOTE + SCHLAG * (i - 1) - t) * 0.38
	end

	local function schaedelcf(t: number): CFrame
		local nick = 5 * schlag(t) * (if t > ROCK then 1 else 0.25)
		local a = -nick
		a += 13 * weich(rampe(t, BRUELL - 0.05, BRUELL + 0.10)) * (1 - weich(rampe(t, HEBEN - 0.15, HEBEN + 0.1)))
		a -= 7 * huegel(rampe(t, BRUELL - 0.36, BRUELL))
		if t > HEBEN and t < ZU then
			a += 14 * weich(rampe(t, HEBEN, BLITZ)) -- schaut dir nach
		end
		if t > STILL - 0.04 and t < JUBEL then
			a -= 5
		end
		local r = if t > BRUELL and t < HEBEN then 1.1 * math.sin(t * 90) else 0
		local hebt = 13 * weich(rampe(t, BRUELL - 0.05, BRUELL + 0.08)) * (1 - weich(rampe(t, HEBEN - 0.1, HEBEN + 0.1)))
		return C(r * 0.4, -2 + 1.2 * schlag(t) + hebt, 58) * grad(a, 0, r + (if t > MAUS and t < JUBEL then 7 else 0))
	end
	local function maul(t: number): number
		if t > BRUELL - 0.05 and t < HEBEN + 0.1 then
			return 38 * weich(rampe(t, BRUELL - 0.05, BRUELL + 0.08)) * (1 - weich(rampe(t, HEBEN - 0.1, HEBEN + 0.1))) + 2 * math.sin(t * 70)
		elseif t > STILL - 0.04 and t < JUBEL then
			return 3
		end
		return 3 + 9 * schlag(t) * (if t > ROCK then 1 elseif t > ERWACHT then 0.6 else 0)
	end

	local function stelle(q: { Form }, cf: CFrame, s: Vector3, da: boolean)
		for _, f in q do
			f(if da then basis * cf else WEG, s, if da then 0 else 1)
		end
	end
	local function zeichneWelt(t: number, camPos: Vector3)
		local cpos = basis:PointToObjectSpace(camPos)
		for _, q in staubkorn do
			local x = cpos.X - 45 + (q.x + t * 3 - cpos.X) % 90
			local y = cpos.Y - 25 + (q.y + t * 2 + 2 * math.sin(t + q.p) - cpos.Y) % 50
			local z = cpos.Z - 45 + (q.z + 3 * math.sin(t * 0.6 + q.p) - cpos.Z) % 90
			q.f(basis * V(x, y, z), q.g, if (V(x, y, z) - cpos).Magnitude < 7 then 1 else 0.35, 0)
		end
		if not mitBuehne then
			return
		end
		if not gebaut then
			gebaut = true
			for _, s in statisch do
				s.f(basis * s.cf, s.s or eins(1), 0)
			end
		end
		if himmel then
			himmel(CFrame.new(camPos) * basis.Rotation * grad(0, 90, 0), eins(1500), 0)
		end
		for i, q in leuchten do
			q.f(basis * q.p, q.g * (0.85 + 0.35 * schlag(t + 0.05 * (i % 3))), 0.1, 0)
		end
	end

	local function zeichneFans(t: number)
		local still = t > STILL - 0.04 and t < JUBEL
		for i, q in fans do
			local fern_ = (q.p - V(0, -9, -62)).Magnitude
			local h = 0.5 * math.abs(math.sin(t * 5 + q.w))
			local neige = 0
			if still then
				h = 0
			elseif t > GRIFF then
				local tt = t - GRIFF - fern_ / 420
				h = 2.0 * math.abs(math.sin(math.pi * tt / (SCHLAG * 2) + (i % 2) * 0.35))
				if t > JUBEL then
					h = 3.6 * math.abs(math.sin(math.pi * (t - JUBEL) / 0.30 + q.w))
				end
			end
			for _, e: { any } in { { GRIFF, 3 }, { BRUELL, 4 }, { ZU, 9 }, { JUBEL, 4 } } do
				local x = rampe(t, e[1] + fern_ / 260, e[1] + fern_ / 260 + 0.55)
				h += e[2] * huegel(x)
			end
			neige = 7 * math.sin(t * 3.4 + q.p.X * 0.03) * (if still then 0 else 1)
			local cf = basis * C(q.p + V(0, h, 0)) * grad(0, q.d, 0)
			q.f(cf, eins(1), 0)
			q.l(cf * C(0, if still then -1.4 else 0, 0) * grad(0, 0, neige), eins(1), 0)
		end
	end

	local function zeichneBuehne(t: number)
		stelle(buehne, C(0, 0, 0), eins(1), true)
		local p = schlag(t)
		for i, q in boxen do
			local wumm = p * (0.5 + 0.5 * math.abs(math.sin(i * 1.7)))
			local huepf = 0
			if t > ZU and t < ZU + 1 then
				huepf = 2.6 * huegel(rampe(t, ZU + 0.02 * (i % 4), ZU + 0.4)) * math.floor(i / 4) * 0.4
			end
			local cf = q.cf * C(0, huepf + (if mitBuehne then 0 else 0), 0)
			q[1](basis * cf, eins(1), 0)
			q[2](basis * cf * C(0, 4.5, -3.55 - 0.7 * wumm), V(3.7, 3.7, 3.7), 0)
			q[3](basis * cf * C(0, 4.5, -3.55), eins(3.7 + 0.16 * wumm), 0)
		end
		local still = t > STILL - 0.04 and t < JUBEL
		for i, q in strahler do
			local ziel_ = if i <= 8 then V(34 * math.sin(t * 1.6 + i * 1.1), -4, (if t > SCHLUSS then 2 else -70) + (if t > SCHLUSS then 10 else 44) * math.cos(t * 1.2 + i * 0.8)) else V(70 * math.sin(t * 1.3 + i), 26 + 30 * math.sin(t * 1.7 + i * 2), -120)
			if still then
				ziel_ = if t < MAUS then held(t) else V(5.2, 2, -7)
			elseif t < GRIFF then
				ziel_ = if i % 7 == 1 then V(0, 3, 0) else ziel_
			elseif t > HEBEN and t < HIEB and i % 7 == 1 then
				ziel_ = held(t) + V(0, 3, 0)
			end
			local von_ = q.p
			local d = (ziel_ - von_).Unit
			local cf = basis * CFrame.lookAt(von_, von_ + d) * grad(-90, 0, 0) -- +Y zeigt aufs Ziel
			local L = if i <= 8 then (ziel_ - von_).Magnitude + 14 else 190
			local an = if still then (if i == 2 or i == 5 then 1 else 0) elseif t > SCHLUSS and i > 8 then 0 else 1
			q[1](cf, eins(1), 0)
			q[2](if an > 0 then cf * C(0, 1.6, 0) else WEG, V(L * (0.55 + 0.2 * p), L, L * (0.55 + 0.2 * p)), if an > 0 then (if i <= 8 then 0.93 else 0.965) - 0.035 * p else 1)
			strahlerlicht[i](cf * V(0, 2.4, 0), 9 + 5 * p, if an > 0 then 0.25 else 1, 0)
		end
	end

	local function zeichneSchaedel(t: number)
		local k = schaedelcf(t)
		stelle(schaedel, k, eins(1), true)
		irokese(basis * k, V(1, 1 + 0.10 * schlag(t), 1), 0, nil, RGB(230, 40, 125):Lerp(RGB(255, 150, 60), 0.5 + 0.5 * math.sin(t * 9)))
		stelle(kiefer, k * C(0, 21, 3) * grad(-maul(t), 0, 0) * C(0, -21, -3), eins(1), true)
		local wach = rampe(t, ERWACHT, ERWACHT + 0.06) * (if t > ERWACHT + 0.10 and t < ERWACHT + 0.17 then 0.2 else 1)
		local farbe = RGB(44, 40, 60):Lerp(RGB(205, 245, 50), wach)
		if t > MAUS and t < JUBEL then
			farbe = RGB(120, 150, 60)
		end
		for i, q in augen do
			local n = if i == 1 then 1 else -1
			local gr = 6.3 + 0.5 * schlag(t) * wach
			local cf = k * C(9.4 * n, 35.4, -13.2) * grad(4, -14 * n, 0)
			q[1](basis * cf, V(gr, gr, gr), 0)
			q[2](basis * cf * C(0, 0, 0.4), eins(gr), 0, nil, farbe)
			augenlicht[i](basis * cf * V(0, 0, -3.5), 15 + 16 * math.exp(-math.max(t - ERWACHT, 0) * 5) + 4 * schlag(t), if wach > 0.1 and not (t > MAUS and t < JUBEL) then 0.35 else 1, 0)
		end
		for i, q in haende do
			local n = if i == 1 then 1 else -1
			local hoch = schwung(rampe(t, ROCK + 0.02 + 0.08 * i, ROCK + 0.34 + 0.08 * i)) * (if t < STILL - 0.04 then 1 else 0)
			if t > SCHLUSS - 0.04 then
				hoch = schwung(rampe(t, SCHLUSS + 0.1 * i, SCHLUSS + 0.35 + 0.1 * i))
			end
			local cf = C((if t > SCHLUSS - 0.04 then 47 else 60) * n, -52 + 60 * hoch + 4 * schlag(t), 2) * grad(0, -16 * n, -(8 + 5 * math.sin(t * 5.2)) * n)
			q[1](if hoch > 0.01 then basis * cf * grad(0, 0, 0) else WEG, V(1.7 * n, 1.7, 1.7) * V(n, 1, 1), if hoch > 0.01 then 0 else 1)
			q[2](if hoch > 0.01 then basis * cf else WEG, eins(1.7), if hoch > 0.01 then 0 else 1)
		end
		local h = hoehe(t)
		podest[1](basis * C(0, h - 0.02, 0), eins(1), 0)
		podest[2](basis * C(0, h, 0), eins(1), 0)
		stempel(if h > 0.3 then basis * C(0, h - 1.2, 0) else WEG, V(1, math.max(h, 0.1), 1), if h > 0.3 then 0 else 1)
	end

	local function zeichneBahn(t: number)
		local auf = weich(rampe(t, BAHN + 0.05, BAHN + 0.75))
		local weg = rampe(t, NOTE + SCHLAG * 4 + 0.02, NOTE + SCHLAG * 4 + 0.30)
		local da = auf > 0.01 and weg < 1
		for i, f in bahn do
			f(if da then basis * C(0, -4 * weg * weg, 6) else WEG, V(1, 1, auf), if da then (if i == 1 then 0.12 + 0.88 * weg else weg) else 1)
		end
		for i, q in noten do
			local tn = NOTE + SCHLAG * (i - 1)
			local u = lauf(t, i)
			local ja = t > BAHN + 0.55 and t < tn and u < 1
			local cf = C(bahnort(SPUREN[i], math.clamp(u, 0, 1)) + V(0, 0.5, 0)) * grad(20 * math.min(u * 3, 1), 0, 0)
			q[1](if ja then basis * cf else WEG, eins(1.25), if ja then 0 else 1)
			q[2](if ja then basis * cf else WEG, eins(1.3), if ja then 0 else 1)
			local tr = rampe(t, tn, tn + 0.22)
			local za = rampe(t, BAHN + 0.4, BAHN + 0.6)
			local zj = za > 0 and weg < 1 and t < tn + 0.22
			ziele[i](if zj then basis * C(bahnort(SPUREN[i], 0) + V(0, 0.5, 0)) else WEG, eins((1.05 + 0.10 * schlag(t)) * za + 1.6 * raus(tr)), if zj then tr else 1)
		end
		for i, f in taktstriche do
			local u = ((i / 12) - (t - NOTE) * 0.38) % 1
			local ja = t > BAHN + 0.7 and weg == 0
			f(if ja then basis * C(bahnort(0.5, u) + V(0, 0.15, 0)) else WEG, V(14.6, 0.12, 0.35), if ja then 0.3 else 1)
		end
	end

	local function stelleWelt(q: { Form }, cf: CFrame, s: Vector3)
		for _, f in q do
			f(cf, s, 0)
		end
	end
	local function mauscf(t: number): CFrame -- Füße der Maus, sie schaut ins Publikum
		if t < SCHLUSS - 0.04 then
			local x = rampe(t, MAUS - 0.02, MAUS + 0.34)
			local p = V(17, 0, -7):Lerp(V(5.2, 2, -7), x)
			local y = if x < 0.75 then 0.7 * math.abs(math.sin(x * 21)) else 0
			local sprung = rampe(x, 0.72, 1)
			local boden_ = if x < 0.72 then 0 else 2 * sprung + 2.0 * huegel(sprung)
			local froh = if t > JUBEL then 0.9 * math.abs(math.sin((t - JUBEL) * 10)) else 0
			return C(p.X, boden_ + y + froh, p.Z) * grad(0, if x < 0.9 then 90 else 90 * (1 - rampe(t, MAUS + 0.30, MAUS + 0.40)), 0)
		end
		return C(0, hoehe(t) + 0.9 * math.abs(math.sin((t - SCHLUSS) * 10)), 0)
	end
	local function spielt(rumpf: CFrame, t: number): CFrame -- die Gitarre am Gurt
		return rumpf * C(0.42, -0.62, -0.80) * grad(-10, -6, 64 + 3 * math.sin(t * 21) * (if t > STILL - 0.04 and t < SCHLUSS then 0 else 1)) * C(0, -0.1, 0)
	end
	local function hieb(t: number): number
		return mix(26, -94, rampe(t, HIEB + 0.05, ZU) ^ 1.6)
	end
	local function gross(t: number): number
		return 1 + 6.6 * schwung(rampe(t, RIESE + 0.12, RIESE + 0.50))
	end
	local function axt(hand: CFrame, t: number, w: number): CFrame -- am Hals gepackt, Korpus voraus
		return hand * grad(w, 0, 0) * C(0, -0.8 * gross(t), 0) * grad(180, 0, 0) * grad(0, 90, 0) * C(0, -SPITZE * gross(t), 0)
	end
	local function zeichneHeld(t: number, kopfCf: CFrame, hand: Vector3, rumpf: CFrame)
		local g = gross(t)
		local cf = spielt(rumpf, t)
		if t > RIESE and t < ROCK + 0.10 then
			local h = CFrame.new(hand) * basis.Rotation
			local z = axt(h, t, if t < HIEB + 0.05 then 26 * rampe(t, RIESE + 0.4, HIEB) else hieb(math.min(t, ZU)))
			if t < RIESE + 0.12 then
				cf = cf:Lerp(z, weich(rampe(t, RIESE, RIESE + 0.12)))
			else
				cf = z
			end
			g *= 1 - 0.99 * rampe(t, ROCK - 0.16, ROCK - 0.03)
		elseif t > ROCK and t < ROCK + 0.24 then
			g = schwung(rampe(t, ROCK + 0.10, ROCK + 0.24)) + 0.01
		else
			g = 1
		end
		local da = not (t > STAND - 0.06 and t < STILL - 0.04)
		for i, f in gitarre do
			f(if da then cf else WEG, eins(g), if da then 0 else 1)
		end
		for i, f in schweif do -- Nachbild
			local tz = t - 0.022 * i
			local ja = t > HIEB + 0.05 and t < ZU + 0.08 and tz > HIEB
			f(if ja then axt(CFrame.new(basis * (held(tz) + V(0, 5, -0.5))) * basis.Rotation, tz, hieb(tz)) else WEG, eins(gross(tz) * (0.98 - 0.01 * i)), if ja then 0.62 + 0.05 * i else 1)
		end
		local pa = t > 1.14 and t < BAHN
		plektrum(if pa then CFrame.new(hand) * basis.Rotation * grad(0, 20 + 340 * weich(rampe(t, 1.2, 1.6)), 0) * C(0, 0.42, -0.1) else WEG, eins(1.15), if pa then 0 else 1)
		local blink = huegel(rampe(t, 1.40, 1.86))
		funkel(CFrame.new(hand) * V(0, 0.5, 0), 7 * blink + 0.01, if blink > 0.02 then 1 - blink else 1, t * 120)
		-- Die Brille wandert am Ende zur Maus
		local bc = kopfCf
		local bs = 1
		local ab = rampe(t, 15.36, 15.62)
		if ab > 0 then
			local mc = basis * mauscf(t) * C(0, 3.08, -0.34)
			bc = kopfCf:Lerp(mc, weich(ab)) * C(0, 2.0 * huegel(ab), 0) * grad(0, 0, 360 * ab * (if ab < 1 then 1 else 0))
			bs = mix(1, 1.32, ab)
		elseif t > PLING and t < 15.36 then
			bc = kopfCf * C(0, -0.22 * rampe(t, JUBEL, JUBEL + 0.1), -0.06) * grad(-8 * rampe(t, JUBEL, JUBEL + 0.1), 0, 7 * rampe(t, JUBEL, JUBEL + 0.1))
		end
		stelleWelt(brille, bc, eins(bs))
		local gl = if t > RIESE and t < ZU + 0.2 then rampe(t, RIESE, RIESE + 0.3) * (1 - rampe(t, ZU, ZU + 0.2)) else 0
		glut(cf.Position, 14 + 6 * g, if gl > 0.02 then 1 - 0.5 * gl else 1, 0)
		-- Blitze: in die Plektrumhand, beim Akkord, in die Riesengitarre
		for i, f in blitze do
			local z = if i <= 2 then BLITZ - 0.03 + 0.09 * (i - 1) elseif i == 3 then BLITZ + 0.24 elseif i == 4 then RIESE + 0.5 elseif i == 5 then ZU else ZU + 0.08
			local ja = t >= z and t < z + 0.17
			local von_ = if i <= 3 then V(18 * (i - 2), 250, -30) elseif i == 4 then V(-30, 280, -40) else V(40 * (i - 5.5), 260, -90)
			local bis_ = if i <= 3 then basis:PointToObjectSpace(hand) + V(0, 0.4, 0) elseif i == 4 then V(0, 104, 2) else V(12 * (i - 5.5), 0, -62)
			local L = (von_ - bis_).Magnitude
			f(if ja then basis * CFrame.lookAt(bis_, von_) * grad(-90, 0, 0) * grad(0, math.floor(t * 30) * 70, 0) else WEG, V(L * 0.2, L, L * 0.2), if ja then rampe(t, z + 0.09, z + 0.17) else 1)
		end
	end

	local function zeichneStand(t: number)
		local da = t > STAND - 0.06 and t < STILL - 0.04
		local s = C(26, 0, 0)
		stand[1](if da then basis * s else WEG, eins(1), if da then 0 else 1)
		stand[2](if da then basis * s else WEG, eins(1), if da then 0 else 1)
		stand[3](if da then basis * s * C(0, 2.1, -2.75) else WEG, eins(1), if da then 0 else 1)
		for i, q in wackel do
			local an = STAND + 0.09 * i
			local f = rampe(t, an - 0.18, an)
			local ja = da and t > an - 0.18
			local x = -9.6 + 4.8 * (i - 1)
			local y = 4.4 + 12 * (1 - f * f) + 0.7 * huegel(rampe(t, an, an + 0.12))
			local e = math.max(t - an, 0)
			local w = 26 * math.exp(-e * 2.2) * math.sin(e * 26 + i) + 5 * math.sin(t * 12 + i)
			local G = 1.45
			local fuss = s * C(x, y, -0.6)
			q[1](if ja then basis * fuss else WEG, eins(G), if ja then 0 else 1)
			local nacken = fuss * C(0, 2.42 * G, 0) * grad(w * 0.5, 14 * math.sin(e * 9 + i), w)
			q[2](if ja then basis * nacken else WEG, eins(G), if ja then 0 else 1)
			for j = 3, 5 do
				q[j](if ja then basis * nacken * C(0, 0.40 * G, 0) else WEG, eins(G * 0.92), if ja then 0 else 1)
			end
			local pj = da and t > STAND + 0.52
			local po = schwung(rampe(t, STAND + 0.52, STAND + 0.66))
			preise[i](if pj then basis * s * C(x, 4.95, -3.2) * grad(0, 0, (if i % 2 == 0 then 6 else -5)) else WEG, eins(math.max(po, 0.01)), if pj then 0 else 1)
		end
	end

	local function zeichneMaus(t: number)
		local da = t > MAUS - 0.02
		local k = mauscf(t)
		local G = 1.32
		local still = t < JUBEL
		local wipp = if still then 0 else 9 * math.sin((t - JUBEL) * 21)
		stelle(maus, k * grad(0, 0, wipp * 0.6), V(G, G * (1 + 0.03 * math.sin(t * 17)), G), da)
		-- rechte Pfote mit Stab, linke hält die Triangel hoch
		local ping = huegel(rampe(t, PLING - 0.20, PLING)) * (if t < PLING then 1 else 0)
		if t > JUBEL then
			ping = 0.5 + 0.5 * math.sin(t * 24)
		end
		local kk = k * grad(0, 0, wipp * 0.6)
		local heb = weich(rampe(t, MAUS + 0.36, MAUS + 0.46))
		local links = kk * C(-0.52 * G, 1.45 * G, -0.20 * G)
		local rechts_ = kk * C(0.52 * G, 1.45 * G, -0.20 * G)
		mausarme[1](if da then basis * links * grad(mix(10, 118, heb), 0, -26) else WEG, eins(G), if da then 0 else 1)
		mausarme[2](if da then basis * rechts_ * grad(mix(10, 96, heb) - 24 * ping, 0, mix(12, -30, heb) - 26 * ping) else WEG, eins(G), if da then 0 else 1)
		local pf = kk * C(-0.78 * G, 1.45 * G + 0.42 * G * heb, -0.86 * G * heb - 0.15)
		local zitter = if t > PLING then 10 * math.exp(-(t - PLING) * 3) * math.sin((t - PLING) * 60) else 0
		triangel(if da then basis * pf * C(0, -0.70 * G, 0) * grad(0, 0, zitter) else WEG, eins(0.92 * G), if da then 0 else 1)
		local pr = kk * C(0.38 * G - 0.34 * G * ping, 1.45 * G + 0.10 * G, -0.80 * G)
		stab(if da and heb > 0.3 then basis * pr * grad(-10, 0, 62 + 14 * ping) else WEG, eins(0.95 * G), if da and heb > 0.3 then 0 else 1)
		local kd = t > STILL - 0.04 and t < SCHLUSS - 0.04
		stelle(koffer, C(5.2, 0, -7) * grad(0, -8, 0), eins(1), kd)
		mikro(if kd then basis * C(2.7, 0, -8.6) * grad(0, -50, 0) else WEG, eins(1), if kd then 0 else 1)
		local mo = k.Position
		mausschatten(basis * C(mo.X, 0.3, mo.Z), 4, if da and mo.Y < 2 then 0.5 else 1)
		for i, f in herzen do
			local z = JUBEL + 0.10 + 0.075 * i
			if t > z + 1.1 then
				z += 1.95
			end
			local x = rampe(t, z, z + 1.3)
			local ja = x > 0 and x < 1
			local a = i * 2.39996
			local hp: Vector3 = basis * (mo + V(math.sin(a) * (2 + 9 * raus(x)), 2 + 9 * x, math.cos(a) * (2 + 7 * raus(x))))
			if (hp - cam.CFrame.Position).Magnitude < 6.5 then
				ja = false
			end
			f(hp, 1.7 * schwung(math.min(x * 6, 1)) + 0.01, if ja then x ^ 3 else 1, 14 * math.sin(t * 6 + i))
		end
		for i, f in zeichen do -- Musiknoten aus der Gitarre
			local aktiv = (t > GRIFF and t < ERWACHT) or (t > HEBEN and t < RIESE) or t > SCHLUSS
			local z = (i / 26 + t * 0.7) % 1
			local a = i * 2.39996
			local o = held(t) + V(-1, 3.4, -1)
			local ja = aktiv or (i == 1 and t > PLING and t < PLING + 0.8)
			if i == 1 and t > PLING and t < PLING + 0.8 then
				z = (t - PLING) / 0.8
				f(basis * (mo + V(-1.6 - 0.6 * z, 3.4 + 2.2 * z, -1.2)), 1.3, z ^ 2, 10 * math.sin(t * 9))
			else
				f(basis * (o + V(math.sin(a) * (2 + 6 * z), 1 + 7 * z, math.cos(a) * (2 + 5 * z) - 1)), 1.5, if ja and huegel(z) > 0.1 then 1 - 0.9 * huegel(z) else 1, 18 * math.sin(t * 5 + i))
			end
		end
	end

	local function zeichneWorte(t: number)
		local fov = math.rad(cam.FieldOfView)
		local hh = 3 * math.tan(fov / 2)
		local seiten = cam.ViewportSize.X / math.max(cam.ViewportSize.Y, 1)
		for i, f in worte do
			local z = ({ NOTE, NOTE + SCHLAG, NOTE + SCHLAG * 2, NOTE + SCHLAG * 3, NOTE + SCHLAG * 4, ROCK + 0.16, SCHLUSS + 0.5, JUBEL + 0.12 })[i]
			local d = ({ 0.29, 0.29, 0.29, 0.29, 0.40, 0.84, 1.3, 0.60 })[i]
			local x = rampe(t, z, z + 0.07)
			local weg = rampe(t, z + d - 0.05, z + d)
			local ja = eigene and t > z and weg < 1
			local b = math.min(hh * 1.2, hh * seiten * 1.6) * (1 + (if seiten < 1 then 0.12 else 0.5) * (1 - x) + 0.06 * (t - z))
			local wo = ({ V(-0.44, 0.42, 0), V(0.44, 0.42, 0), V(-0.44, 0.36, 0), V(0.44, 0.36, 0), V(0, 0.50, 0), V(0.42, 0.50, 0), V(0, 0.60, 0), V(-0.30, 0.52, 0) })[i]
			local sx = if seiten < 1 then 0 else wo.X * hh * seiten
			f(if ja then cam.CFrame * C(sx, wo.Y * hh * (if seiten < 1 then 1.05 else 1), -3) * grad(0, 180, 0) * grad(0, 0, if i % 2 == 0 then 6 else -5) else WEG, b, b * 0.3125, if ja then weg else 1)
		end
	end

	local function zeichneFunken(t: number)
		for i, q in pegel do -- Equalizer rund um den Einschlag
			local aussen = i <= 32
			local a = if aussen then i / 32 * math.pi * 2 else i / 22 * math.pi * 2
			local r = if aussen then 20.2 else 14
			local e = t - ZU - (if aussen then 0.07 else 0)
			local ja = e > 0 and e < 0.5
			local h = 46 * math.exp(-math.max(e, 0) * 3.2) * (0.35 + 0.65 * math.abs(math.sin(i * 2.1 + math.floor(t * 24) * 1.3))) * rampe(e, 0, 0.07) + 0.2
			q(if ja then basis * C(math.sin(a) * r, 0, -62 + math.cos(a) * r) * grad(0, math.deg(a), 0) else WEG, V(if aussen then 2.6 else 2.2, h, 1.2), if ja then 0.06 + rampe(e, 0.42, 0.5) else 1)
		end
		for i, q in flammen do -- Pyrotechnik an der Bühnenkante
			local n = if i % 2 == 0 then 1 else -1
			local x = (10 + 5.4 * math.floor((i - 1) / 2)) * n
			local h = 0
			for _, z: number in { GRIFF, BRUELL, ROCK + 0.16, ROCK + 0.55, SCHLUSS + 0.85, SCHLUSS + 1.45 } do
				local e = t - z - 0.03 * math.floor((i - 1) / 2)
				if e > 0 and e < 0.6 and not (t > STAND - 0.06 and t < STILL) and not (z == BRUELL and i < 7) then
					h = math.max(h, raus(rampe(e, 0, 0.12)) * (1 - rampe(e, 0.25, 0.6)))
				end
			end
			local hoch = 17 * h * (0.85 + 0.25 * math.sin(t * 50 + i * 2))
			for j, f in q do
				f(if h > 0.02 then basis * C(x, 0.4, -12) * grad(0, t * 900 + 60 * i, 0) else WEG, if j == 1 then V(11 * h, hoch, 11 * h) else V(6 * h, hoch * 0.66, 6 * h), if h > 0.02 then (if j == 1 then 0.25 else 0.05) else 1)
			end
		end
		for i, f in schall do
			local z, von_, nach, gr, dauer = 0, V(0, 0, 0), V(0, 0, 0), 0, 0.5
			if t < BAHN then -- erster Akkord
				z, von_, nach, gr = GRIFF + 0.05 * (i - 1), V(0, 3, -1), V(0, 6, -70), 34
			elseif t < BRUELL - 0.1 then
				local k = math.clamp(math.floor((t - NOTE) / SCHLAG), 0, 4)
				z, von_, nach, gr = NOTE + SCHLAG * k + 0.03 * (i % 3), bahnort(SPUREN[k + 1], 0) + V(0, 0.8, 5.6), bahnort(SPUREN[k + 1], 0.02) + V(0, 5, 0), 5
				dauer = if i <= 3 then 0.22 else 0
			else -- der Schädel brüllt
				z, von_, nach, gr, dauer = BRUELL + 0.055 * (i - 1), V(0, 8, 36), V(0, 58, -90), 46, 0.42
			end
			local x = if dauer > 0 then rampe(t, z, z + dauer) else 0
			local ja = x > 0 and x < 1 and t < HEBEN + 0.2
			local p = von_:Lerp(nach, x)
			f(if ja then basis * CFrame.lookAt(p, nach + (nach - von_).Unit) else WEG, V(gr * (0.12 + 0.88 * x), gr * (0.12 + 0.88 * x), gr * 0.6), if ja then 0.15 + 0.85 * x ^ 2 else 1)
		end
		for i, f in kraenze do
			local z: number, R: number, wo: Vector3 = 0, 0, V(0, 0, 0)
			if i <= 5 and t < BRUELL then
				z, R, wo = NOTE + SCHLAG * (i - 1), if i == 5 then 15 else 9, bahnort(SPUREN[i], 0) + V(0, 1, 0)
			elseif t < ZU then
				z, R, wo = BLITZ + 0.05 * (i % 3), if i <= 6 then 0 else 16, V(0, 74, 0)
			elseif t < ROCK then
				z, R, wo = ZU + 0.06 * (i % 3), if i <= 7 then 0 else 90, V(0, 5, -60)
			else -- Feuerwerk über dem Stadion
				local s0 = if t < STAND then ROCK + 0.1 else SCHLUSS + 0.05
				z = s0 + 0.19 * (i - 1)
				if t > z + 0.95 and t > SCHLUSS then
					z += 1.0
				end
				wo = V(({ -90, 70, -30, 120, 20, -130, 96, -60, 44, -8 })[i] :: number, 96 + 14 * (i % 4), 60 + 12 * (i % 3))
				R = 30 + 5 * (i % 4)
			end
			local x = rampe(t, z, z + (if t < BRUELL then 0.3 elseif t > ROCK then 0.9 else 0.5))
			local ja = x > 0 and x < 1 and R > 0
			f(if ja then basis * C((wo :: Vector3) + V(0, -5 * x * x * (if t > ROCK then 1 else 0), 0)) * grad(0, i * 47, 0) else WEG, eins(R * raus(x) + 0.5), if ja then x ^ 2.2 else 1)
		end
		local a, m, R, H, D, boden = GRIFF, V(0, 2, -2), 16, 10, 0.7, false
		for _, e: { any } in { { NOTE, bahnort(SPUREN[1], 0), 9, 9, 0.4, false }, { NOTE + SCHLAG, bahnort(SPUREN[2], 0), 9, 9, 0.4, false }, { NOTE + SCHLAG * 2, bahnort(SPUREN[3], 0), 9, 9, 0.4, false }, { NOTE + SCHLAG * 3, bahnort(SPUREN[4], 0), 9, 9, 0.4, false }, { NOTE + SCHLAG * 4, bahnort(SPUREN[5], 0), 16, 15, 0.7, false }, { BLITZ, V(0, 73, 0), 20, 12, 0.7, false }, { ZU, V(0, 1, -62), 88, 66, 1.4, true }, { ROCK + 0.16, V(0, 1, -12), 40, 34, 0.9, true }, { JUBEL, V(5, 5, -7), 12, 9, 0.8, false } } do
			if t >= e[1] then
				a, m, R, H, D, boden = e[1], e[2], e[3], e[4], e[5], e[6] == true
			end
		end
		for i, q in funken do
			local x = rampe(t, a, a + D * q.d)
			local ja = x > 0.004 and x < 0.96 and not (t > STAND - 0.06 and t < STILL)
			local function wo(xx: number): Vector3
				local r = R * q.v * raus(xx)
				local y = H * (q.h * 5.2 * xx * (1 - xx) - 0.7 * xx * xx)
				return m + V(math.sin(q.a) * r, if boden then math.max(y, -m.Y + 0.3) else y, math.cos(q.a) * r)
			end
			local p0, p1 = wo(x), wo(x + 0.03)
			local g = q.s * R ^ 0.6 * 0.30
			q.f(if ja then basis * CFrame.lookAt(p0, if (p1 - p0).Magnitude > 0.001 then p1 else p0 + V(0, 0.1, 1)) else WEG, V(g * 0.8, g * 0.8, g * 2.6 * (1 - x)), if ja then rampe(x, 0.7, 1) else 1)
		end
		for i, q in brocken do
			local x = rampe(t, ZU, ZU + 1.5 * (0.7 + 0.3 * q.v))
			local ja = x > 0 and x < 1 and t < STAND - 0.06
			local r = 82 * q.v * raus(x)
			q.f(if ja then basis * C(math.sin(q.a) * r, 44 * q.h * 5.4 * x * (1 - x), -62 + math.cos(q.a) * r) * grad(q.d * x, q.d * x * 0.6, 40 * i) else WEG, eins(q.s * 1.7 * (1 - 0.5 * x)), if ja then 0 else 1)
		end
		for i, q in konfetti do
			local z = if t < STILL - 0.04 then ROCK + 0.3 else JUBEL + 0.05
			local e = t - z
			local ja = e > 0 and not (t > STAND - 0.06 and t < STILL)
			local y = 6 + (q.y - 13 * e) % 60
			local auf_ = rampe(e, 0, 0.5)
			q.f(if ja then basis * C(q.x + 2 * math.sin(t * 3 + q.p), y * auf_ + 2, q.z) * grad(q.d * t, q.d * t * 0.7, 40 * i) else WEG, V(q.s, 0.06, q.s * 0.6), if ja then 0 else 1)
		end
		for i, q in schwaden do -- Trockeneisnebel am Schädel
			local x = rampe(t, ERWACHT - 0.1 + 0.03 * (i % 6), ERWACHT + 1.3)
			local ja = x > 0 and x < 1
			local n = if i % 2 == 0 then 1 else -1
			q.f(basis * V(n * (9 + 24 * q.v * raus(x) + (i % 5) * 3), 1 + 11 * q.v * x, 27 - 9 * x), q.g * (0.4 + 0.9 * x), if ja then 0.15 + 0.85 * x ^ 1.5 else 1, 50 * i + 90 * x)
		end
		for i, q in staub do
			local b, bm2, br, bh, bd = GRIFF, V(0, 0.6, -2), 12, 2, 0.6
			for _, e: { any } in { { BLITZ, V(0, 66, 0), 14, 3, 0.6 }, { ZU, V(0, 2, -62), 80, 12, 1.0 }, { ROCK + 0.16, V(0, 1, -10), 44, 5, 0.9 }, { SCHLUSS, V(0, 1, 0), 34, 4, 1.2 } } do
				if t >= e[1] then
					b, bm2, br, bh, bd = e[1], e[2], e[3], e[4], e[5]
				end
			end
			local x = rampe(t, b, b + bd * (0.65 + 0.35 * q.v))
			local ja = x > 0 and x < 1
			local w = (if br > 40 then 0.4 + 0.6 * raus(x) else raus(x)) * br * q.v
			q.f(basis * (bm2 + V(math.sin(q.a) * w, 1 + bh * x * (0.5 + 0.5 * q.v), math.cos(q.a) * w)), q.g * (br / 90 + 0.06) * (0.5 + raus(x)), if ja then mix(0.70, 1, x) else 1, 40 * i + 50 * x)
		end
		for i, f in ringe do
			local z = ({ GRIFF, GRIFF + 0.10, GRIFF + 0.20, ZU, ZU + 0.10, ZU + 0.22, ROCK + 0.16, SCHLUSS + 0.05 })[i]
			local g = ({ 110, 90, 70, 200, 150, 110, 60, 60 })[i]
			local wo = if i <= 3 then V(0, 0, -1) elseif i <= 6 then V(0, 0, -62) elseif i == 7 then LANDE else V(0, 0, 0)
			local x = rampe(t, z, z + (if g > 100 then 0.8 else 0.5))
			local ja = x > 0 and x < 1
			f(basis * C(wo + V(0, 0.4 + 0.05 * i, 0)), g * raus(x) + 2, if ja then 0.1 + 0.9 * x else 1)
		end
		local k: number, bo: Vector3, bg: number = 0, V(0, 0, 0), 0
		for _, e: { any } in { { GRIFF, V(0, 2.6, -2), 7, 12 }, { NOTE + SCHLAG * 4, bahnort(SPUREN[5], 0), 9, 12 }, { ERWACHT, V(0, 30, 34), 26, 9 }, { BLITZ, V(0, 73, 0), 16, 9 }, { RIESE + 0.2, V(0, 90, 0), 22, 8 }, { ZU, V(0, 9, -60), 84, 9 }, { ROCK + 0.09, V(0, 3, -34), 9, 12 }, { JUBEL, V(5, 6, -7), 9, 10 } } do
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
			local i = (zahl - 1) % 5 + 1
			local s: CFrame = welt:Inverse() * (k.start :: CFrame)
			local h = s.Position.Y
			local da = t < ZU + 0.9
			local tn = NOTE + SCHLAG * (i - 1)
			local w = i * 72
			local schweb = V(9 * math.sin(math.rad(w + 90 * t)), 62 + 3 * math.sin(t * 5 + i), -62 + 9 * math.cos(math.rad(w + 90 * t)))
			local cf = s
			if t < BAHN + 0.1 then -- der Akkord schüttelt durch
				local e = rampe(t, GRIFF, GRIFF + 0.35)
				cf = C(0, 3.4 * huegel(e), 0) * s * grad(0, 0, 7 * math.sin(t * 70 + i) * math.exp(-(t - GRIFF) * 2.4))
			elseif t < tn then
				local x = rampe(t, BAHN + 0.1, BAHN + 0.75)
				local ziel_ = C(bahnort(SPUREN[i], math.clamp(lauf(t, i), 0, 1.0)) + V(0, 1.2 + h, 0)) * grad(0, 180, 0) * grad(0, 0, 9 * math.sin(t * 18 + i))
				cf = s:Lerp(ziel_, weich(x)) * C(0, 26 * huegel(x), 0) * grad(0, 360 * x, 0)
			elseif t < BRUELL + 0.15 then -- getroffen!
				local x = rampe(t, tn, tn + 0.62)
				local von_ = bahnort(SPUREN[i], 0) + V(0, 1.2 + h, 0)
				cf = C(von_:Lerp(schweb, raus(x)) + V(0, 14 * huegel(x), 0)) * grad(900 * raus(x) + 160 * t, 80 * i, 260 * x)
			elseif t < ZU then -- der Schrei fegt sie herunter, Sterne sehen auf der runden Bühne
				local x = rampe(t, BRUELL + 0.15, HEBEN + 0.10)
				local unten_ = V(11 * math.sin(math.rad(w)), h - 1.4, -62 + 11 * math.cos(math.rad(w)))
				local r = if x < 0.5 then V(math.sin(t * 90 + i), math.cos(t * 80 + i), 0) * 1.2 else V(0, 0, 0)
				local y = 1.2 * math.abs(math.sin(t * 9 + i)) * (if x >= 1 and t < HIEB then 0.3 else 0)
				cf = C(schweb:Lerp(unten_, x * x) + r + V(0, y, 0)) * grad(720 * (1 - x), w + 180 + 40 * math.sin(t * 3 + i), 14 * math.sin(t * 7 + i))
			elseif t < ZU + 0.9 then
				local x = rampe(t, ZU, ZU + 0.9)
				cf = C(V(11 * math.sin(math.rad(w)), h, -62 + 11 * math.cos(math.rad(w))) + V(70 * x * math.sin(math.rad(w)), 190 * x - 60 * x * x, 70 * x * math.cos(math.rad(w)))) * grad(1300 * x, 400 * x, 700 * x)
			end
			for _, q in k.teile do
				local kopie: BasePart, orig: BasePart, rel: CFrame = q[2], q[1], q[3]
				kopie.Transparency = if da then orig.Transparency else 1
				if da then
					kopie.CFrame = welt * cf * rel
				end
			end
			k.schatten(welt * C(s.X, 0.4, s.Z), 5, if t > GRIFF and t < BAHN + 0.2 then 0.5 else 1)
		end
	end

	local function zeichne(t: number)
		local ort = held(t)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local lage, fov = kamera(t, hochkant, nil)
			if t >= HEBEN - 0.04 and t < BLITZ - 0.18 then -- kreist um die Hebebühne nach oben
				local x = rampe(t, HEBEN - 0.04, BLITZ - 0.18)
				local a = math.rad(mix(150, 215, x))
				local weit = (if hochkant then 21 else 17) - 4 * x
				local b2 = ort + V(0, 4.4, 0)
				lage = CFrame.lookAt(b2 + V(math.sin(a) * weit, mix(-3.4, 3.5, x), math.cos(a) * weit), b2 + V(0, 0.6, 0))
				fov = 66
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
		zeichneWelt(t, cam.CFrame.Position)
		zeichneFans(t)
		zeichneBuehne(t)
		zeichneSchaedel(t)
		zeichneBahn(t)
		zeichnePuppen(t)
		zeichneStand(t)
		zeichneMaus(t)
		zeichneHeld(t, kopfT.CFrame, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0), rumpf.CFrame)
		zeichneWorte(t)
		zeichneFunken(t)
		schatten(basis * C(ort.X, hoehe(t) * (if t < HIEB then 1 else 0) + 0.3, ort.Z), 6, if ort.Y < 8 or t < HIEB then 0.45 else 1)

		if eigene and cc then
			if mitBuehne then
				local k = kraft(t, { BLITZ, BRUELL, ZU }, 3)
				Lighting.Brightness = 1.8 + 0.8 * math.min(k, 1)
				Lighting.Ambient = RGB(110, 88, 140)
				Lighting.OutdoorAmbient = RGB(110, 88, 140)
				Lighting.ColorShift_Top = RGB(40, 14, 44)
				Lighting.FogColor = RGB(52, 20, 84)
				Lighting.FogStart, Lighting.FogEnd = 260, 3400
			end
			local hell, kontrast, satt = -0.02, 0.2, 0.14
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { GRIFF, 0.05, 8 }, { NOTE + SCHLAG * 4, 0.05, 7 }, { BLITZ, 0.12, 7 }, { ZU, 0.10, 5 }, { JUBEL, 0.05, 6 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			if t > STILL - 0.04 and t < JUBEL then
				hell -= 0.05
				satt -= 0.25
			end
			for _, b: { any } in { { NOTE + SCHLAG * 4, RGB(240, 200, 255) }, { BLITZ, RGB(236, 255, 190) }, { ZU, RGB(240, 255, 200) } } do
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
	local name = "Donnerriff" .. tostring(start)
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
			warn("Donnerriff:", fehler)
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
		warn("Donnerriff konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L3) und Knopf auf dem Handy
ContextActionService:BindAction("Donnerriff", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE)
ContextActionService:SetTitle("Donnerriff", "Gitarre")
