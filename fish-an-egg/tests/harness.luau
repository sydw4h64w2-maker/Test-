-- Lädt die Spiel-Module ausserhalb von Roblox (Lune) mit nachgebauter Umgebung.
-- Instanzen, CFrames, Enums usw. sind echte Roblox-Typen aus der Lune-Bibliothek,
-- d. h. falsche Eigenschaftsnamen oder -typen schlagen hier genauso fehl wie in Studio.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local Harness = {}

-- Methoden, die Lune nicht mitbringt
roblox.implementMethod("PVInstance", "PivotTo", function(model, target)
	local delta = target * model.PrimaryPart.CFrame:Inverse()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = delta * part.CFrame
		end
	end
end)

-- Ordnerstruktur -> Skript-Baum wie bei Rojo
local function tree(path: string, name: string, parent: any)
	local node = { Name = name, Parent = parent, Children = {}, Path = nil :: string? }
	if fs.isDir(path) then
		for _, entry in fs.readDir(path) do
			local child = `{path}/{entry}`
			local base = entry:gsub("%.luau$", ""):gsub("%.server$", ""):gsub("%.client$", "")
			if base == "init" then
				node.Path = child
			elseif fs.isDir(child) or entry:match("%.luau$") then
				node.Children[base] = tree(child, base, node)
			end
		end
	else
		node.Path = path
	end
	return setmetatable(node, {
		__index = function(self, key)
			if key == "WaitForChild" or key == "FindFirstChild" then
				return function(_, childName)
					return self.Children[childName]
				end
			end
			return rawget(self, "Children")[key] or error(`{key} ist kein Kind von {name}`)
		end,
	})
end

function Harness.signal()
	local listeners = {}
	local signal = {}
	function signal:Connect(callback)
		listeners[callback] = true
		return {
			Disconnect = function()
				listeners[callback] = nil
			end,
		}
	end
	function signal:Once(callback)
		local connection
		connection = signal:Connect(function(...)
			connection.Disconnect()
			callback(...)
		end)
		return connection
	end
	function signal:Fire(...)
		for callback in table.clone(listeners) do
			task.spawn(callback, ...)
		end
	end
	function signal:Wait()
		local thread = coroutine.running()
		signal:Once(function(...)
			task.spawn(thread, ...)
		end)
		return coroutine.yield()
	end
	return signal
end

-- Deterministischer Ersatz für Roblox' Random
local RandomMock = {}
RandomMock.__index = RandomMock
function RandomMock.new(seed: number?)
	return setmetatable({ state = (seed or math.random(1, 2 ^ 30)) % 2147483647 + 1 }, RandomMock)
end
function RandomMock:NextNumber(low: number?, high: number?)
	-- zwei Lehmer-Schritte für ausreichend feine Auflösung
	self.state = self.state * 48271 % 2147483647
	local a = self.state
	self.state = self.state * 48271 % 2147483647
	local value = (a + self.state / 2147483647) / 2147483648
	return (low or 0) + value * ((high or 1) - (low or 0))
end
function RandomMock:NextInteger(low: number, high: number)
	return math.min(high, low + math.floor(self:NextNumber() * (high - low + 1)))
end
Harness.Random = RandomMock

-- Ereignisse, die Lune-Instanzen nicht kennen: je Instanz ein eigenes Signal
local signals = {}
local nextId = 0
local function signalOf(instance, name)
	local id = instance:GetAttribute("TestId")
	if not id then
		nextId += 1
		id = nextId
		instance:SetAttribute("TestId", id)
	end
	local key = `{id}/{name}`
	signals[key] = signals[key] or Harness.signal()
	return signals[key]
end
Harness.SignalOf = signalOf
for class, names in {
	GuiObject = { "MouseEnter", "MouseLeave" }, GuiButton = { "Activated" }, TextBox = { "FocusLost" },
	ProximityPrompt = { "Triggered" }, Player = { "CharacterAppearanceLoaded" },
} do
	for _, name in names do
		roblox.implementProperty(class, name, function(instance)
			return signalOf(instance, name)
		end)
	end
end
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(instance, property)
	return signalOf(instance, "Changed" .. property)
end)
roblox.implementMethod("Instance", "WaitForChild", function(instance, name)
	return instance:FindFirstChild(name)
end)
roblox.implementMethod("Sound", "Play", function() end)
roblox.implementMethod("ParticleEmitter", "Emit", function() end)
roblox.implementMethod("Model", "ScaleTo", function(model, scale) model:SetAttribute("TestScale", scale) end)
roblox.implementMethod("Humanoid", "ChangeState", function() end)
roblox.implementMethod("PVInstance", "GetPivot", function(model)
	return if model:IsA("Model") then model.PrimaryPart.CFrame else model.CFrame
end)

-- Netzwerk ohne Roblox: verbindet Server- und Client-Umgebung direkt
function Harness.network(player)
	local server = { Functions = {}, Events = {} }
	local client = { Functions = {}, Events = {} }
	local log = {}
	setmetatable(server.Functions, { __index = function(self, name)
		rawset(self, name, {})
		return rawget(self, name)
	end })
	setmetatable(client.Functions, { __index = function(_, name)
		return { InvokeServer = function(_, ...)
			return server.Functions[name].OnServerInvoke(player, ...)
		end }
	end })
	local events = {}
	local function event(name)
		events[name] = events[name] or Harness.signal()
		return events[name]
	end
	setmetatable(server.Events, { __index = function(_, name)
		return {
			FireClient = function(_, _, ...)
				table.insert(log, { name, ... })
				event(name):Fire(...)
			end,
			FireAllClients = function(_, ...)
				table.insert(log, { name, ... })
				event(name):Fire(...)
			end,
		}
	end })
	setmetatable(client.Events, { __index = function(_, name)
		return { OnClientEvent = event(name) }
	end })
	return server, client, log
end

function Harness.new(services: { [string]: any }, globals: { [string]: any }?)
	local shared = tree("src/shared", "Shared", nil)
	local cache = {}
	local env
	local function load(node)
		local source = fs.readFile(node.Path)
		local scope = table.clone(env)
		scope.script = node
		return luau.load(source, { debugName = node.Path, environment = scope, injectGlobals = false })
	end
	local closers = {}
	env = {
		require = function(node)
			if not cache[node] then
				cache[node] = { load(node)() }
			end
			return cache[node][1]
		end,
		game = setmetatable({
			GetService = function(_, name)
				return services[name] or error("Service fehlt im Test: " .. name)
			end,
			JobId = "test",
			BindToClose = function(_, callback) table.insert(closers, callback) end,
		}, { __index = services }),
		workspace = services.Workspace,
		task = task,
		Random = RandomMock,
		math = math, string = string, table = table, coroutine = coroutine, os = os, utf8 = utf8, bit32 = bit32, buffer = buffer,
		assert = assert, error = error, pcall = pcall, xpcall = xpcall, select = select, type = type, tostring = tostring,
		tonumber = tonumber, pairs = pairs, ipairs = ipairs, next = next, unpack = unpack, rawget = rawget, rawset = rawset,
		setmetatable = setmetatable, getmetatable = getmetatable, typeof = roblox.typeof or typeof, print = print, warn = warn,
	}
	for name, value in roblox do
		if env[name] == nil then
			env[name] = value
		end
	end
	-- Lunes lookAt spiegelt die Z-Achse; korrekt wie in Roblox nachgebaut
	local function lookAt(from, to, up)
		local back = (from - to).Unit
		local right = (up or roblox.Vector3.yAxis):Cross(back).Unit
		return roblox.CFrame.fromMatrix(from, right, back:Cross(right), back)
	end
	env.CFrame = setmetatable({ lookAt = lookAt }, { __index = roblox.CFrame })
	for name, value in globals or {} do
		env[name] = value
	end
	services.ReplicatedStorage = services.ReplicatedStorage
		or {
			Shared = shared,
			WaitForChild = function(_, name) return if name == "Shared" then shared else nil end,
			FindFirstChild = function() return nil end,
		}
	return {
		Shared = shared,
		Tree = function(path, name)
			return tree(path, name, nil)
		end,
		Require = env.require,
		Run = function(node)
			return load(node)()
		end,
		Mock = function(node, value)
			cache[node] = { value }
		end,
		Env = env,
		Closers = closers,
	}
end

return Harness
