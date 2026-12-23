--[[
	The ring conveyor. The server stores only "how far has the belt travelled" and at which distance every Goober
	was placed, so positions are exact for all players and nothing is moved or streamed over the network.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Belt = require(Shared.Modules.Belt)
local CreatureData = require(Shared.CreatureData)
local GameConfig = require(Shared.Configs.GameConfig)
local RarityConfig = require(Shared.Configs.RarityConfig)

local CONFIG = GameConfig.Conveyor

local ConveyorService = {
	Items = {}, -- [id] = { Id, Creature, Variant, Offset, Price, Folder }
	SinceRare = 0,
	SinceCheap = 0,
	ForcedRarity = nil,
}

local services: any
local world = ReplicatedStorage:WaitForChild("World")
local container = world:WaitForChild("Conveyor")
local random = Random.new()

local epoch, offset, speed = 0, 0, CONFIG.Speed
local spawnInterval = CONFIG.SpawnInterval
local nextSpawnAt = 0
local rarityBoost: { [string]: number } = {}
local variantBoost = 1
local nextId = 0
local beltParts: { BasePart } = {}

function ConveyorService:Init(registry)
	services = registry
	self:_setSpeed(CONFIG.Speed)
end

function ConveyorService:_travel(): number
	return Belt.Travel(epoch, offset, speed, workspace:GetServerTimeNow())
end

function ConveyorService:_setSpeed(newSpeed: number)
	local now = workspace:GetServerTimeNow()
	offset = if epoch == 0 then 0 else Belt.Travel(epoch, offset, speed, now)
	epoch = now
	speed = newSpeed
	world:SetAttribute("Belt", Belt.Encode(epoch, offset, speed))
	self:_carryRiders()
end

-- Players who stand on the belt travel exactly as fast as the Goobers, also during Crazy Conveyor.
function ConveyorService:_carryRiders()
	for _, part in beltParts do
		local radial = Vector3.new(part.Position.X, 0, part.Position.Z).Unit
		part.AssemblyLinearVelocity = Vector3.new(-radial.Z, 0, radial.X) * speed
	end
end

-- Called by events. nil restores normal operation.
function ConveyorService:SetModifier(modifier: any?)
	local config = modifier or {}
	rarityBoost = config.RarityBoost or {}
	variantBoost = config.VariantBoost or 1
	spawnInterval = CONFIG.SpawnInterval * (config.IntervalMultiplier or 1)
	self:_setSpeed(CONFIG.Speed * (config.SpeedMultiplier or 1))
end

-- ───────────────────────────── random picks
function ConveyorService:PickRarity(weights: { [string]: number }): string
	local total = 0
	for _, rarity in RarityConfig.Order do
		total += weights[rarity] or 0
	end
	local roll = random:NextNumber() * total
	for _, rarity in RarityConfig.Order do
		roll -= weights[rarity] or 0
		if roll < 0 then
			return rarity
		end
	end
	return "Common"
end

-- Inside one rarity cheaper Goobers are a bit more frequent than expensive ones.
function ConveyorService:PickCreature(rarity: string): string
	local list = CreatureData.ByRarity[rarity]
	local total = 0
	for index in list do
		total += #list + 2 - index
	end
	local roll = random:NextNumber() * total
	for index, entry in list do
		roll -= #list + 2 - index
		if roll < 0 then
			return entry.Id
		end
	end
	return list[1].Id
end

function ConveyorService:PickVariant(boost: number): string
	local roll = random:NextNumber()
	local rainbow = RarityConfig.Variants.Rainbow.Chance * boost
	local golden = RarityConfig.Variants.Golden.Chance * boost
	if roll < rainbow then
		return "Rainbow"
	elseif roll < rainbow + golden then
		return "Golden"
	end
	return "Normal"
end

function ConveyorService:_roll(): (string, string)
	if self.ForcedRarity then
		local rarity = self.ForcedRarity
		self.ForcedRarity = nil
		return self:PickCreature(rarity), "Normal"
	end
	local weights = {}
	for _, rarity in RarityConfig.Order do
		weights[rarity] = RarityConfig.Rarities[rarity].Weight * (rarityBoost[rarity] or 1)
	end
	if self.SinceRare >= CONFIG.RarePity then
		weights.Common, weights.Uncommon = 0, 0
	end
	local id = self:PickCreature(self:PickRarity(weights))
	local variant = self:PickVariant(variantBoost)
	if self.SinceCheap >= CONFIG.CheapPity and self.SinceRare < CONFIG.RarePity then
		-- newcomers always see something they can afford
		id, variant = CreatureData.List[random:NextInteger(1, 3)].Id, "Normal"
	end
	return id, variant
end

function ConveyorService:Spawn(id: string, variant: string, startOffset: number?): any
	local entry = CreatureData.Get(id)
	if not entry then
		return nil
	end
	self.SinceRare = if RarityConfig.Rarities[entry.Rarity].Index >= 3 then 0 else self.SinceRare + 1
	local price = CreatureData.Price(id, variant)
	self.SinceCheap = if price <= CONFIG.CheapPrice then 0 else self.SinceCheap + 1

	nextId += 1
	local item = {
		Id = "g" .. nextId,
		Creature = id,
		Variant = variant,
		Price = price,
		Offset = startOffset or self:_travel(),
		Folder = Instance.new("Configuration"),
	}
	local folder = item.Folder
	folder.Name = item.Id
	folder:SetAttribute("Creature", id)
	folder:SetAttribute("Variant", variant)
	folder:SetAttribute("Price", price)
	folder:SetAttribute("Offset", item.Offset)
	self.Items[item.Id] = item
	folder.Parent = container

	if entry.Rarity == "Legendary" and not startOffset then
		services.PlayerService:Effect("LegendarySpawn", { Creature = id })
	end
	return item
end

function ConveyorService:_remove(item: any)
	self.Items[item.Id] = nil
	item.Folder:Destroy()
end

function ConveyorService:PositionOf(item: any): Vector3
	return Belt.CFrameAt(self:_travel() - item.Offset).Position
end

-- ───────────────────────────── purchase
function ConveyorService:Buy(session: any, itemId: string): (boolean, string?)
	local item = self.Items[itemId]
	if not item then
		return false, "Gone"
	end
	local root = services.PlayerService:Body(session)
	if not root then
		return false, "NotReady"
	end
	local position = self:PositionOf(item)
	if (root.Position - position).Magnitude > CONFIG.BuyDistance + CONFIG.BuyTolerance then
		return false, "TooFar"
	end
	if not services.CreatureService:HasRoom(session) then
		return false, "NoRoom"
	end
	if session.Data.Coins < item.Price then
		return false, "NoCoins"
	end

	-- from here on nothing yields: the item leaves the belt before anybody else can ask for it
	self:_remove(item)
	services.EconomyService:Spend(session, item.Price)
	local creature = services.CreatureService:Create(session, item.Creature, item.Variant, nil, position)
	if not creature then
		services.EconomyService:Add(session, item.Price)
		return false, "NoRoom"
	end

	session.Data.Stats.Bought += 1
	services.EconomyService:Recalculate(session)
	services.PlayerService:Publish(session)
	services.DiscoveryService:Register(session, item.Creature, item.Variant)
	local rarity = CreatureData.Get(item.Creature).Rarity
	services.PlayerService:Effect("Purchase", {
		UserId = session.UserId,
		Name = session.Name,
		Creature = item.Creature,
		Variant = item.Variant,
		Position = position,
		Base = session.Base.Index,
	})
	local quests = services.QuestService
	quests:Progress(session, "Buy", 1)
	quests:Progress(session, "Own", 0)
	local tier = RarityConfig.Rarities[rarity].Index
	if tier >= 3 then
		services.PlayerService:RequestSave(session)
		quests:Progress(session, "BuyRare", 1)
	end
	if tier >= 4 then
		quests:Progress(session, "BuyEpic", 1)
	end
	return true
end

-- ───────────────────────────── loop
function ConveyorService:Step()
	local now = workspace:GetServerTimeNow()
	local travel = self:_travel()
	for _, item in self.Items do
		if travel - item.Offset >= Belt.Length then
			self:_remove(item)
		end
	end
	if now >= nextSpawnAt then
		-- counted from the planned moment, not from this step: otherwise every spawn would come a little late
		nextSpawnAt = math.max(nextSpawnAt + spawnInterval, now)
		self:Spawn(self:_roll())
	end
end

function ConveyorService:Start()
	-- fill the belt so the very first player immediately has something to buy
	local spacing = CONFIG.Speed * CONFIG.SpawnInterval
	for index = CONFIG.Prefill, 1, -1 do
		local id, variant = self:_roll()
		self:Spawn(id, variant, self:_travel() - index * spacing)
	end
	nextSpawnAt = workspace:GetServerTimeNow() + 1

	-- standing on the belt carries players along
	for _, part in workspace:WaitForChild("Conveyor"):WaitForChild("Track"):GetChildren() do
		if part.Name == "Belt" and part:IsA("BasePart") then
			table.insert(beltParts, part)
		end
	end
	self:_carryRiders()

	services.RemoteGuard.Bind("BuyGoober", { Types = { "string" }, Rate = 4, Burst = 6 }, function(session, itemId)
		return self:Buy(session, itemId)
	end)
end

return ConveyorService
