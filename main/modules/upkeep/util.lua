local moduleutil = {}
function moduleutil.computeDerived(entry, guildId, oUser)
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
	local uname = util:getName(oUser)
	util:logInChannel(guildId,"`[ⓘ|UpKeep]>>` - Parsing "..(entry.isGenerator and "Gen" or "MSupp").." Site: '_"..entry.name.."_' with _"..util:formatShort(sp).."_ in stockpile, and _"..(entry.isGenerator and (rcalls.."_ calls every _"..util:formatTime(rmins or -1).."_.") or (cons.." MSupps/hr_."))..(oUser and "  - _Called by: "..uname.."_" or ""))
end

local function statusMarker(time_h)
	if time_h < 12 then return "- ⚠"
	elseif time_h < 24 then return "! ⓘ"
	else return "+ ✓" end
end

local function nameSort(a, b)
	return (a.name or ""):lower() < (b.name or ""):lower()
end

local function buildSupplySection(fields, section, config)
	local entries = section.entries
	if #entries == 0 then return end

	table.insert(fields, util:buildEmbedField(
		config.totalsTitle,
		string.format("`%s`  | `%s`, `%s`, `%s`\n-# - Total %s needed to upkeep all sites for 12, 24, and 48 hours!",
			util:formatShort(section.totals.stockpile),
			util:formatShort(section.totals.msupp12),
			util:formatShort(section.totals.msupp24),
			util:formatShort(section.totals.msupp48),
			config.resourcePlural),
		false
	))

	local lines = {}
	for _,entry in ipairs(entries) do
		local time_h = tonumber(entry.time_h) or 0
		local detail
		if entry.isGenerator then
			detail = string.format("%sx%sm",
				tostring(entry.recipeCalls or "N/A"),
				util:formatTime(entry.recipeMins or -1))
		else
			detail = tostring(entry.consumption or "N/A").."m/hr"
		end
		table.insert(lines, string.format("%s %s, %s | >%sh |%s| %s, %s, %s",
			statusMarker(time_h),
			entry.name,
			util:formatShort(tonumber(entry.stockpile) or 0),
			tostring(util:roundNumber(time_h) or "N/A"),
			detail,
			util:formatShort(tonumber(entry.msupp12) or 0),
			util:formatShort(tonumber(entry.msupp24) or 0),
			util:formatShort(tonumber(entry.msupp48) or 0)))
	end

	local updateLines = {}
	for _,entry in ipairs(entries) do
		table.insert(updateLines, string.format("%s last updated %s | ETA to runout %s",
			entry.name,
			"<t:"..(entry.lastUpdate or os.time())..":R>",
			"<t:"..(entry.unixTime or os.time())..":R>"))
	end

	table.insert(fields, util:buildEmbedField(
		config.totalsPrefix.." "..config.sectionTitle,
		"```diff\n"..table.concat(lines, "\n").."\n```",
		false
	))

	local lowestUnixTime = section.lowest.entry.unixTime or os.time()
	table.insert(fields, util:buildEmbedField(
		config.lowestTitle,
		"-# - "..table.concat(updateLines, "\n-# - ")..
			"\nLowest Site:\n- "..section.lowest.entry.name.." has >"..tostring(section.lowest.time)..
			"h, will run out ~<t:"..lowestUnixTime..":R>",
		false
	))
end

function moduleutil.buildSummaryEmbed(guildId)
	local orders,maints,gear = util:useEmoji("Orders"),util:useEmoji("LoreFlask"),util:useEmoji("btGear")
	local entries = util:getData(guildId, "upkeepEntries") or {}
	local sections = {
		msupp = {
			entries = {},
			totals = {stockpile = 0, msupp12 = 0, msupp24 = 0, msupp48 = 0},
			lowest = nil
		},
		generator = {
			entries = {},
			totals = {stockpile = 0, msupp12 = 0, msupp24 = 0, msupp48 = 0},
			lowest = nil
		}
	}
	for _,entry in pairs(entries) do
		local stockpile				= tonumber(entry.stockpile) or 0
		local ms12,ms24,ms48		= tonumber(entry.msupp12) or 0, tonumber(entry.msupp24) or 0, tonumber(entry.msupp48) or 0
		local time_h				= util:roundNumber(tonumber(entry.time_h) or 0)
		local section				= entry.isGenerator and sections.generator or sections.msupp
		table.insert(section.entries, entry)
		section.totals.stockpile	= section.totals.stockpile + stockpile
		section.totals.msupp12		= section.totals.msupp12 + ms12
		section.totals.msupp24		= section.totals.msupp24 + ms24
		section.totals.msupp48		= section.totals.msupp48 + ms48
		if not section.lowest or time_h < section.lowest.time then
			section.lowest = {time = time_h, entry = entry}
		end
		if not entry.lastUpdate then entry.lastUpdate = os.time() end
	end
	util:setData(guildId, "upkeepEntries", entries)
	table.sort(sections.msupp.entries, nameSort)
	table.sort(sections.generator.entries, nameSort)
	local fields = {}
	buildSupplySection(fields, sections.msupp, {
		totalsPrefix	= maints,
		totalsTitle		= "Totals (Stockpile | MSupp [12, 24, 48])",
		resourcePlural	= "MSupps",
		sectionTitle	= "MSupp Sites",
		lowestTitle		= "Update Times"
	})
	buildSupplySection(fields, sections.generator, {
		totalsPrefix	= gear,
		totalsTitle		= orders.." Totals (Stockpile | Fuel [12, 24, 48])",
		resourcePlural	= "fuel",
		sectionTitle	= "Generators",
		lowestTitle		= "Lowest Gen Site"
	})
	if #fields <= 0 then
		table.insert(fields, util:buildEmbedField("No data", "No data found. Is this a mistake?", false))
	end

	return util:buildEmbedPayload(false,
		orders.." Logistics Summary",
		"Summary of MSupps and Generators\n-# Use `!create`, `!creategen`, or `!update` _(Without arguments to get help!)_ to manage the logistics summary",
		discordia.Color.fromRGB(114,137,218).value,
		util:buildEmbedFields(fields),
		nil, nil, nil, nil, true
	)
end
function moduleutil.updateSummaryMessage(channel)
	local payload = util.buildSummaryEmbed(channel.guild.id)
	local saved = util:getData(channel.guild.id, "savedSummary") or {}
	if saved.messageId and saved.channelId then
		local ok = safeCall(function()
			util:addToQueue(channel.guild, nil, function()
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
	target:sendq(payload,function(sent) util:setData(channel.guild.id, "savedSummary", { channelId = data.id, messageId = sent.id }) end)
end
return moduleutil