-- Collection book: remembers every species a player ever owned.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureData = require(Shared.CreatureData)

local DiscoveryService = {}

local services: any
local discoverRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Discover") :: RemoteEvent

function DiscoveryService:Init(registry)
	services = registry
end

function DiscoveryService:Count(session: any): number
	local count = 0
	for _ in session.Data.Collection do
		count += 1
	end
	return count
end

function DiscoveryService:Register(session: any, id: string, variant: string)
	if session.IsBot then
		return
	end
	local collection = session.Data.Collection
	local entry = collection[id]
	local isNew = entry == nil
	if not entry then
		entry = { Count = 0, Golden = false, Rainbow = false }
		collection[id] = entry
	end
	entry.Count += 1
	if variant == "Golden" or variant == "Rainbow" then
		entry[variant] = true
	end
	services.PlayerService:PublishCollection(session)
	if isNew then
		discoverRemote:FireClient(session.Player, id, self:Count(session), CreatureData.Count)
		services.QuestService:Progress(session, "Discover", 0)
	end
end

return DiscoveryService
