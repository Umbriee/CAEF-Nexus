local events = {}
events["memberJoin"] = function(oMember)
	local guild = oMember.guild
	local at = "<@"..oMember.id..">"
	util:logInChannel(guild.id, 
		util:buildEmbedPayload(true,"Member Join", "User "..at.." has joined the server!", Color(0, 255, 0),
			util:buildEmbedFields(
				util:buildEmbedField("Joined", oMember.joinedAt, true),
				util:buildEmbedField("Created", util:unixTimestamp(math.round(oMember.user.createdAt)), false)
			),nil,oMember.user.avatarURL))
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