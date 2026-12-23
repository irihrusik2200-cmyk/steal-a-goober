-- Opens one window at a time above a dimmed background.
local scripts = script.Parent.Parent
local Components = require(script.Parent.Components)
local Create = require(script.Parent.Create)
local Sounds = require(scripts.Controllers.SoundController)
local Theme = require(script.Parent.Theme)

local Windows = { Current = nil }

local windows: { [string]: any } = {}
local dim: TextButton

function Windows.Close()
	local current = Windows.Current
	if current then
		Windows.Current = nil
		windows[current].Close()
		Components.Tween(dim, TweenInfo.new(0.15), { BackgroundTransparency = 1 })
		task.delay(0.15, function()
			if not Windows.Current then
				dim.Visible = false
			end
		end)
	end
end

function Windows.Open(name: string)
	if Windows.Current == name then
		Windows.Close()
		return
	end
	local window = windows[name]
	if not window then
		return
	end
	if Windows.Current then
		windows[Windows.Current].Close()
	end
	Windows.Current = name
	dim.Visible = true
	Components.Tween(dim, TweenInfo.new(0.2), { BackgroundTransparency = 0.5 })
	Sounds.Play("Open")
	window.Open()
end

function Windows.Start(gui: ScreenGui)
	dim = Create("TextButton", {
		Name = "Dim",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 1, 80),
		Position = UDim2.fromOffset(0, -40),
		BackgroundColor3 = Theme.Ink,
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 20,
		Parent = gui,
	})
	dim.Activated:Connect(Windows.Close)
	local layer = Create("Frame", {
		Name = "Windows",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 21,
		Parent = gui,
	})
	for _, name in { "Collection", "Shop", "Upgrades", "Settings", "Events", "Rebirth" } do
		local window = require(script.Parent:WaitForChild(name .. "Window"))(layer, Windows.Open)
		window.OnClose = Windows.Close
		windows[name] = window
	end
end

return Windows
