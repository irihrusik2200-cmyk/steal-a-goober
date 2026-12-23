--[[
	Random world events. State lives in attributes of ReplicatedStorage.World:
	EventId, EventEndsAt, NextEventId, NextEventAt.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.Configs.EventConfig)

local EventService = {
	Current = nil,
	Foods = {},
}

local services: any
local world = ReplicatedStorage:WaitForChild("World")
local foodFolder = world:WaitForChild("Foods")
local random = Random.new()

local bag: { string } = {}
local endsAt, nextAt, nextId = 0, 0, ""
local nextFoodAt = 0
local foodId = 0

function EventService:Init(registry)
	services = registry
end

-- Shuffle bag: every event appears once before any of them repeats.
local function draw(): string
	if #bag == 0 then
		bag = table.clone(EventConfig.Order)
		random:Shuffle(bag)
	end
	return table.remove(bag) :: string
end

function EventService:_schedule(delay: number)
	nextId = draw()
	nextAt = workspace:GetServerTimeNow() + delay
	world:SetAttribute("NextEventId", nextId)
	world:SetAttribute("NextEventAt", nextAt)
end

function EventService:Begin(id: string): boolean
	local config = EventConfig.Events[id]
	if not config or self.Current then
		return false
	end
	self.Current = id
	endsAt = workspace:GetServerTimeNow() + config.Duration
	world:SetAttribute("EventEndsAt", endsAt)
	world:SetAttribute("EventId", id)
	services.ConveyorService:SetModifier(config)
	services.PlayerService:Effect("EventStart", { Id = id })
	return true
end

function EventService:Finish()
	local id = self.Current
	if not id then
		return
	end
	self.Current = nil
	services.ConveyorService:SetModifier(nil)
	world:SetAttribute("EventId", "")
	self:_clearFood()
	services.PlayerService:Effect("EventEnd", { Id = id })
	self:_schedule(random:NextNumber(EventConfig.MinInterval, EventConfig.MaxInterval))
end

-- ───────────────────────────── food rain
function EventService:_clearFood()
	table.clear(self.Foods)
	foodFolder:ClearAllChildren()
end

function EventService:_dropFood(config: any, now: number)
	foodId += 1
	local angle = random:NextNumber(0, 2 * math.pi)
	local radius = random:NextNumber(config.MinRadius, config.MaxRadius)
	local position = Vector3.new(math.cos(angle) * radius, 0.4, math.sin(angle) * radius)
	local folder = Instance.new("Configuration")
	folder.Name = "food" .. foodId
	folder:SetAttribute("Kind", EventConfig.Foods[random:NextInteger(1, #EventConfig.Foods)])
	folder:SetAttribute("Position", position)
	folder:SetAttribute("LandsAt", now + config.FallTime)
	folder.Parent = foodFolder
	self.Foods[folder.Name] = {
		Position = position,
		LandsAt = now + config.FallTime,
		ExpiresAt = now + config.FallTime + config.LifeTime,
		Folder = folder,
	}
end

function EventService:_stepFood(now: number)
	local config = EventConfig.Events.FoodRain
	local alive = 0
	for name, food in self.Foods do
		if now >= food.ExpiresAt then
			self.Foods[name] = nil
			food.Folder:Destroy()
		else
			alive += 1
		end
	end
	if now >= nextFoodAt and alive < config.MaxAlive and endsAt - now > config.FallTime then
		nextFoodAt = now + config.SpawnInterval
		self:_dropFood(config, now)
	end
	-- pickups are detected by the server, there is no remote a cheater could spam
	for _, session in services.PlayerService.Sessions do
		local root = if session.Ready then services.PlayerService:Body(session) else nil
		if root then
			for name, food in self.Foods do
				if now >= food.LandsAt and (root.Position - food.Position).Magnitude <= config.PickupRadius then
					self.Foods[name] = nil
					food.Folder:Destroy()
					local reward = math.floor(config.BaseReward + session.Income * config.IncomeSeconds)
					session.Data.Stats.Food += 1
					services.EconomyService:Add(session, reward)
					services.QuestService:Progress(session, "Food", 1)
					services.PlayerService:Effect("Food", {
						UserId = session.UserId,
						Position = food.Position,
						Amount = reward,
					})
				end
			end
		end
	end
end

function EventService:Step()
	local now = workspace:GetServerTimeNow()
	if self.Current then
		if now >= endsAt then
			self:Finish()
		elseif self.Current == "FoodRain" then
			self:_stepFood(now)
		end
	elseif now >= nextAt then
		self:Begin(nextId)
	end
end

function EventService:Start()
	world:SetAttribute("EventId", "")
	world:SetAttribute("EventEndsAt", 0)
	self:_schedule(EventConfig.FirstDelay)
end

return EventService
