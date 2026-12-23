-- Boost shop. Everything costs in-game coins only, prices scale with income so boosts never break the economy.
local ShopConfig = {}

ShopConfig.Order = { "SpeedSoda", "CoinFrenzy", "LuckyClover", "ShieldBattery", "MysteryBox", "GoldenBox" }

ShopConfig.Items = {
	SpeedSoda = {
		Icon = "🥤",
		Color = Color3.fromRGB(64, 196, 255),
		BasePrice = 120,
		IncomeSeconds = 8,
		Duration = 90,
		Cooldown = 0,
		SpeedMultiplier = 1.35,
	},
	CoinFrenzy = {
		Icon = "💰",
		Color = Color3.fromRGB(255, 190, 40),
		BasePrice = 200,
		IncomeSeconds = 30,
		Duration = 60,
		Cooldown = 240,
		IncomeMultiplier = 2,
	},
	LuckyClover = {
		Icon = "🍀",
		Color = Color3.fromRGB(86, 208, 92),
		BasePrice = 2_500,
		IncomeSeconds = 10,
		Duration = 0,
		Cooldown = 45,
	},
	ShieldBattery = {
		Icon = "🔋",
		Color = Color3.fromRGB(130, 122, 255),
		BasePrice = 250,
		IncomeSeconds = 15,
		Duration = 0,
		Cooldown = 0,
	},
	MysteryBox = {
		Icon = "🎁",
		Color = Color3.fromRGB(255, 110, 180),
		BasePrice = 25_000,
		IncomeSeconds = 0,
		Duration = 0,
		Cooldown = 0,
		Odds = { Uncommon = 70, Rare = 28, Epic = 2 },
	},
	GoldenBox = {
		Icon = "👑",
		Color = Color3.fromRGB(255, 150, 40),
		BasePrice = 500_000,
		IncomeSeconds = 0,
		Duration = 0,
		Cooldown = 0,
		Odds = { Rare = 60, Epic = 37, Legendary = 3 },
	},
}

function ShopConfig.Price(id: string, income: number): number
	local item = ShopConfig.Items[id]
	return math.floor(math.max(item.BasePrice, item.IncomeSeconds * math.max(0, income)))
end

return ShopConfig
