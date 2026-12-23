--[[
	Stealing.

	1. StealBegin  – the prompt starts to fill, the server remembers who, what and when.
	2. StealFinish – accepted only after the full hold time, with every condition checked again.
	3. The Goober is "Carried": it still belongs to the owner and stays in his save until the thief gets home.
	4. Step() watches all carriers. First the travelled distance is checked, then: home = ownership moves,
	   anything else = the Goober returns to its pad.

	Every branch has one of two results: the Goober is still the owner's, or it moved to the thief (and
	TransferService stores that). The facts are always written first as plain assignments; everything that only
	informs players runs through `tell`, so an error there cannot leave a theft half done.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Configs.GameConfig)
local Guard = require(Shared.Modules.Guard)

local CONFIG = GameConfig.Steal

local StealService = {}

local services: any
local nextRepair = 0

function StealService:Init(registry)
	services = registry
end

-- Calls services[name]:method(...) and survives an error in it.
local function tell(name: string, method: string, ...: any)
	local service = services[name]
	Guard("StealService", service[method], service, ...)
end

local function setCarrying(thief: any, id: string)
	Guard("StealService", function()
		if thief.Player then
			thief.Player:SetAttribute("Carrying", id)
		end
	end)
end

-- Every rule of a legal theft in one place.
function StealService:_validate(thief: any, uid: string): (any, string?)
	if thief.Carry then
		return nil, "Carrying"
	end
	local creature = services.CreatureService:Get(uid)
	if not creature then
		return nil, "Gone"
	end
	local owner = creature.Owner
	if owner == thief then
		return nil, "OwnGoober"
	end
	if creature.State ~= "Idle" then
		return nil, "BeingStolen"
	end
	if creature.Tx then
		return nil, "Settling"
	end
	if not owner.IsBot and owner.Persistent ~= thief.Persistent then
		-- one of the two visits is not saved (DataStore outage): the Goober would vanish or come out of nothing
		return nil, "SavePaused"
	end
	if owner.Closing or services.BaseService:IsLocked(owner.Base) then
		return nil, "BaseLocked"
	end
	local root = services.PlayerService:Body(thief)
	if not root then
		return nil, "NotReady"
	end
	local pad = services.BaseService:PadCFrame(owner.Base, creature.Slot).Position
	if (root.Position - pad).Magnitude > CONFIG.Distance + CONFIG.Tolerance then
		return nil, "TooFar"
	end
	if not services.CreatureService:HasRoom(thief) then
		return nil, "NoRoom"
	end
	return creature, nil
end

function StealService:Begin(thief: any, uid: string): (boolean, string?)
	thief.PendingSteal = nil
	local creature, reason = self:_validate(thief, uid)
	if not creature then
		return false, reason
	end
	thief.PendingSteal = { Uid = uid, At = os.clock() }
	return true
end

function StealService:Finish(thief: any, uid: string): (boolean, string?)
	local pending = thief.PendingSteal
	thief.PendingSteal = nil
	if not pending or pending.Uid ~= uid then
		return false, "TooFast"
	end
	local held = os.clock() - pending.At
	if held < CONFIG.HoldDuration - 0.35 or held > CONFIG.HoldDuration + 5 then
		return false, "TooFast"
	end
	local creature, reason = self:_validate(thief, uid)
	if not creature then
		return false, reason
	end

	local root = services.PlayerService:Body(thief)
	local owner = creature.Owner
	thief.Carry = {
		Creature = creature,
		StartedAt = os.clock(),
		CheckedAt = os.clock(),
		LastPosition = root.Position,
		Budget = CONFIG.StartReserve, -- studs the thief may still travel
	}
	services.CreatureService:SetCarrier(creature, thief)

	setCarrying(thief, creature.Id)
	tell("PlayerService", "UpdateSpeed", thief)
	tell("EconomyService", "Recalculate", owner)
	tell("PlayerService", "Notify", thief, "stealRun", "steal", { creature = creature.Id })
	tell("PlayerService", "Notify", owner, "stealAlert", "danger", { name = thief.Name, creature = creature.Id })
	tell("PlayerService", "Effect", "StealStart", { Thief = thief.UserId, Owner = owner.UserId, Creature = creature.Id })
	return true
end

-- Puts the carried Goober back. Safe to call at any time, also when nothing is carried.
function StealService:Cancel(thief: any, reason: string)
	thief.PendingSteal = nil
	local carry = thief.Carry
	if not carry then
		return
	end
	thief.Carry = nil
	local creature = carry.Creature
	local owner = creature.Owner
	if creature.State == "Carried" and creature.Carrier == thief then
		services.CreatureService:SetCarrier(creature, nil)
	end

	setCarrying(thief, "")
	tell("PlayerService", "UpdateSpeed", thief)
	tell("EconomyService", "Recalculate", owner)
	tell("PlayerService", "Notify", thief, "stealFailed", "warning", { reason = reason })
	tell("PlayerService", "Notify", owner, "stealReturned", "success", { creature = creature.Id })
	tell("PlayerService", "Effect", "StealEnd", { Thief = thief.UserId, Owner = owner.UserId, Success = false })
end

-- The owner leaves, rebirths or a bot base is removed: whoever carries his Goobers drops them.
function StealService:CancelAgainst(owner: any, reason: string)
	for _, thief in table.clone(services.PlayerService.Sessions) do
		if thief.Carry and thief.Carry.Creature.Owner == owner then
			Guard("StealService", self.Cancel, self, thief, reason)
		end
	end
end

-- The server itself moved this player (closing shield), that is not cheating.
function StealService:Relocated(thief: any, position: Vector3)
	if thief.Carry then
		thief.Carry.LastPosition = position
	end
end

function StealService:_travelledLegally(carry: any, position: Vector3, now: number): boolean
	local delta = (position - carry.LastPosition) * Vector3.new(1, 0, 1)
	local earned = CONFIG.MaxStudsPerSecond * (now - carry.CheckedAt)
	carry.Budget = math.min(CONFIG.MaxReserve, carry.Budget + earned) - delta.Magnitude
	carry.CheckedAt = now
	carry.LastPosition = position
	return carry.Budget >= 0
end

function StealService:_complete(thief: any)
	local carry = thief.Carry
	local creature = carry.Creature
	local owner = creature.Owner
	local root = services.PlayerService:Body(thief)
	local id, variant, oldSlot = creature.Id, creature.Variant, creature.Slot

	thief.Carry = nil -- frees the reserved slot right before the transfer
	local ok, moved = pcall(
		services.CreatureService.Transfer,
		services.CreatureService,
		creature,
		thief,
		root and root.Position + Vector3.new(0, 5, 0)
	)
	if not ok or not moved then
		-- nothing moved: the Goober is still the owner's and goes back to its pad
		thief.Carry = carry
		self:Cancel(thief, "noRoom")
		return
	end

	-- directly after the transfer: no snapshot can be taken in between
	local begun, journaled = pcall(services.TransferService.Begin, services.TransferService, moved, owner, thief, oldSlot)
	if not (begun and journaled) then
		tell("PlayerService", "RequestSave", thief)
	end
	thief.Data.Stats.Steals += 1
	owner.Data.Stats.Lost += 1

	setCarrying(thief, "")
	tell("PlayerService", "UpdateSpeed", thief)
	tell("EconomyService", "Recalculate", thief)
	tell("EconomyService", "Recalculate", owner)
	tell("PlayerService", "Publish", thief)
	tell("PlayerService", "Publish", owner)
	tell("DiscoveryService", "Register", thief, id, variant)
	tell("PlayerService", "Notify", thief, "stealSuccess", "steal", { creature = id, name = owner.Name })
	tell("PlayerService", "Notify", owner, "stealLost", "danger", { creature = id, name = thief.Name })
	tell("PlayerService", "Effect", "StealEnd", {
		Thief = thief.UserId,
		ThiefName = thief.Name,
		Owner = owner.UserId,
		OwnerName = owner.Name,
		Creature = id,
		Variant = variant,
		Success = true,
		Base = thief.Base.Index,
	})
	tell("QuestService", "Progress", thief, "Steal", 1)
	tell("QuestService", "Progress", thief, "Own", 0)
end

function StealService:_watch(thief: any, now: number)
	local carry = thief.Carry
	local root = services.PlayerService:Body(thief)
	if not root then
		self:Cancel(thief, "died")
	elseif carry.Creature.State ~= "Carried" or carry.Creature.Carrier ~= thief then
		self:Cancel(thief, "ownerLeft")
	elseif not self:_travelledLegally(carry, root.Position, now) then
		self:Cancel(thief, "tooFast") -- before the base check, otherwise a teleport home would count
	elseif services.BaseService:IsInside(thief.Base, root.Position) then
		self:_complete(thief)
	elseif now - carry.StartedAt > CONFIG.MaxCarryTime then
		self:Cancel(thief, "timeout")
	end
end

-- Safety net: a Goober that is marked as carried although nobody carries it goes back to its pad.
function StealService:_repair()
	for _, creature in services.CreatureService.All do
		if creature.State == "Carried" then
			local thief = creature.Carrier
			if not thief or not thief.Carry or thief.Carry.Creature ~= creature then
				services.CreatureService:SetCarrier(creature, nil)
				tell("EconomyService", "Recalculate", creature.Owner)
			end
		end
	end
end

function StealService:Step()
	local now = os.clock()
	for _, thief in table.clone(services.PlayerService.Sessions) do
		if thief.Carry and not Guard("StealService", self._watch, self, thief, now) then
			-- something unexpected happened: never leave the Goober in between
			Guard("StealService", self.Cancel, self, thief, "died")
		end
	end
	if now >= nextRepair then
		nextRepair = now + 1
		Guard("StealService", self._repair, self)
	end
end

function StealService:Start()
	local RemoteGuard = services.RemoteGuard
	RemoteGuard.Bind("StealBegin", { Types = { "string" }, Rate = 3, Burst = 5 }, function(session, uid)
		return self:Begin(session, uid)
	end)
	RemoteGuard.Bind("StealFinish", { Types = { "string" }, Rate = 2, Burst = 3 }, function(session, uid)
		return self:Finish(session, uid)
	end)
end

return StealService
