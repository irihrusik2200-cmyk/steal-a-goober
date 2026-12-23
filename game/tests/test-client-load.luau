--[[
	Work the client has to do with eight completely filled bases (160 Goobers).
	Counts operations, because they are the same on every device. This is NOT a frame rate measurement.
]]
local H = require("./harness")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local check = H.check

local Vector2 = roblox.Vector2
print("Client load")

local function scripts(server)
	return server.place:GetService("StarterPlayer").StarterPlayerScripts
end

-- eight completely filled bases
local function fullWorld(profile)
	local server = H.server({ name = "S", full = true })
	server.touch = profile.touch
	server.viewport = Vector2.new(profile.size[1], profile.size[2])
	H.advance(0.5)
	for id = 1, 8 do
		server:join(id)
	end
	H.advance(3)
	local list = server.require(server.storage.Shared.CreatureData).List
	for index, player in server.online do
		local session = server:session(player)
		for _, track in { "Base", "Income", "Shield", "Decor" } do
			session.Data.Upgrades[track] = server.require(server.storage.Shared.Configs.UpgradeConfig).Tracks[track].Max
		end
		for slot = 1, 20 do
			server:service("CreatureService"):Create(session, list[(slot + index) % 20 + 1].Id, "Normal", slot)
		end
		server:service("BaseService"):ApplyVisuals(session)
	end
	server:startClient(server.online[1])
	H.advance(3, 0.5)
	if profile.low then
		server:call(server.online[1], "SaveSetting", "LowGraphics", "true")
		H.advance(1)
	end
	return server
end

local function census(server)
	local controller = server.clientRequire(scripts(server).Controllers.CreatureController)
	local result = { full = 0, resting = 0, emitters = 0, lights = 0, goobers = 0 }
	for _, view in controller.Views do
		local rig = view.Rig
		result.goobers += 1
		result.full += if rig.Far then 0 else 1
		for _ in if rig.Far then rig.Small else {} do
			result.resting += 1
		end
	end
	for _, object in server.workspace:GetDescendants() do
		if object:IsA("ParticleEmitter") and object.Enabled then
			result.emitters += 1
		elseif object:IsA("Light") and object.Enabled then
			result.lights += 1
		end
	end
	return result, controller
end

local PROFILES = {
	{ name = "phone 844x390", touch = true, size = { 844, 390 }, fps = { 60, 30, 20 } },
	{ name = "phone 844x390, Low detail", touch = true, size = { 844, 390 }, fps = { 30 }, low = true },
	{ name = "PC 1280x720", touch = false, size = { 1280, 720 }, fps = { 60 } },
}

H.test("160 Goobers on 8 full bases: work per frame (operation counts, not FPS)", function()
	for _, profile in PROFILES do
		local server = fullWorld(profile)
		local goobers = server.workspace.LocalGoobers:GetChildren()
		local belt = #server.storage.World.Conveyor:GetChildren()
		check(#goobers == 160 + belt, `{#goobers} models for 160 + {belt} Goobers`)
		local parts, allLights, allEmitters = 0, 0, 0
		for _, object in server.workspace:GetDescendants() do
			parts += if object:IsA("BasePart") then 1 else 0
			allLights += if object:IsA("Light") then 1 else 0
			allEmitters += if object:IsA("ParticleEmitter") then 1 else 0
		end
		print(`        {profile.name}: {parts} parts, {allLights} lights and {allEmitters} particle emitters exist in the world`)
		local base = server:base(server.online[1]).CFrame
		local views = {
			{ "own base", CFrame.lookAt((base * CFrame.new(0, 14, -24)).Position, base.Position) },
			{ "plaza", CFrame.lookAt(Vector3.new(0, 18, 60), Vector3.new(0, 4, 0)) },
			{ "high above", CFrame.lookAt(Vector3.new(0, 90, 60), Vector3.zero) },
		}
		for _, fps in profile.fps do
			for _, view in views do
				server.camera.CFrame = view[2]
				H.advance(8, 1 / fps) -- the automatic detail settles for this frame rate
				local start, frames, largest, overBudget = H.moved, 30, 0, 0
				local _, controller = census(server)
				for _ = 1, frames do
					local before = H.moved
					H.advance(1 / fps, 1 / fps)
					largest = math.max(largest, H.moved - before)
					local last = controller.LastFrame
					if last then
						-- the shared part of a frame may exceed its budget by one Goober at most
						overBudget = math.max(overBudget, last.Shared - last.Budget)
					end
				end
				local now = census(server)
				local average = (H.moved - start) / frames
				print(string.format("          %2d fps %-10s  avg %4d  max %4d parts/frame  %6d /s | full detail %3d of %d, %4d details resting, %2d emitters, %2d lights on",
					fps, view[1], average, largest, average * fps, now.full, now.goobers, now.resting, now.emitters, now.lights))
				check(overBudget <= 160, `shared work exceeded its budget by {overBudget} parts`)
				if controller.LastFrame then
					check(now.lights <= (if profile.low then 6 elseif profile.touch then 10 else 24) + 4, now.lights .. " lights are on")
				end
			end
		end
	end
end)

H.test("graphics settings work separately; a device that stays slow loses shadows first", function()
	local server = fullWorld({ touch = true, size = { 844, 390 } })
	local player = server.online[1]
	local lighting = server.place:GetService("Lighting")
	local base = server:base(player).CFrame
	server.camera.CFrame = CFrame.lookAt((base * CFrame.new(0, 14, -24)).Position, base.Position)
	H.advance(4, 1 / 60)
	local normal = census(server)
	check(normal.emitters > 0 and normal.lights > 0 and lighting.GlobalShadows == true, "effects are off by default")

	server:call(player, "SaveSetting", "Effects", "false")
	H.advance(2, 1 / 60)
	local without = census(server)
	check(without.emitters == 0 and without.lights == 0, `{without.emitters} emitters and {without.lights} lights stay on`)
	check(lighting.GlobalShadows == true and without.full == normal.full, "the particle switch changed something else")
	server:call(player, "SaveSetting", "Effects", "true")

	H.advance(1)
	server:call(player, "SaveSetting", "Shadows", "false")
	H.advance(1, 1 / 60)
	check(lighting.GlobalShadows == false and census(server).emitters > 0, "shadow switch")
	server:call(player, "SaveSetting", "Shadows", "true")
	H.advance(1, 1 / 60)
	check(lighting.GlobalShadows == true, "shadows did not come back")

	H.advance(1)
	server:call(player, "SaveSetting", "LowGraphics", "true")
	H.advance(4, 1 / 60)
	local low = census(server)
	check(low.full < normal.full and lighting.GlobalShadows == true, "Low detail did nothing or touched the shadows")
	server:call(player, "SaveSetting", "LowGraphics", "false")

	H.advance(40, 1 / 15) -- a long stretch of slow frames
	check(lighting.GlobalShadows == false, "shadows stay on although the device cannot keep up")
	-- settings survive a rejoin
	H.advance(1)
	server:call(player, "SaveSetting", "Effects", "false")
	H.client = nil
	server:leave(player)
	H.advance(3)
	local again = server:join(1)
	H.advance(3)
	check(again:GetAttribute("SettingEffects") == false and again:GetAttribute("SettingShadows") == true, "settings were not saved")
end)

H.test("static parts stay exactly where a full update would put them", function()
	local bench = H.server({ name = "S", full = true })
	H.advance(0.5)
	bench:join(1)
	H.advance(2)
	bench:startClient(bench.online[1])
	H.advance(1)
	local Rig = bench.clientRequire(bench.place:GetService("StarterPlayer").StarterPlayerScripts.Controllers.GooberRig)
	if not Rig.Pose then
		return
	end
	local root, elsewhere = CFrame.new(10, 2, 30) * CFrame.Angles(0, 1, 0), CFrame.new(-40, 0, 5)
	local list = bench.require(bench.storage.Shared.CreatureData).List
	for _, entry in list do
		local quick, full = Rig.Acquire(entry.Id, "Normal"), Rig.Acquire(entry.Id, "Normal")
		quick.Phase, full.Phase = 0, 0
		local function pose(rig, target, clock)
			local parts, targets = {}, {}
			rig:Pose(target, clock, parts, targets)
			for index, part in parts do
				part.CFrame = targets[index]
			end
			return #parts
		end
		pose(quick, elsewhere, 1)
		local all = pose(quick, root, 2)
		local fewer = pose(quick, root, 3.3)
		pose(full, root, 3.3)
		check(fewer <= all, "static parts were not skipped")
		for index, part in quick.Parts do
			local other = full.Parts[index]
			check((part.CFrame.Position - other.CFrame.Position).Magnitude < 0.001, entry.Id .. " is posed differently")
			check((part.CFrame.LookVector - other.CFrame.LookVector).Magnitude < 0.001, entry.Id .. " is rotated differently")
		end
	end
end)

H.test("distant details rest and come back completely", function()
	local bench = H.server({ name = "S", full = true })
	bench.touch = true
	H.advance(0.5)
	bench:join(1)
	H.advance(2)
	bench:startClient(bench.online[1])
	H.advance(1)
	local Rig = bench.clientRequire(bench.place:GetService("StarterPlayer").StarterPlayerScripts.Controllers.GooberRig)
	for _, entry in bench.require(bench.storage.Shared.CreatureData).List do
		local rig = Rig.Acquire(entry.Id, "Normal")
		local function pose(root)
			local parts, targets = {}, {}
			check(rig:Pose(root, 5, parts, targets) == #parts, "Pose reports a wrong number of parts")
			for index, part in parts do
				part.CFrame = targets[index]
			end
			return #parts
		end
		local near = pose(CFrame.new(0, 0, 0))
		rig:SetFar(true)
		local far = pose(CFrame.new(50, 0, 0))
		check(far < near, entry.Id .. " saves nothing")
		rig:SetFar(false)
		pose(CFrame.new(50, 0, 0))
		for index, part in rig.Parts do
			local ok, modifier = pcall(function()
				return part.LocalTransparencyModifier
			end)
			check(not ok or modifier == 0, entry.Id .. " stays partly invisible")
			check(ok == (rig.Small[index] == true), "test setup: unexpected modifier")
			check((part.CFrame.Position - Vector3.new(50, 3, 0)).Magnitude < 12, entry.Id .. " lost a detail on the way")
		end
	end
end)

H.test("long session: models, loops and listeners do not pile up", function()
	local bench = H.server({ name = "S", full = true })
	H.advance(0.5)
	bench:join(1)
	bench:join(2)
	H.advance(3)
	bench:startClient(bench.online[1])
	H.advance(4)
	local function measure()
		H.advance(20) -- effects fade out
		local running = bench.run
		return #running.Heartbeat.listeners + #running.PreRender.listeners + #running.PreSimulation.listeners,
			#bench.workspace.LocalGoobers:GetChildren()
	end
	local events = bench:service("EventService")
	events:Finish()
	events:Begin("FoodRain")
	H.advance(50)
	events:Finish()
	local loops, _ = measure()
	local connections, before = H.connections(bench)
	for _ = 1, 4 do
		for _, id in { "FoodRain", "CrazyConveyor", "RainbowHour" } do
			events:Finish()
			events:Begin(id)
			H.advance(30)
		end
		events:Finish()
	end
	local loopsAfter, models = measure()
	check(loopsAfter <= loops, `render loops grew from {loops} to {loopsAfter}`)
	local connectionsAfter, after = H.connections(bench)
	for name, value in after do
		if value > (before[name] or 0) + 3 then
			print(`        more: {name} {before[name] or 0} -> {value}`)
		end
	end
	print(`        {loops} frame loops; open connections {connections} -> {connectionsAfter}`)
	check(connectionsAfter <= connections * 1.15, `connections grew from {connections} to {connectionsAfter}`)
	local expected = #bench.storage.World.Conveyor:GetChildren()
	for index = 1, 8 do
		expected += #bench.workspace.Bases["Base" .. index].Goobers:GetChildren()
	end
	check(models == expected, `{models} models for {expected} Goobers`)
end)

H.finish("Client load")
