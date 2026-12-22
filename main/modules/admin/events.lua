local events = {}
events["memberJoin"] = function(oMember)
	local guild = oMember.guild
	local at = "<@"..oMember.id..">"
	local srvName = guild.name
	local str1, str2 = util:getData(guild.id, "joinTitle"), util:getData(guild.id, "joinMessage")
	local channel = util:getData(guild.id,"adminChannel")
	if channel then
		local prem = nil
		if oMember.premiumSince then
			prem = util:buildEmbedField("Premium Since @:", util:unixTimestamp(util:toTimeStamp(oMember.premiumSince)), false)
		end
		local channelobj = util:grabch(guild.id,channel.channelId)
		if channelobj then
			channelobj:sendq(util:buildEmbedPayload(true,"Member Join Log", "User "..at.." has joined the server!\nHere's some additional info!", Color(0, 255, 0),
				util:buildEmbedFields(
					util:buildEmbedField("Joined Server @:", util:unixTimestamp(math.round(util:toTimeStamp(oMember.joinedAt))), true),
					util:buildEmbedField("Created Acc @:", util:unixTimestamp(math.round(oMember.user.createdAt)), false),
					prem
				),nil,oMember.user.avatarURL))
		end
	end
	if str1 and str2 then 
		util:logInChannel(guild.id, 
			util:buildEmbedPayload(true,string.format(str1, srvName), string.format(str2, at), Color(0, 100, 255),
				nil,nil,oMember.user.avatarURL),true)
	end
	util:newUser(oMember)
end
events["memberUpdate"] = function(oMember)
	local guild = oMember.guild
	util:logInChannel(guild.id, util:buildEmbedPayload(true,"Member Update", "User "..util:getName(oMember).." has updated their profile(?)", Color(255, 255, 0), {}))
end
events["memberLeave"] = function(oMember)
	local guild = oMember.guild
	util:logInChannel(guild.id, util:buildEmbedPayload(true,"Member Leave", "User "..util:getName(oMember).." has left the server!", Color(255, 0, 0), {}))
end

return events