local util = {}
--==| Mostly just so I can stop touching BOT_STORAGE directly and instead use a more dynamic changing system.
--[[
-- for right now BOT_SAVEDATA is "privateStorage/data.json"
	function loadData()
		local t = util:OpenJSON(_G.BOT_SAVEDATA)
		if t then	
			_G.BOT_STORAGE = t
		else
			errorHandle(nil,{{name = "[⚠|FATAL]>> Load Data NIL", value = "Failed to load data from ".._G.BOT_SAVEDATA}},true,"Failed to load data from ".._G.BOT_SAVEDATA)
			error("[⚠|FATAL]>> Failed to load data from '".._G.BOT_SAVEDATA.."'!")
		end
	end
	function _G.saveData()local f=io.open(_G.BOT_SAVEDATA,'w') if f then f:write(json.encode(_G.BOT_STORAGE)); f:close() end end	
--]]
--==| Internal functions, please don't use these unless you know what you're doing! |==--
_G.BOT_GLOBAL_MODULE	= "core"
_G.BOT_CURRENT_MODULE	= BOT_GLOBAL_MODULE
function util:setModule(name)	_G.BOT_CURRENT_MODULE = string.lower(name) end
function util:resetModule()		_G.BOT_CURRENT_MODULE = _G.BOT_GLOBAL_MODULE end
function util:callModule(name, func, ...) --==| Currently used as a patch for functions calling their own queue system i.e. fs calling readdir and having its own callback thats outside the module loop.
	local previousModule = self:getModule()
	self:setModule(name)
	local results = { pcall(func, ...) }
	self:setModule(previousModule)

	if not results[1] then
		errorHandle(nil,nil,results[2], results[1])
		print(debug.traceback())
		printTable(results)
		return
	end
	table.remove(results, 1)
	return unpack(results)
end
function printModule() print("[M."..string.upper(util:getModule()).."]") end
--==|

--[=[
@m getModule()
@t util
@r string Current module name
@d Returns the module currently selected for data access. -- Mostly internal use. But it does return the current module name if you need/want it.. Maybe I should add more data here sometime..
]=]
function util:getModule() return _G.BOT_CURRENT_MODULE end
local function getGuildDataPath(sGuildID)
	local path = _G.BOT_SAVEDATA
	local extension = path:match("(%.[^./\\]+)$") or ""
	local base = extension ~= "" and path:sub(1, -#extension - 1) or path
	return base.."."..tostring(sGuildID)..extension
end

local function ensureGuildData(sGuildID)
	BOT_STORAGE[sGuildID] = BOT_STORAGE[sGuildID] or {}
	return BOT_STORAGE[sGuildID]
end

--[=[
@m setData
@t util
@p sGuildID string Guild ID whose data will be updated
@p sName string Name of the value to store
@p value any Value to store
@r nil
@d Stores a value in memory under the current module for the specified guild.
]=]
function util:setData(sGuildID,sName,value)
	local module = self:getModule() or "GLOBAL"
	local guildData = ensureGuildData(sGuildID)
	guildData[module] = guildData[module] or {}
	guildData[module][sName] = value
	-- Log(4,"Set data for guild '"..tostring(sGuildID).."' - "..tostring(sName).." = "..tostring(value):gsub("%%s", "@s"))
	util:waittosave(sGuildID)
end
--[=[
@m getData
@t util
@p sGuildID string Guild ID whose data will be read
@p sName string Name of the value to retrieve
@r any|nil Stored value, or nil if it is not present
@d Retrieves a value from the current module for the specified guild.
]=]
function util:getData(sGuildID,sName)
	local module = self:getModule() or "GLOBAL"
	local guildData = BOT_STORAGE[sGuildID]
	-- Log(4,"Get data for guild '"..tostring(sGuildID).."' - "..tostring(sName))
	return guildData and guildData[module] and guildData[module][sName]
end
--[=[
@m saveDataDisk
@t util
@p sGuildID string|nil Optional guild ID; when omitted, saves all cached guild data
@r nil
@d Writes cached guild data to one JSON file per guild.
]=]
function util:saveDataDisk(sGuildID)
	local function saveGuild(guildID)
		local path = getGuildDataPath(guildID)
		local f, err = io.open(path,'w')
		if not f then
			logger:log(1,"[⚠|FATAL]>> Failed to save data to '"..path.."': "..tostring(err))
			return
		end
		local ok, writeErr = f:write(json.encode(BOT_STORAGE[guildID] or {}))
		local closeOk, closeErr = f:close()
		if not ok then
			logger:log(1,"[⚠|FATAL]>> Failed to write data to '"..path.."': "..tostring(writeErr))
		elseif not closeOk then
			logger:log(1,"[⚠|FATAL]>> Failed to close data file '"..path.."': "..tostring(closeErr))
		end
	end

	if sGuildID then
		saveGuild(sGuildID)
	else
		for guildID in pairs(BOT_STORAGE) do
			saveGuild(guildID)
		end
	end
end

util.dataMigrations = {}

--[=[
@m registerDataMigration
@t util
@p name string Stable migration identifier
@p migration function Receives (guildData, guildId)
@d Registers an in-code data migration to run once per guild.
]=]
function util:registerDataMigration(name, migration)
	if type(name) ~= "string" or name == "" then
		error("util:registerDataMigration requires a non-empty migration name", 2)
	end
	if not isfunction(migration) then
		error("util:registerDataMigration migration must be a function", 2)
	end
	for index, datum in ipairs(util.dataMigrations) do
		if datum.name == name then
			util.dataMigrations[index] = { name = name, func = migration }
			return
		end
	end
	table.insert(util.dataMigrations, { name = name, func = migration })
end

function util:registerDataMigrations(migrations)
	if type(migrations) ~= "table" then
		error("util:registerDataMigrations requires a table", 2)
	end
	for name, migration in pairs(migrations) do
		util:registerDataMigration(name, migration)
	end
end

function util:runDataMigrations(guildID, guildData)
	local completed = guildData._dataMigrations
	if type(completed) ~= "table" then
		completed = {}
		guildData._dataMigrations = completed
	end

	local changed = false
	for _, migration in ipairs(util.dataMigrations) do
		if not completed[migration.name] then
			local ok, migrationError = pcall(migration.func, guildData, guildID)
			if ok then
				completed[migration.name] = true
				changed = true
				logger:log(4, "[DATA MIGRATION] '"..migration.name.."' completed for guild '"..tostring(guildID).."'.")
			else
				logger:log(1, "[DATA MIGRATION] '"..migration.name.."' failed for guild '"..tostring(guildID).."': "..tostring(migrationError))
			end
		end
	end

	if next(completed) == nil then
		guildData._dataMigrations = nil
	end
	return changed
end

--[=[
@m loadData
@t util
@p sGuildID string|nil Optional guild ID; when omitted, loads data for connected guilds
@r nil
@d Loads per-guild JSON data into memory.
]=]
function util:loadData(sGuildID)
	if not BOT_READY then
		logger:log(1,"[⚠|ERR]>> Please wait until the bot gives a ready flag!")
		return
	end
	local function loadGuild(guildID)
		local path = getGuildDataPath(guildID)
		local f, err = io.open(path,'r')
		if not f then
			if err and not err:match("No such file") then
				logger:log(1,"[⚠|FATAL]>> Failed to load data from '"..path.."': "..tostring(err))
			end
			BOT_STORAGE[guildID] = {}
			return
		end
		local contents = f:read("*a")
		f:close()
		if contents == "" then
			BOT_STORAGE[guildID] = {}
			return
		end
		local ok, data = pcall(json.decode, contents)
		if not ok then
			error("Failed to decode data from '"..path.."': "..tostring(data))
		end
		local migratedData = util:runDataMigrations(guildID, data)
		BOT_STORAGE[guildID] = data
		if migratedData then
			util:saveDataDisk(guildID)
		end
	end

	if sGuildID then
		loadGuild(sGuildID)
	else
		for guildid,guildobj in pairs(client.guilds) do
			loadGuild(guildid)
		end
	end
end
--[=[
@m checkdata
@t util
@r nil
@d Logs cached guild IDs that are not present in the connected guild list.
]=]
function util:checkdata()
	if BOT_READY then
		for field,datum in pairs(BOT_STORAGE) do
			local guild = client:getGuild(field)
			if not guild then
				logger:log(1,"[⚠|FATAL]>> Guild ID '"..field.."' not found in client guilds!") -- Just for logging potential issues, but not fatal. Maybe add something to delete after an amount of time after finding out?
			end
		end
	end
end
local SAVE_WAITLIST = {}
function util:waittosave(sGuildId)
	local function waitsave(sGuildId)
		if not SAVE_WAITLIST[sGuildId] then
			SAVE_WAITLIST[sGuildId] = os.time() + 1.00
		elseif SAVE_WAITLIST[sGuildId] <= os.time() then
			util:saveDataDisk(sGuildId)
			SAVE_WAITLIST[sGuildId] = nil
		else
			SAVE_WAITLIST[sGuildId] = os.time() + 1.00
		end
	end
	if sGuildId then
		waitsave(sGuildId)
	else
		for field, datum in pairs(BOT_STORAGE) do
			waitsave(field)
		end
	end
end
function util:min(now) util:waittosave() end
return util