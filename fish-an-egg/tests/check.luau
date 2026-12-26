-- Kleines Test-Gerüst: test(name, fn), equal, near, finish
local process = require("@lune/process")

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, err = pcall(body)
	if ok then
		passed += 1
		print("  ok    " .. name)
	else
		failed += 1
		print("  FEHLER " .. name .. "\n        " .. tostring(err))
	end
end
local function equal(a, b, what: string?)
	if a ~= b then
		error(`{what or "Wert"}: erwartet {b}, erhalten {a}`, 2)
	end
end
local function near(a: number, b: number, tolerance: number, what: string?)
	if math.abs(a - b) > tolerance then
		error(`{what or "Wert"}: erwartet ~{b}, erhalten {a}`, 2)
	end
end

return {
	test = test,
	equal = equal,
	near = near,
	finish = function()
		print(`\n{passed} bestanden, {failed} fehlgeschlagen`)
		process.exit(if failed == 0 then 0 else 1)
	end,
}
