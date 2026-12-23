--[[
	Keeps the interface readable on phones, tablets and big monitors.
	Every HUD block is designed in reference pixels and gets its own UIScale, so it stays anchored to its corner.
]]
local UserInputService = game:GetService("UserInputService")

local Responsive = {
	Width = 1280,
	Height = 720,
	Touch = false,
	Compact = false, -- phones
}

local scales: { { Scale: UIScale, Kind: string } } = {}
local listeners: { () -> () } = {}

local function factor(kind: string): number
	local w, h = Responsive.Width, Responsive.Height
	if kind == "Window" then
		return math.clamp(math.min(w / 850, h / 540), 0.45, 1.45)
	elseif kind == "Side" then
		-- side panels shrink more on phones to leave room for the thumbstick and jump button
		return math.clamp(math.min(w / 1280, h / 720), if Responsive.Compact then 0.66 else 0.7, 1.3)
	end
	return math.clamp(math.min(w / 1280, h / 720), 0.62, 1.3)
end

local function refresh()
	local camera = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	if size.X < 50 or size.Y < 50 then
		return
	end
	Responsive.Width, Responsive.Height = size.X, size.Y
	Responsive.Touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	Responsive.Compact = Responsive.Touch and size.Y < 560
	for _, entry in scales do
		entry.Scale.Scale = factor(entry.Kind)
	end
	for _, callback in listeners do
		callback()
	end
end

function Responsive.Attach(object: GuiObject, kind: string)
	local scale = Instance.new("UIScale")
	scale.Name = "ScreenScale"
	scale.Scale = factor(kind)
	scale.Parent = object
	table.insert(scales, { Scale = scale, Kind = kind })
end

function Responsive.OnChange(callback: () -> ())
	table.insert(listeners, callback)
	callback()
end

function Responsive.Start()
	local connection: RBXScriptConnection? = nil
	local function watch()
		if connection then
			connection:Disconnect()
		end
		local camera = workspace.CurrentCamera
		if camera then
			connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
		end
		refresh()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
	watch()
end

return Responsive
