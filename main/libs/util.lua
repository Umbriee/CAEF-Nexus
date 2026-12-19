-- Shared utility facade: queueing, Discord helpers, persistence, formatting,
-- and embed helpers are composed here for modules to use through `util`.
local util = {}

--[=[
@m transplant
@t util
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

--==| Queue and Delete System |==--
--[=[
@m addToDelete
@t util
@p message Message Message to delete
@p timeToDelete number|nil Delay in seconds
@r nil
@d Schedules a message for deletion.
]=]
util.todelete = {}
function util:addToDelete(message, timeToDelete)
	local tim = (timeToDelete or 7.0) + os.time()
	local data = {[1] = message, [2] = tim}
	table.insert(util.todelete,data)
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
function util:addToQueue(guild, timeToQueue, callback, bForceToStart)
	if not guild then guild = "NOGUILD" end
	if type(guild) ~= "string" then guild = tostring(guild.id) end
	if not util.queue[guild] then util.queue[guild] = {} end
	local data = {[1] = callback, [2] = (timeToQueue or 0) + os.time(), [3] = self:GetCurrentModule(), [3] = util:GetCurrentModule()}
	if bForceToStart then
		table.insert(util.queue[guild],1,data)
	else
		table.insert(util.queue[guild],data)
	end
end
function util:sec(now)
	if util.todelete and next(util.todelete) then
		for key, data in pairs(util.todelete) do
			local msg_obj, time = data[1], data[2]
			if time < os.time() then 
				local guild = msg_obj.guild
				util:addToQueue(msg_obj.guild.id, nil, function() 
					local channel = guild and guild:getChannel(msg_obj.channel.id)
					if channel then
						local msg = channel and channel:getcachedmessage(msg_obj.id)
						if msg then
							msg:delete()
						end
					end
				end)
				util.todelete[key] = nil
			end
		end
	end
	if util.queue and next(util.queue) then
		for guildId, guildQueue in pairs(util.queue) do
			if not util.queuecool[guildId] then
				util.queuecool[guildId] = os.time()-1
			end
			local queuedata = guildQueue[1]
			if queuedata then
				local time = queuedata[2]
				local func = queuedata[1]
				--[[for ind = #guildQueue, 1, -1 do
					logger:log(4,"["..guildId.." - #"..ind.."] - Timetil: "..tostring(time - os.time()).." | NextGuildCooldown: "..tostring(util.queuecool[guildId] - os.time()))
				end--]]
				if time <= os.time() and (not util.queuecool[guildId] or util.queuecool[guildId] <= os.time()) then
					local previousModule = util:GetCurrentModule()
					util:SetCurrentModule(queuedata[3] or previousModule)
						local ok, err = pcall(func)
					util:SetCurrentModule(previousModule)
					table.remove(guildQueue, 1)
					util.queuecool[guildId] = os.time() + BOT_WEBCOOL
					errorHandle(nil,{{name = "Guild Queue Error", value = "Error in guild: '"..guildId.."'"}},ok, err)
				end
			end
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
transplant(util, string)
transplant(util, saveload)
transplant(util, discordhelper)
--==| Startup |==--
function util:Init() self:editMTData() end
return util