local m = {}
m.module = {
	name = "Server Goal",
	desc = "Puts server goals for people to update and check up on!",
	version = "1.0"
}
m.commands = {}
m.commands["goalcreate"] = {
	cmd = "goalcreate",
	helper = "goalcreate [name] [goalammount] <currently at?>",
	fields = {"string","number","number"},
	func = function(message, args)
		local name = args[2]
		if not name then 
			message:replydel("Usage: !goalcreate [Name] [goalammount] <Current?>")
		else
			local goals = util:getData(message.guild.id, "goals") or {}
			if not goals[name] then
				goals[name] = {
					name = name,
					value = util:parseNumber(args[4]) or 0,
					goal = util:parseNumber(args[3]) or 0,
					subgoals = {}
				}
				util:setData(message.guild.id, "goals", goals)
				message:replyq("New goal created! Do `!goal show` to build / update the summary!")
			else
				message:replyq("goal already exists?")
			end
		end
	end
}
m.commands["goalremove"] = {
	cmd = "goalremove",
	helper = "goalremove [All or Name]",
	fields = {"string"},
	func = function(message, args)
		local name = args[2]
		if not name then
			message:replydel("Usage: !goalremove [All or name]",10)
		else 
			if name == 'all' then
				local goals = util:getData(message.guild.id, "goals") or {}
				if not next(goals) then
					message:replydel("No goals exists on server?")
				else
					local summary = util:getData(message.guild.id, "goalsSummary") or {}
					if summary.channelId and summary.messageId then
						local ch = client:getChannel(summary.channelId)
						if ch then
							local msg = ch:getMessage(summary.messageId)
							if msg then
								util:addToDelete(msg)
							end
						end
					end
					util:setData(message.guild.id, "goalsSummary", {})
				end
			else
				local goals = util:getData(message.guild.id, "goals") or {}
				local entry
				for key, g in pairs(goals) do
					if (g.name:lower() or "") == name:lower() then
						entry = key
						break
					end
				end
				if not entry then
					message:replydel("Goal, '"..name.."', doesn't exist?")
				else
					goals[entry] = nil
					util:setData(message.guild.id, "goals", goals)
				end
			end
		end
		util:addToDelete(message)
	end
}
m.commands["goal"] = {
	cmd = "goal",
	helper = "goal [name] [Current, appending # will set otherwise will add or subtract] <goalammount>",
	fields = {"string","number","number"},
	func = function(message, args)
		local name = args[2]
		if not name then 
			message:replydel("Usage: !goal [name] [current, (Appending '#' will set, otherwise will add/subtract)] <goalammount?>")
		else 
			if name == 'show' then
				local goals = util:getData(message.guild.id, "goals") or {}
				if not next(goals) then
					message:replydel("no goals exists on server? Do `!goalcreate` for more info")
				else
					local summary = util:getData(message.guild.id, "goalsSummary") or {}
					if summary.channelId and summary.messageId then
						local ch = client:getChannel(summary.channelId)
						local msg = ch and ch:getMessage(summary.messageId)
						if msg then util:addToDelete(msg) end
					end
					local payload = util.buildGoalEmbed(message.guild, goals)
					local data = message
					message.channel:sendq(payload, function(msg)
						util:setData(data.guild.id, "goalsSummary", {
							channelId = data.channel.id,
							messageId = msg.id,
							nonce = msg.nonce
						})
					end)
				end
			else
				local goals = util:getData(message.guild.id, "goals") or {}
				local entry
				for key, g in pairs(goals) do
					if g.name:lower() == name:lower() then
						entry = key
						break
					end
				end
				if not entry then
					message:replydel("goal doesn't exist?")
				else
					local raw = args[3]
					if raw then
						raw = raw:match("^%s*(.-)%s*$")
						if raw:sub(1,1) == "#" then
							local num = util:parseNumber(raw:sub(2))
							if num then
								goals[entry].value = num
								util:logInChannel(message.guild.id, "Updating goal '_"..entry.."_' to _"..num.."_, by _"..util:getName(message.member).."_.")
							end
						else
							local delta = util:parseNumber(raw)
							if delta then
								goals[entry].value = (goals[entry].value or 0) + delta
								util:logInChannel(message.guild.id, "Updating goal '_"..entry.."_' _"..((delta >= 0) and ("+"..delta) or delta).."_, by _"..util:getName(message.member).."_.")
							end
						end
					end
					if args[4] then
						goals[entry].goal = util:parseNumber(args[4])
					end
					util:setData(message.guild.id, "goals", goals)
					local summary = util:getData(message.guild.id, "goalsSummary") or {}
					if summary.channelId and summary.messageId then
						local mseg = message
						util:addToQueue(mseg.guild, nil, function()
							local ch = client:getChannel(summary.channelId)
							if ch then
								local msg = ch:getMessage(summary.messageId)
								if msg and msg.author == client.user then
									local payload = util.buildGoalEmbed(mseg.guild, goals)
									msg:setContent(payload.content or "")
									msg:setEmbed(payload.embed)
								end
							end
						end)
					end
				end
			end
		end
		util:addToDelete(message)
	end
}
m.util = {}
function m.util.buildGoalEmbed(guildObj, goals)
	local orders = util:useEmoji("Orders")
	goals = goals or util:getData(guildObj.id, "goals") or {}
	local fields = {}
	local lines = {}
	for key, g in pairs(goals) do
		local name,value,goal = g.name,g.value,g.goal
		local per = (math.floor(((g.value/g.goal) * 100) * 100 + 0.5) / 100)
		local txt = (string.format("%s - %s / %s (%s",name or "ERR",value or "-1",goal or "-1",per or "-1").."%)")
		table.insert(lines, txt)
		local barWidth = #txt
		local bar = ""
		local progress = 0
		if g.goal and g.goal ~= 0 then
			progress = math.max(0, math.min(1, (g.value or 0) / g.goal))
		end

		local filled = math.floor(progress * barWidth)
		local partial = (progress * barWidth) - filled

		for i = 1, barWidth do
			if i <= filled then
				bar = bar .. "█"
			elseif i == filled + 1 and partial > 0 then
				bar = bar .. "▌"
			else
				bar = bar .. "▒"
			end
		end
		table.insert(lines, bar)
	end
	table.insert(fields, util:buildEmbedField("Goals", ("```yml\n"..table.concat(lines, "\n").."\n```")))
	return util:buildEmbedPayload(false,
		(orders.." Current Server Goals"),
		"Goal summary for "..(guildObj.name).."\n-# You can add to these! Do `!goal` for more info",
		Color(94, 180, 121),
		fields
	)
end
function m.util.updateGoalEmbed(channelObj)
	-- todo
end
return m