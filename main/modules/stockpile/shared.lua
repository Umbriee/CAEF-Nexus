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
		local function isTimeFormat(s)
			if not s then return false end
			return string.find(s, "%d+[dhm]") or string.find(s, ":")
		end
		local location, code, expireTime
		if isTimeFormat(arg3) then
			expireTime	= arg3
			code		= arg4
			location	= arg5
		else
			location	= arg3
			code		= arg4
			expireTime	= arg5
		end
		local result = util.updateStockpile(guild.id, name, location, code, expireTime, message.member)
		if result.error == "no_channel" then
			message:replydel("No stockpile channel found in server registry, add with `!addstockpilechannel`!")
		elseif result.error == "no_code" then
			message:replydel("No code field found, Usage: !stockpile [name] [location or newly refreshed time] [code] <time remaining or 2d1h>")
		elseif result.error == "no_location" then
			message:replydel("No existing stockpile named '"..name.."' found. Provide a location to create: Usage: !stockpile [name] [location] [code] <time>")
		elseif result.error == "invalid_time" then
			message:replydel("Invalid time field. Use a value like 2d1h, 8h, 90m, or 12:30.")
		elseif result.ok then
			if result.created then
				message:replydel("Stockpile: ["..result.stockpile.name.." - "..result.stockpile.loc.."] added to registry, will expire "..util:unixTimestamp(result.stockpile.expireTime))
			else
				message:replydel("Stockpile: [" .. result.stockpile.name .. " @ "..result.stockpile.loc.."] updated; expires " .. util:unixTimestamp(result.stockpile.expireTime))
			end
		else
			message:replydel("Could not update stockpile '"..name.."'")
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
		local name = args[2]
		if not name then
			message:replydel("Usage: !rmvstockpile [name]")
			message:delete(); return
		end
		local result = util.removeStockpile(message.guild.id, name, message.member)
		if result.ok then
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
local STOCKPILE_ALERT_WINDOW = 18000
local STOCKPILE_REMINDER_INTERVAL = 3600

function m.util.updateStockpile(guildId, name, location, code, expireTime, oUser)
	if not guildId or not name or name == "" then return {ok = false, error = "invalid_args"} end
	if not util:getData(guildId, "stockpileChannel") then return {ok = false, error = "no_channel"} end
	local key			= name:lower()
	local stockpiles	= util:getData(guildId, "stockpiles") or {}
	local existing		= stockpiles[key]

	code		= code		or (existing and existing.code)
	location	= location	or (existing and existing.loc)
	if not code then		return {ok = false, error = "no_code"} end
	if not location then	return {ok = false, error = "no_location"} end
	local expireTimestamp
	if expireTime == nil then
		expireTimestamp = os.time() + util:parseTime("2d1h") * 3600
	elseif type(expireTime) == "number" then
		expireTimestamp = expireTime
	else
		local hours = util:parseTime(expireTime)
		if not hours or hours == false then return {ok = false, error = "invalid_time"} end
		expireTimestamp = os.time() + hours * 3600
	end

	local stockpile = {
		name		= existing and existing.name or name,
		loc			= location,
		code		= code,
		expireTime	= expireTimestamp
	}
	if existing and existing.messageId then stockpile.messageId = existing.messageId end

	util.stockpileAlerts[key] = nil
	util.updateStockpileEmbed(guildId, stockpile, oUser)
	return {
		ok = true,
		created = not existing,
		stockpile = stockpile
	}
end

function m.util.removeStockpile(guildId, name, oUser)
	if not guildId or not name or name == "" then return {ok = false, error = "invalid_args"} end

	local key			= name:lower()
	local stockpiles	= util:getData(guildId, "stockpiles") or {}
	local stockpile		= stockpiles[key]
	if not stockpile then return {ok = false, error = "not_found"} end

	util.stockpileAlerts[key] = nil
	local stockpileChannel = util:getData(guildId, "stockpileChannel")
	if stockpile.messageId and stockpileChannel then
		local msg = util:grabmsg(guildId, stockpileChannel.channelId, stockpile.messageId)
		if msg then msg:delete() end
	end

	local removed = {
		name	= stockpile.name or name,
		loc		= stockpile.loc,
		code	= stockpile.code
	}
	stockpiles[key] = nil
	util:setData(guildId, "stockpiles", stockpiles)
	util:logInChannel(
		guildId,
		"Removed Stockpile '_"..removed.name.."_' in '_"..(removed.loc or "ERR").."_,'"..
		(removed.code and " with a code of: `"..removed.code.."`" or "ERR")..
		(oUser and ". By: "..util:getName(oUser) or "")
	)
	return {ok = true, stockpile = removed}
end

m.util.setStockpile		= m.util.updateStockpile
m.util.deleteStockpile	= m.util.removeStockpile

function m.util.refreshStockpile(guildId, name, expireTime, oUser)
	if not guildId or not name or name == "" then
		return {ok = false, error = "invalid_args"}
	end
	local stockpiles = util:getData(guildId, "stockpiles") or {}
	local stockpile = stockpiles[name:lower()]
	if not stockpile then
		return {ok = false, error = "not_found"}
	end
	return m.util.updateStockpile(guildId, stockpile.name, stockpile.loc, stockpile.code, expireTime or "2d1h", oUser)
end

function m.util.markStockpileExpiryRead(guildId, name)
	if not guildId or not name or name == "" then return {ok = false, error = "invalid_args"} end
	local stockpileKey = name:lower()
	local stockpiles = util:getData(guildId, "stockpiles") or {}
	local stockpile = stockpiles[stockpileKey]
	if not stockpile then return {ok = false, error = "not_found"} end
	local now = os.time()
	local expireTime = stockpile.expireTime
	if not expireTime or expireTime <= now or expireTime - now > STOCKPILE_ALERT_WINDOW then return {ok = false, error = "not_in_warning_window", stockpile = stockpile} end
	if util.stockpileAlerts[stockpileKey] == "read" then return {ok = false, error = "already_marked_read"} end
	local alert = util.stockpileAlerts[stockpileKey]
	if alert ~= true then util.stockpileAlerts[stockpileKey] = "read" end
	return {ok = true, stockpile = stockpile}
end

function m.util.buildStockpileEmbed(guildObj, stockdata)
	local orders = util:useEmoji("Orders")
	return util:buildEmbedPayload(true,
		(orders.." Stockpile: "..stockdata.name.." | "..stockdata.loc),
		("Expiry: "..util:unixTimestamp(stockdata.expireTime)),
		Color(94, 180, 121),
		util:buildEmbedFields(
			util:buildEmbedField("Copyable Code:", "`"..stockdata.code.."`"),
			util:buildEmbedField("Commands:", "-# - Use `!stockpile "..stockdata.name.." [time]` to update! I.e. 2d1h for default usually. Or another i.e. 8h.\n-# - Use `!rmvstockpile "..stockdata.name.."` to remove it from the listing!")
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
local stockmodule = util:getModule()
local stockpile_update	= util:createButtonInteraction("stockpile.update","Refresh Stockpile(2d1h)","primary",function(inter,comp)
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
		util.updateStockpile(guildId, stockdata.name, stockdata.loc, stockdata.code, "2d1h", inter.member)
		local txt = nil
		if math.random(0,1) <= 1 then
			txt = thankyous[math.random(#thankyous)]
		end
		inter:reply("Stockpile Refreshed!"..(txt and (" \n-# "..txt) or ""))
	else
		inter:reply("Err - Couldn't find stockpile!\n-# This may be caused by improper data saving(apologies) or the stockpile in the message no longer exists! Use `!stockpile` without any arguments to get a message on how to rebuild it!")
	end
end)
local stockpile_read	= util:createButtonInteraction("stockpile.read","Mark Stockpile Expiry Warning as Read","secondary",function(inter,comp)
	local guildId = inter.member.guild.id
	local stockpiles = util:getData(guildId, "stockpiles") or {}
	local stockdata
	for _,data in pairs(stockpiles) do
		if data.messageId == inter.message.id then
			stockdata = data
			break
		end
	end
	if stockdata then
		local result = util.markStockpileExpiryRead(guildId, stockdata.name)
		if result.ok then
			inter:reply("Stockpile expiry warning marked read.\n-# This does not hide final expiry alert!")
			local stockpileChannel	= util:getData(guildId, "stockpileChannel")
			if stockpileChannel then
				local channelObj = inter.member.guild:getChannel(stockpileChannel.channelId)
				if channelObj then
					channelObj:senddel("Stockpile '_"..stockdata.name.."_' warning marked as read by _"..util:getName(inter.member).."_.", 3600)
				end
			end
		elseif result.error == "not_in_warning_window" then
			inter:reply("This stockpile is not actively under the expiry warning time.")
		elseif result.error == "already_marked_read" then
			inter:reply("This stockpile is already marked read!")
		else
			inter:reply("Err - Couldn't mark stockpile warning as read!")
		end
	else
		inter:reply("Err - Couldn't find stockpile!")
	end
end)
local stockpile_remove	= util:createButtonInteraction("stockpile.remove","Remove Stockpile","danger",function(inter,comp)
	local guildId = inter.member.guild.id
	local stockpiles = util:getData(guildId, "stockpiles") or {}
	local stockdata
	for _,data in pairs(stockpiles) do
		if data.messageId == inter.message.id then
			stockdata = data
			break
		end
	end
	if stockdata then
		local result = util.removeStockpile(guildId, stockdata.name, inter.member)
		if result.ok then
			inter:reply("Stockpile Removed!")
		else
			inter:reply("Err - Couldn't remove stockpile!")
		end
	else
		inter:reply("Err - Couldn't find stockpile!")
	end
end)
local stockpile_control = discordia.Components {stockpile_update, stockpile_read, stockpile_remove}
function m.util.updateStockpileEmbed(guildId, data, oUser)
	local stockpileChannel = util:getData(guildId, "stockpileChannel")
	if not stockpileChannel then Log(2,"Tried to update a stockpile without a Stockpile Channel Cached") return end
	local guild = client:getGuild(guildId)
	local payload = util.buildStockpileEmbed(guild,data)
	if guild then
		local ch = guild:getChannel(stockpileChannel.channelId)
		if ch then
			if data.messageId then
				util:addToQueue(guildId, nil, function()
					local msg = ch:getMessage(data.messageId)
					if msg and msg.author == client.user then
						msg:setContent(payload.content or "")
						msg:setEmbed(payload.embed)
						data.messageId = msg.id
						local stockpiles = util:getData(guildId, "stockpiles") or {}
						stockpiles[data.name:lower()] = data
						util:setData(guildId, "stockpiles", stockpiles)
						util:logInChannel(guildId,"Updated Stockpile '_"..data.name.."_' in '_"..data.loc.."_'. New expiry: "..util:unixTimestamp(data.expireTime).."."..(oUser and " By: "..util:getName(oUser) or ""))
						return true
					else
						local sent = ch:sendComponent(payload,stockpile_control)
						if sent then
							data.messageId = sent.id
							local stockpiles = util:getData(guildId, "stockpiles") or {}
							stockpiles[data.name:lower()] = data
							util:setData(guildId, "stockpiles", stockpiles)
							util:logInChannel(guildId,"Updated Stockpile '_"..data.name.."_' in '_"..data.loc.."_'. New expiry: "..util:unixTimestamp(data.expireTime).."."..(oUser and " By: "..util:getName(oUser) or ""))
							return true
						else return false end
					end
				end,nil, stockmodule)
			else
				ch:sendqcomp(payload,function(sent)
					data.messageId = sent.id
					local stockpiles = util:getData(guildId, "stockpiles") or {}
					stockpiles[data.name:lower()] = data
					util:setData(guildId, "stockpiles", stockpiles)
					util:logInChannel(guildId,"Updated Stockpile '_"..data.name.."_' in '_"..data.loc.."_'. New expiry: "..util:unixTimestamp(data.expireTime).."."..(oUser and " By: "..util:getName(oUser) or ""))
				end,stockpile_control,stockmodule)
				return true
			end
		end
	end
end
local function sendStockpileAlert(channelObj, guildObj, key, stockpile, now)
	local expireTime = stockpile.expireTime
	if not expireTime or expireTime - now > STOCKPILE_ALERT_WINDOW then return nil end
	local alert = util.stockpileAlerts[key]
	if expireTime <= now then
		if alert == true then return nil end
		util.stockpileAlerts[key] = true
		local message = "`[⚠|Alert]>>` - Stockpile, "..stockpile.name.." in "..stockpile.loc..", digitally expired.\n-# Use `!stockpile "..stockpile.name.." 2d1h` or whatever the time may be to refresh this.".."\n-# Or `!rmvstockpile "..stockpile.name.."` to delete it."
		Log(4, "["..guildObj.name.."] - "..message)
		channelObj:senddel(message, 3600)
		return message
	end
	if alert == "read" or alert == true then return nil end
	if not alert then
		util.stockpileAlerts[key] = now
		local message = "`[⚠|Alert]>>` - Stockpile, "..stockpile.name.." in "..stockpile.loc..", is about to expire. "..util:unixTimestamp(expireTime).."\n-# Use `!stockpile "..stockpile.name.." 2d1h` or whatever the time may be to refresh this."
		Log(4, "["..guildObj.name.."] - "..message)
		channelObj:senddel(message, 3600)
		return message
	end

	if type(alert) == "number" then
		if now - alert < STOCKPILE_REMINDER_INTERVAL then return nil end
		util.stockpileAlerts[key] = now
		local message = "`[⚠Reminder]>>` - Stockpile, "..stockpile.name.." in "..stockpile.loc..", still expiring soon. "..util:unixTimestamp(expireTime).."\n-# Use `!stockpile "..stockpile.name.." 2d1h` to refresh."
		Log(4, "["..guildObj.name.."] - "..message)
		channelObj:senddel(message, 3600)
		return message
	end
	error("util.stockpileAlerts["..key.."] is type "..type(alert).."!")
end

m.event = {}
m.event["min"] = function(now) --==| reminder: Now is a table value.
	local guildObj,channelObj,txt
	local ok, status = safeCall(function()
		for currentGuild in client.guilds:iter() do
			guildObj = currentGuild
			local guildId = guildObj.id
			local stockpileChannel	= util:getData(guildId, "stockpileChannel")
			local stockpiles		= util:getData(guildId, "stockpiles") or {}
			if stockpileChannel then
				channelObj = guildObj:getChannel(stockpileChannel.channelId)
				if channelObj then
					for key,stockpile in pairs(stockpiles) do
						local alertMessage = sendStockpileAlert(channelObj, guildObj, key, stockpile, os.time())
						if alertMessage then
							txt = alertMessage
						end
					end
				end
			end
		end
	end)
	errorHandle({CH = (channelObj and channelObj.id or nil), GD = (guildObj and guildObj.id or nil)}, (txt and {{name = "Latest Message", value = txt}} or nil),ok, status)
end
return m