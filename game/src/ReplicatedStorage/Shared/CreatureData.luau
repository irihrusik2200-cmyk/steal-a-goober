--[[
	Every Goober in the game.

	HOW TO ADD A NEW GOOBER (no gameplay code has to change):
	  1. Put its Model into ReplicatedStorage.Assets.Goobers (invisible anchored PrimaryPart "Root" on the ground, face towards -Z).
	  2. Add one entry to LIST below with the same Id as the Model name.
	  3. Optional: add bones to Shared.Modules.Rigs. Without a rig the Goober simply bounces.
	The conveyor, prices, collection, saves and UI pick it up automatically.
]]
local RarityConfig = require(script.Parent.Configs.RarityConfig)

local CreatureData = {}

local LIST = {
	-- COMMON
	{ Id = "Bananchik", Rarity = "Common", Price = 25, Income = 1, Name = { en = "Bananchik", ru = "Бананчик" },
		About = { en = "Slips on his own peel. Every. Single. Day.", ru = "Поскальзывается на собственной кожуре. Каждый день." } },
	{ Id = "Jelly", Rarity = "Common", Price = 50, Income = 2, Name = { en = "Jelly", ru = "Желейка" },
		About = { en = "Cannot stop bouncing. Has never tried.", ru = "Не может перестать прыгать. И не пробовала." } },
	{ Id = "PotatoDude", Rarity = "Common", Price = 90, Income = 3, Name = { en = "Potato Dude", ru = "Картофель" },
		About = { en = "Sees everything. Understands nothing.", ru = "Видит всё. Не понимает ничего." } },
	{ Id = "MushroomMan", Rarity = "Common", Price = 160, Income = 5, Name = { en = "Mushroom Man", ru = "Грибочек" },
		About = { en = "A true gentleman of the forest.", ru = "Настоящий лесной джентльмен." } },
	{ Id = "SockGoblin", Rarity = "Common", Price = 280, Income = 8, Name = { en = "Sock Goblin", ru = "Носочный гоблин" },
		About = { en = "So THAT is where your left sock went.", ru = "Так вот куда пропадает левый носок." } },
	{ Id = "PeaKing", Rarity = "Common", Price = 450, Income = 12, Name = { en = "Pea King", ru = "Король Горох" },
		About = { en = "Rules a kingdom of exactly two peas.", ru = "Правит королевством ровно из двух горошин." } },

	-- UNCOMMON
	{ Id = "BubblegumRhino", Rarity = "Uncommon", Price = 1_200, Income = 28, Name = { en = "Bubblegum Rhino", ru = "Жвачный носорог" },
		About = { en = "World record: one bubble, eleven hours.", ru = "Мировой рекорд: один пузырь, одиннадцать часов." } },
	{ Id = "ToastGhost", Rarity = "Uncommon", Price = 2_200, Income = 46, Name = { en = "Toast Ghost", ru = "Тост-призрак" },
		About = { en = "Haunts kitchens between 7 and 8 AM.", ru = "Пугает кухни с семи до восьми утра." } },
	{ Id = "CactusCat", Rarity = "Uncommon", Price = 3_600, Income = 70, Name = { en = "Cactus Cat", ru = "Кактокот" },
		About = { en = "Wants hugs. Nobody else does.", ru = "Хочет обнимашек. А остальные не очень." } },
	{ Id = "WaffleSlug", Rarity = "Uncommon", Price = 5_800, Income = 105, Name = { en = "Waffle Slug", ru = "Вафлитка" },
		About = { en = "Leaves a trail of maple syrup.", ru = "Оставляет за собой след из сиропа." } },
	{ Id = "PuddingKnight", Rarity = "Uncommon", Price = 9_000, Income = 150, Name = { en = "Pudding Knight", ru = "Рыцарь Пудинг" },
		About = { en = "Wobbles bravely into battle.", ru = "Храбро дрожит перед битвой." } },

	-- RARE
	{ Id = "DiscoDuck", Rarity = "Rare", Price = 24_000, Income = 340, Name = { en = "Disco Duck", ru = "Диско-утка" },
		About = { en = "The party starts when she says QUACK.", ru = "Вечеринка начинается, когда она скажет КРЯ." } },
	{ Id = "NoodleDragon", Rarity = "Rare", Price = 42_000, Income = 540, Name = { en = "Noodle Dragon", ru = "Лапшедракон" },
		About = { en = "Guards a legendary bowl of ramen.", ru = "Охраняет легендарную миску рамена." } },
	{ Id = "MoonHamster", Rarity = "Rare", Price = 70_000, Income = 820, Name = { en = "Moon Hamster", ru = "Лунный хомяк" },
		About = { en = "One small step for a hamster...", ru = "Маленький шаг для хомяка..." } },
	{ Id = "SodaCyclops", Rarity = "Rare", Price = 115_000, Income = 1_250, Name = { en = "Soda Cyclops", ru = "Газ-циклоп" },
		About = { en = "Please do not shake him.", ru = "Пожалуйста, не трясите его." } },

	-- EPIC
	{ Id = "LaserLlama", Rarity = "Epic", Price = 340_000, Income = 3_200, Name = { en = "Laser Llama", ru = "Лазерная лама" },
		About = { en = "Used to spit. Upgraded.", ru = "Раньше плевалась. Теперь улучшена." } },
	{ Id = "KingBublik", Rarity = "Epic", Price = 700_000, Income = 6_000, Name = { en = "King Bublik", ru = "Король Бублик" },
		About = { en = "The hole is the royal part.", ru = "Дырка — самая королевская часть." } },
	{ Id = "VolcanoPenguin", Rarity = "Epic", Price = 1_300_000, Income = 10_000, Name = { en = "Volcano Penguin", ru = "Вулкан-пингвин" },
		About = { en = "Hot head, cold feet.", ru = "Горячая голова, холодные лапы." } },

	-- LEGENDARY
	{ Id = "RainbowGoober", Rarity = "Legendary", Price = 5_000_000, Income = 34_000, Name = { en = "Rainbow Goober", ru = "Радужный губер" },
		About = { en = "The original Goober. Pure joy.", ru = "Самый первый губер. Чистая радость." } },
	{ Id = "CosmicPotato", Rarity = "Legendary", Price = 12_000_000, Income = 72_000, Name = { en = "Cosmic Potato", ru = "Космо-картошка" },
		About = { en = "Knows how the universe ends. Won't tell.", ru = "Знает, чем закончится вселенная. Но молчит." } },
}

local byId = {}
local byRarity = {}
for _, rarity in RarityConfig.Order do
	byRarity[rarity] = {}
end
for index, entry in LIST do
	assert(not byId[entry.Id], "Duplicate Goober id: " .. entry.Id)
	assert(RarityConfig.Rarities[entry.Rarity], "Unknown rarity for " .. entry.Id)
	entry.Order = index
	byId[entry.Id] = entry
	table.insert(byRarity[entry.Rarity], entry)
end

CreatureData.List = LIST
CreatureData.ByRarity = byRarity
CreatureData.Count = #LIST

function CreatureData.Get(id: any)
	return if type(id) == "string" then byId[id] else nil
end

function CreatureData.Income(id: string, variant: string?): number
	local entry = byId[id]
	local v = RarityConfig.Variants[variant or "Normal"] or RarityConfig.Variants.Normal
	return if entry then entry.Income * v.Income else 0
end

function CreatureData.Price(id: string, variant: string?): number
	local entry = byId[id]
	local v = RarityConfig.Variants[variant or "Normal"] or RarityConfig.Variants.Normal
	return if entry then math.floor(entry.Price * v.Price) else 0
end

return CreatureData
