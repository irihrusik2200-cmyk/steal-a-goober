-- What the world events do and when the next one starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.Configs.EventConfig)

local scripts = script.Parent.Parent
local Components = require(script.Parent.Components)
local Create = require(script.Parent.Create)
local I18n = require(scripts.Controllers.I18n)
local Format = require(Shared.Modules.Format)
local State = require(scripts.Controllers.State)
local Theme = require(script.Parent.Theme)

return function(gui: Instance): any
	local window = Components.Window(gui, { Name = "Events", Key = "events.title", Icon = "🎉", Color = Theme.Green, Width = 700, Height = 420 })
	Create("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = window.Content })
	local world = ReplicatedStorage:WaitForChild("World")

	local rows = {}
	for index, id in EventConfig.Order do
		local config = EventConfig.Events[id]
		local card = Components.Card({ Name = id, Size = UDim2.new(1, 0, 0, 96), Order = index, Color = Theme.White, Parent = window.Content })
		Components.Gradient(Theme.Lighter(config.Color, 0.86), Theme.Lighter(config.Color, 0.55), 0).Parent = card
		Create("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(70, 70), BackgroundColor3 = config.Color, Parent = card }, {
			Components.Round(),
			Components.Stroke(3),
			Components.Label({ Text = config.Icon, Font = "number", TextSize = 40 }),
		})
		Components.Label({ Key = "event." .. id, TextSize = 24, Fit = true, Align = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(96, 10), Size = UDim2.fromOffset(330, 30), Parent = card })
		Components.Label({ Key = "event." .. id .. ".about", TextSize = 15, Fit = true, Wrapped = true, Color = Theme.Muted, Align = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(96, 42), Size = UDim2.new(1, -262, 0, 44), Parent = card })
		local badge = Components.Card({ Radius = 16, Stroke = 3, Anchor = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(140, 60), Color = Theme.Gray, Parent = card })
		rows[id] = {
			Badge = badge,
			Head = Components.Label({ TextSize = 13, Fit = true, Color = Theme.White, Stroke = 1.5, Position = UDim2.fromOffset(6, 7), Size = UDim2.new(1, -12, 0, 18), Parent = badge }),
			Time = Components.Label({ Font = "number", TextSize = 24, Fit = true, Color = Theme.White, Stroke = 2, Position = UDim2.fromOffset(6, 25), Size = UDim2.new(1, -12, 0, 28), Parent = badge }),
		}
	end

	local function refresh()
		local now = State.Now()
		local current = world:GetAttribute("EventId") or ""
		for id, row in rows do
			row.Head.FontFace = Theme.Fonts[I18n.Language]
			if id == current then
				row.Head.Text = I18n.T("events.now")
				row.Time.Text = Format.Time((world:GetAttribute("EventEndsAt") or 0) - now)
				row.Badge.BackgroundColor3 = Theme.Green
			elseif current == "" and id == world:GetAttribute("NextEventId") then
				row.Head.Text = I18n.T("events.next")
				row.Time.Text = Format.Time((world:GetAttribute("NextEventAt") or 0) - now)
				row.Badge.BackgroundColor3 = Theme.Orange
			else
				row.Head.Text = I18n.T("events.lasts", { time = EventConfig.Events[id].Duration })
				row.Time.Text = "..."
				row.Badge.BackgroundColor3 = Theme.Gray
			end
		end
	end
	window.OnOpen = refresh
	task.spawn(function()
		while true do
			task.wait(0.5)
			if window.IsOpen then
				refresh()
			end
		end
	end)
	return window
end
