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
	local payload = {
		silent = silent,
		embed = {
			author		= author,
			title		= title or "N/A",
			description	= description or "N/A",
			color		= color or discordia.Color.fromRGB(255, 255, 255).value,
			fields		= fields,
			thumbnail	= thumbnail and {url = thumbnail} or nil,
			image		= image and {url = image} or nil,
			footer		= footer,
			timestamp	= timestamp
		}
	}
	return payload
end
-- author = {name = "Lorem Ipsum", url = "https://example.com", icon_url = "https://cdn.discordapp.com/avatars/397521331803127808/d3c5cb9d7572e3c4a1e98bac10cfb6e6.png"},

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
	local field = {
		name	= tostring(name),
		value	= tostring(value),
		inline	= inline or false
	}
	return field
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
	local footer = {
		text		= tostring(text),
		icon_url	= icon_url or nil
	}
	return footer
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
	local author = {
		name		= name and tostring(name),
		url			= url and tostring(url),
		icon_url	= iconurl and tostring(iconurl)
	}
	return author
end
--[=[
@m buildEmbedFields
@t util
@p ... any Number of embed fields to include -- See buildEmbedField for field structure, or just throw it in as is.
@r table List of Discord embed fields
@d Builds a list of Discord embed fields.
]=]
function util:buildEmbedFields(...)
	local fields = {}
	for i = 1, select("#", ...) do
		local field = select(i, ...)
		if type(field) == "table" then
			table.insert(fields, field)
		end
	end
	return fields
end

return util