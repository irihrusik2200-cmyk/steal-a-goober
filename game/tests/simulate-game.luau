-- One long play session through the real server and client scripts: every window, purchase, upgrade, theft, event,
-- rebirth and rejoin. See harness.luau for what is real and what is faked.
local H = require("./harness")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local S = H.server({ name = "sim", full = true })
local place, ws = S.place, S.workspace
local rs, sp = place:GetService("ReplicatedStorage"), place:GetService("StarterPlayer")
H.client = S -- InvokeServer talks to this server in the name of S.localPlayer
local advance = H.advance

local checks = 0
local function check(condition: any, message: string)
	checks += 1
	if not condition then
		error("FAILED: " .. message .. (if H.errors[1] then "\nscript error: " .. H.errors[1] else ""), 2)
	end
end
local function joinPlayer(userId: number, name: string)
	return S:join(userId, name)
end
local function leavePlayer(player: any)
	S:leave(player)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- PHASE 1: Boot Server
-- ═══════════════════════════════════════════════════════════════════════════
advance(0.5)
check(ws:GetAttribute("ServerReady") == true, "ServerReady was not set to true")

local convItems = rs.World.Conveyor:GetChildren()
check(#convItems >= 12, "Conveyor should prefill at least 12 Goobers, got " .. #convItems)
check(rs.World:GetAttribute("Belt") ~= nil, "World.Belt state attribute missing")

-- ═══════════════════════════════════════════════════════════════════════════
-- PHASE 2: Join Player 1 & Player 2 + Rival Bot + Boot ClientMain
-- ═══════════════════════════════════════════════════════════════════════════
local p1 = joinPlayer(101, "Alice")
local p2 = joinPlayer(202, "Bob")
S.localPlayer = p1
advance(1.2)

check(p1:GetAttribute("Ready") == true, "Alice Ready attribute not true")
check(p2:GetAttribute("Ready") == true, "Bob Ready attribute not true")
check(p1:GetAttribute("Coins") == 100, "Alice should start with 100 coins")
check(p2:GetAttribute("Coins") == 100, "Bob should start with 100 coins")

local b1Idx = p1:GetAttribute("BaseIndex")
local b2Idx = p2:GetAttribute("BaseIndex")
check(b1Idx >= 1 and b2Idx >= 1 and b1Idx ~= b2Idx, "Players must receive distinct bases")
local base1 = ws.Bases:FindFirstChild("Base" .. b1Idx)
local base2 = ws.Bases:FindFirstChild("Base" .. b2Idx)
check(base1:GetAttribute("OwnerUserId") == 101, "Base1 OwnerUserId mismatch")
check(base2:GetAttribute("OwnerUserId") == 202, "Base2 OwnerUserId mismatch")
check((p1.Character.PrimaryPart.Position - base1.Spawn.Position).Magnitude < 10, "Alice did not spawn on her base")
check(p1:FindFirstChildOfClass("Backpack"):FindFirstChild("SqueakyHammer") ~= nil, "Alice missing SqueakyHammer")

-- Rival bot should move into an adjacent spare base
advance(1.5)
check(ws:FindFirstChild("ProfessorGoop") ~= nil, "ProfessorGoop Rival bot did not spawn")

-- Boot real ClientMain for Alice!
S:startClient(p1)
advance(1.5)
check(#H.errors == 0, "client start failed: " .. tostring(H.errors[1]))

local mainUI = p1.PlayerGui:FindFirstChild("MainUI")
check(mainUI ~= nil, "MainUI missing from PlayerGui")
for _, panel in { "TopBar", "LeftPanel", "RightPanel", "QuickActions", "BottomNav", "Windows" } do
	check(mainUI:FindFirstChild(panel) ~= nil, "HUD missing panel: " .. panel)
end

-- Open and close ALL 6 UI windows + test RU/EN language switch!
local windowsMod = S.clientRequire(sp.StarterPlayerScripts.UI.Windows)
for _, winName in { "Collection", "Shop", "Upgrades", "Settings", "Events", "Rebirth" } do
	windowsMod.Open(winName)
	advance(0.3)
	check(windowsMod.Current == winName, "Window failed to open: " .. winName)
	check(mainUI.Windows:FindFirstChild(winName).Visible == true, winName .. " frame not visible")
end
windowsMod.Close()
advance(0.25)
check(windowsMod.Current == nil, "Window failed to close")

local okLang = rs.Remotes.SaveSetting:InvokeServer("Language", "ru")
check(okLang == true, "SaveSetting Language=ru failed")
advance(0.3)
check(p1:GetAttribute("SettingLanguage") == "ru", "SettingLanguage not updated to ru")
rs.Remotes.SaveSetting:InvokeServer("Language", "en")
advance(0.2)

-- ═══════════════════════════════════════════════════════════════════════════
-- PHASE 3: Conveyor Buying, Economy Income, Discovery & Selling
-- ═══════════════════════════════════════════════════════════════════════════
local Belt = S.clientRequire(rs.Shared.Modules.Belt)
local epoch, offset, speed = Belt.Decode(rs.World:GetAttribute("Belt"))

local affordableItem = nil
for _, item in rs.World.Conveyor:GetChildren() do
	local price = item:GetAttribute("Price")
	if price and price <= 100 then
		affordableItem = item
		break
	end
end
-- Advance conveyor if needed until a <=100 coin Goober is on the belt (CheapPity guarantees <=5 spawns)
local tries = 0
while not affordableItem and tries < 10 do
	advance(2.5)
	for _, item in rs.World.Conveyor:GetChildren() do
		if (item:GetAttribute("Price") or 999) <= 100 then
			affordableItem = item
			break
		end
	end
	tries += 1
end
check(affordableItem ~= nil, "No affordable starter Goober spawned on conveyor")

epoch, offset, speed = Belt.Decode(rs.World:GetAttribute("Belt"))
local itemPos = Belt.CFrameAt(Belt.Travel(epoch, offset, speed, H.time) - affordableItem:GetAttribute("Offset")).Position
p1.Character:PivotTo(CFrame.new(itemPos + Vector3.new(0, 3, 2)))

local itemName = affordableItem.Name
local itemPrice = affordableItem:GetAttribute("Price")
local buyOk, buyCode = rs.Remotes.BuyGoober:InvokeServer(itemName)
check(buyOk == true, "BuyGoober failed: " .. tostring(buyCode))
-- Buying the same conveyor item a second time MUST fail (anti-double-buy)
local buyDupOk, buyDupCode = rs.Remotes.BuyGoober:InvokeServer(itemName)
check(buyDupOk == false and buyDupCode == "Gone", "Double-buying conveyor item must fail with Gone")

check(p1:GetAttribute("Goobers") == 1, "Alice should own 1 Goober after purchase")
check(p1:GetAttribute("Discovered") >= 1, "Collection discovery did not register")
check(p1:GetAttribute("Income") >= 1, "Alice income did not increase after buying Goober")

-- Passive income over 6 seconds (+ quest completion reward!)
local coinsBefore = p1:GetAttribute("Coins")
advance(6.0, 0.25)
local coinsAfter = p1:GetAttribute("Coins")
check(coinsAfter > coinsBefore, string.format("Passive income did not accrue (%d -> %d)", coinsBefore, coinsAfter))

-- Buy a second Goober and test SellGoober
local secondItem = nil
for _, item in rs.World.Conveyor:GetChildren() do
	if (item:GetAttribute("Price") or 999999) <= p1:GetAttribute("Coins") then
		secondItem = item
		break
	end
end
if secondItem then
	epoch, offset, speed = Belt.Decode(rs.World:GetAttribute("Belt"))
	local pos2 = Belt.CFrameAt(Belt.Travel(epoch, offset, speed, H.time) - secondItem:GetAttribute("Offset")).Position
	p1.Character:PivotTo(CFrame.new(pos2 + Vector3.new(0, 3, 2)))
	check(rs.Remotes.BuyGoober:InvokeServer(secondItem.Name) == true, "Second BuyGoober failed")
	local ownedUid = base1.Goobers:GetChildren()[2].Name
	local preSellCoins = p1:GetAttribute("Coins")
	check(rs.Remotes.SellGoober:InvokeServer(ownedUid) == true, "SellGoober failed")
	check(p1:GetAttribute("Coins") > preSellCoins, "SellGoober did not refund coins")
	check(p1:GetAttribute("Goobers") == 1, "SellGoober did not remove Goober")
end

-- ═══════════════════════════════════════════════════════════════════════════
-- PHASE 4: Base Upgrades, Shield Protection & Intruder Ejection
-- ═══════════════════════════════════════════════════════════════════════════
-- Verify StudioTool is blocked when IsStudio == false!
check(rs.Remotes.StudioTool:InvokeServer("Coins") == false, "StudioTool must be rejected outside Studio")

-- Enable Studio mode briefly to grant coins for testing full upgrade tiers, boosts & rebirth
S.studio = true
for _ = 1, 6 do
	rs.Remotes.StudioTool:InvokeServer("Coins")
	advance(0.25)
end
S.studio = false
check(p1:GetAttribute("Coins") > 5_000_000, "Coins grant failed")

check(rs.Remotes.BuyUpgrade:InvokeServer("Base") == true, "BuyUpgrade Base failed")
check(rs.Remotes.BuyUpgrade:InvokeServer("Base") == true, "BuyUpgrade Base lv3 failed")
check(rs.Remotes.BuyUpgrade:InvokeServer("Income") == true, "BuyUpgrade Income failed")
check(rs.Remotes.BuyUpgrade:InvokeServer("Shield") == true, "BuyUpgrade Shield failed")
check(rs.Remotes.BuyUpgrade:InvokeServer("Decor") == true, "BuyUpgrade Decor failed")
advance(0.3)

check(p1:GetAttribute("Capacity") == 12, "Base Lv3 capacity should be 12")
check(base1.Upgrades:FindFirstChild("Base2") ~= nil and base1.Upgrades:FindFirstChild("Base3") ~= nil, "Base2/Base3 3D geometry not applied")
check(base1.Upgrades:FindFirstChild("Income1") ~= nil and base1.Upgrades:FindFirstChild("Shield1") ~= nil and base1.Upgrades:FindFirstChild("Decor1") ~= nil, "Upgrade 3D sets missing")

-- Move Bob inside Alice's base, then lock Alice's base -> Bob must be ejected outside!
p2.Character:PivotTo(base1:FindFirstChild("Origin").CFrame * CFrame.new(0, 3.5, -10))
local lockOk, lockCode = rs.Remotes.LockBase:InvokeServer()
check(lockOk == true, "LockBase failed: " .. tostring(lockCode))
check(base1.Barrier.CanCollide == true, "Barrier CanCollide must be true when locked")
local bobLocalAfterLock = base1:FindFirstChild("Origin").CFrame:PointToObjectSpace(p2.Character.PrimaryPart.Position)
check(bobLocalAfterLock.Z < -23, "Intruder Bob was not ejected outside locked base")

-- ═══════════════════════════════════════════════════════════════════════════
-- PHASE 5: Multiplayer Stealing (Success, Own-Base Reject, Locked Reject, BONK & Death Cancel)
-- ═══════════════════════════════════════════════════════════════════════════
-- Bob tries to steal from Alice's LOCKED base -> must fail with BaseLocked!
local aliceGooberUid = base1.Goobers:GetChildren()[1].Name
S.localPlayer = p2
p2.Character:PivotTo(base1:FindFirstChild("Origin").CFrame * CFrame.new(-9, 3.5, -9))
local lockedStealOk, lockedStealErr = rs.Remotes.StealBegin:InvokeServer(aliceGooberUid)
check(lockedStealOk == false and lockedStealErr == "BaseLocked", "Stealing from locked base must fail with BaseLocked")

-- Alice tries to steal her own Goober -> must fail with OwnGoober!
S.localPlayer = p1
p1.Character:PivotTo(base1:FindFirstChild("Origin").CFrame * CFrame.new(-9, 3.5, -9))
local ownStealOk, ownStealErr = rs.Remotes.StealBegin:InvokeServer(aliceGooberUid)
check(ownStealOk == false and ownStealErr == "OwnGoober", "Stealing own Goober must fail with OwnGoober")

-- Advance past Alice's shield duration so Bob can raid Alice!
advance(160, 1.0)
check(base1.Barrier.CanCollide == false, "Alice shield should have expired")

-- 5A: Bob steals Alice's Goober, Alice BONKs Bob mid-run -> Goober returns to Alice!
S.localPlayer = p2
p2.Character:PivotTo(base1:FindFirstChild("Origin").CFrame * CFrame.new(-9, 3.5, -9))
check(rs.Remotes.StealBegin:InvokeServer(aliceGooberUid) == true, "Bob StealBegin failed")
advance(1.75, 0.1)
local finOk1, finErr1 = rs.Remotes.StealFinish:InvokeServer(aliceGooberUid)
check(finOk1 == true, "Bob StealFinish failed: " .. tostring(finErr1))
check(p2:GetAttribute("Carrying") ~= "", "Bob Carrying attribute not set")
check(p2.Character.Humanoid.WalkSpeed < 20, "Thief WalkSpeed was not slowed while carrying")

-- Alice steps in front of Bob and swings SqueakyHammer -> BONK!
p2.Character:PivotTo(CFrame.new(0, 3.5, 50))
p1.Character:PivotTo(CFrame.lookAt(Vector3.new(0, 3.5, 45), Vector3.new(0, 3.5, 50)))
S.localPlayer = p1
local bonkOk, bonkRes = rs.Remotes.Bonk:InvokeServer()
check(bonkOk == true and bonkRes == "Hit", "Alice Bonk did not hit thief Bob: " .. tostring(bonkRes))
check(p2:GetAttribute("Carrying") == "", "Bob should have dropped Goober when bonked")
check(#base1.Goobers:GetChildren() == 1 and #base2.Goobers:GetChildren() == 0, "Goober did not return cleanly to Alice after bonk")

-- 5B: Bob steals again and dies mid-escape -> Goober returns to Alice without duplication!
advance(3.0, 0.5)
aliceGooberUid = base1.Goobers:GetChildren()[1].Name
S.localPlayer = p2
p2.Character:PivotTo(base1:FindFirstChild("Origin").CFrame * CFrame.new(-9, 3.5, -9))
check(rs.Remotes.StealBegin:InvokeServer(aliceGooberUid) == true, "Bob StealBegin #2 failed")
advance(1.75, 0.1)
check(rs.Remotes.StealFinish:InvokeServer(aliceGooberUid) == true, "Bob StealFinish #2 failed")
S:kill(p2)
advance(3.5, 0.25)
check(p2:GetAttribute("Carrying") == "", "Bob death did not cancel carry")
check(#base1.Goobers:GetChildren() == 1 and #base2.Goobers:GetChildren() == 0, "Goober duplicated or lost on thief death")

-- 5C: Bob steals and runs home step-by-step -> STEAL SUCCESS! Ownership & income move to Bob!
aliceGooberUid = base1.Goobers:GetChildren()[1].Name
p2.Character:PivotTo(base1:FindFirstChild("Origin").CFrame * CFrame.new(-9, 3.5, -9))
check(rs.Remotes.StealBegin:InvokeServer(aliceGooberUid) == true, "Bob StealBegin #3 failed")
advance(1.75, 0.1)
check(rs.Remotes.StealFinish:InvokeServer(aliceGooberUid) == true, "Bob StealFinish #3 failed")

-- Walk Bob smoothly from base1 to base2 at legal running speed (anti-teleport verified!)
local startPos = p2.Character.PrimaryPart.Position
local goalPos = (base2:FindFirstChild("Origin").CFrame * CFrame.new(0, 3.5, -12)).Position
for step = 1, 12 do
	local pos = startPos:Lerp(goalPos, step / 12)
	p2.Character:PivotTo(CFrame.new(pos))
	advance(0.4, 0.1)
end
check(p2:GetAttribute("Carrying") == "", "Bob should finish carrying upon reaching home")
check(#base1.Goobers:GetChildren() == 0, "Alice base should now have 0 Goobers")
check(#base2.Goobers:GetChildren() == 1, "Bob base should now own the stolen Goober")
check(p2:GetAttribute("Steals") == 1, "Bob Steals stat did not increment")
check(p2:GetAttribute("Income") > 0 and p1:GetAttribute("Income") == 0, "Incomes did not transfer after theft")

-- ═══════════════════════════════════════════════════════════════════════════
-- PHASE 6: Boost Shop, Random Events (RainbowHour, CrazyConveyor, FoodRain) & Rebirth
-- ═══════════════════════════════════════════════════════════════════════════
S.localPlayer = p1
check(rs.Remotes.BuyBoost:InvokeServer("SpeedSoda") == true, "BuyBoost SpeedSoda failed")
check(rs.Remotes.BuyBoost:InvokeServer("CoinFrenzy") == true, "BuyBoost CoinFrenzy failed")
check(rs.Remotes.BuyBoost:InvokeServer("MysteryBox") == true, "BuyBoost MysteryBox failed")
check(rs.Remotes.BuyBoost:InvokeServer("GoldenBox") == true, "BuyBoost GoldenBox failed")
check(p1:GetAttribute("Goobers") == 2, "Boxes should place 2 Goobers on Alice's base")

-- Test all 3 world events!
S.studio = true
for _, evName in { "RainbowHour", "CrazyConveyor", "FoodRain" } do
	check(rs.Remotes.StudioTool:InvokeServer(evName) == true, "Failed to start event: " .. evName)
	advance(1.5, 0.2)
	check(rs.World:GetAttribute("EventId") == evName, "World.EventId did not become " .. evName)
	if evName == "FoodRain" then
		local foods = rs.World.Foods:GetChildren()
		check(#foods > 0, "FoodRain did not spawn falling snacks")
		-- Wait for first snack to land, then walk Alice onto it to collect bonus coins!
		advance(3.0, 0.2)
		local firstFood = rs.World.Foods:GetChildren()[1]
		local foodPos = firstFood:GetAttribute("Position")
		local preFoodCoins = p1:GetAttribute("Coins")
		p1.Character:PivotTo(CFrame.new(foodPos + Vector3.new(0, 2, 0)))
		advance(0.5, 0.2)
		check(p1:GetAttribute("Coins") > preFoodCoins, "FoodRain snack pickup did not reward coins")
	end
end
rs.Remotes.StudioTool:InvokeServer("StopEvent")
S.studio = false
advance(0.3)

-- Unlock >= 8 Goober species via MysteryBox/GoldenBox to qualify for Rebirth, then Rebirth!
while (p1:GetAttribute("Discovered") or 0) < 8 do
	if (p1:GetAttribute("Goobers") or 0) >= (p1:GetAttribute("Capacity") or 12) then
		local uid = base1.Goobers:GetChildren()[1].Name
		rs.Remotes.SellGoober:InvokeServer(uid)
	end
	S.studio = true
	rs.Remotes.StudioTool:InvokeServer("Coins")
	S.studio = false
	local box = if math.random() < 0.5 then "MysteryBox" else "GoldenBox"
	rs.Remotes.BuyBoost:InvokeServer(box)
	advance(0.1)
end
S.studio = true
rs.Remotes.StudioTool:InvokeServer("Coins")
S.studio = false

-- Accidental rebirth without confirmation string MUST be rejected!
check(rs.Remotes.Rebirth:InvokeServer("wrong") == false, "Rebirth without confirmation must be rejected")
local rebOk, rebErr = rs.Remotes.Rebirth:InvokeServer("REBIRTH")
check(rebOk == true, "Rebirth failed: " .. tostring(rebErr))
check(p1:GetAttribute("Rebirths") == 1, "Rebirths should be 1")
check(p1:GetAttribute("Goobers") == 0, "Rebirth should clear base Goobers")
check(base1.Upgrades:FindFirstChild("Rebirth1") ~= nil, "Rebirth1 trophy visual not applied to base")

-- Buy a starter Goober from the conveyor with post-Rebirth starting coins (500), then test Leave -> Release -> Rejoin!
check(p1:GetAttribute("Coins") == 500, "Post-rebirth starting coins should be 500")
local postRebItem = nil
for _ = 1, 8 do
	for _, item in rs.World.Conveyor:GetChildren() do
		if (item:GetAttribute("Price") or 999999) <= 500 then
			postRebItem = item
			break
		end
	end
	if postRebItem then break end
	advance(2.5)
end
check(postRebItem ~= nil, "No post-rebirth Goober<=500 found on conveyor")
epoch, offset, speed = Belt.Decode(rs.World:GetAttribute("Belt"))
local prPos = Belt.CFrameAt(Belt.Travel(epoch, offset, speed, H.time) - postRebItem:GetAttribute("Offset")).Position
p1.Character:PivotTo(CFrame.new(prPos + Vector3.new(0, 3, 2)))
check(rs.Remotes.BuyGoober:InvokeServer(postRebItem.Name) == true, "Post-rebirth BuyGoober failed")
advance(0.3)
check(p1:GetAttribute("Goobers") == 1, "Post-rebirth Goober missing")
check((p1:GetAttribute("Multiplier") or 1) > 1.5, "Post-rebirth income multiplier not active")
local savedUpgradeBase = p1:GetAttribute("UpgradeBase")
local savedDiscovered = p1:GetAttribute("Discovered")

leavePlayer(p1)
advance(0.5)
check(base1:GetAttribute("OwnerUserId") == 0, "Base1 was not freed when Alice left")
check(#base1.Goobers:GetChildren() == 0, "Base1 Goobers were not cleared on leave")
check(base1.Upgrades:FindFirstChild("Base3") == nil and base1.Upgrades:FindFirstChild("Base1") ~= nil, "Base1 upgrades were not reset cleanly on leave")

-- Alice rejoins -> her DataStore save restores Rebirths=1, UpgradeBase=3, Collection, and 1 Goober without duplicates!
local p1Rejoined = joinPlayer(101, "Alice")
S.localPlayer = p1Rejoined
advance(1.0)
check(p1Rejoined:GetAttribute("Ready") == true, "Rejoined Alice not Ready")
check(p1Rejoined:GetAttribute("Rebirths") == 1, "DataStore did not restore Rebirths=1")
check(p1Rejoined:GetAttribute("UpgradeBase") == savedUpgradeBase, "DataStore did not restore UpgradeBase")
check(p1Rejoined:GetAttribute("Discovered") == savedDiscovered, "DataStore did not restore Collection")
check(p1Rejoined:GetAttribute("Goobers") == 1, "DataStore did not restore exact 1 Goober (or duplicated it)")

-- Finally test BindToClose graceful server shutdown
local modules = 0
for _, service in { place:GetService("ServerScriptService"), rs, sp } do
	for _, instance in service:GetDescendants() do
		if instance.ClassName == "ModuleScript" then
			modules += 1
			check(S.loaded[instance:GetFullName()], "module is never required: " .. instance:GetFullName())
		end
	end
end
print(modules .. " ModuleScripts loaded through require without errors")
check(S:shutdown(), "shutdown needed more than 30 seconds")
check(#H.errors == 0, #H.errors .. " script errors, first: " .. tostring(H.errors[1]))
for _, id in { 101, 202 } do
	check(H.read(S.store, id).Lock == nil, "profile stays locked after shutdown")
end

print(string.format("End-to-end run finished: %d assertions, %d script errors", checks, #H.errors))
