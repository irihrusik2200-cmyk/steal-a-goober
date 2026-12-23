-- Rebirth requirements, shown by the UI and enforced by the server.
local GameConfig = require(script.Parent.Parent.Configs.GameConfig)
local CreatureData = require(script.Parent.Parent.CreatureData)

local Rebirth = {}

-- coins and number of discovered species needed for the next rebirth
function Rebirth.Requirements(rebirths: number): (number, number)
	local config = GameConfig.Rebirth
	local cost = config.BaseCost * config.CostMultiplier ^ math.min(rebirths, 12)
	local species = math.min(CreatureData.Count, config.BaseSpecies + config.SpeciesPerRebirth * rebirths)
	return cost, species
end

function Rebirth.Multiplier(rebirths: number): number
	return 1 + GameConfig.Rebirth.IncomeBonus * rebirths
end

return Rebirth
