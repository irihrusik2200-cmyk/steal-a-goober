-- Boosts and surprise boxes, paid with coins.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShopConfig = require(Shared.Configs.ShopConfig)

local ShopService = {}

local services: any

function ShopService:Init(registry)
	services = registry
end

-- Income without a running Coin Frenzy, so the boost never raises its own price.
function ShopService:_plainIncome(session: any): number
	local boosted = (session.Boosts.CoinFrenzy or 0) > workspace:GetServerTimeNow()
	return if boosted then session.Income / ShopConfig.Items.CoinFrenzy.IncomeMultiplier else session.Income
end

local ACTIONS = {}

function ACTIONS.SpeedSoda(session, item, now)
	session.Boosts.SpeedSoda = math.max(session.Boosts.SpeedSoda or 0, now) + item.Duration
	session.Player:SetAttribute("BoostSpeedSoda", session.Boosts.SpeedSoda)
	services.PlayerService:UpdateSpeed(session)
end

function ACTIONS.CoinFrenzy(session, item, now)
	session.Boosts.CoinFrenzy = now + item.Duration
	session.Player:SetAttribute("BoostCoinFrenzy", session.Boosts.CoinFrenzy)
	services.EconomyService:Recalculate(session)
end

function ACTIONS.LuckyClover()
	local conveyor = services.ConveyorService
	conveyor.ForcedRarity = conveyor:PickRarity({ Rare = 82, Epic = 16, Legendary = 2 })
end

function ACTIONS.ShieldBattery(session)
	services.BaseService:ResetCooldown(session)
end

local function openBox(session, item)
	local conveyor = services.ConveyorService
	local id = conveyor:PickCreature(conveyor:PickRarity(item.Odds))
	local variant = conveyor:PickVariant(1)
	local spot = session.Base.SpawnCFrame.Position + Vector3.new(0, 14, 0)
	services.CreatureService:Create(session, id, variant, nil, spot)
	services.EconomyService:Recalculate(session)
	services.PlayerService:Publish(session)
	services.DiscoveryService:Register(session, id, variant)
	services.PlayerService:RequestSave(session)
	services.PlayerService:Notify(session, "boxOpened", "success", { creature = id })
	services.QuestService:Progress(session, "Own", 0)
end
ACTIONS.MysteryBox = openBox
ACTIONS.GoldenBox = openBox

function ShopService:Buy(session: any, id: string): (boolean, string?)
	local item = ShopConfig.Items[id]
	if not item then
		return false, "BadRequest"
	end
	local now = workspace:GetServerTimeNow()
	if (session.ShopReady[id] or 0) > now then
		return false, "Cooldown"
	end
	if item.Odds and not services.CreatureService:HasRoom(session) then
		return false, "NoRoom"
	end
	if id == "ShieldBattery" and session.Base.CooldownUntil <= now then
		return false, "ShieldReady"
	end
	if id == "LuckyClover" and services.ConveyorService.ForcedRarity then
		return false, "Cooldown"
	end
	if not services.EconomyService:Spend(session, ShopConfig.Price(id, self:_plainIncome(session))) then
		return false, "NoCoins"
	end
	if item.Cooldown > 0 then
		session.ShopReady[id] = now + item.Duration + item.Cooldown
		session.Player:SetAttribute("Ready" .. id, session.ShopReady[id])
	end
	ACTIONS[id](session, item, now)
	if not item.Odds then
		services.PlayerService:Notify(session, "boost" .. id, "success")
	end
	return true
end

function ShopService:Start()
	services.RemoteGuard.Bind("BuyBoost", { Types = { "string" }, Rate = 3, Burst = 4 }, function(session, id)
		return self:Buy(session, id)
	end)
end

return ShopService
