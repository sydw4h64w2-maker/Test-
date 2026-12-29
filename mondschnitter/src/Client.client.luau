--!strict
-- Mondschnitter (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(10, 6, 16) -- Kontur
local GLUTROT = RGB(255, 60, 90) -- Kontur, wenn der Geist Kraft sammelt
local ROSA = RGB(255, 150, 190)
local HELLROSA = RGB(255, 214, 230)
local ROT = RGB(255, 50, 70)
local WEISS = RGB(255, 250, 252)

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
local BLOCK, KUGEL = Enum.PartType.Block, Enum.PartType.Ball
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
	local netz: Netz = {
		v = table.create(n) :: { Vector3 }, n = table.create(n) :: { Vector3 },
		uv = table.create(n) :: { Vector2 }, t = table.create(m * 3) :: { number }, g = table.create(n) :: { Vector3 },
	}
	local function zahl(o: number, lo: number, hi: number): number
		return lo + buffer.readu16(roh, o) / 65535 * (hi - lo)
	end
	for i = 0, n - 1 do
		netz.v[i + 1] = V(zahl(i * 6, d.lo[1], d.hi[1]), zahl(i * 6 + 2, d.lo[2], d.hi[2]), zahl(i * 6 + 4, d.lo[3], d.hi[3]))
		netz.uv[i + 1] = Vector2.new(zahl(n * 6 + i * 4, d.ul[1], d.uh[1]), zahl(n * 6 + i * 4 + 2, d.ul[2], d.uh[2]))
		netz.n[i + 1] = V(0, 0, 0)
	end
	for i = 0, m * 3 - 1 do
		netz.t[i + 1] = buffer.readu16(roh, n * 10 + i * 2) + 1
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
	helm = 0.03, hoerner = 0.028, maske = 0.022, nacken = 0.03, brust = 0.035, schild = 0.03, unterarm = 0.028, aermel = 0.028, faust = 0.025, seil = 0.025,
	haar = 0.03, bart = 0.02, klinge = 0.018, scheide = 0.022, tsuba = 0.018, torii_oben = 0.05, torii_unten = 0.05, baum = 0.035, woge = 0.035, fels = 0.03,
}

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

-- Eine Form aus Körper, Kontur und (über dem See) ihrem Spiegelbild
type Form = (cf: CFrame, s: Vector3, tr: number, hitze: number?) -> ()
local seeHoehe: number? = nil -- Höhe der Wasserfläche; nil = keine Spiegelung

-- Spiegelt eine Lage an der Wasserfläche. Klappt für alles, was links und rechts gleich aussieht.
local function gespiegelt(cf: CFrame, hoehe: number): CFrame
	local x, y, q, p = cf.XVector, cf.YVector, cf.ZVector, cf.Position
	return CFrame.fromMatrix(V(p.X, 2 * hoehe - p.Y, p.Z), V(-x.X, x.Y, -x.Z), V(y.X, -y.Y, y.Z), V(q.X, -q.Y, q.Z))
end

local function form(name: string, textur: string?, farbe: Color3?, ohneRand: boolean?, mitSpiegel: boolean?): Form
	local teile: { { any } } = {}
	local function dazu(v: Vorlage, f: Color3, art: string): MeshPart
		local p = v.p:Clone() :: MeshPart
		p.Color = f
		p.Material = if art ~= "rand" and textur then GLATT else NEON
		if art ~= "rand" and textur then
			p.TextureContent = bilder[textur].inhalt
			p.CastShadow = art == "koerper"
		end
		p.Parent = buehne
		table.insert(teile, { p, v.mitte, v.s, art })
		return p
	end
	local haut = if textur then (farbe or Color3.new(1, 1, 1)) else (farbe or WEISS)
	dazu(vorlage(name, 0), haut, "koerper")
	if mitSpiegel and seeHoehe then
		dazu(vorlage(name, 0), haut, "spiegel")
	end
	if RAND[name] and not ohneRand then
		dazu(vorlage(name, RAND[name]), DUNKEL, "rand")
	end
	local alteHitze = -1
	return function(cf: CFrame, s: Vector3, tr: number, hitze: number?)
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
			if t[4] == "spiegel" then -- was unter Wasser liegt, spiegelt sich nicht
				local m = cf * (t[2] * s)
				local hoch = math.abs(cf.XVector.Y) * gr.X + math.abs(cf.YVector.Y) * gr.Y + math.abs(cf.ZVector.Y) * gr.Z
				if m.Y - hoch * 0.08 < (seeHoehe :: number) then
					p.Transparency = 1
					continue
				end
			end
			p.Size = V(math.max(gr.X, 0.05), math.max(gr.Y, 0.05), math.max(gr.Z, 0.05))
			p.CFrame = (if t[4] == "spiegel" then gespiegelt(cf, seeHoehe :: number) else cf) * C(t[2] * s)
			p.Transparency = if t[4] == "rand" and tr > 0.02 then 1 else tr
			if t[4] == "rand" and h ~= alteHitze then
				p.Color = DUNKEL:Lerp(GLUTROT, h)
			end
		end
		alteHitze = h
	end
end

local function eins(x: number): Vector3
	return V(x, x, x)
end
local function setze(p: BasePart, cf: CFrame, s: Vector3, tr: number)
	if tr >= 0.99 then
		if p.Transparency ~= 1 then
			p.Transparency = 1
		end
		return
	end
	p.CFrame = cf
	p.Size = s
	p.Transparency = tr
end
local function richte(a: Vector3, b: Vector3): CFrame
	local d = (b - a).Unit
	return CFrame.lookAt((a + b) / 2, b, if math.abs(d.Y) > 0.99 then V(1, 0, 0) else V(0, 1, 0))
end
-- spitz zulaufender Lichtstrich von a nach b
local function strich(f: Form, a: Vector3, b: Vector3, dicke: number, tr: number)
	local l = (b - a).Magnitude
	if l < 0.05 or tr >= 0.99 then
		f(CFrame.identity, V(1, 1, 1), 1)
	else
		f(richte(a, b), V(dicke, dicke * 3, l), tr)
	end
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
local SCHNITT: number, KLICK: number = CFG.ERSTARREN, CFG.EINSCHLAG
local FERN = -CFG.ENTFERNUNG
local NEIGUNG = 13 -- Grad: so schräg läuft der große Schnitt durchs Bild
local MOND, MONDR = V(0, 112, -430), 125
local GS = 12 -- Größe des Samurai
local RIESE = V(0, 13, 34) -- Hüfte des Samurai, knapp über dem Wasser

-- Posen: Winkel in Grad (x,y,z). Arm: x=90 zeigt nach vorne, x=180 nach oben.
type Pose = { [string]: { number } }
local STEHEN: Pose = {
	root = { 0, 0, 0 }, ra = { 0, 0, 0 }, la = { 0, 0, 0 }, rb = { 0, 0, 0 }, lb = { 0, 0, 0 },
	kopf = { 0, 0, 0 }, re = { 0, 0, 0 }, le = { 0, 0, 0 }, tief = { 0 }, vor = { 0 },
}
local function pose(werte: Pose): Pose
	local p = table.clone(STEHEN)
	for k, v in werte do
		p[k] = v
	end
	return p
end
local RUHE = pose({ la = { -8, 0, 6 }, ra = { 0, 0, 4 }, rb = { 0, 0, 3 }, lb = { 0, 0, -3 }, kopf = { -6, 0, 0 } })
local IAI = pose({ root = { -20, 24, 0 }, ra = { 58, 0, -40 }, la = { -14, 0, 8 }, rb = { 44, 0, 10 }, lb = { -22, 0, -10 }, kopf = { 16, -22, 0 }, re = { 30, 0, 0 }, le = { 20, 0, 0 }, tief = { 0.42 } })
local TIEFER = pose({ root = { -30, 36, 0 }, ra = { 62, 0, -44 }, la = { -20, 0, 10 }, rb = { 56, 0, 12 }, lb = { -26, 0, -12 }, kopf = { 26, -34, 0 }, re = { 34, 0, 0 }, le = { 24, 0, 0 }, tief = { 0.62 } })
local HIEB = pose({ root = { -14, -52, 0 }, ra = { 84, 0, 62 }, la = { -40, 0, -36 }, rb = { 40, 0, 12 }, lb = { -40, 0, -14 }, kopf = { 10, 48, 0 }, tief = { 0.55 }, vor = { 1.4 } })
local CHIBURI = pose({ root = { -2, -22, 0 }, ra = { 38, 0, 40 }, la = { -14, 0, -8 }, rb = { 18, 0, 8 }, lb = { -14, 0, -8 }, kopf = { -10, 16, 0 }, tief = { 0.1 }, vor = { 1.0 } })
local STECKEN = pose({ root = { -6, 22, 0 }, ra = { 58, 0, -38 }, la = { -8, 0, 8 }, rb = { 14, 0, 6 }, lb = { -12, 0, -6 }, kopf = { -16, -16, 0 }, re = { 28, 0, 0 }, le = { 20, 0, 0 }, tief = { 0.06 }, vor = { 1.0 } })
local ENDE = pose({ la = { -10, 0, 8 }, ra = { 6, 0, 8 }, rb = { 4, 0, 5 }, lb = { -4, 0, -5 }, kopf = { 10, 0, 0 }, vor = { 1.0 } })
local POSEN: { { any } } = {
	{ 0, RUHE }, { 0.7, RUHE }, { 1.5, IAI }, { 6.7, IAI }, { 8.0, TIEFER }, { SCHNITT - 0.02, TIEFER }, { SCHNITT + 0.07, HIEB }, { 11.0, HIEB }, { 11.45, CHIBURI }, { 11.85, CHIBURI },
	{ 12.3, STECKEN }, { 13.6, STECKEN }, { 14.6, ENDE }, { 99, ENDE },
}

local function posiere(gelenke: { Gelenk }, t: number)
	local i = 1
	while POSEN[i + 1][1] <= t do
		i += 1
	end
	local a, b = POSEN[i], POSEN[i + 1]
	local q = rampe(t, a[1], b[1])
	local x = if b[1] - a[1] < 0.45 then raus(q) else weich(q) -- schnelle Bewegungen schnappen
	local pa: Pose, pb: Pose = a[2], b[2]
	local atem = math.sin(t * 2.2) * 1.2 * (1 - rampe(t, 7.6, 8.4))
	local zittern = math.sin(t * 85) * 0.9 * rampe(t, 7.2, 8.6) * (if t < SCHNITT then 1 else 0)
	for _, g in gelenke do
		local wa, wb = pa[g.rolle], pb[g.rolle]
		local dreh = grad(wa[1], wa[2], wa[3]):Lerp(grad(wb[1], wb[2], wb[3]), x)
		if g.rolle == "ra" or g.rolle == "la" then
			dreh *= grad(atem + zittern, 0, 0)
		end
		local pos = g.basis.Position
		if g.rolle == "root" then
			pos += V(0, -mix(pa.tief[1], pb.tief[1], x), -mix(pa.vor[1], pb.vor[1], x))
		end
		g.setzen(C(pos) * dreh * g.basis.Rotation)
	end
end

-- Schwertführung des Samurai (Einheiten: Kopfgröße, Ursprung an der Hüfte) ---------
-- Schwert: Ursprung am Stichblatt, Klinge nach -Z, Schneide nach -Y
local function schwert(ort: Vector3, richtung: Vector3): CFrame
	local r = richtung.Unit
	return CFrame.lookAt(ort, ort + r, V(0, 1, 0):Cross(r)) -- Schneide zeigt dorthin, wohin geschlagen wird
end
local SCHEIDE = CFrame.lookAt(V(-1.28, 0.32, -0.75), V(-1.62, -0.10, 0.4), V(0.25, -1, 0))
local FUEHRUNG: { { any } } = {
	{ 0, SCHEIDE }, { 7.0, SCHEIDE }, { 7.35, SCHEIDE * C(0, 0, 0.45) }, { SCHNITT - 0.12, SCHEIDE * C(0, 0, 0.55) }, { SCHNITT - 0.05, SCHEIDE * C(0, 0, 1.9) },
	{ SCHNITT - 0.015, schwert(V(-1.1, 1.2, -2.1), V(-0.98, -0.18, -0.15)) }, { SCHNITT + 0.02, schwert(V(0.2, 1.35, -2.6), V(0, 0.04, -1)) }, { SCHNITT + 0.05, schwert(V(1.9, 1.9, -2.0), V(0.93, 0.24, -0.3)) },
	{ SCHNITT + 0.4, schwert(V(2.5, 2.25, -1.2), V(0.86, 0.34, 0.25)) }, { 11.1, schwert(V(2.55, 2.3, -1.05), V(0.84, 0.36, 0.32)) }, { 11.4, schwert(V(1.9, 1.0, -1.9), V(0.62, -0.42, -0.6)) },
	{ 11.75, schwert(V(1.9, 0.95, -1.9), V(0.62, -0.46, -0.6)) }, { 12.05, SCHEIDE * C(0, 0, 2.3) }, { 12.72, SCHEIDE * C(0, 0, 0.4) }, { KLICK - 0.04, SCHEIDE * C(0, 0, 0.32) }, { KLICK, SCHEIDE }, { 99, SCHEIDE },
}
local function fuehrung(t: number): CFrame
	local i = 1
	while FUEHRUNG[i + 1][1] <= t do
		i += 1
	end
	local a, b = FUEHRUNG[i], FUEHRUNG[i + 1]
	local q = rampe(t, a[1], b[1])
	return (a[2] :: CFrame):Lerp(b[2], if b[1] - a[1] < 0.1 then q else weich(q))
end

-- Lage eines Armteils: hängt von a nach b, Y zeigt zurück zu a
local function glied(a: Vector3, b: Vector3, vorne: Vector3): CFrame
	local y = (a - b).Unit
	local x = y:Cross(vorne).Unit
	return CFrame.fromMatrix(a, x, y, x:Cross(y))
end
-- Ellbogen aus Schulter, Handgelenk und Richtung
local function ellbogen(a: Vector3, b: Vector3, l1: number, l2: number, pol: Vector3): (Vector3, Vector3)
	local d = b - a
	local l = math.min(d.Magnitude, (l1 + l2) * 0.995)
	local r = d.Unit
	local x = (l1 * l1 - l2 * l2 + l * l) / (2 * l)
	local h = math.sqrt(math.max(l1 * l1 - x * x, 0))
	return a + r * x + (pol - r * pol:Dot(r)).Unit * h, a + r * l
end

-- Kamera: {Start, Ende, von, bis, Blick von, Blick bis, FOV von, FOV bis}
local KAMERA: { { any } } = {
	{ 0, 1.55, V(4.4, 2.2, 13.5), V(2.6, 2.9, 9.5), V(0.4, 15, -60), V(0, 18, -60), 60, 56, { 1.05, 0.4 } },
	{ 1.55, 2.4, V(1.9, 3.3, -7.6), V(1.0, 3.7, -6.2), V(0, 3.9, 0), V(0, 4.1, 0), 46, 40 },
	{ 2.4, 3.05, V(-4.6, 2.9, -4.4), V(-4.1, 2.8, -3.8), V(-0.9, 2.4, -0.7), V(-0.9, 2.4, -0.7), 40, 36 },
	{ 3.05, 5.15, V(-5, 1.5, -27), V(-2, 2.2, -36), V(0, 13, 20), V(0, 42, 34), 72, 76 },
	{ 5.15, 6.55, V(-19, 45, -20), V(-5, 47, -9), V(0, 60, 32), V(0, 59, 32), 56, 50 },
	{ 6.55, 8.1, V(-70, 9, -26), V(-60, 8, -34), V(0, 30, 16), V(0, 29, 14), 60, 56 },
	{ 8.1, SCHNITT - 0.15, V(42, 74, 98), V(24, 66, 84), V(0, 44, -150), V(0, 52, -200), 58, 54 },
	{ SCHNITT - 0.15, SCHNITT + 0.28, V(-3, 15, -50), V(0, 18, -62), V(0, 27, 10), V(0, 29, 10), 78, 84 },
	{ SCHNITT + 0.28, 9.95, V(5.5, 3.4, 9), V(4.4, 4.0, 6.8), V(0, 66, -330), V(0, 74, -330), 64, 58, { 1, 0.45 } },
	{ 9.95, 10.95, V(5, 46, -18), V(-1, 62, -34), V(0, 84, -430), V(0, 96, -430), 56, 48 },
	{ 10.95, 11.75, V(8, 3.2, -90), V(4, 3.6, -85), V(-2, 14, -30), V(-2, 16, -30), 60, 56 },
	{ 11.75, KLICK, V(-5.6, 3.6, -5.6), V(-4.2, 3.2, -4.4), V(-0.8, 2.6, -1.2), V(-0.9, 2.5, -1.4), 42, 34 },
	{ KLICK, 14.75, V(-92, 12, -20), V(-118, 24, -8), V(0, 26, -20), V(0, 34, -22), 70, 74, { 1.6, 1 } },
	{ 14.75, 99, V(3.6, 3.0, 9.5), V(2.6, 5.5, 21), V(0, 26, -110), V(0, 44, -160), 60, 62, { 1.06, 0.5 } },
}
local STOESSE = { { 3.25, 1.6, 1.6 }, { 5.55, 1.4, 4 }, { SCHNITT, 3.4, 9 }, { 10.05, 1.2, 3 }, { KLICK, 3.4, 2.6 } }

local function kamera(t: number, hoch: boolean): (CFrame, number)
	local k = KAMERA[#KAMERA]
	for _, s in KAMERA do
		if t >= s[1] and t < s[2] then
			k = s
			break
		end
	end
	local x = weich(rampe(t, k[1], math.min(k[2], DAUER)))
	local auge = (k[3] :: Vector3):Lerp(k[4], x)
	local fov = mix(k[7], k[8], x)
	local blick = (k[5] :: Vector3):Lerp(k[6], x)
	if hoch then
		if k[9] then -- hochkant weiter weg und mittiger
			auge = blick + (auge - blick) * V(k[9][2], 1, 1) * k[9][1]
			auge = V(auge.X, math.max(auge.Y, 1.2), auge.Z)
		end
		fov = math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * 1.38)), 100)
	end
	local cf = CFrame.lookAt(auge, blick)
	local w = 0.35 * rampe(t, 2.6, 3.2) * (1 - rampe(t, 3.6, 5)) + 0.5 * rampe(t, 7.4, SCHNITT) * (if t < SCHNITT then 1 else 0)
	for _, s in STOESSE do
		if t > s[1] then
			w += s[2] * math.exp(-(t - s[1]) * s[3])
		end
	end
	local schuettel = CFrame.Angles(math.sin(t * 71) * w * 0.011, math.sin(t * 59 + 1) * w * 0.011, math.sin(t * 47 + 2) * w * 0.009)
	return cf * schuettel * C(math.sin(t * 67) * w * 0.1, math.sin(t * 79) * w * 0.1, 0), fov
end

-- Töne aus Studios eigenen Dateien, falls kein eigener Soundtrack eingetragen ist
local KNALL_TON, WUSCH_TON = "rbxasset://sounds/impact_explosion_03.mp3", "rbxasset://sounds/Rocket whoosh 01.wav"
local TOENE: { { any } } = {
	{ 2.5, "rbxasset://sounds/unsheath.wav", 1, 1 }, { 3.1, KNALL_TON, 0.5, 1 }, { 5.5, KNALL_TON, 0.4, 0.9 }, { 7.0, WUSCH_TON, 0.5, 0.8 }, { SCHNITT - 0.03, "rbxasset://sounds/swordslash.wav", 0.8, 1.6 },
	{ SCHNITT + 0.02, KNALL_TON, 0.7, 1.4 }, { 10.05, KNALL_TON, 0.4, 0.9 }, { 12.2, "rbxasset://sounds/unsheath.wav", 0.7, 1 }, { KLICK, KNALL_TON, 0.6, 1.6 },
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
	local rng = Random.new(11)
	local function zufall(a: number, b: number): number
		return rng:NextNumber(a, b)
	end
	local eigene = char == ich.Character and CFG.KAMERA
	local mitBuehne = eigene and CFG.BUEHNE and math.abs(zielHoehe) < 1
	local wasser = basis.Y + 0.06
	seeHoehe = if mitBuehne then wasser else nil
	local meine = Instance.new("Folder")
	meine.Name = "MondschnitterEffekte"
	buehne = meine
	local ziel = basis * V(0, zielHoehe, FERN)

	-- Samurai ---------------------------------------------------------------------
	local helm, helmgold, hoerner = form("helm", "lack", nil, nil, true), form("helmgold", "gold", nil, true, true), form("hoerner", "gold", nil, nil, true)
	local maske, zaehne, bart = form("maske", "maske", nil, nil, true), form("zaehne", "elfenbein", nil, true), form("bart", "weisshaar", nil, nil, true)
	local haar, nacken, brust = form("haar", "weisshaar", nil, nil, true), form("nacken", "lamellen", nil, nil, true), form("brust", "lamellen", nil, nil, true)
	local seil, wappen, kragen = form("seil", "wickel", nil, nil, true), form("wappen", "gold", nil, true, true), form("aermel", "stoff", nil, nil, true)
	local schilde, schurz, arme = {}, {}, {}
	for i = 1, 2 do
		schilde[i] = form("schild", "lamellen", nil, nil, true)
		arme[i] = { ober = form("aermel", "stoff", nil, nil, true), unter = form("unterarm", "lamellen", nil, nil, true), hand = form("faust", "lack", nil, nil, true), knauf = form("wappen", "gold", nil, true) }
	end
	for i = 1, 8 do
		schurz[i] = form("schild", "lamellen", nil, nil, true)
	end
	local function katana(spiegeln: boolean)
		local w = {
			klinge = form("klinge", "klinge", nil, nil, spiegeln), griff = form("griff", "wickel", nil, true, spiegeln), tsuba = form("tsuba", "gold", nil, nil, spiegeln),
			scheide = form("scheide", "lack", nil, nil, spiegeln), schnur = form("schnur", "wickel", nil, true, spiegeln),
		}
		return function(sch: CFrame, scheide: CFrame, g: number, tr: number, trS: number, hitze: number, klinge: number)
			w.klinge(sch, eins(g), if klinge > 0 then tr else 1, hitze)
			w.griff(sch, eins(g), tr)
			w.tsuba(sch, eins(g), tr)
			w.scheide(scheide, eins(g), trS)
			w.schnur(scheide, eins(g), trS)
		end
	end
	local grossesKatana, kleinesKatana = katana(true), katana(true)
	local augen, augenSchein, augenStrich = {}, {}, {}
	for i = 1, 2 do
		augen[i] = teil(KUGEL, eins(1), RGB(255, 236, 200))
		augenSchein[i] = sprite("schein", RGB(255, 40, 50), 3)
		augenStrich[i] = sprite("glanz", RGB(255, 120, 110), 3)
	end
	local augenFunkel = sprite("funkel", RGB(255, 214, 190), 1.3)
	local halo, halo2, haloSchein = bodenbild("halo", RGB(255, 150, 110), 2.4, true), bodenbild("halo", RGB(255, 60, 90), 1.8, true), sprite("schein", RGB(255, 60, 90), 1.6)
	local aura = {}
	for i = 1, 18 do
		aura[i] = { f = sprite("staub" .. (i % 2 + 1), if i % 2 == 0 then RGB(190, 50, 110) else RGB(110, 50, 170), 1), w = i * 2.4, h = zufall(0, 1), r = zufall(1.5, 2.6), v = zufall(0.12, 0.25) }
	end
	local dampf = {}
	for i = 1, 14 do
		dampf[i] = { f = sprite("staub" .. (i % 2 + 1), RGB(255, 226, 236), 1), t0 = 5.75 + zufall(0, 0.5), v = V((if i % 2 == 0 then 1 else -1) * zufall(0.5, 1.1), zufall(-0.5, -0.1), -0.55) * zufall(9, 20), g = zufall(3, 6.5) }
	end

	-- Mond, Himmel -------------------------------------------------------------------
	local himmel: Form? = if eigene then form("himmel", "nacht", nil, true) else nil
	local sterne = {}
	for i = 1, if eigene then 150 else 0 do
		local w, h = zufall(0, 2 * math.pi), math.asin(zufall(0.16, 0.97))
		sterne[i] = { f = form("stern", nil, ({ WEISS, RGB(190, 200, 255), RGB(255, 200, 220) })[i % 3 + 1], true, true), g = zufall(0.35, 1.2) * (if i % 9 == 0 then 1.9 else 1), p = zufall(0, 6), ort = V(math.cos(w) * math.cos(h), math.sin(h), math.sin(w) * math.cos(h)) * 520 }
	end
	local milch = {}
	for i = 1, if eigene then 5 else 0 do
		milch[i] = sprite("milch", if i % 2 == 0 then RGB(170, 130, 255) else RGB(255, 150, 200), 1.1)
	end
	local mond = {} -- 1: oben, 2: unten, dahinter die Spiegelbilder
	for i = 1, if mitBuehne then 4 elseif eigene then 2 else 0 do
		mond[i] = { f = sprite(if i % 2 == 1 then "mond_oben" else "mond_unten", RGB(255, 226, 220), 1.05), oben = i % 2 == 1, see = i > 2 }
	end
	local mondSchein, mondHof, mondStrahlen, mondHeiss = sprite("schein", RGB(255, 130, 150), 1.4), sprite("schein", RGB(255, 200, 200), 1.2), sprite("strahlen", RGB(255, 190, 170), 2), sprite("glanz", RGB(255, 190, 140), 3)
	local schnittflaeche, seeSchein = sprite("schnitt", WEISS, 1.5), sprite("schein", RGB(255, 140, 160), 1)
	local risslicht, risskern = sprite("glanz", RGB(255, 90, 120), 3), sprite("glanz", WEISS, 3)
	local mondBrocken = {}
	for i = 1, 60 do
		mondBrocken[i] = { f = form("fels", "fels", RGB(255, 190, 200), true), x = zufall(-0.95, 0.95), v = V(zufall(-1, 1), zufall(-1, 1), zufall(-0.4, 1)), g = zufall(1.2, 5) * (if i % 7 == 0 then 1.7 else 1), d = zufall(0.3, 1.6) }
	end
	local wolken = {}
	for i = 1, if eigene then 16 else 0 do
		local seite = if i % 2 == 0 then 1 else -1
		wolken[i] = { f = sprite("wolke" .. (i % 2 + 1), WEISS, 1), ort = V(seite * zufall(95, 330), zufall(62, 215), zufall(-400, -330)), g = zufall(110, 210), v = zufall(-2, 2), seite = seite }
	end

	-- Bühne: See, Berge, Tor, Kirschbäume, Laternen --------------------------------------
	local berge, baeume, laternen, glitzer, ringe = {}, {}, {}, {}, {}
	local toriiO: Form?, toriiU: Form?
	local TOR, TG = V(0, 0, -190), 10
	if mitBuehne then
		local v = vorlage("see", 0)
		local p = v.p:Clone() :: MeshPart
		p.Color = RGB(22, 12, 48)
		p.Material = GLATT
		p.Reflectance = 0.06
		p.Size = V(1300, 1300, 1300)
		p.CFrame = C(basis.X, wasser - 650, basis.Z)
		p.Transparency = 0.42
		p.Parent = meine
		for i = 1, 26 do
			local fern = i > 13
			local w = i / 13 * 2 * math.pi + (if fern then 0.27 else 0) + zufall(-0.1, 0.1)
			local b, h, r = zufall(180, 260), zufall(80, 135) * (if fern then 1.3 else 1), if fern then 500 else 420
			if math.abs(math.sin(w) + 1) < 0.16 then
				h *= 0.42 -- vor dem Mond bleiben die Berge niedrig
			end
			local ton = if fern then RGB(150, 96, 168) else RGB(98, 62, 138)
			berge[i] = { f = sprite("berg" .. (i % 2 + 1), ton, 1), s = sprite("berg" .. (i % 2 + 1) .. "_see", ton:Lerp(RGB(40, 20, 70), 0.45), 1), ort = V(math.cos(w) * r, 0, math.sin(w) * r), b = b, h = h }
		end
		toriiO, toriiU = form("torii_oben", "torii", nil, nil, true), form("torii_unten", "torii", nil, nil, true)
		for i, d in { { -44, -112, 6.6, 20 }, { 47, -84, 6.2, 200 }, { 56, 46, 7, 80 }, { -58, 70, 7.4, 300 }, { -96, -190, 8, 130 }, { 104, -176, 8, 10 } } do
			local blueten = {}
			for k = 1, 22 do
				local w, h = zufall(0, 6.28), zufall(0, 1)
				local r = zufall(0.5, 2.5) * (1 - 0.45 * h)
				local ton = ({ RGB(255, 196, 222), RGB(255, 150, 196), RGB(224, 110, 176) })[if h > 0.62 then 1 elseif h > 0.3 then 2 else 3]
				blueten[k] = { u = sprite("bluete" .. (k % 2 + 1), ton:Lerp(RGB(70, 34, 84), 0.45), 1), f = sprite("bluete" .. (k % 2 + 1), ton, 1), ort = V(math.cos(w) * r, 3.4 + h * 2.3, math.sin(w) * r * 0.8), g = zufall(1.5, 2.3), p = zufall(0, 6) }
			end
			local insel = {}
			for k = 1, 5 do
				insel[k] = { f = form("fels", "fels", nil, nil, true), ort = V(math.cos(k * 1.3) * (if k == 1 then 0 else 1.5), -0.2, math.sin(k * 1.3) * (if k == 1 then 0 else 1.3)), g = V(1, 0.55, 1) * (if k == 1 then 1.9 else zufall(0.7, 1.2)) }
			end
			baeume[i] = { stamm = form("baum", "rinde", nil, nil, true), lage = C(d[1], 0, d[2]) * grad(0, d[4], 0), g = d[3], b = blueten, i = insel }
		end
		for i = 1, 30 do
			local x = zufall(12, 95) * (if i % 2 == 0 then 1 else -1)
			local k, d1, d2 = teil(BLOCK, eins(1), RGB(255, 190, 120)), teil(BLOCK, eins(1), RGB(60, 22, 30)), teil(BLOCK, eins(1), RGB(60, 22, 30))
			d1.Material, d2.Material = GLATT, GLATT
			local st = {}
			for e = 1, 4 do
				st[e] = teil(BLOCK, eins(1), RGB(60, 22, 30))
				st[e].Material = GLATT
			end
			laternen[i] = { st = st, m = teil(BLOCK, eins(1), RGB(196, 128, 84)), d1 = d1, d2 = d2, k = k, s = sprite("schein", RGB(255, 140, 70), 1.8), u = sprite("schein", RGB(255, 130, 80), 1), ort = V(x, 0, zufall(-165, 30)), p = zufall(0, 6), g = zufall(1.5, 2.3) }
		end
		for i = 1, 110 do -- Mondlicht glitzert auf dem Wasser
			local z = -8 - 330 * (i / 110) ^ 1.6
			glitzer[i] = { f = form("linse", nil, if i % 3 == 0 then WEISS else RGB(255, 178, 190), true), ort = V(zufall(-1, 1) * (3 - z * 0.14), 0, z), p = zufall(0, 6), v = zufall(2, 5), l = zufall(1.2, 3.4) * (1 - z / 90) }
		end
	end
	-- Ringe auf dem Wasser: {Start, Dauer, Ort, Größe}
	for i, d in { { 0.1, 2.2, 0, 0, 16 }, { 1.35, 1.5, 0, 0, 22 }, { 2.5, 1.1, 0, 0, 34 }, { 2.75, 1.2, 0, 34, 70 }, { 3.2, 1.6, 0, 34, 150 }, { 3.7, 1.7, 0, 34, 190 }, { 4.6, 1.9, 0, 34, 170 }, { 5.6, 1.5, 0, 34, 220 }, { 7.1, 1.4, 0, 0, 60 }, { 11.4, 1.3, 0, 0, 26 }, { 14.7, 2.4, 0, -1, 18 }, { 15.7, 2.4, 0, -1, 18 } } do
		ringe[i] = { f = bodenbild("kreis", RGB(255, 200, 220), 1.3), t0 = d[1], d = d[2], ort = basis * V(d[3], 0.12, d[4]), g = d[5] }
	end
	local bann, bann2 = bodenbild("kreis_gross", RGB(255, 90, 120), 2, true), bodenbild("kreis_gross", RGB(255, 190, 200), 1.6, true)
	local fussSchein, zielSchein = bodenbild("schein", RGB(255, 80, 120), 2), bodenbild("schein", RGB(255, 120, 160), 2)

	-- Wellen und Gischt -----------------------------------------------------------------
	local wogen = {}
	for i = 1, 14 do -- Kranz um den Samurai
		local w = i / 14 * 2 * math.pi
		wogen[i] = { f = form("woge", "woge"), lage = C(RIESE.X, 0, RIESE.Z) * CFrame.Angles(0, w, 0), r0 = 13, r1 = if i == 1 or i == 13 then 19 else 30 + i % 3 * 4, g = 4.4 + i % 3 * 1.2, t0 = 3.12 + i % 3 * 0.14, t1 = 4.15, t2 = 5.3 }
	end
	for i = 1, 36 do -- der Schnitt teilt den See
		local seite = if i % 2 == 0 then 1 else -1
		local z = -27 - (i // 2) * 11
		wogen[14 + i] = { f = form("woge", "woge"), lage = C(0, 0, z) * grad(0, -90 * seite, 0), r0 = 3, r1 = 12 + (-z) * 0.085 + i % 3 * 1.5, g = 3.4 + (-z) * 0.02 + i % 4 * 0.5, t0 = SCHNITT + 0.02 - z * 0.0009, t1 = 9.5, t2 = 10.0 }
	end
	local gischt = {}
	local function spritz(t0: number, dauer: number, ort: Vector3, hoehe: number, breite: number)
		table.insert(gischt, { f = sprite("gischt" .. (#gischt % 2 + 1), WEISS, 1), t0 = t0, d = dauer, o = ort, h = hoehe, b = breite })
	end
	for i = 1, 20 do
		local w = i / 20 * 2 * math.pi
		spritz(3.15 + i % 4 * 0.1, zufall(0.9, 1.4), RIESE * V(1, 0, 1) + V(math.cos(w) * zufall(12, 22), 0, math.sin(w) * zufall(10, 20)), zufall(26, 52), zufall(18, 30))
	end
	for i = 1, 26 do
		spritz(SCHNITT + 0.02 + i * 0.012, zufall(0.7, 1.1), V((if i % 2 == 0 then 1 else -1) * (4 + i * 0.5), 0, -10 - i * 9), zufall(14, 26), zufall(10, 18))
	end
	for i = 1, 30 do
		local w = zufall(0, 6.28)
		spritz(KLICK + zufall(0.02, 0.3), zufall(0.9, 1.5), V(math.cos(w) * zufall(4, 34), 0, FERN + math.sin(w) * zufall(4, 34)), zufall(24, 60), zufall(18, 32))
	end
	for i = 1, 6 do
		spritz(11.45 + i % 3 * 0.08, 1.2, TOR + V(-70 + i * 16, 0, 4), zufall(24, 40), zufall(24, 34))
	end
	local rinnsal = {}
	for i = 1, 64 do -- Wasser läuft an der Rüstung herab
		rinnsal[i] = { f = form("linse", nil, if i % 3 == 0 then WEISS else RGB(176, 206, 255), true), x = zufall(-2.6, 2.6), z = zufall(-1.4, 0.3), h = zufall(0.5, 4.4), p = zufall(0, 1), v = zufall(1.1, 1.8), l = zufall(4, 11) }
	end

	-- Blütenblätter -----------------------------------------------------------------------
	local FARBEN = { RGB(255, 172, 206), RGB(255, 206, 226), RGB(248, 128, 178) }
	local blaetter = {}
	for i = 1, 150 do
		blaetter[i] = { f = form("blatt", nil, FARBEN[i % 3 + 1], true), ort = V(zufall(0, 90), zufall(0, 46), zufall(0, 130)), v = V(zufall(2, 5), zufall(-3.4, -1.6), zufall(-2.5, -0.5)), p = zufall(0, 6), g = zufall(0.45, 0.9) }
	end
	local sog = {}
	for i = 1, 90 do -- werden in die Klinge gezogen
		sog[i] = { f = form("blatt", nil, FARBEN[i % 3 + 1], true), w = zufall(0, 6.28), r = zufall(22, 74), h = zufall(-8, 46), t0 = zufall(6.6, 8.0), g = zufall(1.4, 3) }
	end
	local sturm = {}
	for i = 1, 330 do -- Samurai und Gegner lösen sich in Blüten auf
		local riese = i <= 220
		local w = zufall(0, 6.28)
		sturm[i] = {
			f = form("blatt", nil, FARBEN[i % 3 + 1], true), t0 = KLICK + (if riese then zufall(0.05, 0.85) else zufall(0, 0.12)), g = if riese then zufall(1.3, 2.8) else zufall(1.0, 2.2), p = zufall(0, 6), dreh = zufall(2, 7),
			o = if riese then RIESE + V(zufall(-2.6, 2.6), zufall(-0.8, 5.6), zufall(-1.4, 1.1)) * GS else V(zufall(-18, 18), zufall(1, 7), FERN + zufall(-16, 10)),
			v = if riese then V(zufall(-16, 16), zufall(4, 22), zufall(-52, -16)) else V(math.cos(w) * zufall(10, 60), zufall(16, 62), math.sin(w) * zufall(10, 60)),
		}
	end

	-- Schnitt -------------------------------------------------------------------------------
	local boegen = {}
	for i, d in { { ROT, 1.03, 0.6 }, { ROSA, 1.0, 1 }, { WEISS, 0.985, 1.6 } } do
		boegen[i] = { f = form("sichel", nil, d[1] :: Color3, true), nach = form("sichel", nil, d[1] :: Color3, true), g = d[2] :: number, h = d[3] :: number }
	end
	local wasserlinie, wasserkern = form("linse", nil, ROT, true), form("linse", nil, WEISS, true)
	local schnitte = {}
	for i = 1, 54 do -- beim Klick: alles wird aus allen Richtungen durchtrennt
		local w, k = zufall(0, 6.28), zufall(-0.75, 0.75)
		local d = V(math.cos(w) * math.cos(k), math.sin(k), math.sin(w) * math.cos(k))
		schnitte[i] = { f = form("linse", nil, if i % 3 == 0 then ROSA else WEISS, true), o = V(zufall(-20, 20), zufall(1, 26), FERN + zufall(-20, 20)), d = d, l = zufall(34, 74), t0 = KLICK - 0.01 + i / 54 * 0.2, g = zufall(0.5, 1.5) }
	end
	local opfer: { { teil: BasePart, a: Form, b: Form, ort: Vector3? } } = {}
	for _, m in workspace:GetDescendants() do
		if m:IsA("Humanoid") and m.Parent and m.Parent ~= char then
			local w = m.Parent:FindFirstChild("HumanoidRootPart")
			if w and w:IsA("BasePart") and #opfer < 14 then
				table.insert(opfer, { teil = w, a = form("linse", nil, ROT, true), b = form("linse", nil, WEISS, true), ort = nil })
			end
		end
	end

	-- Staub und Lichtblitze -------------------------------------------------------------------
	local staub = {}
	local function puste(t0: number, dauer: number, ort: Vector3, flug: Vector3, gross: number, farbe: Color3)
		table.insert(staub, { f = sprite("staub" .. (#staub % 2 + 1), farbe, 1), t0 = t0, d = dauer, o = ort, v = flug, g = gross, r = zufall(0, 360), w = zufall(-40, 40) })
	end
	for i = 1, 24 do
		local w, v = i / 24 * 2 * math.pi, zufall(12, 44)
		puste(3.2 + zufall(0, 0.5), zufall(1.2, 2.2), basis * (RIESE * V(1, 0, 1) + V(math.cos(w) * 14, 2, math.sin(w) * 14)), V(math.cos(w) * v, zufall(0, 6), math.sin(w) * v), zufall(9, 17), RGB(206, 176, 226))
	end
	for i = 1, 54 do
		local w, v = zufall(0, 6.28), zufall(16, 66)
		puste(KLICK + 0.05 + zufall(0, 0.2), zufall(0.9, 1.6), ziel + V(math.cos(w) * 8, zufall(0, 8), math.sin(w) * 8), V(math.cos(w) * v, zufall(0, 20), math.sin(w) * v), zufall(10, 20), if i % 2 == 0 then RGB(255, 190, 214) else RGB(255, 226, 236))
	end
	local wellen = {}
	for i, d in { { SCHNITT, 120, 0, 0.5 }, { SCHNITT + 0.05, 200, 0, 0.7 }, { KLICK, 110, FERN, 0.7 }, { KLICK + 0.1, 230, FERN, 1.1 }, { KLICK + 0.25, 300, FERN, 1.3 } } do
		wellen[i] = { f = bodenbild("ring", if i % 2 == 0 then ROSA else HELLROSA, 1.5), t0 = d[1], g = d[2], ort = basis * V(0, 0.5 + i * 0.05, d[3]), d = d[4] }
	end
	local blitz, blitzStrahl, blitzSchein = sprite("funkel", WEISS, 4), sprite("strahlen", RGB(255, 190, 210), 4), sprite("schein", RGB(255, 110, 150), 3)
	local klickFunkel, klickSchein, griffSchein, klingenFunkel = sprite("funkel", WEISS, 3), sprite("schein", RGB(255, 140, 170), 3), sprite("schein", RGB(255, 70, 100), 2.4), sprite("funkel", WEISS, 3)
	local lichtSaeule = {}
	for i = 1, 9 do
		lichtSaeule[i] = form("linse", nil, if i % 2 == 0 then ROSA else WEISS, true)
	end
	local funken = {}
	for i = 1, 46 do
		funken[i] = { f = form("linse", nil, if i % 2 == 0 then ROT else HELLROSA, true), t0 = zufall(1.3, 8.2), w = zufall(0, 6.28), r = zufall(1.6, 6) }
	end
	local lichtAnker = teil(BLOCK, V(0.2, 0.2, 0.2), WEISS)
	meine.Parent = workspace

	-- Figur, und ihr Spiegelbild im See
	local gelenke = findeGelenke(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator and char == ich.Character then
		for _, spur in animator:GetPlayingAnimationTracks() do
			spur:Stop(0.1)
		end
	end
	local paare: { { BasePart } } = {}
	if mitBuehne then
		for _, p in char:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 0.9 then
				local k = p:Clone() :: BasePart
				for _, kind in k:GetDescendants() do
					if kind:IsA("JointInstance") or kind:IsA("Constraint") or kind:IsA("Attachment") or kind:IsA("LuaSourceContainer") or kind:IsA("Sound") then
						kind:Destroy()
					end
				end
				k.Anchored, k.CanCollide, k.CanQuery, k.CanTouch, k.CastShadow = true, false, false, false, false
				k.Parent = meine
				table.insert(paare, { p, k })
			end
		end
	end
	-- Töne
	lichtAnker.CFrame = basis
	local toene = {}
	local liste: { { any } } = if CFG.SOUND_ID ~= "" then { { 0, CFG.SOUND_ID, 1, 1.5 } } else TOENE
	for i, d in liste do
		local s = Instance.new("Sound")
		s.SoundId = d[2]
		s.PlaybackSpeed = d[3]
		s.Volume = d[4]
		s.RollOffMaxDistance = 400
		s.Parent = lichtAnker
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
		b2.Intensity = 0.8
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

	-- Nur beim Angreifer: andere Figuren sind in den Nahaufnahmen unsichtbar, die Map ist es während der ganzen Bühne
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
	-- auch die Gegner spiegeln sich im See
	local gegnerBild: { { BasePart } } = {}
	if mitBuehne then
		for _, p in statisten do
			if #gegnerBild < 160 and p.Transparency < 0.9 and (p.Position - ziel).Magnitude < CFG.RADIUS then
				local k = p:Clone() :: BasePart
				for _, kind in k:GetDescendants() do
					if not kind:IsA("DataModelMesh") and not kind:IsA("SurfaceAppearance") then
						kind:Destroy()
					end
				end
				k.Anchored, k.CanCollide, k.CanQuery, k.CanTouch, k.CastShadow = true, false, false, false, false
				k.Parent = meine
				table.insert(gegnerBild, { p, k })
			end
		end
	end
	local karte: { any } = {}
	if mitBuehne then
		local wahl = OverlapParams.new()
		wahl.FilterType = Enum.RaycastFilterType.Exclude
		wahl.FilterDescendantsInstances = { char, meine }
		wahl.MaxParts = 6000
		for _, p in workspace:GetPartBoundsInBox(basis, V(1300, 700, 1300), wahl) do
			if not istFigur[p] and not p:IsA("Terrain") then
				table.insert(karte, p)
				for _, kind in p:GetChildren() do
					if kind:IsA("Decal") then
						table.insert(karte, kind)
					end
				end
			end
		end
		for _, p in karte do
			p.LocalTransparencyModifier = 1
		end
	end
	local versteckt = false
	local function verstecke(an: boolean)
		if versteckt ~= an then
			versteckt = an
			for _, p in statisten do
				p.LocalTransparencyModifier = if an then 1 else 0
			end
		end
	end

	local tagHell, tagAmbient, tagAussen, tagTon = Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top
	local rad = math.rad(NEIGUNG)

	-- Mond: zwei halbe Scheiben, die entlang des Schnitts auseinandergleiten ------------------------
	local function zeichneMond(t: number)
		local sicht = cam.CFrame
		local laengs = sicht.RightVector * math.cos(rad) + sicht.UpVector * math.sin(rad)
		local quer = sicht.UpVector * math.cos(rad) - sicht.RightVector * math.sin(rad)
		local her = -sicht.LookVector
		local mitte = basis * MOND
		local auf = weich(rampe(t, 10.0, 10.8)) + 0.35 * weich(rampe(t, 11.3, 15.5))
		local ruck = 0.02 * raus(rampe(t, 9.62, 9.75))
		local r = MONDR
		-- Verschiebung der Hälften: { entlang des Schnitts, quer dazu } in Mondradien
		local wege = { { 0.27 * auf, 0.17 * auf + ruck }, { -0.15 * auf, -0.05 * auf - ruck } }
		local versatz = { laengs * (wege[1][1] * r) + quer * (wege[1][2] * r), laengs * (wege[2][1] * r) + quer * (wege[2][2] * r) }
		-- dasselbe gespiegelt, für den See
		local laengsS = sicht.RightVector * math.cos(rad) - sicht.UpVector * math.sin(rad)
		local querS = -sicht.UpVector * math.cos(rad) - sicht.RightVector * math.sin(rad)
		local mitteS = V(mitte.X, 2 * wasser - mitte.Y, mitte.Z)
		local kipp = { -NEIGUNG - 5 * auf, -NEIGUNG + 2 * auf }
		for i, m in mond do
			local k = (i - 1) % 2 + 1
			local n = if m.oben then quer else -quer
			local p = mitte + versatz[k] + n * (r * 0.5)
			if m.see then
				p = mitteS + laengsS * (wege[k][1] * r) + querS * ((wege[k][2] + (if m.oben then 0.5 else -0.5)) * r)
				m.f(p, r * 2, 0.45, 180 - kipp[k], r * 1.004, RGB(200, 130, 160))
			else
				m.f(p, r * 2, 0, kipp[k], r * 1.004)
			end
		end
		local offen = weich(rampe(t, 10.0, 10.85))
		schnittflaeche(mitte + versatz[1] - quer * (r * 0.01) + her * 3, r * 1.985, if offen > 0.01 then 0 else 1, kipp[1], math.max(r * 0.46 * offen, 0.2))
		mondHof(mitte - her * 14, r * 3.2, 0.5, 0)
		mondSchein(mitte - her * 18, r * 5.4, 0.5, 0)
		local glut = rampe(t, 10.0, 10.4) * (1 - 0.55 * rampe(t, 11.5, 15))
		mondStrahlen(mitte + versatz[1] * 0.5 - her * 10, r * 5 * math.max(glut, 0.01), if glut > 0.02 then 1 - 0.42 * glut else 1, t * 5)
		mondHeiss(mitte + (versatz[1] + versatz[2]) * 0.5 + her * 5, r * 3.0, if glut > 0.02 then 1 - 0.5 * glut else 1, -NEIGUNG, r * 0.36 * math.max(glut, 0.1))
		seeSchein(V(mitte.X, 2 * wasser - mitte.Y, mitte.Z), r * 5, if mitBuehne then 0.62 else 1, 0)
		-- der Schnitt selbst: ein haarfeiner Strich durch Mond und Himmel
		local strichT = raus(rampe(t, 9.42, 9.6)) * (1 - rampe(t, 10.3, 10.9))
		risslicht(mitte + her * 8, 760 * math.max(raus(rampe(t, 9.42, 9.6)), 0.01), if strichT > 0.02 then 1 - 0.85 * strichT else 1, -NEIGUNG, 16)
		risskern(mitte + her * 9, 700 * math.max(raus(rampe(t, 9.42, 9.6)), 0.01), if strichT > 0.02 then 1 - strichT else 1, -NEIGUNG, 4.5)
		for i, b in mondBrocken do
			local a = math.max(t - 10.05, 0)
			local weg = raus(rampe(a, 0, 4))
			local p = mitte + laengs * (b.x * r) + (versatz[1] + versatz[2]) * 0.5 + (laengs * b.v.X + quer * b.v.Y * 0.8 + her * b.v.Z) * (r * 0.55 * weg)
			b.f(C(p) * CFrame.Angles(a * b.d + i, a * b.d * 0.7, i), eins(b.g * raus(rampe(a, 0, 0.3)) + 0.05), if a > 0 then 0 else 1)
		end
	end

	local function zeichneBuehne(t: number)
		if himmel then
			himmel(basis * grad(0, 0, 0), eins(900), 0)
		end
		for _, s in sterne do
			s.f(C(basis * s.ort) * CFrame.Angles(0, 0, s.p + t * 0.3), eins(s.g * (1 + 0.35 * math.sin(t * 5 + s.p)) * 1.9), 0)
		end
		for i, m in milch do
			local w = (i - 3) * 0.6 - 1.1
			m(basis * (V(math.cos(w) * 0.95, 0.70 + 0.16 * math.sin(i * 1.3), math.sin(w)) * 500), 460, 0.5, 24, 270)
		end
		for _, w in wolken do
			local weg = weich(rampe(t, 9.9, 13)) * 60 * w.seite -- der Schnitt schiebt auch die Wolken weg
			w.f(basis * (w.ort + V(w.v * t + weg, 0, 0)), w.g, 0.06, math.sin(t * 0.6 + w.g) * 1.5, w.g * 0.52)
		end
		for _, b in berge do
			local p = basis * b.ort
			b.f(V(p.X, wasser + b.h * 0.5 - 3, p.Z), b.b, 0, 0, b.h)
			b.s(V(p.X, wasser - b.h * 0.5 + 3, p.Z), b.b, 0.25, 0, b.h)
		end
		if toriiO and toriiU then
			local lage = basis * C(TOR)
			toriiU(lage, eins(TG), 0)
			local a = math.max(t - 10.06, 0)
			local rutsch = math.min(5 * a * a, 2.2)
			local fall = math.max(a - 0.45, 0)
			local p = V(-math.cos(rad), -math.sin(rad), 0) * (rutsch * TG * 0.42) + V(-9 * fall, -34 * fall * fall, 0)
			toriiO(lage * C(p) * grad(0, 0, 22 * fall), eins(TG), if p.Y > -150 then 0 else 1)
		end
		for i, b in baeume do
			local lage = basis * b.lage
			b.stamm(lage * C(0, 0.55 * b.g, 0), eins(b.g), 0)
			for _, s in b.i do
				s.f(lage * C(s.ort * b.g), s.g * b.g, 0)
			end
			for _, q in b.b do
				local ort, dreh = lage * (q.ort * b.g + V(math.sin(t * 1.3 + q.p) * 0.3, 0.55 * b.g + math.sin(t * 1.7 + q.p) * 0.2, 0)), math.sin(t * 1.1 + q.p) * 4
				q.f(ort, q.g * b.g, 0, dreh)
				q.u(V(ort.X, 2 * wasser - ort.Y, ort.Z), q.g * b.g, 0.3, 180 - dreh)
			end
		end
		for _, l in laternen do
			local ort = basis * (l.ort + V(math.sin(t * 0.4 + l.p) * 0.8, 0, 0))
			local lage = C(ort.X, wasser + 0.08 * math.sin(t * 1.6 + l.p), ort.Z) * CFrame.Angles(0, l.p + t * 0.1, 0.04 * math.sin(t * 1.3 + l.p))
			setze(l.k, lage * C(0, 0.75 * l.g, 0), V(1, 1.2, 1) * l.g, 0)
			setze(l.m, gespiegelt(lage * C(0, 0.75 * l.g, 0), wasser), V(1, 1.2, 1) * l.g, 0)
			for e, s in l.st do
				setze(s, lage * C((if e % 2 == 0 then 0.5 else -0.5) * l.g, 0.75 * l.g, (if e > 2 then 0.5 else -0.5) * l.g), V(0.1, 1.3, 0.1) * l.g, 0)
			end
			setze(l.d1, lage * C(0, 0.1 * l.g, 0), V(1.35, 0.16, 1.35) * l.g, 0)
			setze(l.d2, lage * C(0, 1.4 * l.g, 0), V(1.2, 0.12, 1.2) * l.g, 0)
			l.s(lage.Position + V(0, 0.8 * l.g, 0), 7 * l.g * (1 + 0.06 * math.sin(t * 11 + l.p)), 0.45, 0)
			l.u(lage.Position - V(0, 1.2 * l.g, 0), 4.4 * l.g, 0.5, 0, 6.5 * l.g)
		end
		for _, g in glitzer do
			local a = math.sin(t * g.v + g.p)
			local ort = basis * g.ort
			g.f(C(ort.X, wasser + 0.05, ort.Z) * basis.Rotation * grad(0, 90, 0), V(0.35 * (1 - g.ort.Z / 160), 0.1, g.l), if a > 0.05 then 0.75 - 0.6 * a else 1)
		end
	end

	-- Samurai: eine Hierarchie aus Hüfte, Brust, Kopf und zwei Armen, deren Hände das Schwert halten ----
	local klingenOrt = basis.Position
	local function zeichneSamurai(t: number)
		local hub = -84 * (1 - raus(rampe(t, 3.05, 5.0))) -- steigt aus dem See
		local da = t > 3.0 and t < KLICK + 0.95
		local macht = weich(rampe(t, 6.9, 8.6)) * (1 - rampe(t, SCHNITT + 0.5, 10.5))
		local function weg(h: number): number -- löst sich von oben nach unten in Blüten auf
			return if da then rampe(t, KLICK + 0.05 + 0.6 * h, KLICK + 0.33 + 0.6 * h) else 1
		end
		local aus = raus(rampe(t, 6.55, 7.6)) * (1 - raus(rampe(t, SCHNITT - 0.06, SCHNITT)))
		local nach = raus(rampe(t, SCHNITT - 0.02, SCHNITT + 0.12)) * (1 - weich(rampe(t, 11.1, 12.0)))
		local atem = math.sin(t * 1.7) * 0.03
		local huefte = basis * C(RIESE + V(0, hub, 0)) * grad(-5 * aus - 4 * nach, 16 * aus - 14 * nach, 0)
		local rumpf = huefte * C(0, 0.1 * GS, 0) * grad(-14 * aus - 6 * nach + 3 * math.sin(t * 1.7) * (1 - aus), 14 * aus - 26 * nach, 3 * nach)
		local blickt = weich(rampe(t, 4.9, 5.4)) * (1 - weich(rampe(t, 6.4, 6.9)))
		local kopf = rumpf * C(V(0, 2.98, -0.18) * GS) * grad(12 * aus + 8 * nach - 14 * blickt + 2 * math.sin(t * 1.7 + 1), -26 * aus + 34 * nach + 8 * blickt, 0) * C(V(0, 0.98 + atem, -0.05) * GS)
		local KG = GS * 0.88
		local hut = kopf * C(0, 0.25 * KG, 0.03 * KG)
		local h1 = weg(0)
		helm(hut, eins(KG), h1, macht)
		helmgold(hut, eins(KG), h1)
		hoerner(hut, eins(KG), h1, macht)
		maske(kopf, eins(KG), h1, macht)
		zaehne(kopf, eins(KG), h1)
		bart(kopf * grad(math.sin(t * 2.1) * 2, 0, 0), eins(KG), h1)
		haar(kopf * grad(math.sin(t * 1.9) * 4 - 14 * nach, math.sin(t * 1.3) * 4, 0), V(1, 1, 1 + 0.05 * math.sin(t * 3)) * KG, h1)
		nacken(kopf * C(0, 0.18 * KG, 0.06 * KG), eins(KG), h1, macht)
		kragen(rumpf * C(V(0, 3.35, -0.1) * GS), V(1.15, 0.6, 1.15) * GS, weg(0.2))
		brust(rumpf, eins(GS), weg(0.35), macht)
		wappen(rumpf * C(V(0, 1.86, -1.08) * GS) * grad(-2, 0, 0), eins(GS * 0.78), weg(0.3))
		seil(huefte * C(V(0, 0.02, 0) * GS), V(0.98, 1, 0.9) * GS, weg(0.7))
		for i, s in schurz do
			local w = (i - 0.5) / 8 * 2 * math.pi
			s(huefte * CFrame.Angles(0, w, 0) * C(V(0, -0.12, 0.80 + 0.28 * math.abs(math.sin(w))) * GS) * grad(-20 + 3 * math.sin(t * 1.5 + i), 0, 0), V(0.60, 0.78, 0.7) * GS, weg(0.85), macht)
		end

		local sch = huefte * C(Vector3.zero)
		local lokal = fuehrung(t)
		local schwertLage = sch * C(lokal.Position * GS) * lokal.Rotation
		local scheide = sch * C(SCHEIDE.Position * GS) * SCHEIDE.Rotation
		grossesKatana(schwertLage, scheide, GS, weg(0.4), weg(0.6), macht, 1)
		klingenOrt = schwertLage * V(0, 0.1 * GS, -2.4 * GS)
		for i, a in arme do
			local seite = if i == 1 then 1 else -1 -- 1: rechts
			local schulter = rumpf * (V(1.52 * seite, 2.46, 0) * GS)
			-- rechte Hand am Griff, linke an der Scheide
			local griffCF = if i == 1 then schwertLage * C(0, 0, 0.55 * GS) else scheide * C(0, 0, -0.75 * GS)
			if i == 1 then
				local greift = weich(rampe(t, 5.9, 6.9)) -- vorher hängt der Arm ruhig herab
				griffCF = (huefte * C(V(2.15, 0.35, -0.7) * GS) * grad(0, 90, 0)):Lerp(griffCF, greift)
			end
			local hoch = schulter - griffCF.Position
			local z = griffCF.ZVector
			local y = (hoch - z * hoch:Dot(z)).Unit
			local handCF = CFrame.fromMatrix(griffCF.Position, y:Cross(z), y, z)
			local pol = rumpf:VectorToWorldSpace(V(0.9 * seite, -0.75, 0.55))
			local knick, gelenk = ellbogen(schulter, handCF * V(0, 0.62 * GS, 0), 1.5 * GS, 1.5 * GS, pol)
			local tr = weg(0.25 + 0.2 * i)
			a.ober(glied(schulter, knick, rumpf.ZVector), V(1.05, 1.0, 1.05) * GS, tr)
			a.unter(glied(knick, gelenk, rumpf.ZVector), V(1.05, 1.06, 1.05) * GS, tr, macht)
			a.hand(handCF, V(1, 1, 1) * GS * 0.98, tr)
			a.knauf(glied(knick, gelenk, rumpf.ZVector) * C(V(0, 0.02, 0) * GS) * grad(0, 90 * seite, 0) * C(V(0, 0, -0.52) * GS), eins(GS * 0.42), tr)
			local hebt = math.clamp((knick - schulter).Unit.Y + 0.8, 0, 1.2)
			schilde[i](rumpf * C(V(1.70 * seite, 2.92, -0.02) * GS) * grad(0, 90 * seite, 0) * grad(-14 - 38 * hebt, 0, 0), V(1.22, 1.0, 1.1) * GS, weg(0.2), macht)
		end

		-- Augen flammen auf
		local an = raus(rampe(t, 5.5, 5.62))
		local flamme = an * (0.55 + 0.3 * macht + 0.8 * math.exp(-math.max(t - 5.5, 0) * 3)) * (if h1 < 0.3 then 1 else 0)
		for i = 1, 2 do
			local s = if i == 1 then 1 else -1
			local ort = kopf * C(V(0.37 * s, 0.045, -0.99) * KG) * grad(0, -20 * s, 20 * s)
			setze(augen[i], ort, V(0.27, 0.085, 0.10) * KG, if da and h1 < 0.3 then (1 - an) * 0.98 else 1)
			local vor = kopf * (V(0.38 * s, 0.045, -1.2) * KG)
			augenSchein[i](vor, 9 * flamme + 0.1, if da and flamme > 0.02 then 0.35 else 1, 0)
			augenStrich[i](vor, 26 * flamme + 0.1, if da and flamme > 0.02 then 0.25 else 1, -8 * s, 2.6)
		end
		local fx = rampe(t, 5.5, 5.85)
		augenFunkel(kopf * (V(0.38, 0.045, -1.3) * KG), 13 * math.sin(math.pi * fx), if fx > 0 and fx < 1 then 0 else 1, 45 * fx)

		-- Flammenrad hinter dem Kopf
		local hx = raus(rampe(t, 5.75, 6.4)) * (1 - weich(rampe(t, KLICK, KLICK + 0.5)))
		local radCF = rumpf * C(V(0, 3.7, 1.7) * GS) * grad(-90, 0, 0)
		halo(radCF * CFrame.Angles(0, t * 0.35, 0), 7.4 * GS * hx, if hx > 0.02 then 0.12 else 1)
		halo2(radCF * C(0, -2, 0) * CFrame.Angles(0, -t * 0.22, 0), 10 * GS * hx, if hx > 0.02 then 0.5 else 1)
		local vonVorn = radCF.YVector:Dot(cam.CFrame.Position - radCF.Position) > 0 -- von hinten würde der Schein den Samurai verdecken
		haloSchein(radCF * V(0, -5, 0), 10 * GS * hx + 0.1, if hx > 0.02 and vonVorn then 0.6 else 1, 0)

		for i, a in aura do
			local x = (a.h + t * a.v) % 1
			local st = weich(rampe(t, 4.6, 6)) * (1 - rampe(t, KLICK - 0.1, KLICK + 0.3))
			a.f(huefte * (V(math.cos(a.w) * a.r, -0.9 + 6.6 * x, 1.2 + math.sin(a.w) * 0.7) * GS), (1.6 + 1.6 * x) * GS, if st > 0.02 and vonVorn then 1 - 0.34 * st * math.sin(math.pi * x) else 1, a.w * 50 + t * 12)
		end
		for _, d in dampf do
			local a = t - d.t0
			local x = rampe(a, 0, 1.0)
			d.f(kopf * (V(0, -0.8, -1.2) * KG + d.v * raus(x)), d.g * (0.4 + raus(x)), if x > 0 and x < 1 then 0.5 + 0.5 * x else 1, a * 40)
		end
		for i, r in rinnsal do
			local st = rampe(t, 3.3, 3.7) * (1 - rampe(t, 4.9, 6.1))
			local x = (r.p + t * r.v) % 1
			local von = rumpf * (V(r.x, r.h, r.z) * GS) - V(0, 26 * x * x + 4 * x, 0)
			strich(r.f, von + V(0, r.l * 0.5, 0), von - V(0, r.l * 0.5, 0), 0.55 * st + 0.05, if st > 0.05 and von.Y > wasser and i / 64 < st then 0.25 + 0.6 * x else 1)
		end
	end

	local function zeichne(t: number)
		local nachS, nachK = t - SCHNITT, t - KLICK
		if eigene and cc then
			local hoch = cam.ViewportSize.X < cam.ViewportSize.Y
			local lage, fov = kamera(t, hoch)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			verstecke(t > 1.55 and t < 10.95)
		end
		if eigene then
			zeichneMond(t)
		end
		zeichneBuehne(t)
		zeichneSamurai(t)

		-- Figur und ihr Schwert ---------------------------------------------------------------
		posiere(gelenke, t)
		local arm = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
		local bauch = char:FindFirstChild("LowerTorso") or char:FindFirstChild("Torso")
		local faust, guertel = basis * C(1.5, 2, 0), basis * C(0, 2, 0)
		if arm and arm:IsA("BasePart") then
			faust = arm.CFrame * C(0, if arm.Name == "Right Arm" then -0.95 else 0, 0)
		end
		if bauch and bauch:IsA("BasePart") then
			guertel = bauch.CFrame * C(0, if bauch.Name == "Torso" then -0.62 else 0.1, 0)
		end
		local PS = 0.68
		local huelle = guertel * CFrame.lookAt(V(-1.12, 0.05, -0.7), V(-1.42, -0.36, 0.5), V(0.25, -1, 0))
		local inHand = faust * CFrame.lookAt(Vector3.zero, V(0, -0.62, -0.78), V(-0.9, 0.2, 0)) * C(0, 0, -0.55 * PS)
		local raus1 = 0.16 * raus(rampe(t, 2.5, 2.56))
		local frei = rampe(t, SCHNITT - 0.05, SCHNITT - 0.01) * (1 - weich(rampe(t, 11.9, 12.2)))
		local tiefe = if t > 11 then mix(3.3, 0.3, weich(rampe(t, 12.15, KLICK - 0.1))) * (1 - rampe(t, KLICK - 0.04, KLICK)) else raus1 + 1.6 * rampe(t, SCHNITT - 0.09, SCHNITT - 0.04)
		local klein = (huelle * C(0, 0, tiefe * PS)):Lerp(inHand, frei)
		kleinesKatana(klein, huelle, PS, 0, 0, weich(rampe(t, 6.9, 8.6)) * (1 - rampe(t, 9.6, 10.6)), if tiefe + frei > 0.02 then 1 else 0)
		for _, p in paare do
			p[2].CFrame = gespiegelt(p[1].CFrame, wasser)
		end
		for _, p in gegnerBild do
			p[2].Transparency = if versteckt or not p[1].Parent then 1 else p[1].Transparency
			p[2].CFrame = gespiegelt(p[1].CFrame, wasser)
		end

		-- Licht am Griff, Klick mit dem Daumen, Klick der Scheide
		local tsuba = klein.Position
		local d1, d2 = rampe(t, 2.5, 2.9), rampe(t, KLICK - 0.02, KLICK + 0.18)
		local d = if t < 6 then d1 else d2
		local dAn = d > 0 and d < 1
		klickFunkel(tsuba, (if t < 6 then 2.4 else 6) * math.sin(math.pi * d) + 0.1, if dAn then 0 else 1, 50 * d)
		klickSchein(tsuba, (if t < 6 then 2.2 else 8) * raus(d) + 0.1, if dAn then 0.55 + 0.45 * d else 1, 0)
		local kraft = weich(rampe(t, 1.5, 3)) * 0.5 + 0.5 * weich(rampe(t, 6.8, 8.6))
		griffSchein(tsuba, 2.4 * kraft + 0.3 * math.sin(t * 13), if kraft > 0.05 and t < SCHNITT then 0.55 else 1, 0)
		local kf = rampe(t, 7.3, 8.05)
		klingenFunkel(klingenOrt:Lerp(basis * (RIESE + V(-1.2, 0.6, -1) * GS), 1), 40 * math.sin(math.pi * kf) + 0.1, if kf > 0 and kf < 1 then 0 else 1, 60 * kf)
		for _, f in funken do
			local a = t - f.t0
			local pos = basis * (CFrame.Angles(0, f.w + a * 2, 0) * V(f.r * (1 - a * 0.4), a * a * 7, 0))
			strich(f.f, pos, pos + V(0, 1.2 * math.max(1.15 - a, 0.1), 0), 0.16, if a > 0 and a < 1.1 then 0 else 1)
		end

		-- Zeichen auf dem Wasser ------------------------------------------------------------------
		local bk = raus(rampe(t, 2.5, 3.2)) * (1 - weich(rampe(t, SCHNITT + 0.2, 9.8)))
		bann(basis * C(0, 0.18, 0) * CFrame.Angles(0, t * 0.12, 0), 58 * bk, if bk > 0.02 then 0.35 - 0.3 * rampe(t, 7, 8.8) else 1)
		bann2(basis * C(0, 0.24, 0) * CFrame.Angles(0, -t * 0.2, 0), 25 * bk, if bk > 0.02 then 0.3 else 1)
		fussSchein(basis * C(0, 0.3, 0), (24 + 60 * rampe(t, 7, 8.8)) * bk, if bk > 0.02 then 0.45 else 1)
		local zk = raus(rampe(nachK, 0, 0.3)) * (1 - weich(rampe(nachK, 0.8, 2.2)))
		zielSchein(C(ziel + V(0, 0.36, 0)), 170 * zk, if zk > 0.02 then 0.3 else 1)
		for _, r in ringe do
			local x = rampe(t, r.t0, r.t0 + r.d)
			r.f(C(r.ort), r.g * raus(x), if x > 0 and x < 1 then 0.25 + 0.75 * x else 1)
		end

		-- Der Schnitt ----------------------------------------------------------------------------------
		local ebene = basis * C(RIESE + V(0, 1.5 * GS, -0.5 * GS)) * grad(0, 0, NEIGUNG)
		local flug = rampe(t, SCHNITT + 0.015, SCHNITT + 0.4)
		for _, b in boegen do
			local kurz = rampe(t, SCHNITT - 0.02, SCHNITT + 0.02) * (1 - rampe(t, SCHNITT + 0.06, SCHNITT + 0.16))
			b.nach(ebene * grad(0, 12, 0), V(8.2 * b.g, 5 * b.h, 8.2 * b.g) * GS, if kurz > 0.02 then 1 - 0.95 * kurz else 1)
			b.f(ebene * C(0, 0, -300 * flug), V(80 + 260 * flug, 40 * b.h, 80 + 120 * flug) * b.g, if flug > 0 and flug < 1 then 0.05 + 0.95 * rein(flug) else 1)
		end
		local spur = raus(rampe(t, SCHNITT + 0.01, SCHNITT + 0.3))
		local dick = 1 - weich(rampe(t, 10.4, 11.5))
		local anfang = basis * V(0, 0.4, -5)
		strich(wasserlinie, anfang, basis * V(0, 0.4, -5 - 370 * math.max(spur, 0.01)), 3.4 * dick + 0.05, if spur > 0.01 and dick > 0.03 then 0.25 else 1)
		strich(wasserkern, anfang, basis * V(0, 0.5, -5 - 370 * math.max(spur, 0.01)), 1.2 * dick + 0.05, if spur > 0.01 and dick > 0.03 then 0 else 1)
		for _, w in wogen do
			local hin = raus(rampe(t, w.t0, w.t0 + 0.4))
			local ab = weich(rampe(t, w.t1, w.t2))
			local hoehe = hin * (1 - ab)
			w.f(basis * w.lage * C(0, -0.5 * w.g * (1 - hoehe), -mix(w.r0, w.r1, raus(rampe(t, w.t0, w.t2)))), V(1.1, math.max(hoehe, 0.02), 1) * w.g, if hoehe > 0.02 then 0 else 1)
		end
		for _, g in gischt do
			local x = rampe(t, g.t0, g.t0 + g.d)
			local h = g.h * math.sin(math.pi * math.min(x * 0.9 + 0.08, 1)) ^ 0.7
			local p = basis * g.o
			g.f(V(p.X, basis.Y + h * 0.5 - 0.3, p.Z), g.b * (0.6 + 0.6 * x), if x > 0 and x < 1 then 0.08 + 0.92 * rein(x) else 1, 0, h + 0.1)
		end
		for _, o in opfer do
			if t >= SCHNITT and not o.ort and o.teil.Parent and (o.teil.Position - ziel).Magnitude < CFG.RADIUS then
				o.ort = o.teil.Position
			end
			local x = rampe(t, 11.05, 11.2)
			local g = x * (1 - rampe(nachK, 0, 0.1)) * (0.7 + 0.3 * math.sin(t * 30))
			local ort = o.ort or ziel
			local r = basis:VectorToWorldSpace(V(2.6, 2.6 * math.tan(rad), 0)) * x
			local vor = basis:VectorToWorldSpace(V(0, 0.3, -0.75))
			strich(o.a, ort + vor - r, ort + vor + r, 0.34 * g + 0.05, if o.ort and g > 0.05 then 0.2 else 1)
			strich(o.b, ort + vor * 1.2 - r, ort + vor * 1.2 + r, 0.12 * g + 0.05, if o.ort and g > 0.05 then 0 else 1)
		end

		-- Der Klick: unzählige Schnitte, dann bricht alles auf ---------------------------------------------
		for _, s in schnitte do
			local a = t - s.t0
			local x = raus(rampe(a, 0, 0.05))
			local w = 1 - rampe(a, 0.07, 0.24)
			local m = basis * s.o
			local r = basis:VectorToWorldSpace(s.d) * (s.l * 0.5)
			strich(s.f, m - r, m - r + r * (2 * math.max(x, 0.02)), s.g * w + 0.05, if a > 0 and w > 0.03 then 0 else 1)
		end
		for i, l in lichtSaeule do
			local x = raus(rampe(nachK, 0.18, 0.4)) * (1 - weich(rampe(nachK, 0.7, 1.4)))
			local w = i / 9 * 2 * math.pi
			local fuss = ziel + V(math.cos(w) * 6, 0, math.sin(w) * 6)
			strich(l, fuss, fuss + V(math.cos(w) * 30, 120, math.sin(w) * 30) * math.max(x, 0.02), 3 * x, if x > 0.02 then 0 else 1)
		end
		for i, w in wellen do
			local x = rampe(t, w.t0, w.t0 + w.d)
			w.f(C(w.ort), w.g * raus(x), if x > 0 and x < 1 then x * x else 1)
		end
		local bOrt, bT, bG = basis * (RIESE + V(0.2, 1.4, -2.6) * GS), SCHNITT, 62
		if nachK > -0.5 then
			bOrt, bT, bG = ziel + V(0, 9, 0), KLICK + 0.16, 190
		end
		local bx = rampe(t, bT, bT + (if nachK > -0.5 then 0.4 else 0.16))
		local bAn = bx > 0 and bx < 1
		blitz(bOrt, bG * (1 - bx), if bAn then 0 else 1, 15)
		blitzStrahl(bOrt, bG * 1.2 * raus(bx), if bAn then bx else 1, t * 20)
		blitzSchein(bOrt, bG * 0.8 * raus(bx), if bAn then 0.25 + 0.75 * bx else 1, 0)
		for _, r in staub do
			local a = (t - r.t0) / r.d
			if a <= 0 or a >= 1 then
				r.f(ziel, 0, 1, 0)
			else
				local pos = r.o + r.v * (raus(a) * r.d * 0.7)
				local gr = r.g * (0.45 + 0.75 * raus(a))
				r.f(V(pos.X, math.max(pos.Y, basis.Y + gr * 0.36), pos.Z), gr, math.max(0.2 + 0.8 * rampe(a, 0.2, 0.95), 1 - a * 12), r.r + r.w * a)
			end
		end

		-- Blüten -----------------------------------------------------------------------------------------
		local wind = 1.6 * t + 7 * weich(rampe(t, 6.6, 8.9)) + 34 * raus(rampe(nachS, 0, 1.4)) + 26 * raus(rampe(nachK, 0, 1.8))
		local halt = if t > SCHNITT + 0.28 and t < 10.0 then 0.25 else 1
		for i, b in blaetter do
			local p = b.ort + b.v * (t * 1.4) + V(math.sin(t * 1.7 + b.p) * 1.4, 0, -wind)
			p = V(p.X % 90 - 45, p.Y % 46 + 0.4, p.Z % 130 - 100)
			b.f(C(basis * p) * CFrame.Angles(t * 2.1 * halt + b.p, t * 1.3 + b.p * 2, math.sin(t * 2 + b.p)), eins(b.g), if (basis * p - cam.CFrame.Position).Magnitude > 8 then 0 else 1)
		end
		for _, s in sog do
			local x = rampe(t, s.t0, s.t0 + 1.0)
			local ziehen = 1 - rein(x)
			local w = s.w + 5.5 * x * x + t * 0.8
			local mitte = RIESE + V(-1.2, 0.8, -1) * GS
			local p = mitte + V(math.cos(w) * s.r * ziehen, s.h * ziehen, math.sin(w) * s.r * ziehen)
			s.f(C(basis * p) * CFrame.Angles(t * 6 + s.w, t * 5, s.w), eins(s.g * math.min(x * 6, 1) * (0.35 + 0.65 * ziehen) + 0.05), if x > 0 and x < 1 and p.Y > 0.5 then 0 else 1)
		end
		for _, s in sturm do
			local a = t - s.t0
			local x = raus(rampe(a, 0, 2.4))
			local p = s.o + s.v * (x * 1.9) + V(math.sin(a * 2.2 + s.p) * 3, -1.6 * a * a, math.cos(a * 1.8 + s.p) * 3)
			s.f(C(basis * p) * CFrame.Angles(a * s.dreh + s.p, a * 3, s.p), eins(s.g * math.min(a * 8, 1) + 0.05), if a > 0 and p.Y > 0.3 and (basis * p - cam.CFrame.Position).Magnitude > 24 then 0 else 1)
		end

		if eigene and cc then
			Lighting.ColorShift_Top = RGB(46, 14, 34)
			Lighting.Brightness = 1.9
			Lighting.Ambient = RGB(92, 78, 132)
			Lighting.OutdoorAmbient = RGB(118, 100, 164)
			local hell, kontrast, satt = -0.015, 0.24, 0.16
			local ton = Color3.new(1, 1, 1)
			for _, b in { { 2.5, 0.10, 12 }, { 5.5, 0.16, 7 }, { 10.05, 0.10, 5 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			if nachS >= 0 and nachS < 0.022 then
				hell, kontrast, satt = 0.85, 0, -1
			elseif nachS >= 0.022 and nachS < 0.09 then -- Holzschnitt: nur Schwarz und Rot
				hell, kontrast, satt, ton = 0.08, 3.4, -1, RGB(255, 46, 62)
			elseif nachS >= 0.09 and nachS < 1 then
				hell += 0.22 * math.exp(-(nachS - 0.09) * 10)
			end
			local k = nachK - 0.16 -- erst die vielen Schnitte, dann der Knall
			if nachK >= 0 and k < 0 then
				hell, kontrast, satt, ton = 0.02, 1.5, -0.9, RGB(255, 170, 190)
			elseif k >= 0 and k < 0.035 then
				hell, kontrast, satt = 0.85, 0, -1
			elseif k >= 0.035 then
				hell += 0.3 * math.exp(-(k - 0.035) * 7)
			end
			local still = rampe(t, SCHNITT + 0.28, 9.4) * (1 - rampe(t, 9.95, 10.1)) -- Stille, bevor der Mond auseinandergleitet
			satt -= 0.55 * still
			hell -= 0.05 * still
			local still2 = rampe(t, 12.2, 12.8) * (if nachK < 0 then 1 else 0)
			satt -= 0.35 * still2
			cc.Brightness = hell
			cc.Contrast = kontrast
			cc.Saturation = satt
			cc.TintColor = ton
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			local bh = (if hochkant then 0 else 0.08) * weich(rampe(t, 0, 0.5)) * (1 - weich(rampe(t, DAUER - 0.6, DAUER - 0.1)))
			if oben and unten then
				oben.Size = UDim2.fromScale(1, bh)
				unten.Size = UDim2.fromScale(1, bh)
			end
		end
	end

	-- Ablauf und sauberes Aufräumen
	local start = os.clock()
	local name = "Mondschnitter" .. tostring(start)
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
		verstecke(false)
		for _, p in karte do
			p.LocalTransparencyModifier = 0
		end
		if eigene then
			Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top = tagHell, tagAmbient, tagAussen, tagTon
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
			warn("Mondschnitter:", fehler)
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
		warn("Mondschnitter konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (Y) und Knopf auf dem Handy
ContextActionService:BindAction("Mondschnitter", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE, Enum.KeyCode.ButtonR1)
ContextActionService:SetTitle("Mondschnitter", "Schnitt")
