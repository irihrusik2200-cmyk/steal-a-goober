--[[
	Player saves.

	Rules that keep progress safe:
	1. LOCK. A profile is opened only after its lock was written with our own random token. A lock of another server
	   that is still fresh is never replaced, not even by the last attempt. Locks expire only when their server has
	   been silent for LockTimeout seconds (crash).
	2. OWNERSHIP. Every write checks the token. No lock or a different token = the write is refused and the session ends.
	3. ORDER. Each player has one writer. It always takes the newest snapshot, so an older one can never follow it, and
	   the final save (which also releases the lock) always comes after everything that was started before.
	4. REJOIN. Opening a profile waits until the previous session of the same player is completely stored.
	5. A profile that failed to load is never saved, so an outage cannot replace progress with an empty save.
	6. TRANSFERS. Marks of an unfinished theft are settled through TransferJournal before the data is used.
	7. DAMAGE. Unreadable data is replaced by the previous good save, and a copy of it is kept in record.Damaged.

	Studio without API access: safe "temporary" mode, the game is fully playable but nothing is written.
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureData = require(Shared.CreatureData)
local GameConfig = require(Shared.Configs.GameConfig)
local RarityConfig = require(Shared.Configs.RarityConfig)
local UpgradeConfig = require(Shared.Configs.UpgradeConfig)

local TransferJournal = require(script.Parent.TransferJournal)

local CONFIG = GameConfig.Data
-- Unique for this server process. Studio has no JobId, and two Studio servers can start within the same second.
local SERVER_ID = HttpService:GenerateGUID(false)

type Job = { Seq: number, Data: any?, Release: boolean }
type Profile = {
	UserId: number,
	Token: string, -- proves that the lock inside the DataStore belongs to exactly this session
	Seq: number, -- number of the newest snapshot
	Stored: number, -- newest snapshot that is known to be written
	Settled: number, -- newest snapshot nobody has to wait for any more
	Job: Job?, -- always the newest snapshot, older ones are dropped
	Working: boolean,
	Closing: boolean, -- the final save was requested, nothing newer may follow
	ClosingAt: number,
	Closed: boolean,
	Leftover: boolean, -- no session behind it, only removes a lock that a lost request may have placed
}

local DataService = {
	Temporary = false, -- true when DataStores are unavailable (unpublished place / API access disabled)
	Closing = false, -- set at shutdown: shorter pauses between attempts
	OnLost = nil :: ((userId: number) -> ())?, -- another server owns the profile now
}

local store: any = nil
local reached = false -- at least one request succeeded in this server
local profiles: { [number]: Profile } = {} -- a profile stays here until its lock is released
local opening: { [number]: boolean } = {}

local function template()
	return {
		Coins = GameConfig.StartCoins,
		TotalEarned = 0,
		Rebirths = 0,
		Upgrades = { Base = 1, Income = 0, Shield = 0, Decor = 0 },
		Goobers = {},
		Collection = {},
		Quest = { Index = 1, Progress = 0 },
		Stats = { Steals = 0, Lost = 0, Bought = 0, Food = 0, Joins = 0, PlayTime = 0 },
		Settings = {
			Music = true,
			Sfx = true,
			Labels = true,
			LowGraphics = false, -- "Low detail"
			Effects = true, -- particles and lights
			Shadows = true,
			Language = "auto",
		},
		NewbieShieldUsed = false,
		Outgoing = {}, -- stolen Goobers whose transfer was not decided when this was saved
	}
end
DataService.Template = template

local function number(value: any, default: number, min: number, max: number, integer: boolean?): number
	if type(value) ~= "number" or value ~= value then
		return default
	end
	value = math.clamp(value, min, max)
	return if integer then math.floor(value) else value
end

-- Each entry upgrades a raw save from the given schema to the next one.
local MIGRATIONS = {
	[1] = function(raw)
		-- Schema 1 stored Goobers as plain ids, variants and slots arrived with schema 2.
		if type(raw.Goobers) == "table" then
			for index, entry in raw.Goobers do
				if type(entry) == "string" then
					raw.Goobers[index] = { Id = entry, Variant = "Normal", Slot = index }
				end
			end
		end
		return raw
	end,
}

-- Rebuilds a save from scratch, copying only values that make sense.
function DataService.Sanitize(raw: any, schema: number?)
	local data = template()
	if type(raw) ~= "table" then
		return data
	end
	for version = schema or CONFIG.Schema, CONFIG.Schema - 1 do
		if MIGRATIONS[version] then
			raw = MIGRATIONS[version](raw)
		end
	end

	data.Coins = number(raw.Coins, data.Coins, 0, GameConfig.MaxCoins)
	data.TotalEarned = number(raw.TotalEarned, 0, 0, 1e18)
	data.Rebirths = number(raw.Rebirths, 0, 0, 1000, true)
	data.NewbieShieldUsed = raw.NewbieShieldUsed == true

	local upgrades = if type(raw.Upgrades) == "table" then raw.Upgrades else {}
	for name, track in UpgradeConfig.Tracks do
		data.Upgrades[name] = number(upgrades[name], track.Min, track.Min, track.Max, true)
	end

	local capacity = UpgradeConfig.Capacity(data.Upgrades.Base)
	local usedSlots = {}
	local usedKeys = {}
	local waiting = {}
	-- a mark keeps its place, so the Goober can always return
	for _, entry in if type(raw.Outgoing) == "table" then raw.Outgoing else {} do
		if type(entry) == "table" and type(entry.Tx) == "string" and CreatureData.Get(entry.Id) then
			local slot = number(entry.Slot, 0, 0, capacity, true)
			if slot >= 1 and not usedSlots[slot] then
				usedSlots[slot] = true
				table.insert(data.Outgoing, {
					Tx = entry.Tx,
					Id = entry.Id,
					Variant = if RarityConfig.IsVariant(entry.Variant) then entry.Variant else "Normal",
					Key = if type(entry.Key) == "string" then entry.Key else nil,
					Slot = slot,
				})
			end
		end
	end
	for _, entry in if type(raw.Goobers) == "table" then raw.Goobers else {} do
		if type(entry) == "table" and CreatureData.Get(entry.Id) and not (entry.Key and usedKeys[entry.Key]) then
			if type(entry.Key) == "string" then
				usedKeys[entry.Key] = true
			end
			local clean = {
				Key = if type(entry.Key) == "string" then entry.Key else nil,
				Tx = if type(entry.Tx) == "string" then entry.Tx else nil,
				Id = entry.Id,
				Variant = if RarityConfig.IsVariant(entry.Variant) then entry.Variant else "Normal",
				Slot = number(entry.Slot, 0, 0, capacity, true),
			}
			if clean.Slot >= 1 and not usedSlots[clean.Slot] then
				usedSlots[clean.Slot] = true
				table.insert(data.Goobers, clean)
			else
				table.insert(waiting, clean)
			end
		end
	end
	for _, entry in waiting do
		for slot = 1, capacity do
			if not usedSlots[slot] then
				usedSlots[slot] = true
				entry.Slot = slot
				table.insert(data.Goobers, entry)
				break
			end
		end
	end

	if type(raw.Collection) == "table" then
		for id, entry in raw.Collection do
			if CreatureData.Get(id) then
				local source = if type(entry) == "table" then entry else {}
				data.Collection[id] = {
					Count = number(source.Count, 1, 1, 1e9, true),
					Golden = source.Golden == true,
					Rainbow = source.Rainbow == true,
				}
			end
		end
	end

	if type(raw.Quest) == "table" then
		data.Quest.Index = number(raw.Quest.Index, 1, 1, 1e6, true)
		data.Quest.Progress = number(raw.Quest.Progress, 0, 0, 1e6, true)
	end
	if type(raw.Stats) == "table" then
		for key in data.Stats do
			data.Stats[key] = number(raw.Stats[key], 0, 0, 1e12, true)
		end
	end
	if type(raw.Settings) == "table" then
		for key, default in data.Settings do
			if type(raw.Settings[key]) == type(default) then
				data.Settings[key] = raw.Settings[key]
			end
		end
	end
	local language = data.Settings.Language
	if language ~= "en" and language ~= "ru" then
		data.Settings.Language = "auto"
	end
	return data
end

-- Complete enough to be trusted. Everything else is only used when there is nothing better.
local function isHealthy(raw: any): boolean
	return type(raw) == "table"
		and type(raw.Coins) == "number"
		and raw.Coins == raw.Coins
		and type(raw.Goobers) == "table"
		and type(raw.Upgrades) == "table"
end

-- Chooses the data to play with. Returns raw data, its schema and whether something was damaged.
local function choose(record: any): (any, number?, boolean)
	local current, previous = record.Data, record.Previous
	local schema = tonumber(record.Schema)
	local previousSchema = tonumber(record.PreviousSchema) or schema
	if isHealthy(current) then
		return current, schema, false
	elseif isHealthy(previous) then
		return previous, previousSchema, true
	elseif type(current) == "table" then
		return current, schema, true
	elseif type(previous) == "table" then
		return previous, previousSchema, true
	end
	return nil, schema, current ~= nil or previous ~= nil or schema ~= nil
end

-- Finishes or undoes thefts that were interrupted by a crash. False = the journal did not answer.
local function settleTransfers(data: any): boolean
	local kept = {}
	for _, entry in data.Goobers do
		if entry.Tx then
			local decision = TransferJournal.Resolve(entry.Tx)
			if not decision then
				return false
			end
			entry.Tx = nil
			if decision ~= "committed" then
				continue -- the theft never became valid, the Goober is still in the owner's save
			end
		end
		table.insert(kept, entry)
	end
	for _, entry in data.Outgoing do
		local decision = TransferJournal.Resolve(entry.Tx)
		if not decision then
			return false
		end
		if decision == "aborted" then
			table.insert(kept, { Key = entry.Key, Id = entry.Id, Variant = entry.Variant, Slot = entry.Slot })
		end
	end
	data.Goobers = kept
	data.Outgoing = {}
	return true
end

function DataService:_goTemporary(reason: string)
	if not self.Temporary then
		self.Temporary = true
		warn("[DataService] DataStore is unavailable, progress will NOT be saved in this session: " .. reason)
	end
end

local function openStore(): any
	if not store then
		store = DataStoreService:GetDataStore(CONFIG.StoreName)
	end
	return store
end

function DataService:Init()
	local ok, result = pcall(openStore)
	if not ok then
		if RunService:IsStudio() then
			self:_goTemporary(tostring(result))
		else
			-- Load tries again, an unlucky server start must not disable saving forever
			warn("[DataService] GetDataStore failed: " .. tostring(result))
		end
	end
end

local function key(userId: number): string
	return "player_" .. tostring(userId)
end

local function isAccessError(message: string): boolean
	return string.find(message, "StudioAccessToApisNotAllowed", 1, true) ~= nil
		or string.find(message, "publish this place", 1, true) ~= nil
		or string.find(message, "403", 1, true) ~= nil
end

local function pause(attempt: number)
	task.wait(if DataService.Closing then 0.5 else math.min(2 ^ attempt * 0.5, 15))
end

-- ───────────────────────────── writer
-- "saved" = stored, "lost" = the profile belongs to somebody else, "error" = try again
local function write(profile: Profile, job: Job): (string, any)
	local outcome = "error"
	local ok, message = pcall(function()
		openStore():UpdateAsync(key(profile.UserId), function(record)
			-- the callback may run several times, every run starts from scratch
			outcome = "lost"
			if type(record) ~= "table" then
				return nil
			end
			local lock = record.Lock
			if type(lock) ~= "table" or lock.Token ~= profile.Token then
				if lock == nil and record.ReleasedBy == profile.Token then
					outcome = "saved" -- our final save was stored earlier, only the answer got lost
				end
				return nil
			end
			outcome = "saved"
			-- a repeated request whose first try did arrive must not push the good backup out
			if job.Data and (tonumber(lock.Seq) or 0) < job.Seq then
				if isHealthy(record.Data) then
					record.Previous = record.Data
					record.PreviousSchema = record.Schema
				end
				record.Data = job.Data
				record.Schema = CONFIG.Schema
				record.SavedAt = os.time()
			end
			if job.Release then
				record.Lock = nil
				record.ReleasedBy = profile.Token
			else
				record.Lock = { Server = SERVER_ID, Job = game.JobId, Token = profile.Token, Time = os.time(), Seq = job.Seq }
			end
			return record
		end)
	end)
	if not ok then
		return "error", message
	end
	reached = true
	return outcome, nil
end

local function close(profile: Profile)
	profile.Job = nil
	profile.Closed = true
	profile.Closing = true
	if profiles[profile.UserId] == profile then
		profiles[profile.UserId] = nil
	end
end

local function runWriter(profile: Profile)
	if profile.Working then
		return -- the running writer picks up the new job
	end
	profile.Working = true
	task.spawn(function()
		local attempt = 0
		while profile.Job do
			local job = profile.Job :: Job
			local result, message = write(profile, job)
			if result == "saved" then
				attempt = 0
				profile.Stored = job.Seq
				profile.Settled = job.Seq
				if job.Release then
					close(profile)
				elseif profile.Job == job then
					profile.Job = nil
				end
			elseif result == "lost" then
				local wasPlaying = not profile.Closing
				close(profile)
				warn(`[DataService] {profile.UserId} is owned by another server, this session can no longer be saved`)
				if wasPlaying and DataService.OnLost then
					DataService.OnLost(profile.UserId)
				end
			else
				attempt += 1
				warn(`[DataService] Save attempt {attempt} failed for {profile.UserId}: {message}`)
				local newest = profile.Job :: Job
				local giveUp = if newest.Release
					then os.clock() - profile.ClosingAt > CONFIG.FinalSaveWindow
					else attempt >= CONFIG.SaveAttempts
				if giveUp and newest.Release then
					close(profile)
				elseif giveUp then
					-- the player is still here, the next autosave brings a newer snapshot
					profile.Settled = newest.Seq
					profile.Job = nil
				else
					pause(attempt)
				end
			end
		end
		profile.Working = false
	end)
end

local function submit(profile: Profile, data: any?, release: boolean): number
	profile.Seq += 1
	if release then
		profile.Closing = true
		profile.ClosingAt = os.clock()
	end
	profile.Job = { Seq = profile.Seq, Data = data, Release = release }
	runWriter(profile)
	return profile.Seq
end

-- ───────────────────────────── public
local function newProfile(userId: number, token: string, closing: boolean): Profile
	return {
		UserId = userId,
		Token = token,
		Seq = 0,
		Stored = 0,
		Settled = 0,
		Job = nil,
		Working = false,
		Closing = closing,
		ClosingAt = if closing then os.clock() else 0,
		Closed = false,
		Leftover = closing,
	}
end

local function open(self: any, userId: number, wanted: () -> boolean): (any, string, number?)
	-- the previous session of this player on this server has to be stored first
	local waitUntil = os.clock() + CONFIG.LoadWait
	while profiles[userId] do
		if not wanted() then
			return nil, "cancelled"
		elseif os.clock() > waitUntil then
			if profiles[userId].Leftover then
				return template(), "temporary" -- only our own cleanup is waiting for the DataStore
			end
			return nil, "locked", CONFIG.LoadWait
		end
		task.wait(0.1)
	end

	-- one token for all attempts: if an answer gets lost, the next attempt recognises its own lock
	local token = HttpService:GenerateGUID(false)
	local status, uncertain, failures = "failed", false, 0
	local lockedFor: number? = nil -- a lock of another server was seen: seconds until it would expire
	for attempt = 1, CONFIG.LoadAttempts do
		if not wanted() then
			status = "cancelled"
			break
		end
		local outcome, raw, schema, remaining = "error", nil, nil, 0
		local ok, message = pcall(function()
			openStore():UpdateAsync(key(userId), function(record)
				outcome, raw, schema = "error", nil, nil
				if type(record) ~= "table" then
					record = if record == nil then {} else { Damaged = { Data = record, Time = os.time() } }
				end
				if (tonumber(record.Schema) or 0) > CONFIG.Schema then
					outcome = "newer" -- saved by a newer version of the game, this server would damage it
					return nil
				end
				local lock = record.Lock
				local now = os.time()
				if
					type(lock) == "table"
					and lock.Token ~= token
					and lock.Server ~= SERVER_ID -- our own leftovers: nobody here uses this profile (checked above)
					and now - (tonumber(lock.Time) or 0) < CONFIG.LockTimeout
				then
					outcome = "locked"
					remaining = CONFIG.LockTimeout - (now - (tonumber(lock.Time) or 0))
					return nil
				end
				outcome = "open"
				local damaged
				raw, schema, damaged = choose(record)
				if damaged and not record.Damaged then
					record.Damaged = { Data = record.Data, Time = now } -- for manual repair, never overwritten
				end
				record.Lock = { Server = SERVER_ID, Job = game.JobId, Token = token, Time = now, Seq = 0 }
				record.ReleasedBy = nil
				return record
			end)
		end)

		if ok then
			reached = true
			if outcome == "open" then
				profiles[userId] = newProfile(userId, token, false)
				local data = DataService.Sanitize(raw, schema)
				if not settleTransfers(data) then
					-- the journal does not answer: give the profile back untouched and treat it like an outage
					self:Release(userId)
					return template(), "temporary"
				end
				return data, "ok"
			end
			status = outcome
			if outcome == "locked" then
				lockedFor = remaining
			elseif outcome == "newer" then
				break
			end
		else
			status, uncertain = "failed", true
			failures += 1
			warn(`[DataService] Load attempt {attempt} failed for {userId}: {message}`)
			if RunService:IsStudio() and not reached and isAccessError(tostring(message)) then
				self:_goTemporary(tostring(message))
				break
			end
			if failures >= CONFIG.OutageAttempts and not lockedFor then
				break
			end
		end
		if attempt < CONFIG.LoadAttempts then
			if outcome == "locked" then
				task.wait(4)
			else
				pause(attempt)
			end
		end
	end

	if uncertain then
		-- a request that looked failed may still have placed our lock; clean up without blocking the player
		local leftover = newProfile(userId, token, true)
		profiles[userId] = leftover
		submit(leftover, nil, true)
	end
	if lockedFor then
		-- in use elsewhere. Never answered with empty data: that would look like lost progress
		return nil, "locked", lockedFor
	elseif status == "failed" then
		-- the DataStore never answered: the player may play, but nothing of this visit is read or written
		return template(), "temporary"
	end
	return nil, status
end

--[[
	Opens a profile and takes its lock. Returns data, status:
	"ok"        the profile is ours, data is the saved progress
	"temporary" the DataStore does not answer at all: fresh data for a visit that is never written
	"locked"    in use on another server: no data, third result = seconds until that lock would expire
	"newer"     saved by a newer game version: no data
	"cancelled" the player left meanwhile
	Only "ok" gives write access. `wanted` stops the attempts when the player is already gone.
]]
function DataService:Load(userId: number, wanted: (() -> boolean)?): (any, string, number?)
	local stillWanted = wanted or function()
		return true
	end
	if self.Temporary then
		return template(), "temporary"
	end
	while opening[userId] do
		if not stillWanted() then
			return nil, "cancelled"
		end
		task.wait(0.1)
	end
	opening[userId] = true
	local ok, data, status, info = pcall(open, self, userId, stillWanted)
	opening[userId] = nil
	if not ok then
		warn("[DataService] " .. tostring(data))
		return nil, "failed"
	end
	return data, status, info
end

-- Requests this server may still send right now. Autosaves wait when it gets low, final saves never do.
function DataService:Budget(): number
	local ok, value = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync)
	end)
	return if ok and type(value) == "number" then value else math.huge
end

-- Hands over a snapshot and waits until it, or a newer one, is stored. `release` also gives the profile back.
function DataService:Save(userId: number, data: any, release: boolean?): boolean
	local profile = profiles[userId]
	if not profile or profile.Closing then
		return false
	end
	local seq = submit(profile, data, release == true)
	while profile.Settled < seq and not profile.Closed do
		task.wait(0.05)
	end
	return profile.Stored >= seq
end

-- Gives a profile back without changing it (the player left before the session started).
function DataService:Release(userId: number)
	local profile = profiles[userId]
	if profile and not profile.Closing then
		submit(profile, nil, true)
	end
end

-- Shutdown: waits until every profile is stored and released. Returns false when time ran out.
function DataService:Flush(seconds: number): boolean
	self.Closing = true
	local deadline = os.clock() + seconds
	while next(profiles) or next(opening) do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.1)
	end
	return true
end

return DataService
