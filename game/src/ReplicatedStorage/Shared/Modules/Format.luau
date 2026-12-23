-- Number and time formatting shared by HUD, billboards and server messages.
local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa" }

local function trim(text: string): string
	if string.find(text, ".", 1, true) then
		text = string.gsub(text, "0+$", "")
		text = string.gsub(text, "%.$", "")
	end
	return text
end

-- 950 -> "950", 1234 -> "1.23K", 45600 -> "45.6K". Always rounds down so prices never look cheaper than they are.
function Format.Number(value: number): string
	if value ~= value then
		return "0"
	end
	local sign = if value < 0 then "-" else ""
	value = math.abs(value)
	if value < 1000 then
		if value >= 100 or value % 1 < 0.05 then
			return sign .. tostring(math.floor(value + 0.0001))
		end
		return sign .. trim(string.format("%.1f", math.floor(value * 10) / 10))
	end
	local tier = 1
	while value >= 1000 and tier < #SUFFIXES do
		value /= 1000
		tier += 1
	end
	local digits = if value >= 100 then 0 elseif value >= 10 then 1 else 2
	local factor = 10 ^ digits
	return sign .. trim(string.format("%." .. digits .. "f", math.floor(value * factor + 1e-6) / factor)) .. SUFFIXES[tier]
end

function Format.Time(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return Format
