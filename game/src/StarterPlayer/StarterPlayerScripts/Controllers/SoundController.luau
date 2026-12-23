--[[
	Sound without external assets: only files that ship with every Roblox client (rbxasset://sounds/...).
	One soft "boop" (about 390 Hz) is re-pitched into jingles and a quiet background melody.
]]
local SoundService = game:GetService("SoundService")

local SoundController = {}

local BOOP = "rbxasset://sounds/volume_slider.ogg"
local BOOP_PITCH = 390

-- each step: { sound, playback speed, volume, delay }
local LIBRARY = {
	Click = { { BOOP, 1.7, 0.35, 0 } },
	Open = { { BOOP, 1.2, 0.35, 0 }, { BOOP, 1.6, 0.35, 0.06 } },
	Error = { { BOOP, 0.62, 0.7, 0 }, { BOOP, 0.5, 0.7, 0.11 } },
	Coin = { { BOOP, 2.6, 0.16, 0 } },
	Buy = { { BOOP, 1.34, 0.6, 0 }, { BOOP, 1.68, 0.6, 0.07 }, { BOOP, 2.0, 0.6, 0.14 } },
	Sell = { { BOOP, 2.0, 0.5, 0 }, { BOOP, 1.5, 0.5, 0.08 } },
	Quest = { { BOOP, 1.34, 0.6, 0 }, { BOOP, 1.68, 0.6, 0.09 }, { BOOP, 2.0, 0.6, 0.18 }, { BOOP, 2.68, 0.7, 0.3 } },
	Discover = { { BOOP, 1, 0.6, 0 }, { BOOP, 1.34, 0.6, 0.1 }, { BOOP, 1.5, 0.6, 0.2 }, { BOOP, 2, 0.8, 0.34 }, { BOOP, 2.68, 0.5, 0.36 } },
	StealStart = { { "rbxasset://sounds/action_get_up.mp3", 1.3, 1, 0 }, { BOOP, 0.9, 0.6, 0.05 } },
	Alarm = { { BOOP, 1.9, 0.9, 0 }, { BOOP, 1.4, 0.9, 0.14 }, { BOOP, 1.9, 0.9, 0.28 }, { BOOP, 1.4, 0.9, 0.42 } },
	StealSuccess = { { BOOP, 1.34, 0.8, 0 }, { BOOP, 1.68, 0.8, 0.1 }, { BOOP, 2, 0.8, 0.2 }, { BOOP, 2.68, 0.9, 0.32 }, { BOOP, 3.36, 0.6, 0.46 } },
	StealFail = { { BOOP, 1.2, 0.7, 0 }, { BOOP, 0.9, 0.7, 0.13 }, { BOOP, 0.67, 0.8, 0.27 } },
	Bonk = { { "rbxasset://sounds/action_jump_land.mp3", 1.5, 1.6, 0 }, { BOOP, 0.75, 0.9, 0 } },
	Swing = { { "rbxasset://sounds/action_jump.mp3", 1.7, 0.9, 0 } },
	Shield = { { BOOP, 0.67, 0.7, 0 }, { BOOP, 1, 0.7, 0.08 }, { BOOP, 1.34, 0.7, 0.16 }, { BOOP, 2, 0.5, 0.24 } },
	Upgrade = { { "rbxasset://sounds/action_jump_land.mp3", 0.9, 0.9, 0 }, { BOOP, 1, 0.7, 0.05 }, { BOOP, 1.5, 0.7, 0.14 }, { BOOP, 2, 0.8, 0.24 } },
	Event = { { BOOP, 1, 0.8, 0 }, { BOOP, 1.34, 0.8, 0.12 }, { BOOP, 1.68, 0.8, 0.24 }, { BOOP, 2, 0.9, 0.4 }, { BOOP, 1.34, 0.7, 0.4 } },
	Rebirth = { { "rbxasset://sounds/impact_explosion_03.mp3", 1.8, 0.35, 0 }, { BOOP, 1, 0.8, 0.1 }, { BOOP, 1.5, 0.8, 0.22 }, { BOOP, 2, 0.8, 0.34 }, { BOOP, 3, 0.8, 0.5 } },
	Food = { { BOOP, 2.2, 0.4, 0 }, { BOOP, 2.8, 0.4, 0.05 } },
	Boing = { { "rbxasset://sounds/action_jump.mp3", 0.9, 1.4, 0 }, { BOOP, 0.8, 0.6, 0 }, { BOOP, 1.3, 0.6, 0.08 } },
}

local effects = Instance.new("SoundGroup")
effects.Name = "Effects"
effects.Parent = SoundService
local music = Instance.new("SoundGroup")
music.Name = "Music"
music.Volume = 0.5
music.Parent = SoundService

-- small pool, sounds are recycled instead of being created for every note
local pool: { Sound } = {}
local cursor = 0
for _ = 1, 18 do
	local sound = Instance.new("Sound")
	sound.Parent = effects
	table.insert(pool, sound)
end

local function note(id: string, speed: number, volume: number, group: SoundGroup)
	cursor = cursor % #pool + 1
	local sound = pool[cursor]
	sound:Stop()
	sound.SoundId = id
	sound.PlaybackSpeed = speed
	sound.Volume = volume
	sound.SoundGroup = group
	sound:Play()
end

function SoundController.Play(name: string, pitch: number?)
	local steps = LIBRARY[name]
	if not steps or effects.Volume == 0 then
		return
	end
	for _, step in steps do
		local function play()
			note(step[1], step[2] * (pitch or 1), step[3], effects)
		end
		if step[4] > 0 then
			task.delay(step[4], play)
		else
			play()
		end
	end
end

function SoundController.SetEnabled(kind: string, enabled: boolean)
	if kind == "Sfx" then
		effects.Volume = if enabled then 1 else 0
	else
		music.Volume = if enabled then 0.5 else 0
	end
end

-- A gentle marimba loop in C major pentatonic: 0 = rest, numbers are semitones above C4.
local MELODY = {
	{ 12, 0, 16, 0, 19, 0, 16, 14, 12, 0, 7, 0, 9, 0, 12, 0 },
	{ 14, 0, 16, 0, 19, 0, 21, 19, 16, 0, 14, 0, 12, 0, 0, 0 },
	{ 9, 0, 12, 0, 16, 0, 14, 12, 9, 0, 7, 0, 9, 0, 12, 0 },
	{ 14, 0, 12, 0, 14, 0, 16, 19, 14, 0, 12, 0, 12, 0, 0, 0 },
}
local BASS = { { 0, 7 }, { -5, 2 }, { -3, 4 }, { -7, -5 } }

local function frequency(semitone: number): number
	return 261.63 * 2 ^ (semitone / 12)
end

function SoundController.Start()
	task.spawn(function()
		local bar = 0
		while true do
			if music.Volume == 0 then
				task.wait(1)
				continue
			end
			local index = bar % #MELODY + 1
			-- every second pass is quieter and thinner, so the loop never gets tiring
			local calm = (bar // #MELODY) % 2 == 1
			for step = 1, 16 do
				local pitch = MELODY[index][step]
				if pitch ~= 0 and not (calm and step % 4 ~= 1) then
					note(BOOP, frequency(pitch) / BOOP_PITCH, 0.2, music)
				end
				if step == 1 or step == 9 then
					note(BOOP, frequency(BASS[index][if step == 1 then 1 else 2] - 12) / BOOP_PITCH, 0.32, music)
				end
				task.wait(0.21)
			end
			bar += 1
			if bar % 8 == 0 then
				task.wait(3)
			end
		end
	end)
end

return SoundController
