-- Custom look for ProximityPrompts: works with keyboard, gamepad and touch.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Components = require(script.Parent.Parent.UI.Components)
local Create = require(script.Parent.Parent.UI.Create)
local Responsive = require(script.Parent.Parent.UI.Responsive)
local Theme = require(script.Parent.Parent.UI.Theme)

local PromptController = {}

local holder: ScreenGui

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "👆"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return "X"
	end
	local name = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
	return if name ~= "" then name else prompt.KeyboardKeyCode.Name
end

local function show(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): () -> ()
	local color = prompt:GetAttribute("Color") or Theme.Purple
	local connections: { RBXScriptConnection } = {}
	local height = prompt:GetAttribute("Height") or 2

	local face = Create("Frame", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -5),
		BackgroundColor3 = Theme.White,
		ClipsDescendants = true,
		ZIndex = 2,
	}, {
		Components.Corner(20),
		Components.Gradient(Theme.Lighter(color, 0.2), color),
	})
	local button = Create("TextButton", {
		Name = "Press",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(226, 72),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
	}, {
		Create("Frame", {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Darker(color, 0.45),
		}, { Components.Corner(20), Components.Stroke(3.5) }),
		face,
	})
	local screen = math.clamp(math.min(Responsive.Width / 1280, Responsive.Height / 720), 0.72, 1.2)
	local scale = Create("UIScale", { Scale = screen * 0.4, Parent = button })

	Create("TextLabel", {
		Name = "Key",
		Position = UDim2.fromOffset(9, 9),
		Size = UDim2.fromOffset(48, 48),
		BackgroundColor3 = Theme.White,
		Text = keyText(prompt, inputType),
		TextSize = 28,
		TextColor3 = Theme.Darker(color, 0.5),
		FontFace = Theme.NumberFont,
		ZIndex = 4,
		Parent = face,
	}, { Components.Corner(14), Components.Stroke(2.5, Theme.Darker(color, 0.5)) })
	local action = Components.Label({
		Name = "Action",
		Text = prompt.ActionText,
		TextSize = 24,
		Fit = true,
		Align = Enum.TextXAlignment.Left,
		Color = Theme.White,
		Stroke = 2.5,
		StrokeColor = Theme.Darker(color, 0.65),
		Position = UDim2.fromOffset(68, 6),
		Size = UDim2.new(1, -78, 0, 32),
		ZIndex = 4,
		Parent = face,
	})
	local object = Components.Label({
		Name = "Object",
		Text = prompt.ObjectText,
		TextSize = 15,
		Fit = true,
		Align = Enum.TextXAlignment.Left,
		Color = Theme.Lighter(color, 0.82),
		Position = UDim2.fromOffset(68, 38),
		Size = UDim2.new(1, -78, 0, 18),
		ZIndex = 4,
		Parent = face,
	})
	local fill = Create("Frame", {
		Name = "Hold",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.White,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = face,
	})

	local gui = Create("BillboardGui", {
		Name = "Prompt",
		Adornee = prompt.Parent,
		AlwaysOnTop = true,
		Active = true,
		ResetOnSpawn = false,
		LightInfluence = 0,
		Size = UDim2.fromOffset(300, 110),
		StudsOffsetWorldSpace = Vector3.new(0, height, 0),
		Parent = holder,
	}, { button })
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = screen }):Play()

	-- holding
	local holding: Tween? = nil
	table.insert(connections, prompt.PromptButtonHoldBegan:Connect(function()
		holding = TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
		if holding then
			holding:Play()
		end
	end))
	table.insert(connections, prompt.PromptButtonHoldEnded:Connect(function()
		if holding then
			holding:Cancel()
		end
		TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(0, 1) }):Play()
	end))
	table.insert(connections, prompt.Triggered:Connect(function()
		scale.Scale = screen * 0.88
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = screen }):Play()
	end))
	table.insert(connections, prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
		action.Text = prompt.ActionText
	end))
	table.insert(connections, prompt:GetPropertyChangedSignal("ObjectText"):Connect(function()
		object.Text = prompt.ObjectText
	end))

	-- finger or mouse on the button itself
	local down = false
	table.insert(connections, button.InputBegan:Connect(function(input)
		if
			(input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1)
			and input.UserInputState ~= Enum.UserInputState.Change
		then
			down = true
			prompt:InputHoldBegin()
		end
	end))
	table.insert(connections, button.InputEnded:Connect(function(input)
		if down and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			down = false
			prompt:InputHoldEnd()
		end
	end))

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		if down then
			prompt:InputHoldEnd()
		end
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = screen * 0.3 }):Play()
		task.delay(0.12, gui.Destroy, gui)
	end
end

function PromptController.Start()
	holder = Create("ScreenGui", {
		Name = "Prompts",
		ResetOnSpawn = false,
		DisplayOrder = -1,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style == Enum.ProximityPromptStyle.Custom then
			local hide = show(prompt, inputType)
			prompt.PromptHidden:Once(hide)
		end
	end)
end

return PromptController
