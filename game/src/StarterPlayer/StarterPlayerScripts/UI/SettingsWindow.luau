-- Sound, graphics, language and (inside Studio only) test tools.
local RunService = game:GetService("RunService")

local scripts = script.Parent.Parent
local Components = require(script.Parent.Components)
local Create = require(script.Parent.Create)
local State = require(scripts.Controllers.State)
local Theme = require(script.Parent.Theme)

return function(gui: Instance): any
	local window = Components.Window(gui, { Name = "Settings", Key = "settings.title", Icon = "🔧", Color = Theme.Orange, Width = 640, Height = if RunService:IsStudio() then 500 else 406 })
	local content = window.Content

	for index, name in { "Music", "Sfx", "Labels", "LowGraphics", "Effects", "Shadows" } do
		local column, row = (index - 1) % 2, (index - 1) // 2
		local card = Components.Card({
			Name = name,
			Size = UDim2.new(0.5, -6, 0, 58),
			Position = UDim2.new(column * 0.5, column * 6, 0, row * 68),
			Color = Theme.Lilac,
			Parent = content,
		})
		Components.Label({ Key = "settings." .. name, TextSize = 20, Fit = true, Align = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -110, 1, 0), Parent = card })
		local set = Components.Toggle({
			Value = State.Get("Setting" .. name, false),
			Parent = card,
			OnChange = function(value)
				task.spawn(State.Request, "SaveSetting", name, tostring(value))
			end,
		})
		State.Watch({ "Setting" .. name }, function()
			set(State.Get("Setting" .. name, false))
		end)
	end

	local language = Components.Card({ Name = "Language", Size = UDim2.new(1, 0, 0, 62), Position = UDim2.fromOffset(0, 204), Color = Theme.Lilac, Parent = content })
	Components.Label({ Key = "settings.language", TextSize = 20, Fit = true, Align = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(170, 62), Parent = language })
	local buttons = {}
	for index, info in { { "en", "English" }, { "ru", "Русский" } } do
		buttons[info[1]] = Components.Button({
			Name = info[1],
			Text = info[2],
			TextSize = 19,
			Color = Theme.Gray,
			Anchor = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14 - (2 - index) * 152, 0.5, 0),
			Size = UDim2.fromOffset(142, 44),
			Radius = 14,
			Parent = language,
			OnClick = function()
				task.spawn(State.Request, "SaveSetting", "Language", info[1])
			end,
		})
		buttons[info[1]].Label.FontFace = Theme.Fonts[info[1]]
	end
	local I18n = require(scripts.Controllers.I18n)
	local function refresh()
		for code, button in buttons do
			button.SetColor(if I18n.Language == code then Theme.Green else Theme.Gray)
		end
	end
	I18n.OnChange(refresh)
	refresh()

	Components.Label({ Key = "settings.controls", TextSize = 16, Fit = true, Color = Theme.Muted, Position = UDim2.fromOffset(0, 274), Size = UDim2.new(1, 0, 0, 28), Parent = content })

	if RunService:IsStudio() then
		local tools = Components.Card({ Name = "Studio", Size = UDim2.new(1, 0, 0, 92), Position = UDim2.fromOffset(0, 308), Color = Color3.fromRGB(255, 240, 206), Parent = content })
		Components.Label({ Key = "settings.studio", TextSize = 14, Color = Theme.Muted, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 18), Parent = tools })
		local holder = Create("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 30), Size = UDim2.new(1, -20, 0, 50), Parent = tools }, {
			Create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for index, info in {
			{ "Coins", "studio.Coins", Theme.Yellow, 118 },
			{ "Legendary", "studio.Legendary", Theme.Orange, 132 },
			{ "Shield", "studio.Shield", Theme.Blue, 88 },
			{ "RainbowHour", "🌈", Theme.Pink, 58 },
			{ "CrazyConveyor", "⚡", Theme.Purple, 58 },
			{ "FoodRain", "🍕", Theme.Green, 58 },
		} do
			local isKey = string.find(info[2], ".", 1, true) ~= nil
			Components.Button({
				Name = info[1],
				Key = if isKey then info[2] else nil,
				Icon = if isKey then nil else info[2],
				TextSize = 15,
				Color = info[3],
				Size = UDim2.fromOffset(info[4], 46),
				Radius = 13,
				Order = index,
				Parent = holder,
				OnClick = function()
					task.spawn(State.Request, "StudioTool", info[1])
				end,
			})
		end
	end
	return window
end
