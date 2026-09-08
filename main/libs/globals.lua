--==| Global Short Helpers |==--
--[=[
@m Color
@t util
@p r number Red component (0-255)
@p g number Green component (0-255)
@p b number Blue component (0-255)
@r number Discordia color value
@d Creates a Discordia color value from RGB components.
]=]
function Color(r,g,b) return discordia.Color.fromRGB(r or 255, g or 255, b or 255).value end
--[=[
@m istype
@t util
@p var any Value to inspect
@p typeStr string Expected Lua type
@r boolean Whether the value has the requested type
@d Checks whether a value has a specific Lua type.
]=]
function istype(var, typeStr) return type(var) == typeStr end
--[=[
@m isfunction
@t util
@p var any Value to inspect
@r boolean Whether the value is a function
@d Checks whether a value is a function.
]=]
function isfunction(var) return type(var) == 'function' end
--[=[
@m is...
@t util
@p var any Value to inspect
@r boolean Whether the value is a Discordia Object Type.
@d Useful for cases where a variable may or may not be a specific Discordia object type.
]=]
function ismessage(var) return getmetatable(var).__name == 'Message' end
function ismember(var) return getmetatable(var).__name == 'Member' end
function isuser(var) return getmetatable(var).__name == 'User' end
--todo: add more is... functions for other Discordia object types