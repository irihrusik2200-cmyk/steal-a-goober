--[[
	Moves a stolen Goober from one save to another without duplicating or losing it, even if the server crashes.

	Two DataStore keys cannot be written atomically, so this is a two-phase commit with one deciding record:

	  1. MARK    The owner's save lists the Goober as "Outgoing", the thief's save holds it with the same mark.
	             Both saves must be confirmed.
	  2. DECIDE  One record in TransferJournal becomes "committed". This single write is the moment of the transfer.
	  3. CLEAN   The marks disappear with the next normal saves, then the record is deleted.

	A crash at any point leaves marks behind. DataService asks the journal when such a save is loaded:
	committed = the thief has it, everything else = the owner has it. Both saves read the same record, so they
	always agree.

	Players see the Goober at its new home immediately. Until the decision (normally about a second) it cannot be
	sold or stolen again, and its old place stays reserved in case it has to come back.

	Errors: every stage is protected. Whatever goes wrong, a transfer ends as "committed" or "aborted", and an
	aborted Goober keeps its mark and its reserved place until it really stands on the owner's base again.
]]
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Configs.GameConfig)
local Guard = require(Shared.Modules.Guard)
local Journal = require(script.Parent.TransferJournal)

local CONFIG = GameConfig.Data

type Transfer = {
	Tx: string,
	From: any,
	To: any,
	Creature: any,
	Entry: any,
	Clean: number,
	Broken: boolean?, -- its thread ended without a decision
	Recovering: boolean?,
}

local TransferService = {
	Active = {} :: { [string]: Transfer }, -- not decided yet
	Returning = {} :: { [string]: Transfer }, -- aborted, the Goober is on its way back to the owner
}

local services: any

function TransferService:Init(registry)
	services = registry
end

local function isLive(session: any): boolean
	return not session.Closing and services.PlayerService:GetByUserId(session.UserId) == session
end

function TransferService:HasOpen(session: any): boolean
	for _, list in { self.Active, self.Returning } do
		for _, transfer in list do
			if transfer.From == session or transfer.To == session then
				return true
			end
		end
	end
	return false
end

-- True as soon as a save that contains the mark is confirmed.
local function persist(session: any, deadline: number): boolean
	while os.clock() < deadline do
		if session.Closing then
			-- the final snapshot was taken with the mark inside
			while session.FinalStored == nil and os.clock() < deadline do
				task.wait(0.1)
			end
			return session.FinalStored == true
		end
		if services.PlayerService:Save(session) then
			return true
		end
		task.wait(1)
	end
	return false
end

-- Committed: the mark has done its job. The saves forget it with their next snapshot.
local function finish(transfer: Transfer)
	local from, slot = transfer.From, transfer.Entry.Slot
	from.Outgoing[transfer.Tx] = nil
	if from.Slots[slot] == transfer.Tx then
		from.Slots[slot] = nil
	end
	for _, session in { from, transfer.To } do
		session.Decided[transfer.Tx] = transfer
	end
end

--[[
	Aborted: the Goober leaves the thief and returns to its lawful owner. Returns false while that is not complete;
	Step() repeats it. Until then the owner's mark and place stay, so his saves give the Goober back as well.
]]
function TransferService:_giveBack(transfer: Transfer): boolean
	local from, to, entry, tx = transfer.From, transfer.To, transfer.Entry, transfer.Tx
	local creature = transfer.Creature
	if creature.State ~= "Removed" then
		pcall(services.CreatureService.Remove, services.CreatureService, creature)
		if creature.State ~= "Removed" then
			return false -- never hand out a second copy
		end
		Guard("TransferService", function()
			if isLive(to) then
				to.Data.Stats.Steals = math.max(0, to.Data.Stats.Steals - 1)
				services.EconomyService:Recalculate(to)
				services.PlayerService:Publish(to)
				services.PlayerService:Notify(to, "stealUndone", "warning", { creature = entry.Id })
			end
		end)
	end
	if not isLive(from) then
		-- he left: his last save contains the mark, the next load returns the Goober
		self.Returning[tx] = nil
		return true
	end

	local slot = entry.Slot
	if from.Slots[slot] == tx then
		from.Slots[slot] = nil
	elseif from.Slots[slot] ~= nil then
		slot = nil -- should never happen; any free place is better than none
	end
	local ok, created = pcall(services.CreatureService.Create, services.CreatureService, from, entry.Id, entry.Variant, slot, nil, entry.Key)
	if not (ok and created) then
		if from.Slots[entry.Slot] == nil then
			from.Slots[entry.Slot] = tx
		end
		return false
	end
	from.Outgoing[tx] = nil
	self.Returning[tx] = nil
	Guard("TransferService", function()
		from.Data.Stats.Lost = math.max(0, from.Data.Stats.Lost - 1)
		services.EconomyService:Recalculate(from)
		services.PlayerService:Publish(from)
		services.PlayerService:Notify(from, "stealReturned", "success", { creature = entry.Id })
	end)
	return true
end

-- Applies a decision that is final. Never throws.
local function settle(self: any, transfer: Transfer, decision: string)
	transfer.Creature.Tx = nil
	if decision == "committed" then
		Guard("TransferService", finish, transfer)
	else
		self.Returning[transfer.Tx] = transfer
		Guard("TransferService", self._giveBack, self, transfer)
	end
	self.Active[transfer.Tx] = nil
end

local function run(self: any, transfer: Transfer)
	local deadline = os.clock() + CONFIG.TransferTimeout
	local stored: { [string]: boolean } = {}
	for name, session in { From = transfer.From, To = transfer.To } do
		task.spawn(function()
			local ok, result = pcall(persist, session, deadline)
			stored[name] = ok and result == true
		end)
	end
	while stored.From == nil or stored.To == nil do
		task.wait(0.05)
	end

	local decision: string? = "aborted" -- nothing was ever written to the journal, so this is safe to decide alone
	if stored.From and stored.To then
		-- from the first attempt on only the journal knows the truth: ask until it answers
		local info = { From = transfer.From.UserId, To = transfer.To.UserId, Id = transfer.Entry.Id, Key = transfer.Entry.Key }
		local attempt = 0
		repeat
			local ok, answer = pcall(Journal.Commit, transfer.Tx, info)
			decision = if ok then answer else nil
			if not decision then
				attempt += 1
				task.wait(math.min(0.5 * 2 ^ attempt, 10))
			end
		until decision
	end
	settle(self, transfer, decision :: string)
end

--[[
	Call right after CreatureService:Transfer, without yielding in between: every later snapshot has the mark.
	Returns false when one side is never saved (bot, visit without DataStore): there is nothing to protect then.
]]
function TransferService:Begin(creature: any, from: any, to: any, oldSlot: number): boolean
	if not from.Persistent or not to.Persistent then
		return false
	end
	local tx = HttpService:GenerateGUID(false)
	local entry = {
		Tx = tx,
		Id = creature.Id,
		Variant = creature.Variant,
		Key = creature.Key,
		Slot = oldSlot,
		To = to.UserId,
	}
	local transfer: Transfer = { Tx = tx, From = from, To = to, Creature = creature, Entry = entry, Clean = 0 }
	-- four plain assignments: the mark exists completely or not at all
	creature.Tx = tx
	from.Outgoing[tx] = entry
	from.Slots[oldSlot] = tx
	self.Active[tx] = transfer
	task.spawn(function()
		local ok, message = pcall(run, self, transfer)
		if not ok then
			warn("[TransferService] " .. tostring(message))
			transfer.Broken = true -- Step() asks the journal and finishes the job
		end
	end)
	return true
end

function TransferService:Step()
	for _, transfer in table.clone(self.Returning) do
		Guard("TransferService", self._giveBack, self, transfer)
	end
	for tx, transfer in self.Active do
		if transfer.Broken and not transfer.Recovering then
			transfer.Recovering = true
			task.spawn(function()
				-- no decision in the journal means the transfer never became valid, and it is closed for good
				local decision: string? = nil
				repeat
					local ok, answer = pcall(Journal.Resolve, tx)
					decision = if ok then answer else nil
					if not decision then
						task.wait(5)
					end
				until decision
				settle(self, transfer, decision :: string)
			end)
		end
	end
end

-- A snapshot of this session was confirmed. Marks that are gone from both saves need no journal record any more.
function TransferService:Stored(session: any, snapshot: any)
	for tx, transfer in session.Decided do
		local mentioned = false
		for _, list in { snapshot.Goobers, snapshot.Outgoing } do
			for _, entry in list do
				mentioned = mentioned or entry.Tx == tx
			end
		end
		if not mentioned then
			session.Decided[tx] = nil
			transfer.Clean += 1
			if transfer.Clean == 2 then
				task.spawn(Journal.Forget, tx)
			end
		end
	end
end

-- Shutdown: a transfer that does not finish in time is settled when the players return.
function TransferService:Flush(seconds: number)
	local deadline = os.clock() + seconds
	while next(self.Active) and os.clock() < deadline do
		task.wait(0.1)
	end
end

return TransferService
