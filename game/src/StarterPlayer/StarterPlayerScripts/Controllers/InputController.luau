-- Hammer, shield and home shortcuts for keyboard, mouse and HUD buttons.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Sounds = require(script.Parent.SoundController)
local State = require(script.Parent.State)

local InputController = {}

local player = Players.LocalPlayer
local lastSwing = 0
local COOLDOWN = 0.8

-- The default Animate script plays its slash animation when it finds this value inside the tool.
local function slash(tool: Instance)
	local value = Instance.new("StringValue")
	value.Name = "toolanim"
	value.Value = "Slash"
	value.Parent = tool
	task.delay(0.6, value.Destroy, value)
end

function InputController.Bonk()
	if os.clock() - lastSwing < COOLDOWN or State.Get("Carrying", "") ~= "" then
		return
	end
	lastSwing = os.clock()
	local swing = lastSwing
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	local tool = character:FindFirstChild("SqueakyHammer")
	if not tool then
		local backpack = player:FindFirstChildOfClass("Backpack")
		tool = backpack and backpack:FindFirstChild("SqueakyHammer")
		if tool then
			humanoid:EquipTool(tool)
		end
	end
	if tool then
		slash(tool)
	end
	Sounds.Play("Swing")
	task.spawn(State.Request, "Bonk")
	-- put the hammer away when nothing happens for a while
	task.delay(5, function()
		if lastSwing == swing and humanoid.Parent and humanoid.Health > 0 then
			humanoid:UnequipTools()
		end
	end)
end

function InputController.Home()
	if State.Request("GoHome") then
		Sounds.Play("Open")
	end
end

function InputController.Lock()
	State.Request("LockBase")
end

function InputController.Start()
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonR2 then
			InputController.Bonk()
		elseif input.KeyCode == Enum.KeyCode.L then
			InputController.Lock()
		elseif input.KeyCode == Enum.KeyCode.H then
			InputController.Home()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			local character = player.Character
			if character and character:FindFirstChild("SqueakyHammer") then
				InputController.Bonk()
			end
		end
	end)
end

return InputController
