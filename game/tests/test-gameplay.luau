-- Every game mechanic against the numbers of the configs, through the real remotes wherever a player would use them.
local H = require("./harness")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local check = H.check

local function near(a: number, b: number, tolerance: number?): boolean
	return math.abs(a - b) <= (tolerance or 0.001)
end

local function world(count: number)
	local server = H.server({ name = "G" })
	H.advance(0.5)
	local players = {}
	for id = 1, count do
		players[id] = server:join(id, "P" .. id)
	end
	H.waitUntil(10, function()
		for _, player in players do
			if not player:GetAttribute("Ready") then
				return false
			end
		end
		return true
	end, "players ready")
	H.advance(1)
	return server, table.unpack(players)
end

local function config(server, name)
	return server.require(server.storage.Shared.Configs[name])
end

local function offer(server, player, id, variant)
	local conveyor = server:service("ConveyorService")
	local item = conveyor:Spawn(id, variant or "Normal")
	server:put(player, conveyor:PositionOf(item) + Vector3.new(0, 3, 0))
	return item
end

local function steal(server, thief, loot)
	-- the last moment of a theft: the thief stands in his own base with the Goober (the way there is tested elsewhere)
	local session = server:session(thief)
	server:put(thief, server:base(thief).SpawnCFrame.Position)
	server:service("CreatureService"):SetCarrier(loot, session)
	session.Carry = { Creature = loot, StartedAt = H.time, CheckedAt = H.time, LastPosition = server:position(thief), Budget = 50 }
	H.advance(0.3)
end

print("Gameplay tests")

H.test("purchase: exact price, first free place, income, distance and money rules", function()
	local server, player = world(1)
	local session = server:session(player)
	local item = offer(server, player, "Jelly")
	check(item.Price == 50, "Jelly costs " .. item.Price)
	server:put(player, server:position(player) + Vector3.new(0, 0, 24))
	local ok, code = server:call(player, "BuyGoober", item.Id)
	check(not ok and code == "TooFar" and session.Data.Coins == 100, "bought from 24 studs away: " .. tostring(code))
	server:put(player, server:service("ConveyorService"):PositionOf(item) + Vector3.new(0, 3, 0))
	session.Data.Coins = 49
	ok, code = server:call(player, "BuyGoober", item.Id)
	check(not ok and code == "NoCoins" and session.Data.Coins == 49, tostring(code))
	session.Data.Coins = 100
	check(server:call(player, "BuyGoober", item.Id), "purchase failed")
	check(session.Data.Coins == 100 - 50 + 60, "coins after purchase and the reward of the first quest: " .. session.Data.Coins)
	local _, creature = next(session.Creatures)
	check(creature.Id == "Jelly" and creature.Slot == 1, "wrong place")
	check(player:GetAttribute("Income") == 2 and player:GetAttribute("Goobers") == 1, "income or counter")
	check(not item.Folder.Parent and session.Data.Stats.Bought == 1 and player:GetAttribute("Discovered") == 1, "bookkeeping")
	ok, code = server:call(player, "BuyGoober", item.Id)
	check(not ok and code == "Gone", "bought twice")
	session.Data.Coins = 90
	local golden = offer(server, player, "Jelly", "Golden")
	check(golden.Price == 90 and server:call(player, "BuyGoober", golden.Id), "golden price")
	check(session.Data.Coins < 1 and player:GetAttribute("Income") == 6, "golden Jelly should add 4/s")
	local rainbow = offer(server, player, "Bananchik", "Rainbow")
	check(rainbow.Price == 85, "rainbow price " .. rainbow.Price)
end)

H.test("income: every multiplier, paid once per second, capped", function()
	local server, player = world(1)
	local session = server:session(player)
	local creatures, economy = server:service("CreatureService"), server:service("EconomyService")
	creatures:Create(session, "Jelly", "Normal")
	creatures:Create(session, "DiscoDuck", "Golden")
	creatures:Create(session, "Bananchik", "Rainbow")
	session.Data.Upgrades.Income = 3
	session.Data.Rebirths = 2
	economy:Recalculate(session)
	local expected = (2 + 340 * 2 + 1 * 4) * 1.3 * 2
	check(near(player:GetAttribute("Income"), expected), `income {player:GetAttribute("Income")}, expected {expected}`)
	local before = session.Data.Coins
	H.advance(20)
	check(near(session.Data.Coins - before, expected * 20, expected * 1.01), "20 s paid " .. (session.Data.Coins - before))

	-- Coin Frenzy: price from the normal income, double pay for 60 s, then 240 s pause
	session.Data.Coins = 1e6
	check(server:call(player, "BuyBoost", "CoinFrenzy"), "frenzy")
	check(near(session.Data.Coins, 1e6 - math.floor(expected * 30), 1), "frenzy price")
	check(near(player:GetAttribute("Income"), expected * 2), "frenzy does not double")
	H.advance(61)
	check(near(player:GetAttribute("Income"), expected), "frenzy does not end")
	local ok, code = server:call(player, "BuyBoost", "CoinFrenzy")
	check(not ok and code == "Cooldown", "frenzy during its pause")
	H.advance(240)
	check(server:call(player, "BuyBoost", "CoinFrenzy"), "frenzy after its pause")

	session.Data.Coins = 1e15 - 5
	H.advance(3)
	check(session.Data.Coins == 1e15, "coin limit: " .. session.Data.Coins)
end)

H.test("selling: half of the price, once, only own Goobers", function()
	local server, seller, other = world(2)
	local session = server:session(seller)
	local creatures = server:service("CreatureService")
	local jelly = creatures:Create(session, "Jelly", "Golden")
	local king = creatures:Create(server:session(other), "KingBublik", "Normal")
	server:service("EconomyService"):Recalculate(session)
	local before = session.Data.Coins
	check(not server:call(seller, "SellGoober", king.Uid), "sold a Goober of another player")
	check(server:call(seller, "SellGoober", jelly.Uid), "sale failed")
	check(near(session.Data.Coins - before, 45, 0.01), "refund " .. (session.Data.Coins - before))
	check(creatures:Count(session) == 0 and seller:GetAttribute("Income") == 0 and seller:GetAttribute("Goobers") == 0, "still there")
	check(not server:call(seller, "SellGoober", jelly.Uid), "sold twice")
	check(creatures:Count(server:session(other)) == 1, "the other player lost something")
end)

H.test("hammer: reach, direction, stun, immunity, pause", function()
	local server, hitter, victim = world(2)
	local at = Vector3.new(0, 4, 60)
	local function swing(offset)
		server:put(hitter, at)
		server:put(victim, at + offset)
		local _, result = server:call(hitter, "Bonk")
		return result
	end
	check(swing(Vector3.new(0, 0, -12)) == "Miss", "hit from 12 studs")
	H.advance(1)
	check(swing(Vector3.new(0, 0, 8)) == "Miss", "hit somebody behind the back")
	H.advance(1)
	check(swing(Vector3.new(0, 0, -8)) == "Hit", "missed in front")
	check(victim.Character.Humanoid.WalkSpeed == 5, "victim is not slowed")
	local ok, code = server:call(hitter, "Bonk")
	check(not ok and code == "TooFast", "no pause between swings")
	H.advance(1)
	check(swing(Vector3.new(0, 0, -8)) == "Miss", "victim is not immune")
	H.advance(1)
	check(victim.Character.Humanoid.WalkSpeed == 20, "victim stays slow: " .. victim.Character.Humanoid.WalkSpeed)
	H.advance(1)
	check(swing(Vector3.new(0, 0, 3)) == "Hit", "missed somebody who touches the back")
	-- carrying something: no hammer
	local loot = server:service("CreatureService"):Create(server:session(victim), "Jelly", "Normal")
	server:service("CreatureService"):SetCarrier(loot, server:session(hitter))
	server:session(hitter).Carry = { Creature = loot, StartedAt = H.time, CheckedAt = H.time, LastPosition = at, Budget = 100 }
	H.advance(1)
	ok, code = server:call(hitter, "Bonk")
	check(not ok and code == "Carrying", tostring(code))
end)

H.test("shield: durations, pause, newbie protection, gate, battery", function()
	local server, owner, visitor = world(2)
	local base, session = server:base(owner), server:session(owner)
	local function left(field)
		return base[field] - H.time
	end
	check(near(left("LockUntil"), 150, 3) and base.Barrier.CanCollide, "no newbie protection: " .. left("LockUntil"))
	check(server:call(owner, "LockBase") and left("LockUntil") > 140, "locking during the newbie protection shortened it")
	base.LockUntil, base.CooldownUntil = 0, 0
	H.advance(0.5)
	check(not base.Barrier.CanCollide, "gate stays closed")

	server:put(visitor, (base.CFrame * CFrame.new(0, 3, 0)).Position)
	server:put(owner, (base.CFrame * CFrame.new(5, 3, 5)).Position)
	check(server:call(owner, "LockBase"), "lock failed")
	check(near(left("LockUntil"), 30) and near(left("CooldownUntil"), 90), `{left("LockUntil")} / {left("CooldownUntil")}`)
	check(base.Barrier.CanCollide and base.Barrier.CollisionGroup == "Gate" .. base.Index, "barrier")
	check(server.groups["Owner" .. base.Index]["Gate" .. base.Index] == false, "the owner cannot pass his own gate")
	check(server.groups["Owner" .. server:base(visitor).Index]["Gate" .. base.Index] ~= false, "a visitor can pass the gate")
	check(not server:service("BaseService"):IsInside(base, server:position(visitor)), "visitor stays inside")
	check(server:service("BaseService"):IsInside(base, server:position(owner)), "owner was thrown out")
	local ok, code = server:call(owner, "LockBase")
	check(not ok and code == "AlreadyLocked", tostring(code))
	H.advance(30.4)
	check(not base.Barrier.CanCollide and base.Model:GetAttribute("LockKind") == "", "shield does not end")
	ok, code = server:call(owner, "LockBase")
	check(not ok and code == "Cooldown", tostring(code))

	session.Data.Coins = 1000
	check(server:call(owner, "BuyBoost", "ShieldBattery") and session.Data.Coins == 750, "battery")
	check(base.CooldownUntil == 0 and server:call(owner, "LockBase"), "battery did not recharge")
	H.advance(100)
	ok, code = server:call(owner, "BuyBoost", "ShieldBattery")
	check(not ok and code == "ShieldReady" and session.Data.Coins > 749, "paid for a full shield")

	session.Data.Upgrades.Shield = 2
	check(server:call(owner, "LockBase") and near(left("LockUntil"), 46) and near(left("CooldownUntil"), 96), "shield level 2")

	server:leave(owner)
	H.advance(2)
	local again = server:join(1)
	H.advance(2)
	check(server:base(again).LockUntil <= H.time, "newbie protection was given twice")
end)

H.test("upgrades: exact prices, places, effects, limits", function()
	local server, player = world(1)
	local session = server:session(player)
	local upgrades = config(server, "UpgradeConfig")
	local places = { 8, 12, 14, 18, 20 }
	for _, track in upgrades.Order do
		local info = upgrades.Tracks[track]
		for step, cost in info.Costs do
			H.advance(0.4)
			session.Data.Coins = cost - 1
			local ok, code = server:call(player, "BuyUpgrade", track)
			check(not ok and code == "NoCoins", track .. " for too little money")
			H.advance(0.4)
			session.Data.Coins = cost
			check(server:call(player, "BuyUpgrade", track), track .. " " .. step)
			check(session.Data.Coins < 1 and session.Data.Upgrades[track] == info.Min + step, track .. " level or price")
			if track == "Base" then
				check(player:GetAttribute("Capacity") == places[step], "places " .. player:GetAttribute("Capacity"))
			end
			check(server:base(player).Upgrades:FindFirstChild(track .. (info.Min + step)), "the base did not change")
		end
		H.advance(0.4)
		session.Data.Coins = 1e12
		local ok, code = server:call(player, "BuyUpgrade", track)
		check(not ok and code == "MaxLevel" and session.Data.Coins == 1e12, track .. " beyond the maximum")
	end
	server:service("CreatureService"):Create(session, "Jelly", "Normal")
	server:service("EconomyService"):Recalculate(session)
	check(near(player:GetAttribute("Income"), 4), "income level 10 should double: " .. player:GetAttribute("Income"))
	server:service("PlayerService"):UpdateSpeed(session)
	check(player.Character.Humanoid.WalkSpeed == 25, "decor level 5 speed")
	H.advance(0.4)
	check(not server:call(player, "BuyUpgrade", "Coins"), "unknown track")
end)

H.test("rebirth: requirements, what is lost and what stays", function()
	local server, player = world(1)
	local session = server:session(player)
	local list = server.require(server.storage.Shared.CreatureData).List
	local creatures = server:service("CreatureService")
	session.Data.Upgrades.Base = 3
	session.Data.Upgrades.Income = 2
	for index = 1, 7 do
		creatures:Create(session, list[index].Id, "Normal")
		server:service("DiscoveryService"):Register(session, list[index].Id, "Normal")
	end
	session.Data.Coins = 1e6
	local ok, code = server:call(player, "Rebirth", "REBIRTH")
	check(not ok and code == "NoSpecies", tostring(code))
	server:service("DiscoveryService"):Register(session, list[8].Id, "Golden")
	session.Data.Coins = 999999
	H.advance(2.1)
	ok, code = server:call(player, "Rebirth", "REBIRTH")
	check(not ok and code == "NoCoins", tostring(code))
	session.Data.Coins = 1e6
	H.advance(2.1)
	ok, code = server:call(player, "Rebirth", "yes")
	check(not ok and code == "BadRequest" and creatures:Count(session) == 7, "rebirth without the confirmation word")
	H.advance(2.1)
	session.Data.Coins = 1e6
	check(server:call(player, "Rebirth", "REBIRTH"), "rebirth failed")
	check(session.Data.Rebirths == 1 and near(session.Data.Coins, 500, 1), "coins after rebirth: " .. session.Data.Coins)
	check(creatures:Count(session) == 0 and player:GetAttribute("Income") == 0, "Goobers stay")
	check(session.Data.Upgrades.Base == 3 and session.Data.Upgrades.Income == 2 and player:GetAttribute("Discovered") == 8, "upgrades or collection were lost")
	check(server:base(player).Upgrades:FindFirstChild("Rebirth1"), "no trophy")
	creatures:Create(session, "Jelly", "Normal")
	server:service("EconomyService"):Recalculate(session)
	check(near(player:GetAttribute("Income"), 2 * 1.2 * 1.5), "bonus " .. player:GetAttribute("Income"))
	session.Data.Coins = 3.9e6
	H.advance(2.1)
	ok, code = server:call(player, "Rebirth", "REBIRTH")
	check(not ok and code == "NoCoins", "second rebirth should cost 4M")
	session.Data.Coins = 4e6
	H.advance(2.1)
	ok, code = server:call(player, "Rebirth", "REBIRTH")
	check(not ok and code == "NoSpecies", "second rebirth should need 10 species")
end)

H.test("events: schedule, effects and cleanup of all three", function()
	local server, player = world(1)
	local session = server:session(player)
	local events, conveyor = server:service("EventService"), server:service("ConveyorService")
	local eventConfig = config(server, "EventConfig")
	local world = server.storage.World
	local data = server.require(server.storage.Shared.CreatureData)
	local rarity = config(server, "RarityConfig").Rarities
	local function beltSpeed()
		return tonumber(string.match(world:GetAttribute("Belt"), "|([%d%.%-]+)$"))
	end
	local function share(samples)
		local rare, special = 0, 0
		for _ = 1, samples do
			local item = conveyor:Spawn(conveyor:_roll())
			rare += if rarity[data.Get(item.Creature).Rarity].Index >= 3 then 1 else 0
			special += if item.Variant ~= "Normal" then 1 else 0
			conveyor:_remove(item)
		end
		return rare / samples, special / samples
	end
	local normalRare, normalSpecial = share(3000)
	check(near(world:GetAttribute("NextEventAt") - H.time, 75, 4), "first event is not after 75 s")
	check(beltSpeed() == 6, "belt speed")

	local seen = {}
	for _ = 1, 3 do
		H.waitUntil(220, function()
			return world:GetAttribute("EventId") ~= ""
		end, "event start")
		local id = world:GetAttribute("EventId")
		check(not seen[id], id .. " came twice before all three were shown")
		seen[id] = true
		local info = eventConfig.Events[id]
		check(near(world:GetAttribute("EventEndsAt") - H.time, info.Duration, 0.5), id .. " duration")
		if id == "RainbowHour" then
			local rare = share(3000)
			check(rare > normalRare * 1.5 and rare < 0.4, `rare share {normalRare} -> {rare}`)
			print(string.format("        Rare or better on the belt: %.1f%% normally, %.1f%% in Rainbow Hour", normalRare * 100, rare * 100))
		elseif id == "CrazyConveyor" then
			check(beltSpeed() == 12, "belt is not twice as fast")
			local velocity = server.workspace.Conveyor.Track:FindFirstChild("Belt").AssemblyLinearVelocity
			check(near(velocity.Magnitude, 12, 0.01), "players on the belt are carried at " .. velocity.Magnitude)
			local _, special = share(3000)
			check(special > normalSpecial * 3, `golden and rainbow share {normalSpecial} -> {special}`)
			local spawned, known = 0, {}
			for name in conveyor.Items do
				known[name] = true
			end
			for _ = 1, 100 do
				H.advance(0.2)
				for name in conveyor.Items do
					if not known[name] then
						known[name] = true
						spawned += 1
					end
				end
			end
			check(spawned >= 17 and spawned <= 20, spawned .. " Goobers in 20 s")
		else
			H.advance(6)
			local count = #world.Foods:GetChildren()
			check(count > 5 and count <= 48, count .. " snacks")
			server:service("CreatureService"):Create(session, "DiscoDuck", "Normal")
			server:service("EconomyService"):Recalculate(session)
			local name, food
			for candidate, entry in events.Foods do
				if entry.LandsAt > H.time + 1 then
					name, food = candidate, entry
				end
			end
			server:put(player, food.Position + Vector3.new(0, 3, 0))
			local before = session.Data.Coins
			H.advance(0.3)
			check(events.Foods[name], "snack was collected before it landed")
			H.waitUntil(4, function()
				return not events.Foods[name]
			end, "pickup")
			local gain = session.Data.Coins - before
			local reward = math.floor(6 + 340 * 1.5)
			check(gain >= reward and gain < reward + 340 * 4.5, `snack paid {gain}, expected {reward} plus income`)
			check(session.Data.Stats.Food >= 1, "snack counter")
			server:put(player, server:base(player).SpawnCFrame.Position)
			server:service("CreatureService"):Clear(session)
			server:service("EconomyService"):Recalculate(session)
		end
		H.waitUntil(100, function()
			return world:GetAttribute("EventId") == ""
		end, "event end")
		check(beltSpeed() == 6 and #world.Foods:GetChildren() == 0, id .. " left something behind")
		local pause = world:GetAttribute("NextEventAt") - H.time
		check(pause >= 149 and pause <= 211, "pause " .. pause)
	end
	local velocity = server.workspace.Conveyor.Track:FindFirstChild("Belt").AssemblyLinearVelocity
	check(near(velocity.Magnitude, 6, 0.01), "belt carries players at " .. velocity.Magnitude)
end)

H.test("shop: speed soda, clover and both boxes", function()
	local server, player = world(1)
	local session = server:session(player)
	local creatures, shop = server:service("CreatureService"), server:service("ShopService")
	local humanoid = player.Character.Humanoid
	session.Data.Coins = 1e6
	check(server:call(player, "BuyBoost", "SpeedSoda") and near(session.Data.Coins, 1e6 - 120), "soda price without income")
	check(near(humanoid.WalkSpeed, 27), "soda speed " .. humanoid.WalkSpeed)
	H.advance(0.5)
	server:call(player, "BuyBoost", "SpeedSoda")
	check(near(player:GetAttribute("BoostSpeedSoda") - H.time, 179.5, 0.2), "a second soda does not add its time")
	session.Data.Upgrades.Decor = 2
	server:service("PlayerService"):UpdateSpeed(session)
	check(near(humanoid.WalkSpeed, 22 * 1.35), "soda with decor")
	H.advance(181)
	check(near(humanoid.WalkSpeed, 22), "soda does not wear off: " .. humanoid.WalkSpeed)
	creatures:Create(session, "DiscoDuck", "Normal")
	server:service("EconomyService"):Recalculate(session)
	local before = session.Data.Coins
	server:call(player, "BuyBoost", "SpeedSoda")
	check(near(before - session.Data.Coins, 340 * 8, 1), "soda price with income")
	creatures:Clear(session)
	server:service("EconomyService"):Recalculate(session)

	-- clover
	H.advance(1)
	session.Data.Coins = 5000
	local conveyor = server:service("ConveyorService")
	local known = {}
	for name in conveyor.Items do
		known[name] = true
	end
	check(server:call(player, "BuyBoost", "LuckyClover") and session.Data.Coins == 2500, "clover price")
	local ok, code = server:call(player, "BuyBoost", "LuckyClover")
	check(not ok and code == "Cooldown" and session.Data.Coins == 2500, "second clover before the first one worked")
	H.advance(3)
	local data = server.require(server.storage.Shared.CreatureData)
	local rarity = config(server, "RarityConfig").Rarities
	local found = false
	for name, item in conveyor.Items do
		if not known[name] then
			found = found or rarity[data.Get(item.Creature).Rarity].Index >= 3
		end
	end
	check(found, "no rare Goober came after the clover")

	-- boxes
	session.Data.Upgrades.Base = 6
	local counts = { Common = 0, Uncommon = 0, Rare = 0, Epic = 0, Legendary = 0 }
	for _ = 1, 500 do
		session.Data.Coins = 25000
		local opened = shop:Buy(session, "MysteryBox")
		check(opened and session.Data.Coins == 0, "box price")
		local _, creature = next(session.Creatures)
		counts[data.Get(creature.Id).Rarity] += 1
		creatures:Clear(session)
	end
	check(counts.Common == 0 and counts.Legendary == 0, "mystery box gave something it should not contain")
	check(counts.Uncommon > 300 and counts.Uncommon < 400 and counts.Rare > 100 and counts.Epic < 30, serde.encode("json", counts))
	counts = { Common = 0, Uncommon = 0, Rare = 0, Epic = 0, Legendary = 0 }
	for _ = 1, 500 do
		session.Data.Coins = 500000
		check(shop:Buy(session, "GoldenBox") and session.Data.Coins == 0, "golden box price")
		local _, creature = next(session.Creatures)
		counts[data.Get(creature.Id).Rarity] += 1
		creatures:Clear(session)
	end
	check(counts.Common + counts.Uncommon == 0 and counts.Rare > 250 and counts.Epic > 140 and counts.Legendary < 40, serde.encode("json", counts))
	for _ = 1, 20 do
		creatures:Create(session, "Jelly", "Normal")
	end
	session.Data.Coins = 1e6
	ok, code = shop:Buy(session, "MysteryBox")
	check(not ok and code == "NoRoom" and session.Data.Coins == 1e6, "box for a full base")
	check(not shop:Buy(session, "FreeCoins"), "unknown item")
end)

H.test("collection: counts, golden and rainbow marks, one card per new species", function()
	local server, player = world(1)
	local session = server:session(player)
	H.client, server.localPlayer = server, player
	local cards = {}
	H.signalOf(server.storage.Remotes.Discover, "OnClientEvent"):Connect(function(id, count, total)
		table.insert(cards, { id, count, total })
	end)
	session.Data.Coins = 1e6
	for _, entry in { { "Jelly", "Normal" }, { "Jelly", "Golden" }, { "ToastGhost", "Rainbow" }, { "Jelly", "Normal" } } do
		H.advance(0.4)
		local item = offer(server, player, entry[1], entry[2])
		check(server:call(player, "BuyGoober", item.Id), "purchase")
	end
	H.advance(0.2)
	local collection = serde.decode("json", player:GetAttribute("Collection"))
	check(collection.Jelly.Count == 3 and collection.Jelly.Golden == true and collection.Jelly.Rainbow == false, "Jelly entry")
	check(collection.ToastGhost.Count == 1 and collection.ToastGhost.Rainbow == true, "Toast Ghost entry")
	check(player:GetAttribute("Discovered") == 2, "discovered " .. player:GetAttribute("Discovered"))
	check(#cards == 2 and cards[1][1] == "Jelly" and cards[2][2] == 2 and cards[2][3] == 20, #cards .. " discovery cards")
end)

H.test("quests: the whole chain with exact rewards, then the endless ones", function()
	local server, player, other = world(2)
	local session, victim = server:session(player), server:session(other)
	local creatures = server:service("CreatureService")
	local list = server.require(server.storage.Shared.CreatureData).List
	server:base(player).LockUntil = 0
	server:base(other).LockUntil = 0
	H.advance(0.5)
	local function quest()
		return player:GetAttribute("QuestIndex"), player:GetAttribute("QuestId"), player:GetAttribute("QuestReward")
	end
	local function buy(id)
		H.advance(0.3)
		local item = offer(server, player, id)
		check(server:call(player, "BuyGoober", item.Id), "purchase of " .. id)
		return item.Price
	end
	-- `action` returns what it cost; exactly this must finish the quest and pay exactly its reward
	local function expect(index, id, reward, action, after, alsoPaid)
		local nowIndex, nowId, nowReward = quest()
		check(nowIndex == index and nowId == id and nowReward == reward, `quest {index} should be {id} for {reward}, is {nowIndex} {nowId} for {nowReward}`)
		session.Data.Coins = 5e7
		local earnedBefore = session.Data.TotalEarned
		local cost = action()
		check(player:GetAttribute("QuestIndex") == (after or index + 1), `quest {index} ({id}) did not finish`)
		check(near(session.Data.Coins, 5e7 - cost + (session.Data.TotalEarned - earnedBefore), 0.5), "coins do not add up")
		reward += alsoPaid or 0
		local income = session.Income * math.max(0, H.time - (session.QuestClock or H.time))
		check(session.Data.TotalEarned - earnedBefore >= reward - 0.01 and session.Data.TotalEarned - earnedBefore < reward + income + session.Income * 2 + 1,
			`quest {index} paid {session.Data.TotalEarned - earnedBefore}, expected {reward}`)
	end
	local function clock()
		session.QuestClock = H.time
	end
	session.Data.Coins = 5e7
	clock()
	expect(1, "buy", 60, function()
		return buy("Bananchik")
	end)
	buy("Bananchik")
	clock()
	expect(2, "own", 120, function()
		return buy("Bananchik")
	end)
	clock()
	expect(3, "lock", 150, function()
		check(server:call(player, "LockBase"), "lock")
		return 0
	end)
	clock()
	expect(4, "upgrade", 250, function()
		check(server:call(player, "BuyUpgrade", "Base"), "upgrade")
		return 600
	end)
	clock()
	expect(5, "steal", 400, function()
		steal(server, player, creatures:Create(victim, "Jelly", "Normal"))
		return 0
	end)
	check(creatures:Count(session) == 4 and player:GetAttribute("Discovered") == 2, "after the theft")
	for index = 3, 5 do
		buy(list[index].Id)
	end
	clock()
	-- the sixth species is also the eighth Goober: quest 7 (own 8, +2000) is fulfilled in the same moment
	expect(6, "discover", 1000, function()
		return buy(list[6].Id)
	end, 8, 2000)
	check(creatures:Count(session) == 8 and player:GetAttribute("QuestIndex") == 8, "quest 7 (own 8) should finish at once: " .. player:GetAttribute("QuestIndex"))
	H.advance(8) -- the transfer of the stolen Goober settles
	creatures:Clear(session)
	server:service("EconomyService"):Recalculate(session)
	clock()
	expect(8, "buyRare", 8000, function()
		return buy("DiscoDuck")
	end)
	for _ = 1, 3 do
		steal(server, player, creatures:Create(victim, "Jelly", "Normal"))
	end
	clock()
	expect(9, "steal", 15000, function()
		steal(server, player, creatures:Create(victim, "Jelly", "Normal"))
		return 0
	end)
	H.advance(8) -- the transfers settle, then the base is emptied to make room
	creatures:Clear(session)
	server:service("EconomyService"):Recalculate(session)
	for index = 7, 11 do
		buy(list[index].Id)
	end
	check(player:GetAttribute("Discovered") == 12 and player:GetAttribute("QuestIndex") == 11, "quest 10 (discover 12): index " .. player:GetAttribute("QuestIndex"))
	clock()
	expect(11, "buyEpic", 120000, function()
		return buy("LaserLlama")
	end)
	H.advance(8)
	local index, id, reward = quest()
	check(index == 12 and id == "rebirth" and reward == 20000, "quest 12")
	session.Data.Coins = 1e6
	H.advance(2.1)
	check(server:call(player, "Rebirth", "REBIRTH"), "rebirth")
	check(near(session.Data.Coins, 500 + 20000, 1), "rebirth quest reward: " .. session.Data.Coins)
	index, id, reward = quest()
	check(index == 13 and id == "buy" and reward == 500 and player:GetAttribute("QuestGoal") == 5, "first endless quest")
	for _ = 1, 5 do
		buy("Bananchik")
	end
	index, id = quest()
	check(index == 14 and id == "food", "second endless quest: " .. id)
	-- progress survives leaving
	server:leave(player)
	H.advance(2)
	local again = server:join(1)
	H.advance(2)
	check(again:GetAttribute("QuestIndex") == 14 and again:GetAttribute("QuestId") == "food", "quest progress was not saved")
end)

H.test("conveyor: always something affordable, rare guarantee, bounded, ends at the portal", function()
	local server = world(1)
	local conveyor = server:service("ConveyorService")
	local data = server.require(server.storage.Shared.CreatureData)
	local rarity = config(server, "RarityConfig").Rarities
	local sinceCheap, sinceRare, worstCheap, worstRare = 0, 0, 0, 0
	for _ = 1, 4000 do
		local item = conveyor:Spawn(conveyor:_roll())
		sinceCheap = if item.Price <= 100 then 0 else sinceCheap + 1
		sinceRare = if rarity[data.Get(item.Creature).Rarity].Index >= 3 then 0 else sinceRare + 1
		worstCheap, worstRare = math.max(worstCheap, sinceCheap), math.max(worstRare, sinceRare)
		conveyor:_remove(item)
	end
	check(worstCheap <= 6, worstCheap .. " Goobers in a row that a new player cannot pay")
	check(worstRare <= 23, worstRare .. " Goobers in a row without a rare one")
	local item = conveyor:Spawn("Jelly", "Normal")
	local belt = server.require(server.storage.Shared.Modules.Belt)
	H.advance(belt.Length / 6 - 1)
	check(conveyor.Items[item.Id], "left the belt too early")
	H.advance(2)
	check(not conveyor.Items[item.Id] and not item.Folder.Parent, "stays on the belt after its end")
	local count = 0
	for _ in conveyor.Items do
		count += 1
	end
	check(count >= 10 and count <= 16, count .. " Goobers on the belt")
end)

H.test("going home, settings and invalid values", function()
	local server, player = world(1)
	server:put(player, Vector3.new(0, 5, 0))
	check(server:call(player, "GoHome"), "home")
	check((server:position(player) - server:base(player).SpawnCFrame.Position).Magnitude < 1, "not at home")
	local ok, code = server:call(player, "GoHome")
	check(not ok and code == "TooFast", "home twice in a row")
	for _, case in {
		{ "Music", "false", true }, { "Effects", "false", true }, { "Shadows", "false", true }, { "LowGraphics", "true", true },
		{ "Language", "ru", true }, { "Language", "xx", false }, { "Music", "maybe", false }, { "Coins", "true", false },
	} do
		H.advance(0.4)
		check(server:call(player, "SaveSetting", case[1], case[2]) == case[3], "setting " .. case[1] .. "=" .. case[2])
	end
	check(player:GetAttribute("SettingMusic") == false and player:GetAttribute("SettingLanguage") == "ru", "settings were not applied")
	check(server:session(player).Data.Coins == 100, "coins changed")
end)

H.test("bot neighbour: moves in for a lonely player, restocks, shields, leaves when the server fills", function()
	local server, player = world(1)
	H.waitUntil(5, function()
		return server:service("RivalService").Session
	end, "bot")
	local bot = server:service("RivalService").Session
	local creatures = server:service("CreatureService")
	local distance = math.abs(bot.Base.Index - server:base(player).Index)
	check(distance == 1 or distance == 7, "bot is not a neighbour")
	check(creatures:Count(bot) == 6 and server.workspace:FindFirstChild("ProfessorGoop"), "bot base")
	for _, creature in bot.Creatures do
		check(server.require(server.storage.Shared.CreatureData).Price(creature.Id) <= 9000, "bot owns something expensive")
	end
	bot.Base.LockUntil = 0
	local _, loot = next(bot.Creatures)
	steal(server, player, loot)
	check(creatures:Count(bot) == 5 and creatures:Count(server:session(player)) == 1, "theft from the bot")
	H.advance(50)
	check(creatures:Count(bot) == 6, "bot did not restock")
	H.waitUntil(80, function()
		return bot.Base.LockUntil > H.time
	end, "bot shield")
	for id = 2, 8 do
		server:join(id)
	end
	H.advance(4)
	check(not server:service("RivalService").Session and not server.workspace:FindFirstChild("ProfessorGoop"), "bot stays although the server is full")
	check(#server.online == 8, "somebody found no base")
	for _, other in server.online do
		check(other:GetAttribute("Ready"), "not ready")
	end
end)

H.test("a completely filled base comes back exactly after a rejoin", function()
	local server, player = world(1)
	local session = server:session(player)
	local list = server.require(server.storage.Shared.CreatureData).List
	local creatures = server:service("CreatureService")
	session.Data.Upgrades.Base = 6
	local variants = { "Normal", "Golden", "Rainbow" }
	local before = {}
	for slot = 1, 20 do
		local creature = creatures:Create(session, list[21 - slot].Id, variants[slot % 3 + 1], slot)
		before[slot] = { creature.Id, creature.Variant, creature.Key }
	end
	check(not creatures:Create(session, "Jelly", "Normal"), "21st Goober")
	server:leave(player)
	H.advance(2)
	local again = server:join(1)
	H.advance(2)
	local restored = server:session(again)
	check(creatures:Count(restored) == 20, "count " .. creatures:Count(restored))
	for _, creature in restored.Creatures do
		local expected = before[creature.Slot]
		check(expected[1] == creature.Id and expected[2] == creature.Variant and expected[3] == creature.Key, "slot " .. creature.Slot .. " changed")
	end
end)

H.finish("Gameplay")
