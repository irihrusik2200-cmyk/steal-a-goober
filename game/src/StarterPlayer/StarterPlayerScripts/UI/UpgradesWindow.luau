-- Four base upgrade tracks and the way to the rebirth window.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Modules.Format)
local GameConfig = require(Shared.Configs.GameConfig)
local UpgradeConfig = require(Shared.Configs.UpgradeConfig)

local scripts = script.Parent.Parent
local Components = require(script.Parent.Components)
local Create = require(script.Parent.Create)
local I18n = require(scripts.Controllers.I18n)
local State = require(scripts.Controllers.State)
local Theme = require(script.Parent.Theme)

local function describe(track: string, level: number): string
	local a, b = 0, 0
	if track == "Base" then
		a = UpgradeConfig.Capacity(level)
	elseif track == "Income" then
		a = math.floor((UpgradeConfig.IncomeMultiplier(level) - 1) * 100 + 0.5)
	elseif track == "Shield" then
		local extra, less = UpgradeConfig.ShieldBonus(level)
		a, b = GameConfig.Lock.Duration + extra, GameConfig.Lock.Cooldown - less
	else
		a = UpgradeConfig.SpeedBonus(level)
	end
	return I18n.T("track." .. track .. ".value", { a = a, b = b })
end

return function(gui: Instance, open: (string) -> ()): any
	local window = Components.Window(gui, { Name = "Upgrades", Key = "upgrades.title", Icon = "🚀", Color = Theme.Blue })
	Create("UIListLayout", {
		Padding = UDim.new(0, 9),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = window.Content,
	})

	local rows = {}
	for index, track in UpgradeConfig.Order do
		local config = UpgradeConfig.Tracks[track]
		local card = Components.Card({ Name = track, Size = UDim2.new(1, 0, 0, 74), Order = index, Color = Theme.White, Parent = window.Content })
		Components.Gradient(Theme.Lighter(config.Color, 0.86), Theme.Lighter(config.Color, 0.6), 0).Parent = card
		Create("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0),
			Size = UDim2.fromOffset(54, 54),
			BackgroundColor3 = config.Color,
			Parent = card,
		}, {
			Components.Round(),
			Components.Stroke(3),
			Components.Label({ Text = config.Icon, Font = "number", TextSize = 30 }),
		})
		Components.Label({ Key = "track." .. track, TextSize = 22, Fit = true, Align = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(76, 8), Size = UDim2.fromOffset(180, 26), Parent = card })
		Components.Label({ Key = "track." .. track .. ".about", TextSize = 13, Fit = true, Wrapped = true, Color = Theme.Muted, Align = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(76, 34), Size = UDim2.fromOffset(212, 32), Parent = card })
		-- level pips
		local pips = {}
		local total = config.Max - config.Min
		local width = 230 / total - 4
		for pip = 1, total do
			pips[pip] = Create("Frame", {
				Position = UDim2.fromOffset(300 + (pip - 1) * (width + 4), 14),
				Size = UDim2.fromOffset(width, 14),
				BackgroundColor3 = Theme.Mist,
				Parent = card,
			}, { Components.Round(), Components.Stroke(2) })
		end
		local value = Components.Label({ TextSize = 16, Fit = true, Align = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(300, 36), Size = UDim2.fromOffset(268, 28), Parent = card })
		local button = Components.Button({
			Name = "Buy",
			Text = "...",
			Font = "number",
			TextSize = 22,
			Color = Theme.Green,
			Anchor = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(150, 52),
			Radius = 16,
			Parent = card,
			OnClick = function()
				State.Request("BuyUpgrade", track)
			end,
		})
		rows[track] = { Pips = pips, Value = value, Button = button, Config = config }
	end

	local rebirth = Components.Button({
		Name = "Rebirth",
		Icon = "🌟",
		Key = "rebirth.open",
		TextSize = 21,
		Color = Theme.Orange,
		Size = UDim2.new(1, 0, 0, 52),
		Radius = 18,
		Order = 10,
		Parent = window.Content,
		OnClick = function()
			open("Rebirth")
		end,
	})
	rebirth.Button.LayoutOrder = 10

	local function refresh()
		local coins = State.Get("Coins", 0)
		for track, row in rows do
			local level = State.Get("Upgrade" .. track, row.Config.Min)
			for index, pip in row.Pips do
				pip.BackgroundColor3 = if index <= level - row.Config.Min then row.Config.Color else Theme.Mist
			end
			local cost = UpgradeConfig.NextCost(track, level)
			row.Value.FontFace = Theme.Fonts[I18n.Language]
			if cost then
				row.Value.Text = describe(track, level) .. "  ➜  " .. describe(track, level + 1)
				row.Button.Label.Text = "💰 " .. Format.Number(cost)
				row.Button.SetColor(if coins >= cost then Theme.Green else Theme.Gray)
			else
				row.Value.Text = describe(track, level)
				row.Button.Label.Text = I18n.T("upgrades.max")
				row.Button.SetColor(Theme.Yellow)
			end
		end
	end
	State.Watch({ "Coins", "UpgradeBase", "UpgradeIncome", "UpgradeShield", "UpgradeDecor" }, function()
		if window.IsOpen then
			refresh()
		end
	end)
	I18n.OnChange(refresh)
	window.OnOpen = refresh
	return window
end
