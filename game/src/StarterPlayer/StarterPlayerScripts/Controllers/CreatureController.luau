--[[
	Shows every Goober of the server: on the belt, on bases and above the heads of thieves.
	One loop computes all poses (with distance based detail) and hands them to the engine in a single BulkMoveTo.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BaseLayout = require(Shared.Modules.BaseLayout)
local Belt = require(Shared.Modules.Belt)
local CreatureData = require(Shared.CreatureData)
local Format = require(Shared.Modules.Format)
local GameConfig = require(Shared.Configs.GameConfig)
local RarityConfig = require(Shared.Configs.RarityConfig)

local Create = require(script.Parent.Parent.UI.Create)
local GooberRig = require(script.Parent.GooberRig)
local Responsive = require(script.Parent.Parent.UI.Responsive)
local I18n = require(script.Parent.I18n)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Parent.UI.Theme)

local CreatureController = {
	Views = {}, -- [Configuration] = view
	OnLanded = nil, -- callback(view) after a new Goober reached its pad
	OnStruggle = nil, -- callback() once, when the device stays slow at the lowest animation level
	LastFrame = { Shared = 0, Priority = 0, Budget = 0, Detail = 1 }, -- parts moved in the last frame
}

local player = Players.LocalPlayer
local world = ReplicatedStorage:WaitForChild("World")
local bases = workspace:WaitForChild("Bases")

local beltEpoch, beltOffset, beltSpeed = 0, 0, 0
local detail = 1 -- 1 = every frame; grows on devices that cannot keep up, models stay untouched
local frameTime = 1 / 60
local nextDetailCheck = 0
local carried: { [any]: boolean } = {}
local list: { any } = {} -- all views as an array: the animation loop walks it in turns
local cursor = 1
local effects = true
local struggling = 0
local lowGraphics = false
local showLabels = true

-- ───────────────────────────── name tags
-- Labels are shown only as far as they can be read on this screen.
local function tagDistance(kind: string): number
	local height = if kind == "Belt" then Responsive.Height * 0.145 else Responsive.Height * 0.108
	local limit = if lowGraphics then 45 elseif kind == "Belt" then 85 else 70
	return math.clamp(height, 38, limit)
end

local function refreshDistances()
	for _, view in CreatureController.Views do
		view.Tag.MaxDistance = tagDistance(view.Kind)
	end
end

local function buildTag(view: any)
	local entry = CreatureData.Get(view.Id)
	local rarity = RarityConfig.Rarities[entry.Rarity]
	local gui = Create("BillboardGui", {
		Name = "Tag",
		Adornee = view.Rig.Root,
		-- studs plus pixels: readable from a distance without covering the screen up close
		Size = if view.Kind == "Belt" then UDim2.new(5.2, 60, 1.9, 22) else UDim2.new(5, 34, 1.8, 14),
		StudsOffsetWorldSpace = Vector3.new(0, view.Rig.Height + 1.7, 0),
		MaxDistance = tagDistance(view.Kind),
		LightInfluence = 0,
		Enabled = showLabels,
	})
	local function line(name: string, y: number, height: number, color: Color3, stroke: Color3): TextLabel
		return Create("TextLabel", {
			Name = name,
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(0, y),
			Size = UDim2.fromScale(1, height),
			TextScaled = true,
			TextColor3 = color,
			Parent = gui,
		}, {
			Create("UIStroke", { Thickness = 2, Color = stroke, LineJoinMode = Enum.LineJoinMode.Round }),
		})
	end
	view.NameLabel = line("Title", 0, 0.38, Theme.White, rarity.Dark)
	view.RarityLabel = line("Rarity", 0.38, 0.28, rarity.Color, Theme.Ink)
	view.ValueLabel = line("Value", 0.66, 0.34, if view.Kind == "Belt" then Theme.Yellow else Color3.fromRGB(126, 255, 132), Theme.Ink)
	if entry.Rarity == "Legendary" or view.Variant == "Rainbow" then
		Create("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 130)),
				ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 160, 70)),
				ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 120, 210)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 210, 255)),
			}),
			Parent = view.NameLabel,
		})
	end
	gui.Parent = view.Rig.Root
	view.Tag = gui
end

local function refreshTag(view: any)
	if not view.Tag then
		return
	end
	local entry = CreatureData.Get(view.Id)
	local language = I18n.Language
	local font = Theme.Fonts[language]
	local rarityName = RarityConfig.Rarities[entry.Rarity].Name[language]
	local variantName = RarityConfig.Variants[view.Variant].Name[language]
	view.NameLabel.FontFace = font
	view.RarityLabel.FontFace = font
	view.ValueLabel.FontFace = Theme.NumberFont
	view.NameLabel.Text = I18n.Creature(view.Id)
	view.RarityLabel.Text = if variantName ~= "" then variantName .. " " .. rarityName else rarityName
	if view.Kind == "Belt" then
		view.ValueLabel.Text = "💰 " .. Format.Number(view.Price)
	else
		local multiplier = view.Base:GetAttribute("Multiplier") or 1
		view.Income = CreatureData.Income(view.Id, view.Variant) * multiplier
		view.ValueLabel.Text = I18n.T("hud.perSecond", { amount = view.Income })
	end
end

-- ───────────────────────────── prompts
local function isMine(view: any): boolean
	return view.Base ~= nil and view.Base:GetAttribute("OwnerUserId") == player.UserId
end

local function refreshPrompt(view: any)
	local prompt = view.Prompt
	local free = State.Get("Carrying", "") == ""
	if view.Kind == "Belt" then
		prompt.Enabled = free
		prompt.ActionText = I18n.T("prompt.buy") .. " " .. Format.Number(view.Price)
	elseif isMine(view) then
		prompt.Enabled = free and view.State == "Idle" and not view.Blend
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.HoldDuration = 0.9
		prompt.MaxActivationDistance = 7
		local refund = math.floor(CreatureData.Price(view.Id, view.Variant) * GameConfig.SellRatio)
		prompt.ActionText = I18n.T("prompt.sell") .. " +" .. Format.Number(refund)
		prompt:SetAttribute("Color", Theme.Orange)
		prompt:SetAttribute("Icon", "💰")
	else
		local locked = (view.Base:GetAttribute("LockUntil") or 0) > State.Now()
		prompt.Enabled = free and view.State == "Idle" and not locked and view.Base:GetAttribute("OwnerUserId") ~= 0
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = GameConfig.Steal.HoldDuration
		prompt.MaxActivationDistance = GameConfig.Steal.Distance
		prompt.ActionText = I18n.T("prompt.steal")
		prompt:SetAttribute("Color", Theme.Red)
		prompt:SetAttribute("Icon", "🏃")
	end
	prompt.ObjectText = I18n.Creature(view.Id)
end

local function buildPrompt(view: any)
	local prompt = Create("ProximityPrompt", {
		Style = Enum.ProximityPromptStyle.Custom,
		RequiresLineOfSight = false,
		MaxActivationDistance = GameConfig.Conveyor.BuyDistance,
		KeyboardKeyCode = Enum.KeyCode.E,
		GamepadKeyCode = Enum.KeyCode.ButtonX,
	})
	prompt:SetAttribute("Color", Theme.Green)
	prompt:SetAttribute("Icon", "💰")
	prompt:SetAttribute("Height", view.Rig.Height * 0.45)
	view.Prompt = prompt

	prompt.PromptButtonHoldBegan:Connect(function()
		if view.Kind == "Base" and not isMine(view) then
			local ok = State.Request("StealBegin", view.Folder.Name)
			if not ok then
				prompt:InputHoldEnd()
			end
		end
	end)
	prompt.Triggered:Connect(function()
		if view.Busy then
			return
		end
		view.Busy = true
		if view.Kind == "Belt" then
			State.Request("BuyGoober", view.Folder.Name)
		elseif isMine(view) then
			State.Request("SellGoober", view.Folder.Name)
		else
			State.Request("StealFinish", view.Folder.Name)
		end
		view.Busy = false
	end)
	refreshPrompt(view)
	prompt.Parent = view.Rig.Root
end

-- ───────────────────────────── view lifecycle
local function padCFrame(view: any): CFrame
	local pad = BaseLayout.Pads[view.Slot]
	return view.Origin * CFrame.new(if pad then pad.Position else Vector3.zero)
end

local function startBlend(view: any, from: CFrame, duration: number, height: number, spin: number?)
	view.Blend = { From = from, Start = os.clock(), Duration = duration, Height = height, Spin = spin or 0 }
end

local function addView(kind: string, folder: Instance, base: Model?)
	if CreatureController.Views[folder] then
		return
	end
	local id = folder:GetAttribute("Creature")
	local variant = folder:GetAttribute("Variant") or "Normal"
	local rig = CreatureData.Get(id) and GooberRig.Acquire(id, variant)
	if not rig then
		return
	end
	local view: any = {
		Kind = kind,
		Folder = folder,
		Rig = rig,
		Id = id,
		Variant = variant,
		Price = folder:GetAttribute("Price") or 0,
		Offset = folder:GetAttribute("Offset") or 0,
		Base = base,
		Slot = folder:GetAttribute("Slot") or 1,
		State = folder:GetAttribute("State") or "Idle",
		Carrier = folder:GetAttribute("Carrier") or 0,
		Posed = false,
		NextPose = 0,
		NextTick = 0,
	}
	if base then
		view.Origin = (base:WaitForChild("Origin") :: BasePart).CFrame
		view.Pad = padCFrame(view)
		view.CFrame = view.Pad
		local origin = folder:GetAttribute("Origin")
		local born = folder:GetAttribute("Born") or 0
		if origin and State.Now() - born < 3 then
			view.CFrame = CFrame.new(origin)
			startBlend(view, view.CFrame, 0.95, 10, 2 * math.pi)
			view.Landing = true
		end
		folder:GetAttributeChangedSignal("State"):Connect(function()
			view.State = folder:GetAttribute("State")
			view.Carrier = folder:GetAttribute("Carrier")
			carried[view] = if view.State == "Carried" then true else nil
			startBlend(view, view.CFrame, if view.State == "Idle" then 0.8 else 0.3, if view.State == "Idle" then 9 else 2)
			rig:SetHighlight(if view.State == "Carried" then Theme.Red else nil)
			refreshPrompt(view)
		end)
	else
		view.CFrame = Belt.CFrameAt(0)
	end
	CreatureController.Views[folder] = view
	table.insert(list, view)
	view.Index = #list
	buildTag(view)
	refreshTag(view)
	buildPrompt(view)
end

local function removeView(folder: Instance)
	local view = CreatureController.Views[folder]
	if not view then
		return
	end
	CreatureController.Views[folder] = nil
	carried[view] = nil
	local last = list[#list]
	list[view.Index] = last
	last.Index = view.Index
	list[#list] = nil
	view.Prompt:Destroy()
	view.Tag:Destroy()
	view.Rig:Release()
end

local function watch(kind: string, container: Instance, base: Model?)
	container.ChildAdded:Connect(function(child)
		addView(kind, child, base)
	end)
	container.ChildRemoved:Connect(removeView)
	for _, child in container:GetChildren() do
		addView(kind, child, base)
	end
end

function CreatureController.RefreshAll()
	for _, view in CreatureController.Views do
		refreshTag(view)
		refreshPrompt(view)
	end
end

function CreatureController.SetLabels(enabled: boolean)
	showLabels = enabled
	for _, view in CreatureController.Views do
		view.Tag.Enabled = enabled
	end
end

function CreatureController.SetLowGraphics(enabled: boolean)
	lowGraphics = enabled
	refreshDistances()
end

function CreatureController.SetEffects(enabled: boolean)
	effects = enabled
end

function CreatureController.BeltSpeed(): number
	return beltSpeed
end

-- Belt distance travelled right now, shared with the belt surface.
function CreatureController.BeltTravel(): number
	return Belt.Travel(beltEpoch, beltOffset, beltSpeed, State.Now())
end

-- ───────────────────────────── animation loop
local function targetOf(view: any, travel: number, clock: number): CFrame?
	if view.Kind == "Belt" then
		return Belt.CFrameAt(travel - view.Offset)
	end
	if view.State == "Carried" then
		local carrier = Players:GetPlayerByUserId(view.Carrier)
		local character = carrier and carrier.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local bounce = math.abs(math.sin(clock * 9)) * 0.35
			return root.CFrame * CFrame.new(0, 3.1 + bounce, 0) * CFrame.Angles(0, 0, math.sin(clock * 9) * 0.12)
		end
		return nil
	end
	return view.Pad
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}

--[[
	How often a Goober is posed depends on how big it is on THIS screen, not on studs: a phone shows the same
	Goober with fewer pixels than a monitor, so it can save more without any visible difference.

	  height on screen   poses per second
	  90 px and more     every frame
	  45 px              30
	  24 px              15
	  12 px              8
	  smaller            3        (the movement is below one pixel)
	  outside the view   2        (8 while it travels, so it is in the right place when the camera turns)

	Close Goobers and travelling ones are always served. All others share a fixed number of parts per frame; who
	does not fit waits for the next frame and is first then. Models are never simplified.
]]
local RATES = { { 90, 60 }, { 45, 30 }, { 24, 15 }, { 12, 8 } }
local DETAIL_SIZE = { 1, 0.75, 0.55 } -- slow devices treat everything as a little smaller
local DETAIL_BUDGET = { 1, 0.7, 0.45 }

local function partBudget(): number
	local budget = if lowGraphics then 700 elseif Responsive.Touch then 1200 else 2400
	return budget * DETAIL_BUDGET[detail]
end

local function adaptDetail(dt: number, clock: number)
	frameTime += (math.min(dt, 0.2) - frameTime) * 0.05
	if clock >= nextDetailCheck then
		nextDetailCheck = clock + 2
		if frameTime > 1 / 32 and detail < 3 then
			detail += 1
		elseif frameTime < 1 / 50 and detail > 1 then
			detail -= 1
		end
		-- still slow at the lowest level for a while: tell the game once, it can switch off something expensive
		struggling = if detail == 3 and frameTime > 1 / 26 then struggling + 2 else 0
		local callback = CreatureController.OnStruggle
		if struggling >= 12 and callback then
			CreatureController.OnStruggle = nil
			task.spawn(callback)
		end
	end
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	local count = #list
	if not camera or count == 0 then
		return
	end
	local clock = os.clock()
	adaptDetail(dt, clock)
	local travel = CreatureController.BeltTravel()
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	table.clear(parts)
	table.clear(cframes)
	-- cone around everything the camera can see, corners included
	local tangent = math.tan(math.rad(camera.FieldOfView) / 2)
	local viewport = camera.ViewportSize
	local aspect = viewport.X / math.max(1, viewport.Y)
	local viewCosine = 1 / math.sqrt(1 + tangent * tangent * (1 + aspect * aspect))
	local pixelsPerStud = viewport.Y / (2 * tangent) -- at a distance of one stud
	local bias = (if lowGraphics then 0.6 else 1) * DETAIL_SIZE[detail]
	local budget = partBudget()
	local stats = CreatureController.LastFrame
	stats.Shared, stats.Priority, stats.Budget, stats.Detail = 0, 0, budget, detail
	local first = if cursor > count then 1 else cursor
	local resume: number? = nil

	for offset = 0, count - 1 do
		local index = (first + offset - 1) % count + 1
		local view = list[index]
		local target = targetOf(view, travel, clock)
		if not target then
			continue
		end
		local blend = view.Blend
		if blend then
			local alpha = (clock - blend.Start) / blend.Duration
			if alpha >= 1 then
				view.Blend = nil
				if view.Landing then
					-- happy dance after moving in
					view.Landing = false
					view.CheerUntil = clock + 1.3
					if CreatureController.OnLanded then
						task.spawn(CreatureController.OnLanded, view)
					end
				end
				refreshPrompt(view)
			else
				local smooth = alpha * alpha * (3 - 2 * alpha)
				target = blend.From:Lerp(target, smooth)
					* CFrame.new(0, math.sin(alpha * math.pi) * blend.Height, 0)
					* CFrame.Angles(0, blend.Spin * smooth, 0)
			end
		elseif view.CheerUntil then
			if clock < view.CheerUntil then
				target *= CFrame.new(0, math.abs(math.sin(clock * 11)) * 1.2, 0) * CFrame.Angles(0, math.sin(clock * 11) * 0.35, 0)
			else
				view.CheerUntil = nil
			end
		end
		view.CFrame = target

		local rig = view.Rig
		local toView = target.Position - eye
		local distance = math.max(toView.Magnitude, 1)
		local visible = toView:Dot(look) > distance * viewCosine - 8 -- a Goober is up to 8 studs big
		local scale = pixelsPerStud / distance * bias
		local size = rig.Height * scale -- height on screen in pixels
		local moving = view.Kind == "Belt" or view.Blend ~= nil or view.State == "Carried" or view.CheerUntil ~= nil

		-- the thresholds differ a little in both directions, so nothing flickers at the border
		rig:SetFar(GooberRig.SmallSize * scale < (if rig.Far then 1.8 else 1.6))
		rig:SetEffects(
			effects and visible and size >= (if rig.ParticlesOn then 34 else 40),
			effects and size >= (if rig.LightsOn then 50 else 60)
		)

		local rate = 3
		if not visible then
			rate = if moving then 8 else 2
		else
			for _, entry in RATES do
				if size >= entry[1] then
					rate = entry[2]
					break
				end
			end
			if moving then
				-- fast enough that it never jumps more than a pixel or two between two poses
				local speed = if view.Kind == "Belt" and not view.Blend then math.abs(beltSpeed) else 20
				rate = math.max(rate, math.min(60, speed * pixelsPerStud / distance / (if lowGraphics then 3 else 1.5)))
			end
		end
		local period = 1 / rate
		if view.NextPose - clock > period then
			view.NextPose = clock -- it became more important since the last pose
		end
		if clock >= view.NextPose then
			local priority = not view.Posed or size >= 90 or (moving and visible and size >= 12)
			if priority or budget > 0 then
				-- the first pose gets a random delay afterwards, so that not all Goobers share the same frames
				view.NextPose = if rate >= 60 then 0 else clock + period * (if view.Posed then 1 else math.random()) - 0.004
				view.Posed = true
				local moved = rig:Pose(target, clock, parts, cframes)
				if priority then
					stats.Priority += moved
				else
					stats.Shared += moved
					budget -= moved
				end
			elseif not resume then
				resume = index
			end
		end
		if visible and size >= 30 and clock >= view.NextTick then
			view.NextTick = clock + 0.13
			rig:Tick(clock)
		end
	end
	cursor = resume or first

	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Thieves hold the loot above their head: overrides the shoulder joints after the default animations ran.
local RAISED = CFrame.Angles(math.rad(172), 0, 0)
local function poseCarriers()
	for view in carried do
		if view.State == "Carried" then
			local carrier = Players:GetPlayerByUserId(view.Carrier)
			local character = carrier and carrier.Character
			if character then
				for _, path in { { "RightUpperArm", "RightShoulder" }, { "LeftUpperArm", "LeftShoulder" }, { "Torso", "Right Shoulder" }, { "Torso", "Left Shoulder" } } do
					local limb = character:FindFirstChild(path[1])
					local joint: any = limb and limb:FindFirstChild(path[2])
					if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
						joint.Transform = if path[1] == "Torso"
							then CFrame.Angles(0, 0, if path[2] == "Right Shoulder" then math.rad(172) else math.rad(-172))
							else RAISED
					end
				end
			end
		end
	end
end

function CreatureController.Start()
	local function readBelt()
		beltEpoch, beltOffset, beltSpeed = Belt.Decode(world:GetAttribute("Belt"))
	end
	world:GetAttributeChangedSignal("Belt"):Connect(readBelt)
	readBelt()

	watch("Belt", world:WaitForChild("Conveyor"), nil)
	for index = 1, GameConfig.BaseCount do
		local base = bases:WaitForChild("Base" .. index) :: Model
		base:WaitForChild("Origin")
		watch("Base", base:WaitForChild("Goobers"), base)
		for _, attribute in { "OwnerUserId", "LockUntil", "Multiplier" } do
			base:GetAttributeChangedSignal(attribute):Connect(function()
				for _, view in CreatureController.Views do
					if view.Base == base then
						refreshTag(view)
						refreshPrompt(view)
					end
				end
			end)
		end
	end
	State.Watch({ "Carrying" }, CreatureController.RefreshAll)
	I18n.OnChange(CreatureController.RefreshAll)
	Responsive.OnChange(refreshDistances)

	RunService.PreRender:Connect(step)
	RunService.PreSimulation:Connect(poseCarriers)

	-- shields run out without any attribute change
	task.spawn(function()
		local wasLocked: { [Instance]: boolean } = {}
		while true do
			task.wait(0.5)
			for _, base in bases:GetChildren() do
				local locked = (base:GetAttribute("LockUntil") or 0) > State.Now()
				if wasLocked[base] ~= locked then
					wasLocked[base] = locked
					for _, view in CreatureController.Views do
						if view.Base == base then
							refreshPrompt(view)
						end
					end
				end
			end
		end
	end)
end

return CreatureController
