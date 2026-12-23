--[[
	Client side Goober models.

	A template is a flat Model; the part name tells which bone it belongs to ("Head", "ArmL|f", "Body|fb"):
	  f = part of the face (keeps its colour on golden / rainbow Goobers), b = eyelid used for blinking.
	Bones and idle animations come from Shared.Modules.Rigs. A rig only computes CFrames – the caller moves all
	parts of all Goobers with one BulkMoveTo, which is far cheaper than animating them one by one.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rigs = require(Shared.Modules.Rigs)

local templates = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Goobers")

local GooberRig = {}
GooberRig.__index = GooberRig

local folder = Instance.new("Folder")
folder.Name = "LocalGoobers"
folder.Parent = workspace

-- Details below this size are skipped when they would be smaller than about one and a half pixels on this screen.
GooberRig.SmallSize = 0.65

local pool: { [string]: { any } } = {}
local POOL_LIMIT = 3

-- used by Goobers without their own rig
local FALLBACK = { Bones = { { Name = "Body", Pivot = Vector3.zero, Parent = 0, Anims = { { "hop", 0.35, 3, 0 }, { "swayZ", 4, 3, 0 } } } } }

local function goldenColor(color: Color3): Color3
	local _, saturation, value = color:ToHSV()
	return Color3.fromHSV(0.12 + value * 0.02, math.clamp(0.5 + saturation * 0.35, 0, 0.9), math.clamp(0.62 + value * 0.42, 0, 1))
end

local function build(id: string, variant: string): any
	local template = templates:FindFirstChild(id)
	if not template then
		return nil
	end
	local definition = Rigs[id] or FALLBACK
	local model = template:Clone()
	local root = model.PrimaryPart :: BasePart
	local origin = root.CFrame:Inverse()

	local self = setmetatable({
		Id = id,
		Variant = variant,
		Model = model,
		Root = root,
		Height = (template:GetAttribute("Height") or 6) :: number,
		Parts = {},
		Positions = {},
		Rotations = {},
		Offsets = {},
		BoneIndex = {},
		Bones = {},
		Lids = {},
		Skin = {},
		Small = {}, -- [index in Parts] = true
		Emitters = {},
		Lights = {},
		ParticlesOn = true,
		LightsOn = true,
		Far = false,
		Meshes = {},
		Phase = math.random() * 10,
		NextBlink = os.clock() + 1 + math.random() * 4,
		Blinking = false,
	}, GooberRig)

	local lookup = {}
	for index, bone in definition.Bones do
		lookup[bone.Name] = index
		local scaled = false
		for _, anim in bone.Anims do
			scaled = scaled or anim[1] == "squash" or anim[1] == "pulse" or anim[1] == "rise"
		end
		local parent = definition.Bones[bone.Parent]
		self.Bones[index] = {
			Rest = if parent then bone.Pivot - parent.Pivot else bone.Pivot,
			Pivot = bone.Pivot,
			Parent = bone.Parent,
			Anims = bone.Anims,
			Scaled = scaled,
			-- never moves on its own: feet, plates, pots ...
			Static = #bone.Anims == 0 and (not parent or self.Bones[bone.Parent].Static),
			World = CFrame.identity,
			Stretch = Vector3.one,
		}
	end

	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part ~= root then
			local name, flags = string.match(part.Name, "^([^|]+)|?(.*)$")
			local boneIndex = lookup[name] or 1
			local bone = self.Bones[boneIndex]
			local offset = CFrame.new(-bone.Pivot) * (origin * part.CFrame)
			table.insert(self.Parts, part)
			table.insert(self.Offsets, offset)
			table.insert(self.BoneIndex, boneIndex)
			table.insert(self.Positions, offset.Position)
			table.insert(self.Rotations, offset.Rotation)
			if math.max(part.Size.X, part.Size.Y, part.Size.Z) < GooberRig.SmallSize then
				self.Small[#self.Parts] = true
			end
			table.insert(self.Meshes, if bone.Scaled then part:FindFirstChildOfClass("SpecialMesh") or false else false)
			if string.find(flags, "b", 1, true) then
				table.insert(self.Lids, part)
			elseif not string.find(flags, "f", 1, true) then
				table.insert(self.Skin, part)
			end
		end
	end

	for _, extra in root:GetDescendants() do
		if extra:IsA("ParticleEmitter") then
			table.insert(self.Emitters, extra)
		elseif extra:IsA("Light") then
			table.insert(self.Lights, extra)
		end
	end

	if variant == "Golden" then
		for _, part in self.Skin do
			part.Color = goldenColor(part.Color)
			part.Reflectance = 0.18
		end
	end
	model.Name = id
	model.Parent = folder
	return self
end

-- Takes a finished rig from the pool or builds a new one.
function GooberRig.Acquire(id: string, variant: string): any
	local list = pool[id .. variant]
	if list and #list > 0 then
		local rig = table.remove(list)
		rig.NextBlink = os.clock() + 1 + math.random() * 4
		rig.Model.Parent = folder
		return rig
	end
	return build(id, variant)
end

function GooberRig:Release()
	local key = self.Id .. self.Variant
	local list = pool[key]
	if not list then
		list = {}
		pool[key] = list
	end
	self:SetHighlight(nil)
	self:SetFar(false)
	if #list >= POOL_LIMIT then
		self.Model:Destroy()
		return
	end
	table.insert(list, self)
	self.Model.Parent = nil
end

-- Far away: details that would be smaller than a pixel or two rest. They return before it could be noticed.
function GooberRig:SetFar(far: boolean)
	if self.Far == far then
		return
	end
	self.Far = far
	self.LastRoot = nil -- the next pose has to place every part again
	for index in self.Small do
		self.Parts[index].LocalTransparencyModifier = if far then 1 else 0
	end
end

-- Particles and lights are worth their cost only where they can be seen.
function GooberRig:SetEffects(particles: boolean, lights: boolean)
	if self.ParticlesOn ~= particles then
		self.ParticlesOn = particles
		for _, emitter in self.Emitters do
			emitter.Enabled = particles
		end
	end
	if self.LightsOn ~= lights then
		self.LightsOn = lights
		for _, light in self.Lights do
			light.Enabled = lights
		end
	end
end

local sin, abs, rad = math.sin, math.abs, math.rad

-- Appends the CFrame of every part that has to move to `parts` / `cframes`. Returns how many were added.
function GooberRig:Pose(root: CFrame, clock: number, parts: { BasePart }, cframes: { CFrame }): number
	local t = clock + self.Phase
	local bones = self.Bones
	for _, bone in bones do
		local x, y, z, rx, ry, rz = 0, 0, 0, 0, 0, 0
		local sx, sy = 1, 1
		for _, anim in bone.Anims do
			local kind, amount, speed, phase = anim[1], anim[2], anim[3], anim[4]
			if kind == "bob" then
				y += amount * sin(t * speed + phase)
			elseif kind == "hop" then
				y += amount * abs(sin(t * speed + phase))
			elseif kind == "swayX" then
				rx += rad(amount) * sin(t * speed + phase)
			elseif kind == "swayY" then
				ry += rad(amount) * sin(t * speed + phase)
			elseif kind == "swayZ" then
				rz += rad(amount) * sin(t * speed + phase)
			elseif kind == "spinX" then
				rx += t * speed
			elseif kind == "spinY" then
				ry += t * speed
			elseif kind == "spinZ" then
				rz += t * speed
			elseif kind == "moveX" then
				x += amount * sin(t * speed + phase)
			elseif kind == "moveZ" then
				z += amount * sin(t * speed + phase)
			elseif kind == "squash" then
				local s = amount * sin(t * speed + phase)
				sy += s
				sx -= s * 0.6
			elseif kind == "pulse" then
				local s = 1 - amount + amount * sin(t * speed + phase)
				sx, sy = s, s
			elseif kind == "rise" then
				local f = (t * speed + phase) % 1
				y += amount * f
				local s = 1 - f * 0.7
				sx, sy = s, s
			end
		end
		local parent = bones[bone.Parent]
		bone.World = (if parent then parent.World else root)
			* CFrame.new(bone.Rest.X + x, bone.Rest.Y + y, bone.Rest.Z + z)
			* CFrame.Angles(rx, ry, rz)
		bone.Stretch = Vector3.new(sx, sy, sx)
	end

	-- parts of static bones are already in place while the Goober stands still
	local stationary = self.LastRoot == root
	self.LastRoot = root

	local index = #parts
	local before = index
	local boneIndex, offsets, meshes = self.BoneIndex, self.Offsets, self.Meshes
	local far, small = self.Far, self.Small
	for i, part in self.Parts do
		local bone = bones[boneIndex[i]]
		if stationary and bone.Static or far and small[i] then
			continue
		end
		index += 1
		parts[index] = part
		if bone.Scaled then
			local stretch = bone.Stretch
			cframes[index] = bone.World * (CFrame.new(self.Positions[i] * stretch) * self.Rotations[i])
			if meshes[i] then
				meshes[i].Scale = stretch
			end
		else
			cframes[index] = bone.World * offsets[i]
		end
	end
	if not stationary then
		index += 1
		parts[index] = self.Root
		cframes[index] = root
	end
	return index - before
end

-- Blinking and rainbow shimmer; called a few times per second for Goobers near the camera.
function GooberRig:Tick(clock: number)
	if self.Blinking then
		self.Blinking = false
		for _, lid in self.Lids do
			lid.Transparency = 1
		end
	elseif clock >= self.NextBlink then
		self.Blinking = true
		self.NextBlink = clock + 2 + math.random() * 4
		for _, lid in self.Lids do
			lid.Transparency = 0
		end
	end
	if self.Variant == "Rainbow" then
		for i, part in self.Skin do
			part.Color = Color3.fromHSV((clock * 0.18 + i / #self.Skin) % 1, 0.62, 1)
		end
	end
end

function GooberRig:SetHighlight(color: Color3?)
	local highlight = self.Highlight
	if not color then
		if highlight then
			highlight:Destroy()
			self.Highlight = nil
		end
		return
	end
	if not highlight then
		highlight = Instance.new("Highlight")
		highlight.FillTransparency = 0.75
		highlight.OutlineTransparency = 0
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = self.Model
		self.Highlight = highlight
	end
	highlight.FillColor = color
	highlight.OutlineColor = color
end

return GooberRig
