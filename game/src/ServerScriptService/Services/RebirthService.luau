-- Rebirth: coins and Goobers go back to the start, the income multiplier and base trophies stay forever.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Configs.GameConfig)
local Rebirth = require(Shared.Modules.Rebirth)

local RebirthService = {}

local services: any

function RebirthService:Init(registry)
	services = registry
end

function RebirthService:Perform(session: any, confirmation: string): (boolean, string?)
	if confirmation ~= "REBIRTH" then
		return false, "BadRequest"
	end
	if session.Carry then
		return false, "Carrying"
	end
	if services.TransferService:HasOpen(session) then
		return false, "Settling"
	end
	local data = session.Data
	local cost, species = Rebirth.Requirements(data.Rebirths)
	if data.Coins < cost then
		return false, "NoCoins"
	end
	if services.DiscoveryService:Count(session) < species then
		return false, "NoSpecies"
	end

	services.StealService:CancelAgainst(session, "ownerLeft")
	services.CreatureService:Clear(session)
	data.Rebirths += 1
	data.Coins = GameConfig.StartCoins + GameConfig.Rebirth.StartCoinsBonus * data.Rebirths
	services.BaseService:ApplyVisuals(session)
	session.Base.Model:SetAttribute("Rebirths", data.Rebirths)
	services.EconomyService:Recalculate(session)
	services.PlayerService:Publish(session)
	services.PlayerService:Notify(session, "rebirthDone", "success", { count = data.Rebirths })
	services.PlayerService:Effect("Rebirth", { Base = session.Base.Index, UserId = session.UserId, Name = session.Name })
	services.QuestService:Progress(session, "Rebirth", 1)
	services.PlayerService:RequestSave(session)
	return true
end

function RebirthService:Start()
	services.RemoteGuard.Bind("Rebirth", { Types = { "string" }, Rate = 0.5, Burst = 2 }, function(session, confirmation)
		return self:Perform(session, confirmation)
	end)
end

return RebirthService
