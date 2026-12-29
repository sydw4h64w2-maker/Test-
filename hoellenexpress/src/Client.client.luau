--!strict
-- Hoellenexpress (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(34, 10, 22) -- Kontur
local GLUTROT = RGB(255, 170, 90) -- Kontur, wenn etwas glüht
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
	lok_eisen = 0.16, lok_rot = 0.16, lok_schaedel = 0.14, rad = 0.10, kuppelstange = 0.07, tender = 0.15, dynamit = 0.08, laufwerk = 0.08, wagen = 0.15, wagendach = 0.15, signal = 0.08, signal_scheibe = 0.08, patrone = 0.03,
	lassorolle = 0.02, revolver = 0.028, revolver_griff = 0.025, fahne = 0.03, hut = 0.035, halstuch = 0.02, plakatwand = 0.08, plakat = 0.05, brett = 0.03, tnt = 0.04,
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
			p.Reflectance = if textur == "eisen_t" then 0.12 elseif textur == "gold_t" then 0.16 else 0 -- Metall spiegelt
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
local PFEIFT, SCOOP, SPRUNG, REIT = 2.42, 3.85, 4.42, 4.98 -- Schienen schießen heran, der Zug packt die Gegner, du springst auf
local FRONT, QUER, STEHT, SCHUSS, SCHLAG = 5.60, 7.00, 8.35, 8.95, 9.30 -- Fahrt durch den Himmel, Revolver, Schuss, Treffer auf die Weiche
local MANN, HELD, ZIEHT, UMFALL, SCHLUSS = 12.00, 13.05, 14.12, 14.95, 15.95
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
local WARTEN = pose({ root = { 0, 10, 0 }, ra = { 14, 0, 28 }, la = { -4, 0, -24 }, rb = { 4, 0, 12 }, lb = { -6, 0, -12 }, kopf = { 14, -8, 0 }, pin = { 0, 0, -14 } })
local SCHWINGEN = pose({ root = { 4, 14, 0 }, ra = { 168, 0, 14 }, la = { 16, 0, -44 }, rb = { 12, 0, 16 }, lb = { -14, 0, -16 }, kopf = { 4, -12, 0 }, pin = { 0, 0, 0 } })
local ZERREN = pose({ root = { 24, 0, 0 }, ra = { 96, 0, -14 }, la = { 88, 0, 16 }, rb = { 36, 0, 14 }, lb = { 4, 0, -14 }, kopf = { -14, 0, 0 }, tief = { 0.3 }, pin = { -90, 0, 0 } })
local DREHEN = pose({ root = { 0, 0, 0 }, ra = { 116, 0, 22 }, la = { 12, 0, -40 }, rb = { 16, 0, 18 }, lb = { -14, 0, -18 }, kopf = { 0, -14, 0 }, pin = { -30, 0, 0 } })
local ZIELEN = pose({ root = { 0, 0, 0 }, ra = { 90, 0, 2 }, la = { -14, 0, -26 }, rb = { 22, 0, 16 }, lb = { -20, 0, -16 }, kopf = { 0, 0, 0 }, pin = { -90, 0, 0 } })
local RUECK = pose({ root = { 8, 0, 0 }, ra = { 124, 0, 6 }, la = { -20, 0, -34 }, rb = { 22, 0, 16 }, lb = { -20, 0, -16 }, kopf = { 6, 0, 0 }, pin = { -52, 0, 0 } })
local KUEHL = pose({ root = { -2, 176, 0 }, ra = { 8, 0, 20 }, la = { 148, 0, 26 }, rb = { 6, 0, 12 }, lb = { -8, 0, -12 }, kopf = { -16, 6, 0 }, pin = { 176, 0, 14 } })
local DUELL = pose({ root = { -4, 0, 0 }, ra = { 4, 0, 40 }, la = { 4, 0, -40 }, rb = { 4, 0, 22 }, lb = { -4, 0, -22 }, kopf = { 6, 0, 0 }, pin = { 180, 0, 0 } })
local FRAGEND = pose({ root = { 4, 0, 0 }, ra = { 84, 0, -6 }, la = { 20, 0, -60 }, rb = { 6, 0, 12 }, lb = { -6, 0, -12 }, kopf = { -20, -6, 0 }, pin = { -96, 0, 0 } })
local AUSHOLEN = pose({ root = { 10, -30, 0 }, ra = { 168, 0, 30 }, la = { 60, 0, -60 }, rb = { 20, 0, 14 }, lb = { -20, 0, -14 }, kopf = { 8, 26, 0 }, pin = { 24, 0, 0 } })
local SENKEN = pose({ root = { -26, 26, 0 }, ra = { 46, 0, -10 }, la = { -40, 0, -40 }, rb = { 44, 0, 14 }, lb = { -30, 0, -14 }, kopf = { 20, -20, 0 }, tief = { 0.7 }, pin = { -84, 0, 0 } })
local STAUNEN = pose({ root = { 12, 0, 0 }, ra = { 30, 0, 40 }, la = { 20, 0, -40 }, rb = { 8, 0, 14 }, lb = { -8, 0, -14 }, kopf = { 34, 0, 0 }, pin = { -40, 0, -20 } })
local SPRINGEN = pose({ root = { -20, 0, 0 }, ra = { 150, 0, 20 }, la = { 120, 0, -30 }, rb = { 70, 0, 8 }, lb = { -40, 0, -8 }, kopf = { 18, 0, 0 }, pin = { 10, 0, 0 } })
local REITEN = pose({ root = { -10, -52, 0 }, ra = { 160, 0, 30 }, la = { 120, 0, -60 }, rb = { 26, 0, 40 }, lb = { -6, 0, -36 }, kopf = { 4, 46, 0 }, tief = { 0.4 }, pin = { 0, 0, -20 } })
local GEDREHT = pose({ root = { 0, 180, 0 }, ra = { 20, 0, 30 }, la = { 20, 0, -30 }, rb = { 6, 0, 12 }, lb = { -6, 0, -12 }, kopf = { -4, 0, 0 }, pin = { -20, 0, 30 } })
local JUBEL = pose({ root = { 6, 180, 0 }, ra = { 160, 0, 34 }, la = { 14, 0, -56 }, rb = { 10, 0, 16 }, lb = { -10, 0, -16 }, kopf = { 8, 0, 0 }, pin = { 0, 0, 16 } })
local POSEN: { { any } } = {
	{ 0, WARTEN }, { 1.18, WARTEN }, { 1.36, SCHWINGEN }, { GRIFF - 0.2, SCHWINGEN }, { GRIFF - 0.08, AUSHOLEN }, { GRIFF + 0.04, SENKEN }, { GRIFF + 0.22, SENKEN }, { GRIFF + 0.42, ZERREN }, { SCOOP - 0.1, ZERREN }, { SCOOP + 0.12, STAUNEN }, { SPRUNG - 0.06, STAUNEN }, { SPRUNG + 0.04, SPRINGEN }, { REIT - 0.06, SPRINGEN },
	{ REIT + 0.1, REITEN }, { STEHT, REITEN }, { STEHT + 0.14, DREHEN }, { SCHUSS - 0.2, DREHEN }, { SCHUSS - 0.1, ZIELEN }, { SCHUSS, ZIELEN }, { SCHUSS + 0.05, RUECK }, { SCHLAG + 0.2, RUECK }, { SCHLAG + 0.32, SPRINGEN }, { ZU - 0.2, SPRINGEN }, { ZU - 0.06, KUEHL }, { HELD - 0.1, KUEHL }, { HELD - 0.02, DUELL },
	{ ZIEHT - 0.02, DUELL }, { ZIEHT + 0.06, ZIELEN }, { ZIEHT + 0.42, ZIELEN }, { ZIEHT + 0.58, FRAGEND }, { SCHLUSS - 0.02, FRAGEND }, { SCHLUSS + 0.16, GEDREHT }, { SCHLUSS + 0.34, GEDREHT }, { SCHLUSS + 0.56, JUBEL }, { 99, JUBEL },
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
	{ 0, 1.14, V(-9, 25, 62), V(2.6, 3.4, 14), V(4, 18, -150), V(0, 7, -60), 72, 62, { 1.0, 0.8 } },
	{ 1.14, GRIFF - 0.04, V(5.6, 1.2, -9.6), V(4.2, 1.7, -8.4), V(-0.4, 5.6, 0), V(-0.2, 5.8, 0), 70, 66, { 1.25, 0.8 } },
	{ GRIFF - 0.04, PFEIFT, V(7, 5.5, 13), V(3.5, 7, 11), V(0, 3, -22), V(0, 2.4, -60), 72, 62, { 1.1, 0.7 } },
	{ PFEIFT, 3.10, V(-9.5, 1.6, -45), V(-8.4, 2.6, -46), V(1, 5, -70), V(0, 9, -140), 80, 66, { 1.0, 0.8 } }, -- Schienen aus der Sonne
	{ 3.10, SCOOP + 0.04, V(15, 3.4, -36), V(17, 4.4, -38), V(0, 9, -170), V(-2, 8, -84), 42, 72, { 1.1, 0.9 } },
	{ SCOOP + 0.04, SPRUNG + 0.05, V(12, 2.2, 12), V(13, 2, 18), V(0, 10, -44), V(1, 34, 6), 84, 88, { 1.0, 0.9 } }, -- über den Kopf hinweg
	{ SPRUNG + 0.05, FRONT, V(52, 6, 34), V(44, 18, 52), V(0, 9, 0), V(0, 9, 0), 72, 66, { 1.1, 0.9 } }, -- nebenher
	{ FRONT, QUER, V(17, 5, -44), V(-15, 15, -40), V(0, 11, 0), V(0, 11, 0), 64, 70, { 1.25, 0.9 } }, -- vor der Lok, fährt mit
	{ QUER, STEHT, V(16, 132, 60), V(4, 138, 50), V(40, 182, -172), V(-76, 188, -190), 58, 54, { 0.95, 0.9 } }, -- vor der Riesensonne
	{ STEHT, SCHUSS - 0.02, V(7.6, 23.4, 4.0), V(6.2, 24.4, 4.6), V(-0.4, 23.4, 11.6), V(0, 23.6, 11.6), 62, 56, { 1.35, 0.9 } }, -- auf dem Führerhaus, fährt mit
	{ SCHUSS - 0.02, SCHLAG, V(-6, 2.2, 3.2), V(-7.5, 3, 5.4), V(6, 0, 0), V(8, 0, 0), 66, 74, { 1.0, 1.0 }, { V(-6.6, 4.2, -0.4), V(12, -2.4, 3.6) } }, -- der Kugel hinterher
	{ SCHLAG, 9.75, V(34, 200, -24), V(40, 178, -26), V(-46, 206, -60), V(-2, 172, -62), 70, 78, { 1.0, 0.9 } },
	{ 9.75, ZU - 0.02, V(19, 2.6, -36), V(21, 3, -33), V(0, 118, -64), V(0, 26, -62), 84, 88, { 1.0, 0.9 } }, -- im Sturzflug auf uns zu
	{ ZU - 0.02, MANN - 0.04, V(-4.4, 3.0, 5.6), V(-6.2, 4.2, 12), V(1, 7, -16), V(1, 12, -30), 72, 66, { 1.05, 0.8 } }, -- nicht umdrehen
	{ MANN - 0.04, HELD - 0.04, V(-13, 7.2, -18), V(9, 7.6, -16), V(-11, 8.4, -40), V(5, 8.6, -40), 62, 60, { 1.6, 1 } },
	{ HELD - 0.04, 13.52, V(21, 3.6, -17), V(18.5, 3.2, -17), V(0, 3.4, -16.5), V(0, 3.2, -16.5), 56, 52, { 1.0, 1 }, { V(3.6, 4.6, 3.4), V(-0.6, 3.6, -22) } }, -- Duell
	{ 13.52, 13.82, V(0.5, 4.5, -11.2), V(0.3, 4.6, -10.4), V(0, 4.75, -6), V(0, 4.75, -6), 30, 28, { 1.1, 1 } },
	{ 13.82, ZIEHT - 0.02, V(-0.6, 2.5, -20.4), V(-0.4, 2.6, -21.2), V(0, 2.55, -26), V(0, 2.55, -26), 36, 34, { 1.1, 1 } },
	{ ZIEHT - 0.02, UMFALL - 0.05, V(8.6, 5.0, -11.4), V(7.4, 4.8, -10.8), V(0, 4.0, -10.2), V(0, 4.0, -10.4), 62, 58, { 1.6, 1 } },
	{ UMFALL - 0.05, SCHLUSS - 0.04, V(7.5, 3.4, -16.5), V(6.6, 2.4, -17.6), V(0, 2.4, -26), V(0, 1.8, -26.6), 48, 44, { 1.3, 1 } },
	{ SCHLUSS - 0.04, 99, V(-2.8, 3.4, 5.0), V(-17, 11, 42), V(0, 5.2, -5), V(3, 19, -44), 60, 72, { 1.0, 0.7 } },
}
local STOESSE = { { GRIFF, 1.4, 5 }, { SCOOP, 4.4, 3 }, { SPRUNG, 1.4, 4 }, { SCHUSS, 1.6, 6 }, { SCHLAG, 2.6, 4 }, { ZU, 7.0, 2.0 }, { MANN, 0.8, 6 }, { UMFALL + 0.24, 0.8, 6 } }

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
	local w = 0.35 * (rampe(t, 3.1, SCOOP) * (if t < SPRUNG then 1 else 0) + rampe(t, SCHLAG + 0.1, ZU) * (if t < ZU then 1 else 0))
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
	{ 1.24, WUSCH_TON, 1.3, 0.8 }, { GRIFF, WUSCH_TON, 1.5, 1.2 }, { GRIFF + 0.4, KLICK_TON, 0.6, 1.2 }, { PFEIFT, WUSCH_TON, 0.6, 1.4 }, { SCOOP, KNALL_TON, 0.8, 1.6 }, { SPRUNG, WUSCH_TON, 0.9, 1.2 }, { FRONT, WUSCH_TON, 0.5, 1.2 }, { STEHT + 0.1, KLICK_TON, 1.4, 1.0 },
	{ SCHUSS, KNALL_TON, 2.0, 1.4 }, { SCHLAG, KLICK_TON, 0.8, 2 }, { SCHLAG, KNALL_TON, 1.6, 1.0 }, { 9.75, WUSCH_TON, 0.45, 2 }, { ZU, KNALL_TON, 0.35, 2 }, { ZU + 0.2, KNALL_TON, 0.6, 1.6 }, { MANN, KLICK_TON, 0.7, 1.4 }, { MANN + 0.3, KLICK_TON, 0.8, 1.4 },
	{ ZIEHT, KLICK_TON, 1.2, 1.2 }, { ZIEHT + 0.12, WUSCH_TON, 2.0, 0.8 }, { UMFALL + 0.24, KNALL_TON, 2.4, 0.5 }, { SCHLUSS, WUSCH_TON, 0.8, 1.2 },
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
	meine.Name = "HoellenexpressEffekte"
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
	-- Die Westernstadt
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local himmel: Form? = nil
	local sonne: Form? = nil
	local sonnenglut: Sprite? = nil
	local staubkorn: { { f: Sprite, x: number, y: number, z: number, g: number, p: number } } = {}
	local function dazu(f: Form, cf: CFrame, s: Vector3?)
		table.insert(statisch, { f = f, cf = cf, s = s })
	end
	local function haus(name: string, x: number, z: number, holz: string, schild: string?, hoch: number)
		local cf = C(x, 0, z) * grad(0, if x > 0 then 180 else 0, 0)
		dazu(form(name, holz, nil, true), cf)
		dazu(form(name .. "_rahmen", "rahmen_t", nil, true), cf)
		dazu(form(name .. "_licht", nil, RGB(255, 190, 90), true), cf)
		if schild then
			dazu(form("schild_" .. schild, "schild_" .. schild .. "_t", nil, true), cf * C(0.75, hoch, 0), eins(1.15))
		end
	end
	if mitBuehne then
		himmel = form("himmel", "himmel_t", nil, true)
		sonnenglut = sprite("schein", RGB(255, 120, 50), 0.7)
		sonne = form("sonne", "sonne_t", nil, true)
		dazu(form("land", "sand_t", nil, true), C(0, 0, -40))
		haus("saloon", -31, 14, "holz_t", "saloon", 19)
		dazu(form("saloontuer", "holz3_t", nil, true), C(-31, 0, 14))
		haus("bank", -31, -9, "holz2_t", "bank", 16.6)
		haus("laden", -31, -29, "holz3_t", nil, 0)
		haus("saloon", -31, -52, "holz4_t", nil, 0)
		haus("laden", -31, -76, "holz2_t", nil, 0)
		haus("laden", 31, 16, "holz2_t", nil, 0)
		haus("bank", 31, -5, "holz4_t", "sheriff", 16.6)
		haus("saloon", 31, -29, "holz3_t", nil, 0)
		haus("laden", 31, -53, "holz_t", nil, 0)
		haus("bank", 31, -74, "holz2_t", nil, 0)
		dazu(form("kirche", "holz4_t", nil, true), C(48, 0, -122) * grad(0, -20, 0), eins(1.25))
		dazu(form("wasserturm", "holz_t", nil, true), C(-46, 0, -108))
		dazu(form("wasserturm_dach", "eisen_t", nil, true), C(-46, 0, -108))
		for i, p in { { -230, -430, 1, 1.5 }, { 270, -520, 3, 1.5 }, { -520, -640, 3, 1.9 }, { 500, -330, 1, 1.4 }, { -400, -120, 2, 1.3 }, { 400, 90, 3, 1.2 }, { -300, 300, 1, 1.2 }, { 260, 400, 2, 1.3 }, { 170, -760, 2, 1.6 }, { -330, -900, 1, 1.9 }, { 620, -760, 1, 1.8 }, { 40, 520, 3, 1.4 }, { 210, -250, 2, 0.7 } } do
			dazu(form("berg" .. tostring(p[3]), "fels_t", nil, true), C(p[1], -3, p[2]) * grad(0, 50 * i, 0), eins(p[4]))
		end
		for i = 1, 26 do
			local a = i * 2.39996
			local r = 74 + 13 * (i % 11)
			local x, z = math.sin(a) * r, -40 + math.cos(a) * r
			if math.abs(x) > 40 or z > 60 then
				dazu(form("kaktus", "kaktus_t", nil, true), C(x, 0, z) * grad(0, 60 * i, 0), eins(0.9 + 0.35 * (i % 3)))
			end
		end
		for i, p in { { -21, 3 }, { -21.5, 25 }, { 21.5, 8 }, { 21.5, -24.5 }, { -21, -40 }, { 21.5, -42 }, { 19.5, 5.5 } } do
			dazu(form("fass", "holz_t", nil, true), C(p[1], 0, p[2]) * grad(0, 40 * i, 0))
			dazu(form("fassreif", "eisen_t", nil, true), C(p[1], 0, p[2]) * grad(0, 40 * i, 0))
		end
		for i = 1, 60 do
			staubkorn[i] = { f = sprite("schein", if i % 3 == 0 then RGB(255, 214, 140) else RGB(255, 150, 70), 1.0), x = zufall(0, 90), y = zufall(0, 50), z = zufall(0, 90), g = zufall(0.2, 0.45), p = zufall(0, 6) }
		end
	end

	-- Geisterschienen
	local GLEISE = 58
	local gleise = {}
	for i = 1, GLEISE do
		gleise[i] = { form("schwellen", "schwelle_t", nil, true), form("schienen", nil, RGB(255, 110, 30), true) }
	end
	-- Der Höllenexpress
	local lok = { form("lok_eisen", "eisen_t"), form("lok_rot", "lokrot_t"), form("lok_gold", "gold_t", nil, true), form("lok_schaedel", "knochen_t") }
	local lokglut = form("lok_glut", nil, RGB(255, 140, 30), true)
	local raeder, stangen = {}, { form("kuppelstange", "gold_t"), form("kuppelstange", "gold_t") }
	for i = 1, 6 do
		raeder[i] = form("rad", "rad_t")
	end
	local tender = { form("tender", "holz3_t"), form("dynamit", "tnt_t"), form("laufwerk", "eisen_t") }
	local waggons = {}
	for i = 1, 3 do
		waggons[i] = { form("wagen", if i % 2 == 0 then "holz2_t" else "lokrot_t"), form("wagendach", "eisen_t"), form("wagenlicht", nil, RGB(255, 190, 90), true), form("laufwerk", "eisen_t") }
	end
	local lampe, augen = sprite("schein", RGB(255, 176, 70), 1.2), { sprite("schein", RGB(255, 80, 20), 1.1), sprite("schein", RGB(255, 80, 20), 1.1) }
	local strahl = sprite("strahlen", RGB(255, 214, 140), 1.2)
	local rauch, flammen = {}, {}
	for i = 1, 34 do
		rauch[i] = sprite("qualm" .. tostring(i % 2 + 1), RGB(255, 255, 255), 0.72)
	end
	for i = 1, 30 do
		flammen[i] = sprite("feuer" .. tostring(i % 2 + 1), RGB(255, 255, 255), 1.0)
	end
	-- Weiche und Patrone
	local signal, signalgut, signalrot = form("signal", "eisen_t"), form("signal_scheibe", "signal_t"), form("signal_scheibe", "lokrot_t")
	local patrone = form("patrone", "gold_t")
	local spur = {}
	for i = 1, 16 do
		spur[i] = sprite(if i % 2 == 0 then "schein" else "ring", RGB(255, 196, 110), 1.0)
	end

	-- Lasso, Revolver, Hut
	local rolle, wurfring, seile, fesseln = form("lassorolle", "seil_t"), form("seilring", nil, RGB(255, 170, 60), true), {}, {}
	for i = 1, 2 do
		seile[i] = form("seil", nil, RGB(255, 170, 60), true)
	end
	for i = 1, 3 do
		fesseln[i] = form("seilring", nil, RGB(255, 170, 60), true)
	end
	local revolver = { form("revolver", "eisen_t"), form("revolver_gold", "gold_t", nil, true), form("revolver_griff", "holz_t") }
	local fahne, fahnenstab = form("fahne", "fahne_t"), form("seil", "holz_t", nil, true)
	local muendung = { sprite("strahlen", RGB(255, 220, 130), 1.3), sprite("schein", RGB(255, 150, 50), 1.1) }
	local tracht = { form("hut", "leder_t"), form("hutband", "gold_t", nil, true), form("halstuch", "tuch_t") }

	-- Plakatwand, Steppenläufer, Dollar
	local wand = form("plakatwand", "holz_t")
	local plakate, stempel = {}, {}
	for i = 1, 5 do
		plakate[i] = form("plakat", "plakat" .. tostring(i) .. "_t")
		stempel[i] = karte("stempel", RGB(230, 20, 20), 1.0)
	end
	local busch, buschweiss, buschauge = form("busch", "busch_t", nil, true), form("busch_weiss", nil, RGB(176, 170, 156), true), form("busch_auge", nil, RGB(40, 12, 10), true)
	local buschhut = { form("hut", "schwelle_t"), form("hutband", "gold_t", nil, true) }
	local geld = {}
	for i = 1, 46 do
		geld[i] = { f = form("schein_geld", "geld_t", nil, true), a = i * 2.39996, v = zufall(0.15, 1.1), h = zufall(0.5, 1.2), d = zufall(150, 420), p = zufall(0, 6) }
	end

	-- Funken, Bretter, Feuerball, Qualmpilz
	local kraenze: { Form } = {}
	for i = 1, 4 do
		kraenze[i] = form("funkenkranz", nil, if i % 2 == 0 then RGB(255, 226, 150) else RGB(255, 130, 40), true)
	end
	local funken = {}
	for i = 1, 90 do
		funken[i] = { f = form("funke", nil, if i % 3 == 0 then RGB(255, 236, 170) else RGB(255, 140, 40), true), a = i * 2.39996, v = zufall(0.35, 1.15), h = zufall(0.4, 1.3), d = zufall(0.8, 1.25), s = zufall(0.8, 1.6) }
	end
	local brocken = {}
	for i = 1, 40 do
		brocken[i] = { f = if i % 5 == 0 then form("rad", "rad_t") elseif i % 5 == 1 then form("tnt", "tnt_t") else form("brett", ({ "holz_t", "holz3_t", "schwelle_t" })[i % 3 + 1]), a = i * 2.39996, v = zufall(0.4, 1.1), h = zufall(16, 52), d = zufall(200, 700), s = if i % 5 == 0 then zufall(0.8, 1.1) else zufall(1.3, 2.4) }
	end
	local ballen = {}
	for i = 1, 26 do
		ballen[i] = { f = sprite("feuer" .. tostring(i % 2 + 1), RGB(255, 255, 255), 1.0), a = i * 2.39996, v = zufall(0.1, 1), h = zufall(0, 1), g = zufall(16, 34) }
	end
	local pilz = {}
	for i = 1, 40 do
		pilz[i] = { f = sprite("qualm" .. tostring(i % 2 + 1), RGB(255, 250, 244), 0.8), a = i * 2.39996, v = zufall(0.2, 1), h = i / 40, g = zufall(16, 30) }
	end
	local staub = {}
	for i = 1, 46 do
		staub[i] = { f = sprite("dunst", if i % 3 == 0 then RGB(255, 170, 110) else RGB(240, 140, 90), 0.8), a = i * 2.39996, v = zufall(0.5, 1.2), g = zufall(14, 30) }
	end
	local ringe = {}
	for i = 1, 5 do
		ringe[i] = bodenbild("ring", if i % 2 == 0 then RGB(255, 220, 150) else RGB(255, 120, 40), 1.0)
	end
	local blitzlicht, blitzstern = sprite("schein", RGB(255, 130, 50), 1.1), sprite("strahlen", RGB(255, 226, 160), 1.3)
	local schatten = bodenbild("schein", RGB(50, 14, 20), 1)
	local buschschatten = bodenbild("schein", RGB(50, 14, 20), 1)
	local zugschatten = bodenbild("schein", RGB(50, 14, 20), 1)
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
				tag.luft.Parent = nil -- sonst wirkt der Staubdunst nicht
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
	-- Strecke: aus der Sonne durch die Stadt, im Bogen in den Himmel, senkrecht zurück
	local STUETZEN = {
		V(0, 1.3, -900), V(0, 1.3, -600), V(0, 1.3, -300), V(0, 1.3, -130), V(0, 2, -66), V(0, 22, -14), V(4, 62, 34), V(30, 112, 62), V(80, 146, 40), V(112, 160, -30), V(104, 174, -110),
		V(50, 184, -178), V(-30, 192, -196), V(-100, 198, -168), V(-130, 202, -118), V(-104, 205, -72), V(-56, 204, -62), V(-18, 190, -62), V(-2, 150, -62), V(0, 90, -62), V(0, 20, -62), V(0, -44, -62),
	}
	local TAKT = 4
	local bahnP: { Vector3 }, bahnT: { Vector3 }, bahnU: { Vector3 }, marke: { number } = {}, {}, {}, {}
	do
		local n = #STUETZEN
		local lang, naechste, vor = 0, 0, STUETZEN[1]
		for i = 1, n - 1 do
			marke[i] = lang
			local p0, p1, p2, p3 = STUETZEN[math.max(i - 1, 1)], STUETZEN[i], STUETZEN[i + 1], STUETZEN[math.min(i + 2, n)]
			for k = 1, 60 do
				local x = k / 60
				local p = (p1 * 2 + (p2 - p0) * x + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * (x * x) + (p1 * 3 - p0 - p2 * 3 + p3) * (x * x * x)) * 0.5
				local l = (p - vor).Magnitude
				while naechste <= lang + l do
					table.insert(bahnP, vor:Lerp(p, (naechste - lang) / math.max(l, 1e-4)))
					naechste += TAKT
				end
				lang += l
				vor = p
			end
		end
		marke[n] = lang
		local u = V(0, 1, 0)
		for i = 1, #bahnP do
			local a, b = bahnP[math.max(i - 1, 1)], bahnP[math.min(i + 1, #bahnP)]
			local T = (b - a).Unit
			local kurve = V(0, 0, 0)
			if i > 3 and i < #bahnP - 2 then
				kurve = ((bahnP[i + 3] - bahnP[i]).Unit - (bahnP[i] - bahnP[i - 3]).Unit) * V(1, 0, 1)
			end
			local flach = 1 - math.abs(T.Y)
			u = u + V(0, 0.22 * flach, 0) + kurve * (0.5 * flach) -- aufrichten und in die Kurve legen
			u = (u - T * u:Dot(T)).Unit
			bahnT[i], bahnU[i] = T, u
		end
	end
	local function strecke(u: number): number -- Stützpunkt (mit Bruchteil) in Studs
		local i = math.clamp(math.floor(u), 1, #marke - 1)
		return mix(marke[i], marke[i + 1], u - i)
	end
	local function gleiscf(s: number): CFrame
		local x = math.clamp(s / TAKT, 0, #bahnP - 1.001)
		local i = math.floor(x)
		local f = x - i
		local p, T, u = bahnP[i + 1]:Lerp(bahnP[i + 2], f), bahnT[i + 1]:Lerp(bahnT[i + 2], f).Unit, bahnU[i + 1]:Lerp(bahnU[i + 2], f)
		u = (u - T * u:Dot(T)).Unit
		return CFrame.fromMatrix(p, T:Cross(u), u, -T)
	end
	local FAHRT = { { 2.55, strecke(2.3) }, { SCOOP, strecke(4.80) }, { SPRUNG, strecke(6.3) }, { REIT, strecke(7.9) }, { FRONT, strecke(8.9) }, { QUER, strecke(11.3) }, { STEHT, strecke(14.0) }, { SCHUSS, strecke(15.6) }, { SCHLAG, strecke(16.5) }, { 9.75, strecke(18.2) }, { ZU, strecke(21.08) } }
	local function ort_s(t: number): number -- Lauf der Lok, ohne Ruck
		if t <= FAHRT[1][1] then
			return FAHRT[1][2]
		end
		for i = 1, #FAHRT - 1 do
			local a, b = FAHRT[i], FAHRT[i + 1]
			if t < b[1] then
				local function tempo(k: number): number
					local c, d = FAHRT[math.max(k - 1, 1)], FAHRT[math.min(k + 1, #FAHRT)]
					return (d[2] - c[2]) / (d[1] - c[1])
				end
				local h = b[1] - a[1]
				local x = (t - a[1]) / h
				local x2, x3 = x * x, x * x * x
				return (2 * x3 - 3 * x2 + 1) * a[2] + (x3 - 2 * x2 + x) * h * tempo(i) + (3 * x2 - 2 * x3) * b[2] + (x3 - x2) * h * tempo(i + 1)
			end
		end
		return FAHRT[#FAHRT][2]
	end
	local STECKT = C(1.5, 11.5, FERN) * grad(9, 0, 7) * gleiscf(strecke(21.0)).Rotation
	local function wagen(t: number, hinten: number): CFrame
		if t >= ZU then
			return STECKT * grad(0, 0, 3 * math.exp(-(t - ZU) * 4) * math.sin((t - ZU) * 40))
		end
		return gleiscf(ort_s(t) - hinten) * C(0, 0.10 * math.sin(t * 61 + hinten), 0) * grad(0, 0, 0.7 * math.sin(t * 23 + hinten))
	end
	local PLATZ = V(0, 0, -6)
	local SITZ = V(0, 18.9, 11.6) -- Dach des Führerhauses
	local function held(t: number): Vector3
		if t < SPRUNG then
			return V(0, 0, 0)
		elseif t < REIT then
			local x = rampe(t, SPRUNG, REIT)
			return V(0, 0, 0):Lerp(wagen(t, 0) * SITZ, x ^ 1.3) + V(0, 10 * 4 * x * (1 - x), 0)
		elseif t < SCHLAG + 0.22 then
			return wagen(t, 0) * SITZ
		elseif t < ZU - 0.06 then
			local x = rampe(t, SCHLAG + 0.22, ZU - 0.06)
			local a = wagen(SCHLAG + 0.22, 0) * SITZ
			return V(mix(a.X, 0, weich(x)), (a.Y + 10 * x) * (1 - x * x), mix(a.Z, PLATZ.Z, weich(x)))
		end
		return PLATZ
	end
	local function lenkung(t: number): CFrame
		if t < SPRUNG then
			return CFrame.identity
		elseif t < REIT then
			return CFrame.identity:Lerp(wagen(t, 0).Rotation, weich(rampe(t, SPRUNG, REIT)))
		elseif t < SCHLAG + 0.22 then
			return wagen(t, 0).Rotation
		elseif t < ZU - 0.06 then
			local x = rampe(t, SCHLAG + 0.22, ZU - 0.06)
			return wagen(SCHLAG + 0.22, 0).Rotation:Lerp(CFrame.identity, weich(math.min(x * 1.4, 1))) * grad(360 * weich(x), 0, 0)
		end
		return CFrame.identity
	end
	local WEICHE = gleiscf(strecke(17.6)) * C(9, 1.6, 0)
	local function kugelort(t: number): Vector3
		local a = wagen(SCHUSS, 0) * (SITZ + V(1.4, 4.4, -4))
		return a:Lerp(WEICHE * V(0, 8.4, 0), rampe(t, SCHUSS, SCHLAG))
	end
	local function buendel(t: number): CFrame -- die gefesselten Gegner
		local boden_ = C(0, 3.1, FERN) * grad(0, 0, 4 * math.sin(t * 17) * rampe(t, GRIFF + 0.4, GRIFF + 0.6))
		if t < SCOOP then
			return boden_
		end
		return boden_:Lerp(wagen(t, 0) * C(0, 5.4, -19.4) * grad(0, 0, 9 * math.sin(t * 13)), weich(rampe(t, SCOOP, SCOOP + 0.10)))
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
		if sonnenglut then
			sonnenglut(CFrame.new(camPos) * basis.Rotation * V(0, 210, -1340), 1300, 0.62, 0)
		end
		if sonne then
			sonne(CFrame.new(camPos) * basis.Rotation * C(0, 214, -1380), V(270, 270, 1), 0)
		end
		for _, q in staubkorn do
			local x = cpos.X - 45 + (q.x + t * 9 - cpos.X) % 90
			local y = cpos.Y - 25 + (q.y + 2 * math.sin(t + q.p) - cpos.Y) % 50
			local z = cpos.Z - 45 + (q.z + 3 * math.sin(t * 0.6 + q.p) - cpos.Z) % 90
			q.f(basis * V(x, y, z), q.g, if y < 0.2 or (V(x, y, z) - cpos).Magnitude < 7 then 1 else 0.3, 0)
		end
	end

	local function zeichneGleise(t: number)
		local kopf_ = ort_s(t)
		local vorn = if t < PFEIFT then -1e6 else math.max(kopf_ + mix(20, 170, rampe(t, SCOOP - 0.10, SCOOP + 0.35)), mix(strecke(2.3), strecke(5.2), raus(rampe(t, PFEIFT, 3.05))))
		vorn = math.min(vorn, strecke(21.6))
		local hinten = if t > 2.6 then kopf_ - 175 else strecke(2.2)
		local ende_ = math.floor(vorn / 12)
		local glut = Color3.new(1, 0.32, 0.06)
		for k = 0, GLEISE - 1 do
			local j = ende_ - k
			local g = gleise[(j % GLEISE) + 1]
			local s = j * 12 + 6
			local ja = t > PFEIFT and t < ZU + 0.02 and j > 0 and s > hinten
			if ja then
				local x = math.clamp((vorn - s) / 46, 0, 1)
				local weg = math.clamp((s - hinten) / 50, 0, 1)
				local cf = basis * gleiscf(s) * C(0, -9 * (1 - schwung(x)) - 14 * (1 - weg) ^ 2, 0) * grad(0, 0, 50 * (1 - x) * (if j % 2 == 0 then 1 else -1))
				g[1](cf, V(0.3 + 0.7 * x, 1, 1), 0)
				g[2](cf, V(0.3 + 0.7 * x, 1, 1), 0, nil, glut:Lerp(Color3.new(1, 0.9, 0.55), (1 - x) * 0.8 + 0.25 * math.max(0, math.sin(s * 0.06 - t * 30))))
			else
				g[1](WEG, eins(1), 1)
				g[2](WEG, eins(1), 1)
			end
		end
	end

	local function schlot(t: number): Vector3
		return wagen(t, 0) * V(0, 22, -7.6)
	end
	local function zeichneZug(t: number)
		local da = t > 2.56
		local cf = wagen(t, 0)
		local w = basis * cf
		for _, f in lok do
			f(if da then w else WEG, eins(1), if da then 0 else 1)
		end
		local puls = 0.5 + 0.5 * math.sin(t * 38)
		lokglut(if da then w else WEG, eins(1), if da then 0 else 1, nil, RGB(255, 110, 20):Lerp(RGB(255, 220, 110), puls * 0.6))
		local s = ort_s(t)
		for i, f in raeder do
			local seite = if i <= 3 then 1 else -1
			local z = ({ -2.6, 3.4, 9.4 })[(i - 1) % 3 + 1]
			f(if da then w * C(3.75 * seite, 3.25, z) * grad(-math.deg(s / 3.25), 0, 0) else WEG, eins(1), if da then 0 else 1)
		end
		for i, f in stangen do
			local seite = if i == 1 then 1 else -1
			local a = s / 3.25
			f(if da then w * C(4.85 * seite, 3.25 + 1.6 * math.sin(a), 3.4 - 1.6 * math.cos(a)) else WEG, V(1, 1, 1.08), if da then 0 else 1)
		end
		local faehrt = da and t < ZU + 0.03
		local tcf = basis * wagen(t, 27)
		for _, f in tender do
			f(if faehrt then tcf else WEG, eins(1), if faehrt then 0 else 1)
		end
		for i, q in waggons do
			local wcf = basis * wagen(t, 27 + 25 * i + 1)
			for k, f in q do
				f(if faehrt then wcf else WEG, eins(1), if faehrt then 0 else 1, nil, if k == 3 then RGB(255, 180, 80):Lerp(RGB(255, 230, 150), 0.5 + 0.5 * math.sin(t * 9 + i)) else nil)
			end
		end
		local vorn = -((cam.CFrame.Position - w.Position).Unit:Dot(w.LookVector)) -- Lampe nur von vorn
		local sicht = math.clamp(-vorn * 1.6, 0, 1)
		lampe(w * V(0, 16, -13.4), 11 + 2 * puls, if da and t < ZU then 1 - 0.85 * sicht else 1, 0)
		strahl(w * V(0, 16, -13.6), 25, if da and t < ZU then 1 - 0.45 * sicht else 1, t * 40)
		for i, f in augen do
			f(w * V(if i == 1 then 1.25 else -1.25, 10.3, -14.2), 3.4 + puls, if da then 1 - 0.8 * sicht else 1, 0)
		end
		for i, f in rauch do -- Qualm aus dem Schlot
			local leben = if t > ZU then 2.2 else 0.95
			local alter = ((t / leben + i / 34) % 1) * leben
			local te = t - alter
			local ja = te > 2.58 and not (t > ZU and te < ZU + 0.6)
			local x = alter / leben
			local p = if te > ZU then V(1 + 3 * math.sin(i * 2.4), 30 + 34 * x, FERN + 3 * math.cos(i * 2.4)) else schlot(math.max(te, 2.56)) + V(3 * math.sin(i * 2.4) * x, 13 * x ^ 0.7, 3 * math.cos(i * 2.4) * x)
			local o: Vector3 = basis * p
			local nah = math.clamp(((o - cam.CFrame.Position).Magnitude - 16) / 14, 0, 1)
			if eigene and t > STEHT and t < SCHLAG and alter < 0.30 then
				nah = 0 -- freie Sicht auf den Schützen
			end
			f(o, 5 + 17 * x ^ 0.6, if ja then 1 - nah * (0.95 - 0.95 * x ^ 2.2) else 1, 60 * i + 50 * x)
		end
		for i, f in flammen do -- Feuer an Rädern und Wagen
			local leben = 0.34
			local alter = ((t / leben + i / 30) % 1) * leben
			local te = t - alter
			local x = alter / leben
			local ja = te > 2.58 and t < ZU
			local seite = if i % 2 == 0 then 1 else -1
			local p = wagen(math.max(te, 2.56), 30 * (i % 4)) * V(4.6 * seite, 1.6 + 3 * x, 9 - 5 * (i % 3))
			f(basis * p, (3.4 + 3 * math.sin(i * 1.7) ^ 2) * (1 - 0.7 * x), if ja then 0.05 + 0.9 * x ^ 1.6 else 1, 90 * i + 160 * x)
		end
		zugschatten(basis * C(cf.X, 0.3, cf.Z), 44, if da and cf.Y < 40 and t < ZU then 0.4 + 0.6 * math.clamp(cf.Y / 40, 0, 1) else 1)
		-- Weiche
		local we = basis * WEICHE
		local steht = t > SCHUSS - 0.1 and t < ZU
		local hin = rampe(t, SCHLAG, SCHLAG + 0.4)
		signal(if steht then we * grad(0, 0, 14 * math.sin(t * 40) * math.exp(-math.max(t - SCHLAG, 0) * 6) * (if t > SCHLAG then 1 else 0)) else WEG, eins(1), if steht then 0 else 1)
		local sch = we * C(0, 8.4, 0) * grad(0, 900 * raus(hin), 0)
		signalgut(if steht and t < SCHLAG then sch else WEG, eins(1), if steht and t < SCHLAG then 0 else 1)
		signalrot(if steht and t >= SCHLAG then sch else WEG, eins(1), if steht and t >= SCHLAG then 0 else 1)
		-- Patrone
		local fliegt = t > SCHUSS and t < SCHLAG
		local p, q = kugelort(t), kugelort(t + 0.02)
		patrone(if fliegt then basis * CFrame.lookAt(p, if (q - p).Magnitude > 0.01 then q else p + V(1, 0, 0)) * grad(0, 0, t * 2400) else WEG, eins(1.0), if fliegt then 0 else 1)
		for i, f in spur do
			local x = i / 16
			local pp = kugelort(math.max(t - x * 0.10, SCHUSS))
			f(basis * pp, if i % 2 == 0 then 1.5 * (1 - 0.6 * x) else 1.0 + 3.4 * x, if fliegt and t - x * 0.10 > SCHUSS then 0.35 + 0.6 * x else 1, 0)
		end
	end

	local function seilzug(f: Form, a: Vector3, b: Vector3, d: number, ja: boolean)
		local l = (b - a).Magnitude
		f(if ja and l > 0.1 then CFrame.lookAt((a + b) / 2, b) else WEG, V(d, d, math.max(l, 0.1)), if ja and l > 0.1 then 0 else 1)
	end
	local function zeichneHeld(t: number, kopfCf: CFrame, hand: Vector3, pin: CFrame, wurzel: CFrame)
		local lk = lenkung(t)
		for _, f in tracht do
			f(kopfCf, eins(1), 0)
		end
		-- Lasso
		local amArm = t < 1.2 or (t > REIT and t < STEHT + 0.04)
		rolle(if amArm then CFrame.new(hand) * basis.Rotation * lk * C(0.1, -0.35, 0) * grad(0, 90, 0) else WEG, eins(1.15), if amArm then 0 else 1)
		local b: CFrame = basis * buendel(t)
		local ueber: Vector3 = hand + V(0, 1.9, 0)
		local xw = rampe(t, GRIFF - 0.02, GRIFF + 0.30)
		local zu_ = weich(rampe(t, GRIFF + 0.26, GRIFF + 0.46))
		local ringda = t > 1.2 and t < GRIFF + 0.46
		local mitte = ueber:Lerp(basis * V(0, 3.2, FERN), weich(xw)) + V(0, 7 * 4 * xw * (1 - xw), 0)
		local gr = mix(mix(3.3 * schwung(rampe(t, 1.2, 1.42)), 17, xw), 3.6, zu_)
		wurfring(if ringda then CFrame.new(mitte) * grad(14 * math.sin(t * 13) * (1 - xw), 0, 14 * math.cos(t * 13) * (1 - xw)) * grad(0, t * 900, 0) else WEG, V(gr, 1.0 + gr * 0.55, gr), if ringda then 0 else 1)
		local rand = mitte + V(math.sin(t * 15.7) * gr, 0, math.cos(t * 15.7) * gr) * (1 - xw) + (hand - mitte) * V(1, 0, 1) * (if xw > 0.9 then gr / math.max((hand - mitte).Magnitude, 1) else 0)
		local zieht = t >= GRIFF + 0.46 and t < REIT
		seilzug(seile[1], hand, if zieht then b.Position else rand, 0.085, (ringda or zieht) and t < REIT)
		for i, f in fesseln do
			local ja = t >= GRIFF + 0.30 + 0.05 * i and t < ZU
			f(if ja then b * C(0, 1.5 - 1.3 * i + 1.2, 0) * grad(5 * i - 10, 40 * i, 4) else WEG, V(3.5, 6, 3.3) * (1 + 0.3 * (1 - rampe(t, GRIFF + 0.30 + 0.05 * i, GRIFF + 0.42 + 0.05 * i))), if ja then 0 else 1)
		end
		seilzug(seile[2], hand, basis * (wagen(t, 0) * V(0, 18, 8)), 0.085, t >= SPRUNG and t < REIT)
		-- Revolver
		local da = t > STEHT + 0.06 and (t < HELD - 0.1 or t > ZIEHT)
		local halfter = t >= HELD - 0.1 and t <= ZIEHT
		local wirbel_ = if t < SCHUSS then -1440 * weich(rampe(t, STEHT + 0.12, SCHUSS - 0.22)) elseif t > ZU and t < HELD then 0 elseif t > SCHLUSS then -720 * weich(rampe(t, SCHLUSS + 0.1, SCHLUSS + 0.5)) else 0
		local r = CFrame.new(hand) * basis.Rotation * lk * pin * grad(wirbel_, 0, 0) * C(0, 0.55, 0.5)
		if halfter then
			r = wurzel * C(1.42, -0.95, 0.1) * grad(172, 0, 0)
		end
		for _, f in revolver do
			f(if da or halfter then r else WEG, eins(1.35), if da or halfter then 0 else 1)
		end
		local m = r * V(0, 3.1, 0)
		local k = if t >= SCHUSS then math.exp(-(t - SCHUSS) * 22) else 0
		muendung[1](m, 9 * (1 - 0.4 * k) + 2, if k > 0.05 then 1 - k else 1, 40)
		muendung[2](m, 8, if k > 0.05 then 1 - 0.9 * k else 1, 0)
		-- „PENG!“
		local x = schwung(rampe(t, ZIEHT + 0.12, ZIEHT + 0.24))
		local raus_ = t > ZIEHT + 0.12 and t < SCHLUSS - 0.02
		local richt = r.UpVector
		seilzug(fahnenstab, m, m + richt * (3.3 * x + 0.05), 0.07, raus_)
		local rx = richt
		local hoch = (V(0, 1, 0) - rx * rx.Y).Unit
		local wehen = 7 * math.sin(t * 9)
		fahne(if raus_ then CFrame.fromMatrix(m + rx * 0.35 * x - hoch * 0.92, rx, hoch, rx:Cross(hoch)) * grad(0, 0, wehen * 0.4 - 12 * (1 - rampe(t, ZIEHT + 0.2, ZIEHT + 0.5))) else WEG, V(1.12 * math.max(x, 0.02), 1.12, 1.12), if raus_ then 0 else 1)
	end

	local function zeichneWand(t: number)
		local auf = schwung(rampe(t, MANN - 0.5, MANN - 0.1))
		local da = t > MANN - 0.5
		wand(if da then basis * C(0, -17 * (1 - auf), -40.4) else WEG, eins(1), if da then 0 else 1)
		for i, f in plakate do
			local z = MANN + 0.02 + 0.15 * (i - 1)
			local x = rampe(t, z, z + 0.09)
			local ja = t > z
			local cf = C(-18.6 + 9.3 * (i - 1), 9.6, -39.85 + 9 * (1 - x)) * grad(0, 0, ({ -3, 2, -2, 4, -5 })[i] + 40 * (1 - x))
			f(if ja then basis * cf else WEG, eins(1 + 0.5 * (1 - x)), if ja then 0 else 1)
			local zs = z + 0.16
			local xs = rampe(t, zs, zs + 0.07)
			stempel[i](basis * cf * C(0, -0.6, 0.45 + 3 * (1 - xs)) * grad(0, 180, 0) * grad(0, 0, -20), 7.6 * (1 + 1.2 * (1 - xs)), 7.6 * (1 + 1.2 * (1 - xs)), if t > zs then 0.06 else 1)
		end
		-- Steppenläufer
		local kommt = weich(rampe(t, HELD - 0.1, HELD + 0.34))
		local jb = t > HELD - 0.1
		local kipp = rampe(t, UMFALL + 0.02, UMFALL + 0.26)
		local p, dreh = V(17 * (1 - kommt), 1.95 + 0.9 * math.abs(math.sin(kommt * 9.4)) * (1 - kommt), -26), grad(0, 0, 720 * (1 - kommt)) * grad(0, 180, 0)
		local zu2 = 1
		if t > 13.82 and t < ZIEHT then
			zu2 = 0.55 -- finsterer Blick
		end
		if kipp > 0 then
			dreh = grad(-92 * raus(kipp) + 8 * math.exp(-(t - UMFALL - 0.26) * 8) * (if kipp >= 1 then math.sin((t - UMFALL) * 30) else 0), 0, 0) * dreh
			zu2 = if kipp > 0.8 then 0.14 else 1.25
		end
		if t >= SCHLUSS - 0.04 then
			local h = math.abs(math.sin(t * 7))
			p, dreh, zu2 = V(7.5, 2.1 + 1.7 * h, -9), grad(0, 190, 10 * math.sin(t * 7)), if (t * 0.9) % 1 < 0.06 then 0.15 else 1
		end
		local bc = basis * C(p) * dreh
		busch(if jb then bc else WEG, eins(2.2), if jb then 0 else 1)
		buschweiss(if jb then bc * C(0, 0.35 * (1 - zu2), 0) else WEG, V(2.2, 2.2 * zu2, 2.2), if jb then 0 else 1)
		buschauge(if jb then bc * C(0, 0.27 * (1 - zu2), 0) else WEG, V(2.2, 2.2 * zu2, 2.2), if jb then 0 else 1)
		local hcf = bc * C(0, 0.72, 0) * grad(-4, 0, 6)
		if kipp > 0 and t < SCHLUSS - 0.04 then -- der Hut segelt hinterher
			local xh = rampe(t, UMFALL + 0.1, UMFALL + 0.62)
			hcf = basis * C(0.6 * math.sin(xh * 9), mix(4.6 + 3 * 4 * xh * (1 - xh) * 0.5, 0.0, xh * xh), -27.4) * grad(12 * math.sin(xh * 8), 300 * xh, 12 * math.cos(xh * 8) * (1 - xh))
		end
		for _, f in buschhut do
			f(if jb then hcf else WEG, eins(1.55), if jb then 0 else 1)
		end
		for _, q in geld do -- Dollarregen
			local a = if t >= SCHLUSS - 0.04 then SCHLUSS - 0.5 else ZU
			local x = rampe(t, a, a + 3.0)
			local ja = x > 0 and x < 1 and (t < HELD - 0.04 or t >= SCHLUSS - 0.04)
			local w = 46 * q.v * raus(math.min(x * 3, 1))
			local y = 40 * q.h * raus(math.min(x * 4, 1)) * (1 - math.clamp((x - 0.2) / 0.8, 0, 1)) + 0.3
			q.f(if ja then basis * C(math.sin(q.a) * w + 2 * math.sin(t * 2 + q.p), y, -40 + math.cos(q.a) * w) * grad(40 * math.sin(t * 3 + q.p), q.d * x, 40 * math.cos(t * 2.4 + q.p)) else WEG, eins(1.15), if ja then 0 else 1)
		end
	end

	local function zeichneFunken(t: number)
		for i, f in kraenze do
			local z = ({ SCOOP, SCHLAG, ZU, ZU + 0.12 })[i]
			local R = ({ 34, 26, 120, 84 })[i]
			local x = rampe(t, z, z + (if i > 2 then 0.8 else 0.35))
			local ja = x > 0 and x < 1
			f(if ja then basis * C(({ V(0, 2, FERN), WEICHE * V(0, 8.4, 0), V(0, 2, FERN), V(0, 10, FERN) })[i]) * grad(0, i * 47, 0) else WEG, V(1, 0.8, 1) * (R * raus(x) + 1), if ja then x ^ 2.2 else 1)
		end
		local a, m, R, H, D, boden = GRIFF + 0.42, V(0, 1, FERN), 12, 7, 0.6, true
		for _, e in { { SCOOP, V(0, 2, FERN), 36, 20, 0.6, true }, { SCHLAG, WEICHE * V(0, 8.4, 0), 24, 14, 0.7, false }, { ZU, V(0, 1, FERN), 90, 80, 1.9, true }, { SCHLUSS + 0.4, V(1.5, 26, FERN), 40, 34, 1.7, false } } :: { { any } } do
			if t >= e[1] then
				a, m, R, H, D, boden = e[1], e[2], e[3], e[4], e[5], e[6] == true
			end
		end
		for i, q in funken do
			local x = rampe(t, a, a + D * q.d)
			local ja = x > 0.004 and x < 0.96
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
			local x = rampe(t, ZU, ZU + 1.6 * (0.7 + 0.3 * q.v))
			local ja = x > 0 and x < 1
			local y = 2 + q.h * 5.6 * x * (1 - x) - 1 * x
			local r = 78 * q.v * raus(x)
			q.f(if ja then basis * C(math.sin(q.a) * r, y, FERN + math.cos(q.a) * r) * grad(q.d * x, q.d * x * 0.6, 40 * i) else WEG, eins(q.s), if ja then 0 else 1)
		end
		for i, q in ballen do -- Feuerball
			local x = rampe(t, ZU + 0.03 * q.h, ZU + 0.62 + 0.35 * q.h)
			local ja = x > 0 and x < 1
			local r = 40 * q.v * raus(x)
			q.f(basis * V(math.sin(q.a) * r, 6 + (10 + 44 * q.h) * raus(x), FERN + math.cos(q.a) * r), q.g * (0.4 + 0.9 * raus(x)), if ja then 0.05 + 0.95 * x ^ 2 else 1, 50 * i + 70 * x)
		end
		for i, q in pilz do -- Qualmpilz
			local x = rampe(t, ZU + 0.08, MANN + 0.5)
			local ja = x > 0 and x < 1
			local hoch = 74 * raus(math.min(x * 1.6, 1))
			local kopf_ = q.h > 0.45
			local w = if kopf_ then 27 * q.v * raus(math.min(x * 2, 1)) else 7 * q.v + 14 * (1 - q.h * 2) * raus(x)
			local y = if kopf_ then hoch * (0.80 + 0.30 * math.cos(q.v * 3) * 0.5) else hoch * q.h * 1.7
			q.f(basis * V(math.sin(q.a + x) * w, 4 + y, FERN + math.cos(q.a + x) * w), q.g * (0.5 + 0.7 * raus(math.min(x * 2, 1))), if ja then 0.04 + 0.96 * math.clamp((x - 0.55) / 0.45, 0, 1) else 1, 40 * i + 60 * x)
		end
		for i, q in staub do
			local b, bm, br, bh, bd = GRIFF + 0.4, V(0, 0.6, FERN), 9, 2, 0.6
			for _, e in { { PFEIFT + 0.4, V(0, 0.6, FERN), 16, 3, 0.7 }, { SCOOP, V(0, 1, FERN + 6), 40, 7, 0.7 }, { ZU, V(0, 3, FERN), 110, 15, 1.4 }, { MANN - 0.42, V(0, 0.6, -40), 26, 4, 0.7 }, { UMFALL + 0.24, V(0, 0.5, -28), 7, 1.6, 0.6 } } :: { { any } } do
				if t >= e[1] then
					b, bm, br, bh, bd = e[1], e[2], e[3], e[4], e[5]
				end
			end
			local x = rampe(t, b, b + bd * (0.65 + 0.35 * q.v))
			local ja = x > 0 and x < 1
			local w = (if br > 40 then 0.4 + 0.6 * raus(x) else raus(x)) * br * q.v
			q.f(basis * (bm + V(math.sin(q.a) * w, 1 + bh * x * (0.5 + 0.5 * q.v), math.cos(q.a) * w)), q.g * (br / 90 + 0.06) * (0.5 + raus(x)), if ja then mix(if br > 90 then 0.62 else 0.55, 1, x) else 1, 40 * i + 50 * x)
		end
		for i, f in ringe do
			local z = ({ GRIFF + 0.42, SCOOP, ZU, ZU + 0.10, ZU + 0.2 })[i]
			local x = rampe(t, z, z + (if i > 2 then 1.0 else 0.5))
			local ja = x > 0 and x < 1
			f(basis * C(0, 0.5 + 0.03 * i, FERN), ({ 22, 80, 220, 160, 120 })[i] * raus(x) + 2, if ja then 0.1 + 0.9 * x else 1)
		end
		local k, bo, bg = 0, V(0, 0, 0), 0
		for _, e in { { SCOOP, V(0, 4, FERN), 26, 12 }, { SCHLAG, WEICHE * V(0, 8.4, 0), 24, 12 }, { ZU, V(0, 9, FERN), 100, 8 } } :: { { any } } do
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
			local platz = (zahl - 1) % 5 + 1
			local aw = platz * 1.257
			local x = weich(rampe(t, GRIFF + 0.24, GRIFF + 0.46))
			local im = buendel(t) * C(1.75 * math.sin(aw), (h0 - 3.1) * (1 - x), 1.75 * math.cos(aw)) * grad(0, math.deg(aw), 0) * grad(-7, 0, 0)
			if t < SCOOP then
				cf = welt * s:Lerp(im, x) + V(0, 5 * 4 * x * (1 - x) * 0.4, 0)
			else
				cf = welt * im
			end
			local zappeln = x * 16
			for i, q in k.teile do
				local kopie: BasePart, orig: BasePart, rel: CFrame = q[2], q[1], q[3]
				kopie.Transparency = if da then orig.Transparency else 1
				if da then
					local p = rel.Position
					if zappeln > 1 and p.Y < -1.5 then -- Beine strampeln
						local gel = CFrame.new(p.X, -1, p.Z)
						kopie.CFrame = cf * gel * grad(zappeln * 2 * math.sin(t * 31 + n + i), 0, 0) * gel:Inverse() * rel
					else
						kopie.CFrame = cf * rel
					end
				end
			end
			k.schatten(welt * C(mix(s.X, 0, x), 0.4, mix(s.Z, FERN, x)), 5, if t > GRIFF and t < SCOOP then 0.5 else 1)
		end
	end

	local function zeichne(t: number)
		local ort = held(t)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local mit: Vector3? = nil
			if t >= SPRUNG + 0.05 and t < FRONT then
				mit = wagen(t, 0).Position
			elseif t >= SCHUSS - 0.02 and t < SCHLAG then
				mit = kugelort(math.max(t, SCHUSS))
			end
			local lage, fov = kamera(t, hochkant, mit)
			if (t >= FRONT and t < QUER) or (t >= STEHT and t < SCHUSS - 0.02) then
				lage = gleiscf(ort_s(t)) * lage -- Kamera sitzt auf dem Zug
			end
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < GRIFF)
		end
		posiere(gelenke, t, ort, lenkung(t))
		local wurzel = char:FindFirstChild("HumanoidRootPart") :: BasePart
		local rechts = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or wurzel) :: BasePart
		local rumpf = (char:FindFirstChild("LowerTorso") or char:FindFirstChild("Torso") or wurzel) :: BasePart
		local kopfT = (char:FindFirstChild("Head") or wurzel) :: BasePart
		local pin = posiere({}, t, V(0, 0, 0))
		zeichneWelt(t, cam.CFrame.Position)
		zeichneGleise(t)
		zeichneZug(t)
		zeichneWand(t)
		zeichneHeld(t, kopfT.CFrame, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0), pin, rumpf.CFrame)
		buschschatten(basis * C(if t < SCHLUSS - 0.04 then mix(17, 0, weich(rampe(t, HELD - 0.1, HELD + 0.34))) else 7.5, 0.35, if t < SCHLUSS - 0.04 then -26 else -9), 6.4, if t > HELD - 0.1 then 0.4 else 1)
		zeichneFunken(t)
		zeichnePuppen(t)
		schatten(basis * C(ort.X, 0.4, ort.Z), 6, if t < SPRUNG + 0.02 or t > ZU - 0.1 then 0.45 else 1)

		if eigene and cc then
			if mitBuehne then
				local k = kraft(t, { SCOOP, SCHUSS, ZU }, 3)
				Lighting.Brightness = 2.1 + 0.6 * math.min(k, 1)
				Lighting.Ambient = RGB(150, 104, 120)
				Lighting.OutdoorAmbient = RGB(150, 104, 120)
				Lighting.ColorShift_Top = RGB(60, 26, 0)
				Lighting.FogColor = RGB(244, 120, 80)
				Lighting.FogStart, Lighting.FogEnd = 160, 4200
			end
			local hell, kontrast, satt = 0.0, 0.14, 0.14
			local ton = Color3.new(1, 1, 1)
			for _, b: { number } in { { SCOOP, 0.05, 6 }, { SCHUSS, 0.05, 9 }, { SCHLAG, 0.05, 7 }, { ZU, 0.12, 5 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, b in { { SCOOP, RGB(255, 200, 150) }, { SCHLAG, RGB(255, 226, 180) }, { ZU, RGB(255, 206, 150) } } :: { { any } } do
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
	local name = "Hoellenexpress" .. tostring(start)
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
			warn("Hoellenexpress:", fehler)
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
		warn("Hoellenexpress konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L3) und Knopf auf dem Handy
ContextActionService:BindAction("Hoellenexpress", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE)
ContextActionService:SetTitle("Hoellenexpress", "Lasso")
