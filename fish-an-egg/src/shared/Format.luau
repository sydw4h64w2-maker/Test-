--!strict
-- Zahlen-Darstellung (deutsch: Komma als Dezimaltrenner, Punkt als Tausendertrenner)
local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

function Format.Short(value: number): string
	if value ~= value then
		return "0"
	end
	if value < 1000 then
		-- unter 10 zwei Nachkommastellen (Multiplikatoren wie x1,35), darüber eine
		local digits = if value < 10 then 2 else 1
		local rounded = math.floor(value * 10 ^ digits + 1e-6) / 10 ^ digits
		local text = string.format(`%.{digits}f`, rounded):gsub("0+$", ""):gsub("%.$", "")
		return (text:gsub("%.", ","))
	end
	local tier = math.floor(math.log10(value) / 3)
	if value / 1000 ^ tier >= 1000 then
		tier += 1
	elseif value / 1000 ^ tier < 1 then
		tier -= 1
	end
	if tier >= #SUFFIXES then
		return (string.format("%.2e", value):gsub("%.", ","))
	end
	-- abrunden, damit nie mehr angezeigt wird, als man hat
	local scaled = math.floor(value / 1000 ^ tier * 100 + 1e-6) / 100
	local text = string.format("%.2f", scaled):gsub("0+$", ""):gsub("%.$", "")
	return (text:gsub("%.", ",")) .. SUFFIXES[tier + 1]
end

function Format.Money(value: number): string
	return "$" .. Format.Short(value)
end

-- 100000000 -> "100.000.000"
function Format.Grouped(value: number): string
	local text = string.format("%.0f", value)
	local grouped = text:reverse():gsub("(%d%d%d)", "%1."):reverse()
	return (grouped:gsub("^%.", ""))
end

-- 0.00000001 -> "1 zu 100.000.000"; bei häufigen Dingen mit einer Nachkommastelle
function Format.Odds(chance: number): string
	local oneIn = 1 / chance
	if oneIn < 100 and math.abs(oneIn - math.round(oneIn)) > 0.05 then
		return "1 zu " .. (string.format("%.1f", oneIn):gsub("%.", ","))
	end
	return "1 zu " .. Format.Grouped(math.round(oneIn))
end

function Format.Time(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	if seconds >= 3600 then
		return string.format("%d:%02d:%02d", seconds // 3600, seconds % 3600 // 60, seconds % 60)
	end
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return Format
