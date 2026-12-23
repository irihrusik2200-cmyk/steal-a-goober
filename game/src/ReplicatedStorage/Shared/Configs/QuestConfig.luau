-- A short guided chain first, then endless rotating quests.
-- Event: Buy | Own | Lock | Upgrade | Steal | Discover | Food | BuyRare | BuyEpic | Rebirth
-- Target tells the client where the guiding arrow should point.
local QuestConfig = {}

QuestConfig.Chain = {
	{ Id = "buy", Event = "Buy", Goal = 1, Reward = 60, Target = "Conveyor" },
	{ Id = "own", Event = "Own", Goal = 3, Reward = 120, Target = "Conveyor" },
	{ Id = "lock", Event = "Lock", Goal = 1, Reward = 150, Target = "Lock" },
	{ Id = "upgrade", Event = "Upgrade", Goal = 1, Reward = 250, Target = "Terminal" },
	{ Id = "steal", Event = "Steal", Goal = 1, Reward = 400, Target = "Rival" },
	{ Id = "discover", Event = "Discover", Goal = 6, Reward = 1_000 },
	{ Id = "own", Event = "Own", Goal = 8, Reward = 2_000 },
	{ Id = "buyRare", Event = "BuyRare", Goal = 1, Reward = 8_000 },
	{ Id = "steal", Event = "Steal", Goal = 4, Reward = 15_000 },
	{ Id = "discover", Event = "Discover", Goal = 12, Reward = 40_000 },
	{ Id = "buyEpic", Event = "BuyEpic", Goal = 1, Reward = 120_000 },
	{ Id = "rebirth", Event = "Rebirth", Goal = 1, Reward = 20_000 },
}

QuestConfig.Loop = {
	{ Id = "buy", Event = "Buy", Goal = 5 },
	{ Id = "food", Event = "Food", Goal = 12 },
	{ Id = "steal", Event = "Steal", Goal = 2 },
	{ Id = "lock", Event = "Lock", Goal = 3 },
}

QuestConfig.LoopMinReward = 500
QuestConfig.LoopIncomeSeconds = 45

function QuestConfig.Get(index: number)
	local chain = QuestConfig.Chain
	if index <= #chain then
		return chain[index], false
	end
	local loop = QuestConfig.Loop
	return loop[(index - #chain - 1) % #loop + 1], true
end

return QuestConfig
