--[[
	///////////////////////////////////////////////////////////////////////
	//  █████  █████                 █████        ███████     █████████  //
	// ▒▒███  ▒▒███                 ▒▒███       ███▒▒▒▒▒███  ███▒▒▒▒▒███ //
	//  ▒███   ▒███  █████████████   ▒███████  ███     ▒▒███▒███    ▒▒▒  //
	//  ▒███   ▒███ ▒▒███▒▒███▒▒███  ▒███▒▒███▒███      ▒███▒▒█████████  //
	//  ▒███   ▒███  ▒███ ▒███ ▒███  ▒███ ▒███▒███      ▒███ ▒▒▒▒▒▒▒▒███ //
	//  ▒███   ▒███  ▒███ ▒███ ▒███  ▒███ ▒███▒▒███     ███  ███    ▒███ //
	//  ▒▒████████   █████▒███ █████ ████████  ▒▒▒███████▒  ▒▒█████████  //
	//   ▒▒▒▒▒▒▒▒   ▒▒▒▒▒ ▒▒▒ ▒▒▒▒▒ ▒▒▒▒▒▒▒▒     ▒▒▒▒▒▒▒     ▒▒▒▒▒▒▒▒▒   //
	//      Umbree's Lua Discord Bot Handler | Version: Something.       //
	//                 For use in modularity | Copyright: I.. Dunno.     //
	///////////////////////////////////////////////////////////////////////
--]]
global = _G
	--==[ Bot Config ]==--
global.BOT_SAVEDATA		= "privateStorage/data.json"
global.BOT_MODULES		= "modules"
global.BOT_PREFIX		= "!"
global.BOT_WEBCOOL		= 2.00
	--==[ Library Stuff ]==--
global.http				= require("coro-http")
global.json				= require("json")
global.fs				= require('fs')
global.timer			= require("timer")
global.discordia		= require("discordia")
						  discordia.extensions()
global.client			= discordia.Client()
global.class			= discordia.class
global.logger			= discordia.Logger(4, "%Y-%m-%d %H:%M:%S", nil)
global.clock			= discordia.Clock()
global.permissions		= discordia.Permissions() -- unused? Maybe?
global.BOT_READY		= false
function global.safeCall(func) local status, err = xpcall(func, debug.traceback); return status, err end -- Only way for me to get a traceback. Perhaps I am too small brained to figure out how to properly use it? Either way, works for me, I don't fix
	--==[ Global Vars ]==--
global.BOT_STORAGE		= {}
	--==[ Load Preliminary Library Utility Functions ]==--
global.util			= require("libs.util")
util.errorHandler	= require("libs.error")
global.errorHandle = util.errorHandler.errorHandle
util:Init()

	--==[ Load Modules ]==--
moduleRegistry	= {}
commandRegistry	= {}
eventRegistry	= {}

local handledEvents = {
	["sec"]					= true,
	["min"]					= true,
	["messageCreate"]		= true,
	["preMessageCreate"]	= true,
	["ready"]				= true
}
local function loadModule(modulePath)
	local sharedPath = modulePath .. "/shared.lua"
	local file, err = io.open(sharedPath, "r")
	if not file then
		logger:log(2,"Couldn't open "..sharedPath.." | "..err)
		return nil
	end
	local content = file:read("*a")
	file:close()
	local chunk, err = load(content, sharedPath)
	if not chunk then
		logger:log(1,"Error loading "..sharedPath.." | "..err)
		return nil
	end
	local ok, module = safeCall(chunk)
	if not ok then
		logger:log(1,"Error executing "..sharedPath.." | "..module)
		return nil
	end
	return module
end
local function runModuleEvent(eventStr,...)
	if not eventRegistry[eventStr] then return end
	for _,event in pairs(eventRegistry[eventStr]) do
		local func,module = event.func, event.module
		if func and isfunction(func) then
			util:SetCurrentModule(event.module)
			func(...)
			util:ResetCurrentModule()
		end
	end
end
fs.readdir(BOT_MODULES, function(err, potentialModules)
	if err then logger:log(1,err) return end
	for _, name in ipairs(potentialModules) do
		local path = BOT_MODULES .. "/" .. name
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
						logger:log(1,"["..name.."] - Trying to register a command thats the same as another! ".. (tostring(cmd) or tostring(data) or "ERR"))
					end
				end
			end
			local event = module.event or module.events
			if event then
				for event, func in pairs(event) do
					if not eventRegistry[event] then eventRegistry[event] = {} end
					table.insert(eventRegistry[event],{module = name, func = func})
				end
			end
			if module.util then
				for key, data in pairs(module.util) do
					if not util[key] then
						util[key] = data
					else
						logger:log(1,"["..name.."] - Trying to register a utility var with the same key as another! ".. (tostring(key) or tostring(data) or "ERR"))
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
					logger:log(4,"Unhandled Event: "..datum.module.." - "..event..". Making a function for it..")
					local func = function(...) runModuleEvent(event, ...) end
					client:on(event, func)
					handledEvents[event] = true
				end
			end
		end
	end
	util:ResetCurrentModule()
end)
	--==[ Discord Events RegisterYeh. ]==--
local function parseArgsFromContent(content)
	local s = content:sub(2)
	local args = {}
	local i = 1
	while true do
		while i <= #s and s:sub(i,i):match("%s") do i = i + 1 end
		if i > #s then break end
		local c = s:sub(i,i)
		if c == '"' or c == "'" then
			local q = c; i = i + 1; local buf = {}
			while i <= #s do
				local ch = s:sub(i,i)
				if ch == "\\" and i < #s then
					i = i + 1
					table.insert(buf, s:sub(i,i))
					i = i + 1
				elseif ch == q then
					i = i + 1; break
				else
					table.insert(buf, ch); i = i + 1
				end
			end
			table.insert(args, table.concat(buf))
		else
			local start = i
			while i <= #s and not s:sub(i,i):match("%s") do i = i + 1 end
			table.insert(args, s:sub(start, i-1))
		end
	end
	return args
end
local function handleHelpCommand(message, args)
	local emoji1,emoji2,author = util:useEmoji("logoColonial64"), util:useEmoji("logoWarden64"),util:buildEmbedAuthor("Sent from: "..util:getName(message.member),nil,message.author.avatarURL)
	if not args[2] then
			--== Main help menu ==--
			-- silent, title, description, color, fields, footer, thumbnail, image, author, timestamp
		local payload = util:buildEmbedPayload(true, emoji1.." "..client.user.name.." - Available Modules! "..emoji2, table.concat({
			"Type `"..BOT_PREFIX.."help [module]` for more info!",
			"-# I have a Github where my code is publicly shown [here](https://github.com/Umbriee/CAEF-Nexus/tree/DoW-master) if you are curious about anything, or wish to give me feedback!",
			"-# Will delete message to keep channel clean "..util:timeTill(120)
		},"\n"), Color(114, 137, 218),{},nil,nil,nil,author)
		for key, module in pairs(moduleRegistry) do
			local commandCount = 0
			for _ in pairs(module.commands) do commandCount = commandCount + 1 end

			if commandCount > 0 and not module.module.hidehelp then
				table.insert(payload.embed.fields, util:buildEmbedField(("`%shelp` `%s`"):format(BOT_PREFIX, key), ("%s, %s%s"):format(module.module.name, module.module.desc, module.module.version and ("\n-# - Version "..module.module.version) or ""), false))
			end
		end
		message.channel:senddel(payload,120)
	else
			--== Module-specific help ==--
		local module = args[2]:lower()
		if not moduleRegistry[module] then
			message:replydel(("Module `%s` not found. Type `%shelp` for more info! Apologies!"):format(module, BOT_PREFIX))
			util:addToDelete(message)
			return
		end
		local moduleData = moduleRegistry[module]
		if moduleData.module.hidehelp then return end
		local payload = util:buildEmbedPayload(true,emoji1.." "..moduleData.module.name.." - Available Commands! "..emoji2, table.concat({
			'`[field]` is required, `<field>` is optional. These are _linear_, so to build up you need the _previous values_ in your input.',
			'You can also include spaces in your command by sorrounding it in quotation marks "like so"',
			"-# Will delete message to clean channel "..util:timeTill(120)
		}, "\n"), Color(114, 137, 218),{},nil,nil,nil,author)
		for key, data in pairs(moduleData.commands) do
			if data.helper then
				table.insert(payload.embed.fields, util:buildEmbedField("`"..BOT_PREFIX..(data.name or tostring(key)).."`",table.concat({
					"- Usage: `"..BOT_PREFIX..data.helper.."`",
					data.fields and ("-# - Expected Fields: "..table.concat(data.fields, ", ")) or "",
					data.perms and ("-# - Needed Permissions: "..table.concat(data.perms, ", ")) or ""
				}, "\n"),false))
			end
		end
		message.channel:senddel(payload,120)
	end
	util:addToDelete(message)
end
local function scrubLogValue(value)
	value = tostring(value or "")
	return (value:gsub("%%", "%%%%"))
end
client:on('messageCreate', function(message)
	runModuleEvent("preMessageCreate", message)
		--== Early returns for non-command messages ==--
	if message.author.bot then return end
	if message.content:sub(1, 1) ~= BOT_PREFIX then return end
	if not message.guild then
		message:replyq("No guild found, assuming this is a DM environment?\nUntil I get more commands available in that field, nothing that I can do here.\nSorry!")
		return
	end
		--== Command processing ==--
	local ok, err = safeCall(function()
		local scrubformat
		logger:log(4, ("Potential Command: [%s] %s: %s"):format(scrubLogValue(message.guild and message.guild.name or "DM"),scrubLogValue(message.author.name),scrubLogValue(message.content)))
			--== Initialize guild storage if needed ==--
		BOT_STORAGE[message.guild.id] = BOT_STORAGE[message.guild.id] or {}
		local args = parseArgsFromContent(message.content)
		local cmd = (args[1] or ""):lower()
		local entry = commandRegistry[cmd]
			--== Handle help command separately ==--
		if cmd == 'help' then
			handleHelpCommand(message, args)
			return
		end
			--== Process regular commands ==--
		if not entry or type(entry.func) ~= "function" then return end
			--== Permission check ==--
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
	errorHandle({CH = message.channel.id,GD = (message.guild and message.guild.id or nil)},{util:buildEmbedField("Latest Command", ("`%s`"):format(message.content)),util:buildEmbedField("Latest User", ("`"..util:getName(message.author).."`"))},ok, err)
	runModuleEvent("messageCreate", message)
end)
	--==[ Clock Start ]==--
clock:on('sec', function(now) if util.sec then util:sec(now) end runModuleEvent("sec",now) end)
clock:on('min', function(now) if util.min then util:min(now) end runModuleEvent("min",now) end)
clock:start(false)
	--==[ Runtime Start ]==--
client:enableIntents(discordia.enums.gatewayIntent.messageContent)
client:once('ready', function(...)
	logger:log(3, 'Bot started as "%s" in %s servers', (client.user.username..'" / "'..client.user.name), #client.guilds)
	_G.BOT_READY = true
	util:loadData()
	runModuleEvent("ready",...)
	-- local testguild = client:getGuild("551552753961402388")
	-- if testguild then
	-- 	local member = testguild:getMember("397521331803127808")
	-- 	client:emit('memberJoin', member)
	-- end
end)
local BOT_TOKEN = require("privateStorage.bottoken")
client:run("Bot "..BOT_TOKEN)