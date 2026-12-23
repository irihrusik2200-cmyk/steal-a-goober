--[[
	Pure maths of the ring conveyor, shared by server and client.

	The belt state is one string "epoch|offset|speed". Every position is a function of server time, so
	nothing has to be moved or replicated while Goobers travel and all players see the same thing.
]]
local Belt = {}

Belt.Radius = 34
Belt.Top = 1.5
local START_ANGLE = math.rad(-90 + 9) -- just in front of the portal
local END_ANGLE = math.rad(-90 + 350) -- behind the portal, one lap later

Belt.Length = (END_ANGLE - START_ANGLE) * Belt.Radius

function Belt.Encode(epoch: number, offset: number, speed: number): string
	return string.format("%.4f|%.4f|%.4f", epoch, offset, speed)
end

function Belt.Decode(state: any): (number, number, number)
	if type(state) == "string" then
		local a, b, c = string.match(state, "^([%-%d%.]+)|([%-%d%.]+)|([%-%d%.]+)$")
		local epoch, offset, speed = tonumber(a), tonumber(b), tonumber(c)
		if epoch and offset and speed then
			return epoch, offset, speed
		end
	end
	return 0, 0, 0
end

-- Total studs the belt has travelled at the given server time.
function Belt.Travel(epoch: number, offset: number, speed: number, now: number): number
	return offset + (now - epoch) * speed
end

-- World frame of something that has travelled `distance` studs from the portal; looks at the crowd.
function Belt.CFrameAt(distance: number): CFrame
	local angle = START_ANGLE + distance / Belt.Radius
	local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local position = direction * Belt.Radius + Vector3.new(0, Belt.Top, 0)
	return CFrame.lookAt(position, position + direction) * CFrame.Angles(0, math.rad(-18), 0)
end

-- Rotation of the belt surface for a travelled distance.
function Belt.SurfaceRotation(travel: number): CFrame
	return CFrame.Angles(0, -(travel / Belt.Radius) % (2 * math.pi), 0)
end

return Belt
