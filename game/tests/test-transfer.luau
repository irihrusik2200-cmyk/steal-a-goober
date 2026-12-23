-- Thefts across crashes, lost answers, outages and disconnects. The question is always the same:
-- how many players own the Goober when everybody has loaded his save again? The only right answer is one.
local H = require("./harness")
local check = H.check

local LOOT = "CosmicPotato"

local function ready(server, player)
	H.waitUntil(30, function()
		return player:GetAttribute("Ready")
	end, player.Name .. " ready on " .. server.name)
end

local function save(server, player)
	H.spawn(function()
		server:service("PlayerService"):Save(server:session(player))
	end)
end

local function hasLoot(session)
	local count = 0
	for _, creature in session.Creatures do
		count += if creature.Id == LOOT then 1 else 0
	end
	return count
end

-- owner (1) and thief (2) play on server A, everything is stored
local function scene(store)
	local a = H.server({ name = "A", store = store })
	H.advance(0.5)
	local owner, thief = a:join(1, "Owner"), a:join(2, "Thief")
	ready(a, owner)
	ready(a, thief)
	local loot = a:service("CreatureService"):Create(a:session(owner), LOOT, "Golden", 2)
	save(a, owner)
	save(a, thief)
	H.advance(3)
	for _, player in { owner, thief } do
		a:session(player).LastSave = H.time
	end
	return a, owner, thief, loot
end

-- the last moment of a theft: the thief stands in his own base
local function finishTheft(server, thief, loot)
	local session = server:session(thief)
	server:service("CreatureService"):SetCarrier(loot, session)
	session.Carry = { Creature = loot, StartedAt = H.time, CheckedAt = H.time, LastPosition = server:position(thief), Budget = 50 }
	server:service("StealService"):_complete(session)
end

local function openMarks(store)
	local count = 0
	for id = 1, 2 do
		local data = (H.read(store, id) or {}).Data or {}
		count += #(data.Outgoing or {})
		for _, entry in data.Goobers or {} do
			count += if entry.Tx then 1 else 0
		end
	end
	return count
end

-- everybody loads on a fresh server, first in the given order; returns who has the loot
local function recover(store, first)
	local b = H.server({ name = "B" .. math.random(1e9), store = store })
	H.advance(0.5)
	local players = {}
	for _, id in { first, 3 - first } do
		players[id] = b:join(id)
		if math.random() < 0.7 then
			ready(b, players[id])
		end
	end
	ready(b, players[1])
	ready(b, players[2])
	local ownerCount, thiefCount = hasLoot(b:session(players[1])), hasLoot(b:session(players[2]))
	b:leave(players[1])
	b:leave(players[2])
	H.advance(5)
	check(openMarks(store) == 0, "marks survived a complete load and save")
	b:crash()
	return ownerCount, thiefCount
end

local function expired()
	H.advance(620, 2)
end

print("Transfer tests")

H.test("crash after every single write of a theft: always exactly one owner", function()
	local results = {}
	for point = 0, 6 do
		for first = 1, 2 do
			local store = H.newStore()
			local a, owner, thief, loot = scene(store)
			finishTheft(a, thief, loot)
			if point == 0 then
				a:crash()
			else
				a.crashAfterWrite = a.writes + point
			end
			H.advance(4)
			if not a.dead then
				-- transfer is decided, these saves remove the marks
				save(a, owner)
				save(a, thief)
				H.advance(3)
				a:crash()
			end
			expired()
			local ownerCount, thiefCount = recover(store, first)
			check(ownerCount + thiefCount == 1, `crash after write {point}, player {first} loads first: owner {ownerCount}, thief {thiefCount}`)
			results[point] = if thiefCount == 1 then "thief" else "owner"
		end
	end
	local text = {}
	for point = 0, 6 do
		table.insert(text, point .. "=" .. results[point])
	end
	print("        owner after a crash following write n: " .. table.concat(text, " "))
end)

for _, kind in { "failures", "loseReplies", "conflicts" } do
	H.test(`one request goes wrong ({kind}) at any position of a theft`, function()
		for position = 1, 6 do
			local store = H.newStore()
			local a, owner, thief, loot = scene(store)
			local target = store.calls + position
			finishTheft(a, thief, loot)
			local armed = false
			for _ = 1, 400 do
				if not armed and store.calls >= target - 1 then
					armed = true
					store[kind] = 1
				end
				H.advance(0.05)
			end
			store[kind] = 0
			save(a, owner)
			save(a, thief)
			H.advance(20)
			local ownerCount, thiefCount = hasLoot(a:session(owner)), hasLoot(a:session(thief))
			check(ownerCount == 0 and thiefCount == 1, `position {position}: owner {ownerCount}, thief {thiefCount}`)
			a:leave(owner)
			a:leave(thief)
			H.advance(5)
			ownerCount, thiefCount = recover(store, 1)
			check(ownerCount == 0 and thiefCount == 1, `position {position}, after loading: owner {ownerCount}, thief {thiefCount}`)
		end
	end)
end

H.test("owner, thief or both disconnect at any moment of the transfer", function()
	for _, who in { "owner", "thief", "both" } do
		for step = 0, 8 do
			local store = H.newStore()
			local a, owner, thief, loot = scene(store)
			finishTheft(a, thief, loot)
			H.advance(step * 0.12, 0.02)
			if who ~= "thief" then
				a:leave(owner)
			end
			if who ~= "owner" then
				a:leave(thief)
			end
			H.advance(5)
			for _, player in table.clone(a.online) do
				a:leave(player)
			end
			H.advance(5)
			local ownerCount, thiefCount = recover(store, math.random(1, 2))
			check(ownerCount + thiefCount == 1, `{who} left after {step * 0.12} s: owner {ownerCount}, thief {thiefCount}`)
		end
	end
end)

H.test("disconnect followed by a crash", function()
	for step = 0, 8 do
		local store = H.newStore()
		local a, owner, thief, loot = scene(store)
		finishTheft(a, thief, loot)
		H.advance(0.05)
		a:leave(if step % 2 == 0 then owner else thief)
		H.advance(step * 0.1, 0.02)
		a:crash()
		expired()
		local ownerCount, thiefCount = recover(store, 1)
		check(ownerCount + thiefCount == 1, `crash {step * 0.1} s after leaving: owner {ownerCount}, thief {thiefCount}`)
	end
end)

H.test("owner opens his save elsewhere before a slow commit: both sides accept the first decision", function()
	local store = H.newStore()
	local a, owner, thief, loot = scene(store)
	a.slow = { prefix = "tx_", latency = 12 }
	finishTheft(a, thief, loot)
	H.advance(1)
	a:leave(owner)
	H.advance(1)
	local b = H.server({ name = "B", store = store })
	H.advance(0.5)
	local again = b:join(1)
	ready(b, again)
	check(hasLoot(b:session(again)) == 1, "undecided transfer was not returned to the owner")
	H.advance(15)
	check(hasLoot(a:session(thief)) == 0, "the thief kept a Goober that was already returned")
	b:leave(again)
	a:leave(thief)
	H.advance(5)
	local ownerCount, thiefCount = recover(store, 2)
	check(ownerCount == 1 and thiefCount == 0, `owner {ownerCount}, thief {thiefCount}`)
end)

H.test("one player cannot be saved: the theft is undone and nothing is stuck", function()
	for _, case in { "short outage", "long outage", "thief lost his lock", "owner lost his lock" } do
		local store = H.newStore()
		local a, owner, thief, loot = scene(store)
		if case == "short outage" or case == "long outage" then
			store.outage = true
		else
			local id = if case == "thief lost his lock" then 2 else 1
			local record = H.read(store, id)
			record.Lock = { Server = "other", Token = "other", Time = H.time, Seq = 0 }
			H.write(store, id, record)
		end
		finishTheft(a, thief, loot)
		H.advance(if case == "short outage" then 15 else 90)
		store.outage = false
		H.advance(30)
		check(next(a:service("TransferService").Active) == nil, case .. ": transfer is still open")
		local owned = 0
		for _, session in a:service("PlayerService").Sessions do
			owned += hasLoot(session)
			check(next(session.Outgoing) == nil, case .. ": place is still reserved")
			for _, creature in session.Creatures do
				check(creature.State == "Idle" and not creature.Tx, case .. ": Goober is stuck")
			end
		end
		if case == "short outage" then
			check(hasLoot(a:session(thief)) == 1, "a short outage cost the thief his loot")
		elseif case ~= "owner lost his lock" then
			check(hasLoot(a:session(owner)) == 1 and owned == 1, case .. ": the owner did not get his Goober back")
		else
			check(owned == 0 and #H.read(store, 1).Data.Goobers == 1, case .. ": Goober exists twice")
		end
	end
end)

H.test("transfer itself fails: the owner keeps the Goober, also when the code throws", function()
	for _, mode in { "returns nil", "throws" } do
		local a, owner, thief, loot = scene(H.newStore())
		local creatures = a:service("CreatureService")
		local create = creatures.Create
		creatures.Create = function()
			if mode == "throws" then
				error("injected failure")
			end
			return nil
		end
		a:service("CreatureService"):SetCarrier(loot, a:session(thief))
		a:session(thief).Carry = { Creature = loot, StartedAt = H.time, CheckedAt = H.time, LastPosition = a:position(thief), Budget = 50 }
		H.advance(2)
		creatures.Create = create
		check(hasLoot(a:session(owner)) == 1 and hasLoot(a:session(thief)) == 0, mode .. ": Goober moved or vanished")
		check(loot.State == "Idle" and not loot.Carrier and not a:session(thief).Carry, mode .. ": Goober is stuck")
	end
end)

H.test("a carried Goober whose thief disappeared from memory is released", function()
	local a, owner, thief, loot = scene(H.newStore())
	a:service("CreatureService"):SetCarrier(loot, a:session(thief)) -- without a Carry entry
	H.advance(1.5)
	check(loot.State == "Idle" and hasLoot(a:session(owner)) == 1, "Goober stays unreachable")
end)

H.test("until the decision nobody can sell, steal or rebirth the Goober away, and its place stays free", function()
	local store = H.newStore()
	local a, owner, thief, loot = scene(store)
	store.outage = true
	finishTheft(a, thief, loot)
	local uid = next(a:session(thief).Creatures)
	local ok, code = a:call(thief, "SellGoober", uid)
	check(not ok and code == "Settling", "sold: " .. tostring(code))
	a:base(thief).LockUntil = 0
	a:put(owner, a:service("BaseService"):PadCFrame(a:base(thief), 1).Position)
	ok, code = a:call(owner, "StealBegin", uid)
	check(not ok and code == "Settling", "stolen: " .. tostring(code))
	for _, player in { owner, thief } do
		a:session(player).Data.Coins = 1e9
		H.advance(0.1)
		ok, code = a:call(player, "Rebirth", "REBIRTH")
		check(not ok and code == "Settling", "rebirth: " .. tostring(code))
	end
	for _ = 1, 8 do
		H.advance(0.5)
		a:call(owner, "BuyBoost", "MysteryBox")
	end
	check(a:service("CreatureService"):Count(a:session(owner)) == 5, "the reserved place was used")
	H.advance(80)
	check(hasLoot(a:session(owner)) == 1, "no way back for the Goober")
	store.outage = false
	H.advance(70)
	check(a:call(owner, "SellGoober", (function()
		for id, creature in a:session(owner).Creatures do
			if creature.Id == LOOT then
				return id
			end
		end
		return ""
	end)()), "returned Goober cannot be sold")
end)

H.test("finished transfers leave no journal records and no memory behind", function()
	local store = H.newStore()
	local a, owner, thief, loot = scene(store)
	finishTheft(a, thief, loot)
	H.advance(3)
	-- and straight on: the owner takes it back before the first marks are cleaned
	local _, moved = next(a:session(thief).Creatures)
	check(not moved.Tx, "transfer takes longer than three seconds")
	finishTheft(a, owner, moved)
	H.advance(3)
	check(hasLoot(a:session(owner)) == 1, "second theft failed")
	save(a, owner)
	save(a, thief)
	H.advance(5)
	for key in store.data do
		check(string.sub(key, 1, 3) ~= "tx_", "journal record was not deleted")
	end
	check(next(a:session(owner).Decided) == nil and next(a:session(thief).Decided) == nil, "decided transfers pile up")
end)

H.test("shutdown in the middle of a theft", function()
	for step = 0, 5 do
		local store = H.newStore()
		local a, _, thief, loot = scene(store)
		finishTheft(a, thief, loot)
		H.advance(step * 0.15, 0.05)
		check(a:shutdown(), "shutdown needed more than 30 seconds")
		local ownerCount, thiefCount = recover(store, 1) -- immediately: nobody may stay locked
		check(ownerCount + thiefCount == 1, `step {step}: owner {ownerCount}, thief {thiefCount}`)
	end
end)

H.test("a session that could not be restored completely is never saved", function()
	local store = H.newStore()
	local a, owner = scene(store)
	a:leave(owner)
	H.advance(2)
	local before = store.data.player_1
	local creatures = a:service("CreatureService")
	local create = creatures.Create
	creatures.Create = function()
		error("injected failure")
	end
	local again = a:join(1)
	H.advance(5)
	creatures.Create = create
	check(a.kicked[1] and not again:GetAttribute("Ready"), "player got an incomplete session")
	local record = H.read(store, 1)
	check(#record.Data.Goobers == #H.read({ data = { player_1 = before } }, 1).Data.Goobers and not record.Lock, "stored data was changed")
	again = a:join(1)
	ready(a, again)
	check(hasLoot(a:session(again)) == 1, "Goober was lost")
end)

H.test("an error during cleanup does not prevent the final save", function()
	local store = H.newStore()
	local a, owner = scene(store)
	a:session(owner).Data.Coins = 98765
	a:service("StealService").Cancel = function()
		error("injected failure")
	end
	a:service("BaseService").Release = function()
		error("injected failure")
	end
	a:leave(owner)
	H.advance(3)
	check(H.read(store, 1).Data.Coins >= 98765 and not H.read(store, 1).Lock, "final save is missing")
end)

H.test("an error of one player does not stop saves and thefts of the others", function()
	local store = H.newStore()
	local a, owner, thief, loot = scene(store)
	local players = a:service("PlayerService")
	local snapshot = players.Snapshot
	players.Snapshot = function(self, session)
		if session.UserId == 1 then
			error("injected failure")
		end
		return snapshot(self, session)
	end
	a:session(thief).Data.Coins = 45678
	for _, player in { owner, thief } do
		a:session(player).LastSave = 0
	end
	H.advance(5)
	check(H.read(store, 2).Data.Coins >= 45678, "autosave of player 2 was skipped")
	check(loot.State == "Idle", "loot changed")
	players.Snapshot = snapshot
	a:service("StealService")._watch = function()
		error("injected failure")
	end
	a:service("CreatureService"):SetCarrier(loot, a:session(thief))
	a:session(thief).Carry = { Creature = loot, StartedAt = H.time, CheckedAt = H.time, LastPosition = a:position(thief), Budget = 50 }
	H.advance(1)
	check(loot.State == "Idle" and not a:session(thief).Carry, "Goober hangs after an error")
end)

H.test("damaged saves: best available data is used, the damaged original is kept", function()
	local good = { Coins = 5000, Goobers = { { Id = "Jelly", Variant = "Normal", Slot = 1 } }, Upgrades = { Base = 3 } }
	for name, record in {
		["data is text"] = { Schema = 2, Data = "broken", Previous = good },
		["Goobers are missing"] = { Schema = 2, Data = { Coins = 1, Upgrades = {} }, Previous = good },
		["coins are not a number"] = { Schema = 2, Data = { Coins = "many", Goobers = {}, Upgrades = {} }, Previous = good },
	} do
		local store = H.newStore()
		H.write(store, 1, record)
		local a = H.server({ name = "A", store = store })
		H.advance(0.5)
		local player = a:join(1)
		ready(a, player)
		check(player:GetAttribute("Coins") >= 5000 and player:GetAttribute("Goobers") == 1, name .. ": backup was not used")
		a:leave(player)
		H.advance(2)
		check(H.read(store, 1).Damaged, name .. ": original was thrown away")
	end
	for _, record in { "just text", { Schema = 2, Data = 5, Previous = false } } do
		local store = H.newStore()
		H.write(store, 1, record)
		local a = H.server({ name = "A", store = store })
		H.advance(0.5)
		local player = a:join(1)
		ready(a, player)
		check(H.read(store, 1).Damaged and H.read(store, 1).Damaged.Data == (if type(record) == "table" then 5 else record), "original was thrown away")
	end
end)

H.test("old save (schema 2, without keys) loads and gets keys", function()
	local store = H.newStore()
	H.write(store, 1, { Schema = 2, Data = { Coins = 10, Upgrades = { Base = 2 }, Goobers = { { Id = "Jelly", Variant = "Golden", Slot = 3 }, { Id = "Jelly", Variant = "Golden", Slot = 4 } } } })
	local a = H.server({ name = "A", store = store })
	H.advance(0.5)
	local player = a:join(1)
	ready(a, player)
	a:leave(player)
	H.advance(2)
	local list = H.read(store, 1).Data.Goobers
	check(#list == 2 and list[1].Key and list[2].Key and list[1].Key ~= list[2].Key and list[1].Slot == 3, "old Goobers changed")
	check(H.read(store, 1).Schema == 3, "schema was not raised")
end)

H.test("chaos: 6 players, thefts, crashing servers, errors, lost answers (3 runs of 250 rounds)", function()
	local thefts, crashes = 0, 0
	for run = 1, 3 do
		math.randomseed(9000 + run)
		local store = H.newStore()
		local servers, where, gone = {}, {}, {}
		local function newServer()
			local server = H.server({ name = `S{run}-{math.random(1e9)}`, store = store })
			table.insert(servers, server)
		end
		newServer()
		newServer()
		H.advance(0.5)
		for round = 1, 250 do
			store.latency = math.random() * 1.5
			store.failures = if math.random() < 0.15 then math.random(1, 3) else 0
			store.loseReplies = if math.random() < 0.15 then 1 else 0
			store.conflicts = if math.random() < 0.2 then 1 else 0
			for id = 1, 6 do
				local spot = where[id]
				local session = spot and not spot.server.dead and spot.server:session(spot.player)
				local dice = math.random()
				if spot and (spot.server.dead or not table.find(spot.server.online, spot.player)) then
					where[id] = nil
				elseif not spot then
					if dice < 0.4 then
						local server = servers[math.random(1, 2)]
						where[id] = { server = server, player = server:join(id) }
					end
				elseif session and session.Ready then
					local creatures = spot.server:service("CreatureService")
					if dice < 0.3 then
						creatures:Create(session, "Jelly", "Normal")
						session.SaveSoon = true
					elseif dice < 0.6 then
						local list = {}
						for _, other in spot.server:service("PlayerService").Sessions do
							if other ~= session and other.Ready and other.Persistent == session.Persistent then
								for _, creature in other.Creatures do
									if creature.State == "Idle" and not creature.Tx then
										table.insert(list, creature)
									end
								end
							end
						end
						if #list > 0 and creatures:HasRoom(session) and spot.server:service("PlayerService"):Body(session) then
							finishTheft(spot.server, spot.player, list[math.random(#list)])
							thefts += 1
						end
					elseif dice < 0.65 then
						local uid, creature = next(session.Creatures)
						if uid and spot.server:call(spot.player, "SellGoober", uid) then
							gone[creature.Key] = true
						end
					elseif dice < 0.72 then
						spot.server:leave(spot.player)
						where[id] = nil
					end
				end
			end
			if math.random() < 0.03 then
				crashes += 1
				servers[math.random(1, 2)]:crash()
				for index, server in servers do
					if server.dead then
						table.remove(servers, index)
						break
					end
				end
				newServer()
				H.advance(0.5)
				if math.random() < 0.5 then
					H.advance(620, 5)
				end
			end
			H.advance(math.random() * 4, 0.1)
		end
		store.failures, store.loseReplies, store.conflicts, store.latency = 0, 0, 0, 0.2
		for _, server in servers do
			for _, player in table.clone(server.online) do
				server:leave(player)
			end
		end
		H.advance(700, 2)

		local final = H.server({ name = "final" .. run, store = store })
		H.advance(0.5)
		local found = {}
		for id = 1, 6 do
			local player = final:join(id)
			ready(final, player)
			for _, creature in final:session(player).Creatures do
				check(not found[creature.Key], `run {run}: a Goober belongs to player {found[creature.Key]} and to player {id}`)
				found[creature.Key] = id
			end
		end
		-- whatever was once stored for its owner and never sold must still exist
		local expected = 0
		for _, entry in store.log do
			for _, list in { entry.document.Data and entry.document.Data.Goobers or {}, entry.document.Data and entry.document.Data.Outgoing or {} } do
				for _, goober in list do
					if not gone[goober.Key] and (list ~= entry.document.Data.Goobers or not goober.Tx) then
						expected += 1
						check(found[goober.Key], `run {run}: a stored Goober got lost`)
					end
				end
			end
		end
		check(expected > 50, "too little was stored")
		final:crash()
	end
	print(`        {thefts} thefts, {crashes} crashed servers`)
	check(thefts > 100 and crashes > 8, "too little happened")
end)

H.finish("Transfer")
