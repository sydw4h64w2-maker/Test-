--!strict
-- Bausteine, die sich Gehege (PenShapes) und Teiche (PondShapes) teilen.
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt

local Kit = {}

local vec, rgb, at = Vector3.new, Color3.fromRGB, CFrame.new
local rot, shade = Sculpt.Rot, Sculpt.Shade

-- Achteckige Säule oder Scheibe, Mitte bei `frame`
function Kit.Drum(v: S, frame: CFrame, radius: number, height: number, color: Color3, neon: boolean?)
	for turn = 0, 3 do
		v:Box(vec(radius * 2, height + turn * 0.006, radius * 0.83), frame * rot(0, turn * 45, 0), color, neon)
	end
end

-- Kegel aus gestapelten Achtecken, Fuss bei `frame`
function Kit.Cone(v: S, frame: CFrame, radius: number, height: number, steps: number, color: (index: number) -> Color3, neon: boolean?)
	for index = 0, steps - 1 do
		local h = height / steps
		Kit.Drum(v, frame * at(0, h * (index + 0.5), 0), radius * (1 - index / steps) + 0.12, h * 1.02, color(index), neon)
	end
end

-- Schnur, Seil oder Balken zwischen zwei Punkten
function Kit.Beam(v: S, from: Vector3, to: Vector3, thick: number, color: Color3, neon: boolean?)
	v:Box(vec(thick, (to - from).Magnitude + thick * 0.5, thick), Sculpt.Along((from + to) / 2, to - from), color, neon)
end

-- durchhängendes Seil
function Kit.Rope(v: S, from: Vector3, to: Vector3, sag: number, count: number, each: (from: Vector3, to: Vector3, index: number) -> ())
	local last = from
	for index = 1, count do
		local t = index / count
		local spot = from:Lerp(to, t) - vec(0, math.sin(t * math.pi) * sag, 0)
		each(last, spot, index)
		last = spot
	end
end

-- Blume auf Höhe des Bodens `ground` (Gehegeboden: 0.6)
function Kit.Flower(v: S, x: number, z: number, height: number, color: Color3, ground: number?)
	local y = ground or 0.6
	v:Put(0.16, height, 0.16, x, y + height / 2, z, rgb(70, 160, 60))
	v:Put(0.72, 0.18, 0.28, x, y + 0.05 + height, z, color)
	v:Put(0.28, 0.2, 0.72, x, y + 0.05 + height, z, shade(color, 0.15))
	v:Put(0.26, 0.3, 0.26, x, y + 0.1 + height, z, rgb(255, 220, 70))
end

-- Wechselt in eine feste Gruppe; jede wird später zu einem eigenen Bauteil
function Kit.Group(v: S, name: string)
	v:Group(name)
	if v.Current.Name ~= name then
		v:Group(name, at(0, 0, 0))
	end
end

-- Stellen auf einem Kreis; -Z des Rahmens zeigt nach aussen, 0 Grad ist vorne
function Kit.Ring(count: number, radius: number, y: number, build: (frame: CFrame, index: number) -> (), from: number?, to: number?)
	local first, last = from or 0, to or 360
	for index = 0, count - 1 do
		local share = if to then index / math.max(1, count - 1) else index / count
		build(rot(0, first + (last - first) * share, 0) * at(0, y, -radius), index)
	end
end

return Kit
