-- Look of the whole interface: candy colours, thick ink outlines, round corners.
local Theme = {}

Theme.Ink = Color3.fromRGB(44, 26, 84)
Theme.White = Color3.fromRGB(255, 255, 255)
Theme.Paper = Color3.fromRGB(255, 251, 243)
Theme.Lilac = Color3.fromRGB(236, 226, 255)
Theme.Mist = Color3.fromRGB(205, 190, 240)
Theme.Muted = Color3.fromRGB(122, 104, 168)

Theme.Purple = Color3.fromRGB(140, 82, 255)
Theme.Pink = Color3.fromRGB(255, 96, 170)
Theme.Blue = Color3.fromRGB(62, 168, 255)
Theme.Green = Color3.fromRGB(78, 208, 92)
Theme.Yellow = Color3.fromRGB(255, 206, 52)
Theme.Orange = Color3.fromRGB(255, 148, 50)
Theme.Red = Color3.fromRGB(255, 78, 100)
Theme.Gray = Color3.fromRGB(170, 164, 190)

Theme.Kinds = {
	info = { Color = Theme.Blue, Icon = "💡" },
	success = { Color = Theme.Green, Icon = "✨" },
	warning = { Color = Theme.Orange, Icon = "❗" },
	danger = { Color = Theme.Red, Icon = "🚨" },
	steal = { Color = Theme.Purple, Icon = "🏃" },
	quest = { Color = Theme.Yellow, Icon = "⭐" },
}

-- Fredoka has no Cyrillic glyphs, Montserrat Black ships with the client and does.
Theme.NumberFont = Font.new("rbxasset://fonts/families/FredokaOne.json")
Theme.Fonts = {
	en = Theme.NumberFont,
	ru = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy),
}

function Theme.Darker(color: Color3, amount: number?): Color3
	return color:Lerp(Theme.Ink, amount or 0.32)
end

function Theme.Lighter(color: Color3, amount: number?): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount or 0.28)
end

return Theme
