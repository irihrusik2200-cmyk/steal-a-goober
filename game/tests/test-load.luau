-- Eight players at once: contention, ten minutes of random play, leaving and rejoining, cleanup.
local H = require("./harness")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local check = H.check

local function fullServer()
	local server = H.server({ name = "S" })
	H.advance(0.5)
	local players = {}
	for id = 1, 8 do
		players[id] = server:join(id)
	end
	H.waitUntil(10, function()
		for _, player in players do
			if not player:GetAttribute("Ready") then
				return false
			end
		end
		return true
	end, "eight players ready")
	H.advance(1)
	return server, players
end

local function audit(server)
	local creatures, seen, keys = server:service("CreatureService"), {}, {}
	local bases = {}
	for _, session in server:service("PlayerService").Sessions do
		check(not bases[session.Base.Index], "two players share a base")
		bases[session.Base.Index] = true
		check(session.Base.Owner == session, "base owner is wrong")
		local capacity = server.require(server.storage.Shared.Configs.UpgradeConfig).Capacity(session.Data.Upgrades.Base)
		local reserved = if session.Carry then 1 else 0
		for tx, entry in session.Outgoing do
			reserved += 1
			check(session.Slots[entry.Slot] == tx, "place of a stolen Goober is not reserved")
			check(server:service("TransferService").Active[tx], "mark without a running transfer")
		end
		check(creatures:Count(session) + reserved <= capacity, "base is overfull")
		check(session.Data.Coins >= 0 and session.Data.Coins == session.Data.Coins, "broken balance")
		local folders = #session.Base.Goobers:GetChildren()
		check(folders == creatures:Count(session), "visible Goobers do not match")
		for uid, creature in session.Creatures do
			check(not seen[uid] and creatures.All[uid] == creature, "duplicate Goober")
			seen[uid] = true
			check(creature.Key and not keys[creature.Key], "the same Goober exists twice")
			keys[creature.Key] = true
			check(session.Slots[creature.Slot] == uid, "slot table is broken")
			local carrier = creature.Carrier
			check((creature.State == "Carried") == (carrier ~= nil), "carrier state is broken")
			check(not carrier or carrier.Carry and carrier.Carry.Creature == creature, "carrier does not know his loot")
		end
	end
	for uid, creature in creatures.All do
		check(seen[uid] or creature.Owner.IsBot, "Goober without an owner")
	end
	local items = 0
	for _ in server:service("ConveyorService").Items do
		items += 1
	end
	check(items == #server.storage.World.Conveyor:GetChildren(), "conveyor list and world differ")
	return items
end

local function toItem(server, player, item)
	server:put(player, server:service("ConveyorService"):PositionOf(item) + Vector3.new(0, 3, 0))
end

print("Load tests (8 players)")

H.test("eight simultaneous joins get eight bases, the bot makes room, a ninth player is turned away", function()
	local server = H.server({ name = "S" })
	H.advance(0.5)
	local first = server:join(1)
	H.waitUntil(20, function()
		return server:service("RivalService").Session
	end, "bot")
	for id = 2, 8 do
		server:join(id)
	end
	H.advance(3)
	check(#server.online == 8 and first:GetAttribute("Ready"), "somebody was kicked")
	check(not server:service("RivalService").Session, "bot still occupies a base")
	audit(server)
	server:join(9)
	H.advance(3)
	check(server.kicked[9] and #server.online == 8, "ninth player was not turned away")
	check(H.read(server.store, 9).Lock == nil, "profile of the ninth player stays locked")
end)

H.test("eight players buy the same Goober at the same moment", function()
	local server, players = fullServer()
	local conveyor = server:service("ConveyorService")
	for _ = 1, 10 do
		local _, item = next(conveyor.Items)
		local before = {}
		for id, player in players do
			local session = server:session(player)
			session.Data.Coins = 1e8
			server:service("CreatureService"):Clear(session)
			before[id] = session.Data.Coins
			toItem(server, player, item)
		end
		local bought, paid = 0, 0
		for id, player in players do
			local ok, code = server:call(player, "BuyGoober", item.Id)
			bought += if ok then 1 else 0
			check(ok or code == "Gone", tostring(code))
			paid += if server:session(player).Data.Coins < before[id] then 1 else 0
			check(not server:call(player, "BuyGoober", item.Id), "bought twice")
		end
		check(bought == 1 and paid <= 1, bought .. " players bought one Goober, " .. paid .. " paid")
		H.advance(1.5)
	end
	audit(server)
end)

H.test("all shields and all upgrades at the same moment", function()
	local server, players = fullServer()
	for _, player in players do
		server:session(player).Data.Coins = 1e9
	end
	for _, player in players do
		check(server:call(player, "LockBase"), "lock failed")
		check(not server:call(player, "LockBase"), "locked twice")
	end
	for level = 1, 10 do
		for _, player in players do
			for _, track in { "Base", "Income", "Shield", "Decor" } do
				server:call(player, "BuyUpgrade", track)
			end
		end
		H.advance(1.1)
	end
	for _, player in players do
		local data = server:session(player).Data
		check(data.Upgrades.Base == 6 and data.Upgrades.Income == 10 and data.Upgrades.Shield == 5 and data.Upgrades.Decor == 5, "level missing")
		local sets = server:base(player).Upgrades:GetChildren()
		check(#sets == 26, "expected 26 visual sets, got " .. #sets)
		local ok, code = server:call(player, "BuyUpgrade", "Base")
		check(not ok and (code == "MaxLevel" or code == "TooFast"), tostring(code))
		check(data.Coins >= 0, "negative coins")
	end
	audit(server)
end)

H.test("completely filled bases refuse purchases, boxes and thefts", function()
	local server, players = fullServer()
	local creatures = server:service("CreatureService")
	for _, player in players do
		local session = server:session(player)
		session.Data.Upgrades.Base = 6
		session.Data.Coins = 1e9
		session.Base.LockUntil = 0
		for _ = 1, 25 do
			creatures:Create(session, "Jelly", "Normal")
		end
		check(creatures:Count(session) == 20, "expected 20 places, got " .. creatures:Count(session))
	end
	local _, item = next(server:service("ConveyorService").Items)
	toItem(server, players[1], item)
	local coins = server:session(players[1]).Data.Coins
	local ok, code = server:call(players[1], "BuyGoober", item.Id)
	check(not ok and code == "NoRoom" and server:session(players[1]).Data.Coins == coins, "purchase into a full base")
	ok, code = server:call(players[1], "BuyBoost", "GoldenBox")
	check(not ok and code == "NoRoom", tostring(code))
	audit(server)
end)

H.test("conveyor stays bounded in every event", function()
	local server = fullServer()
	local highest = 0
	for _, id in { "CrazyConveyor", "RainbowHour", "FoodRain" } do
		server:service("EventService"):Finish()
		check(server:service("EventService"):Begin(id), "event did not start")
		for _ = 1, 70 do
			H.advance(1)
			highest = math.max(highest, audit(server))
			check(#server.storage.World.Foods:GetChildren() <= 48, "too many snacks")
		end
	end
	check(highest <= 30, highest .. " Goobers on the belt")
	H.advance(120)
	check(#server.storage.World.Foods:GetChildren() == 0 or server.storage.World:GetAttribute("EventId") == "FoodRain", "snacks were left behind")
	print("        highest number of Goobers on the belt: " .. highest)
end)

H.test("ten minutes of random play with thefts, deaths, events, leaving and rejoining", function()
	math.randomseed(4711)
	local server, players = fullServer()
	local creatures, steals, joins, buys = server:service("CreatureService"), 0, 0, 0
	server.store.latency = 1.2
	server.store.keyCooldown = 6 -- older Roblox rule: one write per key every six seconds
	local config = server.require(server.storage.Shared.Configs.UpgradeConfig)
	local running = {}
	local function act(id)
		local player = players[id]
		if not player then
			if math.random() < 0.15 then
				players[id] = server:join(id)
				joins += 1
			end
			return
		end
		local session = server:session(player)
		if not session or not player:GetAttribute("Ready") then
			return
		end
		local body = server:service("PlayerService"):Body(session)
		if not body then
			return
		end
		if session.Carry then
			local goal = session.Base.SpawnCFrame.Position
			local offset = (goal - body.Position) * Vector3.new(1, 0, 1)
			if offset.Magnitude > 1 then
				server:put(player, body.Position + offset.Unit * math.min(offset.Magnitude, 9))
			end
			running[id] = true
			if math.random() < 0.02 then
				server:kill(player)
			end
			return
		elseif running[id] then
			running[id] = nil
			steals += 1
		end
		local dice = math.random()
		if session.Hold then
			if H.time - session.Hold.At > 1.6 then
				server:call(player, "StealFinish", session.Hold.Uid)
				session.Hold = nil
			end
		elseif dice < 0.2 then
			local _, item = next(server:service("ConveyorService").Items)
			if item then
				toItem(server, player, item)
				buys += if server:call(player, "BuyGoober", item.Id) then 1 else 0
			end
		elseif dice < 0.42 then
			local target = players[math.random(1, 8)]
			local other = target and server:session(target)
			local _, loot = next(other and other.Creatures or {})
			if loot and other ~= session then
				server:put(player, server:service("BaseService"):PadCFrame(other.Base, loot.Slot).Position)
				if server:call(player, "StealBegin", loot.Uid) then
					session.Hold = { Uid = loot.Uid, At = H.time }
				end
			end
		elseif dice < 0.46 then
			server:call(player, "LockBase")
		elseif dice < 0.5 then
			server:call(player, "BuyUpgrade", config.Order[math.random(1, 4)])
		elseif dice < 0.54 then
			server:call(player, "Bonk")
		elseif dice < 0.57 then
			local uid = next(session.Creatures)
			if uid then
				server:call(player, "SellGoober", uid)
			end
		elseif dice < 0.6 then
			server:call(player, "BuyBoost", ({ "SpeedSoda", "CoinFrenzy", "LuckyClover", "ShieldBattery", "MysteryBox" })[math.random(1, 5)])
		elseif dice < 0.61 then
			session.Data.Coins += 200000
		elseif dice < 0.62 then
			server:leave(player)
			players[id] = nil
			running[id] = nil
		end
	end
	for tick = 1, 1200 do
		for id = 1, 8 do
			act(id)
		end
		H.advance(0.5)
		if tick % 2 == 0 then
			audit(server)
		end
	end
	check(steals > 10 and joins > 10 and buys > 50, `too little happened: {steals} thefts, {joins} rejoins, {buys} purchases`)
	print(`        {buys} purchases, {steals} finished or failed thefts, {joins} rejoins; {H.storeStats(server)}`)
	check(server.stats.dropped == 0, "DataStore requests were dropped")
	local before = {}
	for id, player in players do
		before[id] = server:session(player) and #creatures:Snapshot(server:session(player))
	end
	for _, player in table.clone(server.online) do
		server:leave(player)
	end
	H.advance(30)
	for id = 1, 8 do
		local record = H.read(server.store, id)
		check(record.Lock == nil, "player " .. id .. " stays locked")
		check(not before[id] or #record.Data.Goobers == before[id], "saved Goobers of player " .. id .. " are wrong")
	end
end)

H.test("100 rounds: all eight act in the same moment, bases fill up, cheats and DataStore errors in between", function()
	math.randomseed(100100)
	local server, players = fullServer()
	local store = server.store
	local creatures, transfers = server:service("CreatureService"), server:service("TransferService")
	local remotes = {}
	for _, remote in server.storage.Remotes:GetChildren() do
		if remote.ClassName == "RemoteFunction" and remote.Name ~= "Rebirth" then
			table.insert(remotes, remote.Name)
		end
	end
	local done = { purchases = 0, thefts = 0, sales = 0, upgrades = 0, deaths = 0, rejoins = 0, cheats = 0, full = 0 }
	local function each(fn)
		for id = 1, 8 do
			local player = players[id]
			local session = player and server:session(player)
			if session and session.Ready and server:service("PlayerService"):Body(session) then
				fn(player, session, id)
			end
		end
	end
	local junk = { "", "nope", -1, 0 / 0, math.huge, true, {}, "Base", "GoldenBox", "MysteryBox", "Coins", "Legendary", string.rep("x", 900) }
	for round = 1, 100 do
		store.latency = math.random()
		store.failures = if round % 7 == 0 then 2 else 0
		store.loseReplies = if round % 11 == 0 then 1 else 0

		-- everybody runs to the same Goobers on the belt
		local items = {}
		for _, item in server:service("ConveyorService").Items do
			table.insert(items, item)
		end
		each(function(player, session)
			session.Data.Coins += 3000 * round
			for _ = 1, 2 do
				local item = items[math.random(1, math.min(3, #items))]
				toItem(server, player, item)
				local ok, code = server:call(player, "BuyGoober", item.Id)
				done.purchases += if ok then 1 else 0
				done.full += if code == "NoRoom" then 1 else 0
			end
		end)
		audit(server)

		-- everybody steals at the same moment
		each(function(_, session)
			if math.random() < 0.8 then
				session.Base.LockUntil = 0
			end
		end)
		local holds = {}
		each(function(player, session, id)
			local victim = players[(id + round) % 8 + 1]
			local other = victim and server:session(victim)
			local _, loot = next(if other and other ~= session then other.Creatures else {})
			if loot then
				server:put(player, server:service("BaseService"):PadCFrame(other.Base, loot.Slot).Position)
				if server:call(player, "StealBegin", loot.Uid) then
					holds[player] = loot.Uid
				end
			end
		end)
		H.advance(1.7)
		each(function(player)
			if holds[player] then
				server:call(player, "StealFinish", holds[player])
			end
		end)
		audit(server)
		-- some die, some leave, the others run home
		each(function(player, session, id)
			if session.Carry and math.random() < 0.15 then
				server:kill(player)
				done.deaths += 1
			elseif math.random() < 0.05 then
				server:leave(player)
				players[id] = nil
			end
		end)
		for _ = 1, 45 do
			each(function(player, session)
				if session.Carry then
					local position = server:position(player)
					local offset = (session.Base.SpawnCFrame.Position - position) * Vector3.new(1, 0, 1)
					server:put(player, position + offset.Unit * math.min(offset.Magnitude, 3.8))
				end
			end)
			H.advance(0.1)
		end
		audit(server)

		-- upgrades, sales, shields, boosts and nonsense, again all at once
		each(function(player, session)
			done.upgrades += if server:call(player, "BuyUpgrade", ({ "Base", "Income", "Shield", "Decor" })[math.random(1, 4)]) then 1 else 0
			if math.random() < 0.35 then
				done.sales += if server:call(player, "SellGoober", next(session.Creatures) or "none") then 1 else 0
			end
			if math.random() < 0.2 then
				server:call(player, "LockBase")
			end
			for _ = 1, 6 do
				local name = remotes[math.random(#remotes)]
				local before = session.Data.Coins
				server:call(player, name, junk[math.random(#junk)], if math.random() < 0.5 then junk[math.random(#junk)] else nil)
				check(session.Data.Coins <= before, name .. " gave coins for nonsense")
				done.cheats += 1
			end
			-- goods of other players
			for _, creature in creatures.All do
				if creature.Owner ~= session then
					check(not server:call(player, "SellGoober", creature.Uid), "sold a Goober of somebody else")
					break
				end
			end
		end)
		if round % 25 == 0 then
			server:service("EventService"):Finish()
			server:service("EventService"):Begin(({ "RainbowHour", "CrazyConveyor", "FoodRain", "CrazyConveyor" })[round // 25])
		end
		if round == 60 then
			each(function(_, session)
				while creatures:HasRoom(session) do
					creatures:Create(session, "Jelly", "Normal")
				end
			end)
		end
		for id = 1, 8 do
			if not players[id] and math.random() < 0.6 then
				players[id] = server:join(id)
				done.rejoins += 1
			end
		end
		H.advance(1)
		audit(server)
	end
	store.failures, store.loseReplies = 0, 0
	each(function(_, session)
		done.thefts += session.Data.Stats.Steals
	end)
	H.advance(60)
	check(next(transfers.Active) == nil, "a transfer never ended")

	-- the saves contain exactly what everybody had in the end
	local expected = {}
	for id, player in players do
		local session = server:session(player)
		if session and session.Ready then
			expected[id] = { Coins = session.Data.Coins, Keys = {}, Persistent = session.Persistent, Temporary = player:GetAttribute("Temporary"), Left = H.time }
			for _, creature in session.Creatures do
				table.insert(expected[id].Keys, creature.Key)
			end
			server:leave(player)
		end
	end
	H.advance(20)
	local fresh, owners = H.server({ name = "after", store = store }), {}
	H.advance(0.5)
	for id = 1, 8 do
		local player = fresh:join(id)
		H.waitUntil(20, function()
			return player:GetAttribute("Ready")
		end, "reload")
		for _, creature in fresh:session(player).Creatures do
			check(not owners[creature.Key], "a Goober is in two saves")
			owners[creature.Key] = id
		end
		check(fresh:session(player).Data.Coins >= 0, "negative balance")
		if expected[id] then
			-- coins are fractions; storing them as text rounds the last digits, so compare with a tiny tolerance
			if fresh:session(player).Data.Coins < expected[id].Coins - 0.01 then
				local lines = {}
				for index = math.max(1, #store.log - 400), #store.log do
					local entry = store.log[index]
					if entry.key == "player_" .. id then
						table.insert(lines, string.format("t=%.1f %s coins=%s lock=%s", entry.time, entry.server, tostring(entry.document.Data and entry.document.Data.Coins), tostring(entry.document.Lock ~= nil)))
					end
				end
				error(string.format("coins were lost: player %d had %.0f (persistent=%s temporary=%s, left at %.1f), loaded %.0f (temporary=%s)\n%s\nwarnings: %s",
					id, expected[id].Coins, tostring(expected[id].Persistent), tostring(expected[id].Temporary), expected[id].Left,
					fresh:session(player).Data.Coins, tostring(player:GetAttribute("Temporary")),
					table.concat(lines, "\n", math.max(1, #lines - 5)), table.concat(H.warnings, " | ", math.max(1, #H.warnings - 6))))
			end
			check(creatures ~= nil and fresh:service("CreatureService"):Count(fresh:session(player)) == #expected[id].Keys, "number of Goobers changed")
			for _, key in expected[id].Keys do
				check(owners[key] == id, "a Goober was lost")
			end
		end
	end
	print("        " .. H.storeStats(server))
	check(server.stats.dropped == 0, "DataStore requests were dropped")
	local records = 0
	for key in store.data do
		records += if string.sub(key, 1, 3) == "tx_" then 1 else 0
	end
	print("        journal records left (thefts interrupted by a disconnect): " .. records)
	local text = {}
	for name, value in done do
		table.insert(text, value .. " " .. name)
	end
	table.sort(text)
	print("        " .. table.concat(text, ", "))
	check(done.thefts > 60 and done.rejoins > 10 and done.deaths > 10 and done.full > 5, "too little happened")
end)

H.test("nothing is left behind after 80 visits", function()
	local server = H.server({ name = "S" })
	H.advance(0.5)
	local function visit()
		for id = 1, 8 do
			server:join(id)
		end
		H.advance(3)
		for _, player in table.clone(server.online) do
			local session = server:session(player)
			session.Data.Coins = 1e9
			for _ = 1, 3 do
				server:call(player, "BuyUpgrade", "Decor")
				server:service("CreatureService"):Create(session, "Jelly", "Normal")
			end
		end
		H.advance(1)
		for _, player in table.clone(server.online) do
			server:leave(player)
		end
		H.advance(3)
	end
	local function measure()
		-- the conveyor is always moving, so its items do not count
		return #server.place:GetDescendants() - 0 - #server.storage.World.Conveyor:GetChildren(), #server.run.Heartbeat.listeners
	end
	visit()
	local instances, loops = measure()
	for _ = 1, 9 do
		visit()
	end
	local after, loopsAfter = measure()
	check(after == instances, `instances grew from {instances} to {after}`)
	check(loops == loopsAfter and loops == 1, `server loops: {loops} -> {loopsAfter}`)
	check(next(server:service("PlayerService").Sessions) == nil and next(server:service("CreatureService").All) == nil, "sessions or Goobers were left")
	for _, base in server:service("BaseService").Bases do
		check(not base.Owner and #base.Upgrades:GetChildren() == 1 and #base.Goobers:GetChildren() == 0, "base was not cleaned")
	end
end)

H.finish("Load")
