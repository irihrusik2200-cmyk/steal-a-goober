-- Rarities and colour variants ("mutations") of Goobers.
local RarityConfig = {}

RarityConfig.Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

RarityConfig.Rarities = {
	Common = {
		Index = 1,
		Weight = 58,
		Color = Color3.fromRGB(150, 172, 205),
		Dark = Color3.fromRGB(86, 104, 138),
		Name = { en = "COMMON", ru = "ОБЫЧНЫЙ" },
	},
	Uncommon = {
		Index = 2,
		Weight = 29,
		Color = Color3.fromRGB(86, 214, 98),
		Dark = Color3.fromRGB(32, 128, 52),
		Name = { en = "UNCOMMON", ru = "НЕОБЫЧНЫЙ" },
	},
	Rare = {
		Index = 3,
		Weight = 10.2,
		Color = Color3.fromRGB(66, 170, 255),
		Dark = Color3.fromRGB(22, 92, 184),
		Name = { en = "RARE", ru = "РЕДКИЙ" },
	},
	Epic = {
		Index = 4,
		Weight = 2.4,
		Color = Color3.fromRGB(186, 92, 255),
		Dark = Color3.fromRGB(104, 32, 176),
		Name = { en = "EPIC", ru = "ЭПИЧЕСКИЙ" },
	},
	Legendary = {
		Index = 5,
		Weight = 0.4,
		Color = Color3.fromRGB(255, 176, 32),
		Dark = Color3.fromRGB(188, 84, 0),
		Name = { en = "LEGENDARY", ru = "ЛЕГЕНДАРНЫЙ" },
	},
}

RarityConfig.VariantOrder = { "Normal", "Golden", "Rainbow" }

RarityConfig.Variants = {
	Normal = { Chance = 0, Income = 1, Price = 1, Name = { en = "", ru = "" }, Color = Color3.new(1, 1, 1) },
	Golden = {
		Chance = 0.03,
		Income = 2,
		Price = 1.8,
		Name = { en = "GOLDEN", ru = "ЗОЛОТОЙ" },
		Color = Color3.fromRGB(255, 205, 60),
	},
	Rainbow = {
		Chance = 0.006,
		Income = 4,
		Price = 3.4,
		Name = { en = "RAINBOW", ru = "РАДУЖНЫЙ" },
		Color = Color3.fromRGB(255, 120, 220),
	},
}

function RarityConfig.IsRarity(value: any): boolean
	return type(value) == "string" and RarityConfig.Rarities[value] ~= nil
end

function RarityConfig.IsVariant(value: any): boolean
	return type(value) == "string" and RarityConfig.Variants[value] ~= nil
end

return RarityConfig
