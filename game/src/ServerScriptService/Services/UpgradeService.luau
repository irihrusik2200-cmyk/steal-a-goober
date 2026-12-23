-- Permanent base upgrades.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UpgradeConfig = require(Shared.Configs.UpgradeConfig)

local UpgradeService = {}

local services: any

function UpgradeService:Init(registry)
	services = registry
end

function UpgradeService:Buy(session: any, track: string): (boolean, string?)
	if not UpgradeConfig.Tracks[track] then
		return false, "BadRequest"
	end
	local upgrades = session.Data.Upgrades
	local cost = UpgradeConfig.NextCost(track, upgrades[track])
	if not cost then
		return false, "MaxLevel"
	end
	if not services.EconomyService:Spend(session, cost) then
		return false, "NoCoins"
	end
	upgrades[track] += 1
	services.BaseService:ApplyVisuals(session)
	services.EconomyService:Recalculate(session)
	services.PlayerService:UpdateSpeed(session)
	services.PlayerService:Publish(session)
	services.PlayerService:Notify(session, "upgraded", "success", { track = track, level = upgrades[track] })
	services.PlayerService:Effect("Upgrade", { Base = session.Base.Index, UserId = session.UserId })
	services.PlayerService:RequestSave(session)
	services.QuestService:Progress(session, "Upgrade", 1)
	return true
end

function UpgradeService:Start()
	services.RemoteGuard.Bind("BuyUpgrade", { Types = { "string" }, Rate = 4, Burst = 6 }, function(session, track)
		return self:Buy(session, track)
	end)
end

return UpgradeService
