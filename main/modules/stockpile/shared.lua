local m = {}
m.module = {
	name = "Stockpile Alerts",
	desc = "Add stockpiles to your server, get updates when they might expire!",
	version = "1.0"
}

m.commands = {}
m.commands["stockpile"] = {
	cmd = "stockpile",
	abbreviation = "sp", -- May make it easier to type out.
	helper = "stockpile [name] [location] [code] <time remaining or 2d1h (accepts #d#h#m or hh:mm)> **OR** "..BOT_PREFIX.."stockpile [name] <time 2d1h> -- Can either register a stockpile, or update a pre-existing one. Fallsback to 2 days & 1 hour if the time field is missing.",
	fields = {"string","string/time","string","time"},
	func = function(message, args)
		local guild = message.guild
		if not guild then return end
		if not args[2] then message:replydel("Usage: !stockpile [name] [location or newly refreshed time] [code] <time remaining or 2d1h>") message:delete() return end
		local name, key = args[2],args[2]:lower()
		local arg3 = args[3]
		local arg4 = args[4]
		local arg5 = args[5]
		if not name or not arg3 then
			message:replydel("Usage: !stockpile [name] [location or newly refreshed time] [code] <time remaining or 2d1h>")
			message:delete(); return
		end
		local stockpileChannel = util:getData(guild.id, "stockpileChannel")
		if not stockpileChannel then
			message:replydel("No stockpile channel found in server registry, add with `!addstockpilechannel`!")
			message:delete(); return
		end
		local stockpiles = util:getData(guild.id, "stockpiles") or {}
		local existing = stockpiles[key]
		local function isTimeFormat(s)
			if not s then return false end
			-- crude check: contains d or h or m or ":" or is all digits (e.g., "2h", "90m", "01:30")
			return string.find(s, "%d+[dhm]") or string.find(s, ":")
		end
		-- Decide whether arg3 is a time (refresh) or a location
		local location, code, expireTime
		if isTimeFormat(arg3) then
			-- quick update: name + time [ + code? + location? ]
			expireTime	= os.time() + util:parseTime(arg3)*3600
			code		= arg4 or (existing and existing.code)
			location	= arg5 or (existing and existing.loc)
		else
			-- normal create/update: name + location + code? + time?
			location	= arg3 or (existing and existing.loc)
			code		= arg4 or (existing and existing.code)
			expireTime	= (arg5 and (os.time() + util:parseTime(arg5)*3600) or nil)
		end
		-- default expireTime if none provided
		if not expireTime then expireTime = os.time() + 180000 end
		if not code then 
			message:replydel("No code field found, Usage: !stockpile [name] [location or newly refreshed time] [code] <time remaining or 2d1h>")
			message:delete(); return
		end
		if existing then
			local build = {
				name = existing.name or name,
				loc = location or existing.loc,
				code = code or existing.code,
				expireTime = expireTime or existing.expireTime
			}
			if util.stockpileAlerts[key] then util.stockpileAlerts[key] = nil end
			if existing.messageId then build.messageId = existing.messageId end
			util.updateStockpileEmbed(guild.id, build)
			message:replydel("Stockpile: [" .. build.name .. " @ "..build.loc.."] updated; expires " .. util:unixTimestamp(build.expireTime))
		else
			if not location then
				message:replydel("No existing stockpile named '"..name.."' found. Provide a location to create: Usage: !stockpile [name] [location] [code] <time>")
				message:delete(); return
			end
			util.updateStockpileEmbed(guild.id, { name = name, loc = location, code = code, expireTime = expireTime })
			message:replydel("Stockpile: [" .. name .. " - " .. location .. "] added to registry, will expire " .. util:unixTimestamp(expireTime))
		end
		message:delete()
	end
}
m.commands["allstockpiles"] = {
	cmd = "allstockpiles",
	abbreviation = "asp", -- May make it easier to type out.
	helper = "allstockpiles -- displays all registered stockpiles.",
	fields = {},
	func = function(message, args)
		print("lorem ipsum")
	end
}
m.commands["rmvstockpile"] = {
	cmd = "rmvstockpile",
	abbreviation = "rsp",
	helper = "rmvstockpile [name] -- removes a stockpile from data.",
	fields = {"string"},
	func = function(message, args)
		local name, key = args[2],args[2]:lower()
		if not name then
			message:replydel("Usage: !rmvstockpile [name]")
			message:delete(); return
		end
		local stockpiles = util:getData(message.guild.id, "stockpiles") or {}
		local stockpileChannel = util:getData(message.guild.id, "stockpileChannel")
		if stockpiles[key] then
			if util.stockpileAlerts[key] then
				util.stockpileAlerts[key] = nil
			end
			if stockpiles[key].messageId and stockpileChannel then
				local msg = util:grabmsg(message.guild.id, stockpileChannel.channelId, stockpiles[key].messageId)
				if msg then
					msg:delete()
				end
			end
			stockpiles[key] = nil
			util:setData(message.guild.id, "stockpiles", stockpiles)
			message:replydel("Deleting "..name.." from stockpile entry..")
		else
			message:replydel("Entry, "..name..", not found?")
		end
		message:delete()
	end
}
m.commands["addstockpilechannel"] = {
	cmd = "addstockpilechannel",
	helper = "addstockpilechannel -- marks the current channel a stockpile channel to add stockpiles & alerts",
	perms = {"manageChannels"},
	func = function(message, args)
		local guildId, channelId = message.guild.id, message.channel.id
		util:setData(guildId, "stockpileChannel", {guildId = guildId, channelId = channelId})
		message:replyq("Channel successfully marked as a stockpile channel for "..message.guild.name..". Use `!stockpile` to begin")
		message:delete()
	end
}
m.util = {}
m.util.stockpileAlerts = {}
function m.util.buildStockpileEmbed(guildObj, data)
	local orders = util:useEmoji("Orders")
	return util:buildEmbedPayload(true,
		(orders.." "..data.name.." | "..data.loc),
		("Stockpile code: `"..data.code.."` expires in "..util:unixTimestamp(data.expireTime)),
		Color(94, 180, 121),
		nil,nil,nil,nil,nil,
		discordia.Date():toISO('T','Z')
	)
end
function m.util.updateStockpileEmbed(guildId, data)
	local stockpileChannel = util:getData(guildId, "stockpileChannel")
	if not stockpileChannel then Log(2,"Tried to update a stockpile without a Stockpile Channel Cached") return end
	local guild = client:getGuild(guildId)
	local payload = util.buildStockpileEmbed(guild,data)
	if guild then
		local ch = guild:getChannel(stockpileChannel.channelId)
		if ch then
			if data.messageId then
				local chan = ch
				util:addToQueue(guildId, nil, function()
					local msg = chan:getMessage(data.messageId)
					if msg and msg.author == client.user then
						msg:setContent(payload.content or "")
						msg:setEmbed(payload.embed)
						data.messageId = msg.id
						local stockpiles = util:getData(guildId, "stockpiles") or {}
						stockpiles[data.name:lower()] = data
						util:setData(guildId, "stockpiles", stockpiles)
						return true
					else
						local sent = chan:send(payload)
						data.messageId = sent.id
						local stockpiles = util:getData(guildId, "stockpiles") or {}
						stockpiles[data.name:lower()] = data
						util:setData(guildId, "stockpiles", stockpiles)
						return true
					end
				end)
			else
				ch:sendq(payload,function(sent)
					data.messageId = sent.id
					local stockpiles = util:getData(guildId, "stockpiles") or {}
					stockpiles[data.name:lower()] = data
					util:setData(guildId, "stockpiles", stockpiles)
				end)
				return true
			end
		end
	end
end
m.event = {}
m.event["min"] = function(now)
	local guildObj
	local channelObj
	local txt
	local ok, status = safeCall(function()
		for currentGuild in client.guilds:iter() do
			guildObj = currentGuild
			local guildId = guildObj.id
			local stockpileChannel = util:getData(guildId, "stockpileChannel")
			local stockpiles = util:getData(guildId, "stockpiles") or {}
			if stockpileChannel then
				channelObj = guildObj:getChannel(stockpileChannel.channelId)
				if channelObj then
					for key2, data2 in pairs(stockpiles) do
						if data2.expireTime and (data2.expireTime - 18000) <= os.time() then
							if data2.expireTime <= os.time() then
								local alert = util.stockpileAlerts[key2]
								if not alert then
									util.stockpileAlerts[key2] = true
									txt = "`[⚠Alert]` - Stockpile, "..data2.name.." in "..data2.loc..", digitially expired.\n-# Use `!stockpile "..data2.name.." 2d1h` or whatever the time may be to refresh this.\n-# Or `!rmvstockpile "..data2.name.."` to delete it."
									Log(4,("["..guildObj.name.."] - "..txt))
									channelObj:senddel(txt,3600)
								end
							else
								local alert = util.stockpileAlerts[key2]
								if not alert then
									util.stockpileAlerts[key2] = os.time()
									txt = "`[⚠Alert]` - Stockpile, "..data2.name.." in "..data2.loc..", is about to expire. "..util:unixTimestamp(data2.expireTime).."\n-# Use `!stockpile "..data2.name.." 2d1h` or whatever the time may be to refresh this."
									Log(4,("["..guildObj.name.."] - "..txt))
									channelObj:senddel(txt,3600)
								elseif type(alert) == "number" then
									if (os.time() - alert) >= 3600 then
										util.stockpileAlerts[key2] = os.time()
										txt = "`[⚠Reminder]` - Stockpile, "..data2.name.." in "..data2.loc..", still expiring soon. "..util:unixTimestamp(data2.expireTime).."\n-# Use `!stockpile "..data2.name.." 2d1h` to refresh."
										Log(4,("["..guildObj.name.."] - "..txt))
										channelObj:senddel(txt,3600)
									end
								else
									error("util.stockpileAlerts["..key2.."] is type "..type(alert).."! Did it expire and get refreshed?")
								end
							end
						end
					end
				end
			end
		end
	end)
	errorHandle({CH = (channelObj and channelObj.id or nil), GD = (guildObj and guildObj.id or nil)}, (txt and {{name = "Latest Message", value = txt}} or nil),ok, status)
end
return m