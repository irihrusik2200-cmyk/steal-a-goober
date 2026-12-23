-- Toasts, big banners and the "new Goober" card.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureData = require(Shared.CreatureData)
local RarityConfig = require(Shared.Configs.RarityConfig)

local scripts = script.Parent.Parent
local Components = require(script.Parent.Components)
local Create = require(script.Parent.Create)
local Effects = require(scripts.Controllers.EffectController)
local I18n = require(scripts.Controllers.I18n)
local Responsive = require(script.Parent.Responsive)
local Sounds = require(scripts.Controllers.SoundController)
local State = require(scripts.Controllers.State)
local Theme = require(script.Parent.Theme)

local Notifications = {}

local POP = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local OUT = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local toastList: Frame
local bannerHolder: Frame
local cardHolder: Frame
local order = 0
local active: { any } = {}

-- ───────────────────────────── toasts
function Notifications.Toast(text: string, kind: string?, duration: number?)
	if text == "" then
		return
	end
	-- the same message again only refreshes the existing toast
	for _, toast in active do
		if toast.Text == text then
			toast.Until = os.clock() + (duration or 2.6)
			toast.Scale.Scale = 0.92
			Components.Tween(toast.Scale, POP, { Scale = 1 })
			return
		end
	end
	local style = Theme.Kinds[kind or "info"] or Theme.Kinds.info
	order += 1
	local frame = Create("Frame", {
		Name = "Toast",
		Size = UDim2.fromOffset(0, 46),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.White,
		LayoutOrder = order,
	}, {
		Components.Round(),
		Components.Stroke(3),
		Components.Gradient(Theme.Lighter(style.Color, 0.22), style.Color),
		Create("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 20) }),
		Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Components.Label({ Text = style.Icon, Font = "number", TextSize = 24, Size = UDim2.fromOffset(28, 40), Order = 1, Parent = frame })
	local label = Components.Label({
		Text = text,
		TextSize = 20,
		Color = Theme.White,
		Stroke = 2,
		StrokeColor = Theme.Darker(style.Color, 0.65),
		Size = UDim2.fromOffset(0, 40),
		Order = 2,
		Parent = frame,
	})
	label.TextTruncate = Enum.TextTruncate.None
	label.AutomaticSize = Enum.AutomaticSize.X
	local scale = Create("UIScale", { Scale = 0.4, Parent = frame })
	frame.Parent = toastList
	Components.Tween(scale, POP, { Scale = 1 })

	local toast = { Text = text, Frame = frame, Scale = scale, Until = os.clock() + (duration or 2.6) }
	table.insert(active, toast)
	if #active > 3 then
		active[1].Until = 0
	end
	task.spawn(function()
		while os.clock() < toast.Until do
			task.wait(0.1)
		end
		local index = table.find(active, toast)
		if index then
			table.remove(active, index)
		end
		Components.Tween(scale, OUT, { Scale = 0 })
		task.wait(0.2)
		frame:Destroy()
	end)
end

function Notifications.Error(code: string)
	Notifications.Toast(I18n.T("err." .. code), "warning", 2)
	Sounds.Play("Error")
end

-- ───────────────────────────── banners
local bannerQueue: { any } = {}
local bannerBusy = false

local function playBanner(entry: any)
	local text = I18n.T(entry.Key, entry.Params)
	local frame = Create("Frame", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(640, 84),
		BackgroundColor3 = Theme.White,
		Rotation = -2,
	}, {
		Components.Corner(28),
		Components.Stroke(5),
		Components.Gradient(Theme.Lighter(entry.Color, 0.35), entry.Color),
	})
	for _, side in { 0, 1 } do
		Components.Label({
			Text = entry.Icon,
			Font = "number",
			TextSize = 50,
			Anchor = Vector2.new(side, 0.5),
			Position = UDim2.new(side, if side == 0 then 14 else -14, 0.5, 0),
			Size = UDim2.fromOffset(64, 70),
			ZIndex = 3,
			Parent = frame,
		})
	end
	Components.Label({
		Text = text,
		TextSize = 44,
		Fit = true,
		Color = Theme.White,
		Stroke = 4,
		StrokeColor = Theme.Darker(entry.Color, 0.7),
		Anchor = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -170, 0, 60),
		ZIndex = 3,
		Parent = frame,
	})
	local scale = Create("UIScale", { Scale = 0.2, Parent = frame })
	frame.Parent = bannerHolder
	Components.Tween(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
	Components.Tween(frame, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true), { Rotation = 2 })
	task.wait(2.5)
	Components.Tween(scale, OUT, { Scale = 0 })
	task.wait(0.22)
	frame:Destroy()
end

function Notifications.Banner(key: string, params: any, color: Color3, icon: string)
	table.insert(bannerQueue, { Key = key, Params = params, Color = color, Icon = icon })
	if bannerBusy then
		return
	end
	bannerBusy = true
	task.spawn(function()
		while #bannerQueue > 0 do
			playBanner(table.remove(bannerQueue, 1))
		end
		bannerBusy = false
	end)
end

-- ───────────────────────────── discovery card
local cardQueue: { any } = {}
local cardBusy = false

local function playCard(entry: any)
	local creature = CreatureData.Get(entry.Id)
	if not creature then
		return
	end
	local rarity = RarityConfig.Rarities[creature.Rarity]
	local card = Create("Frame", {
		Name = "Discovery",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(290, 270),
		BackgroundColor3 = Theme.White,
		ClipsDescendants = true,
	}, {
		Components.Corner(28),
		Components.Stroke(5),
		Components.Gradient(Theme.Lighter(rarity.Color, 0.55), rarity.Color),
	})
	local rays = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 420),
		BackgroundTransparency = 1,
		Parent = card,
	})
	for index = 0, 7 do
		Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(22, 430),
			Rotation = index * 22.5,
			BackgroundColor3 = Theme.White,
			BackgroundTransparency = 0.72,
			BorderSizePixel = 0,
			Parent = rays,
		})
	end
	Components.Label({
		Key = "banner.newGoober",
		TextSize = 30,
		Fit = true,
		Color = Theme.Yellow,
		Stroke = 3.5,
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(1, -24, 0, 38),
		ZIndex = 4,
		Parent = card,
	})
	local portrait = Components.Portrait(entry.Id, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.fromOffset(180, 142),
		ZIndex = 3,
	})
	if portrait then
		portrait.Parent = card
	end
	Components.Label({
		Text = I18n.Creature(entry.Id),
		TextSize = 26,
		Fit = true,
		Color = Theme.White,
		Stroke = 3,
		StrokeColor = rarity.Dark,
		Position = UDim2.fromOffset(12, 186),
		Size = UDim2.new(1, -24, 0, 32),
		ZIndex = 4,
		Parent = card,
	})
	Components.Label({
		Text = rarity.Name[I18n.Language] .. "  •  " .. I18n.T("banner.found", { count = entry.Count, max = entry.Max }),
		TextSize = 15,
		Fit = true,
		Color = Theme.Ink,
		Position = UDim2.fromOffset(12, 224),
		Size = UDim2.new(1, -24, 0, 26),
		ZIndex = 4,
		Parent = card,
	})
	local scale = Create("UIScale", { Scale = 0.1, Parent = card })
	card.Parent = cardHolder
	Components.Tween(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
	Sounds.Play("Discover")
	local spin = RunService.Heartbeat:Connect(function(dt)
		rays.Rotation += dt * 28
	end)
	task.wait(2.4)
	Components.Tween(scale, OUT, { Scale = 0 })
	task.wait(0.22)
	spin:Disconnect()
	card:Destroy()
end

function Notifications.Discovered(id: string, count: number, max: number)
	table.insert(cardQueue, { Id = id, Count = count, Max = max })
	if cardBusy then
		return
	end
	cardBusy = true
	task.spawn(function()
		while #cardQueue > 0 do
			playCard(table.remove(cardQueue, 1))
		end
		cardBusy = false
	end)
end

function Notifications.Start(gui: ScreenGui)
	toastList = Create("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 84),
		Size = UDim2.fromOffset(700, 200),
		BackgroundTransparency = 1,
		ZIndex = 30,
		Parent = gui,
	}, {
		Create("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Responsive.Attach(toastList, "HUD")
	bannerHolder = Create("Frame", {
		Name = "Banners",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromOffset(640, 90),
		BackgroundTransparency = 1,
		ZIndex = 31,
		Parent = gui,
	})
	Responsive.Attach(bannerHolder, "HUD")
	cardHolder = Create("Frame", {
		Name = "Cards",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(290, 270),
		BackgroundTransparency = 1,
		ZIndex = 29,
		Parent = gui,
	})
	Responsive.Attach(cardHolder, "HUD")
	Responsive.OnChange(function()
		toastList.Position = UDim2.new(0.5, 0, 0, if Responsive.Compact then 54 else 88)
	end)

	State.ShowError = Notifications.Error
	Effects.Banner = Notifications.Banner

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remotes.Notify.OnClientEvent:Connect(function(key, kind, params)
		if key == "stealFailed" then
			Notifications.Toast(I18n.T("fail." .. tostring(params.reason)), "warning")
			return
		end
		Notifications.Toast(I18n.T("msg." .. key, params), kind, if kind == "danger" then 4 else nil)
		if kind == "quest" then
			Sounds.Play("Quest")
		elseif key == "sold" then
			Sounds.Play("Sell")
		end
	end)
	remotes.Discover.OnClientEvent:Connect(Notifications.Discovered)
end

return Notifications
