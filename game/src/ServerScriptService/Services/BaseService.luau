--[[
	Eight bases: ownership, shields and the visual sets that make a base grow.
	Physical protection uses collision groups: "OwnerN" characters pass through "GateN", everybody else is stopped.
]]
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BaseLayout = require(Shared.Modules.BaseLayout)
local GameConfig = require(Shared.Configs.GameConfig)
local Guard = require(Shared.Modules.Guard)
local UpgradeConfig = require(Shared.Configs.UpgradeConfig)

local BaseService = { Bases = {} }

local services: any
local levelSets = ServerStorage:WaitForChild("BaseLevels")

-- neighbours first, so the first players on a server meet each other quickly
local ASSIGN_ORDER = { 3, 2, 4, 1, 5, 8, 6, 7 }

function BaseService:Init(registry)
	services = registry

	for index = 1, GameConfig.BaseCount do
		PhysicsService:RegisterCollisionGroup("Owner" .. index)
		PhysicsService:RegisterCollisionGroup("Gate" .. index)
	end
	for index = 1, GameConfig.BaseCount do
		PhysicsService:CollisionGroupSetCollidable("Owner" .. index, "Gate" .. index, false)
		for other = index, GameConfig.BaseCount do
			-- players never block each other in a gateway
			PhysicsService:CollisionGroupSetCollidable("Owner" .. index, "Owner" .. other, false)
		end
	end

	local folder = workspace:WaitForChild("Bases")
	for index = 1, GameConfig.BaseCount do
		local model = folder:WaitForChild("Base" .. index)
		local origin = model:WaitForChild("Origin") :: BasePart
		local barrier = model:WaitForChild("Barrier") :: BasePart
		barrier.CollisionGroup = "Gate" .. index
		barrier.CanCollide = false
		local base = {
			Index = index,
			Model = model,
			CFrame = origin.CFrame,
			Spawn = model:WaitForChild("Spawn"),
			SpawnCFrame = origin.CFrame * CFrame.new(BaseLayout.Spawn) * CFrame.new(0, 3, 0),
			OutsideCFrame = origin.CFrame * CFrame.new(BaseLayout.Outside) * CFrame.new(0, 3, 0),
			Barrier = barrier,
			Goobers = model:WaitForChild("Goobers"),
			Upgrades = model:WaitForChild("Upgrades"),
			Applied = { Base1 = true },
			Owner = nil,
			LockUntil = 0,
			CooldownUntil = 0,
			Locked = false,
		}
		self.Bases[index] = base
		self:_publish(base)
	end
end

function BaseService:_publish(base: any)
	local owner = base.Owner
	local model = base.Model
	model:SetAttribute("OwnerUserId", if owner then owner.UserId else 0)
	model:SetAttribute("OwnerName", if owner then owner.Name else "")
	model:SetAttribute("IsBot", owner ~= nil and owner.IsBot)
	model:SetAttribute("Income", if owner then owner.Income else 0)
	model:SetAttribute("Rebirths", if owner then owner.Data.Rebirths else 0)
	model:SetAttribute("LockUntil", base.LockUntil)
	model:SetAttribute("CooldownUntil", base.CooldownUntil)
	model:SetAttribute("LockKind", if base.LockUntil > workspace:GetServerTimeNow() then base.LockKind or "Shield" else "")
end

-- ───────────────────────────── ownership
function BaseService:FreeCount(): number
	local count = 0
	for _, base in self.Bases do
		if not base.Owner then
			count += 1
		end
	end
	return count
end

function BaseService:Assign(session: any, wanted: number?): any
	local chosen = nil
	if wanted and not self.Bases[wanted].Owner then
		chosen = self.Bases[wanted]
	else
		for _, index in ASSIGN_ORDER do
			if not self.Bases[index].Owner then
				chosen = self.Bases[index]
				break
			end
		end
	end
	if not chosen then
		return nil
	end
	chosen.Owner = session
	chosen.LockUntil = 0
	chosen.CooldownUntil = 0
	session.Base = chosen
	self:_publish(chosen)
	return chosen
end

function BaseService:Release(session: any)
	local base = session.Base
	if not base or base.Owner ~= session then
		return
	end
	base.Owner = nil
	base.LockUntil = 0
	base.CooldownUntil = 0
	self:_setBarrier(base, false)
	base.Goobers:ClearAllChildren()
	for name in base.Applied do
		if name ~= "Base1" then
			local set = base.Upgrades:FindFirstChild(name)
			if set then
				set:Destroy()
			end
			base.Applied[name] = nil
		end
	end
	self:_publish(base)
end

-- ───────────────────────────── geometry
function BaseService:PadCFrame(base: any, slot: number): CFrame
	local pad = BaseLayout.Pads[slot]
	return base.CFrame * CFrame.new(if pad then pad.Position else Vector3.zero)
end

function BaseService:IsInside(base: any, position: Vector3): boolean
	local point = base.CFrame:PointToObjectSpace(position)
	return math.abs(point.X) <= 22.5 and point.Z >= -22.5 and point.Z <= 31 and point.Y > -6 and point.Y < 70
end

-- ───────────────────────────── shields
function BaseService:IsLocked(base: any): boolean
	return base.LockUntil > workspace:GetServerTimeNow()
end

function BaseService:_setBarrier(base: any, closed: boolean)
	base.Locked = closed
	base.Barrier.CanCollide = closed
end

function BaseService:_eject(base: any, player: Player, session: any)
	local root = services.PlayerService:Body(session)
	if root and self:IsInside(base, root.Position) then
		-- whoever still carries something from this base drops it at the closing gate
		local carry = session.Carry
		if carry and carry.Creature.Owner == base.Owner then
			services.StealService:Cancel(session, "locked")
		end
		player.Character:PivotTo(base.OutsideCFrame)
		services.StealService:Relocated(session, base.OutsideCFrame.Position)
		services.PlayerService:Notify(session, "ejected", "warning")
	end
end

function BaseService:_ejectIntruders(base: any)
	for player, session in services.PlayerService.Sessions do
		if session ~= base.Owner then
			-- a problem with one visitor must not keep the shield from closing for the others
			Guard("BaseService", self._eject, self, base, player, session)
		end
	end
end

function BaseService:Protect(session: any, duration: number, kind: string)
	local base = session.Base
	local now = workspace:GetServerTimeNow()
	base.LockUntil = now + duration
	base.LockKind = kind
	self:_setBarrier(base, true)
	self:_publish(base)
	self:_ejectIntruders(base)
end

function BaseService:Lock(session: any): (boolean, string?)
	local base = session.Base
	local now = workspace:GetServerTimeNow()
	-- the free newbie shield can be prolonged, otherwise the tutorial would have to wait for it to run out
	local newbie = base.LockUntil > now and base.LockKind == "Newbie"
	if base.LockUntil > now and not newbie then
		return false, "AlreadyLocked"
	end
	if base.CooldownUntil > now then
		return false, "Cooldown"
	end
	local extraTime, lessCooldown = UpgradeConfig.ShieldBonus(session.Data.Upgrades.Shield)
	local duration = GameConfig.Lock.Duration + extraTime
	if newbie then
		duration = math.max(duration, base.LockUntil - now)
	end
	base.CooldownUntil = now + duration + GameConfig.Lock.Cooldown - lessCooldown
	self:Protect(session, duration, "Shield")
	services.PlayerService:Effect("Lock", { Base = base.Index })
	return true
end

function BaseService:ResetCooldown(session: any)
	session.Base.CooldownUntil = 0
	self:_publish(session.Base)
end

function BaseService:Step()
	local now = workspace:GetServerTimeNow()
	for _, base in self.Bases do
		if base.Locked then
			if base.LockUntil <= now then
				self:_setBarrier(base, false)
				self:_publish(base)
			else
				self:_ejectIntruders(base)
			end
		end
	end
end

-- ───────────────────────────── upgrade visuals
local TINTS = { main = "ColorMain", light = "ColorLight", dark = "ColorDark", accent = "ColorAccent", floor = "ColorFloor" }

function BaseService:_applySet(base: any, name: string)
	if base.Applied[name] then
		return
	end
	local source = levelSets:FindFirstChild(name)
	if not source then
		return
	end
	base.Applied[name] = true
	local set = source:Clone()
	for _, part in set:GetDescendants() do
		if part:IsA("BasePart") then
			-- parts are stored in base-local space with a theme colour slot
			part.CFrame = base.CFrame * part.CFrame
			local tint = part:GetAttribute("Tint")
			if tint and TINTS[tint] then
				part.Color = base.Model:GetAttribute(TINTS[tint])
			end
		end
	end
	set:SetAttribute("Born", workspace:GetServerTimeNow())
	set.Parent = base.Upgrades
end

function BaseService:ApplyVisuals(session: any)
	local base = session.Base
	local data = session.Data
	for level = 1, data.Upgrades.Base do
		self:_applySet(base, "Base" .. level)
	end
	for _, track in { "Income", "Shield", "Decor" } do
		for level = 1, data.Upgrades[track] do
			self:_applySet(base, track .. level)
		end
	end
	for level = 1, math.min(3, data.Rebirths) do
		self:_applySet(base, "Rebirth" .. level)
	end
end

function BaseService:Start()
	services.RemoteGuard.Bind("LockBase", { Rate = 2, Burst = 3 }, function(session)
		local ok, code = self:Lock(session)
		if ok then
			services.QuestService:Progress(session, "Lock", 1)
		end
		return ok, code
	end)
end

return BaseService
