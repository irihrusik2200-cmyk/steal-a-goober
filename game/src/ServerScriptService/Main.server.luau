--[[
	STEAL A GOOBER – server entry point.

	Every system lives in its own ModuleScript inside `Services`. A service may implement
	  Init(registry)  – wire dependencies, never yields
	  Start()         – begin work
	  Step(dt)        – called at the interval listed in STEPS
	The server is the only source of truth: coins, ownership, shields and events are all decided here.
]]
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService:WaitForChild("Services")

local ORDER = {
	"RemoteGuard",
	"DataService",
	"PlayerService",
	"BaseService",
	"CreatureService",
	"TransferService",
	"EconomyService",
	"DiscoveryService",
	"QuestService",
	"ConveyorService",
	"StealService",
	"CombatService",
	"UpgradeService",
	"ShopService",
	"RebirthService",
	"EventService",
	"RivalService",
	"StudioTools",
}

local STEPS = {
	{ "ConveyorService", 0.1 },
	{ "StealService", 0.1 },
	{ "TransferService", 1 },
	{ "BaseService", 0.25 },
	{ "EventService", 0.2 },
	{ "PlayerService", 0.5 },
	{ "EconomyService", 1 },
	{ "RivalService", 1 },
}

local registry = {}
for _, name in ORDER do
	registry[name] = require(Services:WaitForChild(name))
end
for _, name in ORDER do
	if registry[name].Init then
		registry[name]:Init(registry)
	end
end
for _, name in ORDER do
	if registry[name].Start then
		registry[name]:Start()
	end
end

local clocks = {}
local lastWarning = 0
for index in STEPS do
	clocks[index] = 0
end

RunService.Heartbeat:Connect(function(dt)
	for index, step in STEPS do
		clocks[index] += dt
		if clocks[index] >= step[2] then
			local elapsed = clocks[index]
			clocks[index] = 0
			local ok, message = pcall(registry[step[1]].Step, registry[step[1]], elapsed)
			if not ok and os.clock() - lastWarning > 5 then
				lastWarning = os.clock()
				warn(`[{step[1]}] {message}`)
			end
		end
	end
end)

workspace:SetAttribute("ServerReady", true)
