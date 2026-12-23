--[[
	Professor Goop: a friendly bot that owns one spare base.
	Thanks to him stealing can be tried in solo play. He only keeps cheap Goobers, restocks slowly and
	disappears as soon as real players need the space.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureData = require(Shared.CreatureData)
local GameConfig = require(Shared.Configs.GameConfig)

local CONFIG = GameConfig.Rival
local BOT_ID = -1_000_000_001 -- not -1: Studio gives its test players the ids -1, -2, ...

local RivalService = { Session = nil }

local services: any
local random = Random.new()
local model: Model? = nil
local restockAt, lockAt = 0, 0

function RivalService:Init(registry)
	services = registry
end

local function pickCheap(): string
	-- mostly the first four commons, rarely something nicer
	local pool = if random:NextNumber() < 0.07 then CreatureData.ByRarity.Uncommon else CreatureData.ByRarity.Common
	return pool[random:NextInteger(1, math.min(4, #pool))].Id
end

function RivalService:_open()
	-- move in next to somebody who can visit
	local wanted = nil
	for _, session in services.PlayerService.Sessions do
		for _, step in { 1, -1, 2, -2 } do
			local index = (session.Base.Index - 1 + step) % GameConfig.BaseCount + 1
			if not services.BaseService.Bases[index].Owner then
				wanted = index
				break
			end
		end
		if wanted then
			break
		end
	end
	if not wanted then
		return
	end

	local data = services.DataService.Template()
	data.Upgrades.Base = 2
	data.Upgrades.Decor = 1
	local session = {
		Player = nil,
		UserId = BOT_ID,
		Name = "Professor Goop",
		IsBot = true,
		Data = data,
		Creatures = {},
		Slots = {},
		Boosts = {},
		Outgoing = {},
		Decided = {},
		ShopReady = {},
		Income = 0,
		Ready = true,
		Closing = false,
	}
	if not services.BaseService:Assign(session, wanted) then
		return
	end
	self.Session = session
	services.PlayerService.ByUserId[BOT_ID] = session
	services.BaseService:ApplyVisuals(session)
	for _ = 1, CONFIG.Goobers do
		services.CreatureService:Create(session, pickCheap(), "Normal")
	end
	services.EconomyService:Recalculate(session)

	model = ServerStorage:WaitForChild("Rival"):Clone()
	if model then
		model.Name = "ProfessorGoop"
		model:PivotTo(session.Base.CFrame * CFrame.new(0, 0.7, 11))
		model.Parent = workspace
	end
	restockAt = os.clock() + CONFIG.RestockDelay
	lockAt = os.clock() + CONFIG.LockEvery
end

function RivalService:_close()
	local session = self.Session
	if not session then
		return
	end
	session.Closing = true
	services.StealService:CancelAgainst(session, "ownerLeft")
	services.CreatureService:Clear(session)
	services.BaseService:Release(session)
	services.PlayerService.ByUserId[BOT_ID] = nil
	self.Session = nil
	if model then
		model:Destroy()
		model = nil
	end
end

-- Called right before a real player gets a base.
function RivalService:MakeRoom()
	if self.Session and services.BaseService:FreeCount() < 1 then
		self:_close()
	end
end

function RivalService:Step()
	if not CONFIG.Enabled then
		return
	end
	local session = self.Session
	if not session then
		if next(services.PlayerService.Sessions) and services.BaseService:FreeCount() >= CONFIG.MinFreeBases then
			self:_open()
		end
		return
	end
	if not next(services.PlayerService.Sessions) then
		self:_close()
		return
	end
	local now = os.clock()
	if now >= restockAt then
		restockAt = now + CONFIG.RestockDelay
		if services.CreatureService:Count(session) < CONFIG.Goobers then
			services.CreatureService:Create(session, pickCheap(), "Normal", nil, session.Base.SpawnCFrame.Position)
			services.EconomyService:Recalculate(session)
		end
	end
	if now >= lockAt then
		-- shows new players what a shield looks like
		lockAt = now + CONFIG.LockEvery + CONFIG.LockDuration
		services.BaseService:Protect(session, CONFIG.LockDuration, "Shield")
	end
end

return RivalService
