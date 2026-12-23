--[[
	Durable decisions about Goobers that move between two saves.

	One small record per transfer: "committed" or "aborted". Whoever writes first decides, everybody else reads the
	answer. Every function may be repeated any number of times (lost answers, retries, two servers at once) and
	always gives the same result.
]]
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared").Configs.GameConfig)

local TransferJournal = {}

local store: any = nil

local function key(tx: string): string
	return "tx_" .. tx
end

-- Returns the decision that is valid from now on, or nil when the DataStore did not answer.
local function decide(tx: string, wish: string, info: any?): string?
	local decision: string? = nil
	local ok, message = pcall(function()
		store = store or DataStoreService:GetDataStore(GameConfig.Data.TransferStoreName)
		store:UpdateAsync(key(tx), function(record)
			if type(record) == "table" and (record.State == "committed" or record.State == "aborted") then
				decision = record.State
				return nil
			end
			decision = wish
			return { State = wish, Time = os.time(), Info = info }
		end)
	end)
	if not ok then
		warn(`[TransferJournal] {tx}: {message}`)
		return nil
	end
	return decision
end

-- Only called after BOTH saves are known to contain the mark of this transfer.
function TransferJournal.Commit(tx: string, info: any): string?
	return decide(tx, "committed", info)
end

-- Used when a save with an open mark is loaded. No decision yet means the transfer never happened, and it is
-- closed for good, so a slow server cannot commit it afterwards.
function TransferJournal.Resolve(tx: string): string?
	for attempt = 1, 4 do
		local decision = decide(tx, "aborted")
		if decision then
			return decision
		end
		task.wait(attempt)
	end
	return nil
end

-- Only called when neither save mentions the transfer any more.
function TransferJournal.Forget(tx: string)
	pcall(function()
		store:RemoveAsync(key(tx))
	end)
end

return TransferJournal
