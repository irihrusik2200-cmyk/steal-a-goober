--[[
	Owns every Goober that lives on a base.

	Key  = identity of a Goober for its whole life, also inside the saves. It never exists twice.
	Uid  = its current stay on one base. A new owner means a new Uid.
	Tx   = set while TransferService is still storing a theft.

	A creature exists in exactly one session table at a time. Transfers happen without yielding and always create
	a new uid, so repeated or delayed requests that mention the old uid are simply rejected – no duplicates possible.
	For clients each creature is one tiny Configuration with attributes; the 3D model is built and animated locally.
]]
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureData = require(Shared.CreatureData)
local GameConfig = require(Shared.Configs.GameConfig)
local Guard = require(Shared.Modules.Guard)
local UpgradeConfig = require(Shared.Configs.UpgradeConfig)

local CreatureService = { All = {} }

local services: any

function CreatureService:Init(registry)
	services = registry
end

function CreatureService:Get(uid: string): any
	return self.All[uid]
end

function CreatureService:Count(session: any): number
	local count = 0
	for _ in session.Creatures do
		count += 1
	end
	return count
end

function CreatureService:FreeSlot(session: any): number?
	for slot = 1, UpgradeConfig.Capacity(session.Data.Upgrades.Base) do
		if not session.Slots[slot] then
			return slot
		end
	end
	return nil
end

-- Reserved: the Goober a thief is bringing home, and places of stolen Goobers that may still have to come back.
function CreatureService:HasRoom(session: any): boolean
	local reserved = if session.Carry then 1 else 0
	for _ in session.Outgoing do
		reserved += 1
	end
	return self:Count(session) + reserved < UpgradeConfig.Capacity(session.Data.Upgrades.Base)
end

function CreatureService:Create(session: any, id: string, variant: string, slot: number?, origin: Vector3?, key: string?): any
	slot = slot or self:FreeSlot(session)
	if not slot or session.Slots[slot] or not CreatureData.Get(id) then
		return nil
	end
	local uid = HttpService:GenerateGUID(false)
	local folder = Instance.new("Configuration")
	folder.Name = uid
	folder:SetAttribute("Creature", id)
	folder:SetAttribute("Variant", variant)
	folder:SetAttribute("Slot", slot)
	folder:SetAttribute("State", "Idle")
	folder:SetAttribute("Carrier", 0)
	folder:SetAttribute("Born", workspace:GetServerTimeNow())
	if origin then
		folder:SetAttribute("Origin", origin)
	end

	local creature = {
		Uid = uid,
		Key = key or HttpService:GenerateGUID(false),
		Tx = nil,
		Id = id,
		Variant = variant,
		Slot = slot,
		Owner = session,
		State = "Idle",
		Carrier = nil,
		Folder = folder,
	}
	-- the only step that could fail comes first, so a failure leaves nothing half registered
	folder.Parent = session.Base.Goobers
	self.All[uid] = creature
	session.Creatures[uid] = creature
	session.Slots[slot] = uid
	return creature
end

function CreatureService:Remove(creature: any)
	local owner = creature.Owner
	self.All[creature.Uid] = nil
	owner.Creatures[creature.Uid] = nil
	if owner.Slots[creature.Slot] == creature.Uid then
		owner.Slots[creature.Slot] = nil
	end
	creature.State = "Removed"
	Guard("CreatureService", creature.Folder.Destroy, creature.Folder) -- the bookkeeping above is what counts
end

-- Moves a creature to another owner. Returns the new creature or nil when that is impossible; then nothing changed
-- and the old owner still has it. The new home comes first, the old one is given up only after that worked.
function CreatureService:Transfer(creature: any, target: any, origin: Vector3?): any
	local slot = self:FreeSlot(target)
	if not slot or creature.State == "Removed" then
		return nil
	end
	local ok, moved = pcall(self.Create, self, target, creature.Id, creature.Variant, slot, origin, creature.Key)
	if not ok or not moved then
		if not ok then
			warn("[CreatureService] Transfer failed: " .. tostring(moved))
		end
		return nil
	end
	pcall(self.Remove, self, creature)
	if creature.State ~= "Removed" then
		-- giving up the old home failed: take the new one back, the old owner keeps the Goober
		pcall(self.Remove, self, moved)
		if moved.State == "Removed" then
			return nil
		end
		-- both steps failed: one of the two must go, with nothing but plain assignments
		self.All[creature.Uid] = nil
		creature.Owner.Creatures[creature.Uid] = nil
		if creature.Owner.Slots[creature.Slot] == creature.Uid then
			creature.Owner.Slots[creature.Slot] = nil
		end
		creature.State = "Removed"
		pcall(creature.Folder.Destroy, creature.Folder)
	end
	return moved
end

function CreatureService:SetCarrier(creature: any, thief: any)
	-- the truth lives in these two fields; telling the clients may fail without leaving a half set state
	creature.State = if thief then "Carried" else "Idle"
	creature.Carrier = thief
	Guard("CreatureService", function()
		creature.Folder:SetAttribute("Carrier", if thief then thief.UserId else 0)
		creature.Folder:SetAttribute("State", creature.State)
	end)
end

function CreatureService:Restore(session: any)
	for _, entry in session.Data.Goobers do
		self:Create(session, entry.Id, entry.Variant, entry.Slot, nil, entry.Key)
	end
end

function CreatureService:Snapshot(session: any): { any }
	local list = {}
	for _, creature in session.Creatures do
		table.insert(list, {
			Id = creature.Id,
			Variant = creature.Variant,
			Slot = creature.Slot,
			Key = creature.Key,
			Tx = creature.Tx,
		})
	end
	table.sort(list, function(a, b)
		return a.Slot < b.Slot
	end)
	return list
end

function CreatureService:Clear(session: any)
	for _, creature in table.clone(session.Creatures) do
		self:Remove(creature)
	end
end

function CreatureService:Start()
	services.RemoteGuard.Bind("SellGoober", { Types = { "string" }, Rate = 4, Burst = 6 }, function(session, uid)
		local creature = session.Creatures[uid]
		if not creature then
			return false, "Gone"
		end
		if creature.State ~= "Idle" then
			return false, "BeingStolen"
		end
		if creature.Tx then
			return false, "Settling"
		end
		local refund = math.floor(CreatureData.Price(creature.Id, creature.Variant) * GameConfig.SellRatio)
		self:Remove(creature)
		services.EconomyService:Add(session, refund)
		services.EconomyService:Recalculate(session)
		services.PlayerService:Publish(session)
		services.PlayerService:Notify(session, "sold", "success", { creature = creature.Id, amount = refund })
		return true
	end)
end

return CreatureService
