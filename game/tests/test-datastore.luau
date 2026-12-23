-- Session locks, save ordering, outages and shutdown. Two or more real servers share one fake DataStore.
local H = require("./harness")
local check = H.check

local function data(store, userId)
	local record = H.read(store, userId)
	return record and record.Data
end

local function setCoins(server, player, coins)
	server:session(player).Data.Coins = coins
end

local function pair()
	local store = H.newStore()
	local a = H.server({ name = "A", store = store })
	local b = H.server({ name = "B", store = store })
	H.advance(0.5)
	return store, a, b
end

local function ready(server, player)
	H.waitUntil(20, function()
		return player:GetAttribute("Ready")
	end, player.Name .. " ready on " .. server.name)
end

local function writesOf(store, name, since)
	local count = 0
	for index = (since or 0) + 1, #store.log do
		if store.log[index].server == name then
			count += 1
		end
	end
	return count
end

print("DataStore tests")

H.test("second server never gets a profile that is in use", function()
	local store, a, b = pair()
	local onA = a:join(1)
	ready(a, onA)
	setCoins(a, onA, 5000)
	local onB = b:join(1)
	H.advance(110)
	check(not onB:GetAttribute("Ready"), "server B opened a profile that is locked by server A")
	check(b.kicked[1], "the player was not told to try again")
	check(writesOf(store, "B") == 0, "server B wrote to a profile it does not own")
	check(H.read(store, 1).Lock.Job == "A", "the lock of server A was replaced")
	check(not b:service("DataService"):Save(1, { Coins = 1 }, false), "server B was allowed to save")
	a:leave(onA)
	H.advance(2)
	check(data(store, 1).Coins >= 5000, "progress of server A was lost")
end)

H.test("both servers load in the same instant: exactly one wins", function()
	local store, a, b = pair()
	store.conflicts = 2
	local onA, onB = a:join(1), b:join(1)
	H.advance(110)
	local winners = (if onA:GetAttribute("Ready") then 1 else 0) + (if onB:GetAttribute("Ready") then 1 else 0)
	check(winners == 1, winners .. " servers opened the same profile")
end)

H.test("after the lock is released the second server loads the newest data", function()
	local store, a, b = pair()
	local onA = a:join(1)
	ready(a, onA)
	setCoins(a, onA, 7777)
	local onB = b:join(1) -- arrives early, like a teleport
	H.advance(5)
	check(not onB:GetAttribute("Ready"), "loaded while server A still owned the profile")
	a:leave(onA)
	ready(b, onB)
	check(onB:GetAttribute("Coins") >= 7777, "server B loaded old data")
	check(H.read(store, 1).Lock.Job == "B", "server B does not own the lock")
end)

H.test("lock of a crashed server can be taken over once it has expired", function()
	local store, a, b = pair()
	local onA = a:join(1)
	ready(a, onA)
	a:crash()
	local config = b.require(b.storage.Shared.Configs.GameConfig)
	H.advance(config.Data.LockTimeout + 5, 1)
	local onB = b:join(1)
	ready(b, onB)
	check(H.read(store, 1).Lock.Job == "B", "expired lock was not replaced")
end)

H.test("final save runs after a slow autosave and wins", function()
	local store, a = pair()
	local player = a:join(1)
	ready(a, player)
	store.latency = 3
	setCoins(a, player, 1111)
	H.spawn(function()
		a:service("PlayerService"):Save(a:session(player))
	end)
	H.advance(1)
	setCoins(a, player, 2222)
	H.spawn(function()
		a:service("PlayerService"):Save(a:session(player))
	end)
	H.advance(0.2)
	setCoins(a, player, 3333)
	a:leave(player)
	H.advance(20)
	check(data(store, 1).Coins >= 3333, "an old snapshot overwrote the final one: " .. data(store, 1).Coins)
	check(H.read(store, 1).Lock == nil, "lock was not released")
	local last = 0
	for _, entry in store.log do
		local coins = entry.document.Data and entry.document.Data.Coins or 0
		check(coins >= last, "snapshots were written out of order")
		last = coins
	end
end)

H.test("quick rejoin on the same server waits for the final save", function()
	local store, a = pair()
	local first = a:join(1)
	ready(a, first)
	store.latency = 1
	store.failures = 1 -- the final save needs a second try, the rejoin arrives in between
	setCoins(a, first, 4444)
	a:leave(first)
	H.advance(0.3)
	local second = a:join(1)
	ready(a, second)
	check(second:GetAttribute("Coins") >= 4444, "rejoin loaded data from before the final save")
	setCoins(a, second, 5555)
	a:leave(second)
	H.advance(10)
	check(data(store, 1).Coins >= 5555, "the second session could not save")
	check(H.read(store, 1).Lock == nil, "lock was not released")
end)

H.test("leaving while the profile loads and coming back keeps saving alive", function()
	local store, a = pair()
	store.latency = 2
	local first = a:join(1)
	H.advance(0.5)
	a:leave(first)
	store.latency = 0.2 -- the second request overtakes the first one
	local second = a:join(1)
	ready(a, second)
	setCoins(a, second, 6666)
	a:leave(second)
	H.advance(12)
	check(data(store, 1) and data(store, 1).Coins >= 6666, "progress after the interrupted load was not saved")
	check(H.read(store, 1).Lock == nil, "lock was not released")
end)

H.test("rejoin restores creatures, upgrades, collection and settings without duplicates", function()
	local _, a = pair()
	local player = a:join(1)
	ready(a, player)
	local session = a:session(player)
	local creatures = a:service("CreatureService")
	session.Data.Upgrades.Base = 3
	for index, id in { "Jelly", "KingBublik", "Jelly", "CosmicPotato" } do
		creatures:Create(session, id, if index == 2 then "Golden" else "Normal", index * 3)
		a:service("DiscoveryService"):Register(session, id, if index == 2 then "Golden" else "Normal")
	end
	session.Data.Settings.Music = false
	session.Data.Rebirths = 2
	a:leave(player)
	H.advance(1)
	local again = a:join(1)
	ready(a, again)
	local restored = creatures:Snapshot(a:session(again))
	check(#restored == 4, "expected 4 creatures, got " .. #restored)
	check(restored[2].Id == "KingBublik" and restored[2].Variant == "Golden" and restored[2].Slot == 6, "variant or slot was lost")
	check(again:GetAttribute("Discovered") == 3 and again:GetAttribute("Rebirths") == 2, "collection or rebirths were lost")
	check(again:GetAttribute("SettingMusic") == false and again:GetAttribute("UpgradeBase") == 3, "settings or upgrades were lost")
end)

H.test("DataStore down while joining: temporary visit, nothing is read or written, progress returns later", function()
	local store, a = pair()
	local player = a:join(1)
	ready(a, player)
	setCoins(a, player, 8888)
	a:leave(player)
	H.advance(2)
	local before, writes = store.data.player_1, #store.log
	store.outage = true
	local start = H.time
	local during = a:join(1)
	ready(a, during)
	check(H.time - start < 25, "the player waited " .. math.floor(H.time - start) .. " s for a temporary visit")
	check(during:GetAttribute("Temporary") == true, "the player is not told that nothing is saved")
	check(during:GetAttribute("Coins") < 8888, "temporary visit pretends to be the saved progress")
	setCoins(a, during, 5)
	H.advance(150, 0.5) -- autosave time passes
	store.outage = false
	H.advance(150, 0.5) -- DataStore is back: the temporary visit still must not be written
	a:leave(during)
	H.advance(20)
	check(store.data.player_1 == before and #store.log == writes, "a temporary visit was written to the DataStore")
	local after = a:join(1)
	ready(a, after)
	check(after:GetAttribute("Temporary") ~= true and after:GetAttribute("Coins") >= 8888, "progress did not come back after the outage")
end)

H.test("profile in use: clear refusal, no base, no empty progress; also when errors follow", function()
	for _, errorsLater in { false, true } do
		local store, a, b = pair()
		local onA = a:join(1)
		ready(a, onA)
		setCoins(a, onA, 4321)
		local onB = b:join(1)
		if errorsLater then
			H.advance(6)
			b.offline = true -- after the lock was seen, the DataStore stops answering server B
		end
		H.advance(120)
		check(not onB:GetAttribute("Ready") and not b:session(onB), "server B gave a session for a profile that is in use")
		check(type(b.kicked[1]) == "string" and string.find(b.kicked[1], "another server", 1, true), "wrong message: " .. tostring(b.kicked[1]))
		for index = 1, 8 do
			check(b.workspace.Bases["Base" .. index]:GetAttribute("OwnerUserId") == 0, "an empty base was shown as his own")
		end
		check(H.read(store, 1).Lock.Token and H.read(store, 1).Lock.Server ~= nil and #b.online == 0, "lock changed")
	end
end)

H.test("two Studio servers started in the same second never share a profile", function()
	local store = H.newStore()
	local a = H.server({ name = "StudioA", store = store, studio = true })
	local b = H.server({ name = "StudioB", store = store, studio = true })
	H.advance(0.5)
	local onA = a:join(1)
	ready(a, onA)
	setCoins(a, onA, 2468)
	local onB = b:join(1)
	H.advance(60)
	check(not onB:GetAttribute("Ready"), "the second Studio server took over the profile of the first one")
	setCoins(a, onA, 3579)
	a:leave(onA)
	H.advance(3)
	check(data(store, 1).Coins >= 3579, "the first Studio server could not save any more")
	onB = b:join(1)
	ready(b, onB)
	check(onB:GetAttribute("Coins") >= 3579, "old data")
end)

H.test("killed server: refusal until the lock expires, then the last save is loaded", function()
	local store, a, b = pair()
	local config = b.require(b.storage.Shared.Configs.GameConfig)
	local onA = a:join(1)
	ready(a, onA)
	setCoins(a, onA, 6000)
	H.spawn(function()
		a:service("PlayerService"):Save(a:session(onA))
	end)
	H.advance(2)
	setCoins(a, onA, 999999) -- never saved
	a:crash()
	H.advance(config.Data.LockTimeout - 120, 2)
	local early = b:join(1)
	H.advance(60)
	check(not early:GetAttribute("Ready") and b.kicked[1], "lock of a killed server was ignored before it expired")
	H.advance(70, 2)
	local late = b:join(1)
	ready(b, late)
	check(late:GetAttribute("Coins") >= 6000 and late:GetAttribute("Coins") < 999999 and late:GetAttribute("Temporary") ~= true, "wrong data after the lock expired")
end)

H.test("answers get lost while joining: own lock is recognised or cleaned up, nobody stays locked out", function()
	local store, a, b = pair()
	store.loseReplies = 2
	local first = a:join(1)
	ready(a, first)
	check(first:GetAttribute("Temporary") ~= true, "two lost answers were treated as an outage")
	a:leave(first)
	H.advance(3)
	store.loseReplies = 20 -- every write arrives, no answer ever comes back
	local second = a:join(1)
	ready(a, second)
	check(second:GetAttribute("Temporary") == true, "expected a temporary visit")
	store.loseReplies = 0
	H.advance(40)
	check(H.read(store, 1).Lock == nil, "a lock placed by a lost request was never removed")
	local other = b:join(1)
	ready(b, other)
	check(other:GetAttribute("Temporary") ~= true, "player stays locked out")
end)

H.test("temporary and saved players cannot steal from each other", function()
	local store, a = pair()
	local saved = a:join(1)
	ready(a, saved)
	store.outage = true
	local temporary = a:join(2)
	ready(a, temporary)
	store.outage = false
	local creatures = a:service("CreatureService")
	for _, case in { { saved, temporary }, { temporary, saved } } do
		local owner, thief = case[1], case[2]
		a:base(owner).LockUntil = 0
		local loot = creatures:Create(a:session(owner), "Jelly", "Normal")
		a:put(thief, a:service("BaseService"):PadCFrame(a:base(owner), loot.Slot).Position)
		local ok, code = a:call(thief, "StealBegin", loot.Uid)
		check(not ok and code == "SavePaused", "mixed theft was allowed: " .. tostring(code))
	end
end)

H.test("DataStore down while leaving: the final save is repeated until it works", function()
	local store, a = pair()
	local player = a:join(1)
	ready(a, player)
	setCoins(a, player, 9999)
	store.outage = true
	a:leave(player)
	H.advance(60)
	check(data(store, 1) == nil or data(store, 1).Coins < 9999, "test setup is wrong")
	store.outage = false
	H.advance(40)
	check(data(store, 1) and data(store, 1).Coins >= 9999, "the final save was given up")
	check(H.read(store, 1).Lock == nil, "lock was not released")
end)

H.test("a few failed requests are retried during play", function()
	local store, a = pair()
	store.failures = 2
	local player = a:join(1)
	ready(a, player)
	setCoins(a, player, 1234)
	store.failures = 3
	local config = a.require(a.storage.Shared.Configs.GameConfig)
	H.advance(config.Data.AutosaveInterval + 30, 0.5)
	check(data(store, 1) and data(store, 1).Coins >= 1234, "autosave did not survive temporary errors")
	check(a:session(player), "player lost his session because of temporary errors")
end)

H.test("lost answer after the final save cannot overwrite the next server", function()
	local store, a, b = pair()
	local onA = a:join(1)
	ready(a, onA)
	setCoins(a, onA, 100)
	store.loseReplies = 1 -- the release is applied, but server A believes it failed
	a:leave(onA)
	H.advance(0.3)
	b.latency = 0.05
	local onB = b:join(1)
	H.advance(0.3)
	check(onB:GetAttribute("Ready"), "test setup is wrong: B should have the profile")
	setCoins(b, onB, 50000)
	b:leave(onB)
	H.advance(30)
	check(data(store, 1).Coins >= 50000, "server A wrote its old snapshot over newer data")
end)

H.test("server that lost its lock can no longer write and ends the session", function()
	local store, a, b = pair()
	local config = a.require(a.storage.Shared.Configs.GameConfig)
	local onA = a:join(1)
	ready(a, onA)
	a.offline = true -- only server A loses the DataStore
	H.advance(config.Data.LockTimeout + 60, 1)
	local onB = b:join(1)
	ready(b, onB)
	setCoins(b, onB, 70000)
	b:leave(onB)
	H.advance(2)
	a.offline = false
	setCoins(a, onA, 5)
	H.advance(config.Data.AutosaveInterval + 30, 0.5)
	check(data(store, 1).Coins >= 70000, "server A overwrote newer data after losing the lock")
	check(a.kicked[1], "player kept playing in a session that cannot be saved")
end)

H.test("damaged data falls back to the previous good save", function()
	local store, a = pair()
	H.write(store, 1, { Schema = 2, Data = "garbage", Previous = { Coins = 321, Upgrades = { Base = 4 } } })
	local player = a:join(1)
	ready(a, player)
	check(player:GetAttribute("Coins") >= 321 and player:GetAttribute("UpgradeBase") == 4, "previous save was not used")
end)

H.test("data written by a newer game version is left alone", function()
	local store, a = pair()
	H.write(store, 1, { Schema = 99, Data = { Coins = 42, Future = true } })
	local player = a:join(1)
	H.advance(60)
	check(not player:GetAttribute("Ready"), "an old server opened newer data")
	check(data(store, 1).Future == true, "newer data was rewritten")
end)

H.test("shutdown waits for players that left a moment earlier", function()
	local store, a = pair()
	local list = {}
	for id = 1, 4 do
		list[id] = a:join(id)
	end
	for id = 1, 4 do
		ready(a, list[id])
		setCoins(a, list[id], 1000 * id)
	end
	store.latency = 3
	H.spawn(function()
		a:service("PlayerService"):Save(a:session(list[2])) -- autosave in flight
	end)
	-- Roblox removes the players first, BindToClose follows
	for id = 1, 3 do
		a:leave(list[id])
	end
	setCoins(a, list[4], 4000)
	local took = a:shutdown()
	check(took, "shutdown needed more than 30 seconds")
	for id = 1, 4 do
		check(data(store, id) and data(store, id).Coins >= 1000 * id, "progress of player " .. id .. " was lost at shutdown")
		check(H.read(store, id).Lock == nil, "player " .. id .. " stays locked")
	end
end)

H.test("shutdown with a flaky DataStore still finishes in time", function()
	local store, a = pair()
	local player = a:join(1)
	ready(a, player)
	setCoins(a, player, 2500)
	store.failures = 4
	check(a:shutdown(), "shutdown needed more than 30 seconds")
	check(data(store, 1) and data(store, 1).Coins >= 2500, "progress was lost")
end)

H.test("a finished theft is stored for both players within seconds", function()
	local store, a = pair()
	local owner, thief = a:join(1), a:join(2)
	ready(a, owner)
	ready(a, thief)
	H.advance(10)
	local creatures = a:service("CreatureService")
	local loot = creatures:Create(a:session(owner), "KingBublik", "Golden")
	H.spawn(function()
		a:service("PlayerService"):Save(a:session(owner))
	end)
	H.advance(12)
	check(#data(store, 1).Goobers == 1, "test setup is wrong")
	creatures:SetCarrier(loot, a:session(thief))
	a:session(thief).Carry = { Creature = loot, StartedAt = H.time, CheckedAt = H.time, LastPosition = a:position(thief), Budget = 50 }
	a:put(thief, a:base(thief).SpawnCFrame.Position)
	H.advance(0.5)
	check(creatures:Count(a:session(thief)) == 1, "theft did not finish")
	H.advance(12)
	check(#data(store, 1).Goobers == 0, "the old owner would get the Goober back after a crash (duplicate)")
	check(data(store, 2) and #data(store, 2).Goobers == 1, "the thief would lose the Goober after a crash")
end)

H.test("theft in progress is never stored as finished", function()
	local store, a = pair()
	local owner, thief = a:join(1), a:join(2)
	ready(a, owner)
	ready(a, thief)
	local creatures = a:service("CreatureService")
	local loot = creatures:Create(a:session(owner), "Jelly", "Normal")
	a:put(thief, a:service("BaseService"):PadCFrame(a:base(owner), loot.Slot).Position)
	creatures:SetCarrier(loot, a:session(thief))
	a:session(thief).Carry = { Creature = loot, StartedAt = H.time, CheckedAt = H.time, LastPosition = a:position(thief), Budget = 50 }
	for _, player in { owner, thief } do
		H.spawn(function()
			a:service("PlayerService"):Save(a:session(player))
		end)
	end
	H.advance(1)
	check(#data(store, 1).Goobers == 1 and #data(store, 2).Goobers == 0, "half finished theft was stored")
end)

H.test("Studio without DataStore access runs in temporary mode", function()
	for _, unpublished in { true, false } do
		local store = H.newStore()
		local server = H.server({ name = "Studio", store = store, studio = true, unpublished = unpublished })
		server.offline = true
		server.storeError = "403: StudioAccessToApisNotAllowed"
		H.advance(0.5)
		local player = server:join(-1)
		H.waitUntil(5, function()
			return player:GetAttribute("Ready")
		end, "temporary session")
		check(player:GetAttribute("Temporary") == true, "player is not told that nothing is saved")
		H.advance(130, 0.5) -- autosave time passes
		server:leave(player)
		H.advance(1)
		check(next(store.data) == nil, "something was written")
	end
end)

H.test("Studio: one failed request does not switch off saving for everybody", function()
	local store = H.newStore()
	local server = H.server({ name = "Studio", store = store, studio = true })
	H.advance(0.5)
	local first = server:join(1)
	ready(server, first)
	store.failures = 1
	local second = server:join(2)
	ready(server, second)
	setCoins(server, first, 3000)
	server:leave(first)
	H.advance(3)
	check(data(store, 1) and data(store, 1).Coins >= 3000, "player 1 was not saved after an error of player 2")
	check(second:GetAttribute("Temporary") ~= true, "a single error started temporary mode")
end)

H.test("random hopping between servers with latency and errors never loses progress", function()
	math.randomseed(20260)
	local store, a, b = pair()
	local truth, where, highest = {}, {}, {}
	for round = 1, 140 do
		local id = math.random(1, 4)
		local spot = where[id]
		store.latency = math.random() * 2.5
		if math.random() < 0.3 then
			store.failures = math.random(1, 2)
		end
		if math.random() < 0.15 then
			store.loseReplies = 1
		end
		if math.random() < 0.2 then
			store.conflicts = 1
		end
		if not spot then
			local server = if math.random() < 0.5 then a else b
			where[id] = { server = server, player = server:join(id) }
		elseif spot.player:GetAttribute("Temporary") then
			spot.server:leave(spot.player) -- visit during an outage: has no progress and must not write any
			where[id] = nil
		elseif spot.player:GetAttribute("Ready") and spot.server:session(spot.player) then
			local session = spot.server:session(spot.player)
			check(session.Data.Coins >= (truth[id] or 0), `player {id} joined with old data in round {round}`)
			session.Data.Coins = math.floor(session.Data.Coins) + 1000
			truth[id] = session.Data.Coins
			if math.random() < 0.4 then
				H.spawn(function()
					spot.server:service("PlayerService"):Save(session)
				end)
			end
			if math.random() < 0.6 then
				spot.server:leave(spot.player)
				where[id] = nil
			end
		elseif #spot.server.online == 0 or not table.find(spot.server.online, spot.player) then
			where[id] = nil
		elseif math.random() < 0.3 then
			spot.server:leave(spot.player) -- gives up while loading
			where[id] = nil
		end
		H.advance(math.random() * 3)
	end
	store.failures, store.loseReplies, store.latency = 0, 0, 0.2
	for _, spot in where do
		spot.server:leave(spot.player)
	end
	H.advance(90, 0.5)
	for id, coins in truth do
		check(data(store, id).Coins >= coins, `player {id}: stored {data(store, id).Coins}, expected {coins}`)
		check(H.read(store, id).Lock == nil, `player {id} stays locked`)
	end
	for _, entry in store.log do
		local coins = entry.document.Data and entry.document.Data.Coins or 0
		check(coins >= (highest[entry.key] or 0), "an older snapshot replaced a newer one")
		highest[entry.key] = coins
	end
end)

H.finish("DataStore")
