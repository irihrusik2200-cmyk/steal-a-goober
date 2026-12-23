--[[
	STEAL A GOOBER – client entry point.
	The client draws and asks; every decision is made by the server.
]]
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Controllers = script.Parent:WaitForChild("Controllers")
local UI = script.Parent:WaitForChild("UI")

local Create = require(UI:WaitForChild("Create"))
local Theme = require(UI:WaitForChild("Theme"))
local I18n = require(Controllers:WaitForChild("I18n"))
local State = require(Controllers:WaitForChild("State"))

-- our own scoreboard and hammer button replace the default ones
task.spawn(function()
	for _, element in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.PlayerList } do
		for _ = 1, 20 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, element, false) then
				break
			end
			task.wait(0.5)
		end
	end
end)

local playerGui = player:WaitForChild("PlayerGui")

-- ───────────────────────────── title screen while the save loads
I18n.Language = I18n.Resolve("auto")
local splash = Create("ScreenGui", {
	Name = "Splash",
	ResetOnSpawn = false,
	DisplayOrder = 100,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	Parent = playerGui,
})
local backdrop = Create("Frame", {
	Size = UDim2.new(1, 0, 1, 200),
	Position = UDim2.fromOffset(0, -100),
	BackgroundColor3 = Theme.White,
	Parent = splash,
}, { Create("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(150, 96, 255), Color3.fromRGB(255, 110, 184)), Rotation = 70 }) })
local logo = Create("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.45),
	Size = UDim2.fromScale(0.8, 0.2),
	BackgroundTransparency = 1,
	Text = "STEAL A GOOBER",
	TextScaled = true,
	TextColor3 = Theme.Yellow,
	FontFace = Theme.NumberFont,
	Rotation = -3,
	Parent = backdrop,
}, { Create("UIStroke", { Thickness = 7, Color = Theme.Ink, LineJoinMode = Enum.LineJoinMode.Round }) })
local hint = Create("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.6),
	Size = UDim2.fromScale(0.6, 0.05),
	BackgroundTransparency = 1,
	Text = I18n.T("hud.loading"),
	TextScaled = true,
	TextColor3 = Theme.White,
	FontFace = Theme.Fonts[I18n.Language],
	Parent = backdrop,
})
TweenService:Create(logo, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 3 }):Play()

while not player:GetAttribute("Ready") do
	task.wait(0.1)
end
I18n.Language = I18n.Resolve(State.Get("SettingLanguage"))

-- StarterGui.MainUI arrives together with the first character
local gui = playerGui:WaitForChild("MainUI", 20) :: ScreenGui
	or Create("ScreenGui", { Name = "MainUI", ResetOnSpawn = false, Parent = playerGui })
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- ───────────────────────────── start everything
local Responsive = require(UI.Responsive)
local Windows = require(UI.Windows)
local Notifications = require(UI.Notifications)
local HUD = require(UI.HUD)
local BaseController = require(Controllers.BaseController)
local CreatureController = require(Controllers.CreatureController)
local EffectController = require(Controllers.EffectController)
local GuideController = require(Controllers.GuideController)
local InputController = require(Controllers.InputController)
local PromptController = require(Controllers.PromptController)
local SoundController = require(Controllers.SoundController)
local WorldController = require(Controllers.WorldController)

Responsive.Start()
Notifications.Start(gui)
Windows.Start(gui)
HUD.Start(gui, Windows.Open)
BaseController.OpenWindow = Windows.Open
WorldController.OpenWindow = Windows.Open

PromptController.Start()
CreatureController.Start()
EffectController.Start(CreatureController)
BaseController.Start()
WorldController.Start()
InputController.Start()
GuideController.Start()
SoundController.Start()

-- ───────────────────────────── settings
-- Three independent graphics switches: "Low detail" (distant Goobers and decorations update less often and labels
-- end earlier), "Particles & lights" and "Shadows". On top of that the game adapts by itself to slow frames.
local tooSlow = false
local function applySettings()
	SoundController.SetEnabled("Music", State.Get("SettingMusic", true))
	SoundController.SetEnabled("Sfx", State.Get("SettingSfx", true))
	CreatureController.SetLabels(State.Get("SettingLabels", true))
	local low = State.Get("SettingLowGraphics", false)
	local effects = State.Get("SettingEffects", true)
	CreatureController.SetLowGraphics(low)
	CreatureController.SetEffects(effects)
	EffectController.LowGraphics = low
	EffectController.Effects = effects
	WorldController.LowGraphics = low
	WorldController.Effects = effects
	Lighting.GlobalShadows = State.Get("SettingShadows", true) and not tooSlow
	I18n.Set(I18n.Resolve(State.Get("SettingLanguage")))
end
State.Watch({
	"SettingMusic", "SettingSfx", "SettingLabels", "SettingLowGraphics", "SettingEffects", "SettingShadows", "SettingLanguage",
}, applySettings)

CreatureController.OnStruggle = function()
	-- the device stays slow although distant animation is already at its minimum
	if Lighting.GlobalShadows then
		tooSlow = true
		applySettings()
		Notifications.Toast(I18n.T("hud.autoShadows"), "info", 6)
	end
end

-- ───────────────────────────── reveal the world
local fade = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
TweenService:Create(backdrop, fade, { BackgroundTransparency = 1 }):Play()
TweenService:Create(logo, fade, { TextTransparency = 1 }):Play()
TweenService:Create(hint, fade, { TextTransparency = 1 }):Play()
TweenService:Create((logo :: any).UIStroke, fade, { Transparency = 1 }):Play()
task.delay(0.6, splash.Destroy, splash)

if State.Get("Temporary") then
	task.delay(1.2, Notifications.Toast, I18n.T("hud.temporary"), "warning", 10)
elseif State.Get("QuestIndex", 1) == 1 then
	task.delay(1.2, Notifications.Toast, I18n.T("hud.start"), "quest", 6)
end
