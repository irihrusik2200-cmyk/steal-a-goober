-- Permanent on-screen interface: coins, quests, events, scoreboard, quick actions and navigation.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.Configs.EventConfig)
local Format = require(Shared.Modules.Format)

local scripts = script.Parent.Parent
local Components = require(script.Parent.Components)
local Create = require(script.Parent.Create)
local Effects = require(scripts.Controllers.EffectController)
local I18n = require(scripts.Controllers.I18n)
local Input = require(scripts.Controllers.InputController)
local Responsive = require(script.Parent.Responsive)
local State = require(scripts.Controllers.State)
local Theme = require(script.Parent.Theme)
local World = require(scripts.Controllers.WorldController)

local HUD = {}

local LEFT = Enum.TextXAlignment.Left
local RIGHT = Enum.TextXAlignment.Right

local function list(direction: Enum.FillDirection, padding: number, horizontal: Enum.HorizontalAlignment?): UIListLayout
	return Create("UIListLayout", {
		FillDirection = direction,
		Padding = UDim.new(0, padding),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = horizontal or Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})
end

local function group(gui: Instance, name: string, properties: { [string]: any }, kind: string): Frame
	local frame = Create("Frame", { Name = name, BackgroundTransparency = 1, Parent = gui })
	for key, value in properties do
		frame[key] = value
	end
	Responsive.Attach(frame, kind)
	return frame
end

-- ───────────────────────────── top
local function buildTop(gui: Instance, open: (string) -> ())
	local top = group(gui, "TopBar", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(620, 64),
	}, "HUD")
	list(Enum.FillDirection.Horizontal, 10).Parent = top

	local coins = Components.Card({ Name = "Coins", Size = UDim2.fromOffset(226, 58), Radius = 29, Order = 1, Parent = top })
	Components.Coin(50, { Position = UDim2.fromOffset(4, 4) }).Parent = coins
	local coinLabel = Components.Label({
		Name = "Amount",
		Text = "0",
		Font = "number",
		TextSize = 34,
		Fit = true,
		Align = LEFT,
		Position = UDim2.fromOffset(64, 8),
		Size = UDim2.new(1, -78, 1, -16),
		Parent = coins,
	})
	local income = Components.Card({ Name = "Income", Size = UDim2.fromOffset(142, 46), Radius = 23, Color = Theme.Green, Order = 2, Parent = top })
	local incomeLabel = Components.Label({
		Name = "Amount",
		TextSize = 22,
		Fit = true,
		Color = Theme.White,
		Stroke = 2,
		StrokeColor = Theme.Darker(Theme.Green, 0.65),
		Position = UDim2.fromOffset(10, 5),
		Size = UDim2.new(1, -20, 1, -10),
		Parent = income,
	})
	for index, info in {
		{ "Shop", "🛒", Theme.Pink },
		{ "Collection", "📖", Theme.Purple },
		{ "Upgrades", "🚀", Theme.Blue },
	} do
		Components.Button({
			Name = info[1],
			Icon = info[2],
			IconSize = 28,
			Color = info[3],
			Size = UDim2.fromOffset(54, 56),
			Radius = 16,
			Order = 2 + index,
			Parent = top,
			OnClick = function()
				open(info[1])
			end,
		})
	end

	-- the counter runs up instead of jumping
	local shown = 0
	local text = ""
	RunService.Heartbeat:Connect(function(dt)
		local goal = State.Get("Coins", 0)
		if shown ~= goal then
			shown += (goal - shown) * math.min(1, dt * 9)
			if math.abs(goal - shown) < math.max(0.5, goal * 0.0005) then
				shown = goal
			end
		end
		local new = Format.Number(shown)
		if new ~= text then
			text = new
			coinLabel.Text = new
		end
	end)
	local function refreshIncome()
		I18n.Bind(incomeLabel, "hud.perSecond", { amount = State.Get("Income", 0) })
	end
	State.Watch({ "Income" }, refreshIncome)
end

-- ───────────────────────────── left
local function buildLeft(gui: Instance, open: (string) -> ())
	local left = group(gui, "LeftPanel", { Size = UDim2.fromOffset(256, 330) }, "Side")
	local layout = list(Enum.FillDirection.Vertical, 10, Enum.HorizontalAlignment.Left)
	layout.Parent = left

	-- event
	local event = Components.Card({ Name = "Event", Size = UDim2.fromOffset(256, 78), Order = 1, Parent = left })
	local eventIcon = Components.Label({ Text = "🌈", Font = "number", TextSize = 38, Size = UDim2.fromOffset(58, 58), Position = UDim2.fromOffset(6, 4), Parent = event })
	local eventHead = Components.Label({ TextSize = 14, Fit = true, Color = Theme.Muted, Align = LEFT, Position = UDim2.fromOffset(66, 7), Size = UDim2.new(1, -76, 0, 16), Parent = event })
	local eventName = Components.Label({ TextSize = 19, Fit = true, Align = LEFT, Position = UDim2.fromOffset(66, 23), Size = UDim2.new(1, -132, 0, 26), Parent = event })
	local eventTime = Components.Label({ Font = "number", TextSize = 21, Align = RIGHT, Anchor = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 23), Size = UDim2.fromOffset(58, 26), Parent = event })
	local _, setEvent = Components.Progress({ Size = UDim2.new(1, -78, 0, 11), Position = UDim2.fromOffset(66, 55), Color = Theme.Pink, Parent = event })
	Create("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = event }).Activated:Connect(function()
		open("Events")
	end)
	local world = ReplicatedStorage:WaitForChild("World")
	local function refreshEvent()
		local id = world:GetAttribute("EventId") or ""
		local running = id ~= ""
		local ends = world:GetAttribute(if running then "EventEndsAt" else "NextEventAt") or 0
		id = if running then id else world:GetAttribute("NextEventId") or ""
		local config = EventConfig.Events[id]
		if not config then
			return
		end
		local remaining = math.max(0, ends - State.Now())
		event.BackgroundColor3 = if running then Theme.Lighter(config.Color, 0.5) else Theme.Paper
		eventIcon.Text = config.Icon
		eventHead.Text = I18n.T(if running then "events.now" else "hud.nextEvent")
		eventHead.FontFace = Theme.Fonts[I18n.Language]
		eventName.Text = I18n.T("event." .. id)
		eventName.FontFace = Theme.Fonts[I18n.Language]
		eventTime.Text = Format.Time(remaining)
		setEvent(if running then remaining / config.Duration else 1 - remaining / EventConfig.MaxInterval, true)
	end

	-- somebody is stealing from me
	local alarm = Components.Card({ Name = "Alarm", Size = UDim2.fromOffset(256, 62), Order = 2, Color = Theme.Red, Visible = false, Parent = left })
	Components.Label({ Text = "🚨", Font = "number", TextSize = 32, Size = UDim2.fromOffset(52, 58), Position = UDim2.fromOffset(4, 0), Parent = alarm })
	Components.Label({ Key = "hud.thief", TextSize = 18, Fit = true, Color = Theme.White, Stroke = 2, Align = LEFT, Position = UDim2.fromOffset(56, 8), Size = UDim2.new(1, -66, 0, 22), Parent = alarm })
	local alarmText = Components.Label({ TextSize = 15, Fit = true, Color = Theme.White, Align = LEFT, Position = UDim2.fromOffset(56, 31), Size = UDim2.new(1, -66, 0, 20), Parent = alarm })
	local thefts = 0
	Effects.OnTheft = function(active, creature, name)
		thefts = math.max(0, thefts + (if active then 1 else -1))
		alarm.Visible = thefts > 0
		if active and creature then
			alarmText.Text = `{name}: {I18n.Creature(creature)}`
			alarmText.FontFace = Theme.Fonts[I18n.Language]
		end
	end

	-- quest
	local quest = Components.Card({ Name = "Quest", Size = UDim2.fromOffset(256, 98), Order = 3, Parent = left })
	Components.Label({ Text = "📜", Font = "number", TextSize = 19, Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(12, 7), Parent = quest })
	Components.Label({ Key = "hud.quest", TextSize = 15, Color = Theme.Muted, Align = LEFT, Position = UDim2.fromOffset(40, 8), Size = UDim2.fromOffset(110, 22), Parent = quest })
	local reward = Components.Label({ Font = "number", TextSize = 18, Color = Color3.fromRGB(214, 130, 0), Align = RIGHT, Anchor = Vector2.new(1, 0), Position = UDim2.new(1, -13, 0, 8), Size = UDim2.fromOffset(110, 22), Parent = quest })
	local questText = Components.Label({ TextSize = 17, Fit = true, Wrapped = true, Align = LEFT, Position = UDim2.fromOffset(13, 31), Size = UDim2.new(1, -26, 0, 38), Parent = quest })
	local _, setQuest = Components.Progress({ Size = UDim2.new(1, -84, 0, 13), Position = UDim2.fromOffset(13, 75), Color = Theme.Yellow, Parent = quest })
	local questCount = Components.Label({ Font = "number", TextSize = 16, Align = RIGHT, Anchor = Vector2.new(1, 0), Position = UDim2.new(1, -13, 0, 70), Size = UDim2.fromOffset(56, 22), Parent = quest })
	State.Watch({ "QuestIndex", "QuestId", "QuestProgress", "QuestGoal", "QuestReward" }, function()
		local id = State.Get("QuestId")
		if id then
			local progress, goal = State.Get("QuestProgress", 0), State.Get("QuestGoal", 1)
			I18n.Bind(questText, "quest." .. id, { goal = goal })
			reward.Text = "💰 +" .. Format.Number(State.Get("QuestReward", 0))
			questCount.Text = `{progress}/{goal}`
			setQuest(progress / goal)
		end
	end)

	-- tips
	local tip = Components.Card({ Name = "Tip", Size = UDim2.fromOffset(256, 48), Order = 4, Color = Theme.Lilac, Radius = 16, Stroke = 2.5, Parent = left })
	Components.Label({ Text = "💡", Font = "number", TextSize = 20, Size = UDim2.fromOffset(34, 46), Position = UDim2.fromOffset(4, 0), Parent = tip })
	local tipText = Components.Label({ TextSize = 14, Fit = true, Wrapped = true, Align = LEFT, Position = UDim2.fromOffset(38, 5), Size = UDim2.new(1, -48, 1, -10), Parent = tip })
	task.spawn(function()
		local index = 0
		while true do
			index = index % 6 + 1
			I18n.Bind(tipText, "tip." .. index)
			task.wait(14)
		end
	end)

	Responsive.OnChange(function()
		if Responsive.Compact then
			left.AnchorPoint = Vector2.zero
			left.Position = UDim2.fromOffset(10, 58)
			layout.VerticalAlignment = Enum.VerticalAlignment.Top
			tip.Visible = false
		else
			-- below the chat window, above the thumbstick
			left.AnchorPoint = Vector2.new(0, 0.5)
			left.Position = UDim2.new(0, 14, 0.58, 0)
			layout.VerticalAlignment = Enum.VerticalAlignment.Center
			tip.Visible = not Responsive.Touch
		end
	end)
	return refreshEvent
end

-- ───────────────────────────── right
local function buildRight(gui: Instance)
	local right = group(gui, "RightPanel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 74),
		Size = UDim2.fromOffset(240, 420),
	}, "Side")
	local layout = list(Enum.FillDirection.Vertical, 10, Enum.HorizontalAlignment.Right)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Parent = right

	local board = Components.Card({ Name = "Leaderboard", Size = UDim2.fromOffset(240, 74), Order = 1, Parent = right })
	Components.Label({ Text = "🏆", Font = "number", TextSize = 20, Size = UDim2.fromOffset(28, 30), Position = UDim2.fromOffset(10, 4), Parent = board })
	Components.Label({ Key = "hud.top", TextSize = 17, Fit = true, Align = LEFT, Position = UDim2.fromOffset(42, 6), Size = UDim2.new(1, -54, 0, 26), Parent = board })
	local rows = {}
	for index = 1, 8 do
		local row = Create("Frame", {
			Name = "Row" .. index,
			Position = UDim2.fromOffset(9, 36 + (index - 1) * 27),
			Size = UDim2.new(1, -18, 0, 24),
			BackgroundColor3 = if index % 2 == 1 then Theme.Lilac else Theme.Paper,
			Visible = false,
			Parent = board,
		}, { Components.Corner(8) })
		rows[index] = {
			Frame = row,
			Name = Components.Label({ Font = "number", TextSize = 15, Align = LEFT, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -92, 1, 0), Parent = row }),
			Value = Components.Label({ Font = "number", TextSize = 15, Color = Color3.fromRGB(206, 122, 0), Align = RIGHT, Anchor = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.fromOffset(80, 24), Parent = row }),
		}
	end
	local function refreshBoard()
		local ranking = World.Ranking("Coins")
		local count = math.min(#ranking, #rows)
		board.Size = UDim2.fromOffset(240, 42 + math.max(1, count) * 27)
		for index, row in rows do
			local entry = ranking[index]
			row.Frame.Visible = entry ~= nil
			if entry then
				row.Name.Text = `{index}. {entry.Name}`
				row.Value.Text = Format.Number(entry.Value)
			end
		end
	end

	-- own base
	local base = Components.Card({ Name = "Base", Size = UDim2.fromOffset(240, 92), Order = 2, Parent = right })
	Components.Label({ Text = "🏠", Font = "number", TextSize = 20, Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(10, 5), Parent = base })
	Components.Label({ Key = "hud.myBase", TextSize = 16, Fit = true, Align = LEFT, Position = UDim2.fromOffset(42, 6), Size = UDim2.fromOffset(110, 24), Parent = base })
	local level = Components.Label({ TextSize = 15, Fit = true, Color = Theme.Muted, Align = RIGHT, Anchor = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6), Size = UDim2.fromOffset(80, 24), Parent = base })
	local goobers = Components.Label({ TextSize = 16, Fit = true, Align = LEFT, Position = UDim2.fromOffset(13, 32), Size = UDim2.new(1, -26, 0, 22), Parent = base })
	local shieldBar, setShield = Components.Progress({ Size = UDim2.new(1, -26, 0, 22), Position = UDim2.fromOffset(13, 59), Color = Theme.Blue, Parent = base })
	local shieldText = Components.Label({ TextSize = 14, Fit = true, Color = Theme.White, Stroke = 2, ZIndex = 3, Position = UDim2.fromOffset(6, 1), Size = UDim2.new(1, -12, 1, -2), Parent = shieldBar })
	State.Watch({ "Goobers", "Capacity", "UpgradeBase" }, function()
		I18n.Bind(goobers, "hud.goobers", { count = State.Get("Goobers", 0), max = State.Get("Capacity", 6) })
		I18n.Bind(level, "upgrades.level", { level = State.Get("UpgradeBase", 1) })
	end)

	-- quick actions
	local quick = group(gui, "QuickActions", {}, "Side")
	local quickLayout = list(Enum.FillDirection.Horizontal, 9)
	quickLayout.Parent = quick
	local lock = Components.Button({ Name = "Lock", Icon = "🔒", IconSize = 30, Key = "quick.lock", TextSize = 16, Layout = "column", Color = Theme.Blue, Size = UDim2.fromOffset(74, 78), Radius = 20, Order = 1, Parent = quick, OnClick = Input.Lock })
	Components.Button({ Name = "Home", Icon = "🏠", IconSize = 30, Key = "quick.home", TextSize = 16, Layout = "column", Color = Theme.Green, Size = UDim2.fromOffset(74, 78), Radius = 20, Order = 2, Parent = quick, OnClick = Input.Home })
	Components.Button({ Name = "Bonk", Icon = "🔨", IconSize = 30, Key = "quick.bonk", TextSize = 16, Layout = "column", Color = Theme.Red, Size = UDim2.fromOffset(74, 78), Radius = 20, Order = 3, Parent = quick, OnClick = Input.Bonk })

	local function refreshShield()
		local model = State.BaseModel()
		if not model then
			return
		end
		local now = State.Now()
		local active = (model:GetAttribute("LockUntil") or 0) - now
		local cooldown = (model:GetAttribute("CooldownUntil") or 0) - now
		local font = Theme.Fonts[I18n.Language]
		if active > 0 then
			local newbie = model:GetAttribute("LockKind") == "Newbie"
			shieldText.Text = I18n.T(if newbie then "hud.shieldNewbie" else "hud.shieldOn", { time = active })
			setShield(active / (if newbie then 150 else 70), true)
			lock.Label.Text = Format.Time(active)
			lock.SetColor(Theme.Green)
		elseif cooldown > 0 then
			shieldText.Text = I18n.T("hud.shieldCooldown", { time = cooldown })
			setShield(1 - cooldown / 60, true)
			lock.Label.Text = Format.Time(cooldown)
			lock.SetColor(Theme.Gray)
		else
			shieldText.Text = I18n.T("hud.shieldReady")
			setShield(1, true)
			lock.Label.Text = I18n.T("quick.lock")
			lock.SetColor(Theme.Blue)
		end
		shieldText.FontFace = font
		lock.Label.FontFace = font
	end

	Responsive.OnChange(function()
		right.Visible = not Responsive.Compact
		if Responsive.Compact then
			-- phones: a column between the top edge and the jump button
			quickLayout.FillDirection = Enum.FillDirection.Vertical
			quick.AnchorPoint = Vector2.new(1, 0)
			quick.Position = UDim2.new(1, -12, 0, 58)
			quick.Size = UDim2.fromOffset(78, 260)
			quick.ScreenScale.Scale = math.clamp(Responsive.Height / 460, 0.66, 1)
		else
			quickLayout.FillDirection = Enum.FillDirection.Horizontal
			quick.AnchorPoint = Vector2.new(1, 1)
			quick.Position = UDim2.new(1, -14, 1, if Responsive.Touch then -260 else -18)
			quick.Size = UDim2.fromOffset(240, 82)
		end
	end)
	return refreshBoard, refreshShield
end

-- ───────────────────────────── bottom
local function buildBottom(gui: Instance, open: (string) -> ())
	local bottom = group(gui, "BottomNav", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(470, 86),
	}, "HUD")
	list(Enum.FillDirection.Horizontal, 12).Parent = bottom
	Responsive.OnChange(function()
		-- phones: a little to the right, away from the thumbstick
		bottom.Position = UDim2.new(if Responsive.Compact then 0.53 else 0.5, 0, 1, -12)
	end)
	for index, info in {
		{ "Collection", "📖", "nav.collection", Theme.Purple },
		{ "Upgrades", "🚀", "nav.upgrades", Theme.Blue },
		{ "Shop", "🛒", "nav.shop", Theme.Pink },
		{ "Settings", "🔧", "nav.settings", Theme.Orange },
	} do
		Components.Button({
			Name = info[1],
			Icon = info[2],
			IconSize = 34,
			Key = info[3],
			TextSize = 16,
			Layout = "column",
			Color = info[4],
			Size = UDim2.fromOffset(106, 84),
			Radius = 22,
			Order = index,
			Parent = bottom,
			OnClick = function()
				open(info[1])
			end,
		})
	end
end

function HUD.Start(gui: ScreenGui, open: (string) -> ())
	buildTop(gui, open)
	local refreshEvent = buildLeft(gui, open)
	local refreshBoard, refreshShield = buildRight(gui)
	buildBottom(gui, open)

	if State.Get("Temporary") then
		Components.Label({
			Name = "TestMode",
			Key = "hud.temporary",
			TextSize = 13,
			Color = Theme.White,
			Stroke = 2,
			Anchor = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -6),
			Size = UDim2.fromOffset(340, 20),
			Align = LEFT,
			Parent = gui,
		})
	end

	task.spawn(function()
		local tick = 0
		while true do
			refreshEvent()
			refreshShield()
			if tick % 4 == 0 then
				refreshBoard()
			end
			tick += 1
			task.wait(0.25)
		end
	end)
end

return HUD
