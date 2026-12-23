local m = {}
m.module = {
	name = "Debugging/General",
	desc = "Commands, utility functions, or otherwise to test the general features of the bot.",
	version = "1.0",
	-- hidehelp = true
}
m.commands = {}
m.commands["error"] = {
	cmd = "error",
	helper = "error <field> -- manually triggers an error for my own debugging purposes",
	perms = {"manageChannels"},
	func = function(message, args)
		message:delete()
		error("MANUALLY TRIGGERED ERROR '"..(args[2] or "NaN").."'")
	end
}
local ping_button = discordia.Button {
	id		= "ping",
	label	= "Ping!",
	style	= "danger",
}
m.commands["ping"] = {
	cmd = "ping",
	helper = "ping -- pong!",
	func = function(message,args)
		local sent_msg = message:replyComponents("I dare you to ping me!", ping_button)
		local _, interaction = sent_msg:waitComponent("button")
		interaction:reply("Pong!")
	end
}
m.commands["addlogchannel"] = {
	cmd = "addlogchannel",
	helper = "addlogchannel -- registers the messaged channel to be a sort of 'botlog' that will be sent messages when things are updated or otherwise.",
	perms = {"manageChannels"},
	func = function(message, args)
		local guildId = message.guild.id
		util:setData(guildId, "logChannel", message.channel.id)
		message:replydel(util:buildEmbedPayload(true, "Log Channel Registered", "This channel has been successfully registered as a log channel for this server.\n-# - Self deleting "..util:timeTill(15), Color(0, 100, 255)),15)
		message:delete()
	end
}
m.util = {}
function m.util:logInChannel(guildId, payload, bLogInSystemChannel, bDontIndex)
	local currentModule = util:getModule()
	local moduleName = string.upper(currentModule)
	-- if currentModule == _G.BOT_GLOBAL_MODULE then
	-- 	print("logInChannel recieved core log! WTF! WHERE!?",debug.traceback())
	-- end
	util:callModule(currentModule, function()
		if not guildId or not payload then return end
		local logChannel = util:getData(guildId, "logChannel")
		if bLogInSystemChannel then
			local objGuild = client:getGuild(guildId)
			if objGuild and objGuild.systemChannel and objGuild.systemChannelId then
				logChannel = objGuild.systemChannelId
			end
		end
		if logChannel then
			local ch = client:getChannel(logChannel)
			if ch then
				if istype(payload, "table") then
					if payload.silent == nil then payload.silent = true end
				elseif istype(payload, "string") then
					if not bDontIndex then
						payload = "`[ⓘ|"..moduleName.."]>>` - "..payload
					end
					payload = {content = payload, silent = true}
				end
				ch:sendq(payload,nil,nil,true)
			end
		end
	end)
end
m.event = {}
return m