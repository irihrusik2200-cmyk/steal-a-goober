-- Reusable building blocks of the interface.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local scripts = script.Parent.Parent
local Create = require(script.Parent.Create)
local I18n = require(scripts.Controllers.I18n)
local Responsive = require(script.Parent.Responsive)
local Sounds = require(scripts.Controllers.SoundController)
local Theme = require(script.Parent.Theme)

local Components = {}

local QUICK = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local BOUNCE = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function tween(object: Instance, info: TweenInfo, goal: { [string]: any })
	TweenService:Create(object, info, goal):Play()
end
Components.Tween = tween

-- ───────────────────────────── decorations
function Components.Corner(radius: number): UICorner
	return Create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Components.Round(): UICorner
	return Create("UICorner", { CornerRadius = UDim.new(1, 0) })
end

function Components.Stroke(thickness: number, color: Color3?, onText: boolean?): UIStroke
	return Create("UIStroke", {
		Thickness = thickness,
		Color = color or Theme.Ink,
		LineJoinMode = Enum.LineJoinMode.Round,
		ApplyStrokeMode = if onText then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border,
	})
end

function Components.Gradient(top: Color3, bottom: Color3, rotation: number?): UIGradient
	return Create("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = rotation or 90 })
end

function Components.Padding(x: number, y: number): UIPadding
	return Create("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
	})
end

-- ───────────────────────────── text
--[[ options: Key/Params or Text, TextSize, Color, Stroke, Align, Font ("number"), Wrapped, plus any GuiObject property in Props ]]
function Components.Label(options: { [string]: any }): TextLabel
	local label = Create("TextLabel", {
		BackgroundTransparency = 1,
		Size = options.Size or UDim2.fromScale(1, 1),
		Position = options.Position or UDim2.new(),
		AnchorPoint = options.Anchor or Vector2.zero,
		Text = options.Text or "",
		TextSize = options.TextSize or 18,
		TextColor3 = options.Color or Theme.Ink,
		TextXAlignment = options.Align or Enum.TextXAlignment.Center,
		TextYAlignment = options.VAlign or Enum.TextYAlignment.Center,
		TextWrapped = options.Wrapped == true,
		TextTruncate = if options.Wrapped then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd,
		FontFace = if options.Font == "number" then Theme.NumberFont else Theme.Fonts[I18n.Language],
		ZIndex = options.ZIndex or 1,
		LayoutOrder = options.Order or 0,
		Name = options.Name or "Label",
	})
	if options.Fit then
		-- shrink long translations instead of cutting them off
		label.TextScaled = true
		Create("UITextSizeConstraint", { MaxTextSize = options.TextSize or 18, MinTextSize = 8, Parent = label })
	end
	if options.Stroke then
		Components.Stroke(options.Stroke, options.StrokeColor, true).Parent = label
	end
	if options.Key then
		I18n.Bind(label, options.Key, options.Params)
	end
	if options.Parent then
		label.Parent = options.Parent
	end
	return label
end

-- Coin drawn from frames: no image asset required.
function Components.Coin(size: number, properties: { [string]: any }?): Frame
	local coin = Create("Frame", {
		Name = "Coin",
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Color3.fromRGB(255, 196, 40),
	}, {
		Components.Round(),
		Components.Stroke(math.max(2, size * 0.07), Color3.fromRGB(150, 84, 0)),
		Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.74, 0.74),
			BackgroundColor3 = Color3.fromRGB(255, 226, 110),
		}, {
			Components.Round(),
			Create("TextLabel", {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Text = "G",
				TextSize = size * 0.56,
				FontFace = Theme.NumberFont,
				TextColor3 = Color3.fromRGB(196, 116, 0),
			}),
		}),
		Create("Frame", {
			Position = UDim2.fromScale(0.2, 0.14),
			Size = UDim2.fromScale(0.26, 0.14),
			Rotation = -28,
			BackgroundColor3 = Theme.White,
			BackgroundTransparency = 0.15,
			ZIndex = 2,
		}, { Components.Round() }),
	})
	for name, value in properties or {} do
		coin[name] = value
	end
	return coin
end

-- ───────────────────────────── buttons
--[[
	Chunky 3D button: a dark base plate, a bright face that sinks when pressed, hover growth on PC.
	options: Size, Position, Anchor, Color, Key/Text, Icon, TextSize, Radius, OnClick, Parent, Order, Layout ("row"|"column")
]]
function Components.Button(options: { [string]: any }): any
	local color = options.Color or Theme.Purple
	local radius = options.Radius or 16
	local depth = options.Depth or 5

	local button = Create("TextButton", {
		Name = options.Name or "Button",
		Size = options.Size,
		Position = options.Position or UDim2.new(),
		AnchorPoint = options.Anchor or Vector2.zero,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = options.Order or 0,
		ZIndex = options.ZIndex or 1,
	})
	local scale = Create("UIScale", { Parent = button })
	local plate = Create("Frame", {
		Name = "Plate",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Darker(color, 0.4),
		Parent = button,
	}, { Components.Corner(radius), Components.Stroke(options.Stroke or 3) })
	local face = Create("Frame", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -depth),
		BackgroundColor3 = Theme.White,
		ZIndex = 2,
		Parent = button,
	}, { Components.Corner(radius) })
	local gradient = Components.Gradient(Theme.Lighter(color, 0.24), color)
	gradient.Parent = face
	Create("Frame", {
		Name = "Shine",
		Position = UDim2.new(0, 8, 0, 4),
		Size = UDim2.new(1, -16, 0, 5),
		BackgroundColor3 = Theme.White,
		BackgroundTransparency = 0.55,
		ZIndex = 3,
		Parent = face,
	}, { Components.Round() })

	local icon, label
	local column = options.Layout == "column"
	if options.Icon then
		icon = Components.Label({
			Name = "Icon",
			Text = options.Icon,
			Font = "number",
			TextSize = options.IconSize or 26,
			Color = Theme.White,
			ZIndex = 4,
			Size = if column
				then UDim2.new(1, 0, 0.62, 0)
				elseif options.Key or options.Text then UDim2.new(0, (options.IconSize or 26) + 18, 1, 0)
				else UDim2.fromScale(1, 1),
			Position = if column then UDim2.fromScale(0, 0.05) else UDim2.new(),
			Parent = face,
		})
	end
	if options.Key or options.Text then
		local shift = if options.Icon and not column then (options.IconSize or 26) + 10 else 0
		label = Components.Label({
			Key = options.Key,
			Params = options.Params,
			Text = options.Text,
			Font = options.Font,
			TextSize = options.TextSize or 20,
			Fit = true,
			Color = Theme.White,
			Stroke = options.TextStroke or 2,
			StrokeColor = Theme.Darker(color, 0.62),
			ZIndex = 4,
			Size = if column then UDim2.new(1, -8, 0.32, 0) else UDim2.new(1, -14 - shift, 1, -8),
			Position = if column then UDim2.new(0, 4, 0.63, 0) else UDim2.new(0, 7 + shift, 0, 4),
			Parent = face,
		})
	end

	local api = { Button = button, Face = face, Label = label, Icon = icon, Enabled = true }
	local pressed = false

	function api.SetColor(newColor: Color3)
		if newColor == color then
			return
		end
		color = newColor
		plate.BackgroundColor3 = Theme.Darker(newColor, 0.4)
		gradient.Color = ColorSequence.new(Theme.Lighter(newColor, 0.24), newColor)
		if label then
			label.UIStroke.Color = Theme.Darker(newColor, 0.62)
		end
	end

	local function release()
		if pressed then
			pressed = false
			tween(face, QUICK, { Position = UDim2.new() })
		end
	end

	button.MouseEnter:Connect(function()
		tween(scale, QUICK, { Scale = 1.06 })
	end)
	button.MouseLeave:Connect(function()
		tween(scale, QUICK, { Scale = 1 })
		release()
	end)
	button.MouseButton1Down:Connect(function()
		pressed = true
		tween(face, QUICK, { Position = UDim2.fromOffset(0, depth - 1) })
	end)
	button.MouseButton1Up:Connect(release)
	button.Activated:Connect(function()
		scale.Scale = 0.94
		tween(scale, BOUNCE, { Scale = 1 })
		release()
		Sounds.Play("Click")
		if options.OnClick and api.Enabled then
			options.OnClick()
		end
	end)

	if options.Parent then
		button.Parent = options.Parent
	end
	return api
end

-- ───────────────────────────── panels
function Components.Card(options: { [string]: any }): Frame
	local card = Create("Frame", {
		Name = options.Name or "Card",
		Size = options.Size,
		Position = options.Position or UDim2.new(),
		AnchorPoint = options.Anchor or Vector2.zero,
		BackgroundColor3 = options.Color or Theme.Paper,
		BackgroundTransparency = options.Transparency or 0,
		LayoutOrder = options.Order or 0,
		Visible = options.Visible ~= false,
	}, {
		Components.Corner(options.Radius or 18),
		Components.Stroke(options.Stroke or 3, options.StrokeColor),
	})
	if options.Parent then
		card.Parent = options.Parent
	end
	return card
end

function Components.Progress(options: { [string]: any }): (Frame, (alpha: number, instant: boolean?) -> ())
	local color = options.Color or Theme.Green
	local fill = Create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.White,
	}, { Components.Round(), Components.Gradient(Theme.Lighter(color), color) })
	local bar = Create("Frame", {
		Name = "Progress",
		Size = options.Size,
		Position = options.Position or UDim2.new(),
		BackgroundColor3 = options.Back or Theme.Mist,
		ClipsDescendants = true,
	}, { Components.Round(), Components.Stroke(2), fill })
	if options.Parent then
		bar.Parent = options.Parent
	end
	return bar, function(alpha: number, instant: boolean?)
		local size = UDim2.fromScale(math.clamp(alpha, 0, 1), 1)
		if instant then
			fill.Size = size
		else
			tween(fill, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = size })
		end
	end
end

function Components.Toggle(options: { [string]: any }): (value: boolean) -> ()
	local state = options.Value == true
	local knob = Create("Frame", {
		Size = UDim2.fromOffset(28, 28),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		BackgroundColor3 = Theme.White,
	}, { Components.Round(), Components.Stroke(2) })
	local track = Create("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(68, 34),
		BackgroundColor3 = Theme.Gray,
		Parent = options.Parent,
	}, { Components.Round(), Components.Stroke(3), knob })
	local function draw(instant: boolean?)
		local info = TweenInfo.new(if instant then 0 else 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		tween(knob, info, { Position = UDim2.new(0, if state then 37 else 3, 0.5, 0) })
		tween(track, info, { BackgroundColor3 = if state then Theme.Green else Theme.Gray })
	end
	-- the whole row reacts, a small switch is hard to hit with a finger
	local button = Create("TextButton", {
		Name = "Toggle",
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Parent = options.Parent,
	})
	button.Activated:Connect(function()
		state = not state
		draw()
		Sounds.Play("Click")
		options.OnChange(state)
	end)
	draw(true)
	return function(value: boolean)
		if value ~= state then
			state = value
			draw()
		end
	end
end

-- ───────────────────────────── 3D portraits of Goobers
local SILHOUETTE = Color3.fromRGB(70, 48, 128)

-- Returns the viewport and a function that turns the camera around the Goober (degrees).
function Components.Portrait(id: string, properties: { [string]: any }, silhouette: boolean?): (any, any)
	local source = ReplicatedStorage.Assets.Goobers:FindFirstChild(id)
	if not source then
		return nil, nil
	end
	local model = source:Clone()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			if string.find(part.Name, "|b", 1, true) or part.Name == "Root" then
				part:Destroy()
			elseif silhouette then
				part.Color = SILHOUETTE
				part.Material = Enum.Material.SmoothPlastic
				part.Reflectance = 0
			end
		elseif part:IsA("ParticleEmitter") or part:IsA("Light") then
			part:Destroy()
		end
	end
	local size = source:GetAttribute("BoxSize") or Vector3.new(5, 6, 5)
	local center = source:GetAttribute("BoxCenter") or Vector3.new(0, 3, 0)
	local camera = Create("Camera", { FieldOfView = 30 })
	local reach = math.max(size.Y, size.X * 0.92, size.Z * 0.75) * 0.5 / math.tan(math.rad(15)) * 1.12
	local viewport = Create("ViewportFrame", {
		Name = "Portrait",
		BackgroundTransparency = 1,
		CurrentCamera = camera,
		Ambient = Color3.fromRGB(205, 198, 222),
		LightColor = Color3.fromRGB(255, 246, 226),
		LightDirection = Vector3.new(0.5, -1, 0.8),
	}, { camera })
	local function look(angle: number)
		local direction = CFrame.Angles(0, math.rad(angle), 0) * CFrame.Angles(math.rad(-10), 0, 0)
		camera.CFrame = CFrame.lookAt(center + direction:VectorToWorldSpace(Vector3.new(0, 0, -reach)), center)
	end
	look(22)
	model.Parent = viewport
	for name, value in properties do
		viewport[name] = value
	end
	viewport:SetAttribute("Goober", id)
	return viewport, look
end

-- ───────────────────────────── modal windows
--[[ options: Key, Icon, Color, Width, Height ; returns { Root, Content, Open, Close, IsOpen } ]]
function Components.Window(parent: Instance, options: { [string]: any }): any
	local width, height = options.Width or 780, options.Height or 480
	local color = options.Color or Theme.Purple

	local holder = Create("Frame", {
		Name = options.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = parent,
	})
	Responsive.Attach(holder, "Window")

	local body = Create("Frame", {
		Name = "Body",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Paper,
		Active = true,
		Parent = holder,
	}, { Components.Corner(26), Components.Stroke(5) })
	local pop = Create("UIScale", { Parent = body })
	-- soft drop shadow
	Create("Frame", {
		Name = "Shadow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 12),
		Size = UDim2.new(1, 14, 1, 14),
		BackgroundColor3 = Theme.Ink,
		BackgroundTransparency = 0.72,
		ZIndex = 0,
		Parent = holder,
	}, { Components.Corner(32) })

	local header = Create("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 66),
		BackgroundColor3 = Theme.White,
		ZIndex = 2,
		Parent = body,
	}, { Components.Corner(26), Components.Gradient(Theme.Lighter(color), color) })
	Create("Frame", { -- squares off the lower corners of the header
		Position = UDim2.new(0, 0, 1, -26),
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundColor3 = color:Lerp(Theme.Lighter(color), 0.2),
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = header,
	}, { Components.Gradient(Theme.White, Theme.White:Lerp(color, 0.12)) })
	Create("Frame", {
		Position = UDim2.new(0, 0, 1, -3),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = Theme.Ink,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = header,
	})
	Components.Label({
		Text = options.Icon,
		Font = "number",
		TextSize = 36,
		Size = UDim2.fromOffset(60, 62),
		Position = UDim2.fromOffset(12, 0),
		ZIndex = 4,
		Parent = header,
	})
	Components.Label({
		Name = "Title",
		Key = options.Key,
		TextSize = 34,
		Fit = true,
		Size = UDim2.new(1, -170, 0, 48),
		Position = UDim2.fromOffset(74, 7),
		Align = Enum.TextXAlignment.Left,
		Color = Theme.White,
		Stroke = 3.5,
		StrokeColor = Theme.Darker(color, 0.65),
		ZIndex = 4,
		Parent = header,
	})

	local window: any = {
		Root = holder,
		IsOpen = false,
		Content = Create("Frame", {
			Name = "Content",
			Position = UDim2.fromOffset(18, 80),
			Size = UDim2.new(1, -36, 1, -96),
			BackgroundTransparency = 1,
			ZIndex = 2,
			Parent = body,
		}),
	}

	Components.Button({
		Name = "Close",
		Text = "X",
		Font = "number",
		TextSize = 26,
		Color = Theme.Red,
		Size = UDim2.fromOffset(52, 50),
		Anchor = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Radius = 14,
		ZIndex = 5,
		Parent = header,
		OnClick = function()
			if window.OnClose then
				window.OnClose()
			end
		end,
	})

	function window.Open()
		window.IsOpen = true
		holder.Visible = true
		pop.Scale = 0.72
		tween(pop, BOUNCE, { Scale = 1 })
		if window.OnOpen then
			window.OnOpen()
		end
	end

	function window.Close()
		window.IsOpen = false
		tween(pop, TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.78 })
		task.delay(0.12, function()
			if not window.IsOpen then
				holder.Visible = false
			end
		end)
	end

	return window
end

function Components.Scroller(parent: Instance, properties: { [string]: any }): ScrollingFrame
	local frame = Create("ScrollingFrame", {
		Name = "List",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Theme.Purple,
		Parent = parent,
	})
	for name, value in properties do
		frame[name] = value
	end
	return frame
end

return Components
