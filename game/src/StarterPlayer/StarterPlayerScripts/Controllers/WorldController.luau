--[[
	Keeps the map alive: belt surface, floating decorations, scoreboards, shop prompts, trampoline
	and the visuals of world events.
]]
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Belt = require(Shared.Modules.Belt)
local EventConfig = require(Shared.Configs.EventConfig)
local Format = require(Shared.Modules.Format)

local BaseController = require(script.Parent.BaseController)
local Create = require(script.Parent.Parent.UI.Create)
local CreatureController = require(script.Parent.CreatureController)
local Effects = require(script.Parent.EffectController)
local I18n = require(script.Parent.I18n)
local Responsive = require(script.Parent.Parent.UI.Responsive)
local Sounds = require(script.Parent.SoundController)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Parent.UI.Theme)

local WorldController = { LowGraphics = false, Effects = true, OpenWindow = nil }

local player = Players.LocalPlayer
local world = ReplicatedStorage:WaitForChild("World")
local assets = ReplicatedStorage:WaitForChild("Assets")

-- ───────────────────────────── moving parts
type Mover = {
	Parts: { BasePart },
	Offsets: { CFrame },
	Pivot: CFrame,
	Data: any,
	Phase: number,
	Radius: number,
	Speed: number, -- studs per second of its fastest point
	Next: number,
}

local movers: { Mover } = {}
local beltParts: { BasePart } = {}
local beltOffsets: { CFrame } = {}
local beltNext = 0
local chevrons: { BasePart } = {}

local function collectMovers()
	for _, model in workspace:WaitForChild("Animated"):GetChildren() do
		local pivotPart = model:FindFirstChild("Pivot")
		if pivotPart then
			local pivot = pivotPart.CFrame
			local inverse = pivot:Inverse()
			local data = model:GetAttributes()
			local mover: Mover = { Parts = {}, Offsets = {}, Pivot = pivot, Data = data, Phase = #movers * 1.7, Radius = 1, Speed = 0, Next = 0 }
			for _, part in model:GetChildren() do
				if part:IsA("BasePart") and part ~= pivotPart then
					local offset = inverse * part.CFrame
					table.insert(mover.Parts, part)
					table.insert(mover.Offsets, offset)
					mover.Radius = math.max(mover.Radius, offset.Position.Magnitude + part.Size.Magnitude / 2)
				end
			end
			local turning = math.abs(data.SpinX or 0) + math.abs(data.SpinY or 0) + math.abs(data.SpinZ or 0)
				+ math.abs(data.SwayZ or 0) * (data.SwaySpeed or 1)
			mover.Speed = mover.Radius * math.rad(turning) + math.abs(data.Bob or 0) * (data.BobSpeed or 1)
			table.insert(movers, mover)
		end
	end
	for _, part in workspace:WaitForChild("Conveyor"):WaitForChild("Surface"):GetChildren() do
		table.insert(beltParts, part)
		table.insert(beltOffsets, part.CFrame)
		if part.Material == Enum.Material.Neon then
			table.insert(chevrons, part)
		end
	end
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}

-- Something is moved only when it would travel a visible distance on this screen since its last update.
local function animate()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local clock = os.clock()
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local tangent = math.tan(math.rad(camera.FieldOfView) / 2)
	local viewport = camera.ViewportSize
	local aspect = viewport.X / math.max(1, viewport.Y)
	local viewCosine = 1 / math.sqrt(1 + tangent * tangent * (1 + aspect * aspect))
	local pixelsPerStud = viewport.Y / (2 * tangent)
	local stepPixels = if WorldController.LowGraphics then 3 else 1.5
	table.clear(parts)
	table.clear(cframes)
	local index = 0

	if clock >= beltNext then
		local flat = math.sqrt(eye.X * eye.X + eye.Z * eye.Z)
		local distance = math.max(8, math.sqrt((flat - Belt.Radius) ^ 2 + eye.Y * eye.Y))
		local rate = math.clamp(math.abs(CreatureController.BeltSpeed()) * pixelsPerStud / distance / stepPixels, 4, 60)
		beltNext = if rate >= 60 then 0 else clock + 1 / rate - 0.004
		local rotation = Belt.SurfaceRotation(CreatureController.BeltTravel())
		for i, part in beltParts do
			index += 1
			parts[index] = part
			cframes[index] = rotation * beltOffsets[i]
		end
	end

	for _, mover in movers do
		if clock >= mover.Next then
			local toMover = mover.Pivot.Position - eye
			local distance = math.max(toMover.Magnitude, 1)
			local visible = toMover:Dot(look) > distance * viewCosine - mover.Radius - 4
			local rate = if visible then math.clamp(mover.Speed * pixelsPerStud / distance / stepPixels, 2, 60) else 1
			mover.Next = if rate >= 60 then 0 else clock + 1 / rate - 0.004
			local data = mover.Data
			local phase = clock + mover.Phase
			local pivot = mover.Pivot
				* CFrame.new(0, (data.Bob or 0) * math.sin(phase * (data.BobSpeed or 1)), 0)
				* CFrame.Angles(
					math.rad((data.SpinX or 0) * clock),
					math.rad((data.SpinY or 0) * clock),
					math.rad((data.SpinZ or 0) * clock + (data.SwayZ or 0) * math.sin(phase * (data.SwaySpeed or 1)))
				)
			for i, part in mover.Parts do
				index += 1
				parts[index] = part
				cframes[index] = pivot * mover.Offsets[i]
			end
		end
	end
	if index > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- ───────────────────────────── lights and particles of the map
-- Only the nearest lights shine and only near fountains spray. Daylight hides the difference, phones feel it.
type Ambient = { Object: any, Part: BasePart, Light: boolean, Distance: number }
local ambient: { Ambient } = {}

local function collectAmbient(root: Instance)
	for _, object in root:GetDescendants() do
		if object:IsA("Light") or object:IsA("ParticleEmitter") then
			local part = object:FindFirstAncestorWhichIsA("BasePart")
			if part then
				table.insert(ambient, { Object = object, Part = part, Light = object:IsA("Light"), Distance = 0 })
			end
		end
	end
end

local function refreshAmbient()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local low, touch = WorldController.LowGraphics, Responsive.Touch
	local lightLimit = if low then 6 elseif touch then 10 else 24
	local lightRange = if low then 80 else 140
	local emitterRange = if low then 90 else 160
	local lights = {}
	for index = #ambient, 1, -1 do
		local entry = ambient[index]
		if not entry.Object.Parent or not entry.Part.Parent then
			table.remove(ambient, index) -- an upgrade set was removed
			continue
		end
		entry.Distance = (entry.Part.CFrame.Position - eye).Magnitude
		if entry.Light then
			table.insert(lights, entry)
		else
			entry.Object.Enabled = WorldController.Effects and entry.Distance < emitterRange
		end
	end
	table.sort(lights, function(a, b)
		return a.Distance < b.Distance
	end)
	for rank, entry in lights do
		entry.Object.Enabled = WorldController.Effects and rank <= lightLimit and entry.Distance < lightRange
	end
end

-- ───────────────────────────── scoreboards
local function screenRows(name: string): { any }
	local board = workspace.Map.Leaderboards:FindFirstChild(name)
	local gui = board and board:FindFirstChildOfClass("SurfaceGui")
	local rows = {}
	if gui then
		for index = 1, 6 do
			local row = Create("Frame", {
				BackgroundColor3 = if index % 2 == 0 then Color3.fromRGB(66, 44, 118) else Color3.fromRGB(54, 34, 102),
				Position = UDim2.new(0.04, 0, 0.21 + (index - 1) * 0.128, 0),
				Size = UDim2.fromScale(0.92, 0.112),
				Visible = false,
				Parent = gui,
			}, { Create("UICorner", { CornerRadius = UDim.new(0.3, 0) }) })
			local function label(position: UDim2, size: UDim2, align: Enum.TextXAlignment, color: Color3): TextLabel
				return Create("TextLabel", {
					BackgroundTransparency = 1,
					Position = position,
					Size = size,
					TextScaled = true,
					TextXAlignment = align,
					TextColor3 = color,
					FontFace = Theme.NumberFont,
					Parent = row,
				})
			end
			rows[index] = {
				Frame = row,
				Left = label(UDim2.fromScale(0.03, 0.14), UDim2.fromScale(0.6, 0.72), Enum.TextXAlignment.Left, Theme.White),
				Right = label(UDim2.fromScale(0.62, 0.14), UDim2.fromScale(0.35, 0.72), Enum.TextXAlignment.Right, Theme.Yellow),
			}
		end
	end
	return rows
end

local MEDALS = { "🥇", "🥈", "🥉" }

local function ranking(attribute: string): { { Name: string, Value: number } }
	local list = {}
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("Ready") then
			table.insert(list, { Name = other.DisplayName, Value = other:GetAttribute(attribute) or 0, Id = other.UserId })
		end
	end
	table.sort(list, function(a, b)
		return if a.Value == b.Value then a.Id < b.Id else a.Value > b.Value
	end)
	return list
end
WorldController.Ranking = ranking

local function fillRanking(rows: { any }, attribute: string, icon: string)
	local list = ranking(attribute)
	for index, row in rows do
		local entry = list[index]
		row.Frame.Visible = entry ~= nil
		if entry then
			row.Left.Text = `{MEDALS[index] or index .. "."} {entry.Name}`
			row.Right.Text = `{icon} {Format.Number(entry.Value)}`
		end
	end
end

local function fillEvents(rows: { any })
	local now = State.Now()
	local current = world:GetAttribute("EventId") or ""
	local nextId = world:GetAttribute("NextEventId") or ""
	for index, id in EventConfig.Order do
		local row = rows[index]
		if row then
			row.Frame.Visible = true
			row.Left.FontFace = Theme.Fonts[I18n.Language]
			row.Left.Text = `{EventConfig.Events[id].Icon} {I18n.T("event." .. id)}`
			if id == current then
				row.Right.Text = Format.Time((world:GetAttribute("EventEndsAt") or 0) - now)
				row.Right.TextColor3 = Color3.fromRGB(126, 255, 132)
			elseif current == "" and id == nextId then
				row.Right.Text = Format.Time((world:GetAttribute("NextEventAt") or 0) - now)
				row.Right.TextColor3 = Theme.Yellow
			else
				row.Right.Text = "..."
				row.Right.TextColor3 = Theme.Mist
			end
		end
	end
end

-- Signs of the map carry their English text; translate them once per language.
local function translateSigns()
	for _, container in { workspace.Map, workspace.Shops } do
		for _, label in container:GetDescendants() do
			if label:IsA("TextLabel") and label:GetAttribute("Sign") then
				local key = label:GetAttribute("Sign")
				if I18n.Has(key) then
					label.Text = I18n.T(key)
					label.FontFace = Theme.Fonts[I18n.Language]
				end
			end
		end
	end
end

-- ───────────────────────────── attractions
local function bindShops()
	local shops = workspace:WaitForChild("Shops")
	for _, info in {
		{ "UpgradeShop", "Upgrades", "nav.upgrades", Theme.Blue, "🚀" },
		{ "BoostShop", "Shop", "nav.shop", Theme.Pink, "🛒" },
		{ "RebirthShrine", "Rebirth", "rebirth.title", Theme.Orange, "🌟" },
		{ "CollectionBook", "Collection", "nav.collection", Theme.Purple, "📖" },
	} do
		local place = shops:WaitForChild(info[1])
		local point = place:WaitForChild("PromptPoint") :: BasePart
		local prompt = BaseController.MakePrompt(point, "prompt.open", info[3], info[4], info[5], function()
			if WorldController.OpenWindow then
				WorldController.OpenWindow(info[2])
			end
		end)
		prompt.MaxActivationDistance = 12
	end

	local trampoline = shops:WaitForChild("Trampoline"):WaitForChild("Trampoline") :: BasePart
	local last = 0
	trampoline.Touched:Connect(function(hit)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and hit:IsDescendantOf(character) and os.clock() - last > 0.35 and root.AssemblyLinearVelocity.Y < 20 then
			last = os.clock()
			root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 92, root.AssemblyLinearVelocity.Z)
			Sounds.Play("Boing")
		end
	end)
end

-- ───────────────────────────── event visuals
local eventObjects: { Instance } = {}
local eventToken = 0
local machineBeacon: BasePart? = nil
local BEACON = Color3.fromRGB(124, 243, 255)
local CHEVRON = Color3.fromRGB(255, 225, 77)

local function tint(color: Color3, saturation: number, duration: number)
	local effect = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if effect then
		TweenService:Create(effect, TweenInfo.new(duration), { TintColor = color, Saturation = saturation }):Play()
	end
end

local function clearEvent()
	eventToken += 1
	for _, object in eventObjects do
		object:Destroy()
	end
	table.clear(eventObjects)
	tint(Color3.new(1, 1, 1), 0.12, 1.5)
	if machineBeacon then
		machineBeacon.Color = BEACON
	end
	for _, chevron in chevrons do
		chevron.Color = CHEVRON
	end
end

local VISUALS = {}

function VISUALS.RainbowHour(token)
	tint(Color3.fromRGB(255, 240, 252), 0.3, 2)
	local arc = assets.EventRainbow:Clone()
	table.insert(eventObjects, arc)
	arc.Parent = workspace
	for _, part in arc:GetChildren() do
		if part:IsA("BasePart") then
			local goal = part.Transparency
			part.Transparency = 1
			TweenService:Create(part, TweenInfo.new(1.4), { Transparency = goal }):Play()
		end
	end
	task.spawn(function()
		while eventToken == token do
			local hue = os.clock() * 0.12 % 1
			if machineBeacon then
				machineBeacon.Color = Color3.fromHSV(hue, 0.6, 1)
			end
			for index, chevron in chevrons do
				chevron.Color = Color3.fromHSV((hue + index / #chevrons) % 1, 0.65, 1)
			end
			task.wait(0.12)
		end
	end)
	task.spawn(function()
		while eventToken == token do
			local angle = math.random() * 2 * math.pi
			Effects.Burst(Vector3.new(math.cos(angle) * 48, 14 + math.random() * 16, math.sin(angle) * 48), Effects.Confetti, 14, 14)
			task.wait(0.9)
		end
	end)
end

function VISUALS.CrazyConveyor(token)
	tint(Color3.fromRGB(255, 246, 226), 0.22, 1)
	task.spawn(function()
		local on = false
		while eventToken == token do
			on = not on
			if machineBeacon then
				machineBeacon.Color = if on then Theme.Orange else Theme.Red
			end
			for index, chevron in chevrons do
				chevron.Color = if (index // 2 % 2 == 0) == on then Theme.Orange else Theme.White
			end
			task.wait(0.22)
		end
	end)
	task.spawn(function()
		while eventToken == token do
			Effects.Burst(Belt.CFrameAt(math.random() * Belt.Length).Position + Vector3.new(0, 1, 0), Theme.Yellow, 8, 16)
			task.wait(0.35)
		end
	end)
end

function VISUALS.FoodRain()
	tint(Color3.fromRGB(240, 250, 255), 0.18, 1.5)
	if machineBeacon then
		machineBeacon.Color = Theme.Green
	end
end

local BANNERS = { RainbowHour = "banner.rainbow", CrazyConveyor = "banner.crazy", FoodRain = "banner.food" }

local function applyEvent(announce: boolean)
	clearEvent()
	local id = world:GetAttribute("EventId") or ""
	local config = EventConfig.Events[id]
	if config then
		if announce and Effects.Banner then
			Effects.Banner(BANNERS[id], nil, config.Color, config.Icon)
			Sounds.Play("Event")
		end
		VISUALS[id](eventToken)
	end
end

-- Snacks: the server decides where they land and who picked them up, this only draws them.
-- One loop moves all of them; it is connected only while snacks exist.
type Snack = { Model: Model, Parts: { BasePart }, Offsets: { CFrame }, Position: Vector3, LandsAt: number, Spin: number, Landed: boolean }
local snacks: { [Instance]: Snack } = {}
local snackLoop: RBXScriptConnection? = nil

local function animateSnacks()
	local now, t = State.Now(), os.clock()
	local moved: { BasePart } = {}
	local targets: { CFrame } = {}
	for _, snack in snacks do
		local left = snack.LandsAt - now
		local height
		if left > 0 then
			height = (left / 2.6) ^ 1.4 * 90 + 1.8
		else
			if not snack.Landed then
				snack.Landed = true
				Effects.Burst(snack.Position + Vector3.new(0, 1, 0), Theme.White, 5, 9)
			end
			height = 1.8 + math.sin(t * 3 + snack.Spin) * 0.35
		end
		local pivot = CFrame.new(snack.Position + Vector3.new(0, height, 0))
			* CFrame.Angles(if left > 0 then t * 4 else 0, t * 1.6 + snack.Spin, 0)
		for index, part in snack.Parts do
			table.insert(moved, part)
			table.insert(targets, pivot * snack.Offsets[index])
		end
	end
	if #moved > 0 then
		workspace:BulkMoveTo(moved, targets, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function drawFood(folder: Instance)
	local template = assets.Foods:FindFirstChild(folder:GetAttribute("Kind") or "")
	local position = folder:GetAttribute("Position")
	if not template or typeof(position) ~= "Vector3" or snacks[folder] then
		return
	end
	local model = template:Clone()
	local inverse = model:GetPivot():Inverse()
	local snack: Snack = {
		Model = model,
		Parts = {},
		Offsets = {},
		Position = position,
		LandsAt = folder:GetAttribute("LandsAt") or 0,
		Spin = math.random() * 360,
		Landed = false,
	}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(snack.Parts, part)
			table.insert(snack.Offsets, inverse * part.CFrame)
		end
	end
	model:PivotTo(CFrame.new(position + Vector3.new(0, 92, 0)))
	model.Parent = workspace
	snacks[folder] = snack
	snackLoop = snackLoop or RunService.Heartbeat:Connect(animateSnacks)
end

local function removeFood(folder: Instance)
	local snack = snacks[folder]
	if snack then
		snacks[folder] = nil
		snack.Model:Destroy()
	end
	if snackLoop and not next(snacks) then
		snackLoop:Disconnect()
		snackLoop = nil
	end
end

function WorldController.Start()
	collectMovers()
	machineBeacon = workspace.Map.GooberMachine:FindFirstChild("Beacon") :: BasePart?
	bindShops()
	translateSigns()
	I18n.OnChange(translateSigns)
	RunService.PreRender:Connect(animate)

	for _, name in { "Map", "Shops", "Conveyor", "Bases" } do
		collectAmbient(workspace:WaitForChild(name))
	end
	for _, base in workspace.Bases:GetChildren() do
		base:WaitForChild("Upgrades").ChildAdded:Connect(function(set)
			task.wait(1.5) -- its parts drop in first
			if set.Parent then
				collectAmbient(set)
			end
		end)
	end
	task.spawn(function()
		while true do
			pcall(refreshAmbient) -- one bad object must not leave all lights frozen
			task.wait(0.5)
		end
	end)

	local richest, thieves, events = screenRows("Board1"), screenRows("Board2"), screenRows("Board3")
	task.spawn(function()
		while true do
			fillRanking(richest, "Coins", "💰")
			fillRanking(thieves, "Steals", "🏃")
			fillEvents(events)
			task.wait(1)
		end
	end)

	world:GetAttributeChangedSignal("EventId"):Connect(function()
		applyEvent(true)
	end)
	applyEvent(false)
	local foods = world:WaitForChild("Foods")
	foods.ChildAdded:Connect(drawFood)
	foods.ChildRemoved:Connect(removeFood)
	for _, folder in foods:GetChildren() do
		drawFood(folder)
	end
end

return WorldController
