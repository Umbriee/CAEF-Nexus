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
			return string.find(s, "%d+[dhm]") or string.find(s, ":")
		end
		local location, code, expireTime
		if isTimeFormat(arg3) then
			expireTime	= os.time() + util:parseTime(arg3)*3600
			code		= arg4 or (existing and existing.code)
			location	= arg5 or (existing and existing.loc)
		else
			location	= arg3 or (existing and existing.loc)
			code		= arg4 or (existing and existing.code)
			expireTime	= (arg5 and (os.time() + util:parseTime(arg5)*3600) or nil)
		end
		if not expireTime then expireTime = os.time() + 180000 end -- 2d1h, usual default.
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
			util.updateStockpileEmbed(guild.id, build, message.member)
			message:replydel("Stockpile: [" .. build.name .. " @ "..build.loc.."] updated; expires " .. util:unixTimestamp(build.expireTime))
		else
			if not location then
				message:replydel("No existing stockpile named '"..name.."' found. Provide a location to create: Usage: !stockpile [name] [location] [code] <time>")
				message:delete(); return
			end
			util.updateStockpileEmbed(guild.id, {name = name, loc = location, code = code, expireTime = expireTime}, message.member)
			message:replydel("Stockpile: ["..name.." - "..location.."] added to registry, will expire "..util:unixTimestamp(expireTime))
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
			if util.stockpileAlerts[key] then util.stockpileAlerts[key] = nil end
			if stockpiles[key].messageId and stockpileChannel then
				local msg = util:grabmsg(message.guild.id, stockpileChannel.channelId, stockpiles[key].messageId)
				if msg then
					msg:delete()
				end
			end
			stockpiles[key] = nil
			util:setData(message.guild.id, "stockpiles", stockpiles)
			util:logInChannel(message.guild.id,"Removed Stockpile '_"..name.."_'. By: "..util:getName(message.member))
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
function m.util.buildStockpileEmbed(guildObj, stockdata)
	local orders = util:useEmoji("Orders")
	return util:buildEmbedPayload(true,
		(orders.." Stockpile: "..stockdata.name.." | "..stockdata.loc),
		("Expiry: "..util:unixTimestamp(stockdata.expireTime)),
		Color(94, 180, 121),
		util:buildEmbedFields(
			util:buildEmbedField("Copyable Code:", "`"..stockdata.code.."`"),
			util:buildEmbedField("Commands:", "-# - Use `!stockpile "..stockdata.name.." [time]` to update! I.e. 2d1h for default usually. Or I.e. 8h.")
		),
		nil,nil,nil,nil,
		true
	)
end
local thankyous = {
	"Thanks! The stockpile timer has been freshly pecked into the log.",
	"Refreshed! Your private stash is safe from the public flock for a little longer.",
	"Thank you! An Avali has guarded the stockpile and declared it not lunch thanks to you.",
	"Stockpile refreshed. The birds will refrain from plundering the private goods.",
	"Thanks for stopping by! Your supplies have been tucked safely into the nest.",
	"Refresh complete. The timer has been extended, and the Avali guards remain on payroll.",
	"Thank you! A support Avali has renewed the stockpile before its expiry.",
	"The stockpile has been refreshed. We hid the public sign for now.",
	"Thanks! This stash will stay private for another two days and one hour.",
	"Refresh complete. No unauthorized paws, talons, or crates were involved during this time.",
	"Thank you for keeping the nest supplied. The inventory pecked itself in.",
	"Stockpile renewed! Your private items are still off the public menu.",
	"A bird checked the timer, an Avali checked the checklist, and both approved!",
	"Thanks! The expiry clock is reset; the loot stays reserved.",
	"Refresh complete. The stockpile has been thoroughly warned that it being public-grab is bad.",
	"Thank you! This stash now has extended time to avoid becoming community property.",
	"The timer is reset. Your stored goods can keep being dramatically mysterious.",
	"Stockpile refreshed. The nest guard has been informed of the extension.",
	"Renewed successfully. The Avali logistics team has stamped the crates.",
	"Thank you! We sent a tiny bird to guard the stockpile. On note it looks serious!",
	"Refresh complete. Your supplies remain private and smug.",
	"The clock has been reset. Please keep at least one crate per pecking bird.",
	"Thanks for refreshing! The stockpile has been moved out of danger of expiry.",
	"Stockpile renewed. Private stock remains private; the birds of the public are very disappointed.",
	"Thank you! Your supplies have been given a fresh timer, and a cozy nest.",
	"Refresh complete. The Avali quartermaster has completed the ritual.",
	"Thanks! We renewed the timer and made sure no one ate the paperwork -- _again_.",
	"The stockpile timer has been pecked forward successfully.",
	"Thank you! Your private inventory will not be joining the public scramble yet.",
	"Refresh complete. The nest has added two days and one hour to the pantry.",
	"Thanks! A carrier Avali has delivered the renewal to the right crate.",
	"The stockpile is renewed. The public may look, but it may not touch.",
	"Thank you for refreshing. Your stash has been exempted from imminent bird chaos.",
	"Timer reset! One Avali feather, one crate stamp, and one successful refresh.",
	"Stockpile refreshed. The expiry alarm has been temporarily banished.",
	"Thanks! The goods are still privately stored and feeling well protected.",
	"Renewal complete. The nest accountant approves this very normal use of feathers.",
	"Thank you! We have secured the timer; the supply birds may relax.",
	"Refresh complete. Another two days and one hour before the stockpile joins the public flock."
}
local stockpile_update = util:createButtonInteraction("stockpile.update","Refresh Stockpile(2d1h)","primary",function(inter,comp)
	local guildId = inter.member.guild.id
	local stockpiles = util:getData(guildId, "stockpiles") or {}
	local stockdata = false
	for key,data in pairs(stockpiles) do
		if data.messageId == inter.message.id then
			stockdata = data
			break
		end
	end
	if stockdata then
		stockdata.expireTime = os.time() + 180000
		util.updateStockpileEmbed(guildId, stockdata, inter.member)
		local txt = nil
		if math.random(0,1) <= 1 then
			txt = thankyous[math.random(#thankyous)]
		end
		inter:reply("Stockpile Refreshed!"..(txt and (" \n-# "..txt) or ""))
	else
		inter:reply("Err - Couldn't find stockpile!\n-# This may be caused by improper data saving(apologies) or the stockpile in the message no longer exists! Use `!stockpile` without any arguments to get a message on how to rebuild it!")
	end
end)
local stockmodule = util:getModule()
function m.util.updateStockpileEmbed(guildId, data, oUser)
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
					-- util:callModule(stockmodule, function()
						local msg = chan:getMessage(data.messageId)
						if msg and msg.author == client.user then
							msg:setContent(payload.content or "")
							msg:setEmbed(payload.embed)
							-- msg:updateComponents(stockpile_update,"test")
							data.messageId = msg.id
							local stockpiles = util:getData(guildId, "stockpiles") or {}
							stockpiles[data.name:lower()] = data
							util:setData(guildId, "stockpiles", stockpiles)
							util:logInChannel(guildId,"Updated Stockpile '_"..data.name.."_' in '_"..data.loc.."_'. New expiry: "..util:unixTimestamp(data.expireTime).."."..(oUser and " By: "..util:getName(oUser) or ""))
							return true
						else
							local sent = chan:sendComponent(payload,stockpile_update)
							if sent then
								data.messageId = sent.id
								local stockpiles = util:getData(guildId, "stockpiles") or {}
								stockpiles[data.name:lower()] = data
								util:setData(guildId, "stockpiles", stockpiles)
								util:logInChannel(guildId,"Updated Stockpile '_"..data.name.."_' in '_"..data.loc.."_'. New expiry: "..util:unixTimestamp(data.expireTime).."."..(oUser and " By: "..util:getName(oUser) or ""))
								return true
							else return false end
						end
					-- end)
				end,nil, stockmodule)
			else
				ch:sendqcomp(payload,function(sent)
					data.messageId = sent.id
					local stockpiles = util:getData(guildId, "stockpiles") or {}
					stockpiles[data.name:lower()] = data
					util:setData(guildId, "stockpiles", stockpiles)
					util:logInChannel(guildId,"Updated Stockpile '_"..data.name.."_' in '_"..data.loc.."_'. New expiry: "..util:unixTimestamp(data.expireTime).."."..(oUser and " By: "..util:getName(oUser) or ""))
				end,stockpile_update,stockmodule)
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
									txt = "`[⚠|Alert]>>` - Stockpile, "..data2.name.." in "..data2.loc..", digitially expired.\n-# Use `!stockpile "..data2.name.." 2d1h` or whatever the time may be to refresh this.\n-# Or `!rmvstockpile "..data2.name.."` to delete it."
									Log(4,("["..guildObj.name.."] - "..txt))
									channelObj:senddel(txt,3600)
								end
							else
								local alert = util.stockpileAlerts[key2]
								if not alert then
									util.stockpileAlerts[key2] = os.time()
									txt = "`[⚠|Alert]>>` - Stockpile, "..data2.name.." in "..data2.loc..", is about to expire. "..util:unixTimestamp(data2.expireTime).."\n-# Use `!stockpile "..data2.name.." 2d1h` or whatever the time may be to refresh this."
									Log(4,("["..guildObj.name.."] - "..txt))
									channelObj:senddel(txt,3600)
								elseif type(alert) == "number" then
									if (os.time() - alert) >= 3600 then
										util.stockpileAlerts[key2] = os.time()
										txt = "`[⚠Reminder]>>` - Stockpile, "..data2.name.." in "..data2.loc..", still expiring soon. "..util:unixTimestamp(data2.expireTime).."\n-# Use `!stockpile "..data2.name.." 2d1h` to refresh."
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