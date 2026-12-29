--!strict
-- Frostfuchs (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(18, 26, 66) -- Kontur
local GLUTROT = RGB(150, 230, 255) -- Kontur, wenn etwas glüht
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
	fu_leib = 0.20, fu_kopf = 0.17, fu_kiefer = 0.13, fu_bein1 = 0.17, fu_bein2 = 0.15, fu_schenkel = 0.17, fu_schweif = 0.035, fu_spitze = 0.035,
	flocke = 0.010, eisblatt = 0.008, kristalle = 0.02, scholle1 = 0.03, scholle2 = 0.03, scholle3 = 0.03, wuerfel = 0.06, schanze = 0.4,
	pi_schwarz = 0.045, pi_fluegel = 0.04, pi_tafel = 0.03, fa_rippe = 0.012, fa_knauf = 0.016, kapuze = 0.022, fellrand = 0.022, fellkragen = 0.02, schneemuetze = 0.022, schneehaufen = 0.05,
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
			p.Reflectance = if textur == "silber" then 0.22 elseif textur == "eis_t" or textur == "blatt_t" then 0.20 elseif textur == "eissee_t" then 0.30 else 0 -- Metall spiegelt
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
local UNTER, FUCHS, LANDET, LAUF = 2.30, 3.35, 4.05, 4.60 -- Licht unter dem Eis, der Fuchs bricht hervor, landet, läuft los
local RAMPE, ABFLUG, WIRBEL, STEHT = 5.70, 6.40, 7.55, 8.35 -- Eiswelle hinauf, in den Himmel, die Riesenflocke wächst, der Fuchs steht dahinter
local SCHLAG, RUTSCH, PING, SCHNUPPER, NIESEN, SCHLUSS = 9.30, 12.00, 13.15, 14.20, 15.02, 15.95
local FERN = -CFG.ENTFERNUNG
local EIS_L, SCHNEE = RGB(150, 240, 255), RGB(226, 240, 255)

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
-- pin hält hier die Neigung des Fächers (x vor/zurück, z zur Seite)
local WARTEN = pose({ root = { 0, 12, 0 }, ra = { 14, 0, 26 }, la = { -8, 0, -20 }, rb = { 4, 0, 10 }, lb = { -6, 0, -11 }, kopf = { 2, -10, 0 }, pin = { -60, 0, -30 } })
local OEFFNEN = pose({ root = { 4, 14, 0 }, ra = { 100, 0, 74 }, la = { -10, 0, -44 }, rb = { 12, 0, 14 }, lb = { -14, 0, -14 }, kopf = { 6, -12, 0 }, pin = { 0, 180, 14 } })
local AUSHOLEN = pose({ root = { 10, -30, 0 }, ra = { 168, 0, 30 }, la = { 60, 0, -60 }, rb = { 20, 0, 14 }, lb = { -20, 0, -14 }, kopf = { 8, 26, 0 }, pin = { 24, 0, 0 } })
local SENKEN = pose({ root = { -26, 26, 0 }, ra = { 46, 0, -10 }, la = { -40, 0, -40 }, rb = { 44, 0, 14 }, lb = { -30, 0, -14 }, kopf = { 20, -20, 0 }, tief = { 0.7 }, pin = { -84, 0, 0 } })
local STAUNEN = pose({ root = { 12, 0, 0 }, ra = { 30, 0, 40 }, la = { 20, 0, -40 }, rb = { 8, 0, 14 }, lb = { -8, 0, -14 }, kopf = { 34, 0, 0 }, pin = { -40, 0, -20 } })
local SPRINGEN = pose({ root = { -20, 0, 0 }, ra = { 150, 0, 20 }, la = { 120, 0, -30 }, rb = { 70, 0, 8 }, lb = { -40, 0, -8 }, kopf = { 18, 0, 0 }, pin = { 10, 0, 0 } })
local REITEN = pose({ root = { -10, -52, 0 }, ra = { 10, 0, 104 }, la = { -4, 0, -84 }, rb = { 34, 0, 40 }, lb = { -10, 0, -36 }, kopf = { 4, 46, 0 }, tief = { 0.5 }, pin = { 0, 0, -78 } })
local STOLZ = pose({ root = { 0, 0, 0 }, ra = { 172, 0, 8 }, la = { 20, 0, -70 }, rb = { 16, 0, 16 }, lb = { -16, 0, -16 }, kopf = { 0, 0, 0 }, pin = { 10, 0, 26 } })
local FEGEN = pose({ root = { -34, 0, 0 }, ra = { 60, 0, 0 }, la = { -60, 0, -50 }, rb = { 50, 0, 14 }, lb = { -34, 0, -14 }, kopf = { 20, 0, 0 }, pin = { -112, 0, 0 } })
local ZUFRIEDEN = pose({ root = { 2, 0, 0 }, ra = { 16, 0, 44 }, la = { -6, 0, -40 }, rb = { 6, 0, 12 }, lb = { -8, 0, -13 }, kopf = { 2, -24, 0 }, pin = { -30, 180, 40 } })
local STARR = pose({ root = { -6, 0, 0 }, ra = { 60, 0, 86 }, la = { 60, 0, -86 }, rb = { 10, 0, 20 }, lb = { -10, 0, -20 }, kopf = { -10, 0, 0 }, pin = { 0, 180, 60 } })
local GEDREHT = pose({ root = { 0, 180, 0 }, ra = { 20, 0, 30 }, la = { 20, 0, -30 }, rb = { 6, 0, 12 }, lb = { -6, 0, -12 }, kopf = { -4, 0, 0 }, pin = { -20, 0, 30 } })
local JUBEL = pose({ root = { 6, 180, 0 }, ra = { 160, 0, 34 }, la = { 14, 0, -56 }, rb = { 10, 0, 16 }, lb = { -10, 0, -16 }, kopf = { 8, 0, 0 }, pin = { 0, 0, 16 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.18, WARTEN }, { 1.36, OEFFNEN }, { GRIFF - 0.26, OEFFNEN }, { GRIFF - 0.10, AUSHOLEN }, { GRIFF + 0.02, SENKEN }, { 2.45, SENKEN }, { 2.85, STAUNEN }, { 4.74, STAUNEN }, { 4.84, SPRINGEN }, { 4.98, SPRINGEN }, { 5.10, REITEN }, { STEHT, REITEN }, { STEHT + 0.22, STOLZ }, { SCHLAG - 0.14, STOLZ },
	{ SCHLAG + 0.02, FEGEN }, { 11, FEGEN }, { 11.6, ZUFRIEDEN }, { NIESEN, ZUFRIEDEN }, { NIESEN + 0.10, STARR }, { SCHLUSS - 0.02, STARR }, { SCHLUSS + 0.16, GEDREHT }, { SCHLUSS + 0.34, GEDREHT }, { SCHLUSS + 0.56, JUBEL }, { 99, JUBEL },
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
	{ 0, 1.14, V(-34, 24, 124), V(5, 4.4, 30), V(20, 40, -120), V(0, 13, -60), 74, 66, { 1.0, 0.8 } },
	{ 1.14, GRIFF - 0.04, V(-6.4, 1.3, -10.4), V(-4.6, 2.2, -9.2), V(1.0, 4.4, 0), V(0.8, 4.6, 0), 62, 58, { 1.3, 0.8 } },
	{ GRIFF - 0.04, 2.50, V(-9, 5.5, 13), V(-5, 12, 15), V(0, 2, -14), V(0, 1, -58), 72, 70, { 1.1, 0.7 } },
	{ 2.50, FUCHS, V(5, 52, -34), V(-4, 40, -44), V(0, 0, -62), V(0, 0, -62), 70, 62, { 1.1, 1 } },
	{ FUCHS, LANDET + 0.02, V(-31, 2.6, 25), V(-36, 2.2, 22), V(-2, 27, -50), V(12, 36, -2), 86, 94, { 1.0, 0.9 } }, -- er springt über dich hinweg
	{ LANDET + 0.02, 4.81, V(-40, 5, -4), V(-33, 7, -10), V(-6, 11, 36), V(-7, 14, 22), 74, 74, { 1.0, 0.9 } },
	{ 4.81, 5.60, V(36, 6, -30), V(30, 5, -38), V(0, 15, -4), V(0, 16, -4), 74, 80, { 1.2, 0.9 } }, -- nebenher
	{ 5.60, ABFLUG + 0.04, V(27, 27, 27), V(31, 30, 36), V(0, 13, -14), V(0, 17, -10), 76, 86, { 1.0, 0.9 } },
	{ ABFLUG + 0.04, 7.70, V(-31, 26, -30), V(-36, 22, -20), V(0, 16, 2), V(0, 16, 0), 76, 84, { 1.15, 1 } },
	{ 7.70, STEHT + 0.10, V(-40, 128, -250), V(-22, 136, -262), V(0, 142, -334), V(0, 143, -338), 72, 66, { 1.0, 0.9 } },
	{ STEHT + 0.10, SCHLAG + 0.14, V(-15, 158, -430), V(-8, 160, -415), V(2, 156, -386), V(2, 150, -366), 70, 78, { 1.1, 0.8 } }, -- hinter dir geht der Fächer auf
	{ SCHLAG + 0.14, 10.02, V(-14, 40, -34), V(-8, 30, -26), V(0, -10, 24), V(0, -16, 26), 80, 92, { 1.0, 0.9 } }, -- mit der Flocke
	{ 10.02, ZU + 0.05, V(-30, 4, 4), V(-27, 5, -2), V(0, 90, -160), V(0, 14, -64), 86, 80, { 1.0, 0.9 } },
	{ ZU + 0.05, RUTSCH - 0.04, V(-40, 17, -6), V(-54, 38, 10), V(0, 11, -62), V(0, 12, -62), 80, 72, { 1.0, 0.9 } },
	{ RUTSCH - 0.04, PING - 0.04, V(-16, 9, -2), V(-9, 6, 6), V(1, 7, -44), V(1, 3.4, -18), 72, 64, { 1.25, 0.8 } },
	{ PING - 0.04, SCHNUPPER - 0.04, V(7.5, 3.4, -7.4), V(10, 3.4, -8.6), V(22, 4.4, -15), V(22, 4.6, -15), 66, 60, { 1.25, 1 } },
	{ SCHNUPPER - 0.04, SCHLUSS - 0.04, V(10.6, 3.6, -21), V(9.4, 4.2, -18), V(-1.4, 10.0, 2), V(-1.2, 8.4, 0), 72, 70, { 1.15, 0.9 } },
	{ SCHLUSS - 0.04, 99, V(2.6, 4.4, 4.5), V(12, 13, 38), V(0, 4.6, -5), V(0, 14.5, -20), 58, 70, { 1.0, 0.7 } },
}
local STOESSE = { { GRIFF, 1.8, 4 }, { FUCHS, 3.6, 3 }, { LANDET, 2.8, 4 }, { RAMPE, 1.4, 3 }, { ABFLUG, 1.8, 4 }, { STEHT, 1.4, 3 }, { SCHLAG, 3.4, 3 }, { ZU, 6.5, 2.2 }, { NIESEN, 3.6, 4 } }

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
	local w = 0.35 * (rampe(t, LAUF, ABFLUG) * (if t < ABFLUG then 1 else 0) + rampe(t, SCHLAG + 0.1, ZU) * (if t < ZU then 1 else 0))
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
	{ 1.24, WUSCH_TON, 1.6, 0.8 }, { GRIFF, KNALL_TON, 1.3, 1.0 }, { UNTER, WUSCH_TON, 0.45, 1.4 }, { FUCHS, KNALL_TON, 0.7, 1.8 }, { LANDET, KNALL_TON, 0.8, 1.4 }, { LAUF, WUSCH_TON, 1.0, 1.2 }, { RAMPE, WUSCH_TON, 0.8, 1.2 }, { ABFLUG, WUSCH_TON, 1.2, 1.4 },
	{ WIRBEL, WUSCH_TON, 0.5, 1.6 }, { WIRBEL + 0.5, KLICK_TON, 0.6, 1.6 }, { STEHT + 0.2, KLICK_TON, 0.9, 1.4 }, { SCHLAG, WUSCH_TON, 0.45, 2 }, { SCHLAG, KNALL_TON, 1.3, 1.6 }, { ZU, KNALL_TON, 0.35, 2 }, { ZU + 0.2, KLICK_TON, 0.7, 2 },
	{ RUTSCH, WUSCH_TON, 0.8, 1.2 }, { PING + 0.35, KLICK_TON, 1.2, 1.2 }, { PING + 0.55, KLICK_TON, 1.3, 1.2 }, { PING + 0.85, KLICK_TON, 0.7, 1.4 }, { NIESEN, KNALL_TON, 1.5, 1.6 }, { SCHLUSS, WUSCH_TON, 0.8, 1.2 },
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
	meine.Name = "FrostfuchsEffekte"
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
	-- Der zugefrorene See
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local wolken: { { f: Sprite, p: Vector3, g: number } } = {}
	local himmel: Form? = nil
	local deckel: Form? = nil
	local lichter: { { f: Karte, a: number, h: number, g: number, p: number, w: number } } = {}
	local spiegel: { { f: Karte, x: number, z: number, d: number, p: number } } = {}
	local fenster: { { f: Sprite, p: Vector3 } } = {}
	local rauch: { { f: Sprite, p: Vector3, u: number } } = {}
	local schnee: { { f: Sprite, x: number, y: number, z: number, g: number, p: number } } = {}
	local function dazu(f: Form, cf: CFrame, s: Vector3?)
		table.insert(statisch, { f = f, cf = cf, s = s })
	end
	local function tanne(x: number, y: number, z: number, g: number)
		local cf = C(x, y, z) * grad(0, x * 37 + z * 11, 0)
		dazu(form("tanne", "tanne_t", nil, true), cf, eins(g))
		dazu(form("tannenschnee", "schnee_t", nil, true), cf, eins(g))
		dazu(form("tannenstamm", "holz_t", nil, true), cf, eins(g))
	end
	if mitBuehne then
		himmel = form("himmel", "himmel_t", nil, true)
		dazu(form("see", "eissee_t", nil, true), C(0, 0, FERN))
		dazu(form("schneeland", "schnee_t", nil, true), C(0, 0, FERN))
		deckel = form("deckel", "eissee_t", nil, true)
		for i, p in { { -66, 14, 1 }, { 70, -14, 0 }, { -78, -118, 0 }, { 84, -136, 1 }, { 74, 84, 1 }, { -80, 104, 0 } } do -- kleine Inseln
			dazu(form("schneehaufen", "schnee_t", nil, true), C(p[1], -0.6, p[2]) * grad(0, i * 50, 0), V(6.4, 1.1, 6.0))
			if p[3] == 1 then
				local cf = C(p[1], 1.4, p[2]) * grad(0, math.deg(math.atan2(-p[1], -p[2] - 30)), 0)
				dazu(form("huette", "holz_t", nil, true), cf)
				dazu(form("huettenschnee", "schnee_t", nil, true), cf)
				dazu(form("huettenlicht", nil, RGB(255, 196, 92), true), cf)
				table.insert(fenster, { f = sprite("schein", RGB(255, 170, 70), 1.2), p = cf * V(0, 4.6, 7.4) })
				for k = 1, 5 do
					table.insert(rauch, { f = sprite("dunst", RGB(170, 196, 230), 0.9), p = cf * V(4, 16.4, -2), u = k / 5 })
				end
			end
			for k = 1, if p[3] == 1 then 3 else 5 do
				local a = k * 1.35 + i
				tanne(p[1] + math.sin(a) * (13 + 2 * (k % 2)), 0.4, p[2] + math.cos(a) * (12 + 2 * (k % 2)), 0.8 + 0.12 * ((k + i) % 4))
			end
		end
		for i = 1, 26 do -- Wald am Ufer
			local a = i / 26 * 6.283 + 0.1
			local r = 216 + 14 * (i % 3)
			tanne(math.sin(a) * r, 0.5 + (i % 3) * 2, FERN + math.cos(a) * r, 1.7 + 0.3 * (i % 4))
		end
		for i, p in { { -520, -700, 420, 330 }, { -160, -860, 460, 400 }, { 230, -800, 400, 300 }, { 600, -620, 430, 350 }, { 820, -120, 400, 290 }, { -840, -160, 420, 330 }, { -640, 460, 420, 300 }, { 640, 480, 440, 320 }, { 0, 760, 420, 280 } } do
			dazu(form("berg" .. tostring(i % 3 + 1), "berg_t", nil, true), C(p[1], -6, p[2]) * grad(0, i * 77, 0), V(p[3], p[4], p[3]))
		end
		for i = 1, 27 do -- Polarlicht in drei Bögen
			local k = (i - 1) % 9
			local bogen = math.floor((i - 1) / 9)
			lichter[i] = { f = karte("licht" .. tostring(bogen + 1), RGB(255, 255, 255), 1.5), a = -1.44 + k * 0.36 + bogen * 0.13, h = ({ 0.20, 0.46, 0.74 })[bogen + 1], g = ({ 330, 360, 330 })[bogen + 1], p = i * 1.7, w = 940 - 30 * bogen }
		end
		for i = 1, 14 do -- und sein Schimmer auf dem Eis
			spiegel[i] = { f = karte("spiegel" .. tostring(i % 3 + 1), RGB(255, 255, 255), 0.9), x = zufall(-120, 120), z = zufall(-190, 100), d = zufall(-30, 30), p = i * 2.1 }
		end
		for i = 1, 22 do
			local a = zufall(0, 6.283)
			local r = zufall(70, 260)
			wolken[i] = { f = sprite("wolke", RGB(200, 220, 255), 0.9), p = V(math.sin(a) * r + (if math.cos(a) > 0 then 130 * math.sign(math.sin(a)) else 0), zufall(58, 100), -330 + math.cos(a) * r), g = zufall(70, 150) }
		end
		for i = 1, 110 do
			schnee[i] = { f = sprite(if i % 5 == 0 then "flocke" .. tostring(i % 3 + 1) else "schein", RGB(240, 250, 255), 1.1), x = zufall(0, 90), y = zufall(0, 50), z = zufall(0, 90), g = if i % 5 == 0 then zufall(0.5, 1.0) else zufall(0.2, 0.5), p = zufall(0, 6) }
		end
	end
	local schanze = { form("schanze", "eis_t"), form("schanzeneis", "eis_t", nil, true) }
	local wasser = form("deckel", nil, RGB(8, 34, 74), true)
	local kante = form("bruchkante", "eis_t", nil, true)

	-- Zeichen, Frost, Licht unter dem Eis
	local siegel = bodenbild("siegel", EIS_L, 1.6)
	local frost = { bodenbild("frost", RGB(150, 200, 240), 0.62), bodenbild("frost", RGB(130, 190, 236), 0.6), bodenbild("frost", RGB(110, 170, 226), 0.55) }
	local laeufer = { bodenbild("fuchslicht1", RGB(150, 255, 236), 1.8), bodenbild("fuchslicht2", RGB(150, 255, 236), 1.8), bodenbild("fuchslicht3", RGB(150, 255, 236), 1.8) }
	local laeuferschein = bodenbild("schein", RGB(60, 220, 220), 1.4)
	local risse = {}
	for i = 1, 5 do
		risse[i] = form("kristalle", "eis_t", nil, true)
	end

	-- Der Frostfuchs
	local fuchs = {
		leib = { form("fu_leib", "fell_t"), form("fu_zeichen_l", nil, RGB(70, 255, 214), true) },
		kopf = { form("fu_kopf", "fell_t"), form("fu_nase", nil, RGB(26, 26, 50), true), form("fu_zeichen_k", nil, RGB(70, 255, 214), true) },
		auge = form("fu_auge", nil, RGB(120, 255, 232), true), pupille = form("fu_pupille", nil, RGB(16, 26, 70), true), kiefer = form("fu_kiefer", "fell_t"),
		oben = { form("fu_bein1", "fell_t"), form("fu_bein1", "fell_t"), form("fu_schenkel", "fell_t"), form("fu_schenkel", "fell_t") },
		unten = {}, schweif = {}, spitze = form("fu_spitze", "spitze_t"), schein = sprite("schein", RGB(80, 240, 220), 1.0), augen = sprite("schein", RGB(120, 255, 232), 1.4),
	}
	for i = 1, 4 do
		fuchs.unten[i] = form("fu_bein2", "fell_t")
	end
	for i = 1, 9 do
		fuchs.schweif[i] = form("fu_schweif", "schweif_t")
	end
	local band = {}
	for i = 1, 60 do
		band[i] = karte(if i % 2 == 0 then "licht1" else "licht3", RGB(255, 255, 255), 1.6)
	end
	local trab = {}
	for i = 1, 26 do
		trab[i] = { f = sprite(if i % 3 == 0 then "flocke1" else "gischt", SCHNEE, 1.1), s = zufall(-1, 1), g = zufall(5, 11) }
	end

	-- Riesenflocke und Eisblume
	local flocke, flockenlicht = form("flocke", "eis_t"), form("flocke", nil, RGB(200, 250, 255), true)
	local flockenschein = { sprite("schein", RGB(90, 220, 255), 1.4), sprite("strahlen", RGB(210, 250, 255), 1.5) }
	local wirbel = { sprite("wirbel", RGB(200, 236, 255), 1.3), sprite("wirbel", RGB(150, 255, 230), 1.1), sprite("wirbel", RGB(226, 190, 255), 1.0) }
	local schweif = {}
	for i = 1, 24 do
		schweif[i] = sprite(if i % 3 == 0 then "flocke2" elseif i % 3 == 1 then "gischt" else "schein", if i % 2 == 0 then RGB(190, 246, 255) else RGB(120, 220, 255), 1.1)
	end
	local blume = {}
	for i = 1, 24 do
		blume[i] = form("eisblatt", "blatt_t")
	end
	local herz = { form("kristalle", "eis_t"), form("kristalle", nil, RGB(190, 255, 246), true) }
	local bluetenlicht = { sprite("schein", RGB(150, 230, 255), 1.4), sprite("strahlen", RGB(220, 250, 255), 1.4) }
	local glanz = {}
	for i = 1, 16 do
		glanz[i] = { f = sprite("funkel", RGB(255, 255, 255), 2.0), a = i * 2.39996, r = zufall(6, 32), h = zufall(3, 26), p = zufall(0, 1) }
	end

	-- Eiswürfel, Schollen, Punktrichter
	local wuerfel, schollen = {}, {}
	for i = 1, 5 do
		wuerfel[i] = { f = form("wuerfel", "eis_t", RGB(190, 236, 255)), spur = karte("spiegel2", RGB(230, 250, 255), 1.0) }
		schollen[i] = form("scholle" .. tostring(i % 3 + 1), "eis_t")
	end
	local pinguine = {}
	for i = 1, 3 do
		pinguine[i] = {
			teile = { form("pi_schwarz", "pinguin_t"), form("pi_weiss", "weiss_t", nil, true), form("pi_gelb", nil, RGB(255, 160, 40), true), form("pi_schal", "schal_t", nil, true) }, auge = form("pi_auge", nil, RGB(20, 20, 34), true),
			fluegel = { form("pi_fluegel", "pinguin_t"), form("pi_fluegel", "pinguin_t") }, tafel = form("pi_tafel", ({ "t_10", "t_9", "t_3" })[i]), stiel = form("pi_stiel", "holz_t", nil, true), haufen = form("schneehaufen", "schnee_t", nil, true),
		}
	end

	-- Fächer, Kapuze, Kragen
	local blaetter, rippen = {}, {}
	for i = 1, 13 do
		blaetter[i] = form("fa_blatt" .. tostring(i), "faecher_t", nil, true)
		rippen[i] = form("fa_rippe", "silber")
	end
	local griff = { form("fa_knauf", "silber"), form("fa_quaste", nil, RGB(214, 48, 72), true) }
	local faecherlicht = sprite("schein", EIS_L, 1.2)
	local tracht = { form("kapuze", "stoff_t"), form("fellrand", "weiss_t"), form("fellkragen", "weiss_t") }
	local muetze, haufen = form("schneemuetze", "schnee_t"), form("schneehaufen", "schnee_t")
	local hauch = {}
	for i = 1, 6 do
		hauch[i] = sprite("dunst", RGB(220, 240, 255), 0.9)
	end
	local wind = {} -- der Fächerstoß
	for i = 1, 28 do
		wind[i] = { f = sprite(if i % 4 == 0 then "flocke3" else "gischt", if i % 2 == 0 then RGB(230, 250, 255) else RGB(150, 236, 255), 1.1), a = i * 2.39996, r = zufall(0.2, 1), g = zufall(8, 18), v = zufall(0.7, 1.2) }
	end
	local nieser = {}
	for i = 1, 34 do
		nieser[i] = { f = sprite(if i % 3 == 0 then "flocke1" else "gischt", RGB(244, 252, 255), 1.1), a = i * 2.39996, r = zufall(0.1, 1), g = zufall(2, 6), v = zufall(0.6, 1.2) }
	end

	-- Funken, Splitter, Schneestaub
	local kraenze: { Form } = {}
	for i = 1, 4 do
		kraenze[i] = form("funkenkranz", nil, if i % 2 == 0 then RGB(236, 254, 255) else RGB(120, 224, 255), true)
	end
	local funken = {}
	for i = 1, 70 do
		funken[i] = { f = form("funke", nil, if i % 3 == 0 then RGB(255, 255, 255) elseif i % 3 == 1 then RGB(140, 240, 255) else RGB(190, 160, 255), true), a = i * 2.39996, v = zufall(0.35, 1.15), h = zufall(0.4, 1.3), d = zufall(0.8, 1.25), s = zufall(0.7, 1.4) }
	end
	local brocken = {}
	for i = 1, 34 do
		brocken[i] = { f = form(if i % 3 == 0 then "scholle" .. tostring(i % 2 + 1) else "splitter" .. tostring(i % 2 + 1), "eis_t"), a = i * 2.39996, v = zufall(0.4, 1.1), h = zufall(14, 40), d = zufall(200, 600), s = zufall(0.8, 2.6) }
	end
	local staub = {}
	for i = 1, 56 do
		staub[i] = { f = sprite(if i % 2 == 0 then "dunst" else "gischt", SCHNEE, 1.0), a = i * 2.39996, v = zufall(0.5, 1.2), g = zufall(14, 30) }
	end
	local ringe = {}
	for i = 1, 6 do
		ringe[i] = bodenbild("ring", if i % 2 == 0 then RGB(236, 252, 255) else EIS_L, 1.6)
	end
	local blitzlicht, blitzstern = sprite("schein", RGB(170, 236, 255), 1.5), sprite("strahlen", RGB(226, 250, 255), 1.7)
	local schatten = bodenbild("schein", RGB(6, 14, 40), 1)
	local grossschatten = bodenbild("schein", RGB(6, 14, 40), 1)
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
				tag.luft.Parent = nil -- sonst wirkt der Winterdunst nicht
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
	-- Laufbahn des Fuchses: Punkt am Boden, -Z zeigt nach vorn
	local MITTE = V(0, 140, -330) -- um diesen Punkt am Himmel kreist er, dort wächst die Riesenflocke
	local WARTE = C(0, 128, -402) * grad(0, 180, 0)
	local function bahn(t: number): Vector3
		if t < LANDET then
			local x = rampe(t, FUCHS, LANDET)
			return V(-9 * x * x, mix(-24, 0, math.min(x * 4, 1)) + 27 * 4 * x * (1 - x), mix(FERN, 30, x))
		elseif t < LAUF then
			return V(-9, 0, 30 + 12 * raus(rampe(t, LANDET, LAUF)))
		elseif t < RAMPE then
			local u = rampe(t, LAUF, RAMPE) ^ 1.35
			return V(-9 * (1 - weich(rampe(t, 5.10, RAMPE))), 0, 42 - 192 * u)
		end
		local u = rampe(t, RAMPE, ABFLUG)
		local hoch = V(0, 62 * u ^ 2.1, -150 - 112 * u)
		if t < ABFLUG then
			return hoch
		end
		local e = t - ABFLUG
		local w = math.min(e / (STEHT - ABFLUG), 1) * 3 * math.pi
		local kreis = MITTE + V(math.sin(w) * 52, -10 + 12 * math.sin(w * 0.5) - 14 * (1 - math.min(e * 2, 1)), math.cos(w) * 52)
		return V(0, 62 + 150 * e, -262 - 150 * e):Lerp(kreis, weich(math.min(e / 0.55, 1)))
	end
	local function fuchsboden(t: number): CFrame
		if t >= SCHLUSS - 0.04 then
			return C(3, 0, -19) * grad(0, -90, 0)
		elseif t >= 11.0 then
			return C(0, 0, 22)
		elseif t >= STEHT then
			local x = weich(rampe(t, STEHT, STEHT + 0.12))
			return WARTE * C(0, -8 + 1.2 * math.sin(t * 3) - 8 * (1 - x), 0)
		elseif t >= LANDET and t < LAUF then
			return C(bahn(t)) * grad(0, 180 + 180 * weich(rampe(t, LANDET, LAUF)), 0)
		end
		local a, b = bahn(t), bahn(t + 0.03)
		local r = b - a
		if r.Magnitude < 0.05 then
			r = V(0, 0, 1)
		end
		local oben = V(0, 1, 0)
		if t > ABFLUG then -- in die Kurve legen
			oben = (V(0, 1, 0) + (MITTE - a) * V(1, 0, 1) * 0.012 * rampe(t, ABFLUG, ABFLUG + 0.5)).Unit
		end
		return CFrame.lookAt(a, a + r, oben)
	end
	local function hoehe(t: number): number
		if t >= SCHLUSS - 0.04 then
			return 6.2
		elseif t >= 11.0 then
			return 11.6 + 0.2 * math.sin(t * 2.4) - 3.6 * weich(rampe(t, SCHNUPPER - 0.1, SCHNUPPER + 0.28)) + 3 * weich(rampe(t, SCHNUPPER + 0.42, NIESEN - 0.06)) - 2.6 * raus(rampe(t, NIESEN - 0.05, NIESEN + 0.02))
		elseif t >= LANDET and t < LAUF then
			return 14 - 5 * math.sin(math.pi * rampe(t, LANDET, LAUF))
		end
		return 14
	end
	local function rennt(t: number): number
		return if t < LAUF then 0 elseif t < STEHT then 1 else 0
	end
	local GALOPP = 25
	local function rumpf(t: number): CFrame -- Mitte des Körpers
		local g = rennt(t)
		local neig = 7 * math.sin(t * GALOPP) * g
		if t < LANDET then
			neig = 0
		elseif t >= SCHLUSS - 0.04 then
			neig = 3
		elseif t >= 11 then
			neig = -6
		end
		return fuchsboden(t) * C(0, hoehe(t) + 1.3 * math.sin(t * GALOPP + 1.2) * g, 0) * grad(neig, 0, 0)
	end
	local SATTEL = V(0, 9.4, -1.5)
	local KOPF = V(0, 15.0, -13.6)
	local PLATZ = V(0, 0, -5) -- hier landet der Held am Ende
	local function held(t: number): Vector3
		if t < 4.82 then
			return V(0, 0, 0)
		elseif t < 5.08 then -- seitlich aufspringen, wenn der Fuchs vorbeikommt
			local x = rampe(t, 4.82, 5.08)
			local ziel = rumpf(5.08) * SATTEL
			return V(ziel.X * x * x, ziel.Y * x + 9 * 4 * x * (1 - x), ziel.Z * x)
		elseif t < STEHT then
			return rumpf(t) * SATTEL
		elseif t < 11.0 then
			local x = rampe(t, STEHT, STEHT + 0.28)
			return (rumpf(t) * SATTEL):Lerp(rumpf(t) * KOPF, weich(x)) + V(0, 5 * 4 * x * (1 - x), 0)
		end
		return PLATZ
	end
	local function lenkung(t: number): CFrame
		if t >= 5.08 and t < 11.0 then
			return rumpf(t).Rotation
		elseif t >= 4.82 and t < 5.08 then
			return CFrame.identity:Lerp(rumpf(5.08).Rotation, rampe(t, 4.82, 5.08))
		end
		return CFrame.identity
	end
	local function flockenlage(t: number): (CFrame, number)
		local s = 40 * schwung(rampe(t, WIRBEL + 0.10, STEHT + 0.1))
		if t < SCHLAG then
			local z = 3 * rampe(t, SCHLAG - 0.3, SCHLAG)
			return C(MITTE - V(0, 0, 0)) * grad(0, 180, 0) * grad(0, 0, 30 * (t - WIRBEL) + z), s
		end
		local x = rampe(t, SCHLAG, ZU) ^ 1.4
		local p = MITTE:Lerp(V(0, 2, FERN), x)
		return C(p) * grad(-86 * weich(math.min(x * 1.3, 1)), 180, 0) * grad(0, 0, 60 + 1500 * rampe(t, SCHLAG, ZU)), s * mix(1, 0.72, x)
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
		local kr = 0.35 * kraft(t, { FUCHS, ZU }, 1.2) + 0.25 * rampe(t, ABFLUG, STEHT)
		for i, l in lichter do
			local a = l.a + 0.05 * math.sin(t * 0.5 + l.p * 0.3)
			local w = l.w
			local ort = V(math.sin(a) * w, l.h * w + 26 * math.sin(t * 0.7 + l.p), -math.cos(a) * w)
			local tr = 0.38 + 0.20 * math.sin(t * 1.3 + l.p) - kr
			l.f(CFrame.new(camPos) * basis.Rotation * C(ort) * grad(0, -math.deg(a) + 180, 0) * grad(-14, 0, 0), w * 0.366, l.g, math.clamp(tr, 0, 0.9))
			local _ = i
		end
		for _, q in spiegel do
			q.f(basis * C(q.x + 4 * math.sin(t * 0.6 + q.p), 0.12, q.z) * grad(0, q.d, 0) * grad(90, 0, 0), 120, 54, math.clamp(0.80 + 0.10 * math.sin(t * 1.4 + q.p) - 0.5 * kr, 0.3, 0.95))
		end
		for _, w in wolken do
			w.f(basis * (w.p + V(3 * t, 0, 0)), w.g, if t > RAMPE - 0.12 and t < 10.02 then 0.25 else 1, 0, w.g * 0.5)
		end
		for _, q in fenster do
			q.f(basis * q.p, 15 + 0.8 * math.sin(t * 9), 0.35, 0)
		end
		for _, q in rauch do
			local u = (q.u + t * 0.16) % 1
			q.f(basis * (q.p + V(5 * u * u, 13 * u, 0)), 2.5 + 7 * u, 0.55 + 0.45 * u, 60 * u)
		end
		if deckel then
			local offen = t >= FUCHS
			deckel(if offen then WEG else basis * C(0, 0, FERN), eins(1), if offen then 1 else 0)
		end
		for _, q in schnee do
			local x = cpos.X - 45 + (q.x + 5 * math.sin(t * 0.8 + q.p) + t * 4 - cpos.X) % 90
			local y = cpos.Y - 25 + (q.y - t * 7 - cpos.Y) % 50
			local z = cpos.Z - 45 + (q.z + 3 * math.sin(t * 0.6 + q.p) - cpos.Z) % 90
			q.f(basis * V(x, y, z), q.g, if y < 0.2 or (V(x, y, z) - cpos).Magnitude < 6 then 1 else 0.15, 40 * t + 60 * q.p)
		end
	end

	local function zeichneSee(t: number)
		local da = mitBuehne or t > UNTER
		local auf = weich(rampe(t, UNTER, LAUF))
		for _, f in schanze do
			f(if da then basis * C(0, if mitBuehne then 0 else -70 * (1 - auf), -150) else WEG, eins(1), if da then 0 else 1)
		end
		local loch = t >= FUCHS and t < ZU + 0.4
		wasser(if loch then basis * C(0, -3, FERN) else WEG, eins(1), if loch then 0 else 1)
		kante(if loch and mitBuehne then basis * C(0, 0.1, FERN) else WEG, eins(1), if loch and mitBuehne then 0 else 1)
		-- das Siegel und der Frost laufen über das Eis
		local x = rampe(t, GRIFF, GRIFF + 0.4)
		local aus = rampe(t, FUCHS - 0.05, FUCHS + 0.1)
		siegel(basis * C(0, 0.3, -3):Lerp(C(0, 0.3, FERN), weich(rampe(t, GRIFF + 0.12, UNTER + 0.05))) * grad(0, t * 50, 0), 8 + 44 * raus(x), if x > 0.01 and aus < 1 then 0.05 + 0.95 * aus else 1)
		for i, f in frost do
			local z = GRIFF + 0.03 + 0.12 * (i - 1)
			local e = rampe(t, z, z + 0.35)
			f(basis * C(({ 0, 4, 0 })[i], 0.16 + 0.03 * i, ({ -6, -32, FERN })[i]) * grad(0, 70 * i, 0), ({ 26, 36, 58 })[i] * raus(e) + 0.2, if e > 0 and t < LANDET then ({ 0.1, 0.2, 0.35 })[i] + 0.65 * rampe(t, FUCHS + 0.1, FUCHS + 0.6) else 1)
		end
		for i, f in risse do -- Eiskristalle an den Füßen
			local k = ({ -15, -8, 0, 8, 15 })[i]
			local e = rampe(t, GRIFF + 0.24 + 0.02 * i, GRIFF + 0.42 + 0.02 * i)
			local ja = e > 0 and t < FUCHS + 0.02
			f(if ja then basis * C(k, 0, FERN + 2 * math.abs(i - 3) - 2) * grad(0, 70 * i, 0) else WEG, V(3.2, 3.6 * schwung(e) + 0.05, 3.2), if ja then 0.1 else 1)
		end
		-- unter dem Eis läuft etwas Leuchtendes im Kreis
		local w = (t - UNTER) * 8.2
		local r = 21 * (1 - 0.86 * weich(rampe(t, FUCHS - 0.35, FUCHS)))
		local bild = math.floor(t * 14) % 3 + 1
		local an = buckel(t, UNTER, FUCHS + 0.02, 0.15)
		for i, f in laeufer do
			f(basis * C(math.sin(w) * r, 0.24, FERN + math.cos(w) * r) * grad(0, math.deg(w), 0), 26 + 10 * rampe(t, FUCHS - 0.35, FUCHS), if i == bild and an > 0.02 then 1 - 0.92 * an else 1)
		end
		laeuferschein(basis * C(math.sin(w) * r, 0.2, FERN + math.cos(w) * r), 48, 1 - 0.6 * an)
	end

	local function zeichneFuchs(t: number)
		local da = t > FUCHS and (t < 10.3 or t > 11.95)
		local b = rumpf(t)
		local bo = fuchsboden(t)
		local w = basis * b
		for _, f in fuchs.leib do
			f(if da then w else WEG, eins(1), if da then 0 else 1)
		end
		-- Kopf: schnuppert, holt Luft und niest
		local nick, seit, neig, maul = 6 * math.sin(t * GALOPP + 2) * rennt(t), 0, 0, 0
		if t < LANDET then
			nick, maul = 10, 22
		elseif t >= SCHLUSS - 0.04 then
			nick, seit, neig = -4 + 2 * math.sin(t * 3), -72, 8
		elseif t >= 11 then
			local runter = weich(rampe(t, SCHNUPPER - 0.1, SCHNUPPER + 0.28))
			local luft = weich(rampe(t, SCHNUPPER + 0.42, NIESEN - 0.06))
			local knall_ = rampe(t, NIESEN - 0.05, NIESEN + 0.02)
			nick = -44 * runter + 2.5 * math.sin(t * 30) * runter * (1 - luft) + 62 * luft * (1 - knall_) - 6 * knall_ * math.exp(-(t - NIESEN) * 3) * 3
			maul = 26 * luft * (1 - knall_) + 40 * knall_ * math.exp(-math.max(t - NIESEN, 0) * 5)
			seit = 5 * runter
		elseif t >= STEHT then
			nick = -8
		end
		if t >= LAUF and t < STEHT then
			maul = 14 + 6 * math.sin(t * GALOPP)
		end
		local k = b * C(0, 8.7, -12.2) * grad(nick, seit, neig)
		for _, f in fuchs.kopf do
			f(if da then basis * k else WEG, eins(1), if da then 0 else 1)
		end
		fuchs.kiefer(if da then basis * k * C(0, -0.3, -4) * grad(-maul, 0, 0) * C(0, 0.3, 4) else WEG, eins(1), if da then 0 else 1)
		local zu_ = if t > SCHNUPPER + 0.5 and t < NIESEN + 0.35 and t > 11 then 0.16 elseif t >= SCHLUSS then 0.75 elseif (t * 0.6) % 1 < 0.03 then 0.2 else 1
		local ak = k * C(0, 3.5 * (1 - zu_), 0)
		fuchs.auge(if da then basis * ak else WEG, V(1, zu_, 1), if da then 0 else 1)
		fuchs.pupille(if da and zu_ > 0.5 then basis * ak else WEG, V(1, zu_, 1), if da and zu_ > 0.5 then 0 else 1)
		fuchs.augen(basis * k * V(0, 3.6, -8), 13, if da and t < LANDET then 0.45 else 1, 0)
		fuchs.schein(w * V(0, 0, 0), 46, if da then (if t > 11 then 0.86 else 0.72) else 1, 0)
		-- vier Beine
		for i = 1, 4 do
			local q = if i % 2 == 0 then 1 else -1
			local hinten = i > 2
			local an = b * V(3.0 * q, if hinten then -0.6 else -1.6, if hinten then 8.2 else -6.6)
			local ph = t * GALOPP + (if hinten then math.pi else 0) + q * 0.35
			local fuss = V(3.1 * q, 1.2, if hinten then 9.5 else -7.5)
			if rennt(t) > 0 then
				fuss += V(0, math.max(math.sin(ph), 0) * 5.5, math.cos(ph) * 8.5)
				if t > ABFLUG then
					fuss += V(0, 1.5, 0)
				end
			elseif t < LANDET then -- im Sprung gestreckt
				local x = rampe(t, FUCHS, LANDET)
				fuss = if hinten then V(3.4 * q, 6 - 5 * x, 20 - 9 * x) else V(3.2 * q, 9 - 8 * x ^ 3, -19 + 5 * x)
			elseif t < LAUF then
				fuss += V(1.5 * q, 0, if hinten then 3 else -4)
			elseif t >= SCHLUSS - 0.04 then
				fuss = if hinten then V(5.6 * q, 1.0, 4) else V(3.4 * q, 1.0, -20.5)
			elseif t < 11 then
				fuss += V(0, 1 * math.sin(t * 5 + i), 0)
			end
			local f = bo * fuss
			local r = f - an
			local l = math.min(r.Magnitude, 16.2)
			local dir = r.Unit
			local a = (64 - 70.56 + l * l) / (2 * l)
			local hh = math.sqrt(math.max(64 - a * a, 0))
			local pol = b:VectorToWorldSpace(V(0.15 * q, 0, if hinten then -1 else 1))
			pol = (pol - dir * pol:Dot(dir)).Unit
			local knie = an + dir * a + pol * hh
			local vorn = b:VectorToWorldSpace(if t >= SCHLUSS - 0.04 and not hinten then V(-q, 0.3, 0) else V(0, 0.25, -1))
			fuchs.oben[i](if da then basis * knochen(an, knie - an, vorn) else WEG, eins(1), if da then 0 else 1)
			fuchs.unten[i](if da then basis * knochen(knie, an + dir * l - knie, vorn) else WEG, eins(1), if da then 0 else 1)
		end
		-- der Schweif schwingt nach
		local p = b * V(0, 2.2, 12.0)
		local rolle = if t >= SCHLUSS - 0.04 then -17 else 0
		local dick = { 1.9, 2.7, 3.5, 4.2, 4.7, 4.9, 4.7, 4.1, 3.4 }
		local weite, tempo = 16 + 10 * rennt(t), if rennt(t) > 0 then 9 else 2.6
		local richt = b
		for i = 1, 10 do
			local gier = weite * 0.32 * math.sin(t * tempo - i * 0.55) + rolle
			local heb = (if i <= 4 then 9 else -7) + 5 * math.sin(t * tempo * 0.8 - i * 0.6 + 1) * (if rolle ~= 0 then 0.2 else 1) - (if rolle ~= 0 then 6 else 0)
			richt = richt * grad(heb, gier, 0)
			local cf = CFrame.fromMatrix(p, richt.XVector, richt.YVector, richt.ZVector)
			if i <= 9 then
				fuchs.schweif[i](if da then basis * cf else WEG, eins(dick[i]), if da then 0 else 1)
			else
				fuchs.spitze(if da then basis * cf else WEG, V(2.9, 2.9, 4.2), if da then 0 else 1)
			end
			p += richt.ZVector * 3.3
		end
		-- Polarlicht aus der Schweifspitze
		local bis_ = math.min(t, STEHT)
		local blass = rampe(t, STEHT + 0.05, STEHT + 0.5)
		for i, f in band do
			local j = math.floor((i - 1) / 2)
			local zweite = i % 2 == 0
			local t0 = bis_ - 0.03 - j * 0.05
			local ja = t > LAUF + 0.1 and t0 - 0.05 > LAUF - 0.3 and t < 10
			if ja then
				local c1, c2 = fuchsboden(t0), fuchsboden(t0 - 0.05)
				local vv = if zweite then V(3, 24, 24) else V(-3, 18, 24)
				local p1: Vector3, p2: Vector3 = basis * (c1 * vv + V(0, 2 * math.sin(t0 * 14), 0)), basis * (c2 * vv + V(0, 2 * math.sin((t0 - 0.05) * 14), 0))
				local m = (p1 + p2) / 2
				local x = p2 - p1
				local l = x.Magnitude
				if l > 0.1 then
					x = x.Unit
					local z = x:Cross(V(0, 1, 0))
					z = if z.Magnitude > 0.05 then z.Unit else V(0, 0, 1)
					if (cam.CFrame.Position - m):Dot(z) > 0 then -- Vorderseite (-Z) zur Kamera
						z = -z
						x = -x
					end
					local y = z:Cross(x)
					local alt = j / 30
					f(CFrame.fromMatrix(m, x, y, z), l * 1.04, (if zweite then 26 else 20) * (0.35 + 0.65 * math.min(j / 6, 1)), math.clamp(0.10 + 0.9 * alt ^ 2 + blass + 0.4 * rampe(t, 7.6, 7.7), 0, 1))
				else
					f(WEG, 1, 1, 1)
				end
			else
				f(WEG, 1, 1, 1)
			end
		end
		for i, q in trab do -- Schnee hinter den Pfoten
			local u = (i / 26 + t * 2.4) % 1
			local tt = t - u * 0.4
			local ja = tt > LANDET - 0.05 and tt < ABFLUG
			local cf = fuchsboden(tt)
			q.f(basis * (cf * V(q.s * (4 + 8 * u), 1 + 6 * u * (1 - 0.5 * u), 6)), q.g * (0.4 + u) * (if i % 3 == 0 then 0.35 else 1), if ja then 0.25 + 0.75 * u else 1, 40 * i + 60 * u)
		end
		local bod = bo.Position
		grossschatten(basis * C(bod.X, 0.2, bod.Z), 40, if da and bod.Y < 6 and t > FUCHS + 0.2 then 0.45 else 1)
	end

	local function zeichneFlocke(t: number)
		local lage, s = flockenlage(t)
		local da = t > 7.70 and t < ZU + 0.02
		local cf = basis * lage
		flocke(if da then cf else WEG, V(s, s, s * 1.3), if da then 0 else 1)
		local g = buckel(t, WIRBEL + 0.1, STEHT + 0.05, 0.15) + rampe(t, SCHLAG - 0.05, SCHLAG)
		flockenlicht(if da and g > 0.02 then cf else WEG, V(s, s, s * 1.3) * 1.012, if da and g > 0.02 then 1 - 0.55 * math.min(g, 1) else 1)
		local o: Vector3 = cf.Position
		local z = (cam.CFrame.Position - o).Unit
		flockenschein[1](o - z * 6, s * 3.4, if da then 0.55 else 1, 0)
		flockenschein[2](o - z * 5, s * 3.0, if da then 0.5 else 1, t * 30)
		for i, f in wirbel do -- der Schneesturm dreht sich um die Gegner
			local x = buckel(t, 7.70, STEHT + 0.35, 0.12)
			f(basis * MITTE + z * (4 * i - 8), 90 + 26 * i, 1 - 0.55 * x, -(t * (260 + 70 * i)) % 360)
		end
		for i, q in schweif do
			local u = i / 24
			local ja = t > SCHLAG + 0.03 and t < ZU
			local l2 = flockenlage(math.max(t - u * 0.24, SCHLAG))
			local p = l2.Position + V(math.sin(i * 2.4), 0, math.cos(i * 2.4)) * 24 * (0.3 + 0.7 * u)
			q(basis * p, (if i % 3 == 0 then 9 else 26) * (1 - 0.4 * u), if ja then 0.35 + 0.65 * u else 1, i * 40 + t * 200)
		end
	end

	local function zeichneBlume(t: number)
		local da = t > ZU + 0.02
		for i, f in blume do
			local ring = math.floor((i - 1) / 8) -- 0 außen, 2 innen
			local k = (i - 1) % 8
			local z = ZU + 0.03 + 0.07 * ring + 0.012 * k
			local x = rampe(t, z, z + 0.42)
			local l = ({ 34, 31, 25 })[ring + 1] * math.max(schwung(x), 0.01)
			local kipp = mix(4, ({ 62, 42, 21 })[ring + 1], schwung(rampe(t, z + 0.05, z + 0.75))) + 1.2 * math.sin(t * 1.6 + i)
			local cf = C(0, -0.5, FERN) * grad(0, k * 45 + ring * 22.5, 0) * C(0, 0, 5 - ring * 1.2) * grad(kipp, 0, 0)
			f(if da and x > 0 then basis * cf else WEG, V(l * 1.15, l, l), if da and x > 0 then 0 else 1)
		end
		local x = rampe(t, ZU + 0.2, ZU + 0.6)
		local cf = basis * C(0, 0, FERN) * grad(0, 20 * t, 0)
		herz[1](if x > 0 then cf else WEG, eins(17 * math.max(schwung(x), 0.01)), if x > 0 then 0.1 else 1)
		herz[2](if x > 0 then cf else WEG, V(9, 12, 9) * math.max(schwung(x), 0.01), if x > 0 then 0 else 1)
		local o: Vector3 = basis * V(0, 12, FERN)
		bluetenlicht[1](o, 62 + 4 * math.sin(t * 3), if x > 0 then 0.62 else 1, 0)
		bluetenlicht[2](o, 54, if x > 0 then 0.66 else 1, t * 14)
		for _, q in glanz do
			local u = (t * 0.7 + q.p) % 1
			local an = t > ZU + 0.7 and u < 0.35
			q.f(basis * V(math.sin(q.a) * q.r, q.h, FERN + math.cos(q.a) * q.r), 7 * math.sin(math.pi * u / 0.35) + 0.05, if an then 0.05 else 1, 90 * u)
		end
	end

	-- die Gegner rutschen als Eiswürfel über den See
	local function wuerfellage(i: number, t: number): CFrame
		local z = RUTSCH + 0.05 * ((i * 3) % 5)
		local x = rampe(t, z, z + 1.05)
		local fall = math.min(x / 0.22, 1)
		local r = raus(x)
		local ziel = V((i - 3) * 6.6, 0, (if t > SCHLUSS - 0.04 then -36 else -17) - 0.9 * math.abs(i - 3))
		local von = V((i - 3) * 3.6, 0, -56)
		return C(von:Lerp(ziel, r) + V(0, 15 * (1 - fall ^ 1.6), 0)) * grad(0, (1 - r) * (i % 2 * 2 - 1) * 620 + 7 * (i - 3), 0)
	end
	local function zeichneWuerfel(t: number)
		for i, q in wuerfel do
			local da = t > RUTSCH - 0.02 and not (eigene and t >= SCHNUPPER - 0.04 and t < SCHLUSS - 0.04) -- sonst stehen sie der Kamera im Weg
			local cf = wuerfellage(i, t)
			q.f(if da then basis * cf else WEG, eins(1), if da then 0.58 else 1)
			local p = cf.Position
			local x = rampe(t, RUTSCH + 0.25, RUTSCH + 0.6)
			q.spur(basis * C(p.X * 0.9, 0.18, (p.Z - 38) / 2) * grad(0, 90, 0) * grad(90, 0, 0), math.max(math.abs(-38 - p.Z), 1), 6, if x > 0 then 0.62 + 0.3 * rampe(t, PING, SCHLUSS) else 1)
		end
	end

	local PINGUIN = V(22.5, 0, -15)
	local function zeichnePinguine(t: number)
		for i, q in pinguine do
			local z = PING - 0.03 + 0.07 * i
			local x = rampe(t, z, z + 0.26)
			local da = x > 0
			local um = weich(rampe(t, NIESEN + 0.10 + 0.05 * i, NIESEN + 0.32 + 0.05 * i)) * (1 - weich(rampe(t, SCHLUSS - 0.06, SCHLUSS)))
			local jubel = rampe(t, SCHLUSS, SCHLUSS + 0.3)
			local wo = PINGUIN + V(0.5, 0, 0.86) * 5.0 * (i - 2)
			if t > SCHLUSS - 0.04 then
				wo = V(-16 - 5.0 * (i - 2), 0, -12 + 2.0 * math.abs(i - 2))
			end
			local gier = if t > SCHLUSS - 0.04 then 24 else -60
			local hopp = 0.9 * jubel * math.abs(math.sin(t * 8 + i))
			local cf = C(wo + V(0, 0.8 - 6 * (1 - schwung(x)) + hopp, 0)) * grad(0, gier, 0) * grad(-84 * um, 0, 5 * math.sin(t * 5 + i) * (1 - um))
			for _, f in q.teile do
				f(if da then basis * cf else WEG, eins(1.15), if da then 0 else 1)
			end
			local wach = (t * 0.7 + i * 0.3) % 1 > 0.05
			q.auge(if da and wach then basis * cf else WEG, eins(1.15), if da and wach then 0 else 1)
			local tz = PING + 0.24 + ({ 0, 0.18, 0.46 })[i]
			local hebt = schwung(rampe(t, tz, tz + 0.18))
			for s = 1, 2 do
				local r = if s == 1 then 1 else -1
				local wk = if s == 1 then 120 * math.max(hebt, 0) + 6 * math.sin(t * 6) else 12 + 26 * jubel * math.abs(math.sin(t * 16)) + 60 * um
				q.fluegel[s](if da then basis * cf * C(1.25 * r, 2.9, 0) * (if r > 0 then CFrame.identity else grad(0, 180, 0)) * grad(0, 0, wk) else WEG, eins(1.1), if da then 0 else 1)
			end
			local tcf = basis * cf * C(2.1, 2.2 + 5.0 * hebt, 0.5) * grad(0, 0, -6 + 4 * math.sin(t * 5 + i))
			local ta = da and hebt > 0.02
			q.tafel(if ta then tcf else WEG, eins(1.25), if ta then 0 else 1)
			q.stiel(if ta then tcf * C(0, 0, -0.1) else WEG, eins(1.1), if ta then 0 else 1)
			q.haufen(if da then basis * C(wo + V(0, -0.7, 0)) * grad(0, 60 * i, 0) else WEG, V(0.8, 0.5, 0.75) * math.max(x, 0.05), if da then 0 else 1)
		end
	end

	local function zeichneHeld(t: number, kopfCf: CFrame, hand: Vector3, pin: CFrame)
		for _, f in tracht do
			f(kopfCf, eins(1), 0)
		end
		local gross = 1 + 6.4 * weich(rampe(t, STEHT + 0.22, STEHT + 0.62)) * (1 - rampe(t, SCHLAG + 0.3, SCHLAG + 0.5))
		local offen = schwung(rampe(t, 1.26, 1.42)) * (1 - weich(rampe(t, 2.6, 2.8)))
		if t > STEHT then
			offen = schwung(rampe(t, STEHT + 0.40, STEHT + 0.70)) * (1 - weich(rampe(t, 10.6, 10.8)))
		end
		if t > NIESEN then
			offen = math.max(if t < SCHLUSS - 0.04 then schwung(rampe(t, NIESEN, NIESEN + 0.08)) else 0, schwung(rampe(t, SCHLUSS + 0.36, SCHLUSS + 0.54)))
		end
		local cf = C(hand) * basis.Rotation * lenkung(t) * pin
		for i = 1, 13 do
			local w = -(i - 7) * 11.2 * math.max(offen, 0.012)
			local h = (i - 7) * 0.012 * gross
			blaetter[i](cf * grad(0, 0, w) * C(0, 0, h), eins(gross), 0)
			rippen[i](cf * grad(0, 0, w - 5 * math.max(offen, 0)) * C(0, 0, h + 0.03 * gross), eins(gross), 0)
		end
		for _, f in griff do
			f(cf, eins(gross), 0)
		end
		local g = kraft(t, { 1.42, GRIFF, STEHT + 0.7, SCHLAG, SCHLUSS + 0.54 }, 2.4)
		faecherlicht(cf * V(0, 2.4 * gross, 0), (5 + 7 * g) * gross ^ 0.8, math.clamp(1 - 0.42 * offen - 0.3 * g, 0.2, 1), 0)
		for i, f in hauch do -- der Atem dampft
			local u = (t * 0.55 + i * 0.05) % 1
			local ja = (t < GRIFF or (t > 11.9 and t < NIESEN)) and u < 0.5
			f((kopfCf * CFrame.new(0.2 * math.sin(i * 2), -0.3 + 0.8 * u, -0.9 - 3 * u - 0.12 * i)).Position, 0.5 + 2.4 * u, if ja then 0.72 + 0.56 * u else 1, 60 * i)
		end
		-- Schnee auf Kopf und Schultern nach dem Nieser
		local n = rampe(t, NIESEN + 0.12, NIESEN + 0.26)
		muetze(if n > 0 then kopfCf else WEG, V(1, math.max(schwung(n), 0.05), 1), if n > 0 then 0 else 1)
		local weg_ = 1 - 0.55 * rampe(t, SCHLUSS - 0.05, SCHLUSS)
		haufen(if n > 0 then basis * C(PLATZ) * grad(0, 30, 0) else WEG, V(1.05, 0.95 * math.max(schwung(n), 0.05) * weg_, 1.05), if n > 0 then 0 else 1)
		-- Windstoß des Fächers
		for _, q in wind do
			local x = rampe(t, SCHLAG - 0.02, SCHLAG + 0.55 * q.v)
			local ja = x > 0 and x < 1
			local a = held(math.min(t, SCHLAG)) + V(0, 6, 8)
			local r = (4 + 34 * x) * q.r
			q.f(basis * (a:Lerp(MITTE + V(0, 0, 30), x) + V(math.sin(q.a + 5 * x) * r, math.cos(q.a + 5 * x) * r, 0)), q.g * (0.4 + x), if ja then 0.3 + 0.7 * x else 1, 300 * x + q.a * 50)
		end
		local maul_ = V(0, 10.5, 3)
		for _, q in nieser do
			local x = rampe(t, NIESEN, NIESEN + 0.55 * q.v)
			local ja = x > 0 and x < 1
			local r = (1 + 13 * raus(x)) * q.r
			q.f(basis * (maul_:Lerp(V(0, 2, -7), raus(x)) + V(math.sin(q.a) * r, math.abs(math.cos(q.a)) * r * 0.6, -6 * x * q.v)), q.g * (0.5 + 1.2 * x), if ja then 0.15 + 0.85 * x ^ 1.5 else 1, 200 * x + q.a * 60)
		end
	end

	local function zeichneFunken(t: number)
		for i, f in kraenze do
			local z = ({ STEHT + 0.10, FUCHS, ZU, ZU + 0.07 })[i]
			local R = ({ 60, 44, 150, 105 })[i]
			local x = rampe(t, z, z + (if i > 2 then 0.8 else 0.4))
			local ja = x > 0 and x < 1
			f(if ja then basis * C(if i == 1 then MITTE else V(0, 1, FERN)) * grad(if i == 1 then 90 else 0, i * 47, 0) else WEG, V(1, 0.8, 1) * (R * raus(x) + 1), if ja then x ^ 2.2 else 1)
		end
		local a, m, R, H, D, boden = GRIFF, V(0, 0.6, -3), 12, 7, 0.7, true
		for _, e in { { FUCHS, V(0, 0, FERN), 60, 46, 1.0, true }, { WIRBEL + 0.35, MITTE, 60, 36, 0.8, false }, { ZU, V(0, 1, FERN), 120, 84, 2.0, true }, { SCHLUSS + 0.5, V(0, 6, -5), 18, 10, 1.2, true } } :: { { any } } do
			if t >= e[1] then
				a, m, R, H, D, boden = e[1], e[2], e[3], e[4], e[5], e[6] == true
			end
		end
		for _, q in funken do
			local x = rampe(t, a, a + D * q.d)
			local ja = x > 0.004 and x < 1
			local function ort(u: number): Vector3
				local r = R * q.v * raus(u)
				local y = H * (q.h * 2.6 * u * (1 - u) * 2 - 0.7 * u * u)
				return m + V(math.sin(q.a) * r, if boden then math.max(y, -m.Y + 0.4) else y, math.cos(q.a) * r)
			end
			local p0 = ort(x)
			local v = ort(math.min(x + 0.02, 1)) - p0
			local g = q.s * R ^ 0.72 * 0.036
			q.f(if ja then basis * CFrame.lookAt(p0, p0 + (if v.Magnitude > 0.001 then v else V(0.3, 1, 0.2)), V(0.1, 1, 0.13)) else WEG, V(g * 3.2, g * 3.2, g * (2.2 + 3 * (1 - x))), if ja then rampe(x, 0.75, 1) else 1)
		end
		for _, q in brocken do
			local b, bm, br, bd = FUCHS, V(0, 0, FERN), 50, 1.3
			if t >= ZU then
				b, bm, br, bd = ZU, V(0, 2, FERN), 90, 1.6
			end
			local x = rampe(t, b, b + bd * (0.7 + 0.3 * q.v))
			local ja = x > 0 and x < 1
			local y = bm.Y + q.h * 4 * x * (1 - x) * (br / 50) - 9 * x * (br / 50)
			q.f(if ja then basis * C(bm.X + math.sin(q.a) * br * q.v * raus(x), y, bm.Z + math.cos(q.a) * br * q.v * raus(x)) * grad(q.d * x, q.d * x * 0.6, 0) else WEG, eins(q.s * math.min(br / 40, 1.5)), if ja then 0 else 1)
		end
		for i, q in staub do
			local b, bm, br, bh, bd = GRIFF, V(0, 0.6, -4), 10, 2, 0.8
			for _, e in { { FUCHS, V(0, 1, FERN), 50, 16, 1.0 }, { LANDET, V(-9, 0.5, 32), 30, 4, 0.7 }, { ABFLUG, V(0, 62, -262), 36, 12, 0.8 }, { WIRBEL + 0.35, MITTE, 60, 4, 0.9 }, { ZU, V(0, 3, FERN), 118, 20, 1.5 }, { RUTSCH + 0.22, V(0, 0.6, -46), 30, 3, 0.7 }, { PING, PINGUIN, 10, 2, 0.6 }, { NIESEN + 0.1, V(0, 0.6, -8), 24, 5, 0.8 } } :: { { any } } do
				if t >= e[1] then
					b, bm, br, bh, bd = e[1], e[2], e[3], e[4], e[5]
				end
			end
			local x = rampe(t, b, b + bd * (0.65 + 0.35 * q.v))
			local ja = x > 0 and x < 1
			if b == PING and i % 4 ~= 0 then
				ja = false
			end
			local w = (if br > 40 then 0.35 + 0.65 * raus(x) else raus(x)) * br * q.v
			q.f(basis * (bm + V(math.sin(q.a) * w, 1 + bh * x * (0.5 + 0.5 * q.v), math.cos(q.a) * w)), q.g * (br / 80 + 0.08) * (0.5 + raus(x)), if ja then mix(if br > 100 then 0.66 else 0.48, 1, x) else 1, 40 * i + 50 * x)
		end
		for i, f in ringe do
			local z = ({ GRIFF, FUCHS, LANDET, STEHT + 0.05, ZU, ZU + 0.10 })[i]
			local x = rampe(t, z, z + (if i > 4 then 1.0 else 0.55))
			local ja = x > 0 and x < 1
			local cf = if i == 4 then C(MITTE) * grad(80, 0, 0) else C(if i == 3 then -9 else 0, 0.5, ({ -3, FERN, 32, 0, FERN, FERN })[i])
			f(basis * cf, ({ 30, 110, 60, 150, 270, 200 })[i] * raus(x) + 2, if ja then 0.05 + 0.95 * x else 1)
		end
		local k, bo, bg = 0, V(0, 0, 0), 0
		for _, e in { { GRIFF, V(0, 0.8, -3), 9, 9 }, { FUCHS, V(0, 4, FERN), 60, 8 }, { WIRBEL + 0.55, MITTE, 46, 9 }, { SCHLAG, MITTE + V(0, 4, -40), 40, 10 }, { ZU, V(0, 7, FERN), 130, 9 }, { SCHLUSS + 0.54, V(0, -500, 0), 1, 9 } } :: { { any } } do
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
			local da = t < ZU or (t > RUTSCH - 0.02 and not (eigene and t >= SCHNUPPER - 0.04 and t < SCHLUSS - 0.04))
			local rudern = 0
			local platz = (zahl - 1) % 5 + 1
			local scholle = false
			if t < FUCHS then
				local zit = rampe(t, GRIFF + 0.25, GRIFF + 0.5)
				cf = welt * s * C(0.05 * math.sin(t * 60 + n) * zit, 0, 0) * grad(0, 0, 1.6 * math.sin(t * 47 + n) * zit)
			elseif t < 5.35 then -- auf Eisschollen in die Luft und zurück aufs Wasser
				local x = rampe(t, FUCHS, 4.5)
				local a = math.atan2(s.X, 0.1) + platz * 0.3
				local y = 38 * 4 * x * (1 - x) * (0.7 + 0.1 * platz) - 1.2 + 0.5 * math.sin(t * 5 + n)
				cf = welt * C(s.X * (1 + 0.15 * x) + math.sin(a) * 3 * x, y, s.Z + 5 * math.cos(platz * 2) * x) * grad((1 - x) * x * 160, 200 * x * (platz % 2 * 2 - 1), 24 * math.sin(platz) * 4 * x * (1 - x)) * C(0, h0, 0) * s.Rotation
				rudern = 40
				scholle = true
			elseif t < WIRBEL + 0.2 then -- der Schweif reißt sie mit
				local x = weich(rampe(t, 5.35, 5.75))
				local b = fuchsboden(t - 0.06 - 0.03 * platz)
				local a = t * 11 + platz * 1.257
				local r = 9 + 3 * math.sin(t * 3 + platz)
				local ziel = b * V(math.cos(a) * r, 13 + math.sin(a) * r, 34)
				local von = V(s.X * 1.15 + math.sin(math.atan2(s.X, 0.1) + platz * 0.3) * 3, -1.2, s.Z + 5 * math.cos(platz * 2))
				cf = welt * C(von:Lerp(ziel, x)) * grad(t * 300 + 70 * platz, t * 200, 0) * s.Rotation
				rudern = 50
			elseif t < ZU then -- eingefroren auf den Armen der Riesenflocke
				local x = weich(rampe(t, WIRBEL + 0.2, STEHT))
				local lage, g = flockenlage(math.max(t, STEHT + 0.1))
				local arm = lage * grad(0, 0, 60 * platz) * C(0, g * 0.56, -3.6) * grad(0, 180, 0)
				local a = t * 9 + platz * 1.257
				local von = MITTE + V(math.cos(a) * 20, math.sin(a) * 20, 6)
				cf = welt * C(von) * grad(t * 260 + 70 * platz, t * 170, 0)
				cf = cf:Lerp(welt * arm, x)
				rudern = 46 * (1 - x)
			else
				cf = welt * wuerfellage(platz, t) * C(0, h0 + 0.35, 0) * grad(0, 0, 0)
				rudern = 0
			end
			schollen[platz](if scholle then cf * s.Rotation:Inverse() * C(0, -h0 - 0.2, 0) else WEG, V(6.4, 3.4, 6.4), if scholle then 0 else 1)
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
			k.schatten(welt * C(s.X, 0.3, s.Z), 5, if t > GRIFF and t < FUCHS then 0.5 else 1)
		end
	end

	local function zeichne(t: number)
		local ort = held(t)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local mit: Vector3? = nil
			if t >= 4.81 and t < ABFLUG + 0.04 then
				mit = bahn(t)
			elseif t >= SCHLAG + 0.14 and t < 10.02 then
				mit = flockenlage(t).Position
			end
			local lage, fov = kamera(t, hochkant, mit)
			if t >= ABFLUG + 0.04 and t < 7.70 then -- die Kamera fliegt neben dem Fuchs her
				local boden = fuchsboden(t)
				local vorn = boden.LookVector
				lage = CFrame.new(boden.Position) * grad(0, math.deg(math.atan2(-vorn.X, -vorn.Z)), 0) * lage
			end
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
		zeichneSee(t)
		zeichneFuchs(t)
		zeichneFlocke(t)
		zeichneBlume(t)
		zeichneWuerfel(t)
		zeichnePinguine(t)
		zeichneHeld(t, kopfT.CFrame, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0), pin)
		zeichneFunken(t)
		zeichnePuppen(t)
		schatten(basis * C(ort.X, 0.2, ort.Z), 6, if t < 4.72 or t > 11.9 then 0.45 else 1)

		if eigene and cc then
			if mitBuehne then
				local k = kraft(t, { GRIFF, FUCHS, STEHT + 0.1, SCHLAG, ZU }, 3)
				Lighting.Brightness = 2.0 + 0.7 * math.min(k, 1)
				Lighting.Ambient = RGB(104, 126, 176)
				Lighting.OutdoorAmbient = RGB(104, 126, 176)
				Lighting.ColorShift_Top = RGB(0, 26, 30)
				Lighting.FogColor = RGB(40, 92, 134)
				Lighting.FogStart, Lighting.FogEnd = 200, 3400
			end
			local hell, kontrast, satt = 0.0, 0.14, 0.16
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { GRIFF, 0.06, 7 }, { FUCHS, 0.08, 5 }, { STEHT + 0.1, 0.08, 6 }, { SCHLAG, 0.10, 7 }, { ZU, 0.20, 5 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, b in { { GRIFF, RGB(190, 240, 255) }, { FUCHS, RGB(190, 255, 240) }, { SCHLAG, RGB(200, 240, 255) }, { ZU, RGB(200, 244, 255) } } :: { { any } } do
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
	local name = "Frostfuchs" .. tostring(start)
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
			warn("Frostfuchs:", fehler)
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
		warn("Frostfuchs konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L3) und Knopf auf dem Handy
ContextActionService:BindAction("Frostfuchs", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE)
ContextActionService:SetTitle("Frostfuchs", "Fächer")
