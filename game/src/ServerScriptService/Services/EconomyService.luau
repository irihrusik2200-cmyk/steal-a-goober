-- Coins. Only this module changes balances; income is paid once per second by the server clock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureData = require(Shared.CreatureData)
local GameConfig = require(Shared.Configs.GameConfig)
local Guard = require(Shared.Modules.Guard)
local ShopConfig = require(Shared.Configs.ShopConfig)
local UpgradeConfig = require(Shared.Configs.UpgradeConfig)

local EconomyService = {}

local services: any

function EconomyService:Init(registry)
	services = registry
end

function EconomyService:Multiplier(session: any): number
	local data = session.Data
	local multiplier = UpgradeConfig.IncomeMultiplier(data.Upgrades.Income)
		* (1 + GameConfig.Rebirth.IncomeBonus * data.Rebirths)
	if (session.Boosts.CoinFrenzy or 0) > workspace:GetServerTimeNow() then
		multiplier *= ShopConfig.Items.CoinFrenzy.IncomeMultiplier
	end
	return multiplier
end

-- Call after every change of creatures, upgrades, boosts or rebirths.
function EconomyService:Recalculate(session: any)
	local income = 0
	for _, creature in session.Creatures do
		if creature.State == "Idle" then
			income += CreatureData.Income(creature.Id, creature.Variant)
		end
	end
	local multiplier = self:Multiplier(session)
	session.Income = income * multiplier
	session.Base.Model:SetAttribute("Income", session.Income)
	session.Base.Model:SetAttribute("Multiplier", multiplier)
	if session.Player then
		session.Player:SetAttribute("Income", session.Income)
		session.Player:SetAttribute("Multiplier", multiplier)
	end
end

function EconomyService:Add(session: any, amount: number)
	if amount ~= amount or amount <= 0 then
		return
	end
	local data = session.Data
	data.Coins = math.min(GameConfig.MaxCoins, data.Coins + amount)
	data.TotalEarned += amount
	self:_publish(session)
end

-- Returns false and changes nothing when the player cannot afford it.
function EconomyService:Spend(session: any, amount: number): boolean
	local data = session.Data
	if amount ~= amount or amount < 0 or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	self:_publish(session)
	return true
end

function EconomyService:_publish(session: any)
	local player = session.Player
	if player then
		local coins = math.floor(session.Data.Coins)
		player:SetAttribute("Coins", coins)
		local stats = player:FindFirstChild("leaderstats")
		if stats then
			stats.Coins.Value = coins
		end
	end
end

function EconomyService:Step(dt: number)
	-- a hiccup of the server never pays more than a few seconds at once
	local seconds = math.min(dt, 5)
	for _, session in services.PlayerService.Sessions do
		if session.Ready and not session.Closing and session.Income > 0 then
			Guard("EconomyService", self.Add, self, session, session.Income * seconds)
		end
	end
end

return EconomyService
