-- Every rule of stealing, checked through the real remotes of the server.
local H = require("./harness")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local check = H.check

local function unlock(server, player)
	server:base(player).LockUntil = 0
	H.advance(0.3)
end

-- owner, thief and one Goober on the first pad of the owner; all shields down
local function scene(id: string?, variant: string?)
	local server = H.server({ name = "S" })
	H.advance(0.5)
	local owner, thief = server:join(1, "Owner"), server:join(2, "Thief")
	H.waitUntil(10, function()
		return owner:GetAttribute("Ready") and thief:GetAttribute("Ready")
	end, "players ready")
	H.advance(1)
	unlock(server, owner)
	unlock(server, thief)
	local loot = server:service("CreatureService"):Create(server:session(owner), id or "Jelly", variant or "Normal", 1)
	server:service("EconomyService"):Recalculate(server:session(owner))
	return server, owner, thief, loot
end

local function pad(server, creature)
	return server:service("BaseService"):PadCFrame(creature.Owner.Base, creature.Slot).Position + Vector3.new(0, 3, 0)
end

local function grab(server, thief, loot)
	server:put(thief, pad(server, loot))
	local ok, code = server:call(thief, "StealBegin", loot.Uid)
	check(ok, "StealBegin refused: " .. tostring(code))
	H.advance(1.7)
	ok, code = server:call(thief, "StealFinish", loot.Uid)
	check(ok, "StealFinish refused: " .. tostring(code))
	check(server:session(thief).Carry, "nothing is carried")
end

local function walk(server, player, goal, speed)
	while true do
		local position = server:position(player)
		local offset = (goal - position) * Vector3.new(1, 0, 1)
		if offset.Magnitude < 0.5 then
			return
		end
		server:put(player, position + offset.Unit * math.min(offset.Magnitude, speed * 0.1))
		H.advance(0.1)
	end
end

local function home(server, player)
	return server:base(player).SpawnCFrame.Position
end

-- nothing may exist twice, nowhere
local function audit(server)
	local creatures, seen, folders = server:service("CreatureService"), {}, 0
	for _, session in server:service("PlayerService").Sessions do
		for uid, creature in session.Creatures do
			check(not seen[uid], "creature owned twice")
			seen[uid] = true
			check(creature.Owner == session and creatures.All[uid] == creature, "wrong owner")
			check(session.Slots[creature.Slot] == uid, "slot table is broken")
		end
		folders += #session.Base.Goobers:GetChildren()
	end
	local total = 0
	for uid, creature in creatures.All do
		check(seen[uid] or creature.Owner.IsBot, "creature without an owner")
		total += if creature.Owner.IsBot then 0 else 1
	end
	check(folders == total, `{folders} visible Goobers but {total} exist`)
	return total
end

local function expect(server, owner, thief, ownerCount, thiefCount)
	local creatures = server:service("CreatureService")
	check(creatures:Count(server:session(owner)) == ownerCount, "owner has " .. creatures:Count(server:session(owner)))
	check(creatures:Count(server:session(thief)) == thiefCount, "thief has " .. creatures:Count(server:session(thief)))
	check(audit(server) == ownerCount + thiefCount, "Goober was duplicated or lost")
	check(server:session(thief).Carry == nil and (thief:GetAttribute("Carrying") or "") == "", "thief still carries")
end

print("Steal tests")

H.test("own Goober cannot be stolen", function()
	local server, owner, _, loot = scene()
	server:put(owner, pad(server, loot))
	local ok, code = server:call(owner, "StealBegin", loot.Uid)
	check(not ok and code == "OwnGoober", tostring(code))
end)

H.test("locked base: refused at the start and when the shield closes during the hold", function()
	local server, owner, thief, loot = scene()
	server:put(thief, pad(server, loot))
	check(server:call(thief, "StealBegin", loot.Uid), "should start")
	check(server:call(owner, "LockBase"), "lock failed")
	H.advance(1.7)
	server:put(thief, pad(server, loot))
	local ok = server:call(thief, "StealFinish", loot.Uid)
	check(not ok, "stole through a shield that closed during the hold")
	local again, code = server:call(thief, "StealBegin", loot.Uid)
	check(not again and code == "BaseLocked", tostring(code))
	expect(server, owner, thief, 1, 0)
end)

H.test("distance is checked at the start and at the end", function()
	local server, owner, thief, loot = scene()
	server:put(thief, pad(server, loot) + Vector3.new(0, 0, 25))
	local ok, code = server:call(thief, "StealBegin", loot.Uid)
	check(not ok and code == "TooFar", tostring(code))
	server:put(thief, pad(server, loot))
	check(server:call(thief, "StealBegin", loot.Uid), "should start")
	server:put(thief, home(server, thief))
	H.advance(1.7)
	ok, code = server:call(thief, "StealFinish", loot.Uid)
	check(not ok and code == "TooFar", tostring(code))
	expect(server, owner, thief, 1, 0)
end)

H.test("hold time cannot be skipped and requests cannot be repeated", function()
	local server, owner, thief, loot = scene()
	server:put(thief, pad(server, loot))
	check(not server:call(thief, "StealFinish", loot.Uid), "finished without a start")
	check(server:call(thief, "StealBegin", loot.Uid), "should start")
	check(not server:call(thief, "StealFinish", loot.Uid), "finished without holding")
	H.advance(2)
	grab(server, thief, loot)
	H.advance(2)
	check(not server:call(thief, "StealFinish", loot.Uid), "second finish was accepted")
	check(not server:call(thief, "StealBegin", loot.Uid), "a second theft started while carrying")
	server:service("StealService"):Cancel(server:session(thief), "died")
	expect(server, owner, thief, 1, 0)
end)

H.test("teleporting home right after the grab does not count", function()
	local server, owner, thief, loot = scene()
	grab(server, thief, loot)
	server:put(thief, home(server, thief))
	H.advance(0.5)
	expect(server, owner, thief, 1, 0)
end)

H.test("teleporting home later or in small hops does not count", function()
	local server, owner, thief, loot = scene()
	server:service("StealService") -- far base: the neighbour is the easiest target, use the opposite one
	grab(server, thief, loot)
	H.advance(0.5)
	server:put(thief, home(server, thief))
	H.advance(0.5)
	expect(server, owner, thief, 1, 0)
	H.advance(2)
	grab(server, thief, loot)
	local start, goal = server:position(thief), home(server, thief)
	for step = 1, 4 do
		server:put(thief, start:Lerp(goal, step / 4))
		H.advance(0.1)
	end
	H.advance(0.3)
	expect(server, owner, thief, 1, 0)
end)

H.test("honest run home works, also with every speed bonus and a lag spike", function()
	local server, owner, thief, loot = scene("KingBublik", "Golden")
	server:session(thief).Data.Upgrades.Decor = 5
	server:session(thief).Boosts.SpeedSoda = H.time + 90
	grab(server, thief, loot)
	local speed = thief.Character.Humanoid.WalkSpeed
	check(speed > 20 and speed < 30, "unexpected carry speed " .. speed)
	-- frozen for a second, then the position catches up
	H.advance(1)
	local direction = (home(server, thief) - server:position(thief)) * Vector3.new(1, 0, 1)
	server:put(thief, server:position(thief) + direction.Unit * speed)
	H.advance(0.1)
	check(server:session(thief).Carry, "a lag spike cancelled an honest theft")
	walk(server, thief, home(server, thief), speed)
	H.advance(0.3)
	expect(server, owner, thief, 0, 1)
end)

H.test("income moves to the new owner exactly", function()
	local server, owner, thief, loot = scene("DiscoDuck", "Golden")
	server:session(owner).Data.Upgrades.Income = 5
	server:session(thief).Data.Upgrades.Income = 2
	server:service("EconomyService"):Recalculate(server:session(owner))
	check(math.abs(owner:GetAttribute("Income") - 340 * 2 * 1.5) < 0.01, "owner income before")
	grab(server, thief, loot)
	check(owner:GetAttribute("Income") == 0, "a carried Goober still earns coins")
	walk(server, thief, home(server, thief), 18)
	H.advance(0.3)
	check(math.abs(thief:GetAttribute("Income") - 340 * 2 * 1.2) < 0.01, "thief income " .. thief:GetAttribute("Income"))
	check(owner:GetAttribute("Income") == 0, "owner still earns")
	local before = server:session(thief).Data.Coins
	H.advance(10)
	local earned = server:session(thief).Data.Coins - before
	check(math.abs(earned - 8160) < 900, "10 seconds of income should be about 8160, got " .. earned)
end)

H.test("pushed out of a third base while carrying: theft goes on", function()
	local server, owner, thief, loot = scene()
	local third = server:join(3, "Third")
	H.waitUntil(10, function()
		return third:GetAttribute("Ready")
	end, "third player")
	unlock(server, third)
	grab(server, thief, loot)
	-- walks through the third base, whose shield closes at that moment
	local carry = server:session(thief).Carry
	server:put(thief, server:base(third).CFrame.Position + Vector3.new(0, 4, 0))
	server:service("StealService"):Relocated(server:session(thief), server:position(thief))
	check(server:call(third, "LockBase"), "lock failed")
	H.advance(0.3)
	check(server:session(thief).Carry == carry, "being pushed out counted as cheating")
	walk(server, thief, home(server, thief), 18)
	H.advance(0.3)
	expect(server, owner, thief, 0, 1)
end)

for name, finish in {
	["thief dies"] = function(server, _, thief)
		server:kill(thief)
	end,
	["thief is bonked"] = function(server, owner, thief)
		server:put(owner, server:position(thief) + Vector3.new(3, 0, 0))
		local ok, result = server:call(owner, "Bonk")
		check(ok and result == "Hit", tostring(result))
	end,
	["thief needs too long"] = function()
		H.advance(80, 0.2)
	end,
} do
	H.test(name .. ": the Goober returns", function()
		local server, owner, thief, loot = scene()
		grab(server, thief, loot)
		H.advance(0.3)
		finish(server, owner, thief)
		H.advance(0.5)
		expect(server, owner, thief, 1, 0)
		check(owner:GetAttribute("Income") > 0, "income did not come back")
	end)
end

H.test("thief leaves: the Goober returns and both saves are right", function()
	local server, owner, thief, loot = scene("CosmicPotato")
	grab(server, thief, loot)
	server:leave(thief)
	H.advance(2)
	check(audit(server) == 1 and loot.State == "Idle", "Goober did not return")
	server:leave(owner)
	H.advance(2)
	check(#H.read(server.store, 1).Data.Goobers == 1, "owner save")
	check(#H.read(server.store, 2).Data.Goobers == 0, "thief save")
end)

H.test("owner leaves: he keeps the Goober, the thief gets nothing", function()
	local server, owner, thief, loot = scene("CosmicPotato")
	grab(server, thief, loot)
	server:leave(owner)
	H.advance(1)
	check(server:session(thief).Carry == nil and audit(server) == 0, "thief still holds a Goober of a player who left")
	server:put(thief, home(server, thief))
	H.advance(1)
	check(audit(server) == 0, "thief received the Goober")
	check(#H.read(server.store, 1).Data.Goobers == 1, "owner lost the Goober")
end)

H.test("two thieves, one Goober", function()
	local server, owner, thief, loot = scene()
	local second = server:join(3, "Second")
	H.waitUntil(10, function()
		return second:GetAttribute("Ready")
	end, "second thief")
	for _, player in { thief, second } do
		server:put(player, pad(server, loot))
		check(server:call(player, "StealBegin", loot.Uid), "should start")
	end
	H.advance(1.7)
	local first, other = server:call(thief, "StealFinish", loot.Uid), server:call(second, "StealFinish", loot.Uid)
	check(first and not other, "both thieves got the same Goober")
	walk(server, thief, home(server, thief), 18)
	H.advance(0.3)
	expect(server, owner, thief, 0, 1)
end)

H.test("full base cannot steal, and a carried Goober keeps its reserved place", function()
	local server, owner, thief, loot = scene()
	local creatures = server:service("CreatureService")
	for _ = 1, 5 do
		creatures:Create(server:session(thief), "Jelly", "Normal")
	end
	grab(server, thief, loot)
	server:session(thief).Data.Coins = 1e7
	local ok, code = server:call(thief, "BuyBoost", "MysteryBox")
	check(not ok and code == "NoRoom", "the reserved place was given away")
	walk(server, thief, home(server, thief), 18)
	H.advance(0.3)
	expect(server, owner, thief, 0, 6)
	local more = creatures:Create(server:session(owner), "Jelly", "Normal", 1)
	server:put(thief, pad(server, more))
	ok, code = server:call(thief, "StealBegin", more.Uid)
	check(not ok and code == "NoRoom", tostring(code))
end)

H.test("owner cannot sell a carried Goober; rebirth of the owner ends the theft", function()
	local server, owner, thief, loot = scene()
	grab(server, thief, loot)
	local ok, code = server:call(owner, "SellGoober", loot.Uid)
	check(not ok and code == "BeingStolen", tostring(code))
	local session = server:session(owner)
	session.Data.Coins = 1e9
	for index = 1, 10 do
		session.Data.Collection[server.require(server.storage.Shared.CreatureData).List[index].Id] = { Count = 1 }
	end
	check(server:call(owner, "Rebirth", "REBIRTH"), "rebirth failed")
	H.advance(0.3)
	server:put(thief, home(server, thief))
	H.advance(0.5)
	expect(server, owner, thief, 0, 0)
end)

H.test("Studio test player with id -1 can steal from the bot", function()
	local server = H.server({ name = "S" })
	H.advance(0.5)
	local player = server:join(-1, "Player1")
	H.waitUntil(20, function()
		return server:service("RivalService").Session
	end, "bot base")
	local bot = server:service("RivalService").Session
	check(server:service("PlayerService"):GetByUserId(-1) == server:session(player), "the bot replaced the player")
	check(bot.Base.Model:GetAttribute("OwnerUserId") ~= player.UserId, "client would take the bot base for its own")
	bot.Base.LockUntil = 0
	local _, loot = next(bot.Creatures)
	grab(server, player, loot)
	walk(server, player, home(server, player), 18)
	H.advance(0.3)
	check(server:service("CreatureService"):Count(server:session(player)) == 1, "theft from the bot failed")
end)

H.test("players appear directly on their own base", function()
	local server = H.server({ name = "S" })
	H.advance(0.5)
	local player = server:join(5)
	H.waitUntil(5, function()
		return player:GetAttribute("Ready")
	end, "ready")
	local distance = (server:position(player) - home(server, player)).Magnitude
	check(distance < 6, "spawned " .. math.floor(distance) .. " studs away from the base")
	server:kill(player)
	H.advance(3.2)
	check((server:position(player) - home(server, player)).Magnitude < 6, "respawned somewhere else")
end)

H.test("garbage sent to every remote is refused without script errors", function()
	local server, owner, thief = scene()
	local before = server:session(thief).Data.Coins
	local garbage = { 0 / 0, -1, 1e300, true, "", "x", string.rep("z", 5000), {}, { Id = "Jelly" }, CFrame.new(), thief }
	for _, remote in server.storage.Remotes:GetChildren() do
		if remote.ClassName == "RemoteFunction" and remote.Name ~= "LockBase" and remote.Name ~= "GoHome" and remote.Name ~= "Bonk" then
			for _, value in garbage do
				H.advance(0.6)
				check(not server:call(thief, remote.Name, value), remote.Name .. " accepted " .. tostring(value))
				check(not server:call(thief, remote.Name, value, value, value), remote.Name .. " accepted three arguments")
			end
			H.advance(0.6)
			check(not server:call(thief, remote.Name), remote.Name .. " accepted a call without arguments")
		end
	end
	check(math.abs(server:session(thief).Data.Coins - before) < 1, "coins changed")
	expect(server, owner, thief, 1, 0)
end)

H.finish("Steal")
