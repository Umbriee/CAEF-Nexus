local commands = {}
commands["addticket"] = {
	cmd = "addticket",
	helper = "addticket -- add an admin ticket to be handled. Use this if you have a problem you wish to privately discuss!",
	func = function(message, args)
		message:replydel("This is a WIP module. To be more added! Uhh-- Dm someone I suppose.")
		message:delete()
	end
}
commands["markticketcategory"] = {
	cmd = "markticketcategory",
	helper = "markTicketCategory [name] -- Marks category as a ticket category to auto generate text channels when tickets come in.",
	perms = {"manageChannels"},
	func = function(message, args)
		local arg = args[2]
		if (not arg) or (arg == "") then 
			message:replydel("Usage: `"..BOT_PREFIX.."markticketcategory` `[category name]`\n-# Not case sensitive. If the category has spaces surround it with quotation marks!")
			util:addToDelete(message)
			return
		end
		arg = arg:lower()
		local category = nil
		for id, obj in pairs(message.guild.categories) do if obj.name:lower() == arg then category = obj break end end
		if not category then
			message:replydel("Couldn't find the listed category, apologies.")
			util:addToDelete(message)
			return
		else
			print(category)
			message:replydel("This is where I would do something. If I had an idea.")
			util:addToDelete(message)
		end
	end
}
commands["addadminchannel"] = {
	cmd = "addadminchannel",
	helper = "addadminchannel <delete> -- marks the current channel an adminlog channel to which send administrative logging of new users, ..., insert more detail here!",
	perms = {"manageChannels"},
	func = function(message, args)
		local guildId, channelId = message.guild.id, message.channel.id
		if args[2] ~= nil and string.lower(args[2]) == "delete" then
			util:setData(guildId, "adminChannel", nil)
			message:replydel(util:buildEmbedPayload(true, "Admin-Log Channel Remove", "This channel has been successfully removed as an admin-log channel for this server.\n-# - Self deleting "..util:timeTill(7), Color(0, 100, 255)),7)
		elseif args[2] == nil then	
			util:setData(guildId, "adminChannel", {guildId = guildId, channelId = channelId})
			message:replydel(util:buildEmbedPayload(true, "Admin-Log Channel Registered", "This channel has been successfully registered as an admin-log channel for this server.\n-# - Self deleting "..util:timeTill(15), Color(0, 100, 255)),15)
		else
			message:replyq("Type 'delete' to remove!")
		end
		message:delete()
	end
}
commands["joinrole"] = {
	cmd = "joinrole",
	helper = "joinrole [role name] -- Adds a role that upon a user joining the server, they will be given this role. Useful for auto-assigning roles to new members.",
	perms = {"manageRoles"},
	func = function(message, args)
		
	end
}
commands["setjoinmessage"] = {
	cmd = "setjoinmessage",
	helper = "setjoinmessage [title] [message] -- Customizes the join message for when new users join a guild! Formatted title and message, an example would be that of !setjoinmessage \"title here\" \"message here\" ! In the message, not title, %s will be transformed into a silent @ for the user!",
	perms = {"manageGuild"},
	func = function(message, args)
		local toSetTitle, toSetMessage = args[2], args[3]
		if not toSetTitle or not toSetMessage then
			message:replydel("Usage: `!setjoinmessage` `\"title here\"` `\"message here\"` !\n-# Use the quotation marks to mark the arguments with spaces! Must be two inputs!\n-# Another small hint, adding %s to the message content will be replaced by a silent user @!")
			util:addToDelete(message)
			return
		else
			if message.guild.id then
				local a,b = tostring(toSetTitle),tostring(toSetMessage)
				util:setData(message.guild.id, "joinTitle", a)
				util:setData(message.guild.id, "joinMessage", b)
				message:replydel("Marked both as a join message! Next time a user joins they will be presented with:\n-# "..a.."\nAs a title, and\n\n-# "..b.."\nAs a message content!")
			end
			util:addToDelete(message)
			return
		end
	end
}
local function wildcardMatch(value, pattern)
	local luaPattern = "^"

	for i = 1, #pattern do
		local char = pattern:sub(i, i)

		if char == "*" then
			luaPattern = luaPattern .. ".*"
		elseif char == "?" then
			luaPattern = luaPattern .. "."
		else
			if ("^$().[]%+-"):find(char, 1, true) then
				luaPattern = luaPattern .. "%" .. char
			else
				luaPattern = luaPattern .. char
			end
		end
	end

	return value:match(luaPattern .. "$") ~= nil
end
commands["getuserinfo"] = {
	cmd = "getuserinfo",
	helper = "getuserinfo [userName] -- Prints out any bit of available info from this user. This data is cached and may or may *not* contain everyone in a server!",
	perms = {"manageChannels"},
	func = function(message, args)
		local arg = args[2]
		if (not arg) or (arg == "") then 
			message:replydel("Usage: `"..BOT_PREFIX.."getuserinfo` `[userName]`\n-# Not case sensitive. If the user has spaces, surround it with quotation marks!")
			util:addToDelete(message)
			return
		end
		arg = arg:lower()
		local member = nil
		local i = 0
		for obj in message.guild.members:iter() do
			i = i + 1
			if wildcardMatch(util:getName(obj):lower(), arg:lower()) then
				member = obj
				break
			end
		end
		if not member then
			message:replydel("Could not find the listed user!\n-# This also could be from the user not being cached in my memory!")
			util:addToDelete(message)
			return
		else
			message:replydel(
				util:buildEmbedPayload(true,"User Information: `"..util:getName(member).."`", "-# Currently available user information\n-# Auto delete "..util:timeTill(30), Color(0, 100, 255),
					util:buildEmbedFields(
						util:buildEmbedField("Joined this server:", member.joinedAt, true),
						util:buildEmbedField("User Account Created:", util:unixTimestamp(math.round(member.user.createdAt)), false)
					),nil,member.user.avatarURL),30)
			util:addToDelete(message)
		end
	end
}
return commands