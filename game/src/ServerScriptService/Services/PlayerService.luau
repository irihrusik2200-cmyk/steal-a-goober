--[[
	Sessions: joins data, base, creatures and character of a player.
	State that the client needs is published as attributes on the Player, so late UI never misses an update.
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Configs.GameConfig)
local Guard = require(Shared.Modules.Guard)
local ShopConfig = require(Shared.Configs.ShopConfig)
local UpgradeConfig = require(Shared.Configs.UpgradeConfig)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local PlayerService = {
	Sessions = {}, -- [Player] = session
	ByUserId = {}, -- [UserId] = session (bots use negative ids)
	ShuttingDown = false,
}

local services: any
local loading: { [Player]: boolean } = {}

local KICK = {
	locked = "Your progress is still open on another server. Nothing is lost – please join again in about %d min."
		.. "\nТвой прогресс ещё открыт на другом сервере. Ничего не потеряно – зайди снова примерно через %d мин.",
	newer = "The game was updated. Please join again to get a new server!"
		.. "\nИгра обновилась. Зайди снова, чтобы попасть на новый сервер!",
	failed = "Your save could not be loaded. Nothing is lost – please join again in a minute!"
		.. "\nСохранение не загрузилось. Ничего не потеряно – зайди снова через минуту!",
	lost = "You continued playing on another server.\nТы продолжил игру на другом сервере.",
}

function PlayerService:Init(registry)
	services = registry
	Players.CharacterAutoLoads = false
	services.DataService.OnLost = function(userId: number)
		-- playing on would only produce progress (and stealable Goobers) that nobody can store
		local session = self.ByUserId[userId]
		if session and session.Player then
			session.Player:Kick(KICK.lost)
		end
	end
end

-- ───────────────────────────── lookups
function PlayerService:Get(player: Player): any
	return self.Sessions[player]
end

function PlayerService:GetByUserId(userId: number): any
	return self.ByUserId[userId]
end

-- Living character parts or nil.
function PlayerService:Body(session: any): (BasePart?, Humanoid?)
	local player = session.Player
	local character = player and player.Character
	if not character or not character.Parent then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

-- ───────────────────────────── messages
function PlayerService:Notify(session: any, messageKey: string, kind: string?, params: { [string]: any }?)
	if session.Player and not session.Closing then
		Remotes.Notify:FireClient(session.Player, messageKey, kind or "info", params or {})
	end
end

function PlayerService:Effect(name: string, data: { [string]: any })
	Remotes.Effect:FireAllClients(name, data)
end

-- ───────────────────────────── published state
function PlayerService:Publish(session: any)
	local player = session.Player
	if not player then
		return
	end
	local data = session.Data
	player:SetAttribute("Coins", math.floor(data.Coins))
	player:SetAttribute("Income", session.Income)
	player:SetAttribute("Rebirths", data.Rebirths)
	player:SetAttribute("Steals", data.Stats.Steals)
	player:SetAttribute("BaseIndex", session.Base.Index)
	player:SetAttribute("Goobers", services.CreatureService:Count(session))
	player:SetAttribute("Capacity", UpgradeConfig.Capacity(data.Upgrades.Base))
	for _, track in UpgradeConfig.Order do
		player:SetAttribute("Upgrade" .. track, data.Upgrades[track])
	end
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Coins.Value = math.floor(data.Coins)
		stats.Goobers.Value = player:GetAttribute("Goobers")
		stats.Steals.Value = data.Stats.Steals
	end
end

function PlayerService:PublishCollection(session: any)
	if session.Player then
		local count = 0
		for _ in session.Data.Collection do
			count += 1
		end
		session.Player:SetAttribute("Discovered", count)
		session.Player:SetAttribute("Collection", HttpService:JSONEncode(session.Data.Collection))
	end
end

function PlayerService:PublishSettings(session: any)
	if session.Player then
		for name, value in session.Data.Settings do
			session.Player:SetAttribute("Setting" .. name, value)
		end
	end
end

-- ───────────────────────────── movement speed (single place that is allowed to change it)
function PlayerService:UpdateSpeed(session: any)
	local _, humanoid = self:Body(session)
	if not humanoid then
		return
	end
	local speed = GameConfig.WalkSpeed + UpgradeConfig.SpeedBonus(session.Data.Upgrades.Decor)
	local now = workspace:GetServerTimeNow()
	if (session.Boosts.SpeedSoda or 0) > now then
		speed *= ShopConfig.Items.SpeedSoda.SpeedMultiplier
	end
	if session.Carry then
		speed *= GameConfig.Steal.SpeedMultiplier
	end
	if (session.StunnedUntil or 0) > os.clock() then
		speed = 5
	end
	humanoid.WalkSpeed = speed
end

-- ───────────────────────────── characters
local function setCollisionGroup(instance: Instance, group: string)
	if instance:IsA("BasePart") then
		instance.CollisionGroup = group
	end
end

function PlayerService:_onCharacter(session: any, character: Model)
	local player = session.Player
	local humanoid = character:WaitForChild("Humanoid", 15) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 15) :: BasePart?
	if not humanoid or not root or player.Character ~= character or session.Closing then
		return
	end

	-- the owner's collision group walks through the owner's own shield
	local group = "Owner" .. session.Base.Index
	for _, part in character:GetDescendants() do
		setCollisionGroup(part, group)
	end
	character.DescendantAdded:Connect(function(part)
		setCollisionGroup(part, group)
	end)

	humanoid.UseJumpPower = false
	humanoid.JumpHeight = GameConfig.JumpHeight
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	session.StunnedUntil = 0
	self:UpdateSpeed(session)

	local backpack = player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack", 5)
	if backpack and not backpack:FindFirstChild("SqueakyHammer") then
		ServerStorage.Tools.SqueakyHammer:Clone().Parent = backpack
	end

	humanoid.Died:Once(function()
		Guard("PlayerService", services.StealService.Cancel, services.StealService, session, "died")
		task.wait(GameConfig.RespawnDelay) -- the respawn must happen whatever went wrong above
		if player.Parent == Players and not session.Closing and player.Character == character then
			self:_spawn(session)
		end
	end)

	-- RespawnLocation puts everybody on their own base; this is the safety net
	task.wait(0.3)
	if character.Parent and humanoid.Health > 0 and (root.Position - session.Base.SpawnCFrame.Position).Magnitude > 40 then
		character:PivotTo(session.Base.SpawnCFrame)
	end
end

function PlayerService:_spawn(session: any)
	local player = session.Player
	for _ = 1, 3 do
		if player.Parent ~= Players or session.Closing then
			return
		end
		player.RespawnLocation = session.Base.Spawn
		local ok, message = pcall(function()
			player:LoadCharacterAsync()
		end)
		if ok then
			return
		end
		warn("[PlayerService] LoadCharacter failed: " .. tostring(message))
		task.wait(1)
	end
end

-- ───────────────────────────── join / leave
function PlayerService:_createLeaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, info in { { "Coins", "NumberValue" }, { "Goobers", "IntValue" }, { "Steals", "IntValue" } } do
		local value = Instance.new(info[2])
		value.Name = info[1]
		value.Parent = folder
	end
	folder.Parent = player
end

function PlayerService:Add(player: Player)
	if self.Sessions[player] or loading[player] or self.ShuttingDown then
		return
	end
	loading[player] = true
	local function wanted(): boolean
		return player.Parent == Players and not self.ShuttingDown
	end
	local data, status, info = services.DataService:Load(player.UserId, wanted)
	loading[player] = nil

	if not wanted() then
		if status == "ok" then
			services.DataService:Release(player.UserId)
		end
		return
	end
	if not data then
		-- no session and no base: an empty base would look like lost progress
		local text = KICK[status] or KICK.failed
		if status == "locked" then
			local minutes = math.max(1, math.ceil((info or 60) / 60))
			text = string.format(text, minutes, minutes)
		end
		player:Kick(text)
		return
	end

	local session = {
		Player = player,
		UserId = player.UserId,
		Name = player.DisplayName,
		IsBot = false,
		Data = data,
		Creatures = {},
		Slots = {},
		Boosts = {},
		ShopReady = {},
		Income = 0,
		Carry = nil,
		PendingSteal = nil,
		Ready = false,
		Closing = false,
		JoinedAt = os.clock(),
		LastSave = os.clock(),
		Persistent = status == "ok",
		SaveSoon = false,
		Outgoing = {}, -- [Tx] = stolen Goober whose transfer is not decided yet
		Decided = {}, -- [Tx] = finished transfer that is still mentioned in the last save
		FinalStored = nil, -- result of the last save after leaving
	}

	-- a bot never keeps a real player from getting a base
	services.RivalService:MakeRoom()
	if not services.BaseService:Assign(session) then
		services.DataService:Release(player.UserId)
		player:Kick("This server is full. Please join another one!")
		return
	end
	self.Sessions[player] = session
	self.ByUserId[player.UserId] = session
	data.Stats.Joins += 1

	local restored = Guard("PlayerService", function()
		self:_createLeaderstats(player)
		services.CreatureService:Restore(session)
		assert(services.CreatureService:Count(session) == #data.Goobers, "not every Goober could be restored")
		services.BaseService:ApplyVisuals(session)
		services.EconomyService:Recalculate(session)
		self:Publish(session)
		self:PublishCollection(session)
		self:PublishSettings(session)
		services.QuestService:Begin(session)

		if not data.NewbieShieldUsed then
			data.NewbieShieldUsed = true
			services.BaseService:Protect(session, GameConfig.Lock.NewbieDuration, "Newbie")
		end
	end)
	if not restored then
		-- a half restored session is never saved (see Remove), the stored data stays as it is
		player:Kick(KICK.failed)
		return
	end

	session.CharacterConnection = player.CharacterAdded:Connect(function(character)
		self:_onCharacter(session, character)
	end)
	session.Ready = true
	player:SetAttribute("Temporary", status == "temporary")
	player:SetAttribute("Ready", true)
	self:_spawn(session)
end

-- Plain copy of everything that belongs into the save file. Creatures that are being carried by a thief still
-- belong to the owner, so a half finished theft can never be stored as a completed one.
function PlayerService:Snapshot(session: any): any
	local data = session.Data
	local snapshot = {
		Coins = data.Coins,
		TotalEarned = data.TotalEarned,
		Rebirths = data.Rebirths,
		Upgrades = table.clone(data.Upgrades),
		Goobers = services.CreatureService:Snapshot(session),
		Collection = {},
		Quest = table.clone(data.Quest),
		Stats = table.clone(data.Stats),
		Settings = table.clone(data.Settings),
		NewbieShieldUsed = data.NewbieShieldUsed,
		Outgoing = {},
	}
	for _, entry in session.Outgoing do
		table.insert(snapshot.Outgoing, table.clone(entry))
	end
	for id, entry in data.Collection do
		snapshot.Collection[id] = table.clone(entry)
	end
	snapshot.Stats.PlayTime += math.floor(os.clock() - session.JoinedAt)
	return snapshot
end

function PlayerService:Remove(player: Player)
	local session = self.Sessions[player]
	if not session or session.Closing then
		return
	end
	session.Closing = true
	if session.CharacterConnection then
		session.CharacterConnection:Disconnect()
	end
	-- finish or cancel every theft first, then freeze the save, then free the base; none of this yields and
	-- no error in one step may prevent the final save
	Guard("PlayerService", services.StealService.Cancel, services.StealService, session, "left")
	Guard("PlayerService", services.StealService.CancelAgainst, services.StealService, session, "ownerLeft")
	local ok, snapshot = pcall(self.Snapshot, self, session)
	Guard("PlayerService", services.CreatureService.Clear, services.CreatureService, session)
	Guard("PlayerService", services.BaseService.Release, services.BaseService, session)
	self.Sessions[player] = nil
	self.ByUserId[session.UserId] = nil

	if not session.Ready or not ok then
		-- incomplete in memory: give the profile back unchanged instead of storing a part of it
		if not ok then
			warn("[PlayerService] Snapshot failed: " .. tostring(snapshot))
		end
		session.FinalStored = false
		Guard("PlayerService", services.DataService.Release, services.DataService, session.UserId)
		return
	end
	local saved, stored = pcall(services.DataService.Save, services.DataService, session.UserId, snapshot, true)
	if not saved then
		-- must never happen; but a profile that stays locked would keep the player out for ten minutes
		warn("[PlayerService] Final save failed: " .. tostring(stored))
		stored = false
		Guard("PlayerService", services.DataService.Release, services.DataService, session.UserId)
	end
	session.FinalStored = stored == true
	if stored then
		Guard("PlayerService", services.TransferService.Stored, services.TransferService, session, snapshot)
	end
end

-- Stores the current state. True = this state, or a newer one, is confirmed.
function PlayerService:Save(session: any): boolean
	if session.Closing or not session.Persistent then
		return false
	end
	session.LastSave = os.clock()
	session.SaveSoon = false
	local snapshot = self:Snapshot(session)
	if services.DataService:Save(session.UserId, snapshot, false) then
		services.TransferService:Stored(session, snapshot)
		return true
	end
	-- come back earlier than the normal autosave
	session.LastSave = os.clock() - GameConfig.Data.AutosaveInterval + GameConfig.Data.RetryInterval
	return false
end

-- For moments that would hurt after a server crash: upgrades, rare purchases, boxes.
function PlayerService:RequestSave(session: any)
	session.SaveSoon = true
end

function PlayerService:Step()
	for player, session in table.clone(self.Sessions) do
		Guard("PlayerService", self._stepSession, self, player, session)
	end
end

function PlayerService:_stepSession(player: Player, session: any)
	local now = workspace:GetServerTimeNow()
	if session.Ready and not session.Closing then
		-- expired boosts
		for id, endsAt in session.Boosts do
			if endsAt <= now then
				session.Boosts[id] = nil
				player:SetAttribute("Boost" .. id, 0)
				self:UpdateSpeed(session)
				services.EconomyService:Recalculate(session)
			end
		end
		if session.StunnedUntil and session.StunnedUntil > 0 and session.StunnedUntil <= os.clock() then
			session.StunnedUntil = 0
			self:UpdateSpeed(session)
		end
		local sinceSave = os.clock() - session.LastSave
		local due = sinceSave > GameConfig.Data.AutosaveInterval
			or session.SaveSoon and sinceSave > GameConfig.Data.ImportantSaveGap
		if session.Persistent and due and services.DataService:Budget() > GameConfig.Data.BudgetReserve then
			task.spawn(Guard, "PlayerService", self.Save, self, session)
		end
	end
end

function PlayerService:_shutdown()
	self.ShuttingDown = true
	for player in table.clone(self.Sessions) do
		task.spawn(self.Remove, self, player)
	end
	-- also covers players who left a moment ago and profiles that are just being opened
	local start = os.clock()
	if not services.DataService:Flush(27) then
		warn("[PlayerService] Some profiles could not be stored before the server closed")
	end
	services.TransferService:Flush(28 - (os.clock() - start))
end

function PlayerService:Start()
	Players.PlayerAdded:Connect(function(player)
		self:Add(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self:Remove(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(self.Add, self, player)
	end
	game:BindToClose(function()
		self:_shutdown()
	end)

	local RemoteGuard = services.RemoteGuard
	RemoteGuard.Bind("SaveSetting", { Types = { "string", "string" }, Rate = 3, Burst = 8 }, function(session, name, value)
		local settings = session.Data.Settings
		local current = settings[name]
		if type(current) == "boolean" and (value == "true" or value == "false") then
			settings[name] = value == "true"
		elseif name == "Language" and (value == "en" or value == "ru" or value == "auto") then
			settings.Language = value
		else
			return false, "BadRequest"
		end
		self:PublishSettings(session)
		return true
	end)

	RemoteGuard.Bind("GoHome", { Rate = 0.25, Burst = 1 }, function(session)
		if session.Carry then
			return false, "Carrying"
		end
		local root = self:Body(session)
		if not root then
			return false, "NotReady"
		end
		session.Player.Character:PivotTo(session.Base.SpawnCFrame)
		return true
	end)
end

return PlayerService
