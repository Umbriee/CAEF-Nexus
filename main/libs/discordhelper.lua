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
		name = "Havoc",
		id = "1546249166663983157"
	},
	{
		name = "draconic_base",
		id = "1546250214124429352"
	},
	{
		name = "Lua",
		id = "1546262056498634973"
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
		logger:log(4, "Unable to locate"..sName.." emoji in the bot's cache, returning empty string instead!")
		return ""
	end
	return "<:"..sName..":"..oEmoji.id..">"
end

local embed = require("libs.embed")
transplant(util, embed)

return util