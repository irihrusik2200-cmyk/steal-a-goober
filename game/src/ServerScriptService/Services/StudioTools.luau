-- Test helpers for the settings window. They answer ONLY inside Roblox Studio, live servers reject every call.
local RunService = game:GetService("RunService")

local StudioTools = {}

local services: any

function StudioTools:Init(registry)
	services = registry
end

function StudioTools:Start()
	services.RemoteGuard.Bind("StudioTool", { Types = { "string" }, Rate = 5, Burst = 10 }, function(session, action)
		if not RunService:IsStudio() then
			return false, "BadRequest"
		end
		if action == "Coins" then
			services.EconomyService:Add(session, math.max(10_000, session.Data.Coins * 9))
			return true
		elseif action == "Legendary" then
			services.ConveyorService.ForcedRarity = "Legendary"
			return true
		elseif action == "Shield" then
			services.BaseService:ResetCooldown(session)
			return true
		elseif action == "StopEvent" then
			services.EventService:Finish()
			return true
		end
		services.EventService:Finish()
		return services.EventService:Begin(action), "BadRequest"
	end)
end

return StudioTools
