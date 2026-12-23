-- Album of all Goobers with 3D portraits; unknown ones are silhouettes.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureData = require(Shared.CreatureData)
local Format = require(Shared.Modules.Format)
local RarityConfig = require(Shared.Configs.RarityConfig)

local scripts = script.Parent.Parent
local Components = require(script.Parent.Components)
local Create = require(script.Parent.Create)
local I18n = require(scripts.Controllers.I18n)
local Sounds = require(scripts.Controllers.SoundController)
local State = require(scripts.Controllers.State)
local Theme = require(script.Parent.Theme)

return function(gui: Instance): any
	local window = Components.Window(gui, { Name = "Collection", Key = "collection.title", Icon = "📖", Color = Theme.Purple })
	local content = window.Content

	-- progress
	local bar, setProgress = Components.Progress({ Size = UDim2.new(1, -236, 0, 26), Color = Theme.Green, Parent = content })
	local progressText = Components.Label({ TextSize = 16, Fit = true, Color = Theme.White, Stroke = 2, ZIndex = 3, Size = UDim2.fromScale(1, 1), Parent = bar })

	local scroller = Components.Scroller(content, {
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, -228, 1, -36),
	})
	Components.Padding(4, 4).Parent = scroller
	Create("UIGridLayout", {
		CellSize = UDim2.fromOffset(118, 136),
		CellPadding = UDim2.fromOffset(9, 9),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = scroller,
	})

	-- details
	local detail = Components.Card({ Name = "Detail", Anchor = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 214, 1, 0), Color = Theme.Lilac, Parent = content })
	local stage = Create("Frame", { Name = "Stage", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 0, 150), Parent = detail })
	local title = Components.Label({ TextSize = 23, Fit = true, Position = UDim2.fromOffset(10, 158), Size = UDim2.new(1, -20, 0, 28), Parent = detail })
	local badge = Components.Card({ Radius = 11, Stroke = 2, Anchor = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 189), Size = UDim2.fromOffset(136, 23), Parent = detail })
	local badgeText = Components.Label({ TextSize = 13, Fit = true, Color = Theme.White, Stroke = 1.5, Size = UDim2.new(1, -8, 1, 0), Position = UDim2.fromOffset(4, 0), Parent = badge })
	local about = Components.Label({ TextSize = 14, Fit = true, Wrapped = true, Color = Theme.Muted, Position = UDim2.fromOffset(10, 217), Size = UDim2.new(1, -20, 0, 50), Parent = detail })
	local stats = {}
	for index, key in { "collection.income", "collection.price", "collection.owned" } do
		local row = Create("Frame", { BackgroundColor3 = Theme.Paper, Position = UDim2.new(0, 10, 0, 272 + (index - 1) * 36), Size = UDim2.new(1, -20, 0, 31), Parent = detail }, { Components.Corner(10) })
		Components.Label({ Key = key, TextSize = 14, Fit = true, Color = Theme.Muted, Align = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.5, -10, 1, 0), Parent = row })
		stats[index] = Components.Label({ TextSize = 17, Fit = true, Align = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.45, 0), Size = UDim2.new(0.55, -10, 1, 0), Parent = row })
	end

	local collection: { [string]: any } = {}
	local cards: { [string]: any } = {}
	local selected = CreatureData.List[1].Id
	local turn = nil
	local stagePortrait = nil

	local function showDetail(id: string)
		selected = id
		local entry = CreatureData.Get(id)
		local rarity = RarityConfig.Rarities[entry.Rarity]
		local found = collection[id]
		if stagePortrait then
			stagePortrait:Destroy()
		end
		stagePortrait, turn = Components.Portrait(id, { Size = UDim2.fromScale(1, 1) }, found == nil)
		if stagePortrait then
			stagePortrait.Parent = stage
		end
		local font = Theme.Fonts[I18n.Language]
		title.Text = if found then I18n.Creature(id) else I18n.T("collection.unknown")
		title.FontFace = font
		badge.BackgroundColor3 = rarity.Color
		badgeText.Text = rarity.Name[I18n.Language]
		badgeText.FontFace = font
		about.Text = if found then entry.About[I18n.Language] or entry.About.en else I18n.T("collection.hint")
		about.FontFace = font
		stats[1].Text = if found then I18n.T("hud.perSecond", { amount = entry.Income }) else "?"
		stats[2].Text = if found then "💰 " .. Format.Number(entry.Price) else "?"
		stats[3].Text = if found
			then I18n.T("collection.times", { count = found.Count }) .. (if found.Golden then " 🌟" else "") .. (if found.Rainbow then " 🌈" else "")
			else "0"
		for other, card in cards do
			card.Stroke.Color = if other == id then Theme.Pink else Theme.Ink
			card.Stroke.Thickness = if other == id then 5 else 3
		end
	end

	local function refreshCard(id: string)
		local card = cards[id]
		local entry = CreatureData.Get(id)
		local rarity = RarityConfig.Rarities[entry.Rarity]
		local found = collection[id] ~= nil
		if card.Found ~= found then
			card.Found = found
			if card.Portrait then
				card.Portrait:Destroy()
			end
			card.Portrait = (Components.Portrait(id, { Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 0, 84), ZIndex = 2 }, not found))
			if card.Portrait then
				card.Portrait.Parent = card.Button
			end
		end
		card.Question.Visible = not found
		card.Name.Text = if found then I18n.Creature(id) else I18n.T("collection.unknown")
		card.Name.FontFace = Theme.Fonts[I18n.Language]
		card.Income.Text = if found then I18n.T("hud.perSecond", { amount = entry.Income }) else "?"
		card.Gradient.Color = if found
			then ColorSequence.new(Theme.Lighter(rarity.Color, 0.72), Theme.Lighter(rarity.Color, 0.22))
			else ColorSequence.new(Color3.fromRGB(216, 206, 240), Color3.fromRGB(176, 162, 214))
	end

	local function refresh()
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, State.Get("Collection", "{}"))
		collection = if ok and type(decoded) == "table" then decoded else {}
		local count = 0
		for _ in collection do
			count += 1
		end
		setProgress(count / CreatureData.Count)
		I18n.Bind(progressText, "collection.progress", {
			count = count,
			max = CreatureData.Count,
			percent = math.floor(count / CreatureData.Count * 100 + 0.5),
		})
		if window.IsOpen then
			for id in cards do
				refreshCard(id)
			end
			showDetail(selected)
		end
	end

	local function build()
		for index, entry in CreatureData.List do
			local rarity = RarityConfig.Rarities[entry.Rarity]
			local stroke = Components.Stroke(3)
			local gradient = Components.Gradient(Theme.White, Theme.White)
			local button = Create("TextButton", {
				Name = entry.Id,
				Text = "",
				AutoButtonColor = false,
				BackgroundColor3 = Theme.White,
				LayoutOrder = index,
			}, { Components.Corner(16), stroke, gradient })
			Create("Frame", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -5),
				Size = UDim2.new(1, -10, 0, 42),
				BackgroundColor3 = Theme.Paper,
				BackgroundTransparency = 0.12,
				ZIndex = 3,
				Parent = button,
			}, { Components.Corner(11) })
			Create("Frame", {
				Position = UDim2.fromOffset(8, 8),
				Size = UDim2.fromOffset(16, 16),
				BackgroundColor3 = rarity.Color,
				ZIndex = 4,
				Parent = button,
			}, { Components.Round(), Components.Stroke(2) })
			cards[entry.Id] = {
				Button = button,
				Stroke = stroke,
				Gradient = gradient,
				Question = Components.Label({ Text = "?", Font = "number", TextSize = 44, Color = Theme.White, Stroke = 3, ZIndex = 4, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 56), Parent = button }),
				Name = Components.Label({ TextSize = 14, Fit = true, ZIndex = 4, Position = UDim2.new(0, 9, 1, -46), Size = UDim2.new(1, -18, 0, 20), Parent = button }),
				Income = Components.Label({ TextSize = 13, Fit = true, Color = Color3.fromRGB(30, 140, 60), ZIndex = 4, Position = UDim2.new(0, 9, 1, -27), Size = UDim2.new(1, -18, 0, 18), Parent = button }),
			}
			button.Activated:Connect(function()
				Sounds.Play("Click")
				showDetail(entry.Id)
			end)
			button.Parent = scroller
		end
	end

	local built = false
	window.OnOpen = function()
		if built then
			refresh()
			return
		end
		built = true
		build()
		-- a few portraits per frame, so opening the album never freezes a phone
		task.spawn(function()
			showDetail(selected)
			for index, entry in CreatureData.List do
				refreshCard(entry.Id)
				if index % 3 == 0 then
					task.wait()
				end
			end
		end)
	end

	State.Watch({ "Collection" }, refresh)
	I18n.OnChange(refresh)
	RunService.Heartbeat:Connect(function()
		if window.IsOpen and turn then
			turn(22 + math.sin(os.clock() * 0.9) * 38)
		end
	end)
	return window
end
