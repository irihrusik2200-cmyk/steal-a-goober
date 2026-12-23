-- One active quest at a time. The first ones teach the game, later ones repeat forever.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared.Configs.QuestConfig)

local QuestService = {}

local services: any

function QuestService:Init(registry)
	services = registry
end

function QuestService:_reward(session: any, quest: any, looped: boolean): number
	if looped then
		return math.floor(math.max(QuestConfig.LoopMinReward, session.Income * QuestConfig.LoopIncomeSeconds))
	end
	return quest.Reward
end

-- "Own" and "Discover" are measured from the current state, everything else is counted.
function QuestService:_measure(session: any, quest: any): number
	if quest.Event == "Own" then
		return services.CreatureService:Count(session)
	elseif quest.Event == "Discover" then
		return services.DiscoveryService:Count(session)
	end
	return session.Data.Quest.Progress
end

function QuestService:_publish(session: any)
	local player = session.Player
	if not player then
		return
	end
	local state = session.Data.Quest
	local quest, looped = QuestConfig.Get(state.Index)
	player:SetAttribute("QuestReward", self:_reward(session, quest, looped))
	player:SetAttribute("QuestGoal", quest.Goal)
	player:SetAttribute("QuestProgress", math.min(quest.Goal, self:_measure(session, quest)))
	player:SetAttribute("QuestTarget", quest.Target or "")
	player:SetAttribute("QuestId", quest.Id)
	player:SetAttribute("QuestIndex", state.Index)
end

function QuestService:_check(session: any)
	local state = session.Data.Quest
	for _ = 1, #QuestConfig.Chain do
		local quest, looped = QuestConfig.Get(state.Index)
		if self:_measure(session, quest) < quest.Goal then
			break
		end
		local reward = self:_reward(session, quest, looped)
		state.Index += 1
		state.Progress = 0
		services.EconomyService:Add(session, reward)
		services.PlayerService:Notify(session, "questDone", "quest", { amount = reward })
	end
	self:_publish(session)
end

function QuestService:Begin(session: any)
	self:_check(session)
end

function QuestService:Progress(session: any, event: string, amount: number)
	if session.IsBot or session.Closing then
		return
	end
	local state = session.Data.Quest
	local quest = QuestConfig.Get(state.Index)
	if quest.Event == event then
		state.Progress += amount
	end
	self:_check(session)
end

return QuestService
