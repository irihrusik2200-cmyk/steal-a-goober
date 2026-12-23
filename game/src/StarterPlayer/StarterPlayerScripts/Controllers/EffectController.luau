-- Particles, floating texts and reactions to server effects. Purely cosmetic.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureData = require(Shared.CreatureData)
local Format = require(Shared.Modules.Format)
local RarityConfig = require(Shared.Configs.RarityConfig)

local Create = require(script.Parent.Parent.UI.Create)
local Sounds = require(script.Parent.SoundController)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Parent.UI.Theme)

local EffectController = {
	LowGraphics = false,
	Effects = true, -- setting "Particles & lights"
	Banner = nil, -- set by the UI: function(textKey, params, color, icon)
	OnTheft = nil, -- set by the HUD: function(active, creatureId, thiefName)
}

local player = Players.LocalPlayer
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

-- One-shot cloud of sparkles.
function EffectController.Burst(at: CFrame | Vector3, color: Color3 | ColorSequence, count: number, speed: number?)
	if not EffectController.Effects then
		return
	end
	if EffectController.LowGraphics then
		count = math.ceil(count / 3)
	end
	local position = if typeof(at) == "CFrame" then at.Position else at
	local attachment = Create("Attachment", { Position = position })
	local emitter = Create("ParticleEmitter", {
		Texture = SPARKLE,
		Color = if typeof(color) == "Color3" then ColorSequence.new(color) else color,
		LightEmission = 0.7,
		Lifetime = NumberRange.new(0.6, 1.2),
		Speed = NumberRange.new((speed or 14) * 0.5, speed or 14),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -14, 0),
		Drag = 2,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-180, 180),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(0.25, 1.5),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new(0, 0.4),
		Rate = 0,
		Parent = attachment,
	})
	attachment.Parent = workspace.Terrain
	emitter:Emit(count)
	task.delay(1.6, attachment.Destroy, attachment)
end

local CONFETTI = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 120)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 210, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 230, 120)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 190, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)),
})
EffectController.Confetti = CONFETTI

-- Text that jumps up in the world ("+25", "BONK!").
local alive = 0
function EffectController.FloatText(position: Vector3, text: string, color: Color3, size: number?)
	if alive > 14 then
		return
	end
	alive += 1
	local scale = size or 1
	local attachment = Create("Attachment", { Position = position, Parent = workspace.Terrain })
	local label = Create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = text,
		TextScaled = true,
		TextColor3 = color,
		FontFace = Theme.NumberFont,
	}, { Create("UIStroke", { Thickness = 2.5, Color = Theme.Ink, LineJoinMode = Enum.LineJoinMode.Round }) })
	local gui = Create("BillboardGui", {
		Adornee = attachment,
		Size = UDim2.fromScale(5 * scale, 1.7 * scale),
		LightInfluence = 0,
		AlwaysOnTop = true,
		MaxDistance = 110,
		Parent = attachment,
	}, { label })
	local info = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffsetWorldSpace = Vector3.new(0, 4.2 * scale, 0) }):Play()
	local fade = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.75)
	TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(label.UIStroke, fade, { Transparency = 1 }):Play()
	task.delay(1.2, function()
		attachment:Destroy()
		alive -= 1
	end)
end

function EffectController.CoinText(position: Vector3, amount: number)
	if amount >= 0.05 then
		EffectController.FloatText(position, "+" .. Format.Number(amount), Theme.Yellow, 0.9)
	end
end

local function baseOrigin(index: any): CFrame?
	local base = workspace.Bases:FindFirstChild("Base" .. tostring(index))
	local origin = base and base:FindFirstChild("Origin")
	return if origin then origin.CFrame else nil
end

local function banner(key: string, params: any, color: Color3, icon: string)
	if EffectController.Banner then
		EffectController.Banner(key, params, color, icon)
	end
end

-- ───────────────────────────── server effects
local HANDLERS = {}

function HANDLERS.Purchase(data)
	local entry = CreatureData.Get(data.Creature)
	if not entry then
		return
	end
	local rarity = RarityConfig.Rarities[entry.Rarity]
	EffectController.Burst(data.Position + Vector3.new(0, 3, 0), rarity.Color, 10 + rarity.Index * 6)
	if data.UserId == player.UserId then
		Sounds.Play("Buy", 0.9 + rarity.Index * 0.06)
	end
end

function HANDLERS.StealStart(data)
	if data.Thief == player.UserId then
		Sounds.Play("StealStart")
	elseif data.Owner == player.UserId then
		Sounds.Play("Alarm")
		local thief = Players:GetPlayerByUserId(data.Thief)
		if EffectController.OnTheft then
			EffectController.OnTheft(true, data.Creature, thief and thief.DisplayName or "?")
		end
	end
end

function HANDLERS.StealEnd(data)
	if data.Owner == player.UserId and EffectController.OnTheft then
		EffectController.OnTheft(false)
	end
	if not data.Success then
		if data.Thief == player.UserId then
			Sounds.Play("StealFail")
		end
		return
	end
	local origin = baseOrigin(data.Base)
	if origin then
		EffectController.Burst(origin * CFrame.new(0, 8, -8), CONFETTI, 45, 26)
	end
	if data.Thief == player.UserId then
		Sounds.Play("StealSuccess")
		banner("banner.stealSuccess", nil, Theme.Purple, "🏆")
	end
end

function HANDLERS.LegendarySpawn(data)
	Sounds.Play("Event", 1.2)
	banner("banner.legendary", nil, RarityConfig.Rarities.Legendary.Color, "👑")
	EffectController.Burst(Vector3.new(4, 9, -34), CONFETTI, 60, 30)
end

function HANDLERS.Lock(_data) end -- the shield itself reacts to the base attribute

function HANDLERS.Upgrade(data)
	local origin = baseOrigin(data.Base)
	if origin then
		EffectController.Burst(origin * CFrame.new(0, 9, 4), Theme.Yellow, 40, 28)
	end
	if data.UserId == player.UserId then
		Sounds.Play("Upgrade")
	end
end

function HANDLERS.Rebirth(data)
	local origin = baseOrigin(data.Base)
	if origin then
		for index = 0, 4 do
			task.delay(index * 0.28, EffectController.Burst, origin * CFrame.new((index - 2) * 9, 16 + index % 2 * 7, 4), CONFETTI, 40, 32)
		end
	end
	Sounds.Play("Rebirth")
	banner("banner.rebirth", { name = data.Name }, Theme.Orange, "🌟")
end

function HANDLERS.Bonk(data)
	EffectController.FloatText(data.Position + Vector3.new(0, 3, 0), "BONK!", Color3.fromRGB(255, 226, 90), 1.6)
	EffectController.Burst(data.Position + Vector3.new(0, 2.5, 0), Theme.Yellow, 14, 18)
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - data.Position).Magnitude < 70 then
		Sounds.Play("Bonk")
	end
end

function HANDLERS.Food(data)
	EffectController.Burst(data.Position + Vector3.new(0, 1.5, 0), Theme.Green, 8, 12)
	if data.UserId == player.UserId then
		EffectController.CoinText(data.Position + Vector3.new(0, 3, 0), data.Amount)
		Sounds.Play("Food")
	end
end

function EffectController.On(name: string, handler: (data: any) -> ())
	local previous = HANDLERS[name]
	HANDLERS[name] = function(data)
		if previous then
			previous(data)
		end
		handler(data)
	end
end

-- ───────────────────────────── passive income popups above the own Goobers
function EffectController.Start(creatures: any)
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remotes.Effect.OnClientEvent:Connect(function(name, data)
		local handler = HANDLERS[name]
		if handler then
			handler(data)
		end
	end)

	creatures.OnLanded = function(view)
		EffectController.Burst(view.CFrame.Position + Vector3.new(0, 2, 0), Theme.White, 12, 14)
	end

	remotes.Knockback.OnClientEvent:Connect(function(velocity)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and typeof(velocity) == "Vector3" then
			root.AssemblyLinearVelocity = velocity
			humanoid:ChangeState(Enum.HumanoidStateType.FallingDown)
			task.delay(0.9, function()
				if humanoid.Parent and humanoid.Health > 0 then
					humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
				end
			end)
		end
	end)

	local INTERVAL = 3
	task.spawn(function()
		while true do
			task.wait(INTERVAL)
			local own = State.BaseModel()
			local camera = workspace.CurrentCamera
			if own and camera then
				local delay = 0
				for _, view in creatures.Views do
					if view.Base == own and view.State == "Idle" and not view.Blend and view.Income then
						local position = view.CFrame.Position + Vector3.new(0, view.Rig.Height * 0.8, 0)
						if (position - camera.CFrame.Position).Magnitude < 75 and delay < 2 then
							task.delay(delay, EffectController.CoinText, position, view.Income * INTERVAL)
							delay += 0.17
						end
					end
				end
				if delay > 0 then
					Sounds.Play("Coin")
				end
			end
		end
	end)
end

return EffectController
