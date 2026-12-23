--[[
	Headless test bench. Runs the real scripts out of the built .rbxlx (env PLACE, default Steal_A_Goober.rbxlx).

	What is real:   every Script / ModuleScript, the instance tree, attributes, CFrame maths.
	What is faked:  engine services (DataStore, RunService, Players, physics, input, rendering, network).
	So it proves game logic, not rendering, physics, replication or device performance.

	Several servers can run side by side on one virtual clock and share one fake DataStore.
	Errors in ANY script thread are collected in H.errors and fail the run.
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Instance, Vector3, CFrame, Enum = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Enum

local H: any = { errors = {}, warnings = {}, time = 100000, moved = 0, pivots = 0, client = nil }
H.placePath = process.env.PLACE or "Steal_A_Goober.rbxlx"
local servers: { any } = {}
local dead: { any } = {}

-- ───────────────────────────── threads on a virtual clock
local timers: { any } = {}

local function resume(co: thread, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		table.insert(H.errors, tostring(err))
	end
end

function H.spawn(fn: any, ...)
	local co = if type(fn) == "thread" then fn else coroutine.create(fn)
	resume(co, ...)
	return co
end

-- `server` = the process this thread belongs to; its threads disappear with it
function H.wait(seconds: number?, server: any?): number
	local start = H.time
	table.insert(timers, { at = start + math.max(seconds or 0, 0.001), co = coroutine.running(), server = server })
	coroutine.yield()
	return H.time - start
end

function H.delay(seconds: number, fn: any, ...)
	local args = table.pack(...)
	table.insert(timers, { at = H.time + seconds, fn = function()
		fn(table.unpack(args, 1, args.n))
	end })
end

local task = {
	spawn = H.spawn,
	defer = H.spawn,
	wait = H.wait,
	delay = H.delay,
	cancel = function(co)
		for index, timer in timers do
			if timer.co == co then
				table.remove(timers, index)
				break
			end
		end
	end,
}

-- ───────────────────────────── signals
local function createSignal()
	local signal: any = { listeners = {} }
	function signal:Connect(fn)
		local connection: any = { Connected = true, fn = fn }
		function connection:Disconnect()
			if connection.Connected then
				connection.Connected = false
				local index = table.find(signal.listeners, connection)
				if index then
					table.remove(signal.listeners, index)
				end
			end
		end
		table.insert(signal.listeners, connection)
		return connection
	end
	function signal:Once(fn)
		local connection
		connection = signal:Connect(function(...)
			connection:Disconnect()
			fn(...)
		end)
		return connection
	end
	function signal:Fire(...)
		for _, connection in table.clone(signal.listeners) do
			if connection.Connected then
				H.spawn(connection.fn, ...)
			end
		end
	end
	return signal
end

-- lune hands out a new wrapper object per access, so instances are identified through a hidden attribute
local nextId = 0
local function idOf(instance: any): string
	local ok, id = pcall(instance.GetAttribute, instance, "__simId")
	if ok and id then
		return id
	end
	nextId += 1
	pcall(instance.SetAttribute, instance, "__simId", "s" .. nextId)
	return "s" .. nextId
end

local signals: { [string]: { [string]: any } } = {}
local owners: { [string]: any } = {}
local function signalOf(instance: any, name: string)
	local id = idOf(instance)
	signals[id] = signals[id] or {}
	owners[id] = instance
	signals[id][name] = signals[id][name] or createSignal()
	return signals[id][name]
end
H.signalOf = signalOf

local attributeWatch, childWatch = {}, {}

local function watchChildren(instance: any)
	local id = idOf(instance)
	if not childWatch[id] then
		local known = {}
		for _, child in instance:GetChildren() do
			known[idOf(child)] = child
		end
		childWatch[id] = { instance = instance, known = known, added = createSignal(), removed = createSignal() }
	end
	return childWatch[id]
end

local function pump()
	for key, watch in table.clone(attributeWatch) do
		local ok, value = pcall(watch.instance.GetAttribute, watch.instance, watch.name)
		if not ok then
			attributeWatch[key] = nil
		elseif value ~= watch.last then
			watch.last = value
			watch.signal:Fire()
		end
	end
	for key, watch in table.clone(childWatch) do
		local ok, children = pcall(watch.instance.GetChildren, watch.instance)
		if not ok then
			childWatch[key] = nil
			continue
		end
		local present = {}
		for _, child in children do
			local id = idOf(child)
			present[id] = true
			if not watch.known[id] then
				watch.known[id] = child
				watch.added:Fire(child)
			end
		end
		for id, child in table.clone(watch.known) do
			if not present[id] then
				watch.known[id] = nil
				watch.removed:Fire(child)
			end
		end
	end
end
H.pump = pump

-- ───────────────────────────── engine members missing in lune
local method, property = roblox.implementMethod, roblox.implementProperty

method("Instance", "WaitForChild", function(self, name, timeout)
	local limit = H.time + (timeout or 20)
	while true do
		local found = self:FindFirstChild(name)
		if found then
			return found
		elseif H.time >= limit then
			if timeout then
				return nil
			end
			error("Infinite yield possible: " .. self:GetFullName() .. ":WaitForChild(" .. tostring(name) .. ")")
		end
		H.wait(0.1)
	end
end)
method("Instance", "GetAttributeChangedSignal", function(self, name)
	local key = idOf(self) .. "|" .. name
	attributeWatch[key] = attributeWatch[key]
		or { instance = self, name = name, last = self:GetAttribute(name), signal = createSignal() }
	return attributeWatch[key].signal
end)
method("Instance", "GetPropertyChangedSignal", function(self, name)
	return signalOf(self, "property " .. name)
end)
property("Instance", "ChildAdded", function(self)
	return watchChildren(self).added
end)
property("Instance", "ChildRemoved", function(self)
	return watchChildren(self).removed
end)
for class, names in {
	Instance = { "DescendantAdded", "Destroying" },
	BasePart = { "Touched" },
	Humanoid = { "Died" },
	Player = { "CharacterAdded" },
	Players = { "PlayerAdded", "PlayerRemoving" },
	RemoteEvent = { "OnClientEvent" },
	GuiObject = { "Activated", "MouseEnter", "MouseLeave", "MouseButton1Down", "MouseButton1Up", "InputBegan", "InputEnded" },
	ProximityPrompt = { "PromptButtonHoldBegan", "PromptButtonHoldEnded", "PromptHidden", "Triggered" },
	ProximityPromptService = { "PromptShown" },
} do
	for _, name in names do
		property(class, name, function(self)
			return signalOf(self, name)
		end)
	end
end
method("ProximityPrompt", "InputHoldBegin", function(self)
	signalOf(self, "PromptButtonHoldBegan"):Fire()
end)
method("ProximityPrompt", "InputHoldEnd", function(self)
	signalOf(self, "PromptButtonHoldEnded"):Fire()
end)

local function pivotOf(self: any)
	if self:IsA("BasePart") then
		return self.CFrame
	end
	return if self.PrimaryPart then self.PrimaryPart.CFrame else CFrame.new()
end
local function setCFrame(part: any, cframe: any)
	part.CFrame = cframe
	part.Position = cframe.Position
end
method("PVInstance", "GetPivot", pivotOf)
method("PVInstance", "PivotTo", function(self, target)
	H.pivots += 1
	if self:IsA("BasePart") then
		setCFrame(self, target)
		return
	end
	local delta = target * pivotOf(self):Inverse()
	for _, part in self:GetDescendants() do
		if part:IsA("BasePart") then
			H.moved += 1
			setCFrame(part, delta * part.CFrame)
		end
	end
end)
-- Open connections of all signals. The engine disconnects everything on destroyed instances, so do we.
function H.connections(server: any): (number, { [string]: number })
	local count, names = 0, {}
	for id, instance in owners do
		if not pcall(instance.GetAttribute, instance, "__simId") then
			signals[id], owners[id] = nil, nil
		end
	end
	for _, signal in server.run do
		count += if type(signal) == "table" and signal.listeners then #signal.listeners else 0
	end
	for id, list in signals do
		for name, signal in list do
			count += #signal.listeners
			local label = owners[id].ClassName .. "." .. name
			names[label] = (names[label] or 0) + #signal.listeners
		end
	end
	for _, watch in attributeWatch do
		count += #watch.signal.listeners
	end
	for _, watch in childWatch do
		count += #watch.added.listeners + #watch.removed.listeners
	end
	return count, names
end

local velocities = {}
property("BasePart", "AssemblyLinearVelocity", function(self)
	return velocities[idOf(self)] or Vector3.zero
end, function(self, value)
	velocities[idOf(self)] = value
end)

property("Workspace", "Terrain", function(self)
	return self:FindFirstChildOfClass("Terrain")
end)
method("Workspace", "GetServerTimeNow", function()
	return H.time
end)
method("Workspace", "BulkMoveTo", function(_, parts, cframes)
	assert(#parts == #cframes, "BulkMoveTo needs lists of equal length")
	H.moved += #parts
	for index, part in parts do
		part.CFrame = cframes[index]
	end
end)
for class, names in {
	Sound = { "Play", "Stop" },
	ParticleEmitter = { "Emit" },
	Humanoid = { "ChangeState", "EquipTool", "UnequipTools" },
	StarterGui = { "SetCoreGuiEnabled" },
} do
	for _, name in names do
		method(class, name, function() end)
	end
end
method("HttpService", "GenerateGUID", function()
	nextId += 1
	return "guid-" .. nextId
end)
method("HttpService", "JSONEncode", function(_, value)
	return serde.encode("json", value)
end)
method("HttpService", "JSONDecode", function(_, text)
	return serde.decode("json", text)
end)

-- remotes
local handlers = {}
property("RemoteFunction", "OnServerInvoke", function(self)
	return handlers[idOf(self)]
end, function(self, fn)
	handlers[idOf(self)] = fn
end)
method("RemoteFunction", "InvokeServer", function(self, ...)
	return H.client:call(H.client.localPlayer, self.Name, ...)
end)
method("RemoteEvent", "FireClient", function(self, target, ...)
	if H.client and target == H.client.localPlayer then
		signalOf(self, "OnClientEvent"):Fire(...)
	end
end)
method("RemoteEvent", "FireAllClients", function(self, ...)
	signalOf(self, "OnClientEvent"):Fire(...)
end)

-- players
local function serverOf(instance: any): any
	for _, server in servers do
		for _, player in server.online do
			if player == instance then
				return server
			end
		end
	end
	return nil
end
method("Players", "GetPlayers", function(self)
	for _, server in servers do
		if server.players == self then
			return table.clone(server.online)
		end
	end
	return {}
end)
method("Players", "GetPlayerByUserId", function(self, userId)
	for _, player in self:GetPlayers() do
		if player.UserId == userId then
			return player
		end
	end
	return nil
end)
method("Player", "Kick", function(self, message)
	local server = serverOf(self)
	if server then
		server.kicked[self.UserId] = message
		H.delay(0.05, function()
			server:leave(self)
		end)
	end
end)
method("Player", "LoadCharacterAsync", function(self)
	local server = serverOf(self)
	assert(server, "LoadCharacterAsync on a player that left")
	local okOld, old = pcall(function()
		return self.Character
	end)
	if okOld and old then
		old:Destroy()
	end
	if not self:FindFirstChild("PlayerGui") then
		local gui = Instance.new("PlayerGui")
		gui.Name = "PlayerGui"
		for _, child in server.place:GetService("StarterGui"):GetChildren() do
			child:Clone().Parent = gui
		end
		gui.Parent = self
	end
	local backpack = self:FindFirstChildOfClass("Backpack")
	if backpack then
		backpack:Destroy()
	end
	backpack = Instance.new("Backpack")
	backpack.Name = "Backpack"
	backpack.Parent = self

	-- documented rule: RespawnLocation is ignored unless it is neutral (nobody has a team here)
	local okSpawn, spawn = pcall(function()
		return self.RespawnLocation
	end)
	local cframe = CFrame.new(0, 100, 0)
	if okSpawn and spawn and spawn.Neutral then
		cframe = spawn.CFrame * CFrame.new(0, 3, 0)
	end
	local character = Instance.new("Model")
	character.Name = self.Name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	setCFrame(root, cframe)
	root.Parent = character
	character.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.Health = 100
	humanoid.Parent = character
	character.Parent = server.workspace
	self.Character = character
	signalOf(self, "CharacterAdded"):Fire(character)
end)

-- ───────────────────────────── fake DataStore with latency, failures, conflicts and lost replies
function H.newStore(): any
	return {
		data = {}, log = {}, calls = 0, latency = 0.2, failures = 0, outage = false, loseReplies = 0, conflicts = 0,
		keyCooldown = 0, -- seconds between writes to one key (older Roblox rule, switched on in some tests)
		lastWrite = {},
	}
end

-- Server limit from the Roblox documentation: 60 + 40 x players requests per minute and request type, a queue of
-- 30 waiting requests, everything beyond that is dropped with an error.
local function throttle(server: any, kind: string)
	local budget = server.budgets[kind]
	local function refill()
		local rate = 60 + 40 * #server.online
		budget.tokens = math.min(rate, budget.tokens + (H.time - budget.at) * rate / 60)
		budget.at = H.time
	end
	refill()
	local minute = H.time // 60
	server.stats.requests += 1
	server.stats.minutes[minute] = (server.stats.minutes[minute] or 0) + 1
	if budget.tokens >= 1 and budget.queue == 0 then
		budget.tokens -= 1
		return
	end
	if budget.queue >= 30 then
		server.stats.dropped += 1
		error("304: UpdateAsync request dropped. Request was throttled but queue was full.", 0)
	end
	budget.queue += 1
	server.stats.longestQueue = math.max(server.stats.longestQueue, budget.queue)
	repeat
		H.wait(0.25, server)
		refill()
	until budget.tokens >= 1
	budget.queue -= 1
	budget.tokens -= 1
end

function H.storeStats(server: any): string
	local peak = 0
	for _, count in server.stats.minutes do
		peak = math.max(peak, count)
	end
	return string.format("%d DataStore requests, busiest minute %d, longest queue %d, dropped %d",
		server.stats.requests, peak, server.stats.longestQueue, server.stats.dropped)
end

function H.read(store: any, userId: number): any
	local text = store.data["player_" .. userId]
	return if text then serde.decode("json", text) else nil
end

function H.write(store: any, userId: number, document: any)
	store.data["player_" .. userId] = serde.encode("json", document)
end

local function storeApi(server: any)
	return {
		UpdateAsync = function(_, key, transform)
			local store = server.store
			store.calls += 1
			throttle(server, "update")
			local wait = (store.lastWrite[key] or -1e9) + store.keyCooldown - H.time
			if wait > 0 then
				H.wait(wait, server)
			end
			local latency = server.latency or store.latency
			if server.slow and string.sub(key, 1, #server.slow.prefix) == server.slow.prefix then
				latency = server.slow.latency
			end
			H.wait(latency * 0.5, server)
			if store.outage or server.offline or store.failures > 0 then
				store.failures = math.max(0, store.failures - 1)
				error(server.storeError or "502: InternalError: DataStore request failed", 0)
			end
			local function current()
				return if store.data[key] then serde.decode("json", store.data[key]) else nil
			end
			if store.conflicts > 0 then
				-- another server wrote in between: Roblox discards the result and calls the callback again
				store.conflicts -= 1
				transform(current())
				H.wait(0.1, server)
			end
			local updated = transform(current())
			if updated ~= nil then
				store.data[key] = serde.encode("json", updated)
				store.lastWrite[key] = H.time
				table.insert(store.log, { key = key, server = server.name, time = H.time, document = serde.decode("json", store.data[key]) })
				server.writes += 1
				if server.writes == server.crashAfterWrite then
					server:crash()
					coroutine.yield() -- the process is gone, nothing ever comes back
				end
			end
			H.wait(latency * 0.5, server)
			if updated ~= nil and store.loseReplies > 0 then
				store.loseReplies -= 1
				error("504: Timeout: the write was applied but the answer got lost", 0)
			end
			return if updated ~= nil then serde.decode("json", store.data[key]) else nil
		end,
		RemoveAsync = function(_, key)
			local store = server.store
			store.calls += 1
			throttle(server, "remove")
			H.wait(store.latency, server)
			if store.outage or server.offline then
				error("502: InternalError: DataStore request failed", 0)
			end
			store.data[key] = nil
		end,
	}
end

-- ───────────────────────────── a server
local Server = {}
Server.__index = Server
local placeText: string? = nil
local smallPlace: string? = nil

-- Server logic never touches scenery, models and window dressing. The scripts, spawns, barriers, upgrade sets and
-- folders stay exactly as they are in the file; the rest is dropped so that hundreds of servers fit into memory.
local function strip(place: any): string
	local workspace = place:GetService("Workspace")
	for _, name in { "Map", "Shops", "Animated", "EventAreas" } do
		workspace[name]:Destroy()
	end
	place:GetService("ReplicatedStorage").Assets:Destroy()
	place:GetService("StarterPlayer"):ClearAllChildren()
	for _, base in workspace.Bases:GetChildren() do
		for _, name in { "Structure", "Facade", "Sign", "LockButton", "Terminal", "GateL", "GateR", "Shield" } do
			base:FindFirstChild(name):Destroy()
		end
	end
	return roblox.serializePlace(place)
end

--[[ options: name, store, studio, full (keep map and assets, needed for a client) ]]
function H.server(options: any): any
	placeText = placeText or fs.readFile(H.placePath)
	if not options.full and not smallPlace then
		local whole = roblox.deserializePlace(placeText :: string)
		smallPlace = strip(whole)
		whole:Destroy()
	end
	local place = roblox.deserializePlace((if options.full then placeText else smallPlace) :: string)
	local server: any = setmetatable({
		name = options.name,
		store = options.store or H.newStore(),
		studio = options.studio == true,
		noStore = options.unpublished == true,
		place = place,
		workspace = place:GetService("Workspace"),
		players = place:GetService("Players"),
		storage = place:GetService("ReplicatedStorage"),
		online = {},
		writes = 0,
		loaded = {}, -- every ModuleScript that was required
		budgets = { update = { tokens = 60, at = H.time, queue = 0 }, remove = { tokens = 60, at = H.time, queue = 0 } },
		stats = { requests = 0, dropped = 0, longestQueue = 0, minutes = {} },
		kicked = {},
		closers = {},
		groups = {},
		run = { Heartbeat = createSignal(), PreRender = createSignal(), PreSimulation = createSignal() },
	}, Server)
	for _, part in server.workspace:GetDescendants() do
		if part:IsA("BasePart") then
			part.Position = part.CFrame.Position
		end
	end
	server.run.IsStudio = function()
		return server.studio
	end
	server.api = storeApi(server)
	table.insert(servers, server)
	server.require = server:_vm("Server")
	H.spawn(server.require, place:GetService("ServerScriptService").Main, true)
	return server
end

function Server:_vm(side: string)
	local server = self
	local cache, loading = {}, {}
	local realPlayers = self.players
	local overrides: any = {
		RunService = self.run,
		DataStoreService = {
			GetDataStore = function()
				if server.noStore then
					error("You must publish this place to the web to access DataStore.", 0)
				end
				return server.api
			end,
			GetRequestBudgetForRequestType = function()
				return math.floor(server.budgets.update.tokens)
			end,
		},
		PhysicsService = {
			RegisterCollisionGroup = function(_, name)
				server.groups[name] = {}
			end,
			CollisionGroupSetCollidable = function(_, a, b, value)
				assert(server.groups[a] and server.groups[b], "unknown collision group")
				server.groups[a][b], server.groups[b][a] = value, value
			end,
		},
		TweenService = {
			Create = function(_, instance, _info, goal)
				return {
					Cancel = function() end,
					Play = function()
						for name, value in goal do
							-- instances may legitimately be gone when a delayed tween ends
							local ok, message = pcall(function()
								instance[name] = value
							end)
							if not ok and not string.find(tostring(message), "destroyed") then
								error("Tween " .. name .. ": " .. tostring(message))
							end
						end
					end,
				}
			end,
		},
	}
	if side == "Client" then
		overrides.LocalizationService = { RobloxLocaleId = "en-us" }
		overrides.UserInputService = {
			TouchEnabled = server.touch == true,
			MouseEnabled = server.touch ~= true,
			InputBegan = createSignal(),
			GetStringForKeyCode = function(_, code)
				return code.Name
			end,
		}
		overrides.Players = setmetatable({ LocalPlayer = self.localPlayer }, {
			__index = function(_, name)
				local value = realPlayers[name]
				if type(value) ~= "function" then
					return value
				end
				return function(_, ...)
					return value(realPlayers, ...)
				end
			end,
		})
	end
	local gameProxy = setmetatable({
		JobId = if self.studio then "" else self.name,
		GetService = function(_, name)
			return overrides[name] or self.place:GetService(name)
		end,
		BindToClose = function(_, fn)
			table.insert(server.closers, fn)
		end,
	}, {
		__index = function(_, name)
			return self.place[name]
		end,
	})

	local function load(source: any)
		local environment = {
			game = gameProxy,
			workspace = self.workspace,
			script = source,
			task = setmetatable({
				wait = function(seconds)
					return H.wait(seconds, server)
				end,
				delay = function(seconds, fn, ...)
					H.delay(seconds, fn, ...)
					timers[#timers].server = server
				end,
			}, { __index = task }),
			os = setmetatable({
				clock = function()
					return H.time
				end,
				time = function()
					return math.floor(H.time)
				end,
			}, { __index = os }),
			warn = function(...)
				table.insert(H.warnings, `{self.name}: {table.concat({ ... }, " ")}`)
			end,
			typeof = typeof,
			TweenInfo = { new = function(...)
				return { ... }
			end },
			Random = { new = function()
				return {
					NextNumber = function(_, low, high)
						return if low then low + math.random() * (high - low) else math.random()
					end,
					NextInteger = function(_, low, high)
						return math.random(low, high)
					end,
					Shuffle = function(_, list)
						for index = #list, 2, -1 do
							local other = math.random(1, index)
							list[index], list[other] = list[other], list[index]
						end
					end,
				}
			end },
		}
		for name, value in roblox do
			if type(value) == "table" or name == "Enum" then
				environment[name] = value
			end
		end
		local function requireModule(module: any)
			local key = module:GetFullName()
			if cache[key] == nil then
				assert(module.ClassName == "ModuleScript", key .. " is not a ModuleScript")
				assert(not loading[key], "Circular require: " .. key)
				loading[key] = true
				server.loaded[key] = true
				cache[key] = load(module)
			end
			return cache[key]
		end
		environment.require = requireModule
		return luau.load(source.Source, { debugName = source.Name, environment = environment })()
	end
	return function(source: any, isScript: boolean?)
		if isScript then
			return load(source)
		end
		local key = source:GetFullName()
		server.loaded[key] = true
		if cache[key] == nil then
			cache[key] = load(source)
		end
		return cache[key]
	end
end

function Server:service(name: string): any
	return self.require(self.place:GetService("ServerScriptService").Services[name])
end

function Server:session(player: any): any
	return self:service("PlayerService"):Get(player)
end

function Server:join(userId: number, name: string?): any
	local player = Instance.new("Player")
	player.Name = name or ("User" .. userId)
	player.UserId = userId
	player.DisplayName = player.Name
	player.Parent = self.players
	idOf(player)
	table.insert(self.online, player)
	signalOf(self.players, "PlayerAdded"):Fire(player)
	return player
end

function Server:leave(player: any)
	for index, other in self.online do
		if other == player then
			table.remove(self.online, index)
			signalOf(self.players, "PlayerRemoving"):Fire(player)
			local ok, character = pcall(function()
				return player.Character
			end)
			if ok and character then
				character:Destroy()
			end
			player.Parent = nil
			return
		end
	end
end

-- Calls a RemoteFunction exactly like the network would. The handlers of this game never yield.
function Server:call(player: any, name: string, ...): ...any
	local handler = handlers[idOf(self.storage.Remotes[name])]
	assert(handler, "No OnServerInvoke for " .. name)
	local args, results = table.pack(...), nil
	H.spawn(function()
		results = table.pack(handler(player, table.unpack(args, 1, args.n)))
	end)
	assert(results, name .. " did not answer")
	return table.unpack(results, 1, results.n)
end

function Server:base(player: any): any
	return self:session(player).Base
end

function Server:put(player: any, position: any)
	player.Character:PivotTo(CFrame.new(position))
end

function Server:position(player: any): any
	return player.Character.HumanoidRootPart.Position
end

function Server:kill(player: any)
	local humanoid = player.Character.Humanoid
	humanoid.Health = 0
	signalOf(humanoid, "Died"):Fire()
end

-- Runs BindToClose. Returns seconds needed or nil when 30 seconds were not enough (Roblox then kills the process).
function Server:shutdown(): number?
	local start, open = H.time, #self.closers
	for _, fn in self.closers do
		H.spawn(function()
			fn()
			open -= 1
		end)
	end
	while open > 0 and H.time - start < 30 do
		H.advance(0.1)
	end
	local took = if open == 0 then H.time - start else nil
	self:crash()
	return took
end

function Server:crash()
	self.dead = true
	for index = #timers, 1, -1 do
		if timers[index].server == self then
			table.remove(timers, index)
		end
	end
	table.insert(dead, self) -- its instances are freed with the next step, the current thread may still use them
	self.run.Heartbeat.listeners = {}
	local index = table.find(servers, self)
	if index then
		table.remove(servers, index)
	end
end

function Server:startClient(player: any)
	H.client = self
	self.localPlayer = player
	local camera = Instance.new("Camera")
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 18, 65), Vector3.zero)
	camera.FieldOfView = 70
	camera.ViewportSize = self.viewport or if self.touch then roblox.Vector2.new(812, 375) else roblox.Vector2.new(1280, 720)
	camera.Parent = self.workspace
	self.workspace.CurrentCamera = camera
	self.camera = camera
	if not self.workspace:FindFirstChildOfClass("Terrain") then
		local terrain = Instance.new("Terrain")
		terrain.Parent = self.workspace
	end
	self.clientRequire = self:_vm("Client")
	H.spawn(self.clientRequire, self.place:GetService("StarterPlayer").StarterPlayerScripts.ClientMain, true)
end

-- ───────────────────────────── time
local function bury()
	for _, server in dead do
		server.online = {}
		server.place:Destroy()
	end
	table.clear(dead)
end

function H.advance(seconds: number, step: number?)
	bury()
	local finish = H.time + seconds - 1e-6
	while H.time < finish do
		local dt = math.min(step or 0.1, finish + 1e-6 - H.time)
		H.time += dt
		local due = {}
		for index = #timers, 1, -1 do
			if timers[index].at <= H.time then
				table.insert(due, table.remove(timers, index))
			end
		end
		table.sort(due, function(a, b)
			return a.at < b.at
		end)
		for _, timer in due do
			if timer.server and timer.server.dead then
				continue -- crashed a moment ago, within this same step
			end
			if timer.co then
				resume(timer.co)
			else
				H.spawn(timer.fn)
			end
		end
		for _, server in table.clone(servers) do
			server.run.Heartbeat:Fire(dt)
		end
		if H.client then
			pump()
			H.client.run.PreSimulation:Fire(dt)
			H.client.run.PreRender:Fire(dt)
		end
	end
end

function H.waitUntil(seconds: number, condition: () -> any, what: string)
	local limit = H.time + seconds
	while not condition() do
		if H.time > limit then
			error("timed out after " .. seconds .. " s: " .. what, 2)
		end
		H.advance(0.1)
	end
end

-- ───────────────────────────── reporting
local passed, failed, checks = 0, 0, 0
local only = process.env.ONLY

function H.check(condition: any, message: string)
	checks += 1
	if not condition then
		error(message, 2)
	end
end

function H.test(name: string, fn: () -> ())
	if only and not string.find(name, only, 1, true) then
		return
	end
	local errorsBefore = #H.errors
	local ok, message = pcall(fn)
	if ok and #H.errors > errorsBefore then
		ok, message = false, "script error: " .. H.errors[errorsBefore + 1]
	end
	for _, server in table.clone(servers) do
		server:crash()
	end
	table.clear(timers)
	bury()
	table.clear(signals)
	table.clear(owners)
	table.clear(attributeWatch)
	table.clear(childWatch)
	table.clear(handlers)
	H.client = nil
	if ok then
		passed += 1
		print("  PASS  " .. name)
	else
		failed += 1
		print("  FAIL  " .. name .. "\n        " .. string.gsub(string.sub(tostring(message), 1, 1800), "\n", "\n        "))
	end
end

function H.finish(title: string)
	print(string.format("%s: %d passed, %d failed (%d assertions) on %s", title, passed, failed, checks, H.placePath))
	process.exit(if failed > 0 then 1 else 0)
end

return H
