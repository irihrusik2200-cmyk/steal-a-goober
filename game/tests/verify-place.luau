-- Exhaustive structural & mobile-performance audit of Steal_A_Goober.rbxlx
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local raw = fs.readFile("Steal_A_Goober.rbxlx")
assert(#raw > 5_000_000, "Place file is unexpectedly small")
assert(string.sub(raw, 1, 19) == '<roblox version="4"', "Place file must start with <roblox version=\"4\">")

local place = roblox.deserializePlace(raw)

local passed = 0
local function check(cond: any, msg: string)
	if not cond then
		error("VERIFY FAILED: " .. msg, 2)
	end
	passed += 1
end

-- 1. Core services
local ws = place:GetService("Workspace")
local rs = place:GetService("ReplicatedStorage")
local sss = place:GetService("ServerScriptService")
local ss = place:GetService("ServerStorage")
local sp = place:GetService("StarterPlayer")
local sg = place:GetService("StarterGui")
local plrs = place:GetService("Players")
local lighting = place:GetService("Lighting")

check(ws.StreamingEnabled == false, "Workspace.StreamingEnabled should be false")
check(plrs.CharacterAutoLoads == false, "Players.CharacterAutoLoads should be false")
check(lighting.GlobalShadows == true, "Lighting.GlobalShadows should be true")
check(lighting:FindFirstChild("Sky") ~= nil, "Lighting.Sky missing")
check(lighting:FindFirstChild("Atmosphere") ~= nil, "Lighting.Atmosphere missing")
check(lighting:FindFirstChildOfClass("ColorCorrectionEffect") ~= nil, "Lighting.ColorCorrectionEffect missing")
check(lighting:FindFirstChildOfClass("BloomEffect") ~= nil, "Lighting.BloomEffect missing")
check(sg:FindFirstChild("MainUI") ~= nil, "StarterGui.MainUI missing")

-- 2. Scripts & required modules
check(sss:FindFirstChild("Main") and sss.Main.ClassName == "Script", "ServerScriptService.Main Script missing")
local servicesFolder = sss:FindFirstChild("Services")
check(servicesFolder ~= nil, "ServerScriptService.Services missing")
for _, svc in {
	"RemoteGuard", "DataService", "PlayerService", "BaseService", "CreatureService",
	"EconomyService", "DiscoveryService", "QuestService", "ConveyorService", "StealService",
	"CombatService", "UpgradeService", "ShopService", "RebirthService", "EventService",
	"RivalService", "StudioTools", "TransferService", "TransferJournal",
} do
	local m = servicesFolder:FindFirstChild(svc)
	check(m and m.ClassName == "ModuleScript" and #m.Source > 100, "Missing or empty service: " .. svc)
end

local shared = rs:FindFirstChild("Shared")
check(shared ~= nil, "ReplicatedStorage.Shared missing")
check(shared:FindFirstChild("CreatureData") ~= nil, "CreatureData missing")
local modules = shared:FindFirstChild("Modules")
check(modules ~= nil, "ReplicatedStorage.Shared.Modules missing")
for _, mod in { "BaseLayout", "Rigs", "Belt", "Format", "Rebirth", "Strings", "Guard" } do
	local m = modules:FindFirstChild(mod)
	check(m and m.ClassName == "ModuleScript" and #m.Source > 100, "Missing or empty Shared module: " .. mod)
end

local sps = sp:FindFirstChild("StarterPlayerScripts")
check(sps and sps:FindFirstChild("ClientMain") and sps.ClientMain.ClassName == "LocalScript", "ClientMain LocalScript missing")

-- 3. Remotes
local remotes = rs:FindFirstChild("Remotes")
check(remotes ~= nil, "ReplicatedStorage.Remotes missing")
for _, fn in {
	"BuyGoober", "SellGoober", "BuyUpgrade", "BuyBoost", "Rebirth", "SaveSetting",
	"GoHome", "LockBase", "Bonk", "StudioTool", "StealBegin", "StealFinish",
} do
	local r = remotes:FindFirstChild(fn)
	check(r and r.ClassName == "RemoteFunction", "Missing RemoteFunction: " .. fn)
end
for _, ev in { "Discover", "Notify", "Effect", "Knockback" } do
	local r = remotes:FindFirstChild(ev)
	check(r and r.ClassName == "RemoteEvent", "Missing RemoteEvent: " .. ev)
end

-- 4. World & Assets (all 20 Goobers!)
local world = rs:FindFirstChild("World")
check(world and world:FindFirstChild("Conveyor") and world:FindFirstChild("Foods"), "ReplicatedStorage.World folders missing")

local assets = rs:FindFirstChild("Assets")
check(assets ~= nil, "ReplicatedStorage.Assets missing")
local goobers = assets:FindFirstChild("Goobers")
check(goobers ~= nil, "ReplicatedStorage.Assets.Goobers missing")

local EXPECTED_GOOBERS = {
	"Bananchik", "Jelly", "PotatoDude", "MushroomMan", "SockGoblin", "PeaKing",
	"BubblegumRhino", "ToastGhost", "CactusCat", "WaffleSlug", "PuddingKnight",
	"DiscoDuck", "NoodleDragon", "MoonHamster", "SodaCyclops",
	"LaserLlama", "KingBublik", "VolcanoPenguin",
	"RainbowGoober", "CosmicPotato",
}

local totalGooberParts = 0
for _, id in EXPECTED_GOOBERS do
	local g = goobers:FindFirstChild(id)
	check(g and g.ClassName == "Model", "Missing Goober model: " .. id)
	local root = g:FindFirstChild("Root")
	check(root and g.PrimaryPart == root, id .. " PrimaryPart must be Root")
	check(root.Transparency == 1 and root.Anchored == true and root.CanCollide == false, id .. " Root physics invalid")
	local height = g:GetAttribute("Height")
	local boxSize = g:GetAttribute("BoxSize")
	local boxCenter = g:GetAttribute("BoxCenter")
	check(type(height) == "number" and height > 3, id .. " Height attribute invalid")
	check(boxSize ~= nil and boxCenter ~= nil, id .. " BoxSize/BoxCenter missing")

	local partCount = 0
	for _, child in g:GetChildren() do
		if child:IsA("BasePart") and child ~= root then
			partCount += 1
			check(child.Anchored == true and child.CanCollide == false and child.CanTouch == false and child.CanQuery == false, id .. " part physics not optimized")
			if string.find(child.Name, "|b", 1, true) then
				check(child.Transparency == 1, id .. " blink lid must start transparent")
			end
		end
	end
	check(partCount >= 30, id .. " has too few parts (" .. partCount .. ")")
	local cloned = g:Clone()
	check(cloned ~= nil and cloned.PrimaryPart ~= nil, id .. " Clone() failed")
	totalGooberParts += partCount
end

local foods = assets:FindFirstChild("Foods")
check(foods ~= nil, "Assets.Foods missing")
for _, food in { "Pizza", "Donut", "Burger", "Apple", "Icecream", "Cheese" } do
	local f = foods:FindFirstChild(food)
	check(f and f.PrimaryPart ~= nil, "Missing food model: " .. food)
end
for _, helper in { "EventRainbow", "GuideArrow", "GuideChevron" } do
	local h = assets:FindFirstChild(helper)
	check(h and h.PrimaryPart ~= nil, "Missing helper asset: " .. helper)
end

-- 5. ServerStorage (BaseLevels, SqueakyHammer, Rival)
local baseLevels = ss:FindFirstChild("BaseLevels")
check(baseLevels ~= nil, "ServerStorage.BaseLevels missing")
for i = 1, 6 do check(baseLevels:FindFirstChild("Base" .. i) ~= nil, "Missing Base" .. i) end
for i = 1, 10 do check(baseLevels:FindFirstChild("Income" .. i) ~= nil, "Missing Income" .. i) end
for i = 1, 5 do check(baseLevels:FindFirstChild("Shield" .. i) ~= nil, "Missing Shield" .. i) end
for i = 1, 5 do check(baseLevels:FindFirstChild("Decor" .. i) ~= nil, "Missing Decor" .. i) end
for i = 1, 3 do check(baseLevels:FindFirstChild("Rebirth" .. i) ~= nil, "Missing Rebirth" .. i) end

local hammer = ss:FindFirstChild("Tools") and ss.Tools:FindFirstChild("SqueakyHammer")
check(hammer and hammer.ClassName == "Tool", "SqueakyHammer Tool missing")
local handle = hammer:FindFirstChild("Handle")
check(handle and handle.Anchored == false and handle.CanCollide == false, "SqueakyHammer Handle must be unanchored")
check(handle:FindFirstChildOfClass("WeldConstraint") ~= nil, "SqueakyHammer welds missing")

local rival = ss:FindFirstChild("Rival")
check(rival and rival.PrimaryPart ~= nil, "ServerStorage.Rival missing")

-- 6. Workspace Map, Conveyor, Shops, Animated, and all 8 Bases
check(ws:FindFirstChild("Map") ~= nil, "Workspace.Map missing")
check(ws.Map:FindFirstChild("GooberMachine") and ws.Map.GooberMachine:FindFirstChild("Beacon"), "GooberMachine.Beacon missing")
local lbs = ws.Map:FindFirstChild("Leaderboards")
check(lbs ~= nil, "Map.Leaderboards missing")
for _, bname in { "Board1", "Board2", "Board3" } do
	local b = lbs:FindFirstChild(bname)
	check(b and b:FindFirstChildOfClass("SurfaceGui") ~= nil, "Leaderboard missing SurfaceGui: " .. bname)
end

local conv = ws:FindFirstChild("Conveyor")
check(conv and conv:FindFirstChild("Track") and conv:FindFirstChild("Surface") and conv:FindFirstChild("Portal"), "Conveyor hierarchy incomplete")
local beltCount = 0
for _, p in conv.Track:GetChildren() do
	if p.Name == "Belt" then beltCount += 1 end
end
check(beltCount >= 24, "Conveyor.Track Belt parts missing")
check(#conv.Surface:GetChildren() >= 72, "Conveyor.Surface slats missing")

local shops = ws:FindFirstChild("Shops")
check(shops ~= nil, "Workspace.Shops missing")
for _, sname in { "UpgradeShop", "BoostShop", "RebirthShrine", "CollectionBook" } do
	local s = shops:FindFirstChild(sname)
	check(s and s:FindFirstChild("PromptPoint") ~= nil, sname .. ".PromptPoint missing")
end
check(shops:FindFirstChild("Trampoline") and shops.Trampoline:FindFirstChild("Trampoline").CanTouch == true, "Trampoline touch pad missing")

local animFolder = ws:FindFirstChild("Animated")
check(animFolder and #animFolder:GetChildren() >= 14, "Workspace.Animated models missing")
for _, am in animFolder:GetChildren() do
	check(am:FindFirstChild("Pivot") ~= nil, am.Name .. ".Pivot missing")
end

local bases = ws:FindFirstChild("Bases")
check(bases ~= nil, "Workspace.Bases missing")
for i = 1, 8 do
	local b = bases:FindFirstChild("Base" .. i)
	check(b and b.ClassName == "Model", "Missing Base" .. i)
	for _, req in { "Origin", "Spawn", "Barrier", "Structure", "Facade", "Sign", "LockButton", "Terminal", "GateL", "GateR", "Shield", "Goobers", "Upgrades" } do
		check(b:FindFirstChild(req) ~= nil, "Base" .. i .. " missing " .. req)
	end
	check(b:GetAttribute("ColorMain") ~= nil and b:GetAttribute("ColorFloor") ~= nil, "Base" .. i .. " theme attributes missing")
	check(b.LockButton:FindFirstChild("Button", true) ~= nil, "Base" .. i .. " LockButton.Button missing")
	check(b.Terminal:FindFirstChild("Screen", true) ~= nil, "Base" .. i .. " Terminal.Screen missing")
	check(b.GateL:GetAttribute("OpenAngle") ~= nil and b.GateL.PrimaryPart ~= nil, "Base" .. i .. " GateL hinge missing")
	check(b.Upgrades:FindFirstChild("Base1") ~= nil, "Base" .. i .. " initial Base1 pads missing")
	local signGuis = 0
	for _, d in b.Sign:GetDescendants() do
		if d.ClassName == "SurfaceGui" then
			signGuis += 1
			check(d:FindFirstChild("Owner") and d:FindFirstChild("Income") and d:FindFirstChild("Status"), "Base" .. i .. " Sign labels missing")
		end
	end
	check(signGuis == 2, "Base" .. i .. " should have front and back Sign SurfaceGuis")
end

-- Player.RespawnLocation is ignored by the engine when the spawn is not neutral
for i = 1, 8 do
	local spawn = bases["Base" .. i].Spawn
	check(spawn.Neutral == true and spawn.Enabled == true, "Base" .. i .. " spawn cannot be used as RespawnLocation")
end

-- Every script inside the place compiles, equals its source file and uses only remotes that exist with the right type
local scripts, bound, requested = 0, {}, {}
local function addScripts(service, path)
	for _, inst in service:GetDescendants() do
		if inst.ClassName == "Script" or inst.ClassName == "LocalScript" or inst.ClassName == "ModuleScript" then
			scripts += 1
			local source = inst.Source
			local ok, message = pcall(luau.compile, source)
			check(ok, inst:GetFullName() .. " does not compile: " .. tostring(message))
			local names, node = {}, inst
			while node ~= service do
				table.insert(names, 1, node.Name)
				node = node.Parent
			end
			local suffix = if inst.ClassName == "Script" then ".server.luau" elseif inst.ClassName == "LocalScript" then ".client.luau" else ".luau"
			local file = path .. "/" .. table.concat(names, "/") .. suffix
			check(fs.isFile(file) and fs.readFile(file) == source, inst:GetFullName() .. " differs from " .. file)
			for name in string.gmatch(source, 'RemoteGuard%.Bind%("(%w+)"') do
				check(not bound[name], "remote bound twice: " .. name)
				bound[name] = true
			end
			for name in string.gmatch(source, 'Request,? ?%(?"(%w+)"') do
				requested[name] = true
			end
			for name, member in string.gmatch(source, "[rR]emotes%.(%w+)[%.:](%w+)") do
				local remote = remotes:FindFirstChild(name)
				check(remote and remote.ClassName == "RemoteEvent", "unknown RemoteEvent " .. name .. "." .. member)
			end
		end
	end
end
addScripts(sss, "game/src/ServerScriptService")
addScripts(rs, "game/src/ReplicatedStorage")
addScripts(sp, "game/src/StarterPlayer")
local functions = 0
for _, remote in remotes:GetChildren() do
	if remote.ClassName == "RemoteFunction" then
		functions += 1
		check(bound[remote.Name], "RemoteFunction without a server handler: " .. remote.Name)
		check(requested[remote.Name], "RemoteFunction is never called by the client: " .. remote.Name)
	end
end
for name in bound do
	check(remotes:FindFirstChild(name), "server binds a missing remote: " .. name)
end
for name in requested do
	check(bound[name], "client calls a remote without handler: " .. name)
end
print(string.format("%d scripts compiled and equal to their files, %d RemoteFunctions connected on both sides", scripts, functions))

-- 7. Mobile performance audit across Workspace
local wsParts, collidable, touchable, queryable, shadowed = 0, 0, 0, 0, 0
for _, inst in ws:GetDescendants() do
	if inst:IsA("BasePart") then
		wsParts += 1
		check(inst.Anchored == true, "Unanchored Workspace part: " .. inst:GetFullName())
		if inst.CanCollide then collidable += 1 end
		if inst.CanTouch then touchable += 1 end
		if inst.CanQuery then queryable += 1 end
		if inst.CastShadow then shadowed += 1 end
	end
end

print(string.format(
	"PLACE AUDIT PASSED (%d checks) | 20 Goobers (%d parts) | Workspace: %d parts (Collide=%d, Touch=%d, Query=%d, Shadow=%d)",
	passed, totalGooberParts, wsParts, collidable, touchable, queryable, shadowed
))
