-- Localisation. Labels remember their key in an attribute, so switching the language updates everything at once.
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureData = require(Shared.CreatureData)
local Format = require(Shared.Modules.Format)
local Strings = require(Shared.Modules.Strings)
local Theme = require(script.Parent.Parent.UI.Theme)

local I18n = { Language = "en" }

local listeners: { () -> () } = {}
local dynamic: { [string]: any } = {} -- parameters of bound labels, keyed by id
local nextBinding = 0

function I18n.Creature(id: string): string
	local entry = CreatureData.Get(id)
	return if entry then entry.Name[I18n.Language] or entry.Name.en else id
end

local function fill(text: string, params: { [string]: any }): string
	return (string.gsub(text, "{(%w+)}", function(name)
		local value = params[name]
		if value == nil then
			return ""
		elseif name == "creature" then
			return I18n.Creature(value)
		elseif name == "track" then
			return I18n.T("track." .. value)
		elseif name == "amount" then
			return Format.Number(value)
		elseif name == "time" then
			return Format.Time(value)
		end
		return tostring(value)
	end))
end

function I18n.T(key: string, params: { [string]: any }?): string
	local entry = Strings[key]
	if not entry then
		return key
	end
	local text = entry[I18n.Language] or entry.en
	return if params then fill(text, params) else text
end

function I18n.Has(key: string): boolean
	return Strings[key] ~= nil
end

local function apply(label: any)
	label.Text = I18n.T(label:GetAttribute("TextKey"), dynamic[label:GetAttribute("TextParams") or ""])
	label.FontFace = Theme.Fonts[I18n.Language]
end

-- Gives a label a translated text that survives language changes.
function I18n.Bind(label: any, key: string, params: { [string]: any }?)
	label:SetAttribute("TextKey", key)
	if params then
		local id = label:GetAttribute("TextParams")
		if not id then
			nextBinding += 1
			id = tostring(nextBinding)
			label:SetAttribute("TextParams", id)
			label.Destroying:Connect(function()
				dynamic[id] = nil
			end)
		end
		dynamic[id] = params
	end
	apply(label)
	return label
end

-- Returns a function that removes the listener again.
function I18n.OnChange(callback: () -> ()): () -> ()
	table.insert(listeners, callback)
	return function()
		local index = table.find(listeners, callback)
		if index then
			table.remove(listeners, index)
		end
	end
end

function I18n.Resolve(setting: any): string
	if setting == "en" or setting == "ru" then
		return setting
	end
	local locale = string.lower(LocalizationService.RobloxLocaleId)
	return if string.sub(locale, 1, 2) == "ru" then "ru" else "en"
end

function I18n.Set(language: string)
	if language == I18n.Language then
		return
	end
	I18n.Language = language
	for _, root in { Players.LocalPlayer:WaitForChild("PlayerGui"), workspace } do
		for _, object in root:GetDescendants() do
			if (object:IsA("TextLabel") or object:IsA("TextButton")) and object:GetAttribute("TextKey") then
				apply(object)
			end
		end
	end
	for _, callback in listeners do
		task.spawn(callback)
	end
end

return I18n
