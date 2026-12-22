-- Discord cache lookups, emoji helpers, and embed helpers mixed into `util`.
local util = {}

--[=[
@m grabmsg
@t util
@p guildId string Guild ID
@p channelId string Channel ID
@p msgId string|nil Message ID
@r Message|false|nil Message object when found
@r Channel|false|nil Channel object when found
@r Guild|false|nil Guild object when found
@d Retrieves in order guild, channel, and a message from the client cache.
]=]
function util:grabmsg(guildId,channelId,msgId)
	local guild = client:getGuild(guildId)
	local channel
	local msg
	if guild then
		channel = guild:getChannel(channelId)
		if channel then
			if msgId then
				msg = channel:getMessage(msgId)
			else
				msg = false
			end
		else
			channel = false
		end
	else
		guild = false
	end
	return msg, channel, guild
end


--[=[
@m grabch
@t util
@p guildId string Guild ID
@p channelId string Channel ID
@r Channel|nil Channel object when found
@r Guild|false|nil Guild object when found
@d Retrieves a guild and channel from the client cache.
]=]
function util:grabch(guildId,channelId)
	local guild = client:getGuild(guildId)
	local channel
	if guild then
		channel = guild:getChannel(channelId)
	else
		guild = false
	end
	return channel, guild
end


--[=[
@m findEmoji
@t util
@p sName string Emoji name
@r table|nil Emoji data when found
@d Finds an emoji in the built-in developer portal list first(Need to manually add, apologies.) or the client's emoji cache which is more guild dependent.
]=]
util.developerportalemojis = {
	{
		name = "Lua",
		id = "1582040336329613524"
	},
	{
		name = "Avali",
		id = "1582040423915065375"
	},
	{
		name = "Orders",
		id = "1582637248078286878"
	},
	{
		name = "shared",
		id = "1582637249256759296"
	},
	{
		name = "logoColonial64",
		id = "1582638088964808786"
	},
	{
		name = "logoWarden64",
		id = "1582638091905015960"
	},
	{
		name = "LoreFlask",
		id = "1582638094384111627"
	},
	{
		name = "btGear",
		id = "1582638079695654993"
	},
	{
		name = "IconFilterUtility",
		id = "1582638084355526709"
	}
}
function util:findEmoji(sName)
	for _, v in pairs(util.developerportalemojis) do
		if v.name == sName then
			return {id = v.id, name = v.name}
		end
	end
	local tbl = client._emoji_map
	for sEmojiId, oGuildOrigin in pairs(tbl) do
		local emojiObj = client:getEmoji(sEmojiId)
		if emojiObj and emojiObj.name == sName then return emojiObj end
	end
end


--[=[
@m useEmoji
@t util
@p sName string Emoji name
@r string Discord custom emoji markup, or an empty string
@d Resolves an emoji name into Discord custom emoji markup.
]=]
function util:useEmoji(sName)
	local oEmoji = self:findEmoji(sName)
	if not oEmoji then 
		Log(4, "Unable to locate "..sName.." emoji in the bot's cache, returning empty string instead!")
		return ""
	end
	return "<:"..sName..":"..oEmoji.id..">"
end

function util:toTimeStamp(ISO) return discordia.Date.fromISO(ISO):toSeconds() end
local embed = require("libs.embed")
transplant(util, embed)

return util