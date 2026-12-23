local bootstrap = {}

--==| Initializes shared globals and returns the main runtime objs.
function bootstrap.initialize(dependencies)
	--==| Probably stupid to do, but I like reading it.
	local global = _G
	global.global = global

	global.http			= dependencies.http
	global.json			= dependencies.json
	global.fs			= dependencies.fs
	global.timer		= dependencies.timer
	global.discordia	= dependencies.discordia
	global.Components	= dependencies.discordia_components.Components

	global.BOT_SAVEDATA	= "privateStorage/data.json"
	global.BOT_MODULES	= "modules"
	global.BOT_PREFIX	= "!"
	global.BOT_WEBCOOL	= 1.50

	global.discordia.extensions()
	global.client		= global.discordia.Client()
	global.class		= global.discordia.class
	global.logger		= global.discordia.Logger(4, "%Y-%m-%d %H:%M:%S", nil)
	global.clock		= global.discordia.Clock()
	global.permissions	= global.discordia.Permissions()
	global.BOT_READY	= false
	global.safeCall		= function(func)
		local status, err = xpcall(func, debug.traceback)
		return status, err
	end
	global.BOT_STORAGE	= {}

	global.util					= require("libs.util")
	global.util.errorHandler	= require("libs.error")
	global.errorHandle			= global.util.errorHandler.errorHandle
	global.util:Init()

	return {
		client		= global.client,
		clock		= global.clock,
		discordia	= global.discordia,
		logger		= global.logger,
		util		= global.util
	}
end

return bootstrap
