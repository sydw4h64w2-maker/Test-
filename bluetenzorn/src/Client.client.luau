--!strict
-- Bluetenzorn (Client): die komplette Animation. Alles ist eine Funktion der Zeit t.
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

local DUNKEL = RGB(18, 40, 26) -- Kontur
local GLUTROT = RGB(255, 226, 120) -- Kontur, wenn etwas glüht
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
	fa_oben = 0.30, fa_unten = 0.28, fa_zahn_o = 0.12, fa_zahn_u = 0.12, fa_zunge = 0.10, fa_auge = 0.16, fa_kragen = 0.16, fa_lippe = 0.12, glied = 0.07, grossblatt = 0.18, sb_scheibe = 0.22, sb_kelch = 0.2, sb_blatt = 0.13, bohne = 0.16, bohne_blatt = 0.10, blattbett = 0.12,
	ranke = 0.07, dornranke = 0.14, samen = 0.03, keim = 0.035, kanne = 0.03, hut = 0.03, zw_koerper = 0.05, zw_haut = 0.03, zw_bart = 0.035, zw_hut = 0.045, harke = 0.02, mw_koerper = 0.05, mw_helm = 0.035, mw_pfote = 0.03, verbot = 0.05, verbot_stiel = 0.03,
	beet = 0.06, beet_holz = 0.05, blume1 = 0.022, blume2 = 0.022, blume3 = 0.022, blume4 = 0.022, zaun = 0.07, haus = 0.14, haus_dach = 0.16, baumkrone = 0.22, stamm = 0.12, splitter1 = 0.05, splitter2 = 0.05, splitter3 = 0.05,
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
			p.Reflectance = if textur == "gold_t" then 0.16 elseif textur == "kanne_t" then 0.14 elseif textur == "falle_t" or textur == "lippe_t" then 0.07 elseif textur == "gelb_t" then 0.08 else 0 -- Metall spiegelt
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
local SAAT, KEIM, WACHS, MAUL, SCHNAPP = 2.55, 3.40, 4.35, 5.45, 6.35 -- Ranken wickeln ein, Samen, Bohnenranke, Fliegenfalle bricht aus, schnappt zu
local MAMPF, SPUCK, SONNE, STRAHL = 6.75, 7.45, 8.00, 9.30 -- kaut, spuckt aus, Sonnenblume geht auf, feuert
local FEST, ZWERG, STILL, MOLL, SCHILD, KOMMT, HAPS, SCHLUSS, RUELPS = 10.60, 11.65, 12.80, 13.35, 14.00, 14.70, 15.35, 15.95, 16.85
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
local RUHIG = pose({ root = { 4, 14, 0 }, ra = { 22, 0, 12 }, la = { -6, 0, -24 }, rb = { 4, 0, 8 }, lb = { -6, 0, -10 }, kopf = { 4, -10, 0 } })
local HEBEN_ = pose({ root = { 10, 24, 0 }, ra = { 158, 0, 22 }, la = { 40, 0, -34 }, rb = { 14, 0, 14 }, lb = { -14, 0, -14 }, kopf = { 10, -16, 0 } })
local GIESSEN = pose({ root = { -10, -22, 0 }, ra = { 84, 0, -10 }, la = { -30, 0, -40 }, rb = { 34, 0, 14 }, lb = { -26, 0, -14 }, kopf = { -2, 14, 0 }, tief = { 0.4 } })
local HOCKEN = pose({ root = { -4, -24, 0 }, ra = { 66, 0, -4 }, la = { 28, 0, -16 }, rb = { 70, 0, 14 }, lb = { -20, 0, -12 }, kopf = { 6, -16, 6 }, tief = { 1.0 } })
local REITEN = pose({ root = { -8, 0, 0 }, ra = { 60, 0, 60 }, la = { 60, 0, -60 }, rb = { 26, 0, 20 }, lb = { 10, 0, -20 }, kopf = { 6, 0, 0 }, tief = { 0.6 } })
local ZEIGEN = pose({ root = { 6, -10, 0 }, ra = { 96, 0, -4 }, la = { -20, 0, -36 }, rb = { 24, 0, 16 }, lb = { -20, 0, -18 }, kopf = { 6, 8, 0 }, tief = { 0.25 } })
local RUFEN = pose({ root = { 14, 8, 0 }, ra = { 168, 0, 16 }, la = { 150, 0, -26 }, rb = { 8, 0, 18 }, lb = { -8, 0, -18 }, kopf = { 18, 0, 0 } })
local FROH = pose({ root = { 8, -8, 0 }, ra = { 150, 0, 24 }, la = { 140, 0, -34 }, rb = { 20, 0, 16 }, lb = { 6, 0, -22 }, kopf = { 12, 6, 0 } })
local WISCHEN = pose({ root = { 6, 6, 0 }, ra = { 16, 0, 14 }, la = { 146, 0, 26 }, rb = { 4, 0, 10 }, lb = { -4, 0, -10 }, kopf = { 8, -8, 6 } })
local GUCKEN = pose({ root = { -6, -34, 0 }, ra = { 14, 0, 16 }, la = { 30, 0, -10 }, rb = { 8, 0, 10 }, lb = { -4, 0, -12 }, kopf = { -12, -30, 8 } })
local STEIF = pose({ root = { 4, -20, 0 }, ra = { 8, 0, 8 }, la = { 8, 0, -8 }, rb = { 2, 0, 6 }, lb = { -2, 0, -6 }, kopf = { 26, -20, 0 } })
local STAUNEN = pose({ root = { 12, 0, 0 }, ra = { 30, 0, 40 }, la = { 20, 0, -40 }, rb = { 8, 0, 14 }, lb = { -8, 0, -14 }, kopf = { 34, 0, 0 }, pin = { -40, 0, -20 } })
local POSEN: { { any } } = {
	{ 0, RUHIG }, { 1.10, RUHIG }, { 1.45, HEBEN_ }, { GRIFF - 0.14, HEBEN_ }, { GRIFF + 0.02, GIESSEN }, { SAAT, GIESSEN }, { KEIM - 0.05, RUHIG }, { KEIM + 0.18, HOCKEN }, { WACHS, HOCKEN }, { WACHS + 0.10, STAUNEN }, { WACHS + 0.3, REITEN }, { MAUL, REITEN }, { SPUCK, ZEIGEN }, { SONNE, STAUNEN }, { SONNE + 0.5, RUFEN },
	{ 8.9, RUFEN }, { STRAHL - 0.10, HEBEN_ }, { STRAHL, ZEIGEN }, { FEST - 0.02, ZEIGEN }, { FEST + 0.14, RUFEN }, { FEST + 0.28, FROH }, { FEST + 0.44, RUFEN }, { FEST + 0.60, FROH }, { FEST + 0.76, RUFEN }, { FEST + 0.92, FROH },
	{ STILL - 0.04, RUHIG }, { STILL + 0.18, WISCHEN }, { MOLL - 0.02, WISCHEN }, { MOLL + 0.2, GUCKEN }, { KOMMT + 0.1, GUCKEN }, { KOMMT + 0.3, STEIF }, { SCHLUSS - 0.05, STEIF }, { SCHLUSS + 0.16, FROH }, { SCHLUSS + 0.32, RUFEN }, { SCHLUSS + 0.48, FROH }, { SCHLUSS + 0.64, RUFEN }, { SCHLUSS + 0.80, FROH }, { SCHLUSS + 0.96, RUFEN }, { SCHLUSS + 1.12, FROH }, { SCHLUSS + 1.28, RUFEN }, { SCHLUSS + 1.44, FROH }, { SCHLUSS + 1.60, RUFEN }, { SCHLUSS + 1.76, FROH }, { SCHLUSS + 1.92, RUFEN }, { 99, FROH },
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
	{ 0, 1.10, V(-33, 3.6, -51), V(7, 4.2, -14), V(4, 5, 10), V(0, 4.4, 0), 74, 58, { 1.0, 0.8 } }, -- dicht über die Blumen
	{ 1.10, GRIFF - 0.06, V(-5.4, 3.0, -9.2), V(-4.2, 3.6, -8.4), V(0.4, 5.0, 0), V(0.4, 5.3, 0), 58, 54, { 1.25, 0.9 } },
	{ GRIFF - 0.06, SAAT, V(8, 7, 12), V(6, 11, 14), V(0, 2, -18), V(0, 2, -52), 70, 60, { 1.1, 0.7 } }, -- Wasserbogen
	{ SAAT, KEIM, V(-21, 3, -42), V(-14, 5, -45), V(0, 5, -62), V(0, 8, -62), 70, 66, { 1.3, 0.9 } }, -- die Ranken
	{ KEIM, WACHS - 0.02, V(4.4, 2.2, -9.4), V(3.2, 1.8, -8.2), V(0, 2.6, -1.0), V(0.2, 2.0, -2.0), 58, 50, { 1.25, 0.9 } }, -- ein Keimling?
	{ WACHS - 0.02, MAUL - 0.04, V(0, 0, 0), V(0, 0, 0), V(0, 0, -1), V(0, 0, -1), 80, 80, { 1.0, 1 } }, -- Bohnenranke, siehe zeichne
	{ MAUL - 0.04, SCHNAPP - 0.30, V(-21, 3, -34), V(-15, 4, -30), V(0, 9, -76), V(0, 27, -80), 78, 84, { 1.0, 0.9 } }, -- die Fliegenfalle bricht aus
	{ SCHNAPP - 0.30, MAMPF, V(33, 13, -40), V(28, 15, -40), V(0, 20, -68), V(0, 19, -66), 72, 64, { 1.25, 0.9 } },
	{ MAMPF, SPUCK - 0.05, V(9, 19, -33), V(5, 21, -35), V(0, 24, -68), V(0, 24, -68), 64, 58, { 1.35, 0.9 } }, -- kaut
	{ SPUCK - 0.05, SONNE - 0.06, V(21, 36, -40), V(27, 47, -34), V(0, 32, -72), V(0, 64, -74), 74, 78, { 1.0, 0.9 } },
	{ SONNE - 0.06, 8.86, V(11, 60, -36), V(-4, 62, -31), V(0, 66, 0), V(0, 77, 10), 66, 74, { 1.0, 0.9 } }, -- die Sonnenblume geht auf
	{ 8.86, STRAHL - 0.04, V(-4.8, 59.6, -10.4), V(-3.6, 60.0, -9.0), V(0, 65.0, 0), V(0, 65.4, 0), 66, 60, { 1.15, 0.8 }, { V(-4.6, 63.6, -13), V(0.4, 66.5, 0) } },
	{ STRAHL - 0.04, ZU, V(64, 78, -58), V(58, 70, -64), V(0, 82, 0), V(0, 74, -58), 74, 78, { 1.0, 1 }, { V(17, 66, -112), V(0, 81, -10) } },
	{ ZU, FEST - 0.02, V(26, 48, -4), V(38, 40, 14), V(0, 74, -75), V(0, 66, -74), 80, 86, { 1.0, 0.9 } },
	{ FEST - 0.02, ZWERG - 0.06, V(4.4, 2.2, -12), V(8, 5.6, -21), V(0, 8, 4), V(0, 15, 14), 74, 84, { 1.0, 0.9 } }, -- alles blüht
	{ ZWERG - 0.06, STILL - 0.04, V(30, 7.0, -21), V(23, 6.6, -18), V(24, 4.2, 0), V(24, 3.8, 0), 60, 54, { 1.8, 1 } }, -- Gartenzwerge
	{ STILL - 0.04, MOLL - 0.12, V(5, 5.0, -17), V(4, 4.6, -15.6), V(-2.6, 4.0, -5), V(-1.0, 3.4, -6), 56, 54, { 1.3, 1 } },
	{ MOLL - 0.12, KOMMT, V(1.6, 3.2, -20), V(2.4, 3.4, -18.6), V(2.6, 3.4, -7), V(3.0, 3.7, -7), 54, 52, { 1.0, 1 }, { V(3.6, 4.6, -29), V(4.2, 4.6, -7) } }, -- der Maulwurf
	{ KOMMT, SCHLUSS - 0.04, V(-5, 3.2, -23), V(-4, 3.8, -21), V(2.2, 6.0, -5), V(2.4, 6.4, -5), 66, 62, { 1.35, 1 } }, -- die Falle hat Hunger
	{ SCHLUSS - 0.04, 99, V(5, 19, -23), V(15, 14, -42), V(0, 17, 0), V(1, 18, 8), 66, 74, { 1.0, 0.8 } },
}
local STOESSE = { { GRIFF + 0.2, 2.0, 4 }, { WACHS, 4.0, 2.2 }, { MAUL, 5.0, 2.2 }, { SCHNAPP, 4.0, 4 }, { MAMPF + 0.1, 0.9, 6 }, { MAMPF + 0.35, 0.9, 6 }, { SPUCK, 3.0, 4 }, { SONNE + 0.35, 2.0, 4 }, { STRAHL, 2.6, 2 }, { ZU, 7.0, 2.2 }, { FEST + 0.14, 1.6, 4 }, { HAPS, 2.6, 4 }, { RUELPS, 2.4, 3 } }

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
	local w = 0.35 * (rampe(t, WACHS, WACHS + 0.1) * (if t < MAUL then 1.4 else 0) + rampe(t, SONNE + 0.6, STRAHL) * (if t < ZU then 1.8 else 0))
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
	{ 1.2, WUSCH_TON, 1.6, 0.8 }, { GRIFF, WUSCH_TON, 1.2, 1.4 }, { GRIFF + 0.25, KNALL_TON, 1.4, 1.0 }, { KEIM + 0.7, KLICK_TON, 2.2, 1.0 }, { WACHS, KNALL_TON, 0.6, 1.8 }, { WACHS + 0.1, WUSCH_TON, 0.6, 1.6 }, { MAUL, KNALL_TON, 0.45, 2 },
	{ SCHNAPP, KNALL_TON, 1.1, 1.8 }, { MAMPF + 0.1, KLICK_TON, 0.6, 1.2 }, { MAMPF + 0.35, KLICK_TON, 0.6, 1.2 }, { SPUCK, KNALL_TON, 0.8, 1.6 }, { SONNE, WUSCH_TON, 0.7, 1.4 }, { STRAHL, KNALL_TON, 0.9, 1.8 }, { ZU, KNALL_TON, 0.35, 2 }, { FEST + 0.14, KNALL_TON, 1.0, 1.2 },
	{ ZWERG, KLICK_TON, 0.9, 1.2 }, { MOLL, KLICK_TON, 1.6, 1.0 }, { SCHILD, KLICK_TON, 1.0, 1.2 }, { HAPS, KNALL_TON, 1.2, 1.6 }, { SCHLUSS, WUSCH_TON, 1.0, 1.2 }, { RUELPS, KNALL_TON, 0.5, 1.6 },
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
	meine.Name = "BluetenzornEffekte"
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
	-- Blumenwiese mit Gärtnerhaus
	local statisch: { { f: Form, cf: CFrame, s: Vector3? } } = {}
	local himmel: Form? = nil
	local pollen: { { f: Sprite, x: number, y: number, z: number, g: number, p: number } } = {}
	local function dazu(f: Form, cf: CFrame, s: Vector3?)
		table.insert(statisch, { f = f, cf = cf, s = s })
	end
	local function frei(x: number, z: number): boolean -- hier stehen Figuren oder die Kamera fliegt vorbei
		return (math.abs(x) < 9.5 and z > -30 and z < 10) or (z > -6 and z < 70 and math.abs(x + 3.6 + 0.47 * (z + 6)) < 5.5) or (z > -72 and z < -10 and math.abs(x + 32 - (z + 56) * 0.9) < 5.5) or (V(x, 0, z) - V(0, 0, -62)).Magnitude < 15 or (V(x, 0, z) - V(0, 0, -90)).Magnitude < 12 or (math.abs(x - 25) < 17 and z > -26 and z < 6) or (V(x, 0, z) - V(-19, 0, -38)).Magnitude < 13 or (V(x, 0, z) - V(26, 0, -36)).Magnitude < 9 or (V(x, 0, z) - V(15, 0, -40)).Magnitude < 13
	end
	local gras, blumen, riesen = {}, {}, {}
	if mitBuehne then
		himmel = form("himmel", "himmel_t", nil, true)
		dazu(form("boden", "wiese_t", nil, true), C(0, 0, -20))
		for i = 1, 58 do
			local a = 360 / 58 * i
			dazu(form("zaun", "zaun_t"), C(0, 0, -20) * grad(0, a, 0) * C(0, 0.6, 116) * grad(0, 0, 0), eins(1.06))
		end
		dazu(form("haus", "putz_t"), C(-44, 0, 62) * grad(0, -28, 0), eins(1.5))
		dazu(form("haus_dach", "dach_t"), C(-44, 0, 62) * grad(0, -28, 0), eins(1.5))
		dazu(form("haus_holz", "holz_t", nil, true), C(-44, 0, 62) * grad(0, -28, 0), eins(1.5))
		dazu(form("haus_fenster", nil, RGB(255, 236, 150), true), C(-44, 0, 62) * grad(0, -28, 0), eins(1.5))
		for i = 1, 26 do
			local a, r = math.rad(360 / 26 * i + zufall(-5, 5)), 134 + zufall(0, 44)
			local cf = C(math.sin(a) * r, zufall(-1, 0), -20 + math.cos(a) * r) * grad(0, zufall(0, 360), 0)
			local g = zufall(1.3, 2.3)
			dazu(form("baumkrone", "krone_t"), cf, eins(g))
			dazu(form("stamm", "rinde_t"), cf, eins(g))
		end
		for i = 1, 210 do
			local a, r = zufall(0, 6.283), 100 * zufall(0.02, 1) ^ 0.6
			local x, z = math.sin(a) * r, -24 + math.cos(a) * r
			if (V(x, 0, z) - V(0, 0, 0)).Magnitude > 4.5 and not (math.abs(x - 3) < 5 and z < -6 and z > -20) then
				dazu(form("gras", "gras_t", nil, true), C(x, 0, z) * grad(0, zufall(0, 360), 0), eins(zufall(0.7, 1.15)))
			end
		end
	end
	for i = 1, 330 do
		local a, r = zufall(0, 6.283), 98 * zufall(0.02, 1) ^ 0.55
		local x, z = math.sin(a) * r, -26 + math.cos(a) * r
		if mitBuehne and not frei(x, z) then
			table.insert(blumen, { f = form("blume" .. tostring(i % 4 + 1), "blumen_t", nil, true), p = V(x, -0.1, z), d = zufall(0, 360), g = zufall(0.8, 1.6), w = zufall(0, 6) })
		end
	end
	for i = 1, 84 do -- wachsen erst, wenn alles aufblüht
		local a, r = i * 2.39996, 14 + 80 * (i / 84) ^ 0.8
		local x, z = math.sin(a) * r, -4 + math.cos(a) * r
		if not frei(x, z) then
			table.insert(riesen, { f = form("blume" .. tostring(i % 4 + 1), "blumen_t"), p = V(x, -0.2, z), d = zufall(0, 360), g = zufall(2.6, 4.8), w = zufall(0, 6) })
		end
	end
	for i = 1, 60 do
		pollen[i] = { f = sprite("schein", if i % 3 == 0 then RGB(255, 255, 255) else RGB(255, 246, 170), 1.0), x = zufall(0, 90), y = zufall(0, 50), z = zufall(0, 90), g = zufall(0.22, 0.45), p = zufall(0, 6) }
	end
	local falter = {}
	for i = 1, 10 do
		local n = tostring(i % 3 + 1)
		falter[i] = { form("falter", "falter" .. n .. "_t", nil, true), form("falter", "falter" .. n .. "_t", nil, true), form("falter_k", nil, RGB(50, 28, 44), true) }
	end
	-- Gießkanne, Strohhut, Samen
	local kanne = { form("kanne", "kanne_t"), form("kanne_gold", "gold_t", nil, true) }
	local hut = { form("hut", "stroh_t"), form("hut_band", nil, RGB(232, 48, 60), true) }
	local samen, keim = form("samen", "gold_t"), form("keim", "blatt_t")
	local tropfen = {}
	for i = 1, 70 do
		tropfen[i] = sprite("tropf", if i % 3 == 0 then RGB(230, 255, 255) else RGB(110, 220, 255), 1.0)
	end
	-- Ranken
	local wickel, dornen = {}, {}
	for i = 1, 5 do
		wickel[i] = form("ranke", "stiel_t")
	end
	for i = 1, 12 do
		dornen[i] = { f = form("dornranke", "stiel_t"), a = 88 + 15.3 * i + zufall(-6, 6), r = zufall(16, 25), g = zufall(0.8, 1.35), p = zufall(0, 6) }
	end
	local bohne = { form("bohne", "stiel_t"), form("bohne_blatt", "blatt_t") }
	local bett = form("blattbett", "bett_t")
	-- Die Fliegenfalle
	local oberkiefer = { form("fa_oben", "falle_t"), form("fa_gaumen_o", "gaumen_t", nil, true), form("fa_lippe", "lippe_t"), form("fa_zahn_o", "zahn_t"), form("fa_auge", nil, RGB(255, 226, 60)), form("fa_pupille", nil, RGB(40, 14, 48), true), form("fa_glanz", nil, RGB(255, 255, 255), true) }
	local unterkiefer = { form("fa_unten", "falle_t"), form("fa_gaumen_u", "gaumen_t", nil, true), form("fa_lippe", "lippe_t"), form("fa_zahn_u", "zahn_t"), form("fa_zunge", "zunge_t") }
	local kragen = form("fa_kragen", "blatt_t")
	local hals, stiel, sockel = {}, {}, {}
	for i = 1, 16 do
		hals[i] = form("glied", "stiel_t")
		stiel[i] = form("glied", "stiel_t")
	end
	for i = 1, 10 do
		sockel[i] = form("grossblatt", "blatt_t")
	end
	local krater = { form("erdhuegel", "erde_t", nil, true), form("erdhuegel", "erde_t", nil, true) }
	-- Die Sonnenblume
	local scheibe = { form("sb_scheibe", "scheibe_t"), form("sb_kelch", "stiel_t") }
	local gesicht = { form("sb_auge", nil, RGB(52, 16, 22), true), form("sb_glanz", nil, RGB(255, 255, 255), true), form("sb_wange", nil, RGB(255, 120, 90), true) }
	local mund = { form("sb_mund", nil, RGB(110, 16, 34), true), form("sb_zunge", nil, RGB(255, 110, 120), true) }
	local strahlenblatt, himmelsblatt = {}, {}
	for i = 1, 30 do
		strahlenblatt[i] = form("sb_blatt", "sbblatt_t")
	end
	for i = 1, 24 do
		himmelsblatt[i] = form("sb_blatt", nil, if i <= 14 then RGB(255, 176, 20) else RGB(255, 236, 90), true)
	end
	local strahl = { form("strahl", nil, RGB(255, 252, 214), true), form("strahl", nil, RGB(255, 168, 20), true) }
	-- Gartenzwerge im Beet
	local beet = { form("beet", "erde_t"), form("beet_holz", "holz_t") }
	local zwerge = {}
	for i = 1, 5 do
		zwerge[i] = { form("zw_koerper", if i % 2 == 0 then "stiel_t" else "blau_t"), form("zw_gold", "gold_t", nil, true), form("zw_haut", "haut_t"), form("zw_bart", "bart_t"), form("zw_hut", "rot_t"), form("zw_auge", nil, RGB(60, 20, 40), true), form("harke", "holz_t") }
	end
	-- Der Maulwurf
	local maulwurf = { form("mw_koerper", "maulwurf_t"), form("mw_nase", nil, RGB(255, 130, 160), true), form("mw_auge", nil, RGB(28, 16, 36), true), form("mw_brille", "gold_t", nil, true), form("mw_zahn", nil, RGB(250, 250, 245), true) }
	local helm = { form("mw_helm", "gelb_t"), form("mw_lampe", nil, RGB(255, 255, 210), true) }
	local pfoten = { form("mw_pfote", "rosa_t"), form("mw_pfote", "rosa_t") }
	local schild = { form("verbot", "verbot_t"), form("verbot_stiel", "holz_t") }
	local worte = {}
	for i = 1, 6 do
		worte[i] = karte("wort" .. tostring(i), RGB(255, 255, 255), 0.95)
	end

	-- Funken, Erde, Blütenblätter
	local kraenze: { Form } = {}
	for i = 1, 6 do
		kraenze[i] = form("funkenkranz", nil, if i % 2 == 0 then RGB(255, 255, 230) else RGB(255, 210, 60), true)
	end
	local funken = {}
	for i = 1, 90 do
		funken[i] = { f = form("funke", nil, if i % 3 == 0 then RGB(255, 255, 230) elseif i % 3 == 1 then RGB(255, 214, 60) else RGB(190, 250, 90), true), a = i * 2.39996, v = zufall(0.35, 1.15), h = zufall(0.4, 1.3), d = zufall(0.8, 1.25), s = zufall(0.8, 1.6) }
	end
	local brocken = {}
	for i = 1, 50 do
		brocken[i] = { f = form("splitter" .. tostring(i % 3 + 1), "erde_t"), a = i * 2.39996, v = zufall(0.35, 1.1), h = zufall(0.4, 1.2), d = zufall(200, 700), s = zufall(0.7, 1.9) }
	end
	local wirbel, regen = {}, {}
	for i = 1, 100 do -- Blütenblätter der Explosion
		wirbel[i] = { f = form("bblatt", "bb" .. tostring(i % 6 + 1) .. "_t", nil, true), a = i * 2.39996, e = math.asin(1 - 2 * (i - 0.5) / 100), v = zufall(0.5, 1.15), d = zufall(200, 700), s = zufall(2.4, 5.0) }
	end
	for i = 1, 90 do
		regen[i] = { f = form("bblatt", "bb" .. tostring(i % 6 + 1) .. "_t", nil, true), x = zufall(-60, 60), y = zufall(0, 50), z = zufall(-70, 30), d = zufall(100, 300), s = zufall(0.7, 1.3), p = zufall(0, 6) }
	end
	local staub, gas = {}, {}
	for i = 1, 46 do
		staub[i] = { f = sprite("rauch" .. tostring(i % 2 + 1), RGB(255, 255, 255), 0.95), a = i * 2.39996, v = zufall(0.5, 1.2), g = zufall(14, 30) }
	end
	for i = 1, 22 do
		gas[i] = { f = sprite("gift1", RGB(255, 255, 255), 0.95), a = i * 2.39996, v = zufall(0.5, 1.1), g = zufall(5, 9) }
	end
	local ringe = {}
	for i = 1, 8 do
		ringe[i] = bodenbild("ring", if i % 2 == 0 then RGB(255, 255, 210) else RGB(190, 255, 110), 1.0)
	end
	local licht = {}
	for i = 1, 40 do
		licht[i] = sprite("schein", if i % 2 == 0 then RGB(255, 240, 130) else RGB(255, 200, 60), 1.0)
	end
	local blitzlicht, blitzstern = sprite("schein", RGB(255, 236, 140), 0.9), sprite("strahlen", RGB(255, 250, 214), 1.2)
	local glut, funkel = sprite("schein", RGB(255, 214, 70), 0.8), sprite("funkel", RGB(255, 255, 236), 1.4)
	local schatten, maulschatten = bodenbild("schein", RGB(10, 40, 16), 1), bodenbild("schein", RGB(10, 40, 16), 1)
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
				tag.luft.Parent = nil -- sonst wirkt der Morgendunst nicht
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
	local GIPFEL = 58
	local MITTE = V(0, 74, -75) -- hier trifft der Sonnenstrahl
	local MAULWURF = V(3.6, 0, -8)
	local function hoehe(t: number): number -- Höhe des Blatts auf der Bohnenranke
		if t < WACHS or t >= FEST - 0.02 then
			return 0
		end
		return GIPFEL * weich(rampe(t, WACHS, MAUL - 0.10))
	end
	-- Die Fliegenfalle: Zeit, Ort des Kopfs, Neigung nach oben, Maul auf, Drehung, Größe
	local FALLE: { { any } } = {
		{ MAUL - 0.02, V(0, -20, -90), 50, 10, 180, 1.5 }, { MAUL + 0.22, V(0, 36, -88), 34, 74, 180, 1.5 }, { MAUL + 0.55, V(0, 38, -88), 24, 62, 180, 1.5 }, { SCHNAPP - 0.18, V(0, 36, -92), 10, 84, 180, 1.5 }, { SCHNAPP - 0.02, V(0, 17, -72), 0, 80, 180, 1.5 }, { SCHNAPP + 0.02, V(0, 17, -71), -4, 0, 180, 1.5 },
		{ MAMPF, V(0, 24, -76), 4, 0, 180, 1.5 }, { SPUCK - 0.16, V(0, 20, -80), -18, 0, 180, 1.5 }, { SPUCK, V(0, 28, -76), 62, 66, 180, 1.5 }, { SPUCK + 0.4, V(0, 27, -78), 50, 20, 180, 1.5 }, { ZU, V(0, 24, -82), 40, 12, 180, 1.5 }, { ZU + 0.2, V(0, 12, -86), 20, 0, 180, 1.5 }, { FEST - 0.03, V(0, 18, -86), 30, 8, 180, 1.5 },
		{ FEST - 0.02, V(0, -40, 40), 0, 0, 0, 0.6 }, { KOMMT - 0.05, V(3.6, 26, 8), -40, 0, 0, 0.6 }, { KOMMT + 0.30, V(3.6, 11.5, 2.5), -28, 4, 0, 0.6 }, { HAPS - 0.14, V(3.6, 11.0, 3.4), -20, 70, 0, 0.6 }, { HAPS - 0.02, V(3.6, 5.3, -4.0), 0, 60, 0, 0.6 }, { HAPS + 0.03, V(3.6, 5.3, -4.0), 0, 0, 0, 0.6 }, { HAPS + 0.25, V(3.6, 9.0, -1.0), 8, 0, 0, 0.6 }, { SCHLUSS - 0.05, V(3.6, 9.4, -1.0), 10, 6, 0, 0.6 },
		{ SCHLUSS - 0.04, V(0, 9, 0), 0, 10, 0, 0.95 }, { RUELPS - 0.22, V(0, 11.5, 0), 0, 12, 0, 0.95 }, { RUELPS - 0.04, V(0, 10, 1.5), -6, 0, 0, 0.95 }, { RUELPS + 0.04, V(0, 12, -1), 6, 62, 0, 0.95 }, { RUELPS + 0.55, V(0, 11.5, 0), 4, 40, 0, 0.95 }, { RUELPS + 0.75, V(0, 11.5, 0), 0, 12, 0, 0.95 }, { 99, V(0, 11.5, 0), 0, 12, 0, 0.95 },
	}
	local function falle(t: number): (CFrame, number, number)
		local a = FALLE[1]
		local b = a
		for i, k in FALLE do
			if t >= k[1] then
				a = k
				b = FALLE[math.min(i + 1, #FALLE)]
			end
		end
		local x = if b[1] > a[1] then weich(rampe(t, a[1], b[1])) else 0
		local p: Vector3 = (a[2] :: Vector3):Lerp(b[2], x)
		local nick: number, auf: number = mix(a[3], b[3], x), mix(a[4], b[4], x)
		if t > MAMPF and t < SPUCK - 0.16 then -- kaut mit vollen Backen
			auf = 9 + 9 * math.sin((t - MAMPF) * 25)
			p += V(1.2 * math.sin(t * 12), 1.0 * math.sin((t - MAMPF) * 25), 0)
		elseif t > SCHLUSS then
			p += V(0.8 * math.sin(t * 3), 0.8 * math.sin(t * 6.3), 0)
		elseif t > HAPS + 0.25 and t < SCHLUSS - 0.05 then
			auf = 7 + 7 * math.sin(t * 26)
		else
			p += V(0.7 * math.sin(t * 5), 0.5 * math.sin(t * 7), 0)
		end
		return C(p) * grad(0, a[5], 0) * grad(nick, 0, 4 * math.sin(t * 4)), auf, a[6]
	end
	local function held(t: number): Vector3
		if t < FEST - 0.02 then
			return V(0, hoehe(t) + (if t > WACHS then 0.1 else 0), 0)
		elseif t < ZWERG - 0.06 then
			local x = rampe(t, FEST - 0.02, FEST + 0.14)
			return V(0, 5 * (1 - x * x), 0)
		elseif t < STILL - 0.04 then
			return V(2, 0, 14)
		elseif t < SCHLUSS - 0.04 then
			return V(-3.6, 0, -6)
		end
		local k, _, s = falle(t)
		return (k * C(0, 12.1 * s, 0.5 * s)).Position
	end
	local function lenkung(t: number): CFrame
		return CFrame.identity
	end
	local function maulwurfhoch(t: number): number
		if t < SCHLUSS - 0.04 then
			return schwung(rampe(t, MOLL, MOLL + 0.20)) * (1 - rein(rampe(t, KOMMT + 0.42, KOMMT + 0.56)))
		end
		return 0.72 * schwung(rampe(t, SCHLUSS + 0.5, SCHLUSS + 0.72))
	end

	local function stelle(q: { Form }, cf: CFrame, s: Vector3, da: boolean)
		for _, f in q do
			f(if da then basis * cf else WEG, s, if da then 0 else 1)
		end
	end
	local function bogen(liste: { Form }, a: Vector3, b: Vector3, c: Vector3, d: Vector3, r0: number, r1: number, da: boolean) -- Stängel als Kurve
		local n = #liste
		local function ort(u: number): Vector3
			local w = 1 - u
			return a * (w * w * w) + b * (3 * w * w * u) + c * (3 * w * u * u) + d * (u * u * u)
		end
		for i, f in liste do
			local p, q = ort((i - 1) / n), ort(i / n)
			local l = (q - p).Magnitude
			local r = mix(r0, r1, (i - 1) / (n - 1))
			f(if da then basis * knochen(p, if l > 0.01 then q - p else V(0, 1, 0), V(0, 0.1, 1)) else WEG, V(r, l, r), if da then 0 else 1)
		end
	end
	local function zeichneWelt(t: number, camPos: Vector3)
		local cpos = basis:PointToObjectSpace(camPos)
		for _, q in pollen do
			local x = cpos.X - 45 + (q.x + t * 3 - cpos.X) % 90
			local y = cpos.Y - 25 + (q.y + t * 2 + 2 * math.sin(t + q.p) - cpos.Y) % 50
			local z = cpos.Z - 45 + (q.z + 3 * math.sin(t * 0.6 + q.p) - cpos.Z) % 90
			q.f(basis * V(x, y, z), q.g, if (V(x, y, z) - cpos).Magnitude < 7 then 1 else 0.3, 0)
		end
		if mitBuehne then
			if not gebaut then
				gebaut = true
				for _, s in statisch do
					s.f(basis * s.cf, s.s or eins(1), 0)
				end
			end
			if himmel then
				himmel(CFrame.new(camPos) * basis.Rotation * grad(0, 90, 0), eins(1500), 0)
			end
			for _, q in blumen do
				q.f(basis * C(q.p) * grad(4 * math.sin(t * 2.2 + q.w), q.d, 5 * math.sin(t * 1.8 + q.w + q.p.X * 0.05)), eins(q.g), 0)
			end
		end
		for i, q in riesen do -- die Wiese explodiert in Farben
			local z = FEST + 0.10 + (q.p - V(0, 0, 0)).Magnitude / 110
			local x = rampe(t, z, z + 0.42)
			local g = q.g * (if t > ZWERG - 0.06 then 0.75 else 1)
			local ja = x > 0 and (V(q.p.X, 0, q.p.Z) - V(cpos.X, 0, cpos.Z)).Magnitude > 13
			local s = schwung(x)
			q.f(if ja then basis * C(q.p) * grad(3 * math.sin(t * 2.4 + q.w), q.d, 5 * math.sin(t * 3.4 + q.w)) else WEG, V(g * (0.5 + 0.5 * s), g * math.max(s, 0.02), g * (0.5 + 0.5 * s)), if ja then 0 else 1)
		end
		for i, q in falter do
			local w = t * (0.7 + 0.08 * i) + i * 2.4
			local m = if t > STILL - 0.04 then held(t) + V(0, 1, 12) elseif i <= 4 then V(-16, 5, -34) else V(4, 7, -6)
			if t > WACHS and t < FEST then
				m += V(0, hoehe(t), 0)
			end
			local r = 5 + 1.6 * i
			local p = m + V(math.sin(w) * r, 2.4 + 2 * math.sin(w * 2.3) + 0.3 * i, math.cos(w * 1.1) * r)
			local ja = (p - cpos).Magnitude > (if t < WACHS then 6 else 17) and not (t > 8.6 and t < ZU)
			local cf = basis * C(p) * grad(-30, math.deg(w) + 90, 8 * math.sin(w * 5))
			local fl_ = 62 * math.abs(math.sin(t * 17 + i))
			q[1](if ja then cf * grad(0, -fl_, 0) else WEG, eins(0.62), if ja then 0 else 1)
			q[2](if ja then cf * grad(0, 180 + fl_, 0) else WEG, eins(0.62), if ja then 0 else 1)
			q[3](if ja then cf else WEG, eins(0.62), if ja then 0 else 1)
		end
	end

	local function kippen(t: number): number -- wie weit die Gießkanne geneigt ist
		local k = 58 * weich(rampe(t, GRIFF - 0.08, GRIFF + 0.06)) * (1 - weich(rampe(t, SAAT - 0.1, SAAT)))
		k += 56 * weich(rampe(t, KEIM + 0.28, KEIM + 0.42)) * (1 - weich(rampe(t, KEIM + 0.80, KEIM + 0.92)))
		if t > SCHLUSS then
			k = 38 + 12 * math.sin(t * 9)
		end
		return k
	end
	local function zeichneHeld(t: number, kopfCf: CFrame, hand: Vector3)
		local cf = CFrame.new(hand) * basis.Rotation * grad(0, if t > KEIM and t < WACHS then 14 else -6, 0) * grad(-kippen(t), 0, 5 * math.sin(t * 5))
		local da = not (t > ZWERG - 0.06 and t < STILL - 0.04)
		for _, f in kanne do
			f(if da then cf else WEG, eins(1.15), if da then 0 else 1)
		end
		for _, f in hut do
			f(if da then kopfCf * C(0, 0.42, 0.02) * grad(-5, 0, 0) else WEG, eins(1.06), if da then 0 else 1)
		end
		local tuelle = basis:PointToObjectSpace(cf * V(0, -0.25, -2.6))
		local blink = huegel(rampe(t, 1.38, 1.82))
		funkel(cf * V(0, 0.1, -1.6), 7 * blink + 0.01, if blink > 0.02 then 1 - blink else 1, t * 120)
		for i, f in tropfen do
			local a = i * 2.39996
			if t < SAAT + 0.2 then -- Zauberwasser in hohem Bogen bis zu den Gegnern
				local z = GRIFF + 0.0055 * i
				local x = rampe(t, z, z + 0.34)
				local ziel_ = V(math.sin(a) * 13, 0.4, -62 + math.cos(a) * 13)
				local p = V(0.8, 4.4, -3):Lerp(ziel_, x) + V(0, 17 * huegel(x), 0)
				f(basis * p, 1.7 + 1.2 * huegel(x), if x > 0 and x < 1 then 0.05 else 1, 180 * x)
			elseif t < WACHS then -- auf den Samen
				local x = ((t - KEIM) * 3.2 + i / 70) % 1
				local ja = i <= 34 and t > KEIM + 0.40 and t < KEIM + 0.86
				local p = tuelle + V(math.sin(a) * 0.3 * (0.4 + x), -tuelle.Y * x * x, -0.5 * x + math.cos(a) * 0.3 * (0.4 + x))
				f(basis * p, 0.30, if ja then 0.05 else 1, 0)
			else -- Schlussbild: es regnet Zauberwasser
				local x = (t * 1.3 + i / 70) % 1
				local w = math.sin(a) * 0.5
				local p = tuelle + V(w * 9 * x, 3.5 * x - 15 * x * x, -9 * x + math.cos(a) * 2 * x)
				f(basis * p, 0.4 + 0.5 * x, if t > SCHLUSS and i <= 40 and x > 0.12 and x < 0.92 then 0.1 else 1, 180 * x)
			end
		end
		-- Samen und Keimling
		local sx = rampe(t, KEIM + 0.04, KEIM + 0.26)
		local sj = t > KEIM + 0.02 and t < KEIM + 0.5
		samen(if sj then basis * C(V(-0.8, 3.4, -1.6):Lerp(V(0, 0.15, -3.0), sx) + V(0, 1.6 * huegel(sx), 0)) * grad(500 * sx, 0, 30) else WEG, eins(0.9), if sj then 0 else 1)
		local kx = rampe(t, KEIM + 0.62, KEIM + 0.76)
		local kj = kx > 0 and t < WACHS + 0.05
		local zappel = 1 + 0.35 * rampe(t, WACHS - 0.14, WACHS) * math.sin(t * 120)
		keim(if kj then basis * C(0, 0, -3.0) * grad(0, 200, 6 * math.sin(t * 14)) else WEG, V(1, zappel, 1) * (0.8 * schwung(kx) + 0.01), if kj then 0 else 1)
		-- Bohnenranke und das große Blatt
		local h = hoehe(t)
		local bj = h > 0.05
		local dick = 0.4 + 0.6 * rampe(h, 0, 14)
		bohne[1](if bj then basis * C(0, -0.5, 0) * grad(0, -260 * h / GIPFEL, 0) else WEG, V(dick, h / 60, dick), if bj then 0 else 1)
		bohne[2](if bj and h > 6 then basis * C(0, -0.5, 0) * grad(0, -260 * h / GIPFEL, 0) else WEG, V(dick, h / 60, dick), if bj and h > 6 then 0 else 1)
		bett(if bj then basis * C(0, h - 0.05, 0) * grad(2 * math.sin(t * 6), 180, 2 * math.sin(t * 5)) else WEG, eins(0.15 + 0.85 * rampe(t, WACHS, WACHS + 0.18)), if bj then 0 else 1)
		if t > SCHLUSS - 0.04 then -- ein Blatt als Sattel
			bett(basis * C(held(t)) * C(0, -0.35, 0) * grad(9, 180, 4 * math.sin(t * 4)), eins(0.60), 0)
		end
	end

	local function zeichneRanken(t: number)
		for i, q in dornen do
			local z = GRIFF + 0.32 + 0.04 * (i % 5)
			local x = schwung(rampe(t, z, z + 0.32)) * (1 - weich(rampe(t, SPUCK, SPUCK + 0.4)))
			local ja = x > 0.02 and t < SONNE
			local a = math.rad(q.a)
			local cf = C(math.sin(a) * q.r, -1, -62 + math.cos(a) * q.r) * grad(0, q.a + 90, 0) * grad(5 * math.sin(t * 4 + q.p), 0, 14 + 7 * math.sin(t * 5 + q.p) + 30 * (1 - math.min(x, 1)))
			q.f(if ja then basis * cf else WEG, V(q.g * (0.4 + 0.6 * x), q.g * math.max(x, 0.02), q.g * (0.4 + 0.6 * x)), if ja then 0 else 1)
		end
	end

	local function zeichneFalle(t: number)
		local k, auf, s = falle(t)
		local da = (t > MAUL - 0.02 and t < FEST - 0.02) or t > KOMMT - 0.05
		local o = k * C(0, 0, 9 * s) * grad(auf * 0.62, 0, 0) * C(0, 0, -9 * s)
		local u = k * C(0, 0, 9 * s) * grad(-auf * 0.38, 0, 0) * C(0, 0, -9 * s)
		local voll = if t > SCHNAPP and t < SPUCK then 1.10 + 0.05 * math.sin(t * 25) else 1
		stelle(oberkiefer, o, eins(s), da)
		stelle(unterkiefer, u, V(s * voll, s * voll, s), da)
		kragen(if da then basis * k * grad(0, 0, 8 * math.sin(t * 5)) else WEG, eins(s), if da then 0 else 1)
		local fuss = if t < FEST then V(0, -3, -96) elseif t < SCHLUSS - 0.04 then V(9, -3, 16) else V(-4, -3, 15)
		local nacken = (k * C(0, 0, 8.5 * s)).Position
		local hinten = (k * C(0, -4 * s, 26 * s)).Position
		bogen(hals, fuss, fuss + V(0, math.max(nacken.Y * 0.9, 6), if t < FEST then -8 else 6), hinten, nacken, 3.0 * s, 2.0 * s, da)
		for i, f in sockel do
			local x = schwung(rampe(t, MAUL + 0.05, MAUL + 0.4))
			if i > 6 or t > FEST then -- Blätter am Sonnenblumenstiel
				x = 0
			end
			local a = 60 * i
			local ja = da and x > 0.02
			f(if ja then basis * C(fuss + V(0, 3.2, 0)) * grad(0, a, 0) * C(0, 0, -3) * grad(-48 + 4 * math.sin(t * 5 + i), 0, 0) else WEG, eins(1.15 * math.max(x, 0.02)), if ja then 0 else 1)
		end
		krater[1](if da then basis * C(fuss + V(0, 3, 0)) else WEG, eins(if t < FEST then 6 else 3.4), if da then 0 else 1)
	end

	local function sonne(t: number): (CFrame, number) -- Kopf der Sonnenblume und ihre Größe
		if t < FEST - 0.02 then
			local x = schwung(rampe(t, SONNE - 0.02, SONNE + 0.36))
			local lad = weich(rampe(t, 8.7, STRAHL - 0.06)) * (1 - rampe(t, STRAHL - 0.06, STRAHL))
			local stoss = math.exp(-math.max(t - STRAHL, 0) * 3) * (if t > STRAHL then 1 else 0)
			return C(V(0, 30 + 58 * x, 26 + 5 * lad + 4 * stoss)) * grad(-7 + 13 * lad, 0, 3 * math.sin(t * 3) + (if t > 8.7 and t < ZU then 1.2 * math.sin(t * 80) else 0)), 1.35
		elseif t < SCHLUSS - 0.04 then
			return C(if t < ZWERG - 0.06 then V(0, 33 + 1.5 * math.sin(t * 10), 34) else V(-20, 27, 40)) * grad(-6, if t < ZWERG - 0.06 then 0 else -14, 6 * math.sin(t * 5)), 1.15
		end
		return C(V(0, 36 + 1.6 * math.sin(t * 6.3), 34)) * grad(-4, 0, 7 * math.sin(t * 4.2)), 1.35
	end
	local function zeichneSonne(t: number)
		local k, s = sonne(t)
		local da = t > SONNE - 0.02
		stelle(scheibe, k, eins(s), da)
		local lid = if (t * 0.9) % 1 > 0.94 then 0.15 else 1
		stelle(gesicht, k, V(s, s * lid, s), da)
		local lad = weich(rampe(t, 8.7, STRAHL - 0.06))
		local offen = if t < 8.7 then 1 elseif t < ZU + 0.4 then 0.4 + 1.5 * lad else 1
		for i, f in mund do
			local ja = da and not (i == 2 and t > 8.8 and t < ZU + 0.4)
			f(if ja then basis * k * C(0, -1.8 * s, -1.95 * s) * C(0, 0, 0) else WEG, V(s * (0.8 + 0.25 * offen), s * offen, s), if ja then 0 else 1)
		end
		for i, f in strahlenblatt do
			local j = if i <= 15 then 0 else 1
			local z = SONNE + 0.22 + 0.012 * (i % 15)
			local x = schwung(rampe(t, z, z + 0.36))
			local puls = if t > 8.7 and t < STRAHL then -26 * lad elseif t < STRAHL + 0.3 and t > STRAHL then 14 else 0
			local cf = k * C(0, 0, (0.5 + 0.7 * j) * s) * grad(0, 0, 24 * i + 12 * j) * C(0, 8.4 * s, 0) * grad(mix(-98, if j == 0 then -12 else 4, x) + puls + 3 * math.sin(t * 6 + i), 0, 0)
			f(if da then basis * cf else WEG, eins(s * (0.55 + 0.45 * math.min(x, 1.1))), if da then 0 else 1)
		end
		local kp = k.Position
		local fuss = V(kp.X, -3, if t < FEST then 46 else kp.Z + 8)
		local nacken = (k * C(0, 0, 5 * s)).Position
		bogen(stiel, fuss, V(fuss.X, kp.Y * 0.5, fuss.Z + 4), nacken + V(0, -6, 12), nacken, 3.4, 2.2, da)
		for i = 7, 10 do
			local n = if i % 2 == 0 then 1 else -1
			local y = kp.Y * (if i <= 8 then 0.36 else 0.58)
			sockel[i](if da then basis * C(fuss.X, y, fuss.Z + 1) * grad(0, -90 * n, 0) * C(0, 0, -2) * grad(-58 + 5 * math.sin(t * 4 + i), 0, 0) else WEG, eins(1.3), if da then 0 else 1)
		end
		-- Aufladen und Strahl
		local quelle = (k * C(0, -1.5 * s, -3 * s)).Position
		local l = if t < STRAHL then lad else math.max(1 - rampe(t, ZU + 0.1, ZU + 0.5), 0)
		glut(basis * quelle, (10 + 30 * l) * (1 + 0.12 * math.sin(t * 60)), if l > 0.02 and t < FEST then 1 - 0.8 * l else 1, 0)
		for i, f in licht do -- Sonnenlicht strömt ins Maul
			local x = (t * 1.9 + i / 40) % 1
			local a = i * 2.39996
			local r = 44 * (1 - x) ^ 1.3
			local ja = t > 8.55 and t < STRAHL - 0.02
			f(basis * (quelle + V(math.sin(a) * r, math.cos(a) * r, -10 * (1 - x))), 1.6 + 1.8 * x, if ja then 1 - 0.9 * huegel(x) else 1, 0)
		end
		local vor_ = rein(rampe(t, STRAHL, ZU)) * 0.7 + 0.3 * rampe(t, STRAHL, ZU)
		local d = (MITTE - quelle).Unit
		local L = (MITTE - quelle).Magnitude * vor_ + (if t > ZU then 420 * rampe(t, ZU, ZU + 0.12) else 0)
		local dick = (1 - weich(rampe(t, ZU + 0.18, ZU + 0.55))) * (1 + 0.10 * math.sin(t * 90))
		local sj = t > STRAHL and t < ZU + 0.55
		for i, f in strahl do
			local r = (if i == 1 then 2.4 else 5.4) * dick
			f(if sj then basis * CFrame.lookAt(quelle + d * L / 2, quelle + d * L) else WEG, V(r, r, math.max(L, 0.1)), if sj then (if i == 1 then 0 else 0.3) else 1)
		end
		for i, f in himmelsblatt do -- eine Blume aus Licht am Himmel
			local aussen = i <= 14
			local x = rampe(t, ZU + (if aussen then 0.03 else 0.09), ZU + 0.85)
			local ja = x > 0 and x < 1
			local a = if aussen then 360 / 14 * i else 36 * i + 18
			local g = (if aussen then 3.6 else 2.2) * raus(math.min(x * 1.6, 1))
			local zur = CFrame.lookAt(MITTE, V(30, 44, 6))
			f(if ja then basis * zur * grad(0, 0, a + 26 * x) * C(0, (if aussen then 15 else 6) * raus(x), if aussen then 0 else -3) * grad(-6, 0, 0) else WEG, eins(g + 0.02), if ja then 0.05 + 0.95 * rampe(x, 0.45, 1) else 1)
		end
	end

	local function zeichneZwerge(t: number)
		local da = t > ZWERG - 0.06 and t < STILL - 0.04
		local s = C(24, 0, 0)
		stelle(beet, s, eins(1), da)
		for i, q in zwerge do
			local an = ZWERG + 0.10 * i
			local f = rampe(t, an - 0.18, an)
			local ja = da and t > an - 0.18
			local e = math.max(t - an, 0)
			local druck = 1 - 0.35 * math.exp(-e * 9) * math.cos(e * 40) * (if e > 0 then 1 else 0)
			local y = 0.7 + 15 * (1 - f * f) + 0.8 * huegel(rampe(t, an, an + 0.14))
			local cf = s * C(-9.6 + 4.8 * (i - 1), y, if i % 2 == 0 then 0.6 else -0.6) * grad(0, 10 * math.sin(e * 6 + i) + 6 * (i - 3), 9 * math.exp(-e * 1.6) * math.sin(e * 22 + i))
			for j, form_ in q do
				if j <= 6 then
					form_(if ja then basis * cf else WEG, V(1.22 / math.max(druck, 0.6) ^ 0.5, 1.22 * druck, 1.22), if ja then 0 else 1)
				else
					local hj = ja and i % 2 == 1
					form_(if hj then basis * cf * C(1.45, 0, -0.85) * grad(0, 0, -4) else WEG, eins(1.15), if hj then 0 else 1)
				end
			end
		end
	end

	local function zeichneMaulwurf(t: number)
		local o = if t < SCHLUSS - 0.04 then MAULWURF else V(14, 0, -3)
		local h = maulwurfhoch(t)
		local da = t > MOLL - 0.35 and h > 0.02
		local huegel_ = schwung(rampe(t, MOLL - 0.35, MOLL - 0.05))
		if t > SCHLUSS - 0.04 then
			huegel_ = schwung(rampe(t, SCHLUSS + 0.3, SCHLUSS + 0.5))
		end
		krater[2](if huegel_ > 0.02 then basis * C(o + V(0, -0.1, 0.1)) else WEG, V(1.5, 1.1 * huegel_ + 0.01, 1.5), if huegel_ > 0.02 then 0 else 1)
		local G = 1.35
		local dreh = 0
		if t < SCHILD - 0.1 then
			dreh = 38 * math.sin(rampe(t, MOLL + 0.22, SCHILD - 0.1) * 6.283)
		elseif t < KOMMT + 0.1 then
			dreh = -16
		elseif t > SCHLUSS then
			dreh = -20 + 10 * math.sin(t * 5)
		end
		local schreck = weich(rampe(t, KOMMT + 0.16, KOMMT + 0.26)) * (if t < SCHLUSS - 0.04 then 1 else 0)
		local cf = C(o + V(0, -3.6 + 4.2 * h, 0)) * grad(16 * schreck, dreh, (if t > SCHLUSS then 5 * math.sin(t * 8) else 0))
		stelle(maulwurf, cf, V(G, G * (1 + 0.10 * schreck), G), da)
		stelle(helm, cf * C(0, (2.35 + 0.5 * schreck) * G, 0.02) * grad(-7, 0, 0), eins(G * 0.98), da)
		for i, f in pfoten do
			local n = if i == 1 then -1 else 1
			local hoch = if i == 2 then weich(rampe(t, SCHILD - 0.08, SCHILD + 0.04)) else 0
			hoch = math.max(hoch, schreck, if t > SCHLUSS then 0.6 + 0.4 * math.sin(t * 10 + i) else 0)
			f(if da then basis * cf * C(1.0 * n * G, 1.5 * G, -0.35 * G) * grad(mix(48, 140, hoch), 0, 22 * n) else WEG, eins(G), if da then 0 else 1)
		end
		-- Das Schild, am Ende wieder ausgespuckt
		local sx = schwung(rampe(t, SCHILD - 0.02, SCHILD + 0.16))
		local sj = t > SCHILD - 0.02 and t < HAPS
		local scf = C(o + V(4.5, -3.0 + 7.4 * sx, 0.2)) * grad(0, -6, -5 + 8 * math.exp(-math.max(t - SCHILD - 0.1, 0) * 6) * math.sin(t * 50))
		local g = 1.0
		if t > RUELPS + 0.02 then
			local x = rampe(t, RUELPS + 0.02, RUELPS + 0.70)
			sj = true
			local ende = V(9.4, 3.8, -5)
			scf = C(V(0, 11, -10):Lerp(ende, x) + V(0, 9 * huegel(x), 0)) * grad(720 * x, -16, 10)
		end
		stelle(schild, scf, eins(g), sj)
		maulschatten(basis * C(o + V(0, 0.25, 0)), 7, if da then 0.55 else 1)
	end

	local function zeichneWorte(t: number)
		local fov = math.rad(cam.FieldOfView)
		local hh = 3 * math.tan(fov / 2)
		local seiten = cam.ViewportSize.X / math.max(cam.ViewportSize.Y, 1)
		for i, f in worte do
			local z = ({ WACHS + 0.12, SCHNAPP + 0.02, MAMPF + 0.06, FEST + 0.20, RUELPS + 0.06, HAPS + 0.02 })[i]
			local d = ({ 0.80, 0.36, 0.56, 0.80, 0.95, 0.50 })[i]
			local x = rampe(t, z, z + 0.07)
			local weg = rampe(t, z + d - 0.05, z + d)
			local ja = eigene and t > z and weg < 1
			local b = math.min(hh * 1.2, hh * seiten * 1.6) * (1 + (if seiten < 1 then 0.12 else 0.5) * (1 - x) + 0.06 * (t - z))
			local wo = ({ V(-0.46, 0.50, 0), V(0.44, 0.50, 0), V(-0.46, 0.48, 0), V(0.42, 0.56, 0), V(-0.46, 0.40, 0), V(-0.44, 0.56, 0) })[i]
			local sx = if seiten < 1 then 0 else wo.X * hh * seiten
			local zittern = if i == 3 then 5 * math.sin(t * 50) else 0
			f(if ja then cam.CFrame * C(sx, wo.Y * hh * (if seiten < 1 then 1.25 else 1), -3) * grad(0, 180, 0) * grad(0, 0, (if i % 2 == 0 then 6 else -5) + zittern) else WEG, b, b * 0.3125, if ja then weg else 1)
		end
	end

	local function zeichneFunken(t: number)
		for i, f in kraenze do
			local z, R = ZU + 0.05 * (i % 3), if i <= 3 then 78 else 48
			local wo: Vector3 = MITTE
			local dauer = 0.6
			if t < ZU then
				z, R, wo, dauer = SPUCK + 0.02 * i, if i <= 2 then 26 else 0, V(0, 40, -72), 0.35
			end
			local x = rampe(t, z, z + dauer)
			local ja = x > 0 and x < 1 and R > 0
			f(if ja then basis * C(wo) * grad(0, i * 47, i * 20) else WEG, eins(R * raus(x) + 0.5), if ja then x ^ 2.2 else 1)
		end
		local a, m, R, H, D, boden = GRIFF + 0.34, V(0, 1, -62), 22, 12, 0.7, true
		for _, e: { any } in { { WACHS, V(0, 0.4, -1), 16, 16, 0.7, true }, { MAUL, V(0, 0, -90), 44, 36, 1.0, true }, { SCHNAPP, V(0, 18, -60), 26, 16, 0.5, false }, { SPUCK, V(0, 38, -72), 20, 16, 0.5, false }, { STRAHL, V(0, 84, 16), 26, 12, 0.35, false }, { ZU, MITTE, 88, 44, 1.2, false }, { FEST + 0.14, V(0, 0.4, 0), 24, 16, 0.8, true }, { MOLL, MAULWURF, 6, 6, 0.5, true }, { HAPS, V(3.6, 5, -8), 9, 7, 0.5, false } } do
			if t >= e[1] then
				a, m, R, H, D, boden = e[1], e[2], e[3], e[4], e[5], e[6] == true
			end
		end
		for i, q in funken do
			local x = rampe(t, a, a + D * q.d)
			local ja = x > 0.004 and x < 0.96 and not (t > ZWERG - 0.06 and t < STILL)
			local function wo(xx: number): Vector3
				local r = R * q.v * raus(xx)
				local y = H * (q.h * 5.2 * xx * (1 - xx) - 0.7 * xx * xx)
				return m + V(math.sin(q.a) * r, if boden then math.max(y, -m.Y + 0.3) else y, math.cos(q.a) * r)
			end
			local p0, p1 = wo(x), wo(x + 0.03)
			local g = q.s * R ^ 0.6 * 0.26
			q.f(if ja then basis * CFrame.lookAt(p0, if (p1 - p0).Magnitude > 0.001 then p1 else p0 + V(0, 0.1, 1)) else WEG, V(g * 0.8, g * 0.8, g * 2.6 * (1 - x)), if ja then rampe(x, 0.7, 1) else 1)
		end
		for i, q in brocken do -- Erde fliegt
			local z, o, r_, h_, g = GRIFF + 0.34, V(0, 0, -62), 20, 9, 0.8
			for _, e: { any } in { { WACHS, V(0, 0, 0), 14, 12, 0.6 }, { MAUL, V(0, 0, -90), 46, 34, 1.9 }, { MOLL - 0.02, MAULWURF, 5, 4.5, 0.30 } } do
				if t >= e[1] then
					z, o, r_, h_, g = e[1], e[2], e[3], e[4], e[5]
				end
			end
			local x = rampe(t, z, z + 0.9 * (0.7 + 0.3 * q.v))
			local ja = x > 0 and x < 1
			local r = r_ * q.v * raus(x)
			q.f(if ja then basis * C(o + V(math.sin(q.a) * r, h_ * q.h * 4.6 * x * (1 - x) - 0.5 * x, math.cos(q.a) * r)) * grad(q.d * x, q.d * x * 0.6, 40 * i) else WEG, eins(q.s * g * (1 - 0.4 * x)), if ja then 0 else 1)
		end
		for i, q in wirbel do -- die Explosion ist ein Meer aus Blütenblättern
			local x = rampe(t, ZU + 0.01, ZU + 0.92)
			local r = 84 * q.v * raus(x)
			local p = MITTE + V(math.sin(q.a) * math.cos(q.e), math.sin(q.e), math.cos(q.a) * math.cos(q.e)) * r + V(0, -16 * x * x, 0)
			local ja = x > 0 and x < 1 and (basis * p - cam.CFrame.Position).Magnitude > 20
			q.f(if ja then basis * C(p) * grad(q.d * x, q.d * x * 0.7, 40 * i) else WEG, eins(q.s * (0.4 + 0.6 * math.min(x * 5, 1))), if ja then 0 else 1)
		end
		for i, q in regen do
			local e = t - FEST + 0.1
			local ja = e > 0 and (t < STILL - 0.04 or t > SCHLUSS)
			local y = (q.y - 9 * e) % 50
			q.f(if ja then basis * C(q.x + 3 * math.sin(t * 2 + q.p), y, q.z + 2 * math.cos(t * 1.7 + q.p)) * grad(q.d * t, q.d * t * 0.7, 40 * i) else WEG, eins(q.s), if ja then 0 else 1)
		end
		for i, q in staub do
			local b, bm2, br, bh, bd = GRIFF + 0.34, V(0, 0.6, -62), 24, 5, 0.6
			for _, e: { any } in { { WACHS, V(0, 0, 0), 18, 6, 0.8 }, { MAUL, V(0, 0, -90), 46, 18, 1.1 }, { SPUCK, V(0, 34, -72), 16, 8, 0.4 }, { FEST + 0.14, V(0, 0, 0), 5, 1, 0.3 }, { MOLL, MAULWURF, 6, 2.4, 0.5 }, { KOMMT + 0.5, MAULWURF, 5, 2, 0.4 } } do
				if t >= e[1] then
					b, bm2, br, bh, bd = e[1], e[2], e[3], e[4], e[5]
				end
			end
			local x = rampe(t, b, b + bd * (0.65 + 0.35 * q.v))
			local ja = x > 0 and x < 1
			local w = (if br > 40 then 0.4 + 0.6 * raus(x) else raus(x)) * br * q.v
			q.f(basis * (bm2 + V(math.sin(q.a) * w, 1 + bh * x * (0.5 + 0.5 * q.v), math.cos(q.a) * w)), q.g * (br / 90 + 0.06) * (0.5 + raus(x)), if ja then mix(0.35, 1, x) else 1, 40 * i + 50 * x)
		end
		for i, q in gas do -- Rülpser
			local x = rampe(t, RUELPS + 0.012 * i, RUELPS + 0.8 + 0.012 * i)
			local ja = x > 0 and x < 1
			local p = V(math.sin(q.a) * 7 * q.v * raus(x), 11 + math.cos(q.a) * 4 * x + 3 * x, -11 - 13 * q.v * raus(x))
			q.f(basis * p, q.g * (0.3 + 0.8 * raus(x)), if ja then 0.2 + 0.8 * x ^ 1.6 else 1, 50 * i + 60 * x)
		end
		for i, f in ringe do
			local z = ({ GRIFF + 0.34, GRIFF + 0.44, WACHS, WACHS + 0.12, MAUL, MAUL + 0.12, FEST + 0.14, FEST + 0.30 })[i]
			local g = ({ 70, 50, 70, 50, 140, 100, 170, 120 })[i]
			local wo = if i <= 2 then V(0, 0, -62) elseif i == 5 or i == 6 then V(0, 0, -90) else V(0, 0, 0)
			local x = rampe(t, z, z + (if g > 100 then 0.8 else 0.5))
			local ja = x > 0 and x < 1
			f(basis * C(wo + V(0, 0.4 + 0.05 * i, 0)), g * raus(x) + 2, if ja then 0.1 + 0.9 * x else 1)
		end
		local k: number, bo: Vector3, bg: number = 0, V(0, 0, 0), 0
		for _, e: { any } in { { GRIFF + 0.34, V(0, 3, -62), 22, 9 }, { WACHS, V(0, 2, -2), 12, 10 }, { MAUL, V(0, 6, -88), 30, 9 }, { SCHNAPP, V(0, 18, -58), 18, 12 }, { SPUCK, V(0, 38, -70), 16, 10 }, { STRAHL, V(0, 86, 16), 26, 12 }, { ZU, MITTE, 62, 8 }, { FEST + 0.14, V(0, 2, 0), 9, 10 }, { HAPS, V(3.6, 5, -9), 9, 12 } } do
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
			local w = math.rad(72 * i)
			local da = t < SCHNAPP or (t > SPUCK and t < ZU + 0.06)
			local cf = s
			local heb = 3.6 * weich(rampe(t, GRIFF + 0.5, GRIFF + 0.95))
			local zappel = C(0, heb + 0.4 * math.sin(t * 6 + i), 0) * s * grad(6 * math.sin(t * 23 + i), 0, 10 * math.sin(t * 19 + i * 2))
			local maul_ = V(4.5 * math.sin(w), 17 + 2 * math.cos(w * 2), -61 + 4 * math.cos(w))
			local oben_ = MITTE + V(9 * math.sin(w + t * 1.6), 5 * math.sin(t * 4 + i), 9 * math.cos(w + t * 1.6))
			if t < GRIFF + 0.34 then
				cf = s
			elseif t < SCHNAPP - 0.42 then
				cf = zappel
			elseif t < SPUCK then -- hochgeworfen, direkt ins Maul
				local x = rampe(t, SCHNAPP - 0.42, SCHNAPP)
				cf = C(zappel.Position:Lerp(maul_, raus(x)) + V(0, 7 * huegel(x), 0)) * grad(500 * x, 60 * i, 200 * x)
			else
				local x = rampe(t, SPUCK, SPUCK + 0.52)
				cf = C(V(0, 36, -72):Lerp(oben_, raus(x))) * grad(900 * raus(x) + 130 * t, 80 * i, 260 * x + 40 * t)
			end
			local rj = t > GRIFF + 0.34 and t < SCHNAPP - 0.30
			local rx_ = schwung(rampe(t, GRIFF + 0.36 + 0.04 * i, GRIFF + 0.78 + 0.04 * i))
			local los = rampe(t, SCHNAPP - 0.42, SCHNAPP - 0.30)
			wickel[i](if rj then basis * C(s.X, 0, s.Z) * C(0, 0, 0) * grad(0, 40 * i + 300 * rx_, 0) else WEG, V(0.95 + 0.5 * los, math.max(rx_, 0.02) * (1.32 - 0.7 * los), 0.95 + 0.5 * los), if rj then 0 else 1)
			for _, q in k.teile do
				local kopie: BasePart, orig: BasePart, rel: CFrame = q[2], q[1], q[3]
				kopie.Transparency = if da then orig.Transparency else 1
				if da then
					kopie.CFrame = welt * cf * rel
				end
			end
			k.schatten(welt * C(s.X, 0.4, s.Z), 5, if t > GRIFF and t < SCHNAPP - 0.3 then 0.5 else 1)
		end
	end

	local function zeichne(t: number)
		local ort = held(t)
		if eigene then
			local hochkant = cam.ViewportSize.X < cam.ViewportSize.Y
			cam.CameraType = Enum.CameraType.Scriptable
			local lage, fov = kamera(t, hochkant, nil)
			if t >= WACHS - 0.02 and t < MAUL - 0.04 then -- kreist mit der Bohnenranke nach oben
				local x = rampe(t, WACHS, MAUL - 0.04)
				local a = math.rad(mix(205, 130, weich(x)))
				local weit = (if hochkant then 27 else 21) - 3 * x
				local b2 = ort + V(0, 3.4, 0)
				local auge = b2 + V(math.sin(a) * weit, mix(-1.0, 6.5, x), math.cos(a) * weit)
				lage = CFrame.lookAt(V(auge.X, math.max(auge.Y - 9 * huegel(x), 1.4), auge.Z), b2 + V(0, -1.4, 0))
				fov = mix(72, 66, x)
			end
			cam.CFrame = basis * lage
			cam.FieldOfView = fov
			zeigeGegner(t < GRIFF)
		end
		posiere(gelenke, t, ort, lenkung(t))
		local wurzel = char:FindFirstChild("HumanoidRootPart") :: BasePart
		local rechts = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or wurzel) :: BasePart
		local kopfT = (char:FindFirstChild("Head") or wurzel) :: BasePart
		zeichneWelt(t, cam.CFrame.Position)
		zeichneRanken(t)
		zeichneFalle(t)
		zeichneSonne(t)
		zeichnePuppen(t)
		zeichneZwerge(t)
		zeichneMaulwurf(t)
		zeichneHeld(t, kopfT.CFrame, rechts.CFrame * V(0, if rechts.Name == "Right Arm" then -0.95 else -0.1, 0))
		zeichneWorte(t)
		zeichneFunken(t)
		schatten(basis * C(ort.X, (if t < FEST - 0.02 then hoehe(t) else 0) + 0.3, ort.Z), 6, if t < SCHLUSS - 0.04 and not (t > WACHS and t < FEST) then 0.45 else 1)

		if eigene and cc then
			if mitBuehne then
				local dunkel = weich(rampe(t, 8.6, STRAHL - 0.1)) * (1 - rampe(t, STRAHL, STRAHL + 0.1)) -- die Blume zieht das Licht an sich
				local k = kraft(t, { STRAHL, ZU }, 3)
				Lighting.Brightness = 2.3 - 0.9 * dunkel + 0.3 * math.min(k, 1)
				Lighting.Ambient = RGB(136, 142, 140):Lerp(RGB(96, 90, 120), dunkel)
				Lighting.OutdoorAmbient = RGB(136, 142, 140):Lerp(RGB(96, 90, 120), dunkel)
				Lighting.ColorShift_Top = RGB(44, 36, 12)
				Lighting.FogColor = RGB(206, 238, 236)
				Lighting.FogStart, Lighting.FogEnd = 220, 2600
			end
			local hell, kontrast, satt = -0.03, 0.2, 0.18
			local ton = Color3.new(1, 1, 1)
			local duester = weich(rampe(t, 8.6, STRAHL - 0.1)) * (1 - weich(rampe(t, ZU + 0.25, ZU + 0.75)))
			hell -= 0.17 * duester
			satt += 0.2 * duester
			for _, b: { number } in { { WACHS, 0.05, 8 }, { SCHNAPP, 0.05, 9 }, { STRAHL, 0.03, 9 }, { ZU, 0.08, 6 }, { FEST + 0.14, 0.05, 6 } } do
				if t >= b[1] then
					hell += b[2] * math.exp(-(t - b[1]) * b[3])
				end
			end
			for _, b: { any } in { { SCHNAPP, RGB(255, 210, 236) }, { STRAHL, RGB(255, 250, 200) }, { ZU, RGB(255, 246, 190) } } do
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
	local name = "Bluetenzorn" .. tostring(start)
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
			warn("Bluetenzorn:", fehler)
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
		warn("Bluetenzorn konnte die Modelle nicht bauen:", fehler)
		warn("In Studio: Experience Settings > Security > 'Allow Mesh / Image APIs' einschalten.")
	end
end)

-- Taste, Controller (L3) und Knopf auf dem Handy
ContextActionService:BindAction("Bluetenzorn", function(_, status)
	if status == Enum.UserInputState.Begin and zustand == "bereit" then
		remote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, CFG.TASTE)
ContextActionService:SetTitle("Bluetenzorn", "Gießkanne")
