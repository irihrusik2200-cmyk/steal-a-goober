--[[
	Fault injection. One theft is played through each of its possible endings. In every run exactly one internal
	call of the server throws an error, first the 1st, then the 2nd, ... until each call of that ending was hit once.
	Afterwards the same questions are asked: is the Goober owned exactly once, is anything stuck, did a script die?
]]
local H = require("./harness")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local check = H.check

local LOOT = "CosmicPotato"
local TRACE = require("@lune/process").env.TRACE ~= nil

local WRAP = {
	CreatureService = { "Create", "Remove", "Transfer", "SetCarrier", "Count", "FreeSlot", "HasRoom", "Snapshot", "Clear" },
	EconomyService = { "Recalculate", "Multiplier" },
	PlayerService = { "Publish", "PublishCollection", "Notify", "Effect", "UpdateSpeed", "RequestSave", "Save", "Snapshot", "Body" },
	DiscoveryService = { "Register", "Count" },
	QuestService = { "Progress" },
	BaseService = { "IsInside", "PadCFrame", "IsLocked", "Release" },
	TransferService = { "Begin", "Stored", "HasOpen", "_giveBack" },
	DataService = { "Save", "Budget", "Release" },
	TransferJournal = { "Commit", "Resolve", "Forget" },
}

local function instrument(server)
	local state = { armed = false, count = 0, target = 0, hit = nil }
	for name, methods in WRAP do
		local service = server:service(name)
		for _, method in methods do
			local original = service[method]
			if not original then
				continue -- older builds do not have every function
			end
			service[method] = function(...)
				if state.armed then
					state.count += 1
					if state.count == state.target then
						state.hit = name .. "." .. method
						error("injected fault in " .. state.hit, 0)
					end
				end
				return original(...)
			end
		end
	end
	return state
end

local function ready(player)
	H.waitUntil(30, function()
		return player:GetAttribute("Ready")
	end, "ready")
end

local function scene()
	local store = H.newStore()
	local server = H.server({ name = "A", store = store })
	H.advance(0.5)
	local owner, thief = server:join(1, "Owner"), server:join(2, "Thief")
	ready(owner)
	ready(thief)
	server:base(owner).LockUntil = 0
	server:base(thief).LockUntil = 0
	local loot = server:service("CreatureService"):Create(server:session(owner), LOOT, "Golden", 2)
	for _, player in { owner, thief } do
		H.spawn(function()
			server:service("PlayerService"):Save(server:session(player))
		end)
	end
	H.advance(2)
	local pad = server:service("BaseService"):PadCFrame(server:base(owner), loot.Slot).Position + Vector3.new(0, 3, 0)
	return { server = server, store = store, owner = owner, thief = thief, loot = loot, key = loot.Key, pad = pad, state = instrument(server) }
end

local function grab(s)
	local server = s.server
	server:put(s.thief, s.pad)
	server:call(s.thief, "StealBegin", s.loot.Uid)
	H.advance(1.7)
	return server:call(s.thief, "StealFinish", s.loot.Uid)
end

local function goHome(s)
	local session = s.server:session(s.thief)
	if session and session.Carry then
		session.Carry.Budget = 1e6 -- the walk itself is not the subject here
		s.server:put(s.thief, s.server:base(s.thief).SpawnCFrame.Position)
	end
end

-- Each ending: prepare(s) runs without faults, act(s) runs with one fault.
local ENDINGS = {
	{ "grab", function() end, function(s)
		grab(s)
		H.advance(0.5)
	end },
	{ "thief dies", grab, function(s)
		s.server:kill(s.thief)
		H.advance(1.5)
	end },
	{ "thief leaves", grab, function(s)
		s.server:leave(s.thief)
		H.advance(1.5)
	end },
	{ "owner leaves", grab, function(s)
		s.server:leave(s.owner)
		H.advance(1.5)
	end },
	{ "shield closes", grab, function(s)
		s.server:call(s.owner, "LockBase")
		H.advance(1.5)
	end },
	{ "bonk", grab, function(s)
		s.server:put(s.owner, s.server:position(s.thief) + Vector3.new(3, 0, 0))
		s.server:call(s.owner, "Bonk")
		H.advance(1.5)
	end },
	{ "too slow", function(s)
		grab(s)
		s.server:session(s.thief).Carry.StartedAt -= 74
	end, function()
		H.advance(2.5)
	end },
	{ "reaches home, transfer is stored", grab, function(s)
		goHome(s)
		H.advance(4)
	end },
	{ "reaches home, both leave at once", grab, function(s)
		goHome(s)
		H.advance(0.3)
		s.server:leave(s.owner)
		s.server:leave(s.thief)
		H.advance(3)
	end },
	{ "reaches home, saving fails, theft is undone", function(s)
		grab(s)
		s.store.outage = true -- before he arrives: neither save can take the mark
		goHome(s)
		H.advance(44, 0.5)
	end, function(s)
		H.advance(14, 0.5)
		s.store.outage = false
		H.advance(4)
	end },
	{ "reaches home, both saves stored, journal does not answer", function(s)
		grab(s)
		s.server.slow = { prefix = "tx_", latency = 6 } -- the decision is on its way for a long time
		goHome(s)
		H.advance(1)
		s.store.outage = true
	end, function(s)
		H.advance(8, 0.5)
		s.store.outage = false
		s.server.slow = nil
		H.advance(12, 0.5)
	end },
	{ "server shuts down while the theft is stored", grab, function(s)
		goHome(s)
		H.advance(0.3)
		s.server:shutdown()
	end },
}

local function countLoot(server, key)
	local count = 0
	for _, session in server:service("PlayerService").Sessions do
		for _, creature in session.Creatures do
			count += if creature.Key == key then 1 else 0
		end
	end
	return count
end

local function verify(s, label)
	local server, store = s.server, s.store
	if not server.dead then
		goHome(s)
		H.advance(14, 0.2) -- repairs, retries (up to 10 s apart) and the remaining saves
		local transfers = server:service("TransferService")
		check(next(transfers.Active) == nil and next(transfers.Returning or {}) == nil, label .. ": a transfer never ended")
		local live = 0
		for _, session in server:service("PlayerService").Sessions do
			live += 1
			check(session.Carry == nil, label .. ": thief still carries")
			check(next(session.Outgoing) == nil, label .. ": a place stays reserved")
			local slots = 0
			for slot, uid in session.Slots do
				slots += 1
				check(session.Creatures[uid] and session.Creatures[uid].Slot == slot, label .. ": slot table is broken")
			end
			for _, creature in session.Creatures do
				check(creature.State == "Idle" and creature.Carrier == nil and creature.Tx == nil, label .. ": Goober is stuck (" .. tostring(creature.State) .. ")")
				check(session.Slots[creature.Slot] == creature.Uid, label .. ": Goober without a place")
				check(creature.Folder.Parent ~= nil and creature.Folder:GetAttribute("State") == "Idle", label .. ": clients see a wrong state")
			end
		end
		check(countLoot(server, s.key) <= 1, label .. ": Goober exists twice in memory")
		if live == 2 then
			check(countLoot(server, s.key) == 1, label .. ": Goober vanished from memory")
			for _, player in { s.owner, s.thief } do
				check(player.Character ~= nil and player.Character.Parent ~= nil, label .. ": player was not respawned")
			end
		end
		for _, player in table.clone(server.online) do
			server:leave(player)
		end
		H.advance(8)
		server:crash()
	end
	-- what the saves say, loaded by a fresh server
	local fresh = H.server({ name = "B", store = store })
	H.advance(0.5)
	local total = 0
	for id = 1, 2 do
		local player = fresh:join(id)
		ready(player)
		check(player:GetAttribute("Temporary") ~= true, label .. ": profile stays locked")
		total += countLoot(fresh, s.key) - total
	end
	check(countLoot(fresh, s.key) == 1, label .. ": after loading the Goober has " .. countLoot(fresh, s.key) .. " owners")
	fresh:crash()
end

print("Fault injection tests")

for _, ending in ENDINGS do
	H.test(ending[1] .. ": one failing call at every position", function()
		-- clean run: how many calls does this ending make?
		local s = scene()
		ending[2](s)
		s.state.armed = true
		ending[3](s)
		s.state.armed = false
		local calls = s.state.count
		verify(s, "no fault")
		check(calls > 0, "nothing was called")
		local hits = {}
		for position = 1, calls do
			local errorsBefore = #H.errors
			s = scene()
			ending[2](s)
			s.state.target = position
			s.state.armed = true
			ending[3](s)
			s.state.armed = false
			local label = `fault {position}/{calls} in {s.state.hit or "?"}`
			if TRACE then
				local transfers = s.server:service("TransferService")
				for tx, transfer in transfers.Active do
					print("        active", label, "broken", transfer.Broken, "from closing", transfer.From.Closing, transfer.From.FinalStored, "to closing", transfer.To.Closing, transfer.To.FinalStored)
				end
			end
			verify(s, label)
			check(#H.errors == errorsBefore, label .. ": a script thread died: " .. tostring(H.errors[errorsBefore + 1]))
			if s.state.hit then
				hits[s.state.hit] = true
			end
		end
		local names = {}
		for name in hits do
			table.insert(names, name)
		end
		print(string.format("        %d positions, %d different functions failed once", calls, #names))
	end)
end

H.finish("Faults")
