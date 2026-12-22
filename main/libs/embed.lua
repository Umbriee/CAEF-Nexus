local util = {}

--[=[
@m buildEmbedPayload
@t util
@p silent boolean|nil Whether the message should suppress notifications
@p title string|nil Embed title
@p description string|nil Embed description
@p color number|nil Embed color
@p fields table|nil Embed fields
@p footer table|nil Embed footer
@p thumbnail string|nil Thumbnail image URL
@p image string|nil Main image URL
@p author table|nil Embed author
@p timestamp string|boolean|nil ISO-8601 timestamp, or true for the current time
@r table Discord embed payload
@d Builds a Discord message payload containing an embed.
]=]
function util:buildEmbedPayload(silent, title, description, color, fields, footer, thumbnail, image, author, timestamp)
	if timestamp == true then
		timestamp = discordia.Date():toISO('T', 'Z')
	end
	return {
		silent = silent,
		embed = {
			author		= author,
			title		= title or "N/A",
			description	= description or "N/A",
			color		= color or discordia.Color.fromRGB(255, 255, 255).value,
			fields		= fields,
			thumbnail	= thumbnail and { url = thumbnail } or nil,
			image		= image and { url = image } or nil,
			footer		= footer,
			timestamp	= timestamp
		}
	}
end

--[=[
@m buildEmbedField
@t util
@p name string|nil Field name
@p value string|nil Field value
@p inline boolean|nil Whether the field should be inline
@r table Discord embed field
@d Builds a Discord embed field.
]=]
function util:buildEmbedField(name, value, inline)
	return {
		name = tostring(name or "N/A"),
		value = tostring(value or "N/A"),
		inline = inline == true
	}
end


--[=[
@m buildEmbedFooter
@t util
@p text string|nil Footer text
@p icon_url string|nil Footer icon URL
@r table Discord embed footer
@d Builds a Discord embed footer.
]=]
function util:buildEmbedFooter(text, icon_url)
	return {
		text = tostring(text or ""),
		icon_url = icon_url or nil
	}
end


--[=[
@m buildEmbedAuthor
@t util
@p name string|nil Author name
@p url string|nil Author URL
@p iconurl string|nil Author icon URL
@r table Discord embed author
@d Builds a Discord embed author.
]=]
function util:buildEmbedAuthor(name,url,iconurl)
	return {
		name = name and tostring(name) or nil,
		url = url and tostring(url) or nil,
		icon_url = iconurl and tostring(iconurl) or nil
	}
end
--[=[
@m buildEmbedFields
@t util
@p ... any Number of embed fields to include -- See buildEmbedField for field structure, _or just throw it in as is._ See further below comment example for what I mean.
@r table List of Discord embed fields
@d Builds a list of Discord embed fields.
]=]
function util:buildEmbedFields(...)
	local fields = {}
	for i = 1, select("#", ...) do
		local field = select(i, ...)
		if type(field) ~= "table" then
			-- skip
		elseif field.name or field.value then
			table.insert(fields, field)
		else
			for _, nestedField in ipairs(field) do
				table.insert(fields, nestedField)
			end
		end
	end
	return fields
end

--[[
	--==| One-call example using every embed helper.
	message:replydel(util:buildEmbedPayload(true, -- silent
		"User Information", -- title
		"Summary of the selected user's Discord account", -- desc
		Color(0, 100, 255), -- color
		util:buildEmbedFields( -- fields
			util:buildEmbedField("Joined this server", member.joinedAt, true),
			util:buildEmbedField("Account created", util:unixTimestamp(member.user.createdAt), true),
			util:buildEmbedField("Roles", "Moderator, Member", false)
		),
		util:buildEmbedFooter("Requested in " .. guild.name, guild.iconURL), -- footer
		member.user.avatarURL, -- thumbnail
		nil, -- image url
		util:buildEmbedAuthor(util:getName(member), nil, member.user.avatarURL), -- author
		true -- timestamp
	), 30)
--]]

return util