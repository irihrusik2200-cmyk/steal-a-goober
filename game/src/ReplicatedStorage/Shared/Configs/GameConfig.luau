-- Main balance sheet of the game. Server and client read the same numbers.
return table.freeze({
	Version = "1.0.0",
	MaxPlayers = 8,
	BaseCount = 8,

	StartCoins = 100,
	MaxCoins = 1e15,
	SellRatio = 0.5,

	WalkSpeed = 20,
	JumpHeight = 8,
	RespawnDelay = 3,

	Conveyor = table.freeze({
		Speed = 6, -- studs per second
		SpawnInterval = 2.4, -- seconds between Goobers
		Prefill = 12, -- the belt is never empty when a server starts
		BuyDistance = 13, -- prompt range
		BuyTolerance = 7, -- extra studs the server allows because of latency
		RarePity = 22, -- guaranteed Rare or better after this many spawns
		CheapPity = 5, -- guaranteed beginner-friendly Goober after this many spawns
		CheapPrice = 100,
	}),

	Steal = table.freeze({
		HoldDuration = 1.6,
		Distance = 11,
		Tolerance = 6,
		SpeedMultiplier = 0.72,
		MaxCarryTime = 75,
		-- Anti teleport: a carrier earns distance at this rate (legal top speed is about 25) and may keep a small
		-- reserve for lag spikes. Moving further than that, also straight into the own base, cancels the theft.
		MaxStudsPerSecond = 45,
		StartReserve = 12,
		MaxReserve = 60,
	}),

	Lock = table.freeze({
		Duration = 30,
		Cooldown = 60,
		NewbieDuration = 150,
	}),

	Combat = table.freeze({
		Cooldown = 0.75,
		Range = 11,
		StunTime = 1.1,
		ImmunityTime = 2.5,
	}),

	Data = table.freeze({
		StoreName = "StealAGoober_Profiles",
		TransferStoreName = "StealAGoober_Transfers",
		Schema = 3,
		TransferTimeout = 45, -- a theft that cannot be stored for both players within this time is undone
		AutosaveInterval = 120,
		RetryInterval = 30, -- after a failed autosave
		ImportantSaveGap = 8, -- thefts, upgrades and rare purchases are stored this quickly
		LockTimeout = 600, -- a server that is silent for so long (5 missed autosaves) counts as crashed
		LoadWait = 40, -- rejoin: patience with the final save of the previous session
		FinalSaveWindow = 600, -- how long the save of a player who left is repeated during an outage
		LoadAttempts = 8, -- while another server holds the lock (4 s apart)
		OutageAttempts = 4, -- requests without any answer before a visit becomes temporary (about 10 s)
		BudgetReserve = 20, -- autosaves pause below this request budget, leaving room for players who leave
		SaveAttempts = 4,
	}),

	Rival = table.freeze({
		Enabled = true, -- a friendly bot base so stealing can be tried even in solo play
		MinFreeBases = 2,
		Goobers = 6,
		RestockDelay = 45,
		LockEvery = 70,
		LockDuration = 14,
	}),

	Rebirth = table.freeze({
		BaseCost = 1_000_000,
		CostMultiplier = 4,
		BaseSpecies = 8,
		SpeciesPerRebirth = 2,
		IncomeBonus = 0.5, -- +50% forever per rebirth
		StartCoinsBonus = 400,
	}),
})
