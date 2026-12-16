-- Loads modules from shared.lua files and dispatches their registered events.
moduleRegistry = {}
commandRegistry = {}
eventRegistry = {}

local handledEvents = {
	["sec"] = true,
	["min"] = true,
	["messageCreate"] = true,
	["preMessageCreate"] = true,
	["ready"] = true
}

local function loadModule(modulePath)
	local sharedPath = modulePath .. "/shared.lua"
	local file, err = io.open(sharedPath, "r")
	if not file then
		logger:log(2, "Couldn't open " .. sharedPath .. " | " .. err)
		return nil
	end

	local content = file:read("*a")
	file:close()
	local chunk, err = load(content, sharedPath)
	if not chunk then
		logger:log(1, "Error loading " .. sharedPath .. " | " .. err)
		return nil
	end

	local ok, module = safeCall(chunk)
	if not ok then
		logger:log(1, "Error executing " .. sharedPath .. " | " .. module)
		return nil
	end
	return module
end

local function runModuleEvent(eventStr, ...)
	if not eventRegistry[eventStr] then return end
	for _, event in pairs(eventRegistry[eventStr]) do
		local func = event.func
		if func and isfunction(func) then
			util:SetCurrentModule(event.module)
			func(...)
			util:ResetCurrentModule()
		end
	end
end

local function loadModules(modulePath)
	fs.readdir(modulePath, function(err, potentialModules)
		if err then
			logger:log(1, err)
			return
		end

		for _, name in ipairs(potentialModules) do
			local path = modulePath .. "/" .. name
			util:SetCurrentModule(name)
			local module = loadModule(path)
			if module then
				moduleRegistry[name] = module
				if module.init and isfunction(module.init) then module.init() end
				if module.commands then
					for cmd, data in pairs(module.commands) do
						if not commandRegistry[cmd] then
							data.module = name
							commandRegistry[cmd] = data
						else
							logger:log(1, "[" .. name .. "] - Trying to register a command thats the same as another! " .. (tostring(cmd) or tostring(data) or "ERR"))
						end
					end
				end

				local events = module.event or module.events
				if events then
					for event, func in pairs(events) do
						if not eventRegistry[event] then eventRegistry[event] = {} end
						table.insert(eventRegistry[event], { module = name, func = func })
					end
				end

				if module.util then
					for key, data in pairs(module.util) do
						if not util[key] then
							util[key] = data
						else
							logger:log(1, "[" .. name .. "] - Trying to register a utility var with the same key as another! " .. (tostring(key) or tostring(data) or "ERR"))
						end
					end
				end
			end
		end

		for event, eventDatum in pairs(eventRegistry) do
			if not handledEvents[event] then
				for key, datum in pairs(eventDatum) do
					if key == "module" then
						-- continue
					elseif type(datum) == "table" then
						logger:log(4, "Unhandled Event: " .. datum.module .. " - " .. event .. ". Making a function for it..")
						local func = function(...) runModuleEvent(event, ...) end
						client:on(event, func)
						handledEvents[event] = true
					end
				end
			end
		end
		util:ResetCurrentModule()
	end)
end

return {
	moduleRegistry = moduleRegistry,
	commandRegistry = commandRegistry,
	load = loadModules,
	runEvent = runModuleEvent
}
