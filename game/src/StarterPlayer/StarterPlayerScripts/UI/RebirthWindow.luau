-- Rebirth with clear requirements and a two-step confirmation, so nobody resets by accident.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Modules.Format)
local Rebirth = require(Shared.Modules.Rebirth)

local scripts = script.Parent.Parent
local Components = require(script.Parent.Components)
local Create = require(script.Parent.Create)
local I18n = require(scripts.Controllers.I18n)
local State = require(scripts.Controllers.State)
local Theme = require(script.Parent.Theme)

return function(gui: Instance): any
	local window = Components.Window(gui, { Name = "Rebirth", Key = "rebirth.title", Icon = "🌟", Color = Theme.Orange, Width = 720, Height = 470 })
	local content = window.Content

	local bonus = Components.Label({ TextSize = 24, Fit = true, Color = Color3.fromRGB(206, 112, 0), Size = UDim2.new(1, 0, 0, 32), Parent = content })

	-- requirements
	local bars = {}
	for index, key in { "rebirth.coins", "rebirth.species" } do
		local x = (index - 1) * 0.5
		Components.Label({ Key = key, TextSize = 16, Fit = true, Align = Enum.TextXAlignment.Left, Position = UDim2.new(x, index * 6 - 2, 0, 40), Size = UDim2.new(0.5, -14, 0, 20), Parent = content })
		local bar, set = Components.Progress({ Size = UDim2.new(0.5, -10, 0, 30), Position = UDim2.new(x, (index - 1) * 10, 0, 62), Color = Theme.Green, Parent = content })
		bars[index] = {
			Set = set,
			Label = Components.Label({ Font = "number", TextSize = 17, Fit = true, Color = Theme.White, Stroke = 2, ZIndex = 3, Parent = bar }),
		}
	end

	-- get / keep / lose
	for index, info in {
		{ "get", Theme.Green, "✨" },
		{ "keep", Theme.Blue, "🔒" },
		{ "lose", Theme.Red, "❗" },
	} do
		local card = Components.Card({
			Name = info[1],
			Size = UDim2.new(1 / 3, -8, 0, 148),
			Position = UDim2.new((index - 1) / 3, (index - 1) * 4, 0, 106),
			Color = Theme.Lighter(info[2], 0.78),
			Parent = content,
		})
		local header = Create("Frame", { Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = info[2], Parent = card }, { Components.Corner(18) })
		Components.Label({ Text = info[3], Font = "number", TextSize = 20, Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(6, 0), Parent = header })
		Components.Label({ Key = "rebirth." .. info[1], TextSize = 17, Fit = true, Color = Theme.White, Stroke = 2, Position = UDim2.fromOffset(40, 4), Size = UDim2.new(1, -50, 1, -8), Parent = header })
		Components.Label({ Key = "rebirth." .. info[1] .. ".text", TextSize = 16, Fit = true, Wrapped = true, Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 1, -50), Parent = card })
	end

	local ready = false
	local confirm: Frame
	local start = Components.Button({
		Name = "Start",
		Key = "rebirth.button",
		Icon = "🌟",
		TextSize = 28,
		IconSize = 30,
		Color = Theme.Gray,
		Anchor = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.fromOffset(380, 66),
		Radius = 22,
		Parent = content,
		OnClick = function()
			if ready then
				confirm.Visible = true
			end
		end,
	})

	-- second step
	confirm = Create("Frame", {
		Name = "Confirm",
		Position = UDim2.new(0, -18, 0, -14),
		Size = UDim2.new(1, 36, 1, 30),
		BackgroundColor3 = Theme.Paper,
		Active = true,
		Visible = false,
		ZIndex = 10,
		Parent = content,
	}, { Components.Corner(24) })
	Components.Label({ Text = "🚨", Font = "number", TextSize = 64, Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 80), ZIndex = 11, Parent = confirm })
	Components.Label({ Key = "rebirth.confirm", TextSize = 26, Fit = true, Wrapped = true, Position = UDim2.fromOffset(50, 116), Size = UDim2.new(1, -100, 0, 80), ZIndex = 11, Parent = confirm })
	Components.Button({
		Name = "No",
		Key = "rebirth.no",
		TextSize = 21,
		Color = Theme.Green,
		Anchor = Vector2.new(1, 1),
		Position = UDim2.new(0.5, -10, 1, -36),
		Size = UDim2.fromOffset(270, 64),
		ZIndex = 11,
		Parent = confirm,
		OnClick = function()
			confirm.Visible = false
		end,
	})
	Components.Button({
		Name = "Yes",
		Key = "rebirth.yes",
		TextSize = 21,
		Color = Theme.Red,
		Anchor = Vector2.new(0, 1),
		Position = UDim2.new(0.5, 10, 1, -36),
		Size = UDim2.fromOffset(270, 64),
		ZIndex = 11,
		Parent = confirm,
		OnClick = function()
			confirm.Visible = false
			if State.Request("Rebirth", "REBIRTH") and window.OnClose then
				window.OnClose()
			end
		end,
	})

	local function refresh()
		local rebirths = State.Get("Rebirths", 0)
		local cost, species = Rebirth.Requirements(rebirths)
		local coins, found = State.Get("Coins", 0), State.Get("Discovered", 0)
		I18n.Bind(bonus, "rebirth.bonus", { now = Rebirth.Multiplier(rebirths), next = Rebirth.Multiplier(rebirths + 1) })
		bars[1].Set(coins / cost, true)
		bars[1].Label.Text = `💰 {Format.Number(math.min(coins, cost))} / {Format.Number(cost)}`
		bars[2].Set(found / species, true)
		bars[2].Label.Text = `📖 {math.min(found, species)} / {species}`
		ready = coins >= cost and found >= species
		start.SetColor(if ready then Theme.Orange else Theme.Gray)
		I18n.Bind(start.Label, if ready then "rebirth.button" else "rebirth.locked")
	end
	State.Watch({ "Coins", "Discovered", "Rebirths" }, function()
		if window.IsOpen then
			refresh()
		end
	end)
	window.OnOpen = function()
		confirm.Visible = false
		refresh()
	end
	return window
end
