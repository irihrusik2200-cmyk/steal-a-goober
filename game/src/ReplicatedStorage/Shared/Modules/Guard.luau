-- Runs one step of a longer job. An error is reported, but the steps after it still happen: a problem with one
-- player must never stop the save of another one.
local lastWarning: { [string]: number } = {}

return function(label: string, fn: (...any) -> ...any, ...: any): boolean
	local ok, message = pcall(fn, ...)
	if not ok and os.clock() - (lastWarning[label] or -10) > 5 then
		lastWarning[label] = os.clock()
		warn(`[{label}] {message}`)
	end
	return ok
end
