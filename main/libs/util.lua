-- Shared utility facade: queueing, Discord helpers, persistence, formatting,
-- and embed helpers are composed here for modules to use through `util`.
local util = {}

--[=[
@m transplant
@t global
@p t1 table Table to transplant into
@p t2 table Table to transplant from
@r table Transplanted table
@d Transplants all key-value pairs from t2 into t1. Mostly used in internal library functions to add new functions to the util table with ease.
]=]
function transplant(t1, t2)
	for k, v in pairs(t2) do
		t1[k] = v
	end
	return t1
end

--[=[
@m copyTable
@t global
@p value table Table to copy
@r table copied table
@d Copies a table full on to another so that changes to the copy or the original do not go between.
]=]
function copyTable(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, nested in pairs(value) do
		copy[key] = copyTable(nested)
	end
	return copy
end

--==| Queue and Delete System |==--
local function getQueueGuildId(guild)
	if guild == nil then
		return "NOGUILD"
	end
	if type(guild) == "string" or type(guild) == "number" then
		return tostring(guild)
	end
	if guild.id ~= nil then
		return tostring(guild.id)
	end
	return tostring(guild)
end

--[=[
@m addToDelete
@t util
@p message Message Message to delete
@p timeToDelete number|nil Delay in seconds
@r nil
@d Schedules a message for deletion through the unified guild queue.
]=]
function util:addToDelete(message, timeToDelete)
	local guild = message and message.guild
	local guildId = getQueueGuildId(guild)
	local channelId = message and message.channel and message.channel.id
	local messageId = message and message.id

	self:addToQueue(guildId, timeToDelete or 7.0, function()
		if not guild or not channelId or not messageId then
			return
		end

		local channel = guild:getChannel(channelId)
		if not channel then
			return
		end

		local cachedMessage = channel:getcachedmessage(messageId)
		if cachedMessage then
			cachedMessage:delete()
		end
	end)
end

--[=[
@m addToQueue
@t util
@p guild Guild|string|nil Guild or guild ID used for queue grouping
@p timeToQueue number|nil Delay in seconds
@p callback function Function to execute
@p bForceToStart boolean|nil Whether to insert at the front of the queue
@r nil
@d Adds a callback to the guild-specific execution queue, preserving the current data module for its execution.
]=]
util.queue = {}
util.queuecool = {}
function util:addToQueue(guild, timeToQueue, callback, bForceToStart, sForceModule)
	if not isfunction(callback) then error("util:addToQueue callback must be a function", 2) end
	local guildId = getQueueGuildId(guild)
	if not util.queue[guildId] then util.queue[guildId] = {} end
	local data = {
		callback	= callback,
		due			= (timeToQueue or 0) + os.time(),
		module		= sForceModule or util:getModule() -- Somehow you are returning core when it is not being called there _why_.
	}
	if bForceToStart then
		table.insert(util.queue[guildId], 1, data)
	else
		table.insert(util.queue[guildId], data)
	end
end
function util:sec(now)
	if util.queue and next(util.queue) then
		for guildId, guildQueue in pairs(util.queue) do
			if not util.queuecool[guildId] then util.queuecool[guildId] = os.time()-1 end
			local currentTime = type(now) == "number" and now or os.time()
			if util.queuecool[guildId] <= currentTime then
				local readyIndex
				local readyDue
				for index, queuedata in ipairs(guildQueue) do
					local time = queuedata.due or queuedata[2]
					if time <= currentTime and (readyDue == nil or time < readyDue) then
						readyIndex = index
						readyDue = time
					end
				end
				if readyIndex then
					local queuedata = table.remove(guildQueue, readyIndex)
					local func = queuedata.callback or queuedata[1]
					local moduleName = queuedata.module or queuedata[3]
					util:callModule(moduleName, function()
						local ok, err = pcall(func)
						if not ok then errorHandle(nil,util:buildEmbedField("Guild Queue Error", "Error in guild: '"..guildId.."' Module: "..string.upper(util:getModule())),ok, err) end
					end)

					util.queuecool[guildId] = os.time() + BOT_WEBCOOL
				end
			end
			if #guildQueue == 0 then util.queue[guildId] = nil end
		end
	end
end

function util:OpenJSON(path,verbose,bCreatefile)
	local function verboselog(...) if verbose then logger:log(2, ...) end end
	local f = io.open(path, 'r')
	if not f then
		verboselog("No saved data found or unable to open file: ["..path.."]")
		if bCreatefile then
			f = io.open(path, 'w')
			if f then
				f:write("{}")
				f:close()
				return {}, 0
			end
		end
		return false, 1
	end
	local content = f:read('*a')
	f:close()
	if not content then
		verboselog("File found but unable to read contents: ["..path.."]")
		return false, 3
	end
	local ok, t = safeCall(function() return json.decode(content) end)
	if ok and t then
		return t, 0
	else
		verboselog("Failed to decode JSON: "..tostring(t).." ["..path.."]")
	end
	return false, -1
end

--==| Personal Modifications to Discordia Library |==--
function util:editMTData()
	if class and class.classes then
		local var = class.classes.Message
		if var then
			var.replyq = function(mt, content, time, callback)
				if isfunction(time) then callback = time time = nil end
				self:addToQueue(mt.guild, time, function() mt:reply(content) end)
			end
			var.replydel = function(mt, content, time)
				self:addToDelete(mt:reply(content),time)
			end
		else
			logger:log(1,"[UTIL INIT] - Message class not found")
		end
		local var = class.classes.GuildTextChannel
		if var then
			var.sendq = function(mt, payload, time, callback)
				if isfunction(time) then callback = time time = nil end
				self:addToQueue(mt.guild, time, function() local msg = mt:send(payload) if callback then callback(msg) end end)
			end
			var.sendqcomp = function(mt, payload, time, callback, component)
				local sForceModule
				if isfunction(time) then
					sForceModule = component
					component = callback
					callback = time
					time = nil
				end
				self:addToQueue(mt.guild, time, function() local msg = mt:sendComponents(payload,component) if callback then callback(msg) end end, nil, sForceModule)
			end
			var.senddel = function(mt, payload, time)
				self:addToDelete(mt:send(payload),time)
			end
			var.getcachedmessage = function(mt, id)
				local weakCache = mt.messages
				if weakCache then
					local msg = weakCache:find(function(obj) return obj.id == id end)
					if msg then return msg else return false end
				else
					return false
				end
			end
		else
			logger:log(1,"[UTIL INIT] - GuildTextChannel class not found")
		end
	else
		logger:log(1,"[UTIL INIT] - Classes not found?")
	end
end
--==| Add functions from other libraries |==--
					  require("libs.globals")
local string		= require("libs.string")
local saveload		= require("libs.saveload")
local discordhelper	= require("libs.discordhelper")
local interactions	= require("libs.interactions")
transplant(util, string)
transplant(util, saveload)
transplant(util, discordhelper)
transplant(util, interactions)
--==| Startup |==--
function util:Init() self:editMTData() end
return util