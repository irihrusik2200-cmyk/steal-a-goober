-- Read-only view of the server state published as attributes, plus request helpers with friendly error messages.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local State = { Player = player }

-- set by Notifications, avoids a circular require
State.ShowError = nil :: ((code: string) -> ())?

function State.Get(name: string, default: any?): any
	local value = player:GetAttribute(name)
	return if value == nil then default else value
end

-- Calls back immediately and after every change of one of the attributes.
function State.Watch(names: { string }, callback: () -> ())
	for _, name in names do
		player:GetAttributeChangedSignal(name):Connect(callback)
	end
	callback()
end

function State.BaseModel(): Model?
	local index = State.Get("BaseIndex", 0)
	return if index > 0 then workspace.Bases:FindFirstChild("Base" .. index) else nil
end

-- Sends a request to the server. Returns ok, code; shows the reason when the server refuses.
function State.Request(name: string, ...: any): (boolean, string?)
	local remote = remotes:WaitForChild(name) :: RemoteFunction
	local success, ok, code = pcall(remote.InvokeServer, remote, ...)
	if not success then
		ok, code = false, "ServerError"
	end
	if not ok and State.ShowError and code then
		State.ShowError(code)
	end
	return ok == true, code
end

function State.Now(): number
	return workspace:GetServerTimeNow()
end

return State
