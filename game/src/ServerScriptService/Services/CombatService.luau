-- The Squeaky Hammer: harmless, but a bonked thief drops the stolen Goober.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Configs.GameConfig)

local CONFIG = GameConfig.Combat

local CombatService = {}

local services: any
local remotes = ReplicatedStorage:WaitForChild("Remotes")

function CombatService:Init(registry)
	services = registry
end

function CombatService:Swing(session: any): (boolean, string?)
	local now = os.clock()
	if now - (session.LastSwing or 0) < CONFIG.Cooldown then
		return false, "TooFast"
	end
	if session.Carry then
		return false, "Carrying"
	end
	local root, humanoid = services.PlayerService:Body(session)
	if not root or not humanoid or (session.StunnedUntil or 0) > now then
		return false, "NotReady"
	end
	session.LastSwing = now

	local character = session.Player.Character
	local tool = character:FindFirstChild("SqueakyHammer")
	if not tool then
		local backpack = session.Player:FindFirstChildOfClass("Backpack")
		tool = backpack and backpack:FindFirstChild("SqueakyHammer")
		if tool then
			humanoid:EquipTool(tool)
		end
	end

	local hits = 0
	for _, other in services.PlayerService.Sessions do
		if other ~= session and (other.ImmuneUntil or 0) < now then
			local otherRoot = services.PlayerService:Body(other)
			if otherRoot then
				local offset = otherRoot.Position - root.Position
				local localPoint = root.CFrame:PointToObjectSpace(otherRoot.Position)
				-- in front of the player or practically touching
				if offset.Magnitude <= CONFIG.Range and (localPoint.Z < 1.5 or offset.Magnitude < 5) then
					hits += 1
					other.StunnedUntil = now + CONFIG.StunTime
					other.ImmuneUntil = now + CONFIG.ImmunityTime
					local flat = Vector3.new(offset.X, 0, offset.Z)
					local push = if flat.Magnitude > 0.1 then flat.Unit else root.CFrame.LookVector
					services.PlayerService:UpdateSpeed(other)
					remotes.Knockback:FireClient(other.Player, push * 42 + Vector3.new(0, 32, 0))
					services.PlayerService:Effect("Bonk", { Position = otherRoot.Position })
					if other.Carry then
						services.PlayerService:Notify(session, "bonkedThief", "success", { name = other.Name })
						services.StealService:Cancel(other, "bonked")
					end
				end
			end
		end
	end
	return true, if hits > 0 then "Hit" else "Miss"
end

function CombatService:Start()
	services.RemoteGuard.Bind("Bonk", { Rate = 2, Burst = 3 }, function(session)
		return self:Swing(session)
	end)
end

return CombatService
