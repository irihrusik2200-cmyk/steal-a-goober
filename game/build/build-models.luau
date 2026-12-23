-- Converts game/generated/world-spec.json into canonical Roblox .rbxmx files using @lune/roblox.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Instance = roblox.Instance
local Vector2 = roblox.Vector2
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local Color3 = roblox.Color3
local ColorSequence = roblox.ColorSequence
local ColorSequenceKeypoint = roblox.ColorSequenceKeypoint
local NumberSequence = roblox.NumberSequence
local NumberSequenceKeypoint = roblox.NumberSequenceKeypoint
local NumberRange = roblox.NumberRange
local UDim2 = roblox.UDim2
local Font = roblox.Font
local Enum = roblox.Enum

local OUT = "game/generated"
local spec = serde.decode("json", fs.readFile(OUT .. "/world-spec.json"))

local MATERIALS = {
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Neon = Enum.Material.Neon,
	Slate = Enum.Material.Slate,
	ForceField = Enum.Material.ForceField,
	Glass = Enum.Material.Glass,
	Plastic = Enum.Material.Plastic,
}

local FACES = {
	Front = Enum.NormalId.Front,
	Back = Enum.NormalId.Back,
	Top = Enum.NormalId.Top,
	Bottom = Enum.NormalId.Bottom,
	Left = Enum.NormalId.Left,
	Right = Enum.NormalId.Right,
}

local INK = Color3.fromRGB(44, 26, 84)
local WHITE = Color3.fromRGB(255, 255, 255)
local YELLOW = Color3.fromRGB(255, 225, 77)
local TITLE_FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")

local SPARKLE_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local FIRE_TEX = "rbxasset://textures/particles/fire_sparks_main.dds"

local function rgb(arr): any
	return Color3.fromRGB(arr[1], arr[2], arr[3])
end

local function hexColor(hex: string): any
	local s = if string.sub(hex, 1, 1) == "#" then string.sub(hex, 2) else hex
	return Color3.fromRGB(
		tonumber(string.sub(s, 1, 2), 16) or 255,
		tonumber(string.sub(s, 3, 4), 16) or 255,
		tonumber(string.sub(s, 5, 6), 16) or 255
	)
end

local function makeCF(a): any
	return CFrame.new(a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9], a[10], a[11], a[12])
end

local function save(fileName: string, instance: any)
	fs.writeFile(OUT .. "/" .. fileName, roblox.serializeModel({ instance }, true))
end

local function invisibleRoot(name: string, cf: any?): any
	local root = Instance.new("Part")
	root.Name = name
	root.Size = Vector3.new(1, 1, 1)
	root.CFrame = cf or CFrame.new(0, 0, 0)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.CastShadow = false
	root.Massless = true
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	return root
end

local function addStroke(parent: any, thickness: number, color: any?)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = color or INK
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = parent
end

local SCREEN_SIGNS = {
	Board1 = "board.richest",
	Board2 = "board.thieves",
	Board3 = "board.events",
}

local function attachGui(part: any, guiSpec: any)
	local kind = guiSpec.kind or "sign"
	local faces = guiSpec.faces or { "Front" }
	if kind == "howto" then
		faces = { "Front", "Back" }
	end
	for _, faceName in faces do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "SurfaceGui" .. (if #faces > 1 then "_" .. faceName else "")
		sg.Face = FACES[faceName] or Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 42
		sg.LightInfluence = 0
		sg.ClipsDescendants = true

		if kind == "baseSign" then
			local function row(name: string, y: number, h: number, col: any, strokeW: number)
				local lbl = Instance.new("TextLabel")
				lbl.Name = name
				lbl.BackgroundTransparency = 1
				lbl.Position = UDim2.fromScale(0.05, y)
				lbl.Size = UDim2.fromScale(0.9, h)
				lbl.TextScaled = true
				lbl.TextColor3 = col
				lbl.FontFace = TITLE_FONT
				lbl.Text = if name == "Owner" then (guiSpec.text or "FREE BASE") elseif name == "Income" then "Waiting for a player" else ""
				addStroke(lbl, strokeW)
				lbl.Parent = sg
			end
			row("Owner", 0.05, 0.4, WHITE, 3)
			row("Income", 0.45, 0.28, YELLOW, 2.5)
			row("Status", 0.73, 0.23, WHITE, 2)
		elseif kind == "screen" then
			local title = Instance.new("TextLabel")
			title.Name = "Title"
			title.BackgroundTransparency = 1
			title.Position = UDim2.fromScale(0.05, 0.025)
			title.Size = UDim2.fromScale(0.9, 0.16)
			title.TextScaled = true
			title.TextColor3 = YELLOW
			title.FontFace = TITLE_FONT
			title.Text = guiSpec.text or ""
			if SCREEN_SIGNS[part.Name] then
				title:SetAttribute("Sign", SCREEN_SIGNS[part.Name])
			end
			addStroke(title, 3)
			title.Parent = sg
		elseif kind == "howto" then
			local title = Instance.new("TextLabel")
			title.Name = "Title"
			title.BackgroundTransparency = 1
			title.Position = UDim2.fromScale(0.06, 0.04)
			title.Size = UDim2.fromScale(0.88, 0.2)
			title.TextScaled = true
			title.TextColor3 = YELLOW
			title.FontFace = TITLE_FONT
			title.Text = "HOW TO PLAY"
			title:SetAttribute("Sign", "board.howto")
			addStroke(title, 3)
			title.Parent = sg

			local body = Instance.new("TextLabel")
			body.Name = "Body"
			body.BackgroundTransparency = 1
			body.Position = UDim2.fromScale(0.07, 0.26)
			body.Size = UDim2.fromScale(0.86, 0.68)
			body.TextScaled = true
			body.TextWrapped = true
			body.TextXAlignment = Enum.TextXAlignment.Left
			body.TextColor3 = WHITE
			body.FontFace = TITLE_FONT
			body.Text = "1. Buy Goobers on the conveyor\n2. They earn coins for you\n3. Steal from other bases\n4. Shield your own base!"
			body:SetAttribute("Sign", "board.howto.text")
			addStroke(body, 2.5)
			body.Parent = sg
		else
			local lbl = Instance.new("TextLabel")
			lbl.Name = "Label"
			lbl.BackgroundTransparency = 1
			lbl.Position = UDim2.fromScale(0.06, 0.1)
			lbl.Size = UDim2.fromScale(0.88, 0.8)
			lbl.TextScaled = true
			lbl.TextColor3 = if guiSpec.color then hexColor(guiSpec.color) else WHITE
			lbl.FontFace = TITLE_FONT
			lbl.Text = guiSpec.text or ""
			if guiSpec.text and guiSpec.text ~= "STEAL A GOOBER" then
				lbl:SetAttribute("Sign", "sign." .. guiSpec.text)
			end
			addStroke(lbl, 3)
			lbl.Parent = sg
		end

		sg.Parent = part
	end
end

local function buildPart(p: any, mode: string?): any
	local isWedge = p.shape == "wedge"
	local part = Instance.new(if isWedge then "WedgePart" else "Part")
	if not isWedge then
		if p.shape == "ball" then
			part.Shape = Enum.PartType.Ball
		elseif p.shape == "cyl" then
			part.Shape = Enum.PartType.Cylinder
		else
			part.Shape = Enum.PartType.Block
		end
	end

	local sx, sy, sz = p.size[1], p.size[2], p.size[3]
	local maxDim = math.max(sx, sy, sz)
	part.Size = Vector3.new(sx, sy, sz)
	part.CFrame = makeCF(p.cf)
	part.Color = rgb(p.rgb)
	part.Material = MATERIALS[p.mat] or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Reflectance = p.rf or 0

	if mode == "goober" then
		local boneName = p.bone or "Body"
		local flags = (if p.face then "f" else "") .. (if p.blink then "b" else "")
		part.Name = if flags ~= "" then (boneName .. "|" .. flags) else boneName
		part.Transparency = if p.blink then 1 else (p.tr or 0)
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.CastShadow = not (p.noShadow or p.blink or maxDim < 0.65 or (p.tr or 0) >= 0.7)
	elseif mode == "tool" then
		part.Name = p.name or "Part"
		part.Transparency = p.tr or 0
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.CastShadow = false
	elseif mode == "prop" then
		part.Name = p.name or "Part"
		part.Transparency = p.tr or 0
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.CastShadow = not (p.noShadow or maxDim < 0.6 or (p.tr or 0) >= 0.7)
	else
		part.Name = p.name or "Part"
		part.Transparency = p.tr or 0
		part.Anchored = true
		local solid = not p.noCollide
		part.CanCollide = solid
		part.CanTouch = p.name == "Trampoline"
		part.CanQuery = solid and not p.noQuery
		part.CastShadow = not (p.noShadow or maxDim < 0.55 or (p.tr or 0) >= 0.75)
	end

	if p.shape == "ell" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = Vector3.new(1, 1, 1)
		mesh.Parent = part
	end

	if p.tint then
		part:SetAttribute("Tint", p.tint)
	end

	if p.light then
		local light = Instance.new("PointLight")
		light.Color = rgb(p.light.rgb)
		light.Range = p.light.range
		light.Brightness = p.light.brightness
		light.Shadows = false
		light.Parent = part
	end

	if p.fountain then
		local att = Instance.new("Attachment")
		att.CFrame = CFrame.new(Vector3.new(0, sy * 0.45, 0))
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = SPARKLE_TEX
		pe.Color = ColorSequence.new(Color3.fromRGB(190, 245, 255), WHITE)
		pe.LightEmission = 0.5
		pe.Lifetime = NumberRange.new(0.8, 1.3)
		pe.Rate = 12
		pe.Speed = NumberRange.new(10, 14)
		pe.SpreadAngle = Vector2.new(28, 28)
		pe.Acceleration = Vector3.new(0, -24, 0)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.5, 0.55),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Transparency = NumberSequence.new(0.1, 0.8)
		pe.Parent = att
		att.Parent = part
	end

	if p.gui then
		attachGui(part, p.gui)
	end

	return part
end

local function addGooberEmitter(root: any, fx: any)
	local att = Instance.new("Attachment")
	att.Name = "FX_" .. fx.preset
	att.CFrame = CFrame.new(Vector3.new(fx.at[1], fx.at[2], fx.at[3]))
	local pe = Instance.new("ParticleEmitter")
	local col = if fx.rgb then rgb(fx.rgb) else WHITE

	if fx.preset == "smoke" or fx.preset == "steam" then
		pe.Texture = SMOKE_TEX
		pe.Color = ColorSequence.new(col)
		pe.LightEmission = if fx.preset == "steam" then 0.25 else 0
		pe.Rate = 4
		pe.Lifetime = NumberRange.new(0.9, 1.5)
		pe.Speed = NumberRange.new(1.5, 3)
		pe.SpreadAngle = Vector2.new(20, 20)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 0.9),
		})
		pe.Transparency = NumberSequence.new(0.45, 1)
	elseif fx.preset == "ember" then
		pe.Texture = FIRE_TEX
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 210, 80), Color3.fromRGB(255, 95, 30))
		pe.LightEmission = 0.9
		pe.Rate = 6
		pe.Lifetime = NumberRange.new(0.6, 1.1)
		pe.Speed = NumberRange.new(3, 6)
		pe.SpreadAngle = Vector2.new(35, 35)
		pe.Acceleration = Vector3.new(0, -6, 0)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
	elseif fx.preset == "rainbow" or fx.preset == "galaxy" then
		pe.Texture = SPARKLE_TEX
		pe.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 105, 195)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 225, 85)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(95, 235, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(185, 125, 255)),
		})
		pe.LightEmission = 0.85
		pe.Rate = 7
		pe.Lifetime = NumberRange.new(0.8, 1.4)
		pe.Speed = NumberRange.new(1.5, 3.5)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.4, 0.65),
			NumberSequenceKeypoint.new(1, 0),
		})
	else
		pe.Texture = SPARKLE_TEX
		pe.Color = ColorSequence.new(col)
		pe.LightEmission = 0.75
		pe.Rate = 5
		pe.Lifetime = NumberRange.new(0.7, 1.2)
		pe.Speed = NumberRange.new(1.2, 2.8)
		pe.SpreadAngle = Vector2.new(120, 120)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(1, 0),
		})
	end

	pe.Parent = att
	att.Parent = root
end

-- ───────────────────────────────────────────────────────── 1. ReplicatedStorage.Remotes
do
	local remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	for _, fnName in {
		"BuyGoober",
		"SellGoober",
		"BuyUpgrade",
		"BuyBoost",
		"Rebirth",
		"SaveSetting",
		"GoHome",
		"LockBase",
		"Bonk",
		"StudioTool",
		"StealBegin",
		"StealFinish",
	} do
		local rf = Instance.new("RemoteFunction")
		rf.Name = fnName
		rf.Parent = remotes
	end
	for _, evName in { "Discover", "Notify", "Effect", "Knockback" } do
		local re = Instance.new("RemoteEvent")
		re.Name = evName
		re.Parent = remotes
	end
	save("ReplicatedStorage_Remotes.rbxmx", remotes)
end

-- ───────────────────────────────────────────────────────── 2. ReplicatedStorage.World
do
	local world = Instance.new("Folder")
	world.Name = "World"
	local conv = Instance.new("Folder")
	conv.Name = "Conveyor"
	conv.Parent = world
	local foods = Instance.new("Folder")
	foods.Name = "Foods"
	foods.Parent = world
	save("ReplicatedStorage_World.rbxmx", world)
end

-- ───────────────────────────────────────────────────────── 3. ReplicatedStorage.Assets
do
	local assets = Instance.new("Folder")
	assets.Name = "Assets"

	local goobersFolder = Instance.new("Folder")
	goobersFolder.Name = "Goobers"
	for _, g in spec.goobers do
		local model = Instance.new("Model")
		model.Name = g.id
		local minV = Vector3.new(g.min[1], g.min[2], g.min[3])
		local maxV = Vector3.new(g.max[1], g.max[2], g.max[3])
		model:SetAttribute("Height", g.max[2])
		model:SetAttribute("BoxSize", maxV - minV)
		model:SetAttribute("BoxCenter", (maxV + minV) * 0.5)

		local root = invisibleRoot("Root", CFrame.new(0, 0, 0))
		root.Size = Vector3.new(2, 2, 2)
		if g.light then
			local pl = Instance.new("PointLight")
			pl.Color = rgb(g.light.rgb)
			pl.Range = g.light.range
			pl.Brightness = g.light.brightness
			pl.Shadows = false
			pl.Parent = root
		end
		for _, fx in g.fx do
			addGooberEmitter(root, fx)
		end
		root.Parent = model
		model.PrimaryPart = root

		for _, p in g.parts do
			buildPart(p, "goober").Parent = model
		end
		model.Parent = goobersFolder
	end
	goobersFolder.Parent = assets

	local function makePropModel(name: string, partsList: { any }): any
		local m = Instance.new("Model")
		m.Name = name
		local root = invisibleRoot("Root", CFrame.new(0, 0, 0))
		root.Parent = m
		m.PrimaryPart = root
		for _, p in partsList do
			buildPart(p, "prop").Parent = m
		end
		return m
	end

	local foodsFolder = Instance.new("Folder")
	foodsFolder.Name = "Foods"
	for kind, partsList in spec.props.foods do
		makePropModel(kind, partsList).Parent = foodsFolder
	end
	foodsFolder.Parent = assets

	makePropModel("EventRainbow", spec.props.eventRainbow).Parent = assets
	makePropModel("GuideArrow", spec.props.guideArrow).Parent = assets
	makePropModel("GuideChevron", spec.props.guideChevron).Parent = assets

	save("ReplicatedStorage_Assets.rbxmx", assets)
end

-- ───────────────────────────────────────────────────────── 4. ServerStorage.BaseLevels, Tools, Rival
do
	local baseLevels = Instance.new("Folder")
	baseLevels.Name = "BaseLevels"
	for setName, partsList in spec.levels do
		local m = Instance.new("Model")
		m.Name = setName
		for _, p in partsList do
			buildPart(p, "world").Parent = m
		end
		m.Parent = baseLevels
	end
	save("ServerStorage_BaseLevels.rbxmx", baseLevels)

	local tools = Instance.new("Folder")
	tools.Name = "Tools"
	local hammer = Instance.new("Tool")
	hammer.Name = "SqueakyHammer"
	hammer.CanBeDropped = false
	hammer.RequiresHandle = true
	hammer.ManualActivationOnly = false
	hammer.Grip = CFrame.new(0, -1.05, 0)
	hammer.ToolTip = "BONK!"
	local handle: any = nil
	local extraParts = {}
	for _, p in spec.props.hammer do
		local inst = buildPart(p, "tool")
		inst.Parent = hammer
		if inst.Name == "Handle" and not handle then
			handle = inst
		else
			table.insert(extraParts, inst)
		end
	end
	for _, part in extraParts do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = handle
	end
	hammer.Parent = tools
	save("ServerStorage_Tools.rbxmx", tools)

	local rival = Instance.new("Model")
	rival.Name = "Rival"
	local rRoot = invisibleRoot("Root", CFrame.new(0, 0, 0))
	rRoot.Parent = rival
	rival.PrimaryPart = rRoot
	for _, p in spec.props.rival do
		buildPart(p, "world").Parent = rival
	end
	local tag = Instance.new("BillboardGui")
	tag.Name = "Tag"
	tag.Adornee = rRoot
	tag.Size = UDim2.fromScale(7.5, 1.8)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 7.2, 0)
	tag.MaxDistance = 75
	tag.LightInfluence = 0
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(160, 255, 175)
	lbl.FontFace = TITLE_FONT
	lbl.Text = "🤖 Professor Goop"
	addStroke(lbl, 2.5)
	lbl.Parent = tag
	tag.Parent = rRoot
	save("ServerStorage_Rival.rbxmx", rival)
end

-- ───────────────────────────────────────────────────────── 5. Workspace folders (Map, Conveyor, Shops, EventAreas, Animated)
do
	local wsFolders = {
		Map = Instance.new("Folder"),
		Conveyor = Instance.new("Folder"),
		Shops = Instance.new("Folder"),
		EventAreas = Instance.new("Folder"),
	}
	for k, f in wsFolders do
		f.Name = k
	end

	for _, grp in spec.map.groups do
		local container = Instance.new("Model")
		container.Name = grp.name
		for _, p in grp.parts do
			buildPart(p, "world").Parent = container
		end
		if spec.map.shopPrompts[grp.name] then
			local pp = invisibleRoot("PromptPoint", makeCF(spec.map.shopPrompts[grp.name]))
			pp.Size = Vector3.new(2, 2, 2)
			pp.Parent = container
		end
		if grp.name == "Portal" then
			-- Subtle magical sparkles inside the portal arch
			local portalSpark = invisibleRoot("Sparkles", CFrame.new(0, 8, -34))
			local att = Instance.new("Attachment")
			local pe = Instance.new("ParticleEmitter")
			pe.Texture = SPARKLE_TEX
			pe.Color = ColorSequence.new(Color3.fromRGB(255, 140, 240), Color3.fromRGB(124, 243, 255))
			pe.LightEmission = 0.85
			pe.Rate = 10
			pe.Lifetime = NumberRange.new(1.0, 1.8)
			pe.Speed = NumberRange.new(2, 5)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.3),
				NumberSequenceKeypoint.new(0.5, 0.8),
				NumberSequenceKeypoint.new(1, 0),
			})
			pe.Parent = att
			att.Parent = portalSpark
			portalSpark.Parent = container
		end
		container.Parent = wsFolders[grp.folder] or wsFolders.Map
	end

	local surface = Instance.new("Model")
	surface.Name = "Surface"
	for _, p in spec.map.belt do
		buildPart(p, "prop").Parent = surface
	end
	surface.Parent = wsFolders.Conveyor

	save("Workspace_Map.rbxmx", wsFolders.Map)
	save("Workspace_Conveyor.rbxmx", wsFolders.Conveyor)
	save("Workspace_Shops.rbxmx", wsFolders.Shops)
	save("Workspace_EventAreas.rbxmx", wsFolders.EventAreas)

	local animated = Instance.new("Folder")
	animated.Name = "Animated"
	for _, a in spec.map.animated do
		local m = Instance.new("Model")
		m.Name = a.name
		for attrName, attrVal in a.attrs do
			m:SetAttribute(attrName, attrVal)
		end
		local piv = invisibleRoot("Pivot", makeCF(a.pivot))
		piv.Parent = m
		m.PrimaryPart = piv
		for _, p in a.parts do
			buildPart(p, "prop").Parent = m
		end
		m.Parent = animated
	end
	save("Workspace_Animated.rbxmx", animated)
end

-- ───────────────────────────────────────────────────────── 6. Workspace.Bases (Base1..Base8) & SpawnLocations
do
	local basesFolder = Instance.new("Folder")
	basesFolder.Name = "Bases"
	local base1Template = spec.levels.Base1

	for _, b in spec.bases do
		local baseModel = Instance.new("Model")
		baseModel.Name = "Base" .. b.index
		local baseCF = makeCF(b.cf)
		local theme = b.theme

		local tintColors = {
			main = rgb(theme.main),
			light = rgb(theme.light),
			dark = rgb(theme.dark),
			accent = rgb(theme.accent),
			floor = rgb(theme.floor),
		}
		baseModel:SetAttribute("BaseIndex", b.index)
		baseModel:SetAttribute("ThemeId", theme.id)
		baseModel:SetAttribute("ColorMain", tintColors.main)
		baseModel:SetAttribute("ColorLight", tintColors.light)
		baseModel:SetAttribute("ColorDark", tintColors.dark)
		baseModel:SetAttribute("ColorAccent", tintColors.accent)
		baseModel:SetAttribute("ColorFloor", tintColors.floor)

		local origin = invisibleRoot("Origin", baseCF)
		origin.Parent = baseModel
		baseModel.PrimaryPart = origin

		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "Spawn"
		spawn.Size = Vector3.new(6, 1, 6)
		spawn.CFrame = baseCF * CFrame.new(0, 0.2, -14)
		spawn.Anchored = true
		spawn.CanCollide = false
		spawn.CanTouch = false
		spawn.CanQuery = false
		spawn.CastShadow = false
		spawn.Transparency = 1
		spawn.Neutral = true -- Player.RespawnLocation ignores a spawn that belongs to a team
		spawn.Enabled = true
		spawn.Duration = 0
		spawn.TopSurface = Enum.SurfaceType.Smooth
		spawn.BottomSurface = Enum.SurfaceType.Smooth
		spawn.Parent = baseModel

		local barrier = invisibleRoot("Barrier", baseCF * CFrame.new(0, 12, -22))
		barrier.Size = Vector3.new(13.6, 24, 1.4)
		barrier.Parent = baseModel

		local function subModel(subName: string, partsList: { any })
			local sub = Instance.new("Model")
			sub.Name = subName
			for _, p in partsList do
				buildPart(p, "world").Parent = sub
			end
			sub.Parent = baseModel
		end

		subModel("Structure", b.structure)
		subModel("Facade", b.facade)
		subModel("Sign", b.sign)
		subModel("LockButton", b.lock)
		subModel("Terminal", b.terminal)

		for _, g in b.gates do
			local gate = Instance.new("Model")
			gate.Name = g.name
			gate:SetAttribute("OpenAngle", g.angle)
			local hinge = invisibleRoot("Hinge", makeCF(g.hinge))
			hinge.Parent = gate
			gate.PrimaryPart = hinge
			for _, p in g.parts do
				buildPart(p, "prop").Parent = gate
			end
			gate.Parent = baseModel
		end

		local shield = Instance.new("Model")
		shield.Name = "Shield"
		for _, p in spec.props.shieldWalls do
			local wall = buildPart(p, "prop")
			wall.CFrame = baseCF * wall.CFrame
			wall.Transparency = 1
			wall.Parent = shield
		end
		shield.Parent = baseModel

		local goobers = Instance.new("Folder")
		goobers.Name = "Goobers"
		goobers.Parent = baseModel

		local upgrades = Instance.new("Folder")
		upgrades.Name = "Upgrades"
		local set1 = Instance.new("Model")
		set1.Name = "Base1"
		for _, p in base1Template do
			local padPart = buildPart(p, "world")
			padPart.CFrame = baseCF * padPart.CFrame
			if p.tint and tintColors[p.tint] then
				padPart.Color = tintColors[p.tint]
			end
			padPart.Parent = set1
		end
		set1.Parent = upgrades
		upgrades.Parent = baseModel

		baseModel.Parent = basesFolder
	end
	save("Workspace_Bases.rbxmx", basesFolder)

	local spawns = Instance.new("Folder")
	spawns.Name = "SpawnLocations"
	local refSpawn = Instance.new("SpawnLocation")
	refSpawn.Name = "PlazaCenter"
	refSpawn.Size = Vector3.new(6, 1, 6)
	refSpawn.CFrame = CFrame.new(0, 1, 48)
	refSpawn.Anchored = true
	refSpawn.CanCollide = false
	refSpawn.CanTouch = false
	refSpawn.CanQuery = false
	refSpawn.CastShadow = false
	refSpawn.Transparency = 1
	refSpawn.Neutral = false
	refSpawn.Enabled = false
	refSpawn.Duration = 0
	refSpawn.Parent = spawns
	save("Workspace_SpawnLocations.rbxmx", spawns)
end

-- ───────────────────────────────────────────────────────── 7. Lighting post-effects & StarterGui.MainUI
do
	local sky = Instance.new("Sky")
	sky.Name = "Sky"
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 18
	sky.MoonAngularSize = 11
	sky.StarCount = 1200
	save("Lighting_Sky.rbxmx", sky)

	local atmo = Instance.new("Atmosphere")
	atmo.Name = "Atmosphere"
	atmo.Density = 0.24
	atmo.Offset = 0.15
	atmo.Color = Color3.fromRGB(190, 228, 255)
	atmo.Decay = Color3.fromRGB(145, 195, 245)
	atmo.Glare = 0
	atmo.Haze = 0.8
	save("Lighting_Atmosphere.rbxmx", atmo)

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "ColorCorrection"
	cc.Brightness = 0.02
	cc.Contrast = 0.08
	cc.Saturation = 0.12
	cc.TintColor = Color3.new(1, 1, 1)
	save("Lighting_ColorCorrection.rbxmx", cc)

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "Bloom"
	bloom.Intensity = 0.28
	bloom.Size = 22
	bloom.Threshold = 1.15
	save("Lighting_Bloom.rbxmx", bloom)

	local rays = Instance.new("SunRaysEffect")
	rays.Name = "SunRays"
	rays.Intensity = 0.06
	rays.Spread = 0.6
	save("Lighting_SunRays.rbxmx", rays)

	local mainUI = Instance.new("ScreenGui")
	mainUI.Name = "MainUI"
	mainUI.ResetOnSpawn = false
	mainUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	mainUI.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	save("StarterGui_MainUI.rbxmx", mainUI)
end

print("Built all .rbxmx model packages into " .. OUT)
