local moduleutil = {}
function moduleutil.computeDerived(entry, guildId)
	local sp = tonumber(entry.stockpile) or 0
	local cons = tonumber(entry.consumption)
	local rcalls = tonumber(entry.recipeCalls)
	local rmins = tonumber(entry.recipeMins)
	if sp > 0 and rcalls and rmins and rcalls > 0 and rmins > 0 then
		entry.time_h = ((sp / rcalls) * rmins) / 60
		entry.msupp12 = (12 * 60 * rcalls) / rmins
		entry.msupp24 = (24 * 60 * rcalls) / rmins
		entry.msupp48 = (48 * 60 * rcalls) / rmins
	elseif sp > 0 and cons and cons > 0 then
		entry.time_h = sp / cons
		entry.msupp12 = cons * 12
		entry.msupp24 = cons * 24
		entry.msupp48 = cons * 48
	else
		entry.time_h = entry.time_h or 0
		entry.msupp12 = entry.msupp12 or 0
		entry.msupp24 = entry.msupp24 or 0
		entry.msupp48 = entry.msupp48 or 0
	end
	if not entry.lastUpdate then entry.lastUpdate = os.time() end
	entry.unixTime = math.floor((entry.lastUpdate + (entry.time_h * 3600))) or os.time()
	--if entry.time_h then entry.time_h = math.floor(entry.time_h*10)/10 end
	for _,key in ipairs({'msupp12','msupp24','msupp48'}) do if entry[key] then entry[key]=math.floor(entry[key]*10)/10 end end
	if not entry.isGenerator then
		local txt = "Computing MSupp site: '"..entry.name.."' with "..util:formatShort(sp).." in stockpile, and "..cons.."MSupps at an hourly rate."
		util:logInChannel(guildId, txt)
		logger:log(3,txt)
	else
		local txt = "Computing Gen   Site: '"..entry.name.."' with "..util:formatShort(sp).." in stockpile, with a call of "..rcalls.." every "..util:formatTime(rmins or -1).."."
		util:logInChannel(guildId, txt)
		logger:log(3,txt)
	end
end
function moduleutil.renderEmbed(entry)
	local color_ok = discordia.Color.fromRGB(114,137,218).value
	local color_warn = discordia.Color.fromRGB(255,80,80).value
	local color = (tonumber(entry.time_h or 0) < 12) and color_warn or color_ok
	local fields = {
		{ name = "Site/Gen", value = entry.name or "N/A", inline = true },
		{ name = "Stockpile", value = tostring(entry.stockpile or "N/A"), inline = true },
		{ name = "Consumption / Calls", value = tostring(entry.consumption or entry.recipeCalls or "N/A"), inline = true },
		{ name = "Time (h)", value = tostring(entry.time_h or "N/A"), inline = true },
		{ name = "Recipe (calls/mins)", value = (entry.recipeCalls and entry.recipeMins) and (tostring(entry.recipeCalls).." / "..tostring(entry.recipeMins)) or "N/A", inline = true },
		{ name = "MSupp (12/24/48)", value = table.concat({tostring(entry.msupp12 or "N/A"), tostring(entry.msupp24 or "N/A"), tostring(entry.msupp48 or "N/A")}, " / "), inline = false },
	}
	return { embed = { title = (entry.isGenerator and "Generator — " or "MSupp — ")..(entry.name or "Unknown"), fields = fields, color = color, timestamp = discordia.Date():toISO('T','Z') } }
end
function moduleutil.buildSummaryEmbed(guildId)
	local orders,maints = util:useEmoji("Orders"),util:useEmoji("LoreFlask")
	local entries = util:getData(guildId, "upkeepEntries") or {}
	local msupps = {}
	local gens = {}
	local lowestM = nil -- storing like { time = num, entry = site } yadda yadda
	local lowestG = nil
	local totals = {m = {stockpile = 0, msupp12 = 0, msupp24 = 0, msupp48 = 0}, g = {stockpile = 0, msupp12 = 0, msupp24 = 0, msupp48 = 0}}
	for _,entry in pairs(entries) do
		local stockpile = tonumber(entry.stockpile) or 0
		local ms12 = tonumber(entry.msupp12) or 0
		local ms24 = tonumber(entry.msupp24) or 0
		local ms48 = tonumber(entry.msupp48) or 0
		local time_h = math.floor(tonumber(entry.time_h)*10)/10
		if entry.isGenerator then
			table.insert(gens, entry)
			totals.g.stockpile = totals.g.stockpile + stockpile
			totals.g.msupp12 = totals.g.msupp12 + ms12
			totals.g.msupp24 = totals.g.msupp24 + ms24
			totals.g.msupp48 = totals.g.msupp48 + ms48
			if not lowestG or time_h < lowestG.time then
				lowestG = { time = time_h, entry = entry }
			elseif not lowestG then
				lowestG = { time = time_h, entry = entry }
			end
		else
			table.insert(msupps, entry)
			totals.m.stockpile = totals.m.stockpile + stockpile
			totals.m.msupp12 = totals.m.msupp12 + ms12
			totals.m.msupp24 = totals.m.msupp24 + ms24
			totals.m.msupp48 = totals.m.msupp48 + ms48
			if not lowestM or time_h < lowestM.time then
				lowestM = { time = time_h, entry = entry }
			elseif not lowestM then
				lowestM = { time = time_h, entry = entry }
			end
		end
		if not entry.lastUpdate then entry.lastUpdate = os.time() end
	end
	util:setData(guildId, "upkeepEntries", entries)
	local function name_cmp(a,b)
		local na = (a.name or ""):lower()
		local nb = (b.name or ""):lower()
		return na < nb
	end
	table.sort(gens, name_cmp)
	table.sort(msupps, name_cmp)
	local fields = {}
	--==[ MSupps Spreadsheet ]==-- 
	if #msupps > 0 then
		table.insert(fields, { name = "Totals (Stockpile | MSupp [12, 24, 48])", value = string.format("`%s`  | `%s`, `%s`, `%s`",
			util:formatShort(totals.m.stockpile), util:formatShort(totals.m.msupp12), util:formatShort(totals.m.msupp24), util:formatShort(totals.m.msupp48)), inline = false })

		local lowestUnixTimeM = lowestM.entry.unixTime or os.time()
		local lines = {}
		for _,entry in ipairs(msupps) do
			local time = tonumber(entry.time_h) or 0
			local tcol = (time < 24) and ((time < 12) and "- ⚠" or "!") or "+"
			table.insert(lines, string.format("%s %s, %s | >%sh |%sm/hr| %s, %s, %s", 
				tcol, entry.name, util:formatShort(tonumber(entry.stockpile) or 0), tostring(util:roundNumber(entry.time_h) or "N/A"), entry.consumption,
					util:formatShort(tonumber(entry.msupp12) or 0), util:formatShort(tonumber(entry.msupp24) or 0), util:formatShort(tonumber(entry.msupp48) or 0)))
		end
		local lines2 = {}
		for _,entry in ipairs(msupps) do
			table.insert(lines2,string.format("%s last updated %s | ETA to runout %s", entry.name, ("<t:"..(entry.lastUpdate or os.time())..":R>"), ("<t:"..(entry.unixTime or os.time())..":R>")))
		end
		table.insert(fields, { name = (maints.." MSupp Sites"),		value = "```diff\n" .. table.concat(lines, "\n") .. "\n```", inline = false })
		table.insert(fields, { name = "Update Times",		value = ("-# - "..table.concat(lines2, "\n-# - ").."\nLowest Site:\n- "..lowestM.entry.name.." has >"..tostring(lowestM.time).."h, will run out ~<t:"..lowestUnixTimeM..":R>"), inline = false })
	end
	
	--==[ Generators Spreadsheet ]==--
	if #gens > 0 then
		table.insert(fields, { name = (orders.." Totals (Stockpile | Fuel [12, 24, 48])"), value = string.format("`%s`  | `%s`, `%s`, `%s`",
			util:formatShort(totals.g.stockpile), util:formatShort(totals.g.msupp12), util:formatShort(totals.g.msupp24), util:formatShort(totals.g.msupp48)), inline = false })
		local lowestUnixTimeG = lowestG.entry.unixTime or os.time()
		local lines = {}
		for _,entry in ipairs(gens) do
			local time = tonumber(entry.time_h) or 0
			local tcol = (time < 24) and ((time < 12) and "- ⚠" or "! ") or "+ "
			table.insert(lines, string.format("%s %s, %s | >%sh |%sx%sm| %s, %s, %s",
				tcol, entry.name, util:formatShort(tonumber(entry.stockpile) or 0), tostring(util:roundNumber(entry.time_h) or "N/A"),
					tostring(entry.recipeCalls or "N/A"), util:formatTime(entry.recipeMins or -1),
						util:formatShort(tonumber(entry.msupp12) or 0), util:formatShort(tonumber(entry.msupp24) or 0), util:formatShort(tonumber(entry.msupp48) or 0)))
		end
		local lines2 = {}
		for _,entry in ipairs(gens) do
			table.insert(lines2,string.format("%s last updated %s | ETA to runout %s", entry.name, ("<t:"..(entry.lastUpdate or os.time())..":R>"), ("<t:"..(entry.unixTime or os.time())..":R>")))
		end
		table.insert(fields, { name = (orders.." Generators"),			value = "```diff\n" .. table.concat(lines, "\n") .. "\n```", inline = false })
		table.insert(fields, { name = "Lowest Gen Site",	value = ("-# - "..table.concat(lines2, "\n-# - ").."\nLowest Site:\n- "..lowestG.entry.name.." has >"..tostring(lowestG.time).."h, will run out ~<t:"..lowestUnixTimeG..":R>"), inline = false })
	end
	if #fields <= 0 then
		table.insert(fields, { name = "No data", value = "No data found. Is this a mistake?", inline = false })
	end

	return {
		embed = {
			title = (orders.." Logistics Summary"),
			description = "Summary of MSupps and Generators\n-# Use either; `!create` `!creategen` or `!update` to get more info on how to write to the logi-summary",
			fields = fields,
			color = discordia.Color.fromRGB(114,137,218).value,
			timestamp = discordia.Date():toISO('T','Z')
		}
	}
end
function moduleutil.updateSummaryMessage(channel)
	local payload = util.buildSummaryEmbed(channel.guild.id)
	local saved = util:getData(channel.guild.id, "savedSummary") or {}
	if saved.messageId and saved.channelId then
		local ok, err = safeCall(function()
			local chnl = channel
			util:addToQueue(chnl.guild, nil, function()
				local ch = client:getChannel(saved.channelId)
				if ch then
					local msg = ch:getMessage(saved.messageId)
					if msg and msg.author == client.user then
						local data = msg
						data:setContent(payload.content or "")
						data:setEmbed(payload.embed)
						return true
					end
				end
			end)
			return false
		end)
		if ok then return end
	end
	local target = channel
	if not target then
		if saved.channelId then target = client:getChannel(saved.channelId) end
	end
	if not target then return end
	local data = target
	target:sendq(payload,function(sent)
		util:setData(channel.guild.id, "savedSummary", { channelId = data.id, messageId = sent.id })
	end)
end
return moduleutil