-- Registers the bot's message command handler using the shared module registries.
-- Requires bootstrap initialization and a module_loader instance.
local function parseArgsFromContent(content)
	local s = content:sub(2)
	local args = {}
	local i = 1
	while true do
		while i <= #s and s:sub(i, i):match("%s") do i = i + 1 end
		if i > #s then break end

		local c = s:sub(i, i)
		if c == '"' or c == "'" then
			local q = c
			i = i + 1
			local buf = {}
			while i <= #s do
				local ch = s:sub(i, i)
				if ch == "\\" and i < #s then
					i = i + 1
					table.insert(buf, s:sub(i, i))
					i = i + 1
				elseif ch == q then
					i = i + 1
					break
				else
					table.insert(buf, ch)
					i = i + 1
				end
			end
			table.insert(args, table.concat(buf))
		else
			local start = i
			while i <= #s and not s:sub(i, i):match("%s") do i = i + 1 end
			table.insert(args, s:sub(start, i - 1))
		end
	end
	return args
end

local function handleHelpCommand(message, args, moduleRegistry)
	local emoji1 = util:useEmoji("logoColonial64")
	local emoji2 = util:useEmoji("logoWarden64")
	local author = util:buildEmbedAuthor("Sent from: " .. util:getName(message.member), nil, message.author.avatarURL)
	if not args[2] then
		local payload = util:buildEmbedPayload(true, emoji1 .. " " .. client.user.name .. " - Available Modules! " .. emoji2, table.concat({
			"Type `" .. BOT_PREFIX .. "help [module]` for more info!",
			"-# I have a Github where my code is publicly shown [here](https://github.com/Umbriee/CAEF-Nexus) if you are curious about anything, or wish to give me feedback!",
			"-# Will delete message to keep channel clean " .. util:timeTill(120)
		}, "\n"), Color(114, 137, 218), {}, nil, nil, nil, author)

		for key, module in pairs(moduleRegistry) do
			local commandCount = 0
			for _ in pairs(module.commands) do commandCount = commandCount + 1 end

			if commandCount > 0 and not module.module.hidehelp then
				table.insert(payload.embed.fields, util:buildEmbedField(("`%shelp` `%s`"):format(BOT_PREFIX, key), ("%s, %s%s"):format(module.module.name, module.module.desc, module.module.version and ("\n-# - Version " .. module.module.version) or ""), false))
			end
		end
		message.channel:senddel(payload, 120)
	else
		local moduleName = args[2]:lower()
		if not moduleRegistry[moduleName] then
			message:replydel(("Module `%s` not found. Type `%shelp` for more info! Apologies!"):format(moduleName, BOT_PREFIX))
			util:addToDelete(message)
			return
		end

		local moduleData = moduleRegistry[moduleName]
		if moduleData.module.hidehelp then return end
		local payload = util:buildEmbedPayload(true, emoji1 .. " " .. moduleData.module.name .. " - Available Commands! " .. emoji2, table.concat({
			'`[field]` is required, `<field>` is optional. These are _linear_, so to build up you need the _previous values_ in your input.',
			'You can also include spaces in your command by sorrounding it in quotation marks "like so"',
			"-# Will delete message to clean channel " .. util:timeTill(120)
		}, "\n"), Color(114, 137, 218), {}, nil, nil, nil, author)

		for key, data in pairs(moduleData.commands) do
			if data.helper then
				table.insert(payload.embed.fields, util:buildEmbedField("`" .. BOT_PREFIX .. (data.name or tostring(key)) .. "`", table.concat({
					"- Usage: `" .. BOT_PREFIX .. data.helper .. "`",
					data.fields and ("-# - Expected Fields: " .. table.concat(data.fields, ", ")) or "",
					data.perms and ("-# - Needed Permissions: " .. table.concat(data.perms, ", ")) or ""
				}, "\n"), false))
			end
		end
		message.channel:senddel(payload, 120)
	end
	util:addToDelete(message)
end

local function scrubLogValue(value)
	value = tostring(value or "")
	return (value:gsub("%%", "%%%%"))
end

local function register(client, moduleLoader)
	local moduleRegistry = moduleLoader.moduleRegistry
	local commandRegistry = moduleLoader.commandRegistry

	client:on("messageCreate", function(message)
		moduleLoader.runEvent("preMessageCreate", message)
		if message.author.bot then return end
		if message.content:sub(1, 1) ~= BOT_PREFIX then return end
		if not message.guild then
			message:replyq("No guild found, assuming this is a DM environment?\nUntil I get more commands available in that field, nothing that I can do here.\nSorry!")
			return
		end

		local ok, err = safeCall(function()
			logger:log(4, ("Potential Command: [%s] %s: %s"):format(scrubLogValue(message.guild and message.guild.name or "DM"), scrubLogValue(util:getName(message.member)), scrubLogValue(message.content)))
			BOT_STORAGE[message.guild.id] = BOT_STORAGE[message.guild.id] or {}
			local args = parseArgsFromContent(message.content)
			local cmd = (args[1] or ""):lower()
			local entry = commandRegistry[cmd]

			if cmd == "help" then
				handleHelpCommand(message, args, moduleRegistry)
				return
			end

			if not entry or type(entry.func) ~= "function" then return end

			local canExecute = true
			if entry.perms then
				local success, needed = 0, #entry.perms
				for _, perm in pairs(entry.perms) do
					if message.guild:getMember(message.author.id):hasPermission(perm) and
					message.guild.me:hasPermission(perm) then
						success = success + 1
					end
				end
				canExecute = success >= needed
			end

			if not canExecute then
				message:replydel("Err, either you or I don't have enough permissions for that.")
			else
				util:SetCurrentModule(entry.module)
				entry.func(message, args)
				util:ResetCurrentModule()
			end
		end)

		errorHandle({ CH = message.channel.id, GD = (message.guild and message.guild.id or nil) }, {
			util:buildEmbedField("Latest Command", ("`%s`"):format(message.content)),
			util:buildEmbedField("Latest User", ("`" .. util:getName(message.member) .. "`"))
		}, ok, err)
		moduleLoader.runEvent("messageCreate", message)
	end)
end

return {
	register = register
}
