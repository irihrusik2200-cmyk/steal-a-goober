-- Tiny declarative helper: Create("Frame", { Size = ... }, { child, child })
return function(className: string, properties: { [string]: any }?, children: { any }?): any
	local instance: any = Instance.new(className)
	local parent = nil
	if properties then
		for name, value in properties do
			if name == "Parent" then
				parent = value
			else
				instance[name] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	-- parent last: the engine only has to process the finished tree once
	if parent then
		instance.Parent = parent
	end
	return instance
end
