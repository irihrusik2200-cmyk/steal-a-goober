-- Four upgrade tracks. Every level also adds a visual set from ServerStorage.BaseLevels
-- (Base2..Base6, Income1..Income10, Shield1..Shield5, Decor1..Decor5).
local UpgradeConfig = {}

UpgradeConfig.Order = { "Base", "Income", "Shield", "Decor" }

UpgradeConfig.Tracks = {
	Base = {
		Icon = "🏠",
		Min = 1,
		Max = 6,
		Costs = { 600, 4_000, 30_000, 220_000, 1_800_000 },
		Color = Color3.fromRGB(76, 190, 255),
	},
	Income = {
		Icon = "💰",
		Min = 0,
		Max = 10,
		Costs = { 250, 750, 2_250, 7_000, 20_000, 60_000, 180_000, 550_000, 1_650_000, 5_000_000 },
		Color = Color3.fromRGB(255, 196, 46),
	},
	Shield = {
		Icon = "🔒",
		Min = 0,
		Max = 5,
		Costs = { 400, 2_500, 18_000, 130_000, 900_000 },
		Color = Color3.fromRGB(120, 130, 255),
	},
	Decor = {
		Icon = "🌸",
		Min = 0,
		Max = 5,
		Costs = { 300, 2_000, 15_000, 110_000, 800_000 },
		Color = Color3.fromRGB(255, 122, 190),
	},
}

local CAPACITY = { 6, 8, 12, 14, 18, 20 }

function UpgradeConfig.Capacity(baseLevel: number): number
	return CAPACITY[math.clamp(baseLevel, 1, #CAPACITY)]
end

function UpgradeConfig.IncomeMultiplier(level: number): number
	return 1 + 0.1 * level
end

function UpgradeConfig.ShieldBonus(level: number): (number, number)
	return 8 * level, 5 * level -- extra seconds of protection, seconds removed from the cooldown
end

function UpgradeConfig.SpeedBonus(level: number): number
	return level
end

-- Price of the next level or nil when the track is maxed out.
function UpgradeConfig.NextCost(track: string, level: number): number?
	local config = UpgradeConfig.Tracks[track]
	if not config or level >= config.Max then
		return nil
	end
	return config.Costs[level - config.Min + 1]
end

return UpgradeConfig
