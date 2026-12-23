--[[
	Shows children where to go without any reading: a bouncing arrow above the goal and moving footprints of light.
	Active during the first quests and always while running home with a stolen Goober.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CreatureController = require(script.Parent.CreatureController)
local State = require(script.Parent.State)

local GuideController = {}

local player = Players.LocalPlayer
local assets = ReplicatedStorage:WaitForChild("Assets")
local STEPS = 9
local SPACING = 4.2
local FAR = CFrame.new(0, 3000, 0)

local function nearest(root: BasePart, filter: (view: any) -> boolean): Vector3?
	local best, bestDistance = nil, math.huge
	for _, view in CreatureController.Views do
		if filter(view) then
			local distance = (view.CFrame.Position - root.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = view.CFrame.Position + Vector3.new(0, view.Rig.Height + 5.4, 0), distance
			end
		end
	end
	return best
end

local function goal(root: BasePart): Vector3?
	local base: any = State.BaseModel()
	if not base then
		return nil
	end
	if State.Get("Carrying", "") ~= "" then
		local originPart = base:FindFirstChild("Origin") :: BasePart?
		return if originPart then (originPart.CFrame * CFrame.new(0, 9, -14)).Position else nil
	end
	local target = State.Get("QuestTarget", "")
	if target == "Conveyor" then
		local coins = State.Get("Coins", 0)
		return nearest(root, function(view)
			return view.Kind == "Belt" and view.Price <= coins
		end)
	elseif target == "Lock" then
		local button = base.LockButton:FindFirstChild("Button", true)
		return if button then button.Position + Vector3.new(0, 6.5, 0) else nil
	elseif target == "Terminal" then
		local screen = base.Terminal:FindFirstChild("Screen", true)
		return if screen then screen.Position + Vector3.new(0, 4.5, 0) else nil
	elseif target == "Rival" then
		return nearest(root, function(view)
			return view.Kind == "Base"
				and view.State == "Idle"
				and view.Base ~= base
				and (view.Base:GetAttribute("LockUntil") or 0) < State.Now()
		end)
	end
	return nil
end

function GuideController.Start()
	local arrow = assets:WaitForChild("GuideArrow"):Clone()
	arrow:PivotTo(FAR)
	arrow.Parent = workspace
	local trail = {}
	local shown = {}
	for index = 1, STEPS do
		local chevron = assets:WaitForChild("GuideChevron"):Clone()
		chevron:PivotTo(FAR)
		chevron.Parent = workspace
		trail[index] = chevron
	end

	local target: Vector3? = nil
	local smooth: Vector3? = nil
	local hidden = true
	task.spawn(function()
		while true do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			target = if root then goal(root) else nil
			task.wait(0.25)
		end
	end)

	RunService.PreRender:Connect(function(dt)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not target or not root then
			if not hidden then
				hidden = true
				smooth = nil
				arrow:PivotTo(FAR)
				for _, chevron in trail do
					chevron:PivotTo(FAR)
				end
			end
			return
		end
		hidden = false
		smooth = if smooth and (smooth - target).Magnitude < 30 then smooth:Lerp(target, math.min(1, dt * 8)) else target
		local t = os.clock()
		local point = smooth :: Vector3
		arrow:PivotTo(CFrame.new(point + Vector3.new(0, math.sin(t * 5) * 0.7, 0)) * CFrame.Angles(0, t * 2, 0))

		local start = Vector3.new(root.Position.X, 0, root.Position.Z)
		local finish = Vector3.new(point.X, 0, point.Z)
		local offset = finish - start
		local length = offset.Magnitude
		local floor = root.Position.Y - 2.6
		for index, chevron in trail do
			local along = 3 + ((index - 1) * SPACING + t * 7 % SPACING)
			if along < length - 3 then
				local position = start + offset.Unit * along + Vector3.new(0, floor, 0)
				chevron:PivotTo(CFrame.lookAt(position, position + offset.Unit))
				shown[index] = true
			elseif shown[index] then
				shown[index] = false
				chevron:PivotTo(FAR)
			end
		end
	end)
end

return GuideController
