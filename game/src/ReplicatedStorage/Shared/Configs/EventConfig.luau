-- Random world events. The server decides, clients only draw the effects.
local EventConfig = {}

EventConfig.FirstDelay = 75
EventConfig.MinInterval = 150
EventConfig.MaxInterval = 210

EventConfig.Order = { "RainbowHour", "CrazyConveyor", "FoodRain" }

EventConfig.Events = {
	RainbowHour = {
		Icon = "🌈",
		Duration = 90,
		Color = Color3.fromRGB(255, 110, 200),
		RarityBoost = { Rare = 2.2, Epic = 3, Legendary = 4 },
		VariantBoost = 3,
		SpeedMultiplier = 1,
		IntervalMultiplier = 1,
	},
	CrazyConveyor = {
		Icon = "⚡",
		Duration = 60,
		Color = Color3.fromRGB(255, 176, 32),
		RarityBoost = {},
		VariantBoost = 7,
		SpeedMultiplier = 2,
		IntervalMultiplier = 0.45,
	},
	FoodRain = {
		Icon = "🍕",
		Duration = 45,
		Color = Color3.fromRGB(86, 208, 92),
		RarityBoost = {},
		VariantBoost = 1,
		SpeedMultiplier = 1,
		IntervalMultiplier = 1,
		SpawnInterval = 0.4,
		MaxAlive = 48,
		FallTime = 2.6,
		LifeTime = 14,
		PickupRadius = 5.5,
		BaseReward = 6,
		IncomeSeconds = 1.5, -- each snack is worth a moment of income, never more
		MinRadius = 41,
		MaxRadius = 62,
	},
}

EventConfig.Foods = { "Pizza", "Donut", "Burger", "Apple", "Icecream", "Cheese" }

return EventConfig
