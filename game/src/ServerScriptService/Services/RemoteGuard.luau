-- Single gate for every client request: rate limit, argument types, session state, error isolation.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local RemoteGuard = {}

local buckets: { [Player]: { [string]: { Tokens: number, At: number } } } = {}
local playerService: any = nil

function RemoteGuard:Init(services)
	playerService = services.PlayerService
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
end

-- Token bucket: `rate` requests per second with short bursts allowed.
local function allow(player: Player, name: string, rate: number, burst: number): boolean
	local now = os.clock()
	local list = buckets[player]
	if not list then
		list = {}
		buckets[player] = list
	end
	local bucket = list[name]
	if not bucket then
		bucket = { Tokens = burst, At = now }
		list[name] = bucket
	end
	bucket.Tokens = math.min(burst, bucket.Tokens + (now - bucket.At) * rate)
	bucket.At = now
	if bucket.Tokens < 1 then
		return false
	end
	bucket.Tokens -= 1
	return true
end

local function validArguments(types: { string }, ...: any): boolean
	if select("#", ...) > #types then
		return false
	end
	for index, expected in types do
		local value = (select(index, ...))
		if typeof(value) ~= expected then
			return false
		end
		if expected == "string" and #value > 64 then
			return false
		end
		if expected == "number" and (value ~= value or math.abs(value) == math.huge) then
			return false
		end
	end
	return true
end

export type Options = { Types: { string }?, Rate: number?, Burst: number? }

-- handler(session, ...) must return ok: boolean, code: string?
function RemoteGuard.Bind(name: string, options: Options, handler: (session: any, ...any) -> ...any)
	local remote = Remotes:WaitForChild(name) :: RemoteFunction
	local types = options.Types or {}
	local rate, burst = options.Rate or 4, options.Burst or 6

	remote.OnServerInvoke = function(player: Player, ...: any)
		if player.Parent ~= Players then
			return false, "NotReady"
		end
		if not allow(player, name, rate, burst) then
			return false, "TooFast"
		end
		if not validArguments(types, ...) then
			return false, "BadRequest"
		end
		local session = playerService:Get(player)
		if not session or not session.Ready or session.Closing then
			return false, "NotReady"
		end
		local ok, result, code = pcall(handler, session, ...)
		if not ok then
			warn(`[{name}] {result}`)
			return false, "ServerError"
		end
		return result, code
	end
end

return RemoteGuard
