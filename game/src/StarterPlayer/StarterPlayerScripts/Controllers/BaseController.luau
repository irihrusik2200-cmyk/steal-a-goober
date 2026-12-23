-- Everything visible about a base: sign, gate, shield walls, growing upgrades and the owner's prompts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Configs.GameConfig)

local Create = require(script.Parent.Parent.UI.Create)
local Effects = require(script.Parent.EffectController)
local I18n = require(script.Parent.I18n)
local Sounds = require(script.Parent.SoundController)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Parent.UI.Theme)

local BaseController = { OpenWindow = nil }

local player = Players.LocalPlayer
local list: { any } = {}

local function lockLeft(model: Model): number
	return (model:GetAttribute("LockUntil") or 0) - State.Now()
end

local function refreshSign(entry: any)
	local model = entry.Model
	local owner = model:GetAttribute("OwnerUserId") or 0
	local ownerText, incomeText, statusText
	local statusColor = Theme.White
	if owner == 0 then
		ownerText, incomeText, statusText = I18n.T("board.free"), I18n.T("board.freeHint"), ""
	else
		ownerText = model:GetAttribute("OwnerName") or ""
		if model:GetAttribute("IsBot") then
			ownerText = "🤖 " .. ownerText
		end
		incomeText = "💰 " .. I18n.T("hud.perSecond", { amount = model:GetAttribute("Income") or 0 })
		local left = lockLeft(model)
		if left > 0 then
			statusText = "🔒 " .. I18n.T("hud.shieldOn", { time = left })
			statusColor = Color3.fromRGB(150, 235, 255)
		else
			statusText = "🔓"
		end
	end
	for _, gui in entry.Signs do
		gui.Owner.Text = ownerText
		gui.Owner.FontFace = Theme.Fonts[I18n.Language]
		gui.Income.Text = incomeText
		gui.Income.FontFace = Theme.Fonts[I18n.Language]
		gui.Status.Text = statusText
		gui.Status.TextColor3 = statusColor
		gui.Status.FontFace = Theme.Fonts[I18n.Language]
	end
end

-- The gate leaves are stored open; alpha 1 = fully closed.
local function poseGate(entry: any)
	for _, gate in entry.Gates do
		gate.Model:PivotTo(gate.Open * CFrame.Angles(0, math.rad(-gate.Angle * entry.Alpha), 0))
	end
end

local function refreshLock(entry: any)
	local locked = lockLeft(entry.Model) > 0
	if locked == entry.Locked then
		return
	end
	entry.Locked = locked
	for _, wall in entry.Shield do
		TweenService:Create(wall, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Transparency = if locked then 0.74 else 1 }):Play()
	end
	local button = entry.Model.LockButton:FindFirstChild("Button", true)
	if button then
		button.Color = if locked then Color3.fromRGB(80, 220, 110) else Color3.fromRGB(255, 63, 94)
	end
	if locked and entry.Ready then
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - entry.Origin.Position).Magnitude < 110 then
			Sounds.Play("Shield")
		end
		Effects.Burst(entry.Origin * CFrame.new(0, 6, -22), Color3.fromRGB(130, 225, 255), 26, 16)
	end
end

-- New floors and decorations drop in one after another instead of just appearing.
local function popIn(set: Instance)
	local born = set:GetAttribute("Born")
	if not born or State.Now() - born > 4 then
		return
	end
	for _, part in set:GetDescendants() do
		if part:IsA("BasePart") then
			local goal, transparency = part.CFrame, part.Transparency
			local delay = math.clamp(goal.Position.Y * 0.03, 0, 0.8) + math.random() * 0.15
			part.CFrame = goal + Vector3.new(0, 7, 0)
			part.Transparency = 1
			TweenService:Create(part, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, delay), {
				CFrame = goal,
				Transparency = transparency,
			}):Play()
		end
	end
end

local function setup(model: Model): any
	local origin = (model:WaitForChild("Origin") :: BasePart).CFrame
	local entry = {
		Model = model,
		Origin = origin,
		Signs = {},
		Gates = {},
		Shield = {},
		Alpha = 0,
		Locked = false,
		Ready = false,
	}
	for _, gui in model:WaitForChild("Sign"):GetDescendants() do
		if gui:IsA("SurfaceGui") then
			table.insert(entry.Signs, gui)
		end
	end
	for _, name in { "GateL", "GateR" } do
		local gate = model:WaitForChild(name) :: Model
		table.insert(entry.Gates, { Model = gate, Open = gate:GetPivot(), Angle = gate:GetAttribute("OpenAngle") })
	end
	for _, wall in model:WaitForChild("Shield"):GetChildren() do
		if wall:IsA("BasePart") then
			table.insert(entry.Shield, wall)
		end
	end
	model:WaitForChild("Upgrades").ChildAdded:Connect(function(set)
		popIn(set)
	end)
	for _, attribute in { "OwnerUserId", "OwnerName", "Income", "LockUntil" } do
		model:GetAttributeChangedSignal(attribute):Connect(function()
			refreshSign(entry)
			refreshLock(entry)
		end)
	end
	refreshSign(entry)
	refreshLock(entry)
	entry.Ready = true
	return entry
end

-- ───────────────────────────── "my base" marker, visible from everywhere on the map
local marker: BillboardGui? = nil
local MARKER_FROM = 70 -- studs; closer the sign above the gate is enough

local function refreshMarker()
	local model = State.BaseModel()
	local camera = workspace.CurrentCamera
	local origin = model and model:FindFirstChild("Origin") :: BasePart?
	if not origin or not camera then
		return
	end
	if not marker then
		local label = Create("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(0, 0.52),
			Size = UDim2.fromScale(1, 0.48),
			TextScaled = true,
			TextColor3 = Theme.Yellow,
		}, { Create("UIStroke", { Thickness = 2.5, Color = Theme.Ink, LineJoinMode = Enum.LineJoinMode.Round }) })
		marker = Create("BillboardGui", {
			Name = "MyBase",
			Size = UDim2.fromOffset(112, 50),
			StudsOffsetWorldSpace = Vector3.new(0, 25, 0),
			AlwaysOnTop = true,
			LightInfluence = 0,
			Parent = player:WaitForChild("PlayerGui"),
		}, {
			label,
			Create("TextLabel", {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 0.54),
				Text = "🏠",
				TextScaled = true,
				FontFace = Theme.NumberFont,
			}),
		})
		I18n.Bind(label, "hud.myBase")
	end
	local gui = marker :: BillboardGui
	gui.Adornee = origin
	gui.Enabled = (camera.CFrame.Position - origin.Position).Magnitude > MARKER_FROM
end

-- ───────────────────────────── prompts of the own base
local ownPrompts: { ProximityPrompt } = {}

local function makePrompt(part: BasePart, actionKey: string, objectKey: string, color: Color3, icon: string, action: () -> ())
	local prompt = Create("ProximityPrompt", {
		Style = Enum.ProximityPromptStyle.Custom,
		RequiresLineOfSight = false,
		MaxActivationDistance = 8,
		KeyboardKeyCode = Enum.KeyCode.E,
		GamepadKeyCode = Enum.KeyCode.ButtonX,
		ActionText = I18n.T(actionKey),
		ObjectText = I18n.T(objectKey),
	})
	prompt:SetAttribute("Color", color)
	prompt:SetAttribute("Icon", icon)
	prompt:SetAttribute("Height", 3)
	prompt.Triggered:Connect(action)
	prompt.Destroying:Once(I18n.OnChange(function()
		prompt.ActionText = I18n.T(actionKey)
		prompt.ObjectText = I18n.T(objectKey)
	end))
	prompt.Parent = part
	return prompt
end
BaseController.MakePrompt = makePrompt

function BaseController.Lock()
	State.Request("LockBase")
end

local function bindOwnBase()
	for _, prompt in ownPrompts do
		prompt:Destroy()
	end
	table.clear(ownPrompts)
	local model = State.BaseModel()
	if not model then
		return
	end
	local button = (model :: any).LockButton:FindFirstChild("Button", true)
	local screen = (model :: any).Terminal:FindFirstChild("Screen", true)
	if button then
		table.insert(ownPrompts, makePrompt(button, "prompt.lock", "prompt.lockObject", Theme.Blue, "🔒", BaseController.Lock))
	end
	if screen then
		table.insert(ownPrompts, makePrompt(screen, "prompt.open", "nav.upgrades", Theme.Purple, "🚀", function()
			if BaseController.OpenWindow then
				BaseController.OpenWindow("Upgrades")
			end
		end))
	end
end

function BaseController.Start()
	local bases = workspace:WaitForChild("Bases")
	for index = 1, GameConfig.BaseCount do
		table.insert(list, setup(bases:WaitForChild("Base" .. index) :: Model))
	end
	State.Watch({ "BaseIndex" }, bindOwnBase)
	I18n.OnChange(function()
		for _, entry in list do
			refreshSign(entry)
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		for _, entry in list do
			local goal = if entry.Locked then 1 else 0
			if entry.Alpha ~= goal then
				local delta = dt * 2.6
				entry.Alpha = if goal > entry.Alpha then math.min(goal, entry.Alpha + delta) else math.max(goal, entry.Alpha - delta)
				poseGate(entry)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			refreshMarker()
			for _, entry in list do
				refreshLock(entry)
				if entry.Locked then
					refreshSign(entry)
				elseif entry.WasLocked then
					refreshSign(entry)
				end
				entry.WasLocked = entry.Locked
			end
		end
	end)
	player:GetAttributeChangedSignal("Ready"):Connect(bindOwnBase)
end

return BaseController
