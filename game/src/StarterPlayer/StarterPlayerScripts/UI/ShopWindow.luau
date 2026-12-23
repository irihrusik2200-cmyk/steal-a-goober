-- Boosts and surprise boxes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Modules.Format)
local ShopConfig = require(Shared.Configs.ShopConfig)

local scripts = script.Parent.Parent
local Components = require(script.Parent.Components)
local Create = require(script.Parent.Create)
local I18n = require(scripts.Controllers.I18n)
local Sounds = require(scripts.Controllers.SoundController)
local State = require(scripts.Controllers.State)
local Theme = require(script.Parent.Theme)

return function(gui: Instance): any
	local window = Components.Window(gui, { Name = "Shop", Key = "shop.title", Icon = "🛒", Color = Theme.Pink })
	Create("UIGridLayout", {
		CellSize = UDim2.fromOffset(240, 186),
		CellPadding = UDim2.fromOffset(12, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = window.Content,
	})

	local cards = {}
	for index, id in ShopConfig.Order do
		local item = ShopConfig.Items[id]
		local card = Components.Card({ Name = id, Size = UDim2.new(), Order = index, Color = Theme.White, Parent = window.Content })
		Components.Gradient(Theme.Lighter(item.Color, 0.86), Theme.Lighter(item.Color, 0.5)).Parent = card
		Create("Frame", {
			Position = UDim2.fromOffset(12, 12),
			Size = UDim2.fromOffset(62, 62),
			BackgroundColor3 = item.Color,
			Parent = card,
		}, {
			Components.Round(),
			Components.Stroke(3),
			Components.Label({ Text = item.Icon, Font = "number", TextSize = 36 }),
		})
		Components.Label({ Key = "item." .. id, TextSize = 20, Fit = true, Wrapped = true, Align = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(84, 14), Size = UDim2.new(1, -94, 0, 56), Parent = card })
		Components.Label({ Key = "item." .. id .. ".about", TextSize = 14, Fit = true, Wrapped = true, Color = Theme.Muted, Position = UDim2.fromOffset(12, 80), Size = UDim2.new(1, -24, 0, 42), Parent = card })
		local button = Components.Button({
			Name = "Buy",
			Text = "...",
			Font = "number",
			TextSize = 22,
			Color = Theme.Green,
			Size = UDim2.new(1, -24, 0, 48),
			Position = UDim2.new(0, 12, 1, -58),
			Radius = 15,
			Parent = card,
			OnClick = function()
				if State.Request("BuyBoost", id) then
					Sounds.Play("Buy")
				end
			end,
		})
		cards[id] = button
	end

	local function refresh()
		local now = State.Now()
		local income = State.Get("Income", 0)
		if State.Get("BoostCoinFrenzy", 0) > now then
			income /= ShopConfig.Items.CoinFrenzy.IncomeMultiplier
		end
		local coins = State.Get("Coins", 0)
		for id, button in cards do
			local active = State.Get("Boost" .. id, 0) - now
			local ready = State.Get("Ready" .. id, 0) - now
			local price = ShopConfig.Price(id, income)
			if active > 0 and id ~= "SpeedSoda" then
				button.Label.Text = I18n.T("shop.active", { time = active })
				button.Label.FontFace = Theme.Fonts[I18n.Language]
				button.SetColor(Theme.Blue)
			elseif ready > 0 then
				button.Label.Text = I18n.T("shop.wait", { time = ready })
				button.Label.FontFace = Theme.Fonts[I18n.Language]
				button.SetColor(Theme.Gray)
			else
				button.Label.Text = "💰 " .. Format.Number(price)
				button.Label.FontFace = Theme.NumberFont
				button.SetColor(if coins >= price then Theme.Green else Theme.Gray)
			end
		end
	end
	window.OnOpen = refresh
	task.spawn(function()
		while true do
			task.wait(0.4)
			if window.IsOpen then
				refresh()
			end
		end
	end)
	return window
end
