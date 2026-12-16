local util = {}

--[=[
@m parseNumber
@t util
@p s string|number Input value, optionally ending in "k"
@r number|nil Parsed number, or nil when invalid
@d Parses a number and supports the "k" suffix for thousands.
]=]
function util:parseNumber(s)
	if not s then return nil end
	s = s:lower():gsub(',','')
	local mult = 1
	if s:match('k$') then mult = 1000; s = s:sub(1, -2) end
	local num = tonumber(s)
	if not num then return nil end
	return num * mult
end


--[=[
@m parseTime
@t util
@p s string|number Input value, optionally in a time format
@r number|nil Parsed time in hours, or nil when invalid
@d Parses a time value and converts it to hours.
]=]
function util:parseTime(s)
	if not s then return nil end
	local str = tostring(s):gsub('%s+',''):lower()
	if str == '' then return nil end
	-- 1) HH:MM or H:MM (colon) -> hours as number
	local h, m = str:match('^(%d+):(%d+)$')
	if h and m then
		return tonumber(h) + tonumber(m) / 60
	end
	-- 2) Plain number (integer or decimal) -> treat as hours
	if tonumber(str) then
		return tonumber(str)
	end
	-- 3) Combined units like "2d1h30m", "90m", "2h", "2d1h"
	-- Supported units: d (day = 24h), h (hour), m (minute)
	local unit_values = { d = 24, h = 1, m = 1/60 }
	local total = 0
	local found = false
	for num, unit in str:gmatch('(%d+%.?%d*)([dhm])') do
		local n = tonumber(num)
		if n and unit_values[unit] then
			total = total + n * unit_values[unit]
			found = true
		else
			return false
		end
	end
	if found then return total end
	return false
end


--[=[
@m formatShort
@t util
@p n number|nil Input value
@r string Formatted string
@d Formats a number as a short string with appropriate units.
]=]
function util:formatShort(n)
	if not n then return "N/A" end
	if type(n) ~= "number" then return tostring(n) end
	if math.abs(n) >= 1000 then return string.format("%.1fk", n/1000) end
	return tostring(math.floor(n*10)/10)
end


--[=[
@m formatTime
@t util
@p n number|nil Input value
@r string Formatted string
@d Formats a number as a time string in MM:SS format.
]=]
function util:formatTime(n)
	if n == nil then return "N/A" end
	if type(n) ~= "number" then return tostring(n) end
	if math.abs(n) >= 1000 then return string.format("%.1fk", n/1000) end

	local minutes = math.floor(n)
	local seconds = math.floor((n - minutes) * 60 + 0.5)
	if seconds >= 60 then
		minutes = minutes + 1
		seconds = seconds - 60
	end
	return string.format("%d:%02d", minutes, seconds)
end


--[=[
@m roundNumber
@t util
@p num number Number to truncate
@p decimal number|nil Number of decimal places
@r number Truncated number
@d Truncates a number to the requested number of decimal places.
]=]
function util:roundNumber(num, decimal)
	local dec = math.max(math.ceil(decimal or 2) - 1,0)
	num = math.floor(tonumber(num)*(10^dec))/(10^dec)
	return num
end


--[=[
@m unixTimestamp
@t util
@p time number|nil Unix timestamp; defaults to the current time
@p type string|nil Discord timestamp format; defaults to relative time
@r string Discord timestamp markup
@d Creates a Discord timestamp string.
]=]
util.unix = {}
util.unix.shortTime		= "t"
util.unix.longTime		= "T"
util.unix.shortDate		= "d"
util.unix.longDate		= "D"
util.unix.shortDateTime	= "f"
util.unix.longDateTime	= "F"
util.unix.relative		= "R"
function util:unixTimestamp(time,type) -- time takes in like os.time()
	local txt = ("<t:"..(time or os.time())..":"..(type or util.unix.relative)..">")
	return txt
end


--[=[
@m timeTill
@t util
@p tSeconds number|nil Number of seconds from now
@r string Discord relative timestamp markup
@d Creates a relative Discord timestamp for a future time.
]=]
function util:timeTill(tSeconds) return util:unixTimestamp((tSeconds or 0) + os.time(),util.unix.relative) or "" end


--[=[
@m getName
@t util
@p oUser userdata The user object -- can also be a member object
@p bPreferUsername boolean|nil Whether to prefer the username over the nickname
@r string The user's name with discriminator
@d Returns the name of a user with their discriminator.
]=]
function util:getName(oUser, bPreferUsername)
	if ismember(oUser) then
		if bPreferUsername then
			return oUser.user.name
		else
			return oUser.nickname or oUser.name
		end
	elseif isuser(oUser) then
		return oUser.name
	end
	return "@NULL"
end

return util