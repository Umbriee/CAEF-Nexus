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
local dependencies = {
	http					= require("coro-http"),
	json					= require("json"),
	fs						= require("fs"),
	timer					= require("timer"),
	discordia				= require("discordia"),
	discordia_components	= require("discordia-components")
}

local runtime	= require("bootstrap").initialize(dependencies)
local client	= runtime.client
local clock		= runtime.clock
local discordia	= runtime.discordia
local logger	= runtime.logger
local util		= runtime.util

	--==[ Load Modules and Register Commands ]==--
local moduleLoader		= require("libs.module_loader")
local commandHandler	= require("libs.command_handler")
moduleLoader.load(BOT_MODULES)
commandHandler.register(client, moduleLoader)

--==[ One-time Data Migrations ]==--
--==| Something keeps putting data into 'core.' I cannot for the life of me debug a stacktrace to it, so this is my in-house method. I apologies profusely.
util:registerDataMigrations({
	["move-core-stockpiles-to-stockpile"] = function(guildData)
		if not guildData.core or not guildData.core.stockpiles then return end
		guildData.stockpile = guildData.stockpile or {}
		guildData.stockpile.stockpiles = guildData.stockpile.stockpiles or {}
		for key, stockpile in pairs(guildData.core.stockpiles) do if guildData.stockpile.stockpiles[key] == nil then guildData.stockpile.stockpiles[key] = stockpile end end
		guildData.core.stockpiles = nil
		if next(guildData.core) == nil then guildData.core = nil end
	end
})

	--==[ Clock Start ]==--
clock:on('sec', function(now)
	if util.sec then util:sec(now) end
	moduleLoader.runEvent("sec", now)
end)
clock:on('min', function(now)
	if util.min then util:min(now) end
	moduleLoader.runEvent("min", now)
end)
clock:start(false)
	--==[ Runtime Start ]==--
client:enableIntents(discordia.enums.gatewayIntent.messageContent)
client:once('ready', function(...)
	logger:log(3, 'Bot started as "%s" in %s servers', (client.user.username..'" / "'..client.user.name), #client.guilds)
	_G.BOT_READY = true
	util:loadData()
	moduleLoader.runEvent("ready", ...)
	-- local testguild = client:getGuild("551552753961402388")
	-- if testguild then
	-- 	local member = testguild:getMember("397521331803127808")
	-- 	client:emit('memberJoin', member)
	-- end
end)
local BOT_TOKEN = require("privateStorage.bottoken")
client:run("Bot "..BOT_TOKEN)